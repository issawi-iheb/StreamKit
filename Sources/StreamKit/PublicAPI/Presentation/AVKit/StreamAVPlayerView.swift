//
//  StreamAVPlayerView.swift
//  StreamKit
//

#if os(iOS) || os(tvOS)

import AVKit
import Combine
import SwiftUI
import UIKit

@MainActor
public final class StreamAVPlayerPresentationController: NSObject, ObservableObject {
    @Published public private(set) var state: StreamPictureInPictureState = .idle {
        didSet {
            playbackController?.setClientSideAdPictureInPictureActive(
                state != .idle
            )
        }
    }
    public var restorationHandler: StreamPictureInPictureRestorationHandler

    private weak var mountedViewController: AVPlayerViewController?
    private weak var pendingViewController: AVPlayerViewController?
    private var retainedViewController: AVPlayerViewController?
    private var pendingPlayer: AVPlayer?
    private var hasPendingPlayer = false
    private let stopWaiters = PictureInPictureStopWaiters()
    public var dismissalBehavior: StreamPictureInPictureDismissalBehavior = .pausePlayback

    private weak var playbackController: StreamPlayerController?
    private weak var pendingPlaybackController: StreamPlayerController?
    private var playbackStateTask: Task<Void, Never>?
    private let isApplicationInBackground: @MainActor () -> Bool
    private var stopRequestedByHost = false
#if os(iOS)
    private var fullscreenExitObservation: NSKeyValueObservation?
#endif

    public convenience init(
        restorationHandler: @escaping StreamPictureInPictureRestorationHandler
    ) {
        self.init(
            restorationHandler: restorationHandler,
            isApplicationInBackground: PictureInPictureDismissalPolicy
                .systemApplicationIsInBackground
        )
    }

    init(
        restorationHandler: @escaping StreamPictureInPictureRestorationHandler,
        isApplicationInBackground: @escaping @MainActor () -> Bool
    ) {
        self.restorationHandler = restorationHandler
        self.isApplicationInBackground = isApplicationInBackground
        super.init()
    }
    
    func bind(to controller: StreamPlayerController) {
        guard playbackController !== controller else {
            pendingPlaybackController = nil
            applyAdNavigationPolicy(controller.snapshot.adBreak)
            return
        }

        guard state == .idle else {
            pendingPlaybackController = controller
            return
        }

        playbackController = controller
        observePlaybackState(from: controller)
    }

    /// Waits until AVKit reports that PiP has stopped or failed to start.
    /// This does not request a stop; `AVPlayerViewController` owns that action.
    /// Cancellation stops this wait and does not affect the PiP session.
    public func waitUntilStopped() async throws {
        try await stopWaiters.waitUntilStopped {
            self.state == .idle
        }
    }

    fileprivate func updatePlayer(
        _ player: AVPlayer?,
        on viewController: AVPlayerViewController
    ) {
        guard state != .idle,
              retainedViewController === viewController else {
            viewController.player = player
            return
        }

        pendingPlayer = player
        hasPendingPlayer = true
    }

    /// Call before a host-initiated PiP stop, if the host has such a stop flow.
    public func markPictureInPictureStopRequestedByHost() {
        stopRequestedByHost = true
    }

    func attach(_ viewController: AVPlayerViewController) {
        if state != .idle,
           let retainedViewController,
           retainedViewController !== viewController {
            pendingViewController = viewController
            return
        }

        mountedViewController = viewController
        retainedViewController = viewController
        viewController.delegate = self
        applyAdNavigationPolicy(playbackController?.snapshot.adBreak)
    }

    fileprivate func detach(_ viewController: AVPlayerViewController) {
        if pendingViewController === viewController {
            pendingViewController = nil
            return
        }
        guard mountedViewController === viewController else { return }
        mountedViewController = nil
        if state == .idle {
            viewController.delegate = nil
            retainedViewController = nil
        }
    }

    private func observePlaybackState(from controller: StreamPlayerController) {
        playbackStateTask?.cancel()
        let snapshots = controller.snapshots
        playbackStateTask = Task { @MainActor [weak self, weak controller] in
            for await snapshot in snapshots {
                guard let self, let controller,
                      self.playbackController === controller else {
                    break
                }
                self.applyAdNavigationPolicy(snapshot.adBreak)
            }
        }
    }

    private func applyAdNavigationPolicy(_ adBreak: PlaybackAdBreakState?) {
        let viewController = retainedViewController ?? mountedViewController
        viewController?.requiresLinearPlayback = adBreak?.restrictsForwardSeeking == true
    }
}

extension StreamAVPlayerPresentationController: AVPlayerViewControllerDelegate {
#if os(iOS)
    public func playerViewController(
        _ playerViewController: AVPlayerViewController,
        willEndFullScreenPresentationWithAnimationCoordinator coordinator: UIViewControllerTransitionCoordinator
    ) {
        guard isCurrent(playerViewController),
              let controller = playbackController,
              controller.snapshot.intent == .play,
              let player = playerViewController.player else { return }

        // Resume as soon as AVKit pauses, not when the transition ends.
        fullscreenExitObservation = player.observe(\.timeControlStatus) { player, _ in
            guard player.timeControlStatus == .paused else { return }

            Task { @MainActor [weak self, weak controller] in
                guard let self, let controller else { return }
                guard controller.snapshot.intent == .play else {
                    self.fullscreenExitObservation?.invalidate()
                    self.fullscreenExitObservation = nil
                    return
                }

                // Keep AVKit's exit pause from becoming the controller's
                // transport state, while respecting interruptions and ad breaks.
                await controller.reconcileTransportIntent()
            }
        }

        coordinator.animate(alongsideTransition: nil) { [weak self, weak controller, weak player] _ in
            guard let self, let controller, let player else { return }

            guard controller.snapshot.intent == .play else {
                self.fullscreenExitObservation?.invalidate()
                self.fullscreenExitObservation = nil
                return
            }

            if player.timeControlStatus == .paused {
                Task { @MainActor in
                    await controller.reconcileTransportIntent()
                }
            } else if player.timeControlStatus == .playing {
                self.fullscreenExitObservation?.invalidate()
                self.fullscreenExitObservation = nil
            }
        }
    }
#endif
    
    public func playerViewController(
        _ playerViewController: AVPlayerViewController,
        willStartPictureInPictureWith proposedViewController: UIViewController
    ) {
        guard isCurrent(playerViewController) else { return }

        stopRequestedByHost = false
        state = .starting
    }

    public func playerViewControllerDidStartPictureInPicture(
        _ playerViewController: AVPlayerViewController
    ) {
        guard isCurrent(playerViewController) else { return }

        state = .active
    }

    public func playerViewController(
        _ playerViewController: AVPlayerViewController,
        failedToStartPictureInPictureWithError error: Error
    ) {
        guard isCurrent(playerViewController) else { return }

        finish(playerViewController)
    }

    public func playerViewControllerWillStopPictureInPicture(
        _ playerViewController: AVPlayerViewController
    ) {
        guard isCurrent(playerViewController) else { return }

        state = .stopping
    }

    public func playerViewControllerDidStopPictureInPicture(
        _ playerViewController: AVPlayerViewController
    ) {
        guard isCurrent(playerViewController) else { return }

        let shouldPause = PictureInPictureDismissalPolicy(
            behavior: dismissalBehavior,
            isApplicationInBackground: isApplicationInBackground
        )
        .shouldPausePlayback(stopRequestedByHost: stopRequestedByHost)

        let controller = playbackController

        finish(playerViewController)

        if shouldPause, let controller {
            Task { @MainActor in
                await controller.pause()
            }
        }
    }

    public func playerViewController(
        _ playerViewController: AVPlayerViewController,
        restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping @Sendable (Bool) -> Void
    ) {
        guard isCurrent(playerViewController) else {
            completionHandler(false)
            return
        }

        let gate = StreamPictureInPictureRestorationCompletion(completionHandler)
        restorationHandler { restored in gate.call(restored) }
    }

    private func isCurrent(_ viewController: AVPlayerViewController) -> Bool {
        retainedViewController === viewController
    }

    private func finish(_ viewController: AVPlayerViewController) {
        state = .idle
        stopRequestedByHost = false
        stopWaiters.resumeAll()

        if hasPendingPlayer, retainedViewController === viewController {
            viewController.player = pendingPlayer
            pendingPlayer = nil
            hasPendingPlayer = false
        }

        if let pendingPlaybackController {
            self.pendingPlaybackController = nil
            bind(to: pendingPlaybackController)
        }

        if mountedViewController !== viewController {
            viewController.delegate = nil

            if retainedViewController === viewController {
                retainedViewController = nil
            }
        }

        if let pendingViewController {
            attach(pendingViewController)
            self.pendingViewController = nil
        }
    }

}

/// Presents a StreamKit player with Apple's standard AVKit controls.
/// The presentation controller must be retained for the playback session,
/// outside this view's navigation destination, so PiP restoration survives
/// removal of the source SwiftUI view.
@MainActor
public struct StreamAVPlayerView: UIViewControllerRepresentable {
    private let controller: StreamPlayerController
    private let presentationController: StreamAVPlayerPresentationController
    private let automaticallyStartsPictureInPictureWhenLeavingApp: Bool

    /// `automaticallyStartsPictureInPictureWhenLeavingApp` applies on iOS.
    /// tvOS leaves PiP entry to the system player's controls.
    public init(
        controller: StreamPlayerController,
        presentationController: StreamAVPlayerPresentationController,
        automaticallyStartsPictureInPictureWhenLeavingApp: Bool = false
    ) {
        self.controller = controller
        self.presentationController = presentationController
        self.automaticallyStartsPictureInPictureWhenLeavingApp =
            automaticallyStartsPictureInPictureWhenLeavingApp
    }

    public func makeCoordinator() -> StreamAVPlayerPresentationController {
        presentationController
    }

    public func makeUIViewController(context: Context) -> AVPlayerViewController {
        let viewController = AVPlayerViewController()
        viewController.player = controller.renderingPlayer
        viewController.allowsPictureInPicturePlayback = true
#if os(iOS)
        viewController.canStartPictureInPictureAutomaticallyFromInline =
            automaticallyStartsPictureInPictureWhenLeavingApp
#endif
        context.coordinator.bind(to: controller)
        context.coordinator.attach(viewController)
        return viewController
    }

    public func updateUIViewController(
        _ viewController: AVPlayerViewController,
        context: Context
    ) {
        context.coordinator.updatePlayer(controller.renderingPlayer, on: viewController)
#if os(iOS)
        viewController.canStartPictureInPictureAutomaticallyFromInline =
            automaticallyStartsPictureInPictureWhenLeavingApp
#endif
        context.coordinator.bind(to: controller)
        context.coordinator.attach(viewController)
    }

    public static func dismantleUIViewController(
        _ viewController: AVPlayerViewController,
        coordinator: StreamAVPlayerPresentationController
    ) {
        coordinator.detach(viewController)
    }
}
#endif

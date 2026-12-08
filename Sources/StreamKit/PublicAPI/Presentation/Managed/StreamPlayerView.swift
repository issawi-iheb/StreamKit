#if os(iOS) || os(tvOS)

import SwiftUI

/// Presents a managed playback session with AVKit's standard controls.
///
/// The session loads its initial source automatically. Keep the
/// `StreamPlayerSession` in an owner above this view if Picture in Picture
/// should survive navigation away from the player. For client-side ads, this
/// view mounts the session's ad display container automatically.
@MainActor
public struct StreamPlayerView: View {
    @StateObject private var session: StreamPlayerSession
    private let shutsDownSessionOnDisappear: Bool

    /// Creates and manages a session for a single player screen.
    ///
    /// The view shuts its session down when removed, after any active PiP ends.
    /// Pass a retained `StreamPlayerSession` instead when the host needs to
    /// manage navigation restoration or keep the session across routes.
    /// Automatic PiP entry applies on iOS; tvOS uses the system player's PiP controls.
    public init(
        source: MediaSource,
        configuration: PlayerConfiguration = .init(),
        automaticallyStartsPictureInPictureWhenLeavingApp: Bool = false,
        restorationHandler: @escaping StreamPictureInPictureRestorationHandler = { completion in
            completion(false)
        }
    ) {
        _session = StateObject(
            wrappedValue: StreamPlayerSession(
                source: source,
                configuration: configuration,
                automaticallyStartsPictureInPictureWhenLeavingApp:
                    automaticallyStartsPictureInPictureWhenLeavingApp,
                restorationHandler: restorationHandler
            )
        )
        self.shutsDownSessionOnDisappear = true
    }

    /// Presents a session retained by the host for cross-route playback or PiP.
    public init(session: StreamPlayerSession) {
        _session = StateObject(wrappedValue: session)
        self.shutsDownSessionOnDisappear = false
    }

    public var body: some View {
        StreamAVPlayerView(
            controller: session.controller,
            presentationController: session.presentationController,
            automaticallyStartsPictureInPictureWhenLeavingApp:
                session.automaticallyStartsPictureInPictureWhenLeavingApp
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            if hasClientSideAds {
                ClientSideAdContainerHost(
                    container: session.controller.clientSideAdContainer
                )
            }
        }
        .onDisappear {
            guard shutsDownSessionOnDisappear else { return }
            Task { try? await session.shutdown() }
        }
    }

    private var hasClientSideAds: Bool {
        guard let adMode = session.source.adMode else { return false }
        if case .clientSide = adMode { return true }
        return false
    }
}

#endif

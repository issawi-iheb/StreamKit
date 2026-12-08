import SwiftUI
import StreamKit

@MainActor
struct CustomPlayerShowcase: View {
    let source: MediaSource

    @State private var controller = StreamPlayerController(
        configuration: PlayerConfiguration(autoplay: false)
    )
    @StateObject private var pipController = StreamPictureInPictureController()
    @State private var snapshot = PlaybackSnapshot(phase: .idle, intent: .pause)
    @State private var message = "Preparing sample stream…"
    @State private var audioTracks: [MediaTrack] = []
    @State private var subtitleTracks: [MediaTrack] = []
    @State private var playbackRate: Float = 1
    @State private var recentDiagnostics: [String] = []
    @State private var recentMetrics: [String] = []
    @State private var showsDiagnostics = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color(red: 0.025, green: 0.035, blue: 0.055).ignoresSafeArea()

                HStack(alignment: .center, spacing: 42) {
                    StreamVideoView(controller: controller, pictureInPictureController: pipController)
                        .frame(maxWidth: .infinity)
                        .frame(height: min(650, max(360, geometry.size.height - 96)))
                        .background(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(alignment: .bottomLeading) {
                            Label(diagnosticsSummary, systemImage: "waveform.path")
                                .font(.system(size: 15, weight: .medium, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.9))
                                .padding(.horizontal, 20)
                                .padding(.vertical, 14)
                                .background(.black.opacity(0.72), in: Capsule())
                                .padding(22)
                                .accessibilityLabel("Playback status: \(diagnosticsSummary)")
                        }

                    ScrollView(.vertical) {
                        VStack(alignment: .leading, spacing: 20) {
                        Text("CUSTOM PLAYER")
                            .font(.system(size: 14, weight: .bold))
                            .tracking(3.6)
                            .foregroundStyle(ShowcasePalette.accent)

                        Text("Your playback surface")
                            .font(.system(size: 38, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        Text(message)
                            .font(.system(size: 18))
                            .foregroundStyle(.white.opacity(0.68))
                            .lineLimit(2)

                        HStack(spacing: 12) {
                            transportButton("Back 10", symbol: "gobackward.10") { seek(by: -10) }
                            transportButton(
                                snapshot.intent == .play ? "Pause" : "Play",
                                symbol: snapshot.intent == .play ? "pause.fill" : "play.fill"
                            ) { togglePlayback() }
                            transportButton("Forward 10", symbol: "goforward.10") { seek(by: 10) }
                        }
                        .disabled(snapshot.phase == .idle || snapshot.phase == .loading || snapshot.phase == .failed)

                        HStack(spacing: 12) {
                            playbackRateMenu
                            audioTrackMenu
                            subtitleTrackMenu
                        }
                        .disabled(snapshot.phase == .idle || snapshot.phase == .loading || snapshot.phase == .failed)

                        HStack(spacing: 18) {
                            Label(timelineLabel, systemImage: snapshot.timeline.presentationKind == .live ? "dot.radiowaves.left.and.right" : "clock")
                            if snapshot.timeline.presentationKind == .live {
                                Button("Go Live") { seekToLiveEdge() }
                                    .buttonStyle(ShowcaseControlButtonStyle(emphasis: .secondary))
                            }
                        }
                        .font(.system(size: 15, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.72))

                        Button {
                            pipController.startPictureInPicture()
                        } label: {
                            Label("Start Picture in Picture", systemImage: "pip")
                                .frame(maxWidth: .infinity, minHeight: 58)
                        }
                        .buttonStyle(ShowcaseControlButtonStyle(emphasis: .primary))
                        .disabled(!pipController.isPictureInPicturePossible)

                        Text(pipStatus)
                            .font(.system(size: 14))
                            .foregroundStyle(.white.opacity(0.48))

                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                showsDiagnostics.toggle()
                            }
                        } label: {
                            HStack {
                                Label("Playback diagnostics", systemImage: "waveform.path")
                                Spacer()
                                Image(systemName: showsDiagnostics ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 13, weight: .bold))
                            }
                            .font(.system(size: 17, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: 54)
                        }
                        .buttonStyle(ShowcaseControlButtonStyle(emphasis: .secondary))
                        .accessibilityValue(showsDiagnostics ? "Expanded" : "Collapsed")

                        if showsDiagnostics {
                            diagnosticsPanel
                                .padding(.top, 12)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                        }
                        .padding(.vertical, 8)
                    }
                    .scrollIndicators(.hidden)
                    .frame(width: 600)
                }
                .padding(.horizontal, 76)
                .padding(.vertical, 24)
            }
        }
        .task {
            await loadAndObserve()
        }
        .task {
            for await event in controller.diagnosticEvents {
                recentDiagnostics.insert("\(event.sequence) · \(event.kind)", at: 0)
                recentDiagnostics = Array(recentDiagnostics.prefix(4))
            }
        }
        .task {
            for await event in controller.metrics {
                recentMetrics.insert("\(event.sequence) · \(event.kind)", at: 0)
                recentMetrics = Array(recentMetrics.prefix(3))
            }
        }
        .onDisappear {
            Task { await controller.shutdown() }
        }
        .preferredColorScheme(.dark)
    }

    private func transportButton(
        _ title: String,
        symbol: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: 18, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 58)
        }
        .buttonStyle(ShowcaseControlButtonStyle(emphasis: .secondary))
    }

    private func loadAndObserve() async {
        let load = controller.load(source)
        do {
            try await load.waitUntilReady()
            snapshot = controller.snapshot
            message = "Ready to play"
            audioTracks = (try? await controller.availableAudioTracks()) ?? []
            subtitleTracks = (try? await controller.availableSubtitleTracks()) ?? []
        } catch {
            message = "The sample could not be loaded."
        }

        for await update in controller.snapshots {
            snapshot = update
            if update.phase == .failed {
                message = "Playback failed. Try the sample again."
            }
        }
    }

    private var playbackRateMenu: some View {
        Menu {
            ForEach([0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { rate in
                Button("\(rate.formatted())×") {
                    Task {
                        do {
                            try await controller.setPlaybackRate(Float(rate))
                            playbackRate = Float(rate)
                        } catch {
                            message = "That playback rate is unavailable."
                        }
                    }
                }
            }
        } label: {
            Label("\(playbackRate.formatted())×", systemImage: "speedometer")
        }
        .buttonStyle(ShowcaseControlButtonStyle(emphasis: .secondary))
    }

    private var audioTrackMenu: some View {
        Menu {
            if audioTracks.isEmpty {
                Text("No selectable audio tracks")
            }
            ForEach(audioTracks) { track in
                Button(track.name) {
                    Task { try? await controller.selectAudioTrack(id: track.id) }
                }
            }
        } label: {
            Label("Audio", systemImage: "waveform")
        }
        .buttonStyle(ShowcaseControlButtonStyle(emphasis: .secondary))
    }

    private var subtitleTrackMenu: some View {
        Menu {
            Button("Off") {
                Task { try? await controller.selectSubtitleTrack(id: nil) }
            }
            ForEach(subtitleTracks) { track in
                Button(track.name) {
                    Task { try? await controller.selectSubtitleTrack(id: track.id) }
                }
            }
        } label: {
            Label("Subtitles", systemImage: "captions.bubble")
        }
        .buttonStyle(ShowcaseControlButtonStyle(emphasis: .secondary))
    }

    private var timelineLabel: String {
        if snapshot.timeline.presentationKind == .live {
            if let edge = snapshot.timeline.latestSeekableTime {
                return "LIVE · \(formatTime(edge - snapshot.currentTime) ?? "--:--") behind"
            }
            return "LIVE · timeline unavailable"
        }
        return "\(formatTime(snapshot.currentTime) ?? "00:00") / \(formatTime(snapshot.duration) ?? "--:--")"
    }

    private var diagnosticsSummary: String {
        let phase: String = switch snapshot.phase {
        case .idle: "Idle"
        case .loading: "Loading"
        case .ready: "Ready"
        case .playing: "Playing"
        case .paused: "Paused"
        case .waiting: "Waiting"
        case .ended: "Ended"
        case .failed: "Failed"
        }
        let intent = snapshot.intent == .play ? "Play intent" : "Pause intent"
        let presentation: String = switch snapshot.timeline.presentationKind {
        case .unspecified: "Unclassified"
        case .onDemand: "VOD"
        case .live: "Live"
        }
        let adBreak = snapshot.adBreak == nil ? "" : " · Ad break active"
        return "\(phase) · \(intent) · \(presentation)\(adBreak)"
    }

    private var pipStatus: String {
        guard pipController.isSupported else {
            return "Picture in Picture is not supported on this device."
        }
        let stateLabel: String = switch pipController.state {
        case .idle: "idle"
        case .starting: "starting"
        case .active: "active"
        case .stopping: "stopping"
        }
        if pipController.isPictureInPicturePossible {
            return "Picture in Picture is ready · \(stateLabel)."
        }
        return "Picture in Picture becomes available when the video layer is ready."
    }

    private var diagnosticsPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("PLAYER DIAGNOSTICS")
                .font(.system(size: 12, weight: .bold))
                .tracking(2)
                .foregroundStyle(ShowcasePalette.accent)
            Text(diagnosticsSummary)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.72))
            ForEach(recentDiagnostics, id: \.self) { line in
                Text(line)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.56))
                    .lineLimit(1)
            }
            if let metric = recentMetrics.first {
                Text("AVMetrics · \(metric)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.44))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 5)
        .accessibilityElement(children: .combine)
    }

    private func seekToLiveEdge() {
        Task {
            do {
                try await controller.seekToLiveEdge()
            } catch {
                message = "The live edge is not currently seekable."
            }
        }
    }

    private func formatTime(_ time: TimeInterval?) -> String? {
        guard let time, time.isFinite, time >= 0 else { return nil }
        let seconds = Int(time.rounded(.down))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    private func togglePlayback() {
        Task {
            if snapshot.intent == .play {
                await controller.pause()
            } else {
                do {
                    try await controller.play()
                } catch {
                    message = "Playback could not start."
                }
            }
        }
    }

    private func seek(by offset: TimeInterval) {
        Task {
            do {
                try await controller.seek(to: max(0, snapshot.currentTime + offset))
            } catch {
                message = "That seek is not available."
            }
        }
    }
}

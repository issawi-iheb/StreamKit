import SwiftUI
import StreamKit

@MainActor
struct AdvancedAVKitShowcase: View {
    @StateObject private var session = StreamPlayerSession(
        source: ShowcaseVideo.featured.source,
        configuration: PlayerConfiguration(autoplay: false)
    )

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ShowcaseBackdrop()

                VStack(alignment: .leading, spacing: 26) {
                    header

                    HStack(alignment: .center, spacing: 42) {
                        StreamAVPlayerView(
                            controller: session.controller,
                            presentationController: session.presentationController
                        )
                        .aspectRatio(16 / 9, contentMode: .fit)
                        .frame(maxWidth: .infinity)
                        .background(.black, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                        guidancePanel
                            .frame(width: min(440, geometry.size.width * 0.28))
                    }
                    .frame(maxHeight: .infinity)
                }
                .padding(.horizontal, 84)
                .padding(.vertical, 34)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .onDisappear {
            Task { try? await session.shutdown() }
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(alignment: .bottom, spacing: 28) {
            VStack(alignment: .leading, spacing: 8) {
                Text("SYSTEM PLAYER · PICTURE IN PICTURE")
                    .font(.system(size: 14, weight: .bold))
                    .tracking(3)
                    .foregroundStyle(.white.opacity(0.68))
                Text("AVKit, with PiP")
                    .font(.system(size: 42, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            Spacer()
            Label(session.pictureInPictureState.label, systemImage: "pip")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white.opacity(0.84))
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(.white.opacity(0.08), in: Capsule())
        }
    }

    private var guidancePanel: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("APPLE’S PLAYER")
                .font(.system(size: 13, weight: .bold))
                .tracking(2.4)
                .foregroundStyle(.white.opacity(0.56))

            Text("Use the video’s native AVKit controls to enter Picture in Picture.")
                .font(.system(size: 25, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                Task {
                    if session.snapshot.intent == .play {
                        await session.pause()
                    } else {
                        try? await session.play()
                    }
                }
            } label: {
                Label(
                    session.snapshot.intent == .play ? "Pause sample" : "Play sample",
                    systemImage: session.snapshot.intent == .play ? "pause.fill" : "play.fill"
                )
                .frame(maxWidth: .infinity, minHeight: 64)
            }
            .buttonStyle(ShowcaseControlButtonStyle(emphasis: .primary))
            .disabled(session.snapshot.phase == .idle || session.snapshot.phase == .loading || session.snapshot.phase == .failed)

            VStack(alignment: .leading, spacing: 12) {
                statusRow("Playback", value: session.snapshot.phaseLabel)
                statusRow("PiP", value: session.pictureInPictureState.label)
            }
            .padding(.top, 6)

            Text("Focus the video, reveal the AVKit transport controls, then choose the PiP control. Press Menu to return to the showcase.")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.white.opacity(0.58))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(28)
        .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.1), lineWidth: 1)
        }
    }

    private func statusRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.white.opacity(0.55))
            Spacer()
            Text(value)
                .foregroundStyle(.white.opacity(0.9))
        }
        .font(.system(size: 16, weight: .medium, design: .rounded))
    }
}

private extension PlaybackSnapshot {
    var phaseLabel: String {
        switch phase {
        case .idle: "Idle"
        case .loading: "Loading"
        case .ready: "Ready"
        case .playing: "Playing"
        case .paused: "Paused"
        case .waiting: "Buffering"
        case .ended: "Ended"
        case .failed: "Failed"
        }
    }
}

private extension StreamPictureInPictureState {
    var label: String {
        switch self {
        case .idle: "Not active"
        case .starting: "Starting"
        case .active: "Active"
        case .stopping: "Stopping"
        }
    }
}

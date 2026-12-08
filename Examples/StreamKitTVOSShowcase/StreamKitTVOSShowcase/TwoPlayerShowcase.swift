import SwiftUI
import StreamKit

@MainActor
struct TwoPlayerShowcase: View {
    @State private var firstController = StreamPlayerController(
        configuration: PlayerConfiguration(autoplay: false)
    )
    @State private var secondController = StreamPlayerController(
        configuration: PlayerConfiguration(autoplay: false)
    )
    @State private var firstSnapshot = PlaybackSnapshot(phase: .idle, intent: .pause)
    @State private var secondSnapshot = PlaybackSnapshot(phase: .idle, intent: .pause)
    @State private var message = "Choose Play on either player to start its separate stream."

    var body: some View {
        ZStack {
            ShowcaseBackdrop()
            ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 34) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("INDEPENDENT PLAYBACK")
                                .font(.system(size: 14, weight: .bold))
                                .tracking(3.6)
                                .foregroundStyle(ShowcasePalette.accent)
                            Text("Two players. Two timelines.")
                                .font(.system(size: 46, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text("Each video has its own StreamPlayerController, state, and transport controls.")
                                .font(.system(size: 20))
                                .foregroundStyle(.white.opacity(0.66))
                            Text(message)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(.white.opacity(0.48))
                        }

                        HStack(alignment: .top, spacing: 34) {
                            playerPanel(
                                video: ShowcaseVideo.all[0],
                                index: "01",
                                controller: firstController,
                                snapshot: firstSnapshot,
                                update: { firstSnapshot = $0 },
                                load: loadFirst,
                                toggle: { toggle(firstController, snapshot: firstSnapshot) }
                            )
                            playerPanel(
                                video: ShowcaseVideo.all[1],
                                index: "02",
                                controller: secondController,
                                snapshot: secondSnapshot,
                                update: { secondSnapshot = $0 },
                                load: loadSecond,
                                toggle: { toggle(secondController, snapshot: secondSnapshot) }
                            )
                        }
                    }
                    .padding(.horizontal, 92)
                    .padding(.vertical, 40)
                }
            .scrollIndicators(.hidden)
        }
        .toolbar(.hidden, for: .navigationBar)
        .onDisappear {
            Task {
                await firstController.shutdown()
                await secondController.shutdown()
            }
        }
        .preferredColorScheme(.dark)
    }

    private func playerPanel(
        video: ShowcaseVideo,
        index: String,
        controller: StreamPlayerController,
        snapshot: PlaybackSnapshot,
        update: @escaping (PlaybackSnapshot) -> Void,
        load: @escaping () async -> Void,
        toggle: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(index)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(ShowcasePalette.accent)
                Text(video.title)
                    .font(.system(size: 25, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text(phaseLabel(snapshot.phase))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.58))
            }

            StreamVideoView(controller: controller)
                .aspectRatio(16 / 9, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .background(.black)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            HStack(spacing: 16) {
                Button {
                    toggle()
                } label: {
                    Label(
                        snapshot.intent == .play ? "Pause" : "Play",
                        systemImage: snapshot.intent == .play ? "pause.fill" : "play.fill"
                    )
                    .frame(minWidth: 140)
                }
                .buttonStyle(ShowcaseControlButtonStyle(emphasis: .primary))
                .disabled(snapshot.phase == .idle || snapshot.phase == .loading || snapshot.phase == .failed)

                Text("\(video.subtitle) · \(snapshot.intent == .play ? "Playing" : "Paused")")
                    .font(.system(size: 12, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(.white.opacity(0.52))
                    .lineLimit(1)
            }
        }
        .padding(22)
        .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.09), lineWidth: 1)
        }
        .frame(maxWidth: .infinity)
        .task {
            await load()
            for await snapshot in controller.snapshots {
                update(snapshot)
            }
        }
    }

    private func loadFirst() async {
        await load(ShowcaseVideo.all[0].source, into: firstController, update: { firstSnapshot = $0 })
    }

    private func loadSecond() async {
        await load(ShowcaseVideo.all[1].source, into: secondController, update: { secondSnapshot = $0 })
    }

    private func load(
        _ source: MediaSource,
        into controller: StreamPlayerController,
        update: (PlaybackSnapshot) -> Void
    ) async {
        do {
            try await controller.load(source).waitUntilReady()
            update(controller.snapshot)
        } catch {
            message = "One stream could not load. The other player remains independent."
        }
    }

    private func toggle(_ controller: StreamPlayerController, snapshot: PlaybackSnapshot) {
        Task {
            if snapshot.intent == .play {
                await controller.pause()
            } else {
                do {
                    try await controller.play()
                } catch {
                    message = "Playback could not start for that stream."
                }
            }
        }
    }

    private func phaseLabel(_ phase: PlaybackPhase) -> String {
        switch phase {
        case .idle: "Waiting to load"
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

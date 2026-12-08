import SwiftUI
import StreamKit

struct ShowcaseVideo: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let description: String
    let source: MediaSource
    let artwork: ShowcaseArtworkStyle

    static let all: [ShowcaseVideo] = [
        ShowcaseVideo(
            id: "angel-one",
            title: "Angel One",
            subtitle: "FEATURE FILM SAMPLE",
            description: "A dramatic feature sample delivered as an adaptive HLS stream.",
            source: MediaSource(
                url: URL(string: "https://storage.googleapis.com/shaka-demo-assets/angel-one-hls/hls.m3u8")!,
                presentationKind: .onDemand
            ),
            artwork: .ember
        ),
        ShowcaseVideo(
            id: "bipbop",
            title: "BipBop",
            subtitle: "APPLE HLS SAMPLE",
            description: "Apple’s HLS sample stream for checking playback and stream loading.",
            source: MediaSource(
                url: URL(string: "https://devstreaming-cdn.apple.com/videos/streaming/examples/bipbop_16x9/bipbop_16x9_variant.m3u8")!,
                presentationKind: .onDemand
            ),
            artwork: .ocean
        ),
        ShowcaseVideo(
            id: "mux-test-stream",
            title: "HLS Test Pattern",
            subtitle: "MUX TEST STREAM",
            description: "A sample HLS stream used to exercise adaptive video playback.",
            source: MediaSource(
                url: URL(string: "https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8")!,
                presentationKind: .onDemand
            ),
            artwork: .violet
        )
    ]

    static var catalog: [ShowcaseVideo] {
        all + [live, interstitials]
    }

    static let live = ShowcaseVideo(
        id: "live-dvr",
        title: "Live & DVR",
        subtitle: "LIVE HLS",
        description: "Tune into a public live HLS stream and explore the current seekable window.",
        source: MediaSource(
            url: URL(string: "https://rt-fra.rttv.com/live/rtfrance/playlist.m3u8")!,
            presentationKind: .live
        ),
        artwork: .ocean
    )

    static let interstitials = ShowcaseVideo(
        id: "hls-interstitials",
        title: "HLS Interstitials",
        subtitle: "AD BREAK SAMPLE",
        description: "An Apple HLS presentation with interstitial ad breaks scheduled by the media playlist.",
        source: MediaSource(
            url: URL(string: "https://devstreaming-cdn.apple.com/videos/streaming/examples/interstitial-sample/mvp_interstitial_sample.m3u8")!,
            presentationKind: .onDemand,
            adMode: .hlsInterstitials
        ),
        artwork: .violet
    )

    static var featured: ShowcaseVideo { all[0] }
}

enum ShowcaseArtworkStyle {
    case ember
    case ocean
    case violet
}

enum ShowcasePalette {
    static let accent = Color.white
}

struct ShowcaseControlButtonStyle: ButtonStyle {
    enum Emphasis: Equatable {
        case primary
        case secondary
    }

    let emphasis: Emphasis
    @Environment(\.isFocused) private var isFocused

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .foregroundStyle(usesLightSurface ? Color.black : Color.white)
            .padding(.horizontal, 24)
            .padding(.vertical, 13)
            .background {
                Capsule(style: .continuous)
                    .fill(usesLightSurface ? ShowcasePalette.accent : .white.opacity(0.09))
            }
            .overlay {
                Capsule(style: .continuous)
                    .strokeBorder(
                        isFocused ? ShowcasePalette.accent : .white.opacity(0.16),
                        lineWidth: 1
                    )
            }
            .scaleEffect(configuration.isPressed ? 0.97 : isFocused ? 1.04 : 1)
            .shadow(
                color: isFocused ? ShowcasePalette.accent.opacity(0.22) : .clear,
                radius: 18,
                y: 7
            )
            .animation(.spring(response: 0.24, dampingFraction: 0.78), value: isFocused)
    }

    private var usesLightSurface: Bool {
        isFocused || emphasis == .primary
    }
}

struct ShowcaseBackdrop: View {
    var body: some View {
        LinearGradient(
            colors: [Color(red: 0.025, green: 0.1, blue: 0.17), .black, Color(red: 0.025, green: 0.035, blue: 0.08)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
        .overlay(alignment: .topTrailing) {
            Circle()
                .fill(ShowcasePalette.accent.opacity(0.10))
                .frame(width: 720, height: 720)
                .blur(radius: 140)
                .offset(x: 260, y: -430)
                .accessibilityHidden(true)
        }
    }
}


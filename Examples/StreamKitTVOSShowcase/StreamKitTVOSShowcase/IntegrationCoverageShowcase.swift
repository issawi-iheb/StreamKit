import SwiftUI

private struct CoverageItem: Identifiable {
    let id: String
    let title: String
    let detail: String
    let state: String
    let available: Bool
}

@MainActor
struct IntegrationCoverageShowcase: View {
    private let items = [
        CoverageItem(id: "managed", title: "Managed AVKit player", detail: "StreamPlayerView, native transport controls, PiP entry", state: "LIVE SAMPLE", available: true),
        CoverageItem(id: "custom", title: "Custom player surface", detail: "StreamVideoView, controller commands, rate and track menus", state: "PLAYER LAB", available: true),
        CoverageItem(id: "timeline", title: "Live and DVR timeline", detail: "Live presentation semantics, seekable ranges, live-edge seeking", state: "LIVE SAMPLE", available: true),
        CoverageItem(id: "ads-hls", title: "HLS interstitials", detail: "Ad breaks scheduled by the media presentation", state: "APPLE SAMPLE", available: true),
        CoverageItem(id: "multi", title: "Independent players", detail: "Separate sessions, state, and transport controls", state: "TWO PLAYERS", available: true),
        CoverageItem(id: "metrics", title: "Diagnostics and AVMetrics", detail: "Lifecycle events plus privacy-safe request, startup, stall, and playback summary events", state: "PLAYER LAB", available: true),
        CoverageItem(id: "network", title: "Adaptive network policy", detail: "Optional bitrate and resolution ceilings; AVFoundation retains adaptive variant selection", state: "APP CONFIGURATION", available: false),
        CoverageItem(id: "auth", title: "Bearer and cookie authentication", detail: "Requires a controlled HTTPS origin and app-owned credentials", state: "HOST INPUT REQUIRED", available: false),
        CoverageItem(id: "fairplay", title: "FairPlay Streaming", detail: "Requires the app certificate and provider-specific license service", state: "HOST PROVIDER REQUIRED", available: false),
        CoverageItem(id: "client-ads", title: "Client-side ads", detail: "Provider-neutral hooks exist; the Google IMA adapter currently targets iOS only", state: "NO tvOS IMA ADAPTER", available: false),
        CoverageItem(id: "interruption", title: "Audio interruptions", detail: "System interruption handling is implemented; external audio route changes need device validation", state: "DEVICE VALIDATION", available: false),
        CoverageItem(id: "offline", title: "Offline downloads and Cast", detail: "These capabilities are not implemented in StreamKit", state: "NOT IN SDK", available: false)
    ]

    var body: some View {
        ZStack {
            ShowcaseBackdrop()
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 34) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("STREAMKIT CAPABILITIES")
                            .font(.system(size: 15, weight: .bold))
                            .tracking(3.5)
                            .foregroundStyle(ShowcasePalette.accent)
                        Text("What this sample covers")
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Runnable Apple TV paths are separated from SDK integrations that need credentials, provider code, or device-specific validation.")
                            .font(.system(size: 19))
                            .foregroundStyle(.white.opacity(0.65))
                            .frame(maxWidth: 1050, alignment: .leading)
                    }

                    VStack(spacing: 0) {
                        ForEach(items) { item in
                            coverageRow(item)
                            if item.id != items.last?.id {
                                Rectangle()
                                    .fill(.white.opacity(0.1))
                                    .frame(height: 1)
                            }
                        }
                    }
                }
                .padding(.horizontal, 92)
                .padding(.top, 56)
                .padding(.bottom, 80)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("Integration Coverage")
        .preferredColorScheme(.dark)
    }

    private func coverageRow(_ item: CoverageItem) -> some View {
        HStack(alignment: .center, spacing: 22) {
            Image(systemName: item.available ? "checkmark.circle.fill" : "minus.circle")
                .font(.system(size: 23, weight: .medium))
                .foregroundStyle(item.available ? ShowcasePalette.accent : .white.opacity(0.38))
                .frame(width: 34)

            VStack(alignment: .leading, spacing: 5) {
                Text(item.title)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.white)
                Text(item.detail)
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.58))
                    .lineLimit(2)
            }

            Spacer(minLength: 20)

            Text(item.state)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.3)
                .foregroundStyle(item.available ? ShowcasePalette.accent : .white.opacity(0.46))
                .multilineTextAlignment(.trailing)
                .frame(width: 220, alignment: .trailing)
        }
        .padding(.vertical, 16)
        .accessibilityElement(children: .combine)
    }
}

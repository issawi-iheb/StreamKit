import SwiftUI

private enum ShowcaseArea: String, CaseIterable, Identifiable {
    case watchNow
    case library
    case playerLab

    var id: String { rawValue }

    var title: String {
        switch self {
        case .watchNow: "Watch Now"
        case .library: "Library"
        case .playerLab: "Player Lab"
        }
    }

    var symbol: String {
        switch self {
        case .watchNow: "play.rectangle.fill"
        case .library: "square.grid.2x2.fill"
        case .playerLab: "slider.horizontal.3"
        }
    }
}

@MainActor
struct ShowcaseHomeView: View {
    private enum PlayerRoute: Identifiable {
        case video(String)
        case lab(String)

        var id: String {
            switch self {
            case .video(let id): "video-\(id)"
            case .lab(let id): "lab-\(id)"
            }
        }
    }

    @State private var selection: ShowcaseArea = .watchNow
    @State private var playerRoute: PlayerRoute?
    @FocusState private var focusedSidebarArea: ShowcaseArea?

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 300)

            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 1)

            browseContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(red: 0.018, green: 0.025, blue: 0.04))
        .fullScreenCover(item: $playerRoute) { route in
            playerDestination(for: route)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black.ignoresSafeArea())
                    .presentationBackground(Color.black)
                .toolbar(.hidden, for: .navigationBar)
                .toolbar(.hidden, for: .tabBar)
                .onExitCommand { playerRoute = nil }
        }
        .preferredColorScheme(.dark)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 7) {
                Text("STREAMKIT")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .tracking(2.4)
                    .foregroundStyle(.white)
                Text("PLAYER SHOWCASE")
                    .font(.system(size: 12, weight: .semibold))
                    .tracking(1.3)
                    .foregroundStyle(.white.opacity(0.48))
            }
            .padding(.leading, 22)
            .padding(.bottom, 50)

            VStack(spacing: 12) {
                ForEach(ShowcaseArea.allCases) { area in
                    sidebarButton(area)
                        .padding(.trailing, 24)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.top, 76)
        .padding(.horizontal, 24)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(Color.white.opacity(0.025))
    }

    private func sidebarButton(_ area: ShowcaseArea) -> some View {
        let isFocused = focusedSidebarArea == area
        let isSelected = selection == area

        return Button {
            selection = area
        } label: {
            HStack(spacing: 18) {
                Image(systemName: area.symbol)
                    .font(.system(size: 22, weight: .semibold))
                    .frame(width: 30)
                Text(area.title)
                    .font(.system(size: 22, weight: .semibold))
                Spacer(minLength: 0)
            }
            .foregroundStyle(isFocused ? Color.black : Color.white.opacity(isSelected ? 1 : 0.76))
            .padding(.horizontal, 20)
            .frame(height: 66)
            .background {
                Capsule()
                    .fill(Color.white.opacity(isSelected && !isFocused ? 0.13 : 0))
            }
            .overlay {
                Capsule()
                    .strokeBorder(Color.white.opacity(isSelected && !isFocused ? 0.2 : 0), lineWidth: 1)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .focused($focusedSidebarArea, equals: area)
        .animation(.easeOut(duration: 0.16), value: isFocused)
        .accessibilityIdentifier("navigation.\(area.rawValue)")
    }

    @ViewBuilder
    private var browseContent: some View {
        switch selection {
        case .watchNow:
            AppleTVBrowseShowcase(
                onSelect: { id in
                    if id == "browse-library" {
                        selection = .library
                    } else {
                        playerRoute = .video(id)
                    }
                },
                onBrowseLibrary: { selection = .library }
            )
        case .library:
            VideoGridShowcase(onSelect: { playerRoute = .video($0) })
        case .playerLab:
            PlayerLabIndexShowcase(onSelect: { playerRoute = .lab($0) })
        }
    }

    @ViewBuilder
    private func playerDestination(for route: PlayerRoute) -> some View {
        switch route {
        case .video(let id):
            if let video = ShowcaseVideo.catalog.first(where: { $0.id == id }) {
                if video.id == ShowcaseVideo.live.id {
                    CustomPlayerShowcase(source: video.source)
                } else {
                    ManagedPlayerShowcase(source: video.source)
                }
            } else {
                Text("This sample is unavailable.")
            }

        case .lab(let id):
            switch id {
            case "custom": CustomPlayerShowcase(source: ShowcaseVideo.featured.source)
            case "avkit": AdvancedAVKitShowcase()
            case "live": CustomPlayerShowcase(source: ShowcaseVideo.live.source)
            case "multiple": TwoPlayerShowcase()
            case "coverage": IntegrationCoverageShowcase()
            default: Text("This sample is unavailable.")
            }
        }
    }
}

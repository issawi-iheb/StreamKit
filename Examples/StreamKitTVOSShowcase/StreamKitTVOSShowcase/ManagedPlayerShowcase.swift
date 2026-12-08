import SwiftUI
import StreamKit

@MainActor
struct ManagedPlayerShowcase: View {
    let source: MediaSource

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            StreamPlayerView(
                source: source,
                configuration: PlayerConfiguration(autoplay: true)
            )
            .ignoresSafeArea()
        }
        .preferredColorScheme(.dark)
    }
}

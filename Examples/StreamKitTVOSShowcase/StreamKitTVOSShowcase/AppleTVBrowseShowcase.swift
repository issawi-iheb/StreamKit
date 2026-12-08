import SwiftUI

@MainActor
struct AppleTVBrowseShowcase: UIViewControllerRepresentable {
    let onSelect: (String) -> Void
    let onBrowseLibrary: () -> Void

    func makeUIViewController(context: Context) -> TVFocusCatalogViewController {
        TVFocusCatalogViewController(
            screen: .watchNow,
            onSelect: onSelect,
            onBrowseLibrary: onBrowseLibrary
        )
    }

    func updateUIViewController(_ controller: TVFocusCatalogViewController, context: Context) {
        controller.onSelect = onSelect
        controller.onBrowseLibrary = onBrowseLibrary
    }
}

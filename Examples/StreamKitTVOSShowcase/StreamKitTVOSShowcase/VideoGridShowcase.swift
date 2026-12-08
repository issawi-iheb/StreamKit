import SwiftUI

@MainActor
struct VideoGridShowcase: UIViewControllerRepresentable {
    let onSelect: (String) -> Void

    func makeUIViewController(context: Context) -> TVFocusCatalogViewController {
        TVFocusCatalogViewController(screen: .library, onSelect: onSelect, onBrowseLibrary: nil)
    }

    func updateUIViewController(_ controller: TVFocusCatalogViewController, context: Context) {
        controller.onSelect = onSelect
    }
}

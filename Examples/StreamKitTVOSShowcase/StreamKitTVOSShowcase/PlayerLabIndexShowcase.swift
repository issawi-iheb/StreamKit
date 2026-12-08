import SwiftUI

@MainActor
struct PlayerLabIndexShowcase: UIViewControllerRepresentable {
    let onSelect: (String) -> Void

    func makeUIViewController(context: Context) -> TVFocusCatalogViewController {
        TVFocusCatalogViewController(screen: .playerLab, onSelect: onSelect, onBrowseLibrary: nil)
    }

    func updateUIViewController(_ controller: TVFocusCatalogViewController, context: Context) {
        controller.onSelect = onSelect
    }
}

import UIKit

/// The few places SwiftUI draws with UIKit: navigation bar titles, bar
/// buttons and segmented pickers. They get the portal's fonts here, once, at
/// launch. Colours are left alone, so the navy card screen keeps its white
/// title and every bar keeps Apple's colours for its state.
enum PortalAppearance {
    static func apply() {
        let title = Fonts.uiFont(.headline, size: 17, face: Fonts.semibold)
        let largeTitle = Fonts.uiFont(.largeTitle, size: 32, face: Fonts.bold)
        let bar = UINavigationBar.appearance()
        bar.titleTextAttributes = [.font: title]
        bar.largeTitleTextAttributes = [.font: largeTitle, .kern: -0.6]

        let button = Fonts.uiFont(.body, size: 17, face: Fonts.medium)
        let item = UIBarButtonItem.appearance()
        item.setTitleTextAttributes([.font: button], for: .normal)
        item.setTitleTextAttributes([.font: button], for: .highlighted)

        let segment = UISegmentedControl.appearance()
        segment.setTitleTextAttributes([.font: Fonts.uiFont(.subheadline, size: 13, face: Fonts.medium)], for: .normal)
        segment.setTitleTextAttributes([.font: Fonts.uiFont(.subheadline, size: 13, face: Fonts.semibold)], for: .selected)
    }
}

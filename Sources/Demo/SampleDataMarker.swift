import SwiftUI
import UIKit

/// The red "Sample data" tag over the status bar in demo mode. It lives in a
/// small window of its own above everything, so sheets and dialogs cannot
/// cover it and no screenshot of the demo can pass for a real member's.
/// The window takes no touches.
@MainActor
enum SampleDataMarker {
    private static var window: UIWindow?

    static func show() {
        guard window == nil,
              let scene = UIApplication.shared.connectedScenes
                  .compactMap({ $0 as? UIWindowScene }).first else { return }

        let host = UIHostingController(rootView: SampleDataTag())
        host.view.backgroundColor = .clear
        host.safeAreaRegions = []
        let size = host.sizeThatFits(in: CGSize(width: 240, height: 60))

        // Centred on the status bar's row, over its right-hand icons.
        let safeTop = scene.windows.first?.safeAreaInsets.top ?? 0
        let barHeight = max(safeTop, scene.statusBarManager?.statusBarFrame.height ?? 20)
        let marker = UIWindow(windowScene: scene)
        marker.frame = CGRect(x: scene.screen.bounds.width - size.width - 12,
                              y: max(0, (barHeight - size.height) / 2),
                              width: size.width,
                              height: size.height)
        marker.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.statusBar.rawValue + 1)
        marker.backgroundColor = .clear
        marker.isUserInteractionEnabled = false
        marker.rootViewController = host
        marker.isHidden = false
        window = marker
    }
}

private struct SampleDataTag: View {
    var body: some View {
        Text("Sample data")
            .font(.system(size: 10.5, weight: .heavy))
            .tracking(0.8)
            .textCase(.uppercase)
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Theme.live, in: Capsule())
            .fixedSize()
            .ignoresSafeArea()
            .accessibilityIdentifier("sample-data-marker")
    }
}

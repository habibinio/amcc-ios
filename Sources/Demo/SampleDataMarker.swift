#if DEBUG
import SwiftUI
import UIKit

/// The red "Sample data" tag at the top right in demo mode, just under the
/// status bar's icons (the system draws the status bar above every app
/// window, so the tag cannot sit on it). It lives in a small window of its
/// own above the app, so sheets and dialogs cannot cover it and no screenshot
/// of the demo can pass for a real member's. The window takes no touches.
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

        // Phones with a notch or Dynamic Island have a gap between the status
        // bar's icons and the top of the app's safe area: the tag sits in it.
        // Older phones (iPhone SE) have none, so it goes just inside the safe
        // area, in the space above each screen's title.
        let safeTop = scene.windows.first?.safeAreaInsets.top ?? 20
        let top = safeTop >= 44 ? safeTop - size.height + 10 : safeTop + 1
        let marker = UIWindow(windowScene: scene)
        marker.frame = CGRect(x: scene.screen.bounds.width - size.width - 16,
                              y: top,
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
            .font(.custom(Fonts.bold, fixedSize: 10))
            .tracking(0.8)
            .textCase(.uppercase)
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 2.5)
            .background(Theme.live, in: Capsule())
            // White edge so it still shows on the red "no connection" bar.
            .overlay(Capsule().strokeBorder(Color.white, lineWidth: 1))
            .fixedSize()
            .ignoresSafeArea()
            .accessibilityIdentifier("sample-data-marker")
    }
}
#endif

import SwiftUI

/// Picks the screen for where the person is: launching, welcome, browsing as
/// a guest, in the app, or signed in but not linked yet.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch model.phase {
            case .starting:
                BrandBackdrop {
                    ProgressView()
                        .tint(.white)
                        .accessibilityLabel("Loading")
                }
            case .notConfigured(let message):
                BrandBackdrop {
                    Text(message)
                        .font(.ui(.subheadline))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                }
            case .welcome:
                WelcomeView()
            case .guest, .ready:
                MainTabView()
            case .notLinked:
                NotLinkedView()
            case .loadFailed(let message):
                LoadFailedView(message: message)
            }
        }
        // The navy screens get light status-bar text; the app itself is light.
        .preferredColorScheme(model.phase == .ready || model.phase == .guest ? .light : .dark)
        // The portal's font for every word that does not set its own:
        // list rows, toggles, form fields, buttons.
        .font(.ui(.body))
        .task { await model.start() }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task { await model.refreshIfStale() }
            }
        }
    }
}

/// The navy brand screen with the logo, used before the person is in the app:
/// the portal's loading screen, its white logo on the logo navy.
struct BrandBackdrop<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 0) {
                    Image("Lockup")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 220)
                        .foregroundStyle(.white)
                        .accessibilityLabel("AMCC, \(Centre.name)")
                    content
                        .frame(maxWidth: 420)
                        .padding(.top, 24)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 32)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Theme.deep.ignoresSafeArea())
    }
}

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
                        .font(.subheadline)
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
        .task { await model.start() }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task { await model.refreshIfStale() }
            }
        }
    }
}

/// The navy brand screen with the logo, used before the person is in the app.
/// The logo file is a flat navy field, so it sits on the same navy with no edge.
struct BrandBackdrop<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 0) {
                    Image("Logo")
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 200)
                        .accessibilityLabel(Centre.name)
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

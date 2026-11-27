import SwiftUI

/// Picks the screen for where the member is: launching, signing in, not
/// linked yet, or in the app.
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
            case .signedOut:
                SignInView()
            case .notLinked:
                NotLinkedView()
            case .loadFailed(let message):
                LoadFailedView(message: message)
            case .ready:
                MainTabView()
            }
        }
        // Navy screens get light status-bar text; the cream app gets dark.
        .preferredColorScheme(model.phase == .ready ? .light : .dark)
        .task { await model.start() }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task { await model.refreshIfStale() }
            }
        }
    }
}

/// The navy brand screen with the logo, used before the member is in the app.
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
                        .frame(maxWidth: 232)
                        .accessibilityLabel(Centre.name)
                    Rectangle()
                        .fill(Color.white.opacity(0.42))
                        .frame(width: 132, height: 1)
                        .padding(.top, 22)
                        .padding(.bottom, 20)
                        .accessibilityHidden(true)
                    Text("Your card, your classes, your centre.")
                        .font(Fonts.serif(25, relativeTo: .title))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 300)
                    CapsLabel("Toledo, Ohio", color: Theme.splashSoft,
                              font: .caption.weight(.semibold), tracking: 1.8)
                        .padding(.top, 13)
                    content
                        .frame(maxWidth: 300)
                        .padding(.top, 28)
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 38)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Theme.deep.ignoresSafeArea())
    }
}

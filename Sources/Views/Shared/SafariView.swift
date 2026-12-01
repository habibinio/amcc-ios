import SafariServices
import SwiftUI
import UIKit

/// The in-app browser (Safari's own view) for the centre's web pages: the
/// policies, Help and Contact. The member reads them without leaving the app,
/// with Safari's Reader, text size and share buttons, and closes it to return.
struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let configuration = SFSafariViewController.Configuration()
        configuration.barCollapsingEnabled = true
        let controller = SFSafariViewController(url: url, configuration: configuration)
        controller.preferredControlTintColor = UIColor(Theme.action)
        controller.dismissButtonStyle = .close
        return controller
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

extension View {
    /// Shows `page` in the in-app browser while it is set.
    func webPageSheet(_ page: Binding<OpenPage?>) -> some View {
        sheet(item: page) { page in
            SafariView(url: page.url)
                .ignoresSafeArea()
        }
    }
}

/// Help, Privacy and Terms, small, under the sign-in form and the
/// not-linked message: the privacy policy is one tap away before signing in.
struct PolicyLinksFooter: View {
    @State private var page: OpenPage?

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 22) { links }
            VStack(spacing: 2) { links }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(Theme.splashSoft)
        .frame(maxWidth: .infinity)
        .webPageSheet($page)
    }

    @ViewBuilder
    private var links: some View {
        link(.help)
        link(.privacy)
        link(.terms)
    }

    private func link(_ target: WebPage) -> some View {
        Button {
            page = OpenPage(target)
        } label: {
            Text(target.title)
                .underline()
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isLink)
        .accessibilityHint("Opens the centre's \(target.title) page")
    }
}

import SwiftUI
import UIKit
import WebKit

/// "Become a member": the website's join form, step by step. It sends a
/// sign-up REQUEST (submit_signup_request): it makes no login and takes no
/// money. The person brings photo ID and the code to the front desk, pays
/// there, and the desk approves it.
struct JoinView: View {
    @Environment(AppModel.self) var model
    @Environment(\.dismiss) var dismiss
    @State var join = JoinModel()
    @State var reading: LegalDoc?
    @State var confirmLeave = false

    var body: some View {
        NavigationStack {
            Group {
                if let receipt = join.receipt {
                    JoinDoneView(receipt: receipt, firstName: join.holder.first) { dismiss() }
                } else {
                    switch join.load {
                    case .loading:
                        ProgressView("Loading the form…")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    case .failed(let message):
                        ContentUnavailableView {
                            Label("The form could not load", systemImage: "exclamationmark.triangle")
                        } description: {
                            Text(message)
                        } actions: {
                            Button("Try again") { Task { await join.start(model) } }
                        }
                    case .closed:
                        ContentUnavailableView {
                            Label("Online sign-up is closed right now", systemImage: "door.left.hand.closed")
                        } description: {
                            Text("Please come to the front desk and we will sign you up there. \(Centre.street), \(Centre.cityLine) · \(Centre.phone)")
                        }
                    case .ready:
                        steps
                    }
                }
            }
            .navigationTitle(join.receipt == nil ? "Become a member" : "Sent")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if join.receipt == nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") {
                            if join.load == .ready && join.step != .you { confirmLeave = true } else { dismiss() }
                        }
                    }
                }
            }
            .confirmationDialog("Leave the form?", isPresented: $confirmLeave, titleVisibility: .visible) {
                Button("Leave", role: .destructive) { dismiss() }
                Button("Keep going", role: .cancel) {}
            } message: {
                Text("What you have typed is not kept.")
            }
        }
        .tint(Theme.action)
        .preferredColorScheme(.light)
        .task { if join.load == .loading { await join.start(model) } }
        .sheet(item: $reading) { doc in
            LegalDocSheet(doc: doc)
        }
    }

    // MARK: - The steps

    private var steps: some View {
        Form {
            Section {
                StepHeader(step: join.step)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))

            switch join.step {
            case .you: JoinYouStep(join: join)
            case .family: JoinFamilyStep(join: join)
            case .plan: JoinPlanStep(join: join)
            case .forms: JoinFormsStep(join: join, read: { reading = $0 })
            case .review: JoinReviewStep(join: join)
            }

            if let problem = join.problem {
                Section {
                    Label(problem, systemImage: "exclamationmark.circle.fill")
                        .foregroundStyle(Theme.live)
                        .font(.ui(.subheadline, .semibold))
                }
            }

            Section {
                if join.step == .review {
                    Button {
                        Task { await join.send(model) }
                    } label: {
                        if join.sending {
                            HStack(spacing: 8) { ProgressView().tint(.white); Text("Sending…") }
                        } else {
                            Text("Send my sign-up")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(join.sending)
                } else {
                    Button("Next") { join.next() }
                        .buttonStyle(PrimaryButtonStyle())
                }
                if join.step != .you {
                    Button("Back") { join.back() }
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(join.sending)
                }
            } footer: { SectionNote {
                Text("Sending this does not make an account or take any money. You pay at the front desk on your first visit.")
                    .padding(.top, 6)
            } }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
        }
        .portalList()
        .scrollDismissesKeyboard(.interactively)
        .keyboardDoneButton()
        .onChange(of: join.problem) { _, problem in
            if let problem { UIAccessibility.post(notification: .announcement, argument: problem) }
        }
    }
}

/// "Step 2 of 5 · Who else is joining?" with a progress bar.
struct StepHeader: View {
    let step: JoinModel.Step

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Step \(step.rawValue + 1) of \(JoinModel.Step.allCases.count)")
                .font(.ui(.footnote, .semibold))
                .foregroundStyle(Theme.inkSoft)
            Text(step.title)
                .font(.ui(.title2, .bold))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            ProgressView(value: Double(step.rawValue + 1), total: Double(JoinModel.Step.allCases.count))
                .tint(Theme.action)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}

/// One of the centre's forms, to read before ticking it.
struct LegalDocSheet: View {
    let doc: LegalDoc
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            HTMLText(html: doc.bodyHTML)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle(doc.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
        .tint(Theme.action)
        .preferredColorScheme(.light)
    }
}

/// A form's text, as the portal publishes it (its own HTML), in the reader's
/// text size. Links open in Safari; nothing else loads.
struct HTMLText: UIViewRepresentable {
    let html: String

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.isOpaque = false
        view.backgroundColor = .systemBackground
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        let page = """
            <!doctype html><html><head>
            <meta name="viewport" content="width=device-width, initial-scale=1">
            <style>
              body { font: -apple-system-body; color: #16232F; margin: 18px; line-height: 1.45; }
              h1, h2, h3 { font: -apple-system-headline; margin-top: 1.2em; }
              a { color: #213F59; }
            </style></head><body>\(html)</body></html>
            """
        view.loadHTMLString(page, baseURL: URL(string: WebPage.site))
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        /// A tapped link opens in Safari; the sheet keeps showing the form.
        @MainActor
        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            if navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url {
                _ = await UIApplication.shared.open(url)
                return .cancel
            }
            return .allow
        }
    }
}

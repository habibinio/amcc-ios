import SwiftUI

/// The centre: address (Maps), phone, email, the posted hours with who each
/// block is for, and its help and policy pages.
struct AboutView: View {
    @State var page: OpenPage?

    var body: some View {
        let clock = CentreClock(date: AppClock.now())
        List {
            Section {
                HStack(spacing: 14) {
                    MarkTile(size: 52, corner: 13)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Centre.name).font(.ui(.headline))
                        Text(Centre.place).font(.ui(.subheadline)).foregroundStyle(Theme.inkSoft)
                    }
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            }

            Section {
                Link(destination: Centre.mapsURL) {
                    LinkRow(title: Centre.street, detail: Centre.cityLine, systemImage: "map")
                }
                .accessibilityHint("Opens Maps")
                Link(destination: Centre.phoneURL) {
                    LinkRow(title: Centre.phone, detail: "Front desk", systemImage: "phone")
                }
                .accessibilityHint("Calls the centre")
                Link(destination: Centre.emailURL) {
                    LinkRow(title: Centre.email, detail: "Email", systemImage: "envelope")
                }
                .accessibilityHint("Writes an email to the centre")
            } header: { SectionLabel("Contact") }

            Section {
                ForEach(0..<7, id: \.self) { offset in
                    let weekday = (clock.weekday + offset) % 7
                    VStack(alignment: .leading, spacing: 4) {
                        Text(offset == 0 ? "\(DateText.dayNames[weekday]) (today)" : DateText.dayNames[weekday])
                            .font(.ui(.body, .semibold))
                        ForEach(Hours.blocks(weekday: weekday), id: \.self) { block in
                            HStack {
                                Text(block.text).monospacedDigit()
                                Spacer()
                                Text(block.whoText).foregroundStyle(Theme.inkSoft)
                            }
                            .font(.ui(.subheadline))
                        }
                    }
                    .padding(.vertical, 2)
                    .accessibilityElement(children: .combine)
                }
            } header: { SectionLabel {
                Text("Opening hours")
            } } footer: { SectionNote {
                Text(Hours.poolNote + " Holiday hours can differ; the News tab has any changes.")
            } }

            Section {
                ForEach(WebPage.allCases) { target in
                    Button {
                        page = OpenPage(target)
                    } label: {
                        LinkRow(title: target.title, systemImage: "arrow.up.right.square")
                    }
                    .accessibilityAddTraits(.isLink)
                    .accessibilityHint("Opens the page on the centre's website")
                }
            } header: { SectionLabel("Help and policies") }
        }
        .portalList()
        .listStyle(.insetGrouped)
        .navigationTitle("The centre")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .webPageSheet($page)
    }
}

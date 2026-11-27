import SwiftUI

/// The centre's contact details, posted hours, the help and policy pages,
/// and a few plain facts about the app. The contact details are the ones the
/// live Contact and Privacy pages print.
struct AboutView: View {
    @State private var page: OpenPage?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 14) {
                    MarkTile(size: 52, corner: 13)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Centre.name)
                            .font(Fonts.serif(18, relativeTo: .title3))
                            .foregroundStyle(Theme.ink)
                        Text(Centre.place)
                            .font(.footnote)
                            .foregroundStyle(Theme.inkFaint)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                SectionHeader("Contact")
                VStack(spacing: 6) {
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
                }
                .buttonStyle(.plain)
                .padding(.top, 2)

                SectionHeader("Opening hours")
                VStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { weekday in
                        HStack(alignment: .firstTextBaseline) {
                            Text(DateText.dayNames[weekday])
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.ink)
                            Spacer(minLength: 12)
                            // One opening block per line: weekdays (open twice)
                            // take two lines each, weekends one.
                            VStack(alignment: .trailing, spacing: 3) {
                                ForEach(Timetable.hoursBlocks(weekday: weekday), id: \.self) { block in
                                    Text(block)
                                }
                            }
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(Theme.inkSoft)
                        }
                        .padding(.vertical, 9)
                        .overlay(alignment: .bottom) {
                            if weekday < 6 {
                                Rectangle().fill(Theme.hair).frame(height: 1)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
                .background(Theme.paper, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
                .padding(.horizontal, 8)
                .padding(.top, 6)

                Text(Timetable.poolNote)
                    .font(.caption)
                    .foregroundStyle(Theme.inkFaint)
                    .padding(.horizontal, 20)
                    .padding(.top, 10)

                SectionHeader("Help and policies")
                VStack(spacing: 6) {
                    ForEach(WebPage.allCases) { target in
                        Button {
                            page = OpenPage(target)
                        } label: {
                            LinkRow(title: target.title, systemImage: "arrow.up.right.square")
                        }
                        .accessibilityAddTraits(.isLink)
                        .accessibilityHint("Opens the page on the centre's website")
                    }
                }
                .buttonStyle(.plain)
                .padding(.top, 2)

                SectionHeader("Your membership")
                Text(DeskTopic.note)
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
                    .lineSpacing(2)
                    .padding(.horizontal, 20)
                    .padding(.top, 4)

                Text(Self.versionLine)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Theme.inkFaint)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 28)
            }
            .padding(.bottom, 24)
        }
        .background(Theme.card)
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .webPageSheet($page)
    }

    /// "Version 1.0.0 (12)", plus the server on any build that is not the
    /// live one ("Version 1.0.0 (12) · Staging server").
    private static var versionLine: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        var line = "Version \(short) (\(build))"
        if let server = AppConfig.serverName(), server.lowercased() != "production" {
            line += " · \(server) server"
        }
        return line
    }
}

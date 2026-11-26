import SwiftUI

/// The centre's posted hours and a few plain facts about the app. Nothing
/// here is invented: the web app's phone, email and address are still
/// placeholders, so they are left out until the centre supplies them.
struct AboutView: View {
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

                SectionHeader("Your membership")
                Text(DeskTopic.note)
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
                    .lineSpacing(2)
                    .padding(.horizontal, 20)
                    .padding(.top, 4)

                Text("Version \(Self.version)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Theme.inkFaint)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 28)
            }
            .padding(.bottom, 24)
        }
        .background(Theme.card)
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }
}

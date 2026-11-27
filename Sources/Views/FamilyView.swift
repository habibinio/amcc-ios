import SwiftUI

/// "Everyone on this card": the member first, then the rest of the household
/// from my_household_roster(). Read-only, as in the web app's live mode:
/// adding or changing someone is done at the front desk.
struct FamilyView: View {
    let membership: MembershipSnapshot
    let today: CalendarDay
    let showDesk: () -> Void

    var body: some View {
        VStack(spacing: 4) {
            PersonRow(initial: initial(of: membership.name),
                      name: membership.name,
                      tag: "You",
                      detail: membership.ownLine(today: today),
                      style: .primary,
                      trailingSymbol: "lock")

            ForEach(membership.others) { person in
                Button(action: showDesk) {
                    PersonRow(initial: initial(of: person.name),
                              name: person.name,
                              tag: nil,
                              detail: MembershipSnapshot.capitalised(person.status),
                              style: .member,
                              trailingSymbol: "chevron.right")
                }
                .buttonStyle(.plain)
                .accessibilityHint("Changes are made at the front desk")
            }

            if let add = membership.addPersonRow {
                Button(action: showDesk) {
                    PersonRow(initial: "+",
                              name: add.title,
                              tag: nil,
                              detail: add.detail,
                              style: .add,
                              trailingSymbol: "chevron.right")
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 4)
    }

    private func initial(of name: String) -> String {
        name.trimmingCharacters(in: .whitespaces).first.map { String($0) } ?? "?"
    }
}

struct PersonRow: View {
    enum Style { case primary, member, add }

    let initial: String
    let name: String
    let tag: String?
    let detail: String
    let style: Style
    let trailingSymbol: String
    /// The initial's circle grows with the reader's text size.
    @ScaledMetric(relativeTo: .body) var avatarSize: CGFloat = 34

    var body: some View {
        HStack(spacing: 12) {
            Text(initial)
                .font(style == .add ? Font.title3.weight(.semibold) : Fonts.serif(15, relativeTo: .body))
                .foregroundStyle(avatarText)
                .frame(width: avatarSize, height: avatarSize)
                .background(avatarFill, in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 7) {
                    Text(name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(style == .add ? Theme.goldInk : Theme.ink)
                        .multilineTextAlignment(.leading)
                    if let tag {
                        Chip(text: tag, foreground: Theme.goldInk, background: Theme.goldWash)
                    }
                }
                if !detail.isEmpty {
                    Text(detail)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Theme.inkFaint)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: trailingSymbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.inkFaint.opacity(style == .primary ? 0.6 : 1))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
        .padding(.horizontal, 8)
        .accessibilityElement(children: .combine)
    }

    private var avatarFill: Color {
        switch style {
        case .primary: return Theme.deep
        case .member: return Theme.brothersWash
        case .add: return Theme.goldWash
        }
    }

    private var avatarText: Color {
        switch style {
        case .primary: return Theme.goldLit
        case .member: return Theme.brothers
        case .add: return Theme.goldInk
        }
    }
}

import SwiftUI

/// The week: one day at a time, picked from a strip pinned to the top, up to
/// eight weeks ahead. One-off events show only in the current week.
struct ScheduleView: View {
    @State private var weekOffset = 0
    @State private var picked = CentreClock(date: AppClock.now()).weekday
    @State private var detail: Session?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        TimelineView(.everyMinute) { context in
            let today = CentreClock(date: AppClock.now(context.date)).today

            VStack(spacing: 0) {
                Masthead("The week")
                // Seven day buttons share one row: past the largest standard
                // text size they stop growing (VoiceOver reads them in full).
                Group {
                    weekBar(today: today)
                    dayPicker(today: today)
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                Rectangle().fill(Theme.hair).frame(height: 1)

                ScrollView {
                    dayList(today: today)
                        .padding(.bottom, 24)
                }
            }
        }
        .background(Theme.card)
        .sheet(item: $detail) { session in
            InfoSheet(session: session)
        }
    }

    // MARK: - Week stepper

    private func weekBar(today: CalendarDay) -> some View {
        HStack(spacing: 8) {
            stepButton("chevron.left", label: "Previous week", disabled: weekOffset == 0) {
                weekOffset = max(0, weekOffset - 1)
            }
            VStack(spacing: 2) {
                Text(Timetable.weekLabel(offset: weekOffset))
                    .font(Fonts.serif(13.5, relativeTo: .subheadline))
                    .tracking(1.5)
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.ink)
                Text(Timetable.weekRange(offset: weekOffset, today: today))
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .tracking(0.7)
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.inkFaint)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            stepButton("chevron.right", label: "Next week",
                       disabled: weekOffset >= Timetable.maxWeeksAhead) {
                weekOffset = min(Timetable.maxWeeksAhead, weekOffset + 1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
    }

    private func stepButton(_ symbol: String, label: String, disabled: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.medium))
                .foregroundStyle(Theme.inkSoft)
                .frame(width: 44, height: 44)
                .background(Theme.paper, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.3 : 1)
        .accessibilityLabel(label)
    }

    // MARK: - Day picker

    private func dayPicker(today: CalendarDay) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { weekday in
                let date = Timetable.date(offset: weekOffset, weekday: weekday, today: today)
                let isPicked = weekday == picked
                let isToday = date == today

                Button {
                    picked = weekday
                } label: {
                    VStack(spacing: 3) {
                        Text(DateText.dayInitials[weekday])
                            .font(.caption2.weight(.heavy))
                        Text("\(date.day)")
                            .font(Fonts.serif(16, relativeTo: .body).monospacedDigit())
                    }
                    .foregroundStyle(isPicked ? Theme.goldLit : (isToday ? Theme.live : Theme.inkFaint))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .padding(.bottom, 7)
                    .background {
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(isPicked ? Theme.deep : Color.clear)
                    }
                    .overlay {
                        if isToday && !isPicked {
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .strokeBorder(Theme.live, lineWidth: 1)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(DateText.dayNames[weekday]) \(date.day) \(DateText.monthName(date))")
                .accessibilityAddTraits(isPicked ? .isSelected : [])
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 9)
        .padding(.bottom, 11)
    }

    // MARK: - The picked day

    private func dayList(today: CalendarDay) -> some View {
        let date = Timetable.date(offset: weekOffset, weekday: picked, today: today)
        let sessions = Timetable.sessions(weekday: picked, weekOffset: weekOffset)
        let isToday = date == today

        let large = dynamicTypeSize.isAccessibilitySize
        let header = large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))

        return VStack(alignment: .leading, spacing: 0) {
            header {
                (Text(DateText.dayNames[picked])
                    + Text(isToday ? " · Today" : " · \(date.day) \(DateText.monthName(date))")
                        .foregroundColor(isToday ? Theme.live : Theme.ink))
                    .font(Fonts.serif(15, relativeTo: .headline))
                    .tracking(1.9)
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                if !large { Spacer(minLength: 0) }
                CapsLabel("\(sessions.count) session\(sessions.count == 1 ? "" : "s")")
            }
            .padding(.horizontal, 20)
            .padding(.top, 15)
            .padding(.bottom, 4)

            if sessions.isEmpty {
                Text("Nothing on the timetable for this day.")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkFaint)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 22)
            } else {
                ForEach(sessions) { session in
                    Button { detail = session } label: {
                        SessionRow(session: session)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

import SwiftUI
import UIKit

/// The centre's calendar as the portal keeps it: a strip of days (today first,
/// eight weeks ahead), filters for who it is for and what kind it is, and the
/// chosen day's classes, swims and events by time.
struct ScheduleView: View {
    @Environment(AppModel.self) var model
    @State var selected: CalendarDay?
    @State var filter = ScheduleFilter()

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { context in
                let clock = CentreClock(date: AppClock.now(context.date))
                let day = selected ?? clock.today
                let items = Schedule.items(on: day, in: model.calendar).filter(filter.keeps)
                List {
                    Section {
                        DayStrip(today: clock.today, selected: day) { selected = $0 }
                            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                        FilterBar(filter: $filter)
                            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 10, trailing: 16))
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)

                    Section {
                        if items.isEmpty {
                            emptyDay(day: day, today: clock.today)
                        } else {
                            ForEach(items) { item in
                                NavigationLink(value: item) {
                                    CalendarItemRow(item: item, hourNow: day == clock.today ? clock.hour : nil)
                                }
                            }
                        }
                    } header: {
                        Text(DateText.dayTitle(day, today: clock.today))
                            .font(.ui(.headline))
                            .foregroundStyle(Theme.ink)
                            .textCase(nil)
                    } footer: { SectionNote {
                        footer(day: day)
                    } }
                }
                .portalList()
                .listStyle(.insetGrouped)
                .refreshable { await model.refresh() }
            }
            .navigationTitle("Schedule")
            .navigationDestination(for: CalendarItem.self) { item in
                CalendarItemDetailView(item: item)
            }
            .toolbar {
                if model.isMember {
                    ToolbarItem(placement: .topBarTrailing) { CardToolbarButton() }
                }
            }
        }
    }

    @ViewBuilder
    private func emptyDay(day: CalendarDay, today: CalendarDay) -> some View {
        if model.calendar.isEmpty && model.calendarState == .loading {
            HStack {
                ProgressView()
                Text("Loading the schedule…").foregroundStyle(Theme.inkSoft)
            }
        } else if model.calendar.isEmpty && model.calendarState == .failed {
            VStack(alignment: .leading, spacing: 8) {
                Text("The schedule could not be loaded.")
                    .font(.ui(.body, .semibold))
                Text("Check your connection, then try again.")
                    .foregroundStyle(Theme.inkSoft)
                Button("Try again") { Task { await model.loadCentre() } }
                    .buttonStyle(.borderless)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text(filter.isActive ? "Nothing on this day for these filters." : "Nothing on the schedule this day.")
                    .font(.ui(.body, .semibold))
                if let next = Schedule.nextDayWithItems(after: day, in: model.calendar, filter: filter) {
                    Button("Next: \(DateText.dayTitle(next, today: today))") { selected = next }
                        .buttonStyle(.borderless)
                }
                if filter.isActive {
                    Button("Show everything") { filter = ScheduleFilter() }
                        .buttonStyle(.borderless)
                }
            }
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder
    private func footer(day: CalendarDay) -> some View {
        if model.calendarState == .failed && !model.calendar.isEmpty {
            NoteBanner(text: "Showing the schedule saved on this phone. Pull down to update.",
                       systemImage: "arrow.clockwise")
        } else {
            Text("Times can change. The front desk has the final word.")
        }
    }
}

/// Today and the next eight weeks, one chip per day.
struct DayStrip: View {
    let today: CalendarDay
    let selected: CalendarDay
    let choose: (CalendarDay) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(0..<Schedule.daysAhead, id: \.self) { offset in
                        let day = today.adding(days: offset)
                        let isSelected = day == selected
                        Button { choose(day) } label: {
                            VStack(spacing: 2) {
                                Text(offset == 0 ? "Today" : String(DateText.dayNames[day.weekday].prefix(3)))
                                    .font(.ui(.caption, .semibold))
                                Text("\(day.day)")
                                    .font(.ui(.title3, .bold).monospacedDigit())
                                Text(DateText.monthName(day))
                                    .font(.ui(.caption2))
                            }
                            .foregroundStyle(isSelected ? Color.white : Theme.ink)
                            .frame(minWidth: 54)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 4)
                            .background(isSelected ? Theme.action : Theme.card,
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(isSelected ? Color.clear : Theme.rule, lineWidth: 1)
                            }
                        }
                        .buttonStyle(.plain)
                        .id(offset)
                        .accessibilityLabel("\(DateText.dayTitle(day, today: today))")
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 16)
            }
            .onAppear {
                proxy.scrollTo(max(0, today.days(until: selected)), anchor: .center)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

/// Who it is for, and what kind of thing it is.
struct FilterBar: View {
    @Binding var filter: ScheduleFilter

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Who", selection: $filter.who) {
                ForEach(ScheduleFilter.Who.allCases, id: \.self) { who in
                    Text(who.label).tag(who)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("Show sessions for")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip("All", selected: filter.category == nil) { filter.category = nil }
                    ForEach(CalendarItem.Category.allCases, id: \.self) { category in
                        chip(category.label, selected: filter.category == category) { filter.category = category }
                    }
                }
            }
        }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.ui(.subheadline, .semibold))
                .foregroundStyle(selected ? Color.white : Theme.ink)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(selected ? Theme.action : Theme.card, in: Capsule())
                .overlay(Capsule().strokeBorder(selected ? Color.clear : Theme.rule, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

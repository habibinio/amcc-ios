import EventKit
import EventKitUI
import SwiftUI
import UIKit

/// One class, swim or event: when, where, who it is for, what it costs, and
/// "Add to Calendar" (the system's own editor, so the app never reads the
/// member's calendar and needs no calendar permission).
struct CalendarItemDetailView: View {
    let item: CalendarItem
    @State var addOpen = false

    var body: some View {
        let today = CentreClock(date: AppClock.now()).today
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(item.category == .events ? "EVENT" : (item.category == .pool ? "POOL" : "CLASS"))
                        .font(.ui(.caption, .heavy))
                        .tracking(1.4)
                        .foregroundStyle(Theme.goldInk)
                    Text(item.title)
                        .font(.ui(.title2, .bold))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    AudienceLabel(audience: item.audience)
                }
                .padding(.vertical, 6)
            }

            Section {
                LabeledContent("Day", value: DateText.dayTitle(item.day, today: today))
                LabeledContent("Time", value: item.timeRangeText)
                if !item.place.isEmpty {
                    LabeledContent("Where", value: item.place)
                }
                if let price = item.price, price > 0 {
                    LabeledContent("Price", value: DateText.price(price) + " for members")
                } else if item.category != .events {
                    LabeledContent("Price", value: "Included")
                }
                if !item.instructor.isEmpty {
                    LabeledContent("With", value: item.instructor)
                }
            }

            if !item.note.isEmpty || item.category == .pool {
                Section {
                    if !item.note.isEmpty {
                        Text(item.note)
                    }
                    if item.category == .pool {
                        Text(Hours.poolNote)
                    }
                } header: { SectionLabel("Good to know") }
            }

            if item.start != nil {
                Section {
                    Button {
                        addOpen = true
                    } label: {
                        Label("Add to Calendar", systemImage: "calendar.badge.plus")
                    }
                } footer: { SectionNote {
                    Text("Times can change. The front desk has the final word.")
                } }
            }
        }
        .portalList()
        .listStyle(.insetGrouped)
        .navigationTitle(item.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .sheet(isPresented: $addOpen) {
            AddToCalendarSheet(item: item, onDone: { addOpen = false })
                .ignoresSafeArea()
        }
    }
}

/// The system's "New Event" editor, filled in. From iOS 17 it runs outside
/// the app, so the app neither asks for nor gets access to the calendar.
struct AddToCalendarSheet: UIViewControllerRepresentable {
    let item: CalendarItem
    let onDone: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onDone: onDone) }

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let store = EKEventStore()
        let event = EKEvent(eventStore: store)
        event.title = item.title
        event.location = "\(Centre.name), \(Centre.street), \(Centre.cityLine)"
        let start = Self.date(item.day, hours: item.start ?? 0)
        event.startDate = start
        event.endDate = Self.date(item.day, hours: item.end ?? ((item.start ?? 0) + 1))
        event.timeZone = Centre.timeZone
        var notes = [item.audience.label]
        if !item.place.isEmpty { notes.append(item.place) }
        if !item.note.isEmpty { notes.append(item.note) }
        event.notes = notes.joined(separator: "\n")

        let controller = EKEventEditViewController()
        controller.eventStore = store
        controller.event = event
        controller.editViewDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {}

    /// The moment `hours` after midnight on `day`, on the centre's clock.
    static func date(_ day: CalendarDay, hours: Double) -> Date {
        let whole = Int(hours)
        let minutes = Int(((hours - Double(whole)) * 60).rounded())
        let parts = DateComponents(year: day.year, month: day.month, day: day.day, hour: whole, minute: minutes)
        return Centre.calendar.date(from: parts) ?? Date()
    }

    final class Coordinator: NSObject, EKEventEditViewDelegate {
        let onDone: () -> Void

        init(onDone: @escaping () -> Void) { self.onDone = onDone }

        /// Saved or cancelled: close the sheet (SwiftUI owns the presentation).
        func eventEditViewController(_ controller: EKEventEditViewController,
                                     didCompleteWith action: EKEventEditViewAction) {
            onDone()
        }
    }
}

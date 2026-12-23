import EventKit
import SwiftUI
import UIKit

struct CapsuleEventSelection {
    let title: String
    let summary: String
}

struct EventPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let onSelect: (CapsuleEventSelection) -> Void

    @State private var eventStore = EKEventStore()
    /// Both nearest to today first.
    @State private var upcomingEvents: [EKEvent] = []
    @State private var pastEvents: [EKEvent] = []
    @State private var searchText = ""
    @State private var statusMessage: String?
    @State private var isLoading = true
    @State private var isAccessDenied = false

    var body: some View {
        NavigationStack {
            List {
                if isLoading {
                    ProgressView("Loading events…")
                } else if let statusMessage {
                    Text(statusMessage)
                        .foregroundStyle(.secondary)
                    if isAccessDenied, let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                        Link("Open Settings", destination: settingsURL)
                    }
                } else {
                    EventSection(title: "Upcoming", events: matches(in: upcomingEvents), onSelect: select)
                    EventSection(title: "Past", events: matches(in: pastEvents), onSelect: select)
                }
            }
            .searchable(text: $searchText, prompt: "Search events")
            .navigationTitle("Pick an Event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            .task {
                await loadEvents()
            }
        }
    }

    private func matches(in events: [EKEvent]) -> [EKEvent] {
        guard !searchText.isEmpty else { return events }
        return events.filter { ($0.title ?? "").localizedStandardContains(searchText) }
    }

    private func select(_ event: EKEvent) {
        let title = event.title ?? "Untitled Event"
        let dateText = event.startDate.formatted(date: .abbreviated, time: .shortened)
        onSelect(
            CapsuleEventSelection(
                title: title,
                summary: "\(title) on \(dateText)"
            )
        )
        dismiss()
    }

    private func loadEvents() async {
        isLoading = true
        statusMessage = nil
        defer { isLoading = false }

        do {
            guard try await eventStore.requestFullAccessToEvents() else {
                isAccessDenied = true
                statusMessage = "Allow calendar access in Settings to link an event."
                return
            }

            let now = Date()
            let start = Calendar.current.date(byAdding: .year, value: -1, to: now) ?? now
            let end = Calendar.current.date(byAdding: .year, value: 1, to: now) ?? now
            let predicate = eventStore.predicateForEvents(
                withStart: start, end: end, calendars: nil)
            let events = eventStore.events(matching: predicate).sorted { $0.startDate < $1.startDate }
            upcomingEvents = events.filter { $0.endDate >= now }
            pastEvents = events.filter { $0.endDate < now }.reversed()

            if events.isEmpty {
                statusMessage = "No events in the past or coming year."
            }
        } catch {
            statusMessage = "Unable to load events."
        }
    }
}

private struct EventSection: View {
    let title: LocalizedStringKey
    let events: [EKEvent]
    let onSelect: (EKEvent) -> Void

    var body: some View {
        if !events.isEmpty {
            Section(title) {
                // Occurrences of a repeating event share one identifier.
                ForEach(events, id: \.self) { event in
                    Button {
                        onSelect(event)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(event.title ?? "Untitled Event")
                                .font(.headline)
                            Text(event.startDate.formatted(date: .abbreviated, time: .shortened))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }
}

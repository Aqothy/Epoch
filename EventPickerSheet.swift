import EventKit
import SwiftUI

struct EventPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let onSelect: (EKEvent) -> Void

    @State private var events: [EKEvent] = []
    @State private var statusMessage: String?
    @State private var isLoading = true

    private let eventStore = EKEventStore()

    var body: some View {
        NavigationStack {
            List {
                if isLoading {
                    ProgressView("Loading events...")
                } else if let statusMessage {
                    Text(statusMessage)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(events, id: \.eventIdentifier) { event in
                        Button {
                            onSelect(event)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(event.title)
                                    .font(.headline)
                                Text(event.startDate.formatted(date: .abbreviated, time: .shortened))
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Pick an Event")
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

    @MainActor
    private func loadEvents() async {
        isLoading = true
        statusMessage = nil
        defer { isLoading = false }

        do {
            guard try await eventStore.requestFullAccessToEvents() else {
                statusMessage = "Calendar access was denied."
                return
            }

            let start = Date()
            let end = Calendar.current.date(byAdding: .day, value: 30, to: start) ?? start
            let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)
            events = eventStore.events(matching: predicate).sorted { $0.startDate < $1.startDate }

            if events.isEmpty {
                statusMessage = "No upcoming events found."
            }
        } catch {
            statusMessage = "Unable to load events."
        }
    }
}

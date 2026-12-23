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
    @State private var events: [EKEvent] = []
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
                    // Occurrences of a repeating event share one identifier.
                    ForEach(events, id: \.self) { event in
                        Button {
                            select(event)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(event.title ?? "Untitled Event")
                                    .font(.headline)
                                Text(
                                    event.startDate.formatted(date: .abbreviated, time: .shortened)
                                )
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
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
            let start = Calendar.current.date(byAdding: .month, value: -1, to: now) ?? now
            let end = Calendar.current.date(byAdding: .month, value: 1, to: now) ?? now
            let predicate = eventStore.predicateForEvents(
                withStart: start, end: end, calendars: nil)
            events = eventStore.events(matching: predicate).sorted { $0.startDate < $1.startDate }

            if events.isEmpty {
                statusMessage = "No events found in your calendar."
            }
        } catch {
            statusMessage = "Unable to load events."
        }
    }
}

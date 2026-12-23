import Foundation
import SwiftData

/// Permanently removes a capsule along with its media files and reminder.
enum CapsuleDeletion {
    static func delete(_ capsule: TimeCapsule, from modelContext: ModelContext) throws {
        let capsuleID = capsule.id
        let mediaURLs = capsule.resolvedAudioURLs + capsule.resolvedVideoURLs

        modelContext.delete(capsule)
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }

        mediaURLs.forEach(CapsuleMediaStorage.deleteFile(at:))
        CapsuleReminderScheduler.cancel(capsuleID: capsuleID)
    }
}

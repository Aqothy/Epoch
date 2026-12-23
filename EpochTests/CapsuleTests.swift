import CloudKit
import Foundation
import SwiftData
import Testing

@testable import Epoch

@MainActor
struct CapsuleTests {
    @Test func newDraftWaitsAYearAndCountsAsEmpty() {
        let draft = CreateCapsuleDraft()
        #expect(draft.unlockDate > .now)
        #expect(!draft.hasUserContent)
    }

    @Test func deletingACapsuleRemovesItsMedia() throws {
        let container = try ModelContainer(
            for: TimeCapsule.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        let context = container.mainContext
        let audioURL = CapsuleMediaStorage.persistentURL(
            for: "test", pathExtension: "m4a", kind: .audio)
        try Data([1]).write(to: audioURL)
        let capsule = TimeCapsule(
            title: "Test", unlockDate: .now, audioFileNames: [audioURL.lastPathComponent])
        context.insert(capsule)
        try context.save()

        try CapsuleDeletion.delete(capsule, from: context)

        #expect(try context.fetchCount(FetchDescriptor<TimeCapsule>()) == 0)
        #expect(!FileManager.default.fileExists(atPath: audioURL.path))
    }

    @Test func locationIsLeftOutOfSharesUnlessIncluded() async throws {
        let capsule = TimeCapsule(
            title: "Test", unlockDate: .now, linkedLocationName: "Home", latitude: 1, longitude: 2)

        for includesLocation in [false, true] {
            let (record, staging) = try await CapsuleShareCodec.makeRecord(
                for: capsule, recordName: UUID().uuidString, includesLocation: includesLocation)
            defer { try? FileManager.default.removeItem(at: staging) }
            #expect((record[CapsuleShareCodec.Field.latitude] != nil) == includesLocation)
            #expect((record[CapsuleShareCodec.Field.linkedLocationName] != nil) == includesLocation)
        }
    }
}

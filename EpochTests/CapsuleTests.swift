import CloudKit
import Foundation
import SwiftData
import Testing

@testable import Epoch

@MainActor
struct CapsuleTests {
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

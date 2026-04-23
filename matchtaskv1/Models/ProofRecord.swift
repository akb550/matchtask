import Foundation

// MARK: - ProofRecord
// Stores evidence submitted by provider upon task completion.
// Photo proof uses signed upload URLs; code proof is entered manually.

struct ProofRecord: Codable, Identifiable, Hashable {
    let id: UUID
    let taskId: UUID
    let slotId: UUID
    let providerId: UUID
    var proofType: ProofRequirement
    var photoStorageKey: String?
    var photoUploadedAt: Date?
    var codeEntry: String?
    var codeEnteredAt: Date?
    var submittedAt: Date
    var metadata: ProofMetadata?

    enum CodingKeys: String, CodingKey {
        case id
        case taskId = "task_id"
        case slotId = "slot_id"
        case providerId = "provider_id"
        case proofType = "proof_type"
        case photoStorageKey = "photo_storage_key"
        case photoUploadedAt = "photo_uploaded_at"
        case codeEntry = "code_entry"
        case codeEnteredAt = "code_entered_at"
        case submittedAt = "submitted_at"
        case metadata
    }
}

struct ProofMetadata: Codable, Hashable {
    var capturedLatitude: Double?
    var capturedLongitude: Double?
    var deviceTimestamp: Date?

    enum CodingKeys: String, CodingKey {
        case capturedLatitude = "captured_latitude"
        case capturedLongitude = "captured_longitude"
        case deviceTimestamp = "device_timestamp"
    }
}

import Foundation
import os

// MARK: - ProofService
// Handles proof submission: photo upload via signed URLs, code entry, and metadata.

final class ProofService {
    static let shared = ProofService()
    private let supabase = SupabaseManager.shared
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private init() {}

    // MARK: - Upload Photo Proof

    /// Uploads a photo captured in-app and creates a proof record
    func uploadPhotoProof(
        imageData: Data,
        taskId: UUID,
        slotId: UUID,
        providerId: UUID,
        metadata: ProofMetadata?,
        accessToken: String
    ) async throws -> ProofRecord {
        AppLogger.proof.debug("Uploading photo proof for task: \(taskId)")

        // Generate unique storage key
        let storageKey = "\(taskId.uuidString)/\(slotId.uuidString)/\(UUID().uuidString).jpg"

        // Upload to Supabase Storage
        var uploadRequest = supabase.storageRequest(
            bucket: AppConfig.proofStorageBucket,
            path: storageKey,
            accessToken: accessToken
        )
        uploadRequest.setValue("image/jpeg", forHTTPHeaderField: "Content-Type")
        uploadRequest.httpBody = imageData

        let (_, response) = try await URLSession.shared.data(for: uploadRequest)
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            AppLogger.proof.error("Photo upload failed")
            throw ProofError.uploadFailed
        }

        AppLogger.proof.debug("Photo uploaded to storage: \(storageKey)")

        // Create proof record
        let record = ProofRecord(
            id: UUID(),
            taskId: taskId,
            slotId: slotId,
            providerId: providerId,
            proofType: .photo,
            photoStorageKey: storageKey,
            photoUploadedAt: Date.now,
            codeEntry: nil,
            codeEnteredAt: nil,
            submittedAt: Date.now,
            metadata: metadata
        )

        return try await saveProofRecord(record, accessToken: accessToken)
    }

    // MARK: - Submit Code Proof

    func submitCodeProof(
        code: String,
        taskId: UUID,
        slotId: UUID,
        providerId: UUID,
        accessToken: String
    ) async throws -> ProofRecord {
        AppLogger.proof.debug("Submitting code proof for task: \(taskId)")

        let record = ProofRecord(
            id: UUID(),
            taskId: taskId,
            slotId: slotId,
            providerId: providerId,
            proofType: .code,
            photoStorageKey: nil,
            photoUploadedAt: nil,
            codeEntry: code,
            codeEnteredAt: Date.now,
            submittedAt: Date.now,
            metadata: nil
        )

        return try await saveProofRecord(record, accessToken: accessToken)
    }

    // MARK: - Submit Photo + Code Proof

    func submitPhotoAndCodeProof(
        imageData: Data,
        code: String,
        taskId: UUID,
        slotId: UUID,
        providerId: UUID,
        metadata: ProofMetadata?,
        accessToken: String
    ) async throws -> ProofRecord {
        AppLogger.proof.debug("Submitting photo+code proof for task: \(taskId)")

        let storageKey = "\(taskId.uuidString)/\(slotId.uuidString)/\(UUID().uuidString).jpg"

        var uploadRequest = supabase.storageRequest(
            bucket: AppConfig.proofStorageBucket,
            path: storageKey,
            accessToken: accessToken
        )
        uploadRequest.setValue("image/jpeg", forHTTPHeaderField: "Content-Type")
        uploadRequest.httpBody = imageData
        let (_, _) = try await URLSession.shared.data(for: uploadRequest)

        let record = ProofRecord(
            id: UUID(),
            taskId: taskId,
            slotId: slotId,
            providerId: providerId,
            proofType: .photoAndCode,
            photoStorageKey: storageKey,
            photoUploadedAt: Date.now,
            codeEntry: code,
            codeEnteredAt: Date.now,
            submittedAt: Date.now,
            metadata: metadata
        )

        return try await saveProofRecord(record, accessToken: accessToken)
    }

    // MARK: - Fetch Proof

    func fetchProof(taskId: UUID, slotId: UUID, accessToken: String) async throws -> ProofRecord? {
        AppLogger.proof.debug("Fetching proof for task: \(taskId), slot: \(slotId)")
        let request = supabase.request(
            path: "proof_records?task_id=eq.\(taskId.uuidString)&slot_id=eq.\(slotId.uuidString)&select=*",
            accessToken: accessToken
        )
        let (data, _) = try await URLSession.shared.data(for: request)
        let records = try decoder.decode([ProofRecord].self, from: data)
        return records.first
    }

    // MARK: - Private

    private func saveProofRecord(_ record: ProofRecord, accessToken: String) async throws -> ProofRecord {
        let body = try encoder.encode(record)
        let request = supabase.request(path: "proof_records", method: "POST", body: body, accessToken: accessToken)
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 201 else {
            AppLogger.proof.error("Failed to save proof record")
            throw ProofError.saveFailed
        }

        let records = try decoder.decode([ProofRecord].self, from: data)
        guard let saved = records.first else { throw ProofError.saveFailed }
        AppLogger.proof.debug("Proof record saved: \(saved.id)")
        return saved
    }
}

enum ProofError: LocalizedError {
    case uploadFailed
    case saveFailed
    case invalidCode
    case photoRequired
    case codeRequired

    var errorDescription: String? {
        switch self {
        case .uploadFailed: return "Failed to upload proof photo."
        case .saveFailed: return "Failed to save proof."
        case .invalidCode: return "Invalid confirmation code."
        case .photoRequired: return "Photo proof is required."
        case .codeRequired: return "Confirmation code is required."
        }
    }
}

import Foundation
import os

// MARK: - DisputeService
// Handles opening disputes, fetching dispute status, and evidence submission.
// Resolution is admin-only via backend.

final class DisputeService {
    static let shared = DisputeService()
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

    // MARK: - Open Dispute

    func openDispute(taskId: UUID, slotId: UUID, openedById: UUID, reason: String, accessToken: String) async throws -> Dispute {
        AppLogger.disputes.debug("Opening dispute for task: \(taskId), slot: \(slotId)")

        let dispute = Dispute(
            id: UUID(),
            taskId: taskId,
            slotId: slotId,
            openedById: openedById,
            reason: reason.trimmed,
            status: .open,
            resolution: nil,
            adminNotes: nil,
            resolvedById: nil,
            createdAt: Date.now,
            resolvedAt: nil
        )

        let body = try encoder.encode(dispute)
        let request = supabase.request(path: "disputes", method: "POST", body: body, accessToken: accessToken)
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 201 else {
            AppLogger.disputes.error("Open dispute failed")
            throw DisputeError.openFailed
        }

        let disputes = try decoder.decode([Dispute].self, from: data)
        guard let created = disputes.first else { throw DisputeError.openFailed }
        AppLogger.disputes.debug("Dispute opened: \(created.id)")
        return created
    }

    // MARK: - Fetch Disputes

    func fetchDisputes(userId: UUID, accessToken: String) async throws -> [Dispute] {
        AppLogger.disputes.debug("Fetching disputes for user: \(userId)")
        let request = supabase.request(
            path: "disputes?opened_by_id=eq.\(userId.uuidString)&select=*&order=created_at.desc",
            accessToken: accessToken
        )
        let (data, _) = try await URLSession.shared.data(for: request)
        return try decoder.decode([Dispute].self, from: data)
    }

    func fetchDispute(taskId: UUID, slotId: UUID, accessToken: String) async throws -> Dispute? {
        AppLogger.disputes.debug("Fetching dispute for task: \(taskId), slot: \(slotId)")
        let request = supabase.request(
            path: "disputes?task_id=eq.\(taskId.uuidString)&slot_id=eq.\(slotId.uuidString)&select=*",
            accessToken: accessToken
        )
        let (data, _) = try await URLSession.shared.data(for: request)
        let disputes = try decoder.decode([Dispute].self, from: data)
        return disputes.first
    }
}

enum DisputeError: LocalizedError {
    case openFailed
    case alreadyDisputed
    case windowExpired

    var errorDescription: String? {
        switch self {
        case .openFailed: return "Failed to open dispute."
        case .alreadyDisputed: return "A dispute already exists for this task."
        case .windowExpired: return "The dispute window has expired."
        }
    }
}

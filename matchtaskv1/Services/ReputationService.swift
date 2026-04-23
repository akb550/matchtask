import Foundation
import os

// MARK: - ReputationService
// Deterministic, server-calculated reputation scoring.
// Client reads scores; server computes them via RPC after each event.

final class ReputationService {
    static let shared = ReputationService()
    private let supabase = SupabaseManager.shared
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private init() {}

    // MARK: - Fetch Reputation

    /// Loads full reputation data for a user
    func fetchReputation(userId: UUID, accessToken: String) async throws -> ReputationData {
        AppLogger.reputation.debug("Fetching reputation for user: \(userId)")

        let request = supabase.request(
            path: "profiles?id=eq.\(userId.uuidString)&select=reputation_score,completed_tasks_count,completion_rate,on_time_rate",
            accessToken: accessToken
        )
        let (data, _) = try await URLSession.shared.data(for: request)
        let results = try decoder.decode([ReputationData].self, from: data)

        guard let rep = results.first else {
            throw ReputationError.notFound
        }

        AppLogger.reputation.debug("Reputation loaded: score=\(rep.reputationScore ?? -1), tasks=\(rep.completedTasksCount)")
        return rep
    }
}

// MARK: - ReputationData

struct ReputationData: Codable {
    var reputationScore: Double?
    var completedTasksCount: Int
    var completionRate: Double?
    var onTimeRate: Double?

    enum CodingKeys: String, CodingKey {
        case reputationScore = "reputation_score"
        case completedTasksCount = "completed_tasks_count"
        case completionRate = "completion_rate"
        case onTimeRate = "on_time_rate"
    }

    var hasReputation: Bool {
        completedTasksCount >= TaskConfig.reputationMinTasks
    }

    var scoreDisplay: String {
        guard hasReputation, let score = reputationScore else {
            return "-- / 100"
        }
        return "\(Int(score)) / 100"
    }
}

enum ReputationError: LocalizedError {
    case notFound

    var errorDescription: String? {
        switch self {
        case .notFound: return "Reputation data not found."
        }
    }
}

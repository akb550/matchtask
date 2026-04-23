import Foundation

// MARK: - AppUser
// Represents a verified user profile. Extends Supabase auth.users via the profiles table.

struct AppUser: Codable, Identifiable, Hashable {
    let id: UUID
    var email: String
    var displayName: String
    var university: String?
    var isEmailVerified: Bool
    var reputationScore: Double?
    var completedTasksCount: Int
    var completionRate: Double?
    var onTimeRate: Double?
    var createdAt: Date
    var updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case email
        case displayName = "display_name"
        case university
        case isEmailVerified = "is_email_verified"
        case reputationScore = "reputation_score"
        case completedTasksCount = "completed_tasks_count"
        case completionRate = "completion_rate"
        case onTimeRate = "on_time_rate"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    /// Whether the user has enough tasks to display a reputation score
    var hasReputation: Bool {
        completedTasksCount >= TaskConfig.reputationMinTasks
    }

    /// Formatted reputation string for display
    var reputationDisplay: String {
        guard hasReputation, let score = reputationScore else {
            return "-- / 100"
        }
        return "\(Int(score)) / 100"
    }
}

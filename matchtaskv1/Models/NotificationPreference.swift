import Foundation

// MARK: - NotificationPreference
// User-configurable notification settings for task alerts.

struct NotificationPreference: Codable, Identifiable, Hashable {
    let id: UUID
    let userId: UUID
    var minPayoutThreshold: Double
    var maxDistanceMeters: Double
    var enabledCategories: [TaskCategory]
    var workModeEnabled: Bool
    var pushEnabled: Bool
    var updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case minPayoutThreshold = "min_payout_threshold"
        case maxDistanceMeters = "max_distance_meters"
        case enabledCategories = "enabled_categories"
        case workModeEnabled = "work_mode_enabled"
        case pushEnabled = "push_enabled"
        case updatedAt = "updated_at"
    }

    /// Default preferences for a new user
    static var defaults: NotificationPreference {
        NotificationPreference(
            id: UUID(),
            userId: UUID(),
            minPayoutThreshold: 0,
            maxDistanceMeters: TaskConfig.defaultRadiusMeters,
            enabledCategories: TaskCategory.allCases,
            workModeEnabled: false,
            pushEnabled: true,
            updatedAt: Date.now
        )
    }
}

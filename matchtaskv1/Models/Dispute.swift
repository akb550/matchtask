import Foundation

// MARK: - Dispute
// Opened by creator during the 24-hour dispute window.
// Funds are frozen until admin resolution.

struct Dispute: Codable, Identifiable, Hashable {
    let id: UUID
    let taskId: UUID
    let slotId: UUID
    let openedById: UUID
    var reason: String
    var status: DisputeStatus
    var resolution: DisputeResolution?
    var adminNotes: String?
    var resolvedById: UUID?
    var createdAt: Date
    var resolvedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case taskId = "task_id"
        case slotId = "slot_id"
        case openedById = "opened_by_id"
        case reason
        case status
        case resolution
        case adminNotes = "admin_notes"
        case resolvedById = "resolved_by_id"
        case createdAt = "created_at"
        case resolvedAt = "resolved_at"
    }
}

enum DisputeStatus: String, Codable {
    case open = "open"
    case underReview = "under_review"
    case resolved = "resolved"

    var displayLabel: String {
        switch self {
        case .open: return "Open"
        case .underReview: return "Under Review"
        case .resolved: return "Resolved"
        }
    }
}

enum DisputeResolution: String, Codable {
    case creatorWins = "creator_wins"
    case providerWins = "provider_wins"

    var displayLabel: String {
        switch self {
        case .creatorWins: return "Refund to creator"
        case .providerWins: return "Paid to provider"
        }
    }
}

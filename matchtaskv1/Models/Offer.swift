import Foundation

// MARK: - Offer
// A custom payout offer from a provider to a creator on a posted task.

struct Offer: Codable, Identifiable, Hashable {
    let id: UUID
    let taskId: UUID
    let providerId: UUID
    var amount: Double
    var message: String?
    var status: OfferStatus
    var createdAt: Date
    var updatedAt: Date

    // Joined fields
    var providerDisplayName: String?
    var providerReputation: Double?
    var providerCompletionRate: Double?

    enum CodingKeys: String, CodingKey {
        case id
        case taskId = "task_id"
        case providerId = "provider_id"
        case amount
        case message
        case status
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case providerDisplayName = "provider_display_name"
        case providerReputation = "provider_reputation"
        case providerCompletionRate = "provider_completion_rate"
    }

    /// Fee breakdown at the offered amount
    var feeBreakdown: FeeBreakdown {
        FeeConfig.breakdown(providerPayout: amount)
    }
}

enum OfferStatus: String, Codable {
    case pending = "pending"
    case accepted = "accepted"
    case declined = "declined"
    case withdrawn = "withdrawn"
    case closed = "closed" // auto-closed when task is instant-accepted by someone else

    var displayLabel: String {
        switch self {
        case .pending: return "Pending"
        case .accepted: return "Accepted"
        case .declined: return "Declined"
        case .withdrawn: return "Withdrawn"
        case .closed: return "Closed"
        }
    }
}

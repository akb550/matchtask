import Foundation

// MARK: - TaskSlot
// Represents one acceptance slot in a task. Single-slot tasks have exactly one.
// Multi-slot tasks (e.g. research study with 20 participants) have N slots.

struct TaskSlot: Codable, Identifiable, Hashable {
    let id: UUID
    let taskId: UUID
    let providerId: UUID
    var state: TaskState
    var acceptedAt: Date
    var proofSubmittedAt: Date?
    var disputeWindowEndsAt: Date?
    var completedAt: Date?
    var cancelledAt: Date?
    var cancellationReason: String?

    // Joined field
    var providerDisplayName: String?
    var providerReputation: Double?

    enum CodingKeys: String, CodingKey {
        case id
        case taskId = "task_id"
        case providerId = "provider_id"
        case state
        case acceptedAt = "accepted_at"
        case proofSubmittedAt = "proof_submitted_at"
        case disputeWindowEndsAt = "dispute_window_ends_at"
        case completedAt = "completed_at"
        case cancelledAt = "cancelled_at"
        case cancellationReason = "cancellation_reason"
        case providerDisplayName = "provider_display_name"
        case providerReputation = "provider_reputation"
    }

    /// Whether the dispute window is still open
    var isInDisputeWindow: Bool {
        guard let windowEnd = disputeWindowEndsAt else { return false }
        return Date.now < windowEnd
    }

    /// Time remaining in dispute window
    var disputeTimeRemaining: TimeInterval? {
        guard let windowEnd = disputeWindowEndsAt else { return nil }
        let remaining = windowEnd.timeIntervalSince(Date.now)
        return remaining > 0 ? remaining : nil
    }
}

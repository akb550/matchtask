import Foundation

// MARK: - AppNotification
// Derived from task state changes for Notifications tab.
// Rule: No backend changes — derive from tasks.

struct AppNotification: Identifiable {
    let id: UUID
    let taskId: UUID
    let taskTitle: String
    let type: NotificationType
    /// Contextual display title — natural phrasing, no role tags
    let displayTitle: String
    let createdAt: Date
    let requiresAction: Bool

    enum NotificationType: String {
        case taskAccepted = "Task accepted"
        case offerReceived = "Offer received"
        case proofSubmitted = "Proof submitted"
        case disputeOpened = "Dispute opened"
        case disputeResolved = "Dispute resolved"
        case deadlineWarning = "Deadline warning"
        case fundsReleased = "Funds released"
    }
}

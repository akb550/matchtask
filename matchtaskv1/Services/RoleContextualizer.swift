import Foundation

// MARK: - RoleContextualizer
// Centralized contextual phrasing for task roles. Avoids static tags like "creator" or "Provider".
// Rule: Natural, conversational UI — no mechanical role labels.

enum RoleContextualizer {

    /// Contextual label when current user is the creator (posted the task)
    static func creatorContextualLabel(task: TaskItem, state: TaskState) -> String {
        switch state {
        case .posted:
            return "You posted"
        case .accepted, .proofSubmitted:
            return "Waiting for provider"
        case .pendingConfirmation:
            return "Pending confirmation"
        case .completed, .fundsReleased:
            return "Completed"
        case .cancelled:
            return "You cancelled"
        case .disputed:
            return "You opened dispute"
        case .resolved, .refunded:
            return "Resolved"
        }
    }

    /// Contextual label when current user is the provider (accepted the task)
    static func providerContextualLabel(task: TaskItem, state: TaskState) -> String {
        switch state {
        case .posted:
            return "You accepted" // Shouldn't normally show; provider implies accepted
        case .accepted:
            return "You accepted"
        case .proofSubmitted:
            return "You submitted proof"
        case .pendingConfirmation:
            return "Waiting for creator"
        case .completed, .fundsReleased:
            return "Completed"
        case .cancelled:
            return "You cancelled"
        case .disputed:
            return "Dispute opened"
        case .resolved, .refunded:
            return "Resolved"
        }
    }

    /// Contextual label when viewing someone else's task (not involved)
    static func viewerContextualLabel(task: TaskItem, creatorDisplayName: String?) -> String {
        if let name = creatorDisplayName, !name.isEmpty {
            return "Posted by \(name)"
        }
        return "Looking for provider"
    }

    /// Primary contextual label for task cards, headers, activity list.
    /// - Parameters:
    ///   - task: The task
    ///   - userId: Current user ID
    ///   - providerTaskIds: Set of task IDs where user has accepted as provider
    ///   - hasPendingOffer: Whether user has pending offer on this task
    static func contextualLabel(
        task: TaskItem,
        userId: UUID,
        providerTaskIds: Set<UUID>,
        hasPendingOffer: Bool = false
    ) -> String {
        let isCreator = task.creatorId == userId
        let isProvider = providerTaskIds.contains(task.id)

        if isCreator {
            return creatorContextualLabel(task: task, state: task.state)
        }
        if isProvider {
            return providerContextualLabel(task: task, state: task.state)
        }
        if hasPendingOffer {
            return "You offered"
        }
        return viewerContextualLabel(task: task, creatorDisplayName: task.creatorDisplayName)
    }

    /// Short label for compact contexts (e.g. activity list subtitle)
    static func shortContextualLabel(
        task: TaskItem,
        userId: UUID,
        providerTaskIds: Set<UUID>
    ) -> String {
        if task.creatorId == userId {
            return "You posted"
        }
        if providerTaskIds.contains(task.id) {
            return "You accepted"
        }
        return "Posted by \(task.creatorDisplayName ?? "someone")"
    }
}

import Foundation

// MARK: - TaskClassificationHelpers
// Centralized task state classification to prevent bugs and ensure consistency.
// All Activity, Home "Your Tasks", and money logic MUST use these helpers.
// Rule: Avoid duplication, centralize logic.

/// Centralized classification for task lifecycle segments.
/// Fixes bug: expired posted tasks were incorrectly in Pending (no funds captured).
enum TaskClassificationHelpers {

    // MARK: - Active
    /// Tasks that are in progress or open for the user.
    /// - Accepted / In Progress (not expired)
    /// - User posted that are open and not expired
    /// - User has pending offer on posted task (Offered) — not expired
    static func isActive(_ task: TaskItem, userId: UUID, offeredTaskIds: Set<UUID> = []) -> Bool {
        switch task.state {
        case .accepted, .proofSubmitted:
            // In-progress tasks: must not be expired
            return !task.completeByDeadline.isExpired
        case .posted:
            // User's posted task still open: creator and not expired
            if task.creatorId == userId && !task.completeByDeadline.isExpired { return true }
            // User has pending offer (Offered): show in Active until expired
            if offeredTaskIds.contains(task.id) && !task.completeByDeadline.isExpired { return true }
            return false
        default:
            return false
        }
    }

    // MARK: - Pending
    /// Funds awaiting confirmation or dispute resolution.
    /// - Proof submitted within 24h dispute window
    /// - Disputed (open disputes only)
    /// EXCLUDES: Expired tasks that were never accepted (no funds captured).
    static func isPending(_ task: TaskItem, userId: UUID) -> Bool {
        switch task.state {
        case .pendingConfirmation:
            return true // Proof submitted, awaiting creator confirmation
        case .disputed:
            return true // Open dispute
        case .posted:
            // BUG FIX: Posted tasks should NEVER be in Pending.
            // Expired posted = no acceptance = no funds. Must go to Past.
            return false
        default:
            return false
        }
    }

    // MARK: - Past
    /// Completed, released, refunded, cancelled, or expired without acceptance.
    /// Includes: expired posted tasks where user had pending offer (offer never accepted/declined).
    static func isPast(_ task: TaskItem, userId: UUID, offeredTaskIds: Set<UUID> = []) -> Bool {
        switch task.state {
        case .completed, .fundsReleased, .refunded, .cancelled:
            return true
        case .resolved:
            return true // Dispute resolved (terminal)
        case .posted:
            // Expired without acceptance → Past (includes expired offered tasks)
            return task.completeByDeadline.isExpired
        case .accepted, .proofSubmitted:
            // Expired in-progress tasks → Past
            return task.completeByDeadline.isExpired
        default:
            return false
        }
    }

    // MARK: - Dispute
    /// All disputed tasks (open + resolved). Shown in Disputes tab.
    static func isDispute(_ task: TaskItem, userId: UUID) -> Bool {
        task.state == .disputed || task.state == .resolved
    }

    // MARK: - Your Task
    /// Tasks the user is involved in for "Your Tasks" and Activity Active:
    /// - User posted (open or accepted)
    /// - User accepted as provider
    /// - User has pending offer (Offered)
    /// - providerTaskIds: Set of task IDs where user has accepted as provider (from fetchMyTasks role:.provider)
    static func isYourTask(_ task: TaskItem, userId: UUID, providerTaskIds: Set<UUID>, offeredTaskIds: Set<UUID> = []) -> Bool {
        let userIsCreator = task.creatorId == userId
        let userIsProvider = providerTaskIds.contains(task.id)
        let userHasOffer = offeredTaskIds.contains(task.id)
        return userIsCreator || userIsProvider || userHasOffer
    }

    /// Tasks that qualify for "Your Tasks" floating section: isYourTask AND isActive.
    static func qualifiesForYourTasks(_ task: TaskItem, userId: UUID, providerTaskIds: Set<UUID>, offeredTaskIds: Set<UUID> = []) -> Bool {
        isYourTask(task, userId: userId, providerTaskIds: providerTaskIds, offeredTaskIds: offeredTaskIds)
            && isActive(task, userId: userId, offeredTaskIds: offeredTaskIds)
    }

    /// Convenience: classify task into segment for Activity tab.
    static func segment(for task: TaskItem, userId: UUID, providerTaskIds: Set<UUID>, offeredTaskIds: Set<UUID> = []) -> ActivitySegment? {
        if isDispute(task, userId: userId) { return .disputes }
        if isPending(task, userId: userId) { return .pending }
        if isActive(task, userId: userId, offeredTaskIds: offeredTaskIds) { return .active }
        if isPast(task, userId: userId, offeredTaskIds: offeredTaskIds) { return .past }
        return nil
    }
}

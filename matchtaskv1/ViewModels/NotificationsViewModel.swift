import Foundation
import os

// MARK: - NotificationsViewModel
// Derives notifications from user's tasks. No dedicated backend table.
// Rule: Modular, uses TaskService.

@Observable
final class NotificationsViewModel {
    var notifications: [AppNotification] = []
    var filteredNotifications: [AppNotification] = []
    var filterAll = true  // true = All, false = Action Needed
    var isLoading = false
    var errorMessage: String?
    var selectedTaskId: UUID?

    private let taskService = TaskService.shared

    func loadNotifications(userId: UUID, accessToken: String) async {
        isLoading = true
        AppLogger.general.debug("NotificationsVM: loading for \(userId)")

        do {
            async let creatorTasks = taskService.fetchMyTasks(userId: userId, role: .creator, accessToken: accessToken)
            async let providerTasks = taskService.fetchMyTasks(userId: userId, role: .provider, accessToken: accessToken)

            let creator = try await creatorTasks
            let provider = try await providerTasks
            var seen = Set<UUID>()
            var all: [TaskItem] = []
            for t in creator + provider {
                if seen.insert(t.id).inserted { all.append(t) }
            }

            let derived = all.flatMap { task -> [AppNotification] in
                deriveNotifications(from: task, userId: userId)
            }
            .sorted { $0.createdAt > $1.createdAt }
            self.notifications = derived

            applyFilter()
            AppLogger.general.debug("NotificationsVM: loaded \(derived.count) notifications")
        } catch {
            AppLogger.general.error("NotificationsVM: load failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func applyFilter() {
        if filterAll {
            filteredNotifications = notifications
        } else {
            filteredNotifications = notifications.filter { $0.requiresAction }
        }
    }

    private func deriveNotifications(from task: TaskItem, userId: UUID) -> [AppNotification] {
        var result: [AppNotification] = []
        let isCreator = task.creatorId == userId

        switch task.state {
        case .accepted, .proofSubmitted:
            result.append(AppNotification(
                id: UUID(),
                taskId: task.id,
                taskTitle: task.title,
                type: .taskAccepted,
                displayTitle: isCreator ? "Someone accepted your task" : "You accepted this task",
                createdAt: task.updatedAt,
                requiresAction: isCreator
            ))
        case .pendingConfirmation:
            result.append(AppNotification(
                id: UUID(),
                taskId: task.id,
                taskTitle: task.title,
                type: .proofSubmitted,
                displayTitle: isCreator ? "Proof submitted — confirm completion" : "You submitted proof",
                createdAt: task.updatedAt,
                requiresAction: isCreator
            ))
        case .disputed:
            result.append(AppNotification(
                id: UUID(),
                taskId: task.id,
                taskTitle: task.title,
                type: .disputeOpened,
                displayTitle: "Dispute opened",
                createdAt: task.updatedAt,
                requiresAction: true
            ))
        case .resolved:
            result.append(AppNotification(
                id: UUID(),
                taskId: task.id,
                taskTitle: task.title,
                type: .disputeResolved,
                displayTitle: "Dispute resolved",
                createdAt: task.updatedAt,
                requiresAction: false
            ))
        case .fundsReleased:
            result.append(AppNotification(
                id: UUID(),
                taskId: task.id,
                taskTitle: task.title,
                type: .fundsReleased,
                displayTitle: isCreator ? "Your task was confirmed" : "Funds released to you",
                createdAt: task.updatedAt,
                requiresAction: false
            ))
        case .posted:
            if task.completeByDeadline.isUrgent {
                result.append(AppNotification(
                    id: UUID(),
                    taskId: task.id,
                    taskTitle: task.title,
                    type: .deadlineWarning,
                    displayTitle: "Deadline approaching",
                    createdAt: task.updatedAt,
                    requiresAction: true
                ))
            }
        default:
            break
        }
        return result
    }
}

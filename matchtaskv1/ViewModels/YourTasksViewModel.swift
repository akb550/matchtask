import Foundation
import os

// MARK: - YourTasksViewModel
// Drives "Your Tasks" floating section. Uses TaskClassificationHelpers.qualifiesForYourTasks.
// Rule: Centralized classification.

@Observable
final class YourTasksViewModel {
    var tasks: [TaskItem] = []
    var providerTaskIds: Set<UUID> = []
    var offeredTaskIds: Set<UUID> = []
    var isLoading = false
    var isCollapsed = false
    var expandedTask: TaskItem?
    var errorMessage: String?

    private let taskService = TaskService.shared

    /// Load tasks that qualify for "Your Tasks" (isYourTask + isActive), including offered tasks
    func loadYourTasks(userId: UUID, accessToken: String) async {
        isLoading = true
        AppLogger.tasks.debug("YourTasksVM: loading your tasks for \(userId)")

        do {
            async let creatorTasks = taskService.fetchMyTasks(userId: userId, role: .creator, accessToken: accessToken)
            async let providerTasks = taskService.fetchMyTasks(userId: userId, role: .provider, accessToken: accessToken)
            async let pendingOffers = taskService.fetchUserPendingOffers(providerId: userId, accessToken: accessToken)

            let creator = try await creatorTasks
            let provider = try await providerTasks
            let offers = try await pendingOffers
            let providerIds = Set(provider.map(\.id))
            let offeredIds = Set(offers.map(\.taskId))
            self.providerTaskIds = providerIds
            self.offeredTaskIds = offeredIds

            var seen = Set<UUID>()
            var all: [TaskItem] = []
            for t in creator + provider {
                if seen.insert(t.id).inserted {
                    all.append(t)
                }
            }

            // Include tasks where user has pending offer
            for taskId in offeredIds where !seen.contains(taskId) {
                if let task = try? await taskService.fetchTask(id: taskId, accessToken: accessToken) {
                    seen.insert(taskId)
                    all.append(task)
                }
            }

            let qualifying = all.filter { TaskClassificationHelpers.qualifiesForYourTasks($0, userId: userId, providerTaskIds: providerIds, offeredTaskIds: offeredIds) }
            self.tasks = qualifying
            AppLogger.tasks.debug("YourTasksVM: loaded \(qualifying.count) qualifying tasks")
        } catch {
            AppLogger.tasks.error("YourTasksVM: load failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    /// Returns contextual label for display (no static role tags)
    func contextualLabel(for task: TaskItem, userId: UUID, hasPendingOffer: Bool = false) -> String {
        RoleContextualizer.contextualLabel(
            task: task,
            userId: userId,
            providerTaskIds: providerTaskIds,
            hasPendingOffer: hasPendingOffer
        )
    }

    /// Returns TaskRole for task viewer (Creator, Provider, or Viewer for offered tasks)
    func userRole(for task: TaskItem, userId: UUID) -> TaskRole {
        if task.creatorId == userId { return .creator }
        if providerTaskIds.contains(task.id) { return .provider }
        return .viewer
    }
}

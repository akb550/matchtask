import Foundation
import os

// MARK: - TaskDetailCache
// Shared cache for task detail view models. Prevents refetch on every render.
// Used by 80% carousel to load each task ONCE and reuse across swipes.
// Rule: Avoid .task loops and computed arrays that reinitialize view models.

@Observable
final class TaskDetailCache {
    static let shared = TaskDetailCache()

    /// Cached view models keyed by task ID. Persists across carousel swipes.
    private var cache: [UUID: TaskDetailViewModel] = [:]

    /// In-flight load tracking to prevent duplicate fetches
    private var loadingIds: Set<UUID> = []

    private let taskService = TaskService.shared

    /// Returns existing view model or creates and loads one. Fetches ONCE per task ID.
    func getOrLoad(
        taskId: UUID,
        userId: UUID,
        accessToken: String
    ) async -> TaskDetailViewModel {
        // Return cached if already loaded
        if let existing = cache[taskId], existing.task != nil {
            AppLogger.tasks.debug("TaskDetailCache: hit for \(taskId)")
            return existing
        }

        // Return existing VM if load in progress (avoids duplicate fetch)
        if let existing = cache[taskId], loadingIds.contains(taskId) {
            AppLogger.tasks.debug("TaskDetailCache: load in progress for \(taskId)")
            return existing
        }

        // Create or reuse VM
        let vm: TaskDetailViewModel
        if let existing = cache[taskId] {
            vm = existing
        } else {
            vm = TaskDetailViewModel()
            cache[taskId] = vm
        }

        // Skip fetch if we have initial task and VM already has data
        if vm.task != nil {
            return vm
        }

        // Fetch once
        loadingIds.insert(taskId)
        AppLogger.tasks.debug("TaskDetailCache: loading \(taskId)")

        await vm.loadTaskDetail(taskId: taskId, userId: userId, accessToken: accessToken)
        await vm.fetchOffers(accessToken: accessToken)

        loadingIds.remove(taskId)
        AppLogger.tasks.debug("TaskDetailCache: loaded \(taskId)")

        return vm
    }

    /// Returns cached VM if available, nil otherwise. Does not trigger load.
    func getCached(taskId: UUID) -> TaskDetailViewModel? {
        cache[taskId]
    }

    /// Invalidates cache for a task (e.g. after state change). Caller can trigger reload.
    func invalidate(taskId: UUID) {
        cache.removeValue(forKey: taskId)
        loadingIds.remove(taskId)
    }

    /// Prefetch view models for current, next, and previous task IDs
    func prefetch(ids: [UUID], userId: UUID, accessToken: String) async {
        for id in ids.prefix(3) {
            _ = await getOrLoad(taskId: id, userId: userId, accessToken: accessToken)
        }
    }
}

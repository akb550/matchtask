import Foundation
import os

// MARK: - FeedViewModel
// Drives the home feed: fetching, filtering, sorting, and work mode.

@Observable
final class FeedViewModel {
    // Feed data
    var tasks: [TaskItem] = []
    var pendingOfferTaskIds: Set<UUID> = []
    var isLoading = false
    var errorMessage: String?

    // Filter state
    var selectedCategory: TaskCategory?
    var minPayout: Double?
    var selectedLocationType: TaskLocationType?
    var sortBy: FeedSortOption = .newest

    // Work mode
    var workModeEnabled = false

    // Sheet state
    var showFilters = false
    var showPostTask = false
    var selectedTask: TaskItem?

    private let taskService = TaskService.shared

    // MARK: - Load Feed

    func loadFeed(accessToken: String, excludeCreatorId: UUID? = nil, providerId: UUID? = nil) async {
        isLoading = true
        errorMessage = nil
        AppLogger.tasks.debug("FeedViewModel: loading feed — sort: \(self.sortBy.rawValue), workMode: \(self.workModeEnabled)")

        do {
            // Fetch user's pending offers to show "Offered" state on cards
            if let providerId {
                do {
                    let offers = try await taskService.fetchUserPendingOffers(providerId: providerId, accessToken: accessToken)
                    pendingOfferTaskIds = Set(offers.map(\.taskId))
                } catch {
                    AppLogger.tasks.error("FeedViewModel: fetch pending offers failed — \(error.localizedDescription)")
                    pendingOfferTaskIds = []
                }
            }

            var fetchedTasks = try await taskService.fetchFeed(
                accessToken: accessToken,
                category: selectedCategory,
                minPayout: workModeEnabled ? max(minPayout ?? 0, 10) : minPayout,
                locationType: selectedLocationType,
                sortBy: sortBy
            )

            // Filter expired tasks client-side
            fetchedTasks = fetchedTasks.filter { !$0.completeByDeadline.isExpired }

            // Filter full tasks
            fetchedTasks = fetchedTasks.filter { !$0.isFull }

            // Exclude user's posted tasks — they appear in Your Tasks only
            if let creatorId = excludeCreatorId {
                fetchedTasks = fetchedTasks.filter { $0.creatorId != creatorId }
            }

            tasks = fetchedTasks
            AppLogger.tasks.debug("FeedViewModel: loaded \(fetchedTasks.count) tasks")
        } catch {
            AppLogger.tasks.error("FeedViewModel: feed load failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    // MARK: - Accept Task

    func acceptTask(_ task: TaskItem, providerId: UUID, accessToken: String) async -> Bool {
        AppLogger.tasks.debug("FeedViewModel: accepting task \(task.id)")
        do {
            _ = try await taskService.acceptTask(
                taskId: task.id,
                providerId: providerId,
                accessToken: accessToken
            )
            AppLogger.tasks.debug("FeedViewModel: task accepted successfully")
            await loadFeed(accessToken: accessToken, excludeCreatorId: providerId, providerId: providerId)
            return true
        } catch {
            AppLogger.tasks.error("FeedViewModel: accept failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
            return false
        }
    }

    // MARK: - Submit Offer

    func submitOffer(_ task: TaskItem, amount: Double, providerId: UUID, accessToken: String) async -> Bool {
        AppLogger.tasks.debug("FeedViewModel: submitting offer \(amount) for task \(task.id)")
        do {
            try await taskService.createOffer(
                taskId: task.id,
                providerId: providerId,
                amount: amount,
                message: nil,
                accessToken: accessToken
            )
            AppLogger.tasks.debug("FeedViewModel: offer submitted successfully")
            await loadFeed(accessToken: accessToken, excludeCreatorId: providerId, providerId: providerId)
            return true
        } catch {
            AppLogger.tasks.error("FeedViewModel: offer failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
            return false
        }
    }

    // MARK: - Clear Filters

    func clearFilters() {
        selectedCategory = nil
        minPayout = nil
        selectedLocationType = nil
        sortBy = .newest
        AppLogger.tasks.debug("FeedViewModel: filters cleared")
    }

    /// Whether any filters are active
    var hasActiveFilters: Bool {
        selectedCategory != nil || minPayout != nil || selectedLocationType != nil || sortBy != .newest
    }
}

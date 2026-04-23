import Foundation
import os

// MARK: - ActivityViewModel
// Manages task history, money status, activity sections.
// Uses TaskClassificationHelpers — fixes bug: expired posted tasks in Pending.
// Rule: Centralized classification.

@Observable
final class ActivityViewModel {
    var activeTasks: [TaskItem] = []
    var pendingTasks: [TaskItem] = []
    var pastTasks: [TaskItem] = []
    var disputedTasks: [TaskItem] = []
    var offeredTaskIds: Set<UUID> = []

    var payments: [PaymentRecord] = []

    var selectedSegment: ActivitySegment = .active
    var isLoading = false
    var errorMessage: String?
    var selectedTask: TaskItem?

    private var providerTaskIds: Set<UUID> = []
    private let taskService = TaskService.shared

    // MARK: - Load Activity

    func loadActivity(userId: UUID, accessToken: String) async {
        isLoading = true
        AppLogger.tasks.debug("ActivityVM: loading activity for user \(userId)")

        var active: [TaskItem] = []
        var pending: [TaskItem] = []
        var past: [TaskItem] = []
        var disputed: [TaskItem] = []

        do {
            async let creatorTasks = taskService.fetchMyTasks(userId: userId, role: .creator, accessToken: accessToken)
            async let providerTasks = taskService.fetchMyTasks(userId: userId, role: .provider, accessToken: accessToken)
            async let paymentsFetch = MockPaymentService.shared.fetchUserPayments(userId: userId, accessToken: accessToken)
            async let pendingOffers = taskService.fetchUserPendingOffers(providerId: userId, accessToken: accessToken)

            let allCreator = try await creatorTasks
            let allProvider = try await providerTasks
            self.payments = try await paymentsFetch
            self.providerTaskIds = Set(allProvider.map(\.id))
            let offers = try await pendingOffers
            self.offeredTaskIds = Set(offers.map(\.taskId))

            var seen = Set<UUID>()
            var allTasks: [TaskItem] = []
            for task in allCreator + allProvider {
                if seen.insert(task.id).inserted {
                    allTasks.append(task)
                }
            }

            // Include tasks where user has pending offer (offered but not yet accepted by creator)
            let offeredTaskIds = Set(offers.map(\.taskId))
            for taskId in offeredTaskIds where !seen.contains(taskId) {
                if let task = try? await taskService.fetchTask(id: taskId, accessToken: accessToken) {
                    seen.insert(taskId)
                    allTasks.append(task)
                }
            }

            // Use centralized classification — expired posted tasks go to Past, NOT Pending
            // Offered tasks: active if not expired, past if expired
            active = allTasks.filter { [userId] task in TaskClassificationHelpers.isActive(task, userId: userId, offeredTaskIds: offeredTaskIds) }
            pending = allTasks.filter { [userId] task in TaskClassificationHelpers.isPending(task, userId: userId) }
            past = allTasks.filter { [userId] task in TaskClassificationHelpers.isPast(task, userId: userId, offeredTaskIds: offeredTaskIds) }
            disputed = allTasks.filter { [userId] task in TaskClassificationHelpers.isDispute(task, userId: userId) }

            AppLogger.tasks.debug("ActivityVM: loaded — active: \(active.count), pending: \(pending.count), past: \(past.count), disputes: \(disputed.count)")
        } catch {
            AppLogger.tasks.error("ActivityVM: load failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }

        self.activeTasks = active
        self.pendingTasks = pending
        self.pastTasks = past
        self.disputedTasks = disputed
        isLoading = false
    }

    // MARK: - Money Aggregates
    // Pending = only funds awaiting confirmation/dispute resolution (captured)
    // Expired unaccepted tasks never affect Pending (no capture occurred)

    var pendingAmount: Double {
        payments
            .filter { $0.status == .captured }
            .reduce(0) { $0 + $1.providerPayout }
    }

    var releasedAmount: Double {
        payments
            .filter { $0.status == .released }
            .reduce(0) { $0 + $1.providerPayout }
    }

    var refundedAmount: Double {
        payments
            .filter { $0.status == .refunded }
            .reduce(0) { $0 + $1.totalCharged }
    }

    var totalFeesAsPaid: Double {
        payments
            .filter { $0.type == .capture }
            .reduce(0) { $0 + $1.platformFee + $1.processingFee }
    }

    var currentSegmentTasks: [TaskItem] {
        switch selectedSegment {
        case .active: return activeTasks
        case .pending: return pendingTasks
        case .past: return pastTasks
        case .disputes: return disputedTasks
        }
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
}

import Foundation
import os

// MARK: - TaskDetailViewModel
// Manages task detail state: fetching task data, proof, chat, offers, and actions.

@Observable
final class TaskDetailViewModel {
    // Data
    var task: TaskItem?
    var slots: [TaskSlot] = []
    var offers: [Offer] = []
    var messages: [ChatMessage] = []
    var proofRecord: ProofRecord?
    var dispute: Dispute?

    // The current user's slot (if they're a provider)
    var mySlot: TaskSlot?

    // UI state
    var isLoading = false
    var errorMessage: String?
    var showProofSubmission = false
    var showDisputeSheet = false
    var showCancelConfirmation = false
    var showConfirmCompletion = false

    // Chat input
    var chatInput = ""

    private let taskService = TaskService.shared
    private let chatService = ChatService.shared
    private let disputeService = DisputeService.shared
    private let proofService = ProofService.shared

    // MARK: - Load All Data

    func loadTaskDetail(taskId: UUID, userId: UUID, accessToken: String) async {
        isLoading = true
        AppLogger.tasks.debug("TaskDetailVM: loading detail for task \(taskId)")

        do {
            // Fetch task, slots, and messages concurrently
            async let taskFetch = taskService.fetchTask(id: taskId, accessToken: accessToken)
            async let slotsFetch = taskService.fetchSlots(taskId: taskId, accessToken: accessToken)
            async let messagesFetch = chatService.fetchMessages(taskId: taskId, accessToken: accessToken)

            task = try await taskFetch
            slots = try await slotsFetch
            messages = try await messagesFetch

            // Find current user's slot if they are a provider
            mySlot = slots.first { $0.providerId == userId }

            // Load proof if slot exists
            if let slot = mySlot {
                proofRecord = try await proofService.fetchProof(taskId: taskId, slotId: slot.id, accessToken: accessToken)
            }

            // Load dispute if in dispute state
            if task?.state == .disputed || task?.state == .pendingConfirmation, let slot = slots.first {
                dispute = try await disputeService.fetchDispute(taskId: taskId, slotId: slot.id, accessToken: accessToken)
            }

            AppLogger.tasks.debug("TaskDetailVM: loaded — state: \(self.task?.state.rawValue ?? "nil"), slots: \(self.slots.count)")
        } catch {
            AppLogger.tasks.error("TaskDetailVM: load failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    // MARK: - Role Helpers

    func isCreator(userId: UUID) -> Bool {
        task?.creatorId == userId
    }

    func isProvider(userId: UUID) -> Bool {
        mySlot?.providerId == userId
    }

    func userRole(userId: UUID) -> TaskRole? {
        if isCreator(userId: userId) { return .creator }
        if isProvider(userId: userId) { return .provider }
        return nil
    }

    /// True if current user has a pending offer on this task
    func hasPendingOfferFromUser(userId: UUID) -> Bool {
        offers.contains { $0.providerId == userId && $0.status == .pending }
    }

    // MARK: - Accept Task

    func acceptTask(providerId: UUID, accessToken: String) async {
        guard let taskId = task?.id else { return }
        AppLogger.tasks.debug("TaskDetailVM: accepting task \(taskId)")

        do {
            let slot = try await taskService.acceptTask(taskId: taskId, providerId: providerId, accessToken: accessToken)
            mySlot = slot
            await loadTaskDetail(taskId: taskId, userId: providerId, accessToken: accessToken)
        } catch {
            AppLogger.tasks.error("TaskDetailVM: accept failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Cancel Task

    func cancelTask(reason: String, accessToken: String) async {
        guard let taskId = task?.id else { return }
        AppLogger.tasks.debug("TaskDetailVM: cancelling task \(taskId)")

        do {
            try await taskService.cancelTask(taskId: taskId, reason: reason, accessToken: accessToken)
            task?.state = .cancelled
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Confirm Completion (Creator)

    func confirmCompletion(accessToken: String) async {
        guard let taskId = task?.id else { return }
        AppLogger.tasks.debug("TaskDetailVM: confirming completion for task \(taskId)")

        // This would call an RPC function to transition state
        // For now, update local state
        task?.state = .completed
    }

    // MARK: - Send Chat Message

    func sendMessage(senderId: UUID, accessToken: String) async {
        guard !chatInput.trimmed.isEmpty, let taskId = task?.id else { return }
        AppLogger.chat.debug("TaskDetailVM: sending message for task \(taskId)")

        do {
            let message = try await chatService.sendMessage(
                taskId: taskId,
                senderId: senderId,
                body: chatInput.trimmed,
                accessToken: accessToken
            )
            messages.append(message)
            chatInput = ""
        } catch {
            AppLogger.chat.error("TaskDetailVM: send message failed — \(error.localizedDescription)")
        }
    }

    // MARK: - Open Dispute

    func openDispute(reason: String, userId: UUID, accessToken: String) async {
        guard let taskId = task?.id, let slotId = mySlot?.id ?? slots.first?.id else { return }
        AppLogger.disputes.debug("TaskDetailVM: opening dispute for task \(taskId)")

        do {
            dispute = try await disputeService.openDispute(
                taskId: taskId,
                slotId: slotId,
                openedById: userId,
                reason: reason,
                accessToken: accessToken
            )
            task?.state = .disputed
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Submit Offer

    func submitOffer(amount: Double, providerId: UUID, accessToken: String) async {
        guard let taskId = task?.id else { return }
        AppLogger.tasks.debug("TaskDetailVM: submitting offer \(amount) for task \(taskId)")

        do {
            try await taskService.createOffer(
                taskId: taskId,
                providerId: providerId,
                amount: amount,
                message: nil,
                accessToken: accessToken
            )
            await fetchOffers(accessToken: accessToken)
            await loadTaskDetail(taskId: taskId, userId: providerId, accessToken: accessToken)
        } catch {
            AppLogger.tasks.error("TaskDetailVM: offer failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Fetch Offers

    func fetchOffers(accessToken: String) async {
        guard let taskId = task?.id else { return }
        AppLogger.tasks.debug("TaskDetailVM: fetching offers for task \(taskId)")

        let request = SupabaseManager.shared.request(
            path: "offers?task_id=eq.\(taskId.uuidString)&select=*&order=created_at.desc",
            accessToken: accessToken
        )

        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            offers = try decoder.decode([Offer].self, from: data)
            AppLogger.tasks.debug("TaskDetailVM: loaded \(self.offers.count) offers")
        } catch {
            AppLogger.tasks.error("TaskDetailVM: fetch offers failed — \(error.localizedDescription)")
        }
    }

    // MARK: - Accept Offer (Creator)
    /// Creator accepts a provider's offer via accept_offer RPC (atomic: offer + task + slot).
    func acceptOffer(_ offer: Offer, accessToken: String) async {
        guard let taskId = task?.id else { return }
        AppLogger.tasks.debug("TaskDetailVM: creator accepting offer \(offer.id) for task \(taskId)")

        do {
            _ = try await taskService.acceptOffer(offerId: offer.id, accessToken: accessToken)

            // Refresh task and offers; invalidate cache so lists update
            if let userId = task?.creatorId {
                TaskDetailCache.shared.invalidate(taskId: taskId)
                await loadTaskDetail(taskId: taskId, userId: userId, accessToken: accessToken)
                await fetchOffers(accessToken: accessToken)
            }
            AppLogger.tasks.debug("TaskDetailVM: offer accepted, task assigned")
        } catch {
            AppLogger.tasks.error("TaskDetailVM: accept offer failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Decline Offer (Creator)
    func declineOffer(_ offer: Offer, accessToken: String) async {
        guard task?.id != nil else { return }
        AppLogger.tasks.debug("TaskDetailVM: creator declining offer \(offer.id)")

        do {
            let body = try JSONEncoder().encode(["status": OfferStatus.declined.rawValue])
            let request = SupabaseManager.shared.request(
                path: "offers?id=eq.\(offer.id.uuidString)",
                method: "PATCH",
                body: body,
                accessToken: accessToken
            )
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                AppLogger.tasks.error("TaskDetailVM: offer decline PATCH failed")
                errorMessage = "Failed to decline offer"
                return
            }

            // Refresh offers
            await fetchOffers(accessToken: accessToken)
            AppLogger.tasks.debug("TaskDetailVM: offer declined")
        } catch {
            AppLogger.tasks.error("TaskDetailVM: decline offer failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }
    }
}

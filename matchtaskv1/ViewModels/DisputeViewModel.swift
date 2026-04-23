import Foundation
import os

// MARK: - DisputeViewModel
// Manages the user's dispute history.

@Observable
final class DisputeViewModel {
    var disputes: [Dispute] = []
    var isLoading = false
    var errorMessage: String?

    private let disputeService = DisputeService.shared

    func loadDisputes(userId: UUID, accessToken: String) async {
        isLoading = true
        AppLogger.disputes.debug("DisputeVM: loading disputes for user \(userId)")

        do {
            disputes = try await disputeService.fetchDisputes(userId: userId, accessToken: accessToken)
            AppLogger.disputes.debug("DisputeVM: loaded \(self.disputes.count) disputes")
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }
}

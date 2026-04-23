import Foundation
import os

// MARK: - ProfileViewModel
// Manages profile display, reputation data, and settings.

@Observable
final class ProfileViewModel {
    var reputation: ReputationData?
    var notificationPrefs: NotificationPreference?
    var isLoading = false
    var errorMessage: String?

    // Sheet state
    var showSettings = false
    var showNotificationPrefs = false
    var showPaymentSetup = false

    private let reputationService = ReputationService.shared
    private let notificationService = NotificationService.shared

    // MARK: - Load Profile Data

    func loadProfile(userId: UUID, accessToken: String) async {
        isLoading = true
        AppLogger.general.debug("ProfileVM: loading profile for \(userId)")

        do {
            async let repFetch = reputationService.fetchReputation(userId: userId, accessToken: accessToken)
            async let prefsFetch = notificationService.fetchPreferences(userId: userId, accessToken: accessToken)

            reputation = try await repFetch
            notificationPrefs = try await prefsFetch

            AppLogger.general.debug("ProfileVM: profile loaded — rep: \(self.reputation?.scoreDisplay ?? "none")")
        } catch {
            AppLogger.general.error("ProfileVM: load failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    // MARK: - Update Notification Preferences

    func saveNotificationPrefs(accessToken: String) async {
        guard let prefs = notificationPrefs else { return }
        AppLogger.general.debug("ProfileVM: saving notification preferences")

        do {
            try await notificationService.updatePreferences(prefs, accessToken: accessToken)
            AppLogger.general.debug("ProfileVM: preferences saved")
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

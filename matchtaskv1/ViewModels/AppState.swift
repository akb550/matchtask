import Foundation
import os

// MARK: - AppState
// Global observable state shared via @Environment throughout the app.
// Manages auth session, current user, and top-level navigation.

@Observable
final class AppState {
    // Auth state
    var isAuthenticated = false
    var isEmailVerified = false
    var accessToken: String?
    var refreshToken: String?
    var currentUser: AppUser?
    var authUserId: UUID?

    // Global loading / error
    var isLoading = false
    var globalError: String?

    // Payment service (protocol-based for swapping)
    let paymentService: PaymentServiceProtocol = MockPaymentService.shared

    // MARK: - Auth Actions

    /// Call after successful login/signup to populate state
    func setSession(authResponse: AuthResponse) {
        AppLogger.auth.debug("Setting session for user: \(authResponse.user?.id.uuidString ?? "nil")")
        self.accessToken = authResponse.accessToken
        self.refreshToken = authResponse.refreshToken
        self.authUserId = authResponse.user?.id
        self.isEmailVerified = authResponse.user?.isEmailVerified ?? false
        self.isAuthenticated = authResponse.accessToken != nil
    }

    /// Call after loading user profile
    func setUser(_ user: AppUser) {
        AppLogger.auth.debug("User profile loaded: \(user.displayName)")
        self.currentUser = user
        self.isEmailVerified = user.isEmailVerified
    }

    /// Clears all auth state on logout
    func clearSession() {
        AppLogger.auth.debug("Clearing session")
        self.isAuthenticated = false
        self.isEmailVerified = false
        self.accessToken = nil
        self.refreshToken = nil
        self.currentUser = nil
        self.authUserId = nil
    }

    // MARK: - Error Handling

    func showError(_ message: String) {
        AppLogger.general.error("Global error: \(message)")
        self.globalError = message
    }

    func clearError() {
        self.globalError = nil
    }
}

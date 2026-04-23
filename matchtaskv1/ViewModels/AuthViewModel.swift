import Foundation
import os

// MARK: - AuthViewModel
// Drives login, signup, and email verification flows.

@Observable
final class AuthViewModel {
    // Form fields
    var email = ""
    var password = ""
    var confirmPassword = ""
    var displayName = ""

    // UI state
    var isLoading = false
    var errorMessage: String?
    var showSignUp = false

    private let authService = AuthService.shared

    // MARK: - Login

    func login(appState: AppState) async {
        guard validateLoginFields() else { return }

        isLoading = true
        errorMessage = nil
        AppLogger.auth.debug("AuthViewModel: login started")

        do {
            let response = try await authService.login(email: email.trimmed, password: password)
            appState.setSession(authResponse: response)

            // Load profile if authenticated
            if let userId = appState.authUserId, let token = appState.accessToken {
                let profile = try await authService.fetchProfile(userId: userId, accessToken: token)
                appState.setUser(profile)
            }

            AppLogger.auth.debug("AuthViewModel: login successful")
        } catch {
            AppLogger.auth.error("AuthViewModel: login failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    // MARK: - Sign Up

    func signUp(appState: AppState) async {
        guard validateSignUpFields() else { return }

        isLoading = true
        errorMessage = nil
        AppLogger.auth.debug("AuthViewModel: signup started for \(self.email)")

        do {
            let response = try await authService.signUp(
                email: email.trimmed,
                password: password,
                displayName: displayName.trimmed
            )
            appState.setSession(authResponse: response)
            AppLogger.auth.debug("AuthViewModel: signup successful — awaiting email verification")
        } catch {
            AppLogger.auth.error("AuthViewModel: signup failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    // MARK: - Logout

    func logout(appState: AppState) async {
        AppLogger.auth.debug("AuthViewModel: logging out")
        if let token = appState.accessToken {
            try? await authService.logout(accessToken: token)
        }
        appState.clearSession()
        resetFields()
    }

    // MARK: - Validation

    private func validateLoginFields() -> Bool {
        if email.trimmed.isEmpty {
            errorMessage = "Email is required."
            return false
        }
        if password.isEmpty {
            errorMessage = "Password is required."
            return false
        }
        return true
    }

    private func validateSignUpFields() -> Bool {
        if displayName.trimmed.isEmpty {
            errorMessage = "Display name is required."
            return false
        }
        if !email.trimmed.isEduEmail {
            errorMessage = "Please use a valid .edu email address."
            return false
        }
        if password.count < 8 {
            errorMessage = "Password must be at least 8 characters."
            return false
        }
        if password != confirmPassword {
            errorMessage = "Passwords do not match."
            return false
        }
        return true
    }

    private func resetFields() {
        email = ""
        password = ""
        confirmPassword = ""
        displayName = ""
        errorMessage = nil
    }
}

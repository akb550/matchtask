import Foundation
import os

// MARK: - AuthService
// Handles signup, login, email verification, and session management.
// All auth state flows through AppState for UI reactivity.

final class AuthService {
    static let shared = AuthService()
    private let supabase = SupabaseManager.shared
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private init() {}

    // MARK: - Sign Up

    /// Creates a new account with .edu email and password
    func signUp(email: String, password: String, displayName: String) async throws -> AuthResponse {
        AppLogger.auth.debug("Attempting signup for email: \(email)")

        guard email.isEduEmail else {
            AppLogger.auth.error("Signup rejected — not a .edu email: \(email)")
            throw AuthError.invalidEmail
        }

        let body = try JSONEncoder().encode(SignUpRequest(
            email: email,
            password: password,
            data: UserMetadata(displayName: displayName)
        ))

        let request = supabase.authRequest(path: "signup", body: body)
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw AuthError.networkError
        }

        AppLogger.auth.debug("Signup response status: \(httpResponse.statusCode)")

        guard httpResponse.statusCode == 200 else {
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown error"
            AppLogger.auth.error("Signup failed: \(errorBody)")
            throw AuthError.signUpFailed(errorBody)
        }

        return try decoder.decode(AuthResponse.self, from: data)
    }

    // MARK: - Login

    /// Signs in with email and password
    func login(email: String, password: String) async throws -> AuthResponse {
        AppLogger.auth.debug("Attempting login for email: \(email)")

        let body = try JSONEncoder().encode(LoginRequest(email: email, password: password))
        let request = supabase.authRequest(path: "token?grant_type=password", body: body)
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw AuthError.networkError
        }

        AppLogger.auth.debug("Login response status: \(httpResponse.statusCode)")

        guard httpResponse.statusCode == 200 else {
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown error"
            AppLogger.auth.error("Login failed: \(errorBody)")
            throw AuthError.loginFailed(errorBody)
        }

        return try decoder.decode(AuthResponse.self, from: data)
    }

    // MARK: - Logout

    func logout(accessToken: String) async throws {
        AppLogger.auth.debug("Logging out user")
        var request = supabase.authRequest(path: "logout", method: "POST")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let (_, response) = try await URLSession.shared.data(for: request)

        if let httpResponse = response as? HTTPURLResponse {
            AppLogger.auth.debug("Logout response status: \(httpResponse.statusCode)")
        }
    }

    // MARK: - Fetch Profile

    /// Loads the user profile from the profiles table
    func fetchProfile(userId: UUID, accessToken: String) async throws -> AppUser {
        AppLogger.auth.debug("Fetching profile for user: \(userId)")

        let request = supabase.request(
            path: "profiles?id=eq.\(userId.uuidString)&select=*",
            accessToken: accessToken
        )
        let (data, _) = try await URLSession.shared.data(for: request)
        let profiles = try decoder.decode([AppUser].self, from: data)

        guard let profile = profiles.first else {
            AppLogger.auth.error("No profile found for user: \(userId)")
            throw AuthError.profileNotFound
        }

        AppLogger.auth.debug("Profile loaded: \(profile.displayName)")
        return profile
    }
}

// MARK: - Request / Response Types

struct SignUpRequest: Codable {
    let email: String
    let password: String
    let data: UserMetadata

    enum CodingKeys: String, CodingKey {
        case email, password, data
    }
}

struct UserMetadata: Codable {
    let displayName: String

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
    }
}

struct LoginRequest: Codable {
    let email: String
    let password: String
}

struct AuthResponse: Codable {
    let accessToken: String?
    let refreshToken: String?
    let user: AuthUser?

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case user
    }
}

struct AuthUser: Codable {
    let id: UUID
    let email: String?
    let emailConfirmedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case email
        case emailConfirmedAt = "email_confirmed_at"
    }

    var isEmailVerified: Bool {
        emailConfirmedAt != nil
    }
}

// MARK: - Auth Errors

enum AuthError: LocalizedError {
    case invalidEmail
    case signUpFailed(String)
    case loginFailed(String)
    case networkError
    case profileNotFound

    var errorDescription: String? {
        switch self {
        case .invalidEmail: return "Please use a valid .edu email address."
        case .signUpFailed(let msg): return "Sign up failed: \(msg)"
        case .loginFailed(let msg): return "Login failed: \(msg)"
        case .networkError: return "Network error. Please try again."
        case .profileNotFound: return "User profile not found."
        }
    }
}

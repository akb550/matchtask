import Foundation
import os
import UserNotifications

// MARK: - NotificationService
// Manages push notification permissions, preferences, and local scheduling.

final class NotificationService {
    static let shared = NotificationService()
    private let supabase = SupabaseManager.shared
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private init() {}

    // MARK: - Request Permission

    func requestPushPermission() async -> Bool {
        AppLogger.general.debug("Requesting push notification permission")
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .badge, .sound])
            AppLogger.general.debug("Push permission granted: \(granted)")
            return granted
        } catch {
            AppLogger.general.error("Push permission error: \(error.localizedDescription)")
            return false
        }
    }

    // MARK: - Fetch Preferences

    func fetchPreferences(userId: UUID, accessToken: String) async throws -> NotificationPreference {
        AppLogger.general.debug("Fetching notification preferences for user: \(userId)")
        let request = supabase.request(
            path: "notification_preferences?user_id=eq.\(userId.uuidString)&select=*",
            accessToken: accessToken
        )
        let (data, _) = try await URLSession.shared.data(for: request)
        let prefs = try decoder.decode([NotificationPreference].self, from: data)
        return prefs.first ?? NotificationPreference.defaults
    }

    // MARK: - Update Preferences

    func updatePreferences(_ prefs: NotificationPreference, accessToken: String) async throws {
        AppLogger.general.debug("Updating notification preferences: \(prefs.id)")
        let body = try encoder.encode(prefs)
        let request = supabase.request(
            path: "notification_preferences?id=eq.\(prefs.id.uuidString)",
            method: "PATCH",
            body: body,
            accessToken: accessToken
        )
        let (_, response) = try await URLSession.shared.data(for: request)
        if let httpResponse = response as? HTTPURLResponse {
            AppLogger.general.debug("Update preferences response: \(httpResponse.statusCode)")
        }
    }
}

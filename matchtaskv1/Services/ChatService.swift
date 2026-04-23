import Foundation
import os

// MARK: - ChatService
// Task-scoped messaging between creator and provider.
// No social features — purely transactional communication.

final class ChatService {
    static let shared = ChatService()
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

    // MARK: - Send Message

    func sendMessage(taskId: UUID, senderId: UUID, body: String, accessToken: String) async throws -> ChatMessage {
        AppLogger.chat.debug("Sending message for task: \(taskId)")

        let message = ChatMessage(
            id: UUID(),
            taskId: taskId,
            senderId: senderId,
            body: body.trimmed,
            createdAt: Date.now,
            senderDisplayName: nil
        )

        let data = try encoder.encode(message)
        let request = supabase.request(path: "chat_messages", method: "POST", body: data, accessToken: accessToken)
        let (responseData, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 201 else {
            let errorBody = String(data: responseData, encoding: .utf8) ?? "Unknown"
            AppLogger.chat.error("Send message failed: \(errorBody)")
            throw ChatError.sendFailed
        }

        let messages = try decoder.decode([ChatMessage].self, from: responseData)
        guard let saved = messages.first else { throw ChatError.sendFailed }
        AppLogger.chat.debug("Message sent: \(saved.id)")
        return saved
    }

    // MARK: - Fetch Messages

    func fetchMessages(taskId: UUID, accessToken: String) async throws -> [ChatMessage] {
        AppLogger.chat.debug("Fetching messages for task: \(taskId)")
        let request = supabase.request(
            path: "chat_messages?task_id=eq.\(taskId.uuidString)&select=*&order=created_at.asc",
            accessToken: accessToken
        )
        let (data, _) = try await URLSession.shared.data(for: request)
        let messages = try decoder.decode([ChatMessage].self, from: data)
        AppLogger.chat.debug("Loaded \(messages.count) messages")
        return messages
    }
}

enum ChatError: LocalizedError {
    case sendFailed
    case emptyMessage

    var errorDescription: String? {
        switch self {
        case .sendFailed: return "Failed to send message."
        case .emptyMessage: return "Message cannot be empty."
        }
    }
}

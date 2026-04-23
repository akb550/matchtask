import Foundation

// MARK: - ChatMessage
// Task-scoped messaging between creator and provider.
// No social features — purely transactional communication.

struct ChatMessage: Codable, Identifiable, Hashable {
    let id: UUID
    let taskId: UUID
    let senderId: UUID
    var body: String
    var createdAt: Date

    // Joined field
    var senderDisplayName: String?

    enum CodingKeys: String, CodingKey {
        case id
        case taskId = "task_id"
        case senderId = "sender_id"
        case body
        case createdAt = "created_at"
        case senderDisplayName = "sender_display_name"
    }
}

import Foundation

// MARK: - AuditLogEntry
// Immutable audit trail for security-critical actions.
// Written server-side; read-only from client for admin tools.

struct AuditLogEntry: Codable, Identifiable, Hashable {
    let id: UUID
    let actorId: UUID?
    var actorType: AuditActorType
    var action: String
    var resourceType: String
    var resourceId: UUID
    var details: String?
    var ipAddress: String?
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case actorId = "actor_id"
        case actorType = "actor_type"
        case action
        case resourceType = "resource_type"
        case resourceId = "resource_id"
        case details
        case ipAddress = "ip_address"
        case createdAt = "created_at"
    }
}

enum AuditActorType: String, Codable {
    case user = "user"
    case moderator = "moderator"
    case system = "system"
}

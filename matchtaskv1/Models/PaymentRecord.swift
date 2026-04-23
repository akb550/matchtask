import Foundation

// MARK: - PaymentRecord
// Tracks all payment actions: captures, holds, releases, refunds.
// Immutable once created — new records are appended for state changes.

struct PaymentRecord: Codable, Identifiable, Hashable {
    let id: UUID
    let taskId: UUID
    let slotId: UUID?
    let creatorId: UUID
    let providerId: UUID?
    var type: PaymentType
    var status: PaymentStatus
    var providerPayout: Double
    var platformFee: Double
    var processingFee: Double
    var totalCharged: Double
    var stripePaymentIntentId: String?
    var stripeTransferId: String?
    var idempotencyKey: String
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case taskId = "task_id"
        case slotId = "slot_id"
        case creatorId = "creator_id"
        case providerId = "provider_id"
        case type
        case status
        case providerPayout = "provider_payout"
        case platformFee = "platform_fee"
        case processingFee = "processing_fee"
        case totalCharged = "total_charged"
        case stripePaymentIntentId = "stripe_payment_intent_id"
        case stripeTransferId = "stripe_transfer_id"
        case idempotencyKey = "idempotency_key"
        case createdAt = "created_at"
    }
}

enum PaymentType: String, Codable {
    case capture = "capture"
    case release = "release"
    case refund = "refund"
}

enum PaymentStatus: String, Codable {
    case pending = "pending"
    case captured = "captured"
    case released = "released"
    case refunded = "refunded"
    case failed = "failed"

    var displayLabel: String {
        switch self {
        case .pending: return "Pending"
        case .captured: return "Held in Escrow"
        case .released: return "Released"
        case .refunded: return "Refunded"
        case .failed: return "Failed"
        }
    }
}

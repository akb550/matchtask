import Foundation
import os

// MARK: - PaymentServiceProtocol
// Defines the payment interface so the implementation can be swapped
// from MockPaymentService (V1) to StripePaymentService (future).

protocol PaymentServiceProtocol {
    /// Captures payment from creator when provider accepts a task
    func capturePayment(taskId: UUID, slotId: UUID, creatorId: UUID, providerId: UUID, providerPayout: Double, accessToken: String) async throws -> PaymentRecord

    /// Releases escrowed funds to provider after task confirmation
    func releaseFunds(paymentId: UUID, accessToken: String) async throws -> PaymentRecord

    /// Refunds creator (cancellation, dispute won)
    func refundPayment(paymentId: UUID, accessToken: String) async throws -> PaymentRecord

    /// Fetches payment records for a task
    func fetchPayments(taskId: UUID, accessToken: String) async throws -> [PaymentRecord]

    /// Fetches all payments for a user (as creator or provider)
    func fetchUserPayments(userId: UUID, accessToken: String) async throws -> [PaymentRecord]
}

// MARK: - MockPaymentService
// Simulates payment operations for V1 development.
// Fee calculations are real; only Stripe API calls are mocked.

final class MockPaymentService: PaymentServiceProtocol {
    static let shared = MockPaymentService()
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

    func capturePayment(taskId: UUID, slotId: UUID, creatorId: UUID, providerId: UUID, providerPayout: Double, accessToken: String) async throws -> PaymentRecord {
        AppLogger.payments.debug("MOCK: Capturing payment for task \(taskId), payout: \(providerPayout)")

        let fees = FeeConfig.breakdown(providerPayout: providerPayout)
        let record = PaymentRecord(
            id: UUID(),
            taskId: taskId,
            slotId: slotId,
            creatorId: creatorId,
            providerId: providerId,
            type: .capture,
            status: .captured,
            providerPayout: fees.providerPayout,
            platformFee: fees.platformFee,
            processingFee: fees.processingFee,
            totalCharged: fees.total,
            stripePaymentIntentId: "mock_pi_\(UUID().uuidString.prefix(8))",
            stripeTransferId: nil,
            idempotencyKey: "idem_\(taskId.uuidString)_\(slotId.uuidString)",
            createdAt: Date.now
        )

        // Persist to Supabase
        let body = try encoder.encode(record)
        let request = supabase.request(path: "payment_records", method: "POST", body: body, accessToken: accessToken)
        let (_, _) = try await URLSession.shared.data(for: request)

        AppLogger.payments.debug("MOCK: Payment captured — total: \(fees.total.asCurrency)")
        return record
    }

    func releaseFunds(paymentId: UUID, accessToken: String) async throws -> PaymentRecord {
        AppLogger.payments.debug("MOCK: Releasing funds for payment: \(paymentId)")
        // In real implementation, this would trigger Stripe Transfer
        return try await updatePaymentStatus(paymentId: paymentId, status: .released, type: .release, accessToken: accessToken)
    }

    func refundPayment(paymentId: UUID, accessToken: String) async throws -> PaymentRecord {
        AppLogger.payments.debug("MOCK: Refunding payment: \(paymentId)")
        // In real implementation, this would trigger Stripe Refund
        return try await updatePaymentStatus(paymentId: paymentId, status: .refunded, type: .refund, accessToken: accessToken)
    }

    func fetchPayments(taskId: UUID, accessToken: String) async throws -> [PaymentRecord] {
        AppLogger.payments.debug("Fetching payments for task: \(taskId)")
        let request = supabase.request(
            path: "payment_records?task_id=eq.\(taskId.uuidString)&select=*&order=created_at.desc",
            accessToken: accessToken
        )
        let (data, _) = try await URLSession.shared.data(for: request)
        return try decoder.decode([PaymentRecord].self, from: data)
    }

    func fetchUserPayments(userId: UUID, accessToken: String) async throws -> [PaymentRecord] {
        AppLogger.payments.debug("Fetching payments for user: \(userId)")
        let request = supabase.request(
            path: "payment_records?or=(creator_id.eq.\(userId.uuidString),provider_id.eq.\(userId.uuidString))&select=*&order=created_at.desc",
            accessToken: accessToken
        )
        let (data, _) = try await URLSession.shared.data(for: request)
        return try decoder.decode([PaymentRecord].self, from: data)
    }

    // MARK: - Private

    private func updatePaymentStatus(paymentId: UUID, status: PaymentStatus, type: PaymentType, accessToken: String) async throws -> PaymentRecord {
        let body = try encoder.encode(["status": status.rawValue, "type": type.rawValue])
        let request = supabase.request(
            path: "payment_records?id=eq.\(paymentId.uuidString)",
            method: "PATCH",
            body: body,
            accessToken: accessToken
        )
        let (data, _) = try await URLSession.shared.data(for: request)
        let records = try decoder.decode([PaymentRecord].self, from: data)
        guard let updated = records.first else {
            throw PaymentError.updateFailed
        }
        return updated
    }
}

enum PaymentError: LocalizedError {
    case captureFailed
    case releaseFailed
    case refundFailed
    case updateFailed
    case notFound

    var errorDescription: String? {
        switch self {
        case .captureFailed: return "Payment capture failed."
        case .releaseFailed: return "Fund release failed."
        case .refundFailed: return "Refund failed."
        case .updateFailed: return "Payment update failed."
        case .notFound: return "Payment record not found."
        }
    }
}

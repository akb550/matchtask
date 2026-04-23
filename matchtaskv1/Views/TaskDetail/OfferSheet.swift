import SwiftUI
import os

// MARK: - OfferSheet
// Provider sends a custom payout offer to the creator.

struct OfferSheet: View {
    let task: TaskItem

    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var amountText = ""
    @State private var message = ""
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    private var offerAmount: Double {
        Double(amountText) ?? 0
    }

    private var isValid: Bool {
        offerAmount >= 0.01
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: MTSpacing.xxl) {
                    // Task reference
                    VStack(alignment: .leading, spacing: MTSpacing.sm) {
                        Text(task.title)
                            .font(.headline)
                            .foregroundColor(MTColor.textPrimary)

                        Text("Listed payout: \(task.providerPayout.asCurrency)")
                            .font(.subheadline)
                            .foregroundColor(MTColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    // Offer amount
                    VStack(alignment: .leading, spacing: MTSpacing.sm) {
                        Text("Your Offer")
                            .font(.subheadline)
                            .fontWeight(.medium)

                        HStack {
                            Text("$")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(MTColor.textSecondary)
                            TextField("0.00", text: $amountText)
                                .font(.title2)
                                .fontWeight(.bold)
                                .keyboardType(.decimalPad)
                        }
                        .padding(MTSpacing.md)
                        .background(MTColor.secondaryBackground)
                        .clipShape(RoundedRectangle(cornerRadius: MTRadius.sm))
                    }

                    // Optional message
                    VStack(alignment: .leading, spacing: MTSpacing.sm) {
                        Text("Message (optional)")
                            .font(.subheadline)
                            .fontWeight(.medium)

                        TextField("Why should they pick you?", text: $message, axis: .vertical)
                            .lineLimit(3...5)
                            .padding(MTSpacing.md)
                            .background(MTColor.secondaryBackground)
                            .clipShape(RoundedRectangle(cornerRadius: MTRadius.sm))
                    }

                    // Fee breakdown at offered amount
                    if offerAmount > 0 {
                        FeeBreakdownCard(breakdown: FeeConfig.breakdown(providerPayout: offerAmount))
                    }

                    if let error = errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(MTColor.error)
                    }

                    // Submit
                    Button {
                        Task { await submitOffer() }
                    } label: {
                        Group {
                            if isSubmitting {
                                ProgressView().tint(.white)
                            } else {
                                Text("Send Offer")
                                    .fontWeight(.semibold)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(isValid ? MTColor.primary : MTColor.border)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: MTRadius.md))
                    }
                    .disabled(!isValid || isSubmitting)
                }
                .padding(MTSpacing.xl)
            }
            .background(MTColor.background)
            .navigationTitle("Make an Offer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func submitOffer() async {
        guard let providerId = appState.authUserId, let token = appState.accessToken else { return }
        isSubmitting = true
        errorMessage = nil
        AppLogger.tasks.debug("Submitting offer of \(offerAmount.asCurrency) for task \(task.id)")

        do {
            let offer = Offer(
                id: UUID(),
                taskId: task.id,
                providerId: providerId,
                amount: offerAmount,
                message: message.trimmed.isEmpty ? nil : message.trimmed,
                status: .pending,
                createdAt: Date.now,
                updatedAt: Date.now,
                providerDisplayName: nil,
                providerReputation: nil,
                providerCompletionRate: nil
            )

            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let body = try encoder.encode(offer)
            let request = SupabaseManager.shared.request(path: "offers", method: "POST", body: body, accessToken: token)
            let (_, _) = try await URLSession.shared.data(for: request)

            AppLogger.tasks.debug("Offer submitted successfully")
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
            AppLogger.tasks.error("Offer submission failed: \(error.localizedDescription)")
        }

        isSubmitting = false
    }
}

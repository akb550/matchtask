import SwiftUI
import os

// MARK: - PaymentSetupView
// Placeholder for Stripe payment method and payout setup.
// Will integrate with Stripe Connect onboarding in the future.

struct PaymentSetupView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: MTSpacing.xxl) {
                Spacer()

                Image(systemName: "creditcard")
                    .font(.system(size: 48))
                    .foregroundColor(MTColor.primary)

                VStack(spacing: MTSpacing.sm) {
                    Text("Payment Setup")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(MTColor.textPrimary)

                    Text("Connect your payment method to post tasks, and set up payouts to receive earnings.")
                        .font(.subheadline)
                        .foregroundColor(MTColor.textSecondary)
                        .multilineTextAlignment(.center)
                }

                // When posting tasks
                VStack(alignment: .leading, spacing: MTSpacing.md) {
                    Text("When you post tasks")
                        .font(.headline)
                        .foregroundColor(MTColor.textPrimary)

                    Button {
                        AppLogger.payments.debug("Add payment method tapped — Stripe integration pending")
                    } label: {
                        Label("Add Payment Method", systemImage: "plus.circle")
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(MTColor.primary)
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: MTRadius.md))
                    }
                }

                // When accepting tasks
                VStack(alignment: .leading, spacing: MTSpacing.md) {
                    Text("When you accept tasks")
                        .font(.headline)
                        .foregroundColor(MTColor.textPrimary)

                    Button {
                        AppLogger.payments.debug("Setup payouts tapped — Stripe Connect onboarding pending")
                    } label: {
                        Label("Set Up Payouts", systemImage: "banknote")
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .foregroundColor(MTColor.primary)
                            .overlay(RoundedRectangle(cornerRadius: MTRadius.md).stroke(MTColor.primary, lineWidth: 1.5))
                    }
                }

                Spacer()

                Text("Powered by Stripe")
                    .font(.caption)
                    .foregroundColor(MTColor.textTertiary)
            }
            .padding(MTSpacing.xxl)
            .background(MTColor.background)
            .navigationTitle("Payments")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    PaymentSetupView()
}

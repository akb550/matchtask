import SwiftUI
import os

// MARK: - EmailVerificationView
// Shown after signup while the user's .edu email is pending verification.

struct EmailVerificationView: View {
    @Environment(AppState.self) private var appState
    @State private var isChecking = false

    var body: some View {
        VStack(spacing: MTSpacing.xxl) {
            Spacer()

            // Icon
            Image(systemName: "envelope.badge")
                .font(.system(size: 60))
                .foregroundColor(MTColor.primary)

            // Message
            VStack(spacing: MTSpacing.sm) {
                Text("Check Your Email")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(MTColor.textPrimary)

                Text("We sent a verification link to\n\(appState.currentUser?.email ?? "your email")")
                    .font(.subheadline)
                    .foregroundColor(MTColor.textSecondary)
                    .multilineTextAlignment(.center)
            }

            // Check verification button
            Button {
                Task { await checkVerification() }
            } label: {
                Group {
                    if isChecking {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Text("I've Verified My Email")
                            .fontWeight(.semibold)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(MTColor.primary)
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: MTRadius.md))
            }
            .disabled(isChecking)
            .padding(.horizontal, MTSpacing.xxl)

            // Sign out
            Button {
                appState.clearSession()
            } label: {
                Text("Sign Out")
                    .font(.subheadline)
                    .foregroundColor(MTColor.textSecondary)
            }

            Spacer()
        }
        .background(MTColor.background)
    }

    private func checkVerification() async {
        isChecking = true
        AppLogger.auth.debug("Checking email verification status")

        if let userId = appState.authUserId, let token = appState.accessToken {
            do {
                let profile = try await AuthService.shared.fetchProfile(userId: userId, accessToken: token)
                appState.setUser(profile)
            } catch {
                AppLogger.auth.error("Verification check failed: \(error.localizedDescription)")
            }
        }

        isChecking = false
    }
}

#Preview {
    EmailVerificationView()
        .environment(AppState())
}

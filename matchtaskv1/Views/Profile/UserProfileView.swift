import Foundation
import SwiftUI
import os

// MARK: - UserProfileView
// View another user's profile. Used when tapping creator/provider name from task viewer.
// When taskId provided, shows Message button that opens task chat. Rule: DesignTokens.

struct UserProfileView: View {
    let userId: UUID
    let taskId: UUID?
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState

    @State private var profile: AppUser?
    @State private var reputation: ReputationData?
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var showMessageSheet = false

    private let authService = AuthService.shared
    private let reputationService = ReputationService.shared

    var body: some View {
        Group {
            if isLoading {
                ProgressView("Loading profile...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let profile = profile {
                ScrollView {
                    VStack(spacing: MTSpacing.xxl) {
                        profileHeader(profile: profile)
                        statsGrid
                        if taskId != nil {
                            messageButton
                        }
                    }
                    .padding(.top, MTSpacing.lg)
                }
            } else {
                VStack(spacing: MTSpacing.md) {
                    Image(systemName: "person.crop.circle.badge.questionmark")
                        .font(.system(size: 48))
                        .foregroundColor(DesignTokens.Colors.muted)
                    Text(errorMessage ?? "Profile not found")
                        .font(.subheadline)
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(DesignTokens.Colors.background)
        .navigationTitle(profile?.displayName ?? "Profile")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadProfile() }
        .sheet(isPresented: $showMessageSheet) {
            if let taskId = taskId, let profile = profile {
                TaskChatSheetView(taskId: taskId, otherUserDisplayName: profile.displayName)
            }
        }
    }

    private func profileHeader(profile: AppUser) -> some View {
        VStack(spacing: MTSpacing.md) {
            Circle()
                .fill(DesignTokens.Colors.primary.opacity(0.15))
                .frame(width: 72, height: 72)
                .overlay(
                    Text(initials(for: profile.displayName))
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(DesignTokens.Colors.primary)
                )
            Text(profile.displayName)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(DesignTokens.Colors.textPrimary)
            if let university = profile.university {
                UniversityBadge(university: university)
            }
            ReputationBadge(
                score: reputation?.reputationScore,
                hasReputation: reputation?.hasReputation ?? false
            )
        }
        .padding(.horizontal, MTSpacing.lg)
    }

    private var statsGrid: some View {
        HStack(spacing: 0) {
            statColumn(value: "\(reputation?.completedTasksCount ?? 0)", label: "Completed")
            Rectangle()
                .fill(DesignTokens.Colors.border)
                .frame(width: 1, height: 36)
            statColumn(value: formatPercent(reputation?.completionRate), label: "Completion")
            Rectangle()
                .fill(DesignTokens.Colors.border)
                .frame(width: 1, height: 36)
            statColumn(value: formatPercent(reputation?.onTimeRate), label: "On-Time")
        }
        .padding(.vertical, MTSpacing.lg)
        .background(DesignTokens.Colors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
        .padding(.horizontal, MTSpacing.lg)
    }

    private var messageButton: some View {
        Button {
            showMessageSheet = true
        } label: {
            HStack {
                Image(systemName: "message")
                Text("Message")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(DesignTokens.Colors.accent)
            .foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
        }
        .padding(.horizontal, MTSpacing.lg)
    }

    private func statColumn(value: String, label: String) -> some View {
        VStack(spacing: MTSpacing.xs) {
            Text(value)
                .font(.headline)
                .fontWeight(.bold)
                .foregroundColor(DesignTokens.Colors.textPrimary)
            Text(label)
                .font(.caption)
                .foregroundColor(DesignTokens.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ")
        let first = parts.first?.prefix(1) ?? "?"
        let last = parts.count > 1 ? parts.last?.prefix(1) ?? "" : ""
        return "\(first)\(last)".uppercased()
    }

    private func formatPercent(_ value: Double?) -> String {
        guard let value else { return "--" }
        return "\(Int(value * 100))%"
    }

    private func loadProfile() async {
        guard let token = appState.accessToken else { return }
        isLoading = true
        do {
            async let profileFetch = authService.fetchProfile(userId: userId, accessToken: token)
            async let repFetch = reputationService.fetchReputation(userId: userId, accessToken: token)
            profile = try await profileFetch
            reputation = try await repFetch
        } catch {
            AppLogger.general.error("UserProfileView: load failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

import SwiftUI

// MARK: - ProfileView
// Identity, trust, and settings. Minimal visual decoration.

struct ProfileView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = ProfileViewModel()
    @State private var authViewModel = AuthViewModel()
    let yourTasksVM: YourTasksViewModel
    let showYourTasksPill: Bool
    let onTaskTap: (TaskItem) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: MTSpacing.xxl) {
                    // Profile header
                    profileHeader

                    // Stats grid
                    statsGrid

                    // Settings sections
                    settingsList
                }
                .padding(.top, MTSpacing.lg)
            }
            .background(MTColor.background)
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if showYourTasksPill {
                    ToolbarItem(placement: .topBarTrailing) {
                        YourTasksPillBar(onTap: {
                            withAnimation(.easeInOut(duration: 0.35)) {
                                yourTasksVM.isCollapsed = false
                            }
                        }, compact: true)
                    }
                }
            }
            .sheet(isPresented: $viewModel.showSettings) {
                SettingsView()
            }
            .sheet(isPresented: $viewModel.showNotificationPrefs) {
                NotificationPrefsView(prefs: $viewModel.notificationPrefs)
            }
            .sheet(isPresented: $viewModel.showPaymentSetup) {
                PaymentSetupView()
            }
            .task {
                await loadProfile()
            }
        }
    }

    // MARK: - Header

    private var profileHeader: some View {
        VStack(spacing: MTSpacing.md) {
            // Avatar placeholder
            Circle()
                .fill(MTColor.primary.opacity(0.15))
                .frame(width: 72, height: 72)
                .overlay(
                    Text(initials)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(MTColor.primary)
                )

            // Display name
            Text(appState.currentUser?.displayName ?? "User")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(MTColor.textPrimary)

            // University badge
            if let university = appState.currentUser?.university {
                UniversityBadge(university: university)
            }

            // Reputation score
            ReputationBadge(
                score: viewModel.reputation?.reputationScore,
                hasReputation: viewModel.reputation?.hasReputation ?? false
            )
        }
        .padding(.horizontal, MTSpacing.lg)
    }

    // MARK: - Stats

    private var statsGrid: some View {
        HStack(spacing: 0) {
            statColumn(
                value: "\(viewModel.reputation?.completedTasksCount ?? 0)",
                label: "Completed"
            )
            divider
            statColumn(
                value: formatPercent(viewModel.reputation?.completionRate),
                label: "Completion"
            )
            divider
            statColumn(
                value: formatPercent(viewModel.reputation?.onTimeRate),
                label: "On-Time"
            )
        }
        .padding(.vertical, MTSpacing.lg)
        .mtCard()
        .padding(.horizontal, MTSpacing.lg)
    }

    private func statColumn(value: String, label: String) -> some View {
        VStack(spacing: MTSpacing.xs) {
            Text(value)
                .font(.headline)
                .fontWeight(.bold)
                .foregroundColor(MTColor.textPrimary)
            Text(label)
                .font(.caption)
                .foregroundColor(MTColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var divider: some View {
        Rectangle()
            .fill(MTColor.separator)
            .frame(width: 1, height: 36)
    }

    // MARK: - Settings List

    private var settingsList: some View {
        VStack(spacing: MTSpacing.xs) {
            settingsRow(icon: "bell", label: "Notifications") {
                viewModel.showNotificationPrefs = true
            }
            settingsRow(icon: "creditcard", label: "Payment Methods") {
                viewModel.showPaymentSetup = true
            }
            settingsRow(icon: "banknote", label: "Payout Setup") {
                viewModel.showPaymentSetup = true
            }
            settingsRow(icon: "gearshape", label: "Settings") {
                viewModel.showSettings = true
            }

            Divider()
                .padding(.vertical, MTSpacing.sm)

            // Logout
            Button {
                Task { await authViewModel.logout(appState: appState) }
            } label: {
                HStack {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                        .foregroundColor(MTColor.error)
                    Text("Log Out")
                        .foregroundColor(MTColor.error)
                    Spacer()
                }
                .padding(.horizontal, MTSpacing.lg)
                .padding(.vertical, MTSpacing.md)
            }
        }
        .padding(.horizontal, MTSpacing.lg)
    }

    private func settingsRow(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(MTColor.textSecondary)
                    .frame(width: 24)
                Text(label)
                    .font(.body)
                    .foregroundColor(MTColor.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(MTColor.textTertiary)
            }
            .padding(.horizontal, MTSpacing.lg)
            .padding(.vertical, MTSpacing.md)
        }
    }

    // MARK: - Helpers

    private var initials: String {
        guard let name = appState.currentUser?.displayName else { return "?" }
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
        guard let userId = appState.authUserId, let token = appState.accessToken else { return }
        await viewModel.loadProfile(userId: userId, accessToken: token)
    }
}

#Preview {
    ProfileView(
        yourTasksVM: YourTasksViewModel(),
        showYourTasksPill: false,
        onTaskTap: { _ in }
    )
    .environment(AppState())
}

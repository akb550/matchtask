import SwiftUI
import os

// MARK: - SettingsView
// Account settings: terms, support, delete account.

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var showDeleteConfirmation = false

    var body: some View {
        NavigationStack {
            List {
                Section("Account") {
                    HStack {
                        Text("Email")
                        Spacer()
                        Text(appState.currentUser?.email ?? "")
                            .foregroundColor(MTColor.textSecondary)
                    }
                    HStack {
                        Text("Verified")
                        Spacer()
                        Image(systemName: appState.isEmailVerified ? "checkmark.circle.fill" : "xmark.circle")
                            .foregroundColor(appState.isEmailVerified ? MTColor.success : MTColor.error)
                    }
                }

                Section("Legal") {
                    Link("Terms of Service", destination: URL(string: "https://matchtask.app/terms")!)
                    Link("Community Rules", destination: URL(string: "https://matchtask.app/rules")!)
                    Link("Privacy Policy", destination: URL(string: "https://matchtask.app/privacy")!)
                }

                Section("Support") {
                    Link("Help Center", destination: URL(string: "https://matchtask.app/help")!)
                    Link("Report a Problem", destination: URL(string: "https://matchtask.app/report")!)
                }

                Section("App") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(AppConfig.appVersion)
                            .foregroundColor(MTColor.textSecondary)
                    }
                }

                Section {
                    Button("Delete Account", role: .destructive) {
                        showDeleteConfirmation = true
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Delete Account", isPresented: $showDeleteConfirmation) {
                Button("Delete", role: .destructive) {
                    AppLogger.auth.debug("Account deletion requested")
                    // Account deletion would be handled via Supabase auth API
                    appState.clearSession()
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This action is permanent. All your data will be deleted.")
            }
        }
    }
}

#Preview {
    SettingsView()
        .environment(AppState())
}

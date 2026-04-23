import SwiftUI

@main
struct matchtaskv1App: App {
    // Global app state injected into environment for all views
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(appState)
        }
    }
}

// MARK: - Full App Preview
// Renders the full app from the root ContentView with all required environment.
// Use Canvas Live mode to navigate through login, sign up, and main tabs.
// Rule: Debug logs & comments for readability.
#Preview("Full App") {
    ContentView()
        .environment(AppState())
}

#Preview("Full App (Authenticated)") {
    let appState = AppState()
    appState.isAuthenticated = true
    appState.authUserId = UUID()
    appState.accessToken = "preview-token"
    appState.currentUser = AppUser(
        id: UUID(),
        email: "preview@example.com",
        displayName: "Preview User",
        university: nil,
        isEmailVerified: true,
        reputationScore: nil,
        completedTasksCount: 0,
        completionRate: nil,
        onTimeRate: nil,
        createdAt: Date(),
        updatedAt: Date()
    )
    return ContentView()
        .environment(appState)
}


import SwiftUI
import Combine

// MARK: - TaskChatSheetView
// Standalone task chat for use in profile/sheet context. Loads messages and sends via ChatService.
// Polls every 5 seconds for new messages when chat is open. Rule: DesignTokens.

struct TaskChatSheetView: View {
    let taskId: UUID
    /// Username of the person you're messaging — shown at top when provided.
    var otherUserDisplayName: String? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState

    @State private var messages: [ChatMessage] = []
    @State private var chatInput = ""
    @State private var isLoading = true
    @State private var errorMessage: String?

    private let chatService = ChatService.shared
    private let pollInterval: TimeInterval = 5

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let message = errorMessage {
                    VStack(spacing: MTSpacing.md) {
                        Text(message)
                            .font(.subheadline)
                            .foregroundColor(DesignTokens.Colors.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    TaskChatView(
                        messages: messages,
                        currentUserId: appState.authUserId ?? UUID(),
                        chatInput: $chatInput,
                        onSend: { sendMessage() }
                    )
                }
            }
            .background(Color.white)
            .navigationTitle(otherUserDisplayName ?? "Messages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(DesignTokens.Colors.muted)
                    }
                }
            }
            .task { await loadMessages(showLoading: true) }
            .onReceive(Timer.publish(every: pollInterval, on: .main, in: .common).autoconnect()) { _ in
                Task { await loadMessages(showLoading: false) }
            }
        }
    }

    /// Load messages from API. showLoading: true for initial load (spinner); false for silent poll refresh.
    private func loadMessages(showLoading: Bool = true) async {
        guard let token = appState.accessToken else { return }
        if showLoading { isLoading = true }
        do {
            messages = try await chatService.fetchMessages(taskId: taskId, accessToken: token)
        } catch {
            if showLoading { errorMessage = error.localizedDescription }
        }
        if showLoading { isLoading = false }
    }

    private func sendMessage() {
        guard let userId = appState.authUserId, let token = appState.accessToken else { return }
        guard !chatInput.trimmed.isEmpty else { return }
        let body = chatInput.trimmed
        Task { @MainActor in
            do {
                let message = try await chatService.sendMessage(
                    taskId: taskId,
                    senderId: userId,
                    body: body,
                    accessToken: token
                )
                messages.append(message)
                chatInput = ""
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

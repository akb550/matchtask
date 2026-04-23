import SwiftUI

// MARK: - ProfileOpenContext
// Wraps userId + optional taskId for navigation to UserProfileView.

private struct ProfileOpenContext: Identifiable, Hashable {
    var id: UUID { userId }
    let userId: UUID
    let taskId: UUID?
}

// MARK: - MessageSheetContext
// Wraps taskId + other user display name for task chat sheet.

private struct MessageSheetContext: Identifiable, Hashable {
    var id: UUID { taskId }
    let taskId: UUID
    let otherDisplayName: String?
}

// MARK: - TaskDetailView
// Full-screen task viewer. Uses shared TaskViewerContent.
// Loads task by ID via TaskDetailViewModel. Rule: Single source of truth.

struct TaskDetailView: View {
    let taskId: UUID
    @Environment(AppState.self) private var appState
    @State private var viewModel = TaskDetailViewModel()
    @State private var profileToOpen: ProfileOpenContext?
    @State private var messageSheetContext: MessageSheetContext?

    var body: some View {
        TaskViewerContent(
            viewModel: viewModel,
            userRole: appState.authUserId.flatMap { viewModel.userRole(userId: $0) },
            viewerContext: .fullScreen,
            onClose: { /* Full-screen: back handled by navigation */ },
            onOpenProfile: { userId, taskIdForChat in
                profileToOpen = ProfileOpenContext(userId: userId, taskId: taskIdForChat)
            },
            onOpenMessage: { tid, otherName in
                messageSheetContext = MessageSheetContext(taskId: tid, otherDisplayName: otherName)
            },
            hideHeaderActions: true
        )
        .background(MTColor.background)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $profileToOpen) { ctx in
            UserProfileView(userId: ctx.userId, taskId: ctx.taskId)
        }
        .sheet(item: $messageSheetContext) { ctx in
            TaskChatSheetView(taskId: ctx.taskId, otherUserDisplayName: ctx.otherDisplayName)
        }
        .task { await loadData() }
        .sheet(isPresented: $viewModel.showProofSubmission, onDismiss: {
            Task {
                guard let userId = appState.authUserId, let token = appState.accessToken else { return }
                await viewModel.loadTaskDetail(taskId: taskId, userId: userId, accessToken: token)
            }
        }) {
            if let slot = viewModel.mySlot, let task = viewModel.task {
                ProofSubmissionView(
                    taskId: task.id,
                    slotId: slot.id,
                    proofRequirement: task.proofRequirement
                )
            }
        }
        .alert("Cancel Task", isPresented: $viewModel.showCancelConfirmation) {
            Button("Cancel Task", role: .destructive) {
                Task {
                    guard let token = appState.accessToken else { return }
                    await viewModel.cancelTask(reason: "User cancelled", accessToken: token)
                }
            }
            Button("Keep Task", role: .cancel) {}
        } message: {
            Text("Cancelling after acceptance will impact your reputation score.")
        }
        .alert("Confirm Completion", isPresented: $viewModel.showConfirmCompletion) {
            Button("Confirm") {
                Task {
                    guard let token = appState.accessToken else { return }
                    await viewModel.confirmCompletion(accessToken: token)
                }
            }
            Button("Not Yet", role: .cancel) {}
        } message: {
            Text("Confirm that this task has been completed satisfactorily. Funds will be released to the person who completed it.")
        }
    }

    private func loadData() async {
        guard let userId = appState.authUserId, let token = appState.accessToken else { return }
        await viewModel.loadTaskDetail(taskId: taskId, userId: userId, accessToken: token)
        await viewModel.fetchOffers(accessToken: token)
    }
}

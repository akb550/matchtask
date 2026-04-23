import SwiftUI

// MARK: - TaskChatView
// Task-scoped messaging. Outline-style bubbles, multi-line input, white background.

struct TaskChatView: View {
    let messages: [ChatMessage]
    let currentUserId: UUID
    @Binding var chatInput: String
    let onSend: () -> Void

    private let inputCornerRadius: CGFloat = 20
    private let inputMinHeight: CGFloat = 40
    private let inputMaxHeight: CGFloat = 100

    var body: some View {
        VStack(spacing: 0) {
            // Messages list — white background
            if messages.isEmpty {
                Text("No messages yet")
                    .font(.caption)
                    .foregroundColor(MTColor.textTertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(MTSpacing.lg)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: MTSpacing.sm) {
                            ForEach(messages) { message in
                                messageBubble(message)
                            }
                        }
                        .padding(.horizontal, MTSpacing.lg)
                        .padding(.vertical, MTSpacing.md)
                    }
                }
            }

            // Input bar at bottom — rounded, multi-line (wraps to 2+ lines when needed)
            HStack(alignment: .bottom, spacing: MTSpacing.sm) {
                ZStack(alignment: .topLeading) {
                    if chatInput.isEmpty {
                        Text("Message...")
                            .font(.subheadline)
                            .foregroundColor(DesignTokens.Colors.textTertiary)
                            .padding(.horizontal, MTSpacing.md + 4)
                            .padding(.vertical, MTSpacing.sm + 4)
                    }
                    TextEditor(text: $chatInput)
                        .font(.subheadline)
                        .foregroundColor(DesignTokens.Colors.textPrimary)
                        .scrollContentBackground(.hidden)
                        .padding(.horizontal, MTSpacing.sm)
                        .padding(.vertical, MTSpacing.xs)
                }
                .frame(minHeight: inputMinHeight, maxHeight: inputMaxHeight)
                .background(DesignTokens.Colors.border.opacity(0.5))
                .clipShape(RoundedRectangle(cornerRadius: inputCornerRadius))

                Button(action: onSend) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                        .foregroundColor(chatInput.trimmed.isEmpty ? DesignTokens.Colors.textTertiary : DesignTokens.Colors.accent)
                }
                .disabled(chatInput.trimmed.isEmpty)
            }
            .padding(MTSpacing.md)
            .background(Color.white)
        }
        .background(Color.white)
    }

    private func messageBubble(_ message: ChatMessage) -> some View {
        let isMine = message.senderId == currentUserId

        return HStack {
            if isMine { Spacer(minLength: 60) }

            VStack(alignment: isMine ? .trailing : .leading, spacing: MTSpacing.xxs) {
                if !isMine, let name = message.senderDisplayName {
                    Text(name)
                        .font(.caption2)
                        .foregroundColor(MTColor.textTertiary)
                }

                // Outline-only bubbles (not iMessage filled style)
                Text(message.body)
                    .font(.subheadline)
                    .foregroundColor(DesignTokens.Colors.textPrimary)
                    .padding(.horizontal, MTSpacing.md)
                    .padding(.vertical, MTSpacing.sm)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: MTRadius.lg))
                    .overlay(
                        RoundedRectangle(cornerRadius: MTRadius.lg)
                            .stroke(isMine ? DesignTokens.Colors.accent : DesignTokens.Colors.border, lineWidth: 1.5)
                    )

                Text(message.createdAt, style: .time)
                    .font(.caption2)
                    .foregroundColor(MTColor.textTertiary)
            }

            if !isMine { Spacer(minLength: 60) }
        }
    }
}

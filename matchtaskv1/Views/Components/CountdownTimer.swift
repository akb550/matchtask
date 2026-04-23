import SwiftUI
import Combine

// MARK: - CountdownTimer
// Live-updating countdown display for deadlines.

struct CountdownTimer: View {
    let deadline: Date

    @State private var timeRemaining: String = ""
    @State private var isUrgent = false

    private let timer = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: MTSpacing.xs) {
            Image(systemName: "clock")
                .font(.caption)
            Text(timeRemaining)
                .font(.subheadline)
                .fontWeight(.medium)
        }
        .foregroundColor(isUrgent ? MTColor.error : MTColor.textSecondary)
        .onAppear { updateTime() }
        .onReceive(timer) { _ in updateTime() }
    }

    private func updateTime() {
        timeRemaining = deadline.timeRemainingString()
        isUrgent = deadline.isUrgent
    }
}

#Preview {
    VStack(spacing: 12) {
        CountdownTimer(deadline: Date.now.addingTimeInterval(3600))
        CountdownTimer(deadline: Date.now.addingTimeInterval(1800))
        CountdownTimer(deadline: Date.now.addingTimeInterval(180))
    }
}

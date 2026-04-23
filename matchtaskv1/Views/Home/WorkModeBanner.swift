import SwiftUI

// MARK: - WorkModeBanner
// Subtle banner at top of feed when work mode is active.

struct WorkModeBanner: View {
    var body: some View {
        HStack(spacing: MTSpacing.sm) {
            Image(systemName: "bolt.fill")
                .font(.caption)
                .foregroundColor(MTColor.warning)
            Text("Work Mode On")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(MTColor.textPrimary)
            Text("Showing high-payout, nearby tasks")
                .font(.caption)
                .foregroundColor(MTColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, MTSpacing.sm)
        .background(MTColor.warning.opacity(0.1))
    }
}

#Preview {
    WorkModeBanner()
}

import SwiftUI

// MARK: - ReputationBadge
// Displays reputation score prominently. Shows "--/100" until enough tasks completed.

struct ReputationBadge: View {
    let score: Double?
    let hasReputation: Bool

    var body: some View {
        HStack(spacing: MTSpacing.sm) {
            Image(systemName: "star.fill")
                .foregroundColor(hasReputation ? badgeColor : MTColor.textTertiary)

            if hasReputation, let score {
                Text("\(Int(score))")
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(MTColor.textPrimary)
                Text("/ 100")
                    .font(.subheadline)
                    .foregroundColor(MTColor.textSecondary)
            } else {
                Text("-- / 100")
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(MTColor.textTertiary)
            }
        }
    }

    /// Color based on score tier
    private var badgeColor: Color {
        guard let score else { return MTColor.textTertiary }
        switch score {
        case 80...100: return MTColor.success
        case 60..<80: return MTColor.warning
        default: return MTColor.error
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        ReputationBadge(score: 92, hasReputation: true)
        ReputationBadge(score: 67, hasReputation: true)
        ReputationBadge(score: nil, hasReputation: false)
    }
}

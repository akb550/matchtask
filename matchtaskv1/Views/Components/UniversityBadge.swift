import SwiftUI

// MARK: - UniversityBadge
// Shows verified university affiliation.

struct UniversityBadge: View {
    let university: String

    var body: some View {
        HStack(spacing: MTSpacing.xs) {
            Image(systemName: "checkmark.seal.fill")
                .font(.caption)
                .foregroundColor(MTColor.primary)
            Text(university)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(MTColor.textSecondary)
        }
        .padding(.horizontal, MTSpacing.sm)
        .padding(.vertical, MTSpacing.xxs)
        .background(MTColor.primary.opacity(0.08))
        .clipShape(Capsule())
    }
}

#Preview {
    UniversityBadge(university: "UCLA")
}

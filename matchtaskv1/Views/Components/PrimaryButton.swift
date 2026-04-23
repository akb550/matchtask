import SwiftUI

// MARK: - PrimaryButton
// Reusable full-width action button matching the MatchTask design system.

struct PrimaryButton: View {
    let title: String
    let isLoading: Bool
    let isEnabled: Bool
    let action: () -> Void

    init(_ title: String, isLoading: Bool = false, isEnabled: Bool = true, action: @escaping () -> Void) {
        self.title = title
        self.isLoading = isLoading
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Group {
                if isLoading {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text(title)
                        .fontWeight(.semibold)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(isEnabled ? MTColor.primary : MTColor.border)
            .foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: MTRadius.md))
        }
        .disabled(!isEnabled || isLoading)
    }
}

#Preview {
    VStack(spacing: 12) {
        PrimaryButton("Accept Task") {}
        PrimaryButton("Loading...", isLoading: true) {}
        PrimaryButton("Disabled", isEnabled: false) {}
    }
    .padding()
}

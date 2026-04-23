import SwiftUI

// MARK: - SignUpView
// University email signup with .edu validation.

struct SignUpView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = AuthViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: MTSpacing.xxl) {
                    // Header
                    VStack(spacing: MTSpacing.sm) {
                        Text("Create Account")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .foregroundColor(MTColor.textPrimary)

                        Text("Use your university .edu email")
                            .font(.subheadline)
                            .foregroundColor(MTColor.textSecondary)
                    }
                    .padding(.top, MTSpacing.xxxl)

                    // Form fields
                    VStack(spacing: MTSpacing.lg) {
                        TextField("Display Name", text: $viewModel.displayName)
                            .textFieldStyle(.roundedBorder)
                            .textContentType(.name)
                            .autocorrectionDisabled()

                        TextField("University Email (.edu)", text: $viewModel.email)
                            .textFieldStyle(.roundedBorder)
                            .textContentType(.emailAddress)
                            .keyboardType(.emailAddress)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)

                        SecureField("Password (min 8 characters)", text: $viewModel.password)
                            .textFieldStyle(.roundedBorder)
                            .textContentType(.newPassword)

                        SecureField("Confirm Password", text: $viewModel.confirmPassword)
                            .textFieldStyle(.roundedBorder)
                            .textContentType(.newPassword)

                        // Error message
                        if let error = viewModel.errorMessage {
                            Text(error)
                                .font(.caption)
                                .foregroundColor(MTColor.error)
                                .multilineTextAlignment(.center)
                        }

                        // Sign up button
                        Button {
                            Task {
                                await viewModel.signUp(appState: appState)
                                if appState.isAuthenticated {
                                    dismiss()
                                }
                            }
                        } label: {
                            Group {
                                if viewModel.isLoading {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Text("Sign Up")
                                        .fontWeight(.semibold)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(MTColor.primary)
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: MTRadius.md))
                        }
                        .disabled(viewModel.isLoading)
                    }
                    .padding(.horizontal, MTSpacing.xxl)

                    // Terms notice
                    Text("By signing up, you agree to our Terms of Service and Community Rules.")
                        .font(.caption)
                        .foregroundColor(MTColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, MTSpacing.xxxl)
                }
            }
            .background(MTColor.background)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    SignUpView()
        .environment(AppState())
}

import SwiftUI

// MARK: - LoginView
// Clean, minimal login screen. Electric blue primary action.

struct LoginView: View {
    @Environment(AppState.self) private var appState
    @State private var viewModel = AuthViewModel()

    var body: some View {
        NavigationStack {
            VStack(spacing: MTSpacing.xxl) {
                Spacer()

                // App branding
                VStack(spacing: MTSpacing.sm) {
                    Text("MatchTask")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .foregroundColor(MTColor.textPrimary)

                    Text("Campus tasks, instantly.")
                        .font(.subheadline)
                        .foregroundColor(MTColor.textSecondary)
                }

                Spacer()

                // Login form
                VStack(spacing: MTSpacing.lg) {
                    TextField("Email", text: $viewModel.email)
                        .textFieldStyle(.roundedBorder)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)

                    SecureField("Password", text: $viewModel.password)
                        .textFieldStyle(.roundedBorder)
                        .textContentType(.password)

                    // Error message
                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(MTColor.error)
                            .multilineTextAlignment(.center)
                    }

                    // Login button
                    Button {
                        Task { await viewModel.login(appState: appState) }
                    } label: {
                        Group {
                            if viewModel.isLoading {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text("Log In")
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

                // Sign up link
                Button {
                    viewModel.showSignUp = true
                } label: {
                    HStack(spacing: MTSpacing.xs) {
                        Text("Don't have an account?")
                            .foregroundColor(MTColor.textSecondary)
                        Text("Sign Up")
                            .fontWeight(.semibold)
                            .foregroundColor(MTColor.primary)
                    }
                    .font(.subheadline)
                }

                Spacer()
            }
            .background(MTColor.background)
            .sheet(isPresented: $viewModel.showSignUp) {
                SignUpView()
            }
        }
    }
}

#Preview {
    LoginView()
        .environment(AppState())
}

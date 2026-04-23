import SwiftUI
import os

// MARK: - ProofSubmissionView
// Provider submits proof: camera capture (no camera roll), code entry, or both.

struct ProofSubmissionView: View {
    let taskId: UUID
    let slotId: UUID
    let proofRequirement: ProofRequirement

    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var codeEntry = ""
    @State private var capturedImageData: Data?
    @State private var showCamera = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var isSuccess = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: MTSpacing.xxl) {
                    // Instructions
                    VStack(spacing: MTSpacing.sm) {
                        Image(systemName: proofIcon)
                            .font(.system(size: 48))
                            .foregroundColor(MTColor.primary)

                        Text("Submit Proof")
                            .font(.title2)
                            .fontWeight(.bold)

                        Text(proofInstructions)
                            .font(.subheadline)
                            .foregroundColor(MTColor.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, MTSpacing.xl)

                    // Photo capture section
                    if requiresPhoto {
                        VStack(spacing: MTSpacing.md) {
                            if capturedImageData != nil {
                                // Show captured indicator
                                HStack {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(MTColor.success)
                                    Text("Photo captured")
                                        .font(.subheadline)
                                        .foregroundColor(MTColor.success)
                                }
                                .padding(MTSpacing.lg)
                                .frame(maxWidth: .infinity)
                                .background(MTColor.success.opacity(0.1))
                                .clipShape(RoundedRectangle(cornerRadius: MTRadius.sm))
                            }

                            Button {
                                showCamera = true
                            } label: {
                                Label(capturedImageData != nil ? "Retake Photo" : "Capture Photo", systemImage: "camera.fill")
                                    .fontWeight(.medium)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 50)
                                    .background(MTColor.secondaryBackground)
                                    .foregroundColor(MTColor.primary)
                                    .clipShape(RoundedRectangle(cornerRadius: MTRadius.md))
                            }
                        }
                    }

                    // Code entry section
                    if requiresCode {
                        VStack(alignment: .leading, spacing: MTSpacing.sm) {
                            Text("Confirmation Code")
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(MTColor.textPrimary)

                            TextField("Enter the confirmation code from the task poster", text: $codeEntry)
                                .font(.title3)
                                .fontWeight(.medium)
                                .multilineTextAlignment(.center)
                                .padding(MTSpacing.md)
                                .background(MTColor.secondaryBackground)
                                .clipShape(RoundedRectangle(cornerRadius: MTRadius.sm))
                        }
                    }

                    // Error
                    if let error = errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(MTColor.error)
                    }

                    // Success
                    if isSuccess {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(MTColor.success)
                            Text("Proof submitted successfully!")
                                .foregroundColor(MTColor.success)
                        }
                    }

                    // Submit button
                    Button {
                        Task { await submitProof() }
                    } label: {
                        Group {
                            if isSubmitting {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text("Submit Proof")
                                    .fontWeight(.semibold)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(canSubmit ? MTColor.primary : MTColor.border)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: MTRadius.md))
                    }
                    .disabled(!canSubmit || isSubmitting)

                    Text("After submission, a 24-hour dispute window begins.")
                        .font(.caption)
                        .foregroundColor(MTColor.textTertiary)
                        .multilineTextAlignment(.center)
                }
                .padding(MTSpacing.xl)
            }
            .background(MTColor.background)
            .navigationTitle("Submit Proof")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPickerView(imageData: $capturedImageData)
            }
        }
    }

    // MARK: - Helpers

    private var requiresPhoto: Bool {
        proofRequirement == .photo || proofRequirement == .photoAndCode
    }

    private var requiresCode: Bool {
        proofRequirement == .code || proofRequirement == .photoAndCode
    }

    private var canSubmit: Bool {
        switch proofRequirement {
        case .none: return true
        case .photo: return capturedImageData != nil
        case .code: return !codeEntry.trimmed.isEmpty
        case .photoAndCode: return capturedImageData != nil && !codeEntry.trimmed.isEmpty
        }
    }

    private var proofIcon: String {
        switch proofRequirement {
        case .none: return "checkmark.circle"
        case .photo: return "camera"
        case .code: return "number"
        case .photoAndCode: return "camera.badge.ellipsis"
        }
    }

    private var proofInstructions: String {
        switch proofRequirement {
        case .none: return "Confirm that you've completed this task."
        case .photo: return "Take a photo as proof of completion."
        case .code: return "Enter the confirmation code provided by the task poster."
        case .photoAndCode: return "Take a photo and enter the confirmation code."
        }
    }

    private func submitProof() async {
        guard let providerId = appState.authUserId, let token = appState.accessToken else { return }
        isSubmitting = true
        errorMessage = nil

        do {
            switch proofRequirement {
            case .none:
                _ = try await ProofService.shared.submitCodeProof(
                    code: "none_required",
                    taskId: taskId, slotId: slotId, providerId: providerId,
                    accessToken: token
                )
            case .photo:
                guard let imageData = capturedImageData else { return }
                _ = try await ProofService.shared.uploadPhotoProof(
                    imageData: imageData,
                    taskId: taskId, slotId: slotId, providerId: providerId,
                    metadata: nil, accessToken: token
                )
            case .code:
                _ = try await ProofService.shared.submitCodeProof(
                    code: codeEntry.trimmed,
                    taskId: taskId, slotId: slotId, providerId: providerId,
                    accessToken: token
                )
            case .photoAndCode:
                guard let imageData = capturedImageData else { return }
                _ = try await ProofService.shared.submitPhotoAndCodeProof(
                    imageData: imageData, code: codeEntry.trimmed,
                    taskId: taskId, slotId: slotId, providerId: providerId,
                    metadata: nil, accessToken: token
                )
            }

            isSuccess = true
            AppLogger.proof.debug("Proof submitted successfully")
            try? await Task.sleep(for: .seconds(1))
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
            AppLogger.proof.error("Proof submission failed: \(error.localizedDescription)")
        }

        isSubmitting = false
    }
}

import SwiftUI
import UIKit
import os

// MARK: - CameraPickerView
// Wraps UIImagePickerController for camera-only capture (no photo library).
// Used by providers to submit photo proof for task completion.
// Rule: Avoid duplication — single camera picker for proof flow.

struct CameraPickerView: UIViewControllerRepresentable {
    @Binding var imageData: Data?
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPickerView

        init(_ parent: CameraPickerView) {
            self.parent = parent
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            let p = self.parent
            if let image = info[.originalImage] as? UIImage {
                // Compress to JPEG for upload (ProofService expects image/jpeg)
                let data = image.jpegData(compressionQuality: 0.85)
                p.imageData = data
                AppLogger.proof.debug("Camera captured photo, size: \(data?.count ?? 0) bytes")
            }
            p.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            self.parent.dismiss()
        }
    }
}

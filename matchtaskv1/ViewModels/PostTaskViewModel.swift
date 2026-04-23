import Foundation
import os
import CoreLocation

// MARK: - PostTaskViewModel
// Drives the task posting flow with field validation and fee calculation.

@Observable
final class PostTaskViewModel {
    // Required fields
    var title = ""
    var payoutText = ""
    var category: TaskCategory = .errands
    var completeByDate = Calendar.current.date(byAdding: .hour, value: 4, to: Date.now)!

    // Optional / advanced fields
    var description = ""
    var locationType: TaskLocationType = .physical
    var latitude: Double?
    var longitude: Double?
    var radiusMeters: Double = TaskConfig.defaultRadiusMeters
    var proofRequirement: ProofRequirement = .photo
    var isMultiSlot = false
    var totalSlots = 1
    var offersEnabled = true

    // UI state
    var isLoading = false
    var errorMessage: String?
    var showLocationPicker = false
    var isPostSuccessful = false

    private let taskService = TaskService.shared

    // MARK: - Computed Properties

    /// Parsed payout amount
    var providerPayout: Double {
        Double(payoutText) ?? 0
    }

    /// Live fee breakdown based on current payout
    var feeBreakdown: FeeBreakdown {
        FeeConfig.breakdown(providerPayout: providerPayout)
    }

    /// Whether the form is ready to submit
    var isValid: Bool {
        !title.trimmed.isEmpty
        && providerPayout >= 0.01
        && completeByDate > Date.now
        && title.count <= TaskConfig.maxTitleLength
    }

    // MARK: - Post Task

    func postTask(creatorId: UUID, accessToken: String) async {
        guard isValid else {
            errorMessage = "Please fill in all required fields."
            return
        }

        isLoading = true
        errorMessage = nil
        AppLogger.tasks.debug("PostTaskViewModel: posting task '\(self.title)' — payout: \(self.providerPayout)")

        do {
            let request = CreateTaskRequest(
                creatorId: creatorId,
                title: title.trimmed,
                description: description.trimmed.isEmpty ? nil : description.trimmed,
                category: category,
                providerPayout: providerPayout,
                locationType: locationType,
                latitude: locationType == .physical ? latitude : nil,
                longitude: locationType == .physical ? longitude : nil,
                radiusMeters: locationType == .physical ? radiusMeters : nil,
                completeByDeadline: completeByDate,
                proofRequirement: proofRequirement,
                totalSlots: isMultiSlot ? max(1, totalSlots) : 1,
                offersEnabled: offersEnabled
            )

            _ = try await taskService.createTask(request, accessToken: accessToken)
            isPostSuccessful = true
            AppLogger.tasks.debug("PostTaskViewModel: task posted successfully")
        } catch {
            AppLogger.tasks.error("PostTaskViewModel: post failed — \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    /// Resets all fields for a new posting
    func reset() {
        title = ""
        payoutText = ""
        description = ""
        category = .errands
        locationType = .physical
        latitude = nil
        longitude = nil
        radiusMeters = TaskConfig.defaultRadiusMeters
        completeByDate = Calendar.current.date(byAdding: .hour, value: 4, to: Date.now)!
        proofRequirement = .photo
        isMultiSlot = false
        totalSlots = 1
        offersEnabled = true
        errorMessage = nil
        isPostSuccessful = false
    }
}

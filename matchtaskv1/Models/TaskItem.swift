import Foundation
import CoreLocation

// MARK: - TaskItem
// The atomic unit of MatchTask: a micro-contract between creator and provider.

struct TaskItem: Codable, Identifiable, Hashable {
    let id: UUID
    let creatorId: UUID
    var title: String
    var description: String?
    var category: TaskCategory
    var providerPayout: Double
    /// Original posted price; set when task created. When offer accepted, providerPayout becomes offer amount, listedPayout stays.
    var listedPayout: Double?
    var state: TaskState
    var locationType: TaskLocationType
    var latitude: Double?
    var longitude: Double?
    var radiusMeters: Double?
    var completeByDeadline: Date
    var proofRequirement: ProofRequirement
    var totalSlots: Int
    var filledSlots: Int
    var offersEnabled: Bool
    var createdAt: Date
    var updatedAt: Date

    // Joined fields (populated on fetch, not stored)
    var creatorDisplayName: String?
    var creatorReputation: Double?
    var distanceMeters: Double?

    enum CodingKeys: String, CodingKey {
        case id
        case creatorId = "creator_id"
        case title
        case description
        case category
        case providerPayout = "provider_payout"
        case listedPayout = "listed_payout"
        case state
        case locationType = "location_type"
        case latitude
        case longitude
        case radiusMeters = "radius_meters"
        case completeByDeadline = "complete_by_deadline"
        case proofRequirement = "proof_requirement"
        case totalSlots = "total_slots"
        case filledSlots = "filled_slots"
        case offersEnabled = "offers_enabled"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case creatorDisplayName = "creator_display_name"
        case creatorReputation = "creator_reputation"
        case distanceMeters = "distance_meters"
    }

    /// Remaining slots available for acceptance
    var remainingSlots: Int {
        max(0, totalSlots - filledSlots)
    }

    /// Whether all slots are filled
    var isFull: Bool {
        remainingSlots == 0
    }

    /// Whether this is a multi-slot task
    var isMultiSlot: Bool {
        totalSlots > 1
    }

    /// True when task had an offer accepted (custom price differs from original)
    var hasAcceptedOffer: Bool {
        guard let listed = listedPayout else { return false }
        return abs(listed - providerPayout) > 0.001
    }

    /// Fee breakdown for the creator
    var feeBreakdown: FeeBreakdown {
        FeeConfig.breakdown(providerPayout: providerPayout)
    }

    /// Formatted distance display
    var distanceDisplay: String {
        guard locationType == .physical else { return "Remote" }
        guard let distance = distanceMeters else { return "Nearby" }
        if distance < 160 { return "< 0.1 mi" }
        let miles = distance / 1609.34
        return String(format: "%.1f mi", miles)
    }

    /// Coordinate for map display
    var coordinate: CLLocationCoordinate2D? {
        guard let lat = latitude, let lng = longitude else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }

    /// Estimated $/hr based on deadline
    var estimatedHourlyRate: Double? {
        let hoursUntilDeadline = completeByDeadline.timeIntervalSince(createdAt) / 3600
        guard hoursUntilDeadline > 0 else { return nil }
        return providerPayout / hoursUntilDeadline
    }
}

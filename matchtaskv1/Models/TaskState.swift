import Foundation

// MARK: - TaskState
// Server-enforced state machine for task lifecycle.
// All transitions are validated both client-side (for UI) and server-side (for security).

enum TaskState: String, Codable, CaseIterable {
    case posted = "posted"
    case accepted = "accepted"
    case proofSubmitted = "proof_submitted"
    case pendingConfirmation = "pending_confirmation"
    case completed = "completed"
    case fundsReleased = "funds_released"
    case cancelled = "cancelled"
    case disputed = "disputed"
    case resolved = "resolved"
    case refunded = "refunded"

    /// Valid next states from the current state
    var allowedTransitions: [TaskState] {
        switch self {
        case .posted:
            return [.accepted, .cancelled]
        case .accepted:
            return [.proofSubmitted, .cancelled]
        case .proofSubmitted:
            return [.pendingConfirmation]
        case .pendingConfirmation:
            return [.completed, .disputed]
        case .completed:
            return [.fundsReleased]
        case .disputed:
            return [.resolved]
        case .resolved:
            return [.fundsReleased, .refunded]
        case .fundsReleased, .cancelled, .refunded:
            return []
        }
    }

    /// Validates whether a transition to the target state is allowed
    func canTransition(to target: TaskState) -> Bool {
        allowedTransitions.contains(target)
    }

    /// Whether the task is in a terminal state
    var isTerminal: Bool {
        self == .fundsReleased || self == .cancelled || self == .refunded
    }

    /// Whether the task is considered "active" (not terminal)
    var isActive: Bool {
        !isTerminal
    }

    /// Human-readable display label
    var displayLabel: String {
        switch self {
        case .posted: return "Open"
        case .accepted: return "Accepted"
        case .proofSubmitted: return "Proof Submitted"
        case .pendingConfirmation: return "Pending Confirmation"
        case .completed: return "Completed"
        case .fundsReleased: return "Funds Released"
        case .cancelled: return "Cancelled"
        case .disputed: return "Disputed"
        case .resolved: return "Resolved"
        case .refunded: return "Refunded"
        }
    }
}

// MARK: - Proof Requirement

enum ProofRequirement: String, Codable, CaseIterable {
    case none = "none"
    case photo = "photo"
    case code = "code"
    case photoAndCode = "photo_and_code"

    var displayLabel: String {
        switch self {
        case .none: return "None"
        case .photo: return "Photo"
        case .code: return "Code"
        case .photoAndCode: return "Photo + Code"
        }
    }
}

// MARK: - Task Location Type

enum TaskLocationType: String, Codable {
    case physical = "physical"
    case remote = "remote"

    var displayLabel: String {
        switch self {
        case .physical: return "In Person"
        case .remote: return "Remote"
        }
    }
}

// MARK: - Task Category

enum TaskCategory: String, Codable, CaseIterable {
    case delivery = "delivery"
    case moving = "moving"
    case cleaning = "cleaning"
    case tutoring = "tutoring"
    case techHelp = "tech_help"
    case research = "research"
    case errands = "errands"
    case photography = "photography"
    case design = "design"
    case writing = "writing"
    case other = "other"

    var displayLabel: String {
        switch self {
        case .delivery: return "Delivery"
        case .moving: return "Moving"
        case .cleaning: return "Cleaning"
        case .tutoring: return "Tutoring"
        case .techHelp: return "Tech Help"
        case .research: return "Research"
        case .errands: return "Errands"
        case .photography: return "Photography"
        case .design: return "Design"
        case .writing: return "Writing"
        case .other: return "Other"
        }
    }
}

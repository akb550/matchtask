import Foundation

// MARK: - ActivitySegment
// Activity tab segments. Separate file ensures it's in scope for TaskClassificationHelpers and ActivityViewModel.

enum ActivitySegment: String, CaseIterable {
    case active = "Active"
    case pending = "Pending"
    case past = "Past"
    case disputes = "Disputes"
}

import Foundation

// MARK: - ViewerContext
// Presentation context for TaskViewerContent. Affects layout/spacing, not content or actions.
// Rule: Single source of truth for task viewer presentation modes.

enum ViewerContext {
    /// Full-screen task viewer (from Home feed or Activity tap)
    case fullScreen

    /// 80% height modal with swipe carousel (from Your Tasks)
    case sheet80Carousel
}

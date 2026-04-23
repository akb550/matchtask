import Foundation

// MARK: - App Configuration
// Central place for all configuration constants.
// Replace placeholder values with real credentials before connecting to Supabase.

enum AppConfig {
    // Supabase — replace with your project values
    static let supabaseURL = "https://sfqwlsrecsacyeachaxp.supabase.co"
    static let supabaseAnonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InNmcXdsc3JlY3NhY3llYWNoYXhwIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzIyMjM4OTMsImV4cCI6MjA4Nzc5OTg5M30.SUodme8UO4VGITatm20tCFi77T68jM1LTIfYJ1_mKqI"

    // Storage bucket for proof photos
    static let proofStorageBucket = "proof-photos"

    // App metadata
    static let appName = "MatchTask"
    static let appVersion = "1.0.0"
}

enum FeeConfig {
    // Platform fee percentage charged on top of provider payout
    static let platformFeeRate: Double = 0.07

    // Stripe processing fee (standard US rate)
    static let stripeFeeRate: Double = 0.029
    static let stripeFeeFixed: Double = 0.30

    /// Calculates the full fee breakdown for a given provider payout
    static func breakdown(providerPayout: Double) -> FeeBreakdown {
        let platformFee = (providerPayout * platformFeeRate).rounded(toPlaces: 2)
        let subtotal = providerPayout + platformFee
        let processingFee = (subtotal * stripeFeeRate + stripeFeeFixed).rounded(toPlaces: 2)
        let total = (subtotal + processingFee).rounded(toPlaces: 2)
        return FeeBreakdown(
            providerPayout: providerPayout,
            platformFee: platformFee,
            processingFee: processingFee,
            total: total
        )
    }
}

struct FeeBreakdown {
    let providerPayout: Double
    let platformFee: Double
    let processingFee: Double
    let total: Double
}

enum TaskConfig {
    // Dispute window duration in seconds (24 hours)
    static let disputeWindowSeconds: TimeInterval = 24 * 60 * 60

    // Minimum reputation tasks required before score is shown
    static let reputationMinTasks = 3

    // Default search radius in meters
    static let defaultRadiusMeters: Double = 1600 // ~1 mile

    // Maximum task title length
    static let maxTitleLength = 100

    // Maximum task description length
    static let maxDescriptionLength = 2000
}

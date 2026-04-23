import Foundation
import os

// MARK: - Debug Logging Utility
// Structured logger wrapping os.Logger for consistent debug output.
// Usage: AppLogger.auth.debug("User logged in: \(userId)")

enum AppLogger {
    static let auth = Logger(subsystem: "com.matchtask", category: "Auth")
    static let tasks = Logger(subsystem: "com.matchtask", category: "Tasks")
    static let payments = Logger(subsystem: "com.matchtask", category: "Payments")
    static let proof = Logger(subsystem: "com.matchtask", category: "Proof")
    static let chat = Logger(subsystem: "com.matchtask", category: "Chat")
    static let disputes = Logger(subsystem: "com.matchtask", category: "Disputes")
    static let reputation = Logger(subsystem: "com.matchtask", category: "Reputation")
    static let network = Logger(subsystem: "com.matchtask", category: "Network")
    static let ui = Logger(subsystem: "com.matchtask", category: "UI")
    static let general = Logger(subsystem: "com.matchtask", category: "General")
}

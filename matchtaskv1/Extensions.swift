import Foundation

// MARK: - Double Extensions

extension Double {
    /// Rounds to the specified number of decimal places
    func rounded(toPlaces places: Int) -> Double {
        let divisor = pow(10.0, Double(places))
        return (self * divisor).rounded() / divisor
    }

    /// Formats as currency string (e.g. "$12.50")
    var asCurrency: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: self)) ?? "$0.00"
    }
}

// MARK: - Date Extensions

extension Date {
    /// Returns a human-readable countdown: days (if 1+), hours, minutes, seconds.
    /// Example: "2d 5h 12m 30s left" or "1h 30m 45s left"
    func timeRemainingString() -> String {
        let interval = self.timeIntervalSince(Date.now)
        guard interval > 0 else { return "Expired" }

        let total = Int(interval)
        let days = total / 86400
        let hours = (total % 86400) / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60

        var parts: [String] = []
        if days >= 1 {
            parts.append("\(days)d")
        }
        parts.append("\(hours)h")
        parts.append("\(minutes)m")
        parts.append("\(seconds)s")
        return parts.joined(separator: " ") + " left"
    }

    /// True if date is within the next hour (deadline urgency)
    var isUrgent: Bool {
        timeIntervalSince(Date.now) < 3600 && timeIntervalSince(Date.now) > 0
    }

    /// True if date is within 2 hours (subtle urgency)
    var isWithinTwoHours: Bool {
        let interval = timeIntervalSince(Date.now)
        return interval > 0 && interval < 7200
    }

    /// True if date has passed
    var isExpired: Bool {
        self < Date.now
    }

    /// "Due at 3:45 PM" format
    var dueAtString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: self)
    }
}

// MARK: - String Extensions

extension String {
    /// Validates that the string is a .edu email address
    var isEduEmail: Bool {
        let pattern = #"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.edu$"#
        return range(of: pattern, options: .regularExpression) != nil
    }

    /// Trims whitespace and newlines
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

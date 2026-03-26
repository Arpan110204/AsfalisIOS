import Foundation

/// Tracks IoT wearable SOS state on iOS.
/// Mirrors Android's IotSosTracker.kt — same timing constants.
enum IotSosTracker {

    private static let hardwareCooldownSeconds = 600.0  // 10 minutes
    private static let recentDispatchWindowSeconds = 60.0

    private(set) static var activeAlertId: String?     = nil
    private(set) static var isDispatched: Bool          = false
    private static var alertCreatedAt: Date?            = nil
    private static var alertDispatchedAt: Date?         = nil
    private static var cooldownEndAt: Date?             = nil

    static func onHardwareAlertCreated(alertId: String) {
        activeAlertId    = alertId
        isDispatched     = false
        alertCreatedAt   = Date()
        alertDispatchedAt = nil
        cooldownEndAt    = Date().addingTimeInterval(hardwareCooldownSeconds)
    }

    static func onAlertDispatched() {
        isDispatched      = true
        alertDispatchedAt = Date()
    }

    static func onAlertResolved() {
        activeAlertId    = nil
        isDispatched     = false
        alertCreatedAt   = nil
        alertDispatchedAt = nil
        // Keep cooldown running even after resolution
    }

    static func isInHardwareCooldown() -> Bool {
        guard let end = cooldownEndAt else { return false }
        return Date() < end
    }

    /// True if there's an active countdown OR if the SOS was dispatched within 60 s
    static func isActiveOrRecentlyDispatched() -> Bool {
        if activeAlertId != nil { return true }
        if let dispatchedAt = alertDispatchedAt {
            return Date().timeIntervalSince(dispatchedAt) < recentDispatchWindowSeconds
        }
        return false
    }
}

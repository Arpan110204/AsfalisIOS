import Foundation
import Combine

/// Global session-expired signal — mirrors Kotlin SessionManager.kt
/// Observed by ContentView to show the session expired dialog.
final class SessionManager: ObservableObject {

    static let shared = SessionManager()
    private init() {}

    @Published private(set) var sessionExpired = false

    func markExpired() {
        DispatchQueue.main.async { self.sessionExpired = true }
    }

    func clearExpiry() {
        DispatchQueue.main.async { self.sessionExpired = false }
    }
}

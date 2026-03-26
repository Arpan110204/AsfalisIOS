import Foundation
import UIKit

/// URLSessionWebSocketTask-based Socket.IO live location manager.
/// Mirrors Android's LocationSocketManager.kt.
final class LocationSocketManager: ObservableObject {

    @Published private(set) var isConnected = false

    private var webSocketTask: URLSessionWebSocketTask?
    private let session = URLSession.shared
    private var pingTimer: Timer?

    func connect(alertId: String) {
        guard let url = URL(string: APIConstants.wsURL + "/socket.io/?transport=websocket") else { return }
        var request = URLRequest(url: url)
        if let token = KeychainTokenManager.shared.accessToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        webSocketTask = session.webSocketTask(with: request)
        webSocketTask?.resume()
        isConnected = true
        startPing()
        receive()
    }

    func sendLocation(latitude: Double, longitude: Double, alertId: String) {
        guard isConnected else { return }
        let payload: [String: Any] = [
            "42": ["location_update", ["lat": latitude, "lng": longitude, "alert_id": alertId]]
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let str = String(data: data, encoding: .utf8) else { return }
        webSocketTask?.send(.string(str)) { _ in }
    }

    func disconnect() {
        pingTimer?.invalidate()
        pingTimer = nil
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        isConnected = false
    }

    private func receive() {
        webSocketTask?.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .success: self.receive()  // keep listening
            case .failure: self.isConnected = false
            }
        }
    }

    private func startPing() {
        pingTimer = Timer.scheduledTimer(withTimeInterval: 25, repeats: true) { [weak self] _ in
            self?.webSocketTask?.sendPing { _ in }
        }
    }
}

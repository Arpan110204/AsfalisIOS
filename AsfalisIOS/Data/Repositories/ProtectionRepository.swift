import Foundation

final class ProtectionRepository {

    private let client = NetworkClient.shared

    func getStatus() async -> Result<ProtectionStatus, NetworkError> {
        return await client.request(endpoint: "protection/status")
    }

    func toggle(isActive: Bool) async -> Result<ProtectionStatus, NetworkError> {
        let body = ToggleProtectionRequest(isActive: isActive)
        return await client.request(endpoint: "protection/toggle", method: "POST", body: body)
    }

    func predict(window: [[Float]], sensorType: String, location: String?, latitude: Double?, longitude: Double?) async -> Result<PredictionResult, NetworkError> {
        let body = SensorWindowRequest(window: window, sensorType: sensorType, location: location, latitude: latitude, longitude: longitude)
        return await client.request(endpoint: "protection/predict", method: "POST", body: body)
    }

    func feedback(alertId: String, isFalseAlarm: Bool) async -> Result<EmptyResponse, NetworkError> {
        let body = FeedbackRequest(isFalseAlarm: isFalseAlarm)
        return await client.request(endpoint: "protection/feedback/\(alertId)", method: "POST", body: body)
    }
}

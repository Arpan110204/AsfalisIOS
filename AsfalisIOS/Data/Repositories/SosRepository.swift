import Foundation

final class SosRepository {

    private let client = NetworkClient.shared

    func triggerSos(triggerType: String, latitude: Double, longitude: Double, accuracy: Float? = nil) async -> Result<SosAlertData, NetworkError> {
        let body = SosTriggerRequest(triggerType: triggerType, latitude: latitude, longitude: longitude, accuracy: accuracy)
        // SOS trigger uses sos_token for auth (long-lived, survives access-token expiry)
        return await client.request(endpoint: "sos/trigger", method: "POST", body: body, useSosToken: true)
    }

    func sendNow(alertId: String) async -> Result<SosAlertData, NetworkError> {
        let body = SosSendNowRequest(alertId: alertId)
        return await client.request(endpoint: "sos/send-now", method: "POST", body: body, useSosToken: true)
    }

    func cancelSos(alertId: String? = nil) async -> Result<EmptyResponse, NetworkError> {
        let body = SosCancelRequest(alertId: alertId)
        return await client.request(endpoint: "sos/cancel", method: "POST", body: body, useSosToken: true)
    }

    func markUserSafe(alertId: String) async -> Result<SosSafeData, NetworkError> {
        let body = SosSafeRequest(alertId: alertId)
        return await client.request(endpoint: "sos/safe", method: "POST", body: body, useSosToken: true)
    }

    func getHistory() async -> Result<[SosHistoryItem], NetworkError> {
        return await client.request(endpoint: "sos/history", method: "GET")
    }
}

import Foundation

// MARK: - Requests

struct SosTriggerRequest: Encodable {
    let triggerType: String
    let latitude: Double
    let longitude: Double
    let accuracy: Float?
}

struct SosSendNowRequest: Encodable {
    let alertId: String
}

struct SosCancelRequest: Encodable {
    let alertId: String?
}

struct SosSafeRequest: Encodable {
    let alertId: String
}

// MARK: - Responses

struct SosAlertData: Decodable {
    let alertId: String
    let triggerType: String?
    let address: String?
    let status: String
    let triggeredAt: String?
    let sentAt: String?
    let resolvedAt: String?
    let resolutionType: String?
    let timezone: String?
    let countdownSeconds: Int?
    let contactsToNotify: Int?
}

struct SosSafeData: Decodable {
    let alertId: String
    let triggerType: String?
    let status: String
    let resolutionType: String?
    let triggeredAt: String?
    let resolvedAt: String?
    let contactsNotified: Int?
    let timezone: String?
}

struct SosHistoryItem: Decodable, Identifiable {
    var id: String { alertId }
    let alertId: String
    let triggerType: String
    let address: String?
    let status: String
    let triggeredAt: String
    let sentAt: String?
    let resolvedAt: String?
    let resolutionType: String?
    let timezone: String?
}

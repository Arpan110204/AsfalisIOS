import Foundation

// MARK: - Requests

struct ToggleProtectionRequest: Encodable {
    let isActive: Bool
}

struct SensorWindowRequest: Encodable {
    let window: [[Float]]
    /// "accelerometer" or "gyroscope"
    let sensorType: String
    let location: String?
    let latitude: Double?
    let longitude: Double?
}

struct FeedbackRequest: Encodable {
    let isFalseAlarm: Bool
}

// MARK: - Responses

struct ProtectionStatus: Decodable {
    let isActive: Bool
    let activatedAt: String?
    let monitoringDurationMinutes: Int?
    let braceletConnected: Bool?
}

struct PredictionResult: Decodable {
    let prediction: Int
    let confidence: Float?
    let sensorType: String?
    let sosSent: Bool
    let alertId: String?
    let message: String?
    let retryAfterSeconds: Int?
}

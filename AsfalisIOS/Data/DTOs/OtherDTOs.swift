import Foundation

// MARK: - Contact DTOs

struct ContactItem: Decodable, Identifiable {
    var id: String { contactId }
    let contactId: String
    let name: String
    let phoneNumber: String
    let isPrimary: Bool?
    let isVerified: Bool?
    let addedAt: String?
}

struct AddContactRequest: Encodable {
    let name: String
    let phoneNumber: String
}

struct UpdateContactRequest: Encodable {
    let name: String?
    let isPrimary: Bool?
}

struct ContactOtpVerifyRequest: Encodable {
    let contactId: String
    let otpCode: String
}

struct ContactOtpData: Decodable {
    let contactId: String
    let expiresInSeconds: Int?
}

// MARK: - User DTOs

struct UserProfile: Decodable {
    let userId: String
    let fullName: String?
    let phoneNumber: String?
    let country: String?
    let customSosMessage: String?
    let profilePictureUrl: String?
    let createdAt: String?
}

struct UpdateProfileRequest: Encodable {
    let fullName: String?
    let customSosMessage: String?
}

struct ChangePasswordRequest: Encodable {
    let currentPassword: String
    let newPassword: String
}

struct DeleteAccountRequest: Encodable {
    let password: String
}

// MARK: - Settings DTOs

struct AppSettings: Decodable {
    let shakeSensitivity: String?
    let sensorType: String?
    let autoSosEnabled: Bool?
    let customSosMessage: String?
}

struct UpdateSettingsRequest: Encodable {
    let shakeSensitivity: String?
    let sensorType: String?
    let autoSosEnabled: Bool?
    let customSosMessage: String?
}

// MARK: - Location DTOs

struct LocationUpdateRequest: Encodable {
    let latitude: Double
    let longitude: Double
    let accuracy: Float?
    let alertId: String?
}

// MARK: - Device DTOs

struct DeviceTokenRequest: Encodable {
    let fcmToken: String
    let platform: String
}

// MARK: - Support DTOs

struct SupportTicket: Decodable, Identifiable {
    var id: String { ticketId }
    let ticketId: String
    let subject: String
    let message: String
    let status: String
    let createdAt: String
}

struct CreateTicketRequest: Encodable {
    let subject: String
    let message: String
}

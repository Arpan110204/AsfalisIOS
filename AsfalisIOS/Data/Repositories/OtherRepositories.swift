import Foundation

final class ContactsRepository {
    private let client = NetworkClient.shared

    func getContacts() async -> Result<[ContactItem], NetworkError> {
        return await client.request(endpoint: "contacts")
    }
    func addContact(name: String, phoneNumber: String) async -> Result<ContactOtpData, NetworkError> {
        let body = AddContactRequest(name: name, phoneNumber: phoneNumber)
        return await client.request(endpoint: "contacts", method: "POST", body: body)
    }
    func verifyContactOtp(contactId: String, otpCode: String) async -> Result<ContactItem, NetworkError> {
        let body = ContactOtpVerifyRequest(contactId: contactId, otpCode: otpCode)
        return await client.request(endpoint: "contacts/\(contactId)/verify", method: "POST", body: body)
    }
    func deleteContact(contactId: String) async -> Result<EmptyResponse, NetworkError> {
        return await client.request(endpoint: "contacts/\(contactId)", method: "DELETE")
    }
    func setPrimary(contactId: String) async -> Result<ContactItem, NetworkError> {
        return await client.request(endpoint: "contacts/\(contactId)/primary", method: "PATCH")
    }
}

final class UserRepository {
    private let client = NetworkClient.shared

    func getProfile() async -> Result<UserProfile, NetworkError> {
        return await client.request(endpoint: "user/profile")
    }
    func updateProfile(fullName: String?, customSosMessage: String?) async -> Result<UserProfile, NetworkError> {
        let body = UpdateProfileRequest(fullName: fullName, customSosMessage: customSosMessage)
        return await client.request(endpoint: "user/profile", method: "PATCH", body: body)
    }
    func changePassword(current: String, new: String) async -> Result<EmptyResponse, NetworkError> {
        let body = ChangePasswordRequest(currentPassword: current, newPassword: new)
        return await client.request(endpoint: "user/change-password", method: "POST", body: body)
    }
    func deleteAccount(password: String) async -> Result<EmptyResponse, NetworkError> {
        let body = DeleteAccountRequest(password: password)
        return await client.request(endpoint: "user/delete", method: "DELETE", body: body)
    }
}

final class SettingsRepository {
    private let client = NetworkClient.shared

    func getSettings() async -> Result<AppSettings, NetworkError> {
        return await client.request(endpoint: "settings")
    }
    func updateSettings(sensitivity: String?, sensorType: String?, autoSosEnabled: Bool?, sosMessage: String?) async -> Result<AppSettings, NetworkError> {
        let body = UpdateSettingsRequest(shakeSensitivity: sensitivity, sensorType: sensorType, autoSosEnabled: autoSosEnabled, customSosMessage: sosMessage)
        return await client.request(endpoint: "settings", method: "PATCH", body: body)
    }
}

final class LocationRepository {
    private let client = NetworkClient.shared

    func updateLocation(latitude: Double, longitude: Double, accuracy: Float? = nil, alertId: String? = nil) async -> Result<EmptyResponse, NetworkError> {
        let body = LocationUpdateRequest(latitude: latitude, longitude: longitude, accuracy: accuracy, alertId: alertId)
        return await client.request(endpoint: "location/update", method: "POST", body: body)
    }
}

final class DeviceRepository {
    private let client = NetworkClient.shared

    func registerFCMToken(_ token: String) async {
        let body = DeviceTokenRequest(fcmToken: token, platform: "ios")
        let _: Result<EmptyResponse, NetworkError> = await client.request(endpoint: "device/register-token", method: "POST", body: body)
    }
}

final class SupportRepository {
    private let client = NetworkClient.shared

    func getTickets() async -> Result<[SupportTicket], NetworkError> {
        return await client.request(endpoint: "support/tickets")
    }
    func createTicket(subject: String, message: String) async -> Result<SupportTicket, NetworkError> {
        let body = CreateTicketRequest(subject: subject, message: message)
        return await client.request(endpoint: "support/tickets", method: "POST", body: body)
    }
}

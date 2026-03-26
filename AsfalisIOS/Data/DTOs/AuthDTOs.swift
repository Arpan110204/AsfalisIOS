import Foundation

// MARK: - Requests

struct PhoneRegisterRequest: Encodable {
    let fullName: String
    let phoneNumber: String
    let password: String
    let country: String
}

struct VerifyPhoneOtpRequest: Encodable {
    let phoneNumber: String
    let otpCode: String
}

struct PhoneLoginRequest: Encodable {
    let phoneNumber: String
    let password: String
    let deviceImei: String?
    let confirmHandover: Bool
}

struct ResendOtpRequest: Encodable {
    let phoneNumber: String
}

struct ForgotPasswordRequest: Encodable {
    let phoneNumber: String
}

struct ResetPasswordRequest: Encodable {
    let phoneNumber: String
    let otpCode: String
    let newPassword: String
}

struct RefreshRequest: Encodable {
    let refreshToken: String
}

struct LogoutRequest: Encodable {
    let refreshToken: String
}

struct GoogleSignInRequest: Encodable {
    let idToken: String
}

struct HandsetChangeStatusRequest: Encodable {
    let phoneNumber: String
    let deviceImei: String
}

// MARK: - Responses

struct PhoneRegisterData: Decodable {
    let phoneNumber: String
    let expiresIn: Int
}

struct ResendOtpData: Decodable {
    let expiresIn: Int
}

struct ForgotPasswordData: Decodable {
    let expiresIn: Int?
}

struct AuthData: Decodable {
    let userId: String
    let fullName: String?
    let phoneNumber: String?
    let isNewUser: Bool?
    let accessToken: String
    let refreshToken: String
    let sosToken: String?
    let expiresIn: Int?
}

struct RefreshData: Decodable {
    let accessToken: String
    let refreshToken: String?
    let expiresIn: Int?
}

struct ValidateData: Decodable {
    let userId: String
    let isValid: Bool
}

struct HandsetChangeStatusData: Decodable {
    let hasPendingRequest: Bool?
    let requestId: String?
    let status: String?
    let eligibleAt: String?
    let remainingSeconds: Int?
    let confirmHandoverRequired: Bool?
}

import Foundation

final class AuthRepository {

    private let client = NetworkClient.shared
    private let tokenManager = KeychainTokenManager.shared

    func registerPhone(fullName: String, phoneNumber: String, password: String, country: String) async -> Result<PhoneRegisterData, NetworkError> {
        let body = PhoneRegisterRequest(fullName: fullName, phoneNumber: phoneNumber, password: password, country: country)
        return await client.request(endpoint: "auth/register/phone", method: "POST", body: body, requiresAuth: false)
    }

    func verifyPhoneOtp(phoneNumber: String, otpCode: String) async -> Result<AuthData, NetworkError> {
        let body = VerifyPhoneOtpRequest(phoneNumber: phoneNumber, otpCode: otpCode)
        let result: Result<AuthData, NetworkError> = await client.request(endpoint: "auth/verify-phone-otp", method: "POST", body: body, requiresAuth: false)
        if case .success(let data) = result {
            tokenManager.storeAuthData(accessToken: data.accessToken, refreshToken: data.refreshToken, sosToken: data.sosToken, expiresIn: data.expiresIn)
        }
        return result
    }

    func loginPhone(phoneNumber: String, password: String, deviceImei: String? = nil, confirmHandover: Bool = false) async -> Result<AuthData, NetworkError> {
        let body = PhoneLoginRequest(phoneNumber: phoneNumber, password: password, deviceImei: deviceImei, confirmHandover: confirmHandover)
        let result: Result<AuthData, NetworkError> = await client.request(endpoint: "auth/login/phone", method: "POST", body: body, requiresAuth: false)
        if case .success(let data) = result {
            tokenManager.storeAuthData(accessToken: data.accessToken, refreshToken: data.refreshToken, sosToken: data.sosToken, expiresIn: data.expiresIn)
        }
        return result
    }

    func resendOtp(phoneNumber: String) async -> Result<ResendOtpData, NetworkError> {
        let body = ResendOtpRequest(phoneNumber: phoneNumber)
        return await client.request(endpoint: "auth/resend-otp", method: "POST", body: body, requiresAuth: false)
    }

    func forgotPassword(phoneNumber: String) async -> Result<ForgotPasswordData, NetworkError> {
        let body = ForgotPasswordRequest(phoneNumber: phoneNumber)
        return await client.request(endpoint: "auth/forgot-password", method: "POST", body: body, requiresAuth: false)
    }

    func resetPassword(phoneNumber: String, otpCode: String, newPassword: String) async -> Result<EmptyResponse, NetworkError> {
        let body = ResetPasswordRequest(phoneNumber: phoneNumber, otpCode: otpCode, newPassword: newPassword)
        return await client.request(endpoint: "auth/reset-password", method: "POST", body: body, requiresAuth: false)
    }

    func logout() async -> Result<EmptyResponse, NetworkError> {
        guard let rt = tokenManager.refreshToken else {
            tokenManager.clearAll()
            return .success(EmptyResponse())
        }
        let body = LogoutRequest(refreshToken: rt)
        let result: Result<EmptyResponse, NetworkError> = await client.request(endpoint: "auth/logout", method: "POST", body: body)
        tokenManager.clearAll()
        return result
    }
}

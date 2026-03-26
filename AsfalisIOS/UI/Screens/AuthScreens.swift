import SwiftUI

// MARK: - Login Screen

struct LoginView: View {
    @Binding var router: AppRoute
    @StateObject private var vm = LoginViewModel()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 28) {
                    // Header
                    VStack(spacing: 8) {
                        Image(systemName: "shield.lefthalf.filled")
                            .font(.system(size: 52, weight: .bold))
                            .foregroundStyle(Color(hex: "#E10600"))
                        Text("Welcome Back").font(.title.bold()).foregroundColor(.white)
                        Text("Sign in to your Asfalis account").font(.subheadline).foregroundColor(.gray)
                    }
                    .padding(.top, 60)

                    // Fields
                    VStack(spacing: 16) {
                        AsfalisTextField(placeholder: "Phone Number", text: $vm.phone, keyboardType: .phonePad)
                        AsfalisSecureField(placeholder: "Password", text: $vm.password)
                    }
                    .padding(.horizontal, 24)

                    // Error
                    if let err = vm.errorMessage {
                        Text(err).font(.caption).foregroundColor(Color(hex: "#E10600"))
                    }

                    // Login button
                    Button(action: {
                        Task { await vm.login { auth in router = auth.isNewUser == true ? .permissions : .main } }
                    }) {
                        if vm.isLoading {
                            ProgressView().tint(.white)
                        } else {
                            Text("Log In").font(.headline).foregroundColor(.white)
                        }
                    }
                    .frame(maxWidth: .infinity).padding()
                    .background(Color(hex: "#E10600")).cornerRadius(14)
                    .disabled(vm.isLoading)
                    .padding(.horizontal, 24)

                    // Forgot password
                    Button("Forgot Password?") { router = .verifyOtp(phone: vm.phone) }
                        .font(.subheadline).foregroundColor(.gray)

                    Divider().background(Color.gray.opacity(0.3)).padding(.horizontal, 24)

                    // Register
                    HStack {
                        Text("Don't have an account?").foregroundColor(.gray)
                        Button("Register") { router = .verifyOtp(phone: "") }
                            .foregroundColor(Color(hex: "#E10600")).bold()
                    }
                    .font(.subheadline)
                    .padding(.bottom, 40)
                }
            }
        }
    }
}

// MARK: - LoginViewModel

@MainActor
final class LoginViewModel: ObservableObject {
    @Published var phone = ""
    @Published var password = ""
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let repo = ServiceLocator.shared.authRepository

    func login(onSuccess: @escaping (AuthData) -> Void) async {
        guard !phone.isEmpty, !password.isEmpty else {
            errorMessage = "Please enter your phone and password."; return
        }
        isLoading = true; errorMessage = nil
        let deviceImei = UIDevice.current.identifierForVendor?.uuidString
        let result = await repo.loginPhone(phoneNumber: phone, password: password, deviceImei: deviceImei)
        isLoading = false
        switch result {
        case .success(let data): onSuccess(data)
        case .failure(let err): errorMessage = err.errorDescription
        }
    }
}

// MARK: - Register Screen

struct RegisterView: View {
    @Binding var router: AppRoute
    @StateObject private var vm = RegisterViewModel()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 8) {
                        Image(systemName: "shield.lefthalf.filled")
                            .font(.system(size: 52, weight: .bold))
                            .foregroundStyle(Color(hex: "#E10600"))
                        Text("Create Account").font(.title.bold()).foregroundColor(.white)
                        Text("Join Asfalis — your safety network").font(.subheadline).foregroundColor(.gray)
                    }.padding(.top, 60)

                    VStack(spacing: 16) {
                        AsfalisTextField(placeholder: "Full Name", text: $vm.fullName)
                        AsfalisTextField(placeholder: "Phone Number", text: $vm.phone, keyboardType: .phonePad)
                        AsfalisTextField(placeholder: "Country", text: $vm.country)
                        AsfalisSecureField(placeholder: "Password", text: $vm.password)
                        AsfalisSecureField(placeholder: "Confirm Password", text: $vm.confirmPassword)
                    }.padding(.horizontal, 24)

                    if let err = vm.errorMessage {
                        Text(err).font(.caption).foregroundColor(Color(hex: "#E10600"))
                    }

                    Button(action: {
                        Task { await vm.register { phone in router = .verifyOtp(phone: phone) } }
                    }) {
                        if vm.isLoading { ProgressView().tint(.white) }
                        else { Text("Create Account").font(.headline).foregroundColor(.white) }
                    }
                    .frame(maxWidth: .infinity).padding()
                    .background(Color(hex: "#E10600")).cornerRadius(14)
                    .disabled(vm.isLoading).padding(.horizontal, 24)

                    Button("Already have an account? Log In") { router = .login }
                        .font(.subheadline).foregroundColor(.gray).padding(.bottom, 40)
                }
            }
        }
    }
}

@MainActor
final class RegisterViewModel: ObservableObject {
    @Published var fullName = ""; @Published var phone = ""
    @Published var country = ""; @Published var password = ""
    @Published var confirmPassword = ""
    @Published var isLoading = false; @Published var errorMessage: String?
    private let repo = ServiceLocator.shared.authRepository

    func register(onSuccess: @escaping (String) -> Void) async {
        guard password == confirmPassword else { errorMessage = "Passwords don't match"; return }
        isLoading = true; errorMessage = nil
        let result = await repo.registerPhone(fullName: fullName, phoneNumber: phone, password: password, country: country)
        isLoading = false
        switch result {
        case .success: onSuccess(phone)
        case .failure(let err): errorMessage = err.errorDescription
        }
    }
}

// MARK: - Verify OTP Screen

struct VerifyOTPView: View {
    let phone: String
    @Binding var router: AppRoute
    @StateObject private var vm: VerifyOTPViewModel

    init(phone: String, router: Binding<AppRoute>) {
        self.phone = phone
        self._router = router
        self._vm = StateObject(wrappedValue: VerifyOTPViewModel(phone: phone))
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 28) {
                Spacer()
                Image(systemName: "message.fill")
                    .font(.system(size: 52)).foregroundStyle(Color(hex: "#E10600"))
                Text("Verify Phone").font(.title.bold()).foregroundColor(.white)
                Text("Enter the OTP sent to \(phone)").font(.subheadline).foregroundColor(.gray)

                AsfalisTextField(placeholder: "Enter OTP", text: $vm.otp, keyboardType: .numberPad)
                    .padding(.horizontal, 24)

                if let err = vm.errorMessage {
                    Text(err).font(.caption).foregroundColor(Color(hex: "#E10600"))
                }

                Button(action: {
                    Task { await vm.verify { router = .main } }
                }) {
                    if vm.isLoading { ProgressView().tint(.white) }
                    else { Text("Verify").font(.headline).foregroundColor(.white) }
                }
                .frame(maxWidth: .infinity).padding()
                .background(Color(hex: "#E10600")).cornerRadius(14)
                .padding(.horizontal, 24)

                Button("Resend OTP") { Task { await vm.resend() } }
                    .font(.subheadline).foregroundColor(.gray)
                Spacer()
            }
        }
    }
}

@MainActor
final class VerifyOTPViewModel: ObservableObject {
    @Published var otp = ""; @Published var isLoading = false; @Published var errorMessage: String?
    private let phone: String
    private let repo = ServiceLocator.shared.authRepository
    init(phone: String) { self.phone = phone }
    func verify(onSuccess: @escaping () -> Void) async {
        isLoading = true; errorMessage = nil
        let result = await repo.verifyPhoneOtp(phoneNumber: phone, otpCode: otp)
        isLoading = false
        switch result { case .success: onSuccess(); case .failure(let e): errorMessage = e.errorDescription }
    }
    func resend() async {
        let _ = await repo.resendOtp(phoneNumber: phone)
    }
}

// MARK: - Reset Password Screen

struct ResetPasswordView: View {
    let phone: String
    @Binding var router: AppRoute
    @State private var otp = ""; @State private var newPassword = ""
    @State private var isLoading = false; @State private var error: String?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 24) {
                Spacer()
                Image(systemName: "lock.rotation").font(.system(size: 52)).foregroundStyle(Color(hex: "#E10600"))
                Text("Reset Password").font(.title.bold()).foregroundColor(.white)
                AsfalisTextField(placeholder: "OTP Code", text: $otp, keyboardType: .numberPad).padding(.horizontal, 24)
                AsfalisSecureField(placeholder: "New Password", text: $newPassword).padding(.horizontal, 24)
                if let e = error { Text(e).font(.caption).foregroundColor(Color(hex: "#E10600")) }
                Button(action: {
                    Task {
                        isLoading = true; error = nil
                        let r = await ServiceLocator.shared.authRepository.resetPassword(phoneNumber: phone, otpCode: otp, newPassword: newPassword)
                        isLoading = false
                        if case .failure(let e2) = r { error = e2.errorDescription } else { router = .login }
                    }
                }) {
                    if isLoading { ProgressView().tint(.white) }
                    else { Text("Reset Password").font(.headline).foregroundColor(.white) }
                }
                .frame(maxWidth: .infinity).padding()
                .background(Color(hex: "#E10600")).cornerRadius(14).padding(.horizontal, 24)
                Spacer()
            }
        }
    }
}

// MARK: - Shared UI Components

struct AsfalisTextField: View {
    var placeholder: String; @Binding var text: String; var keyboardType: UIKeyboardType = .default
    var body: some View {
        TextField(placeholder, text: $text)
            .keyboardType(keyboardType)
            .foregroundColor(.white)
            .padding()
            .background(Color.white.opacity(0.07))
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.15)))
    }
}

struct AsfalisSecureField: View {
    var placeholder: String; @Binding var text: String
    var body: some View {
        SecureField(placeholder, text: $text)
            .foregroundColor(.white)
            .padding()
            .background(Color.white.opacity(0.07))
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.15)))
    }
}

import SwiftUI

/// Root view — handles navigation routing and session-expired dialog.
/// Mirrors Android's AppNavGraph.kt
struct ContentView: View {

    @EnvironmentObject var sessionManager: SessionManager
    @State private var route: AppRoute = .splash

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            routeView
                .transition(.opacity)
                .animation(.easeInOut(duration: 0.25), value: route)
        }
        .preferredColorScheme(.dark)
        // Session expired — mirrors Android's AlertDialog in AppNavGraph
        .alert("Session Expired", isPresented: $sessionManager.sessionExpired) {
            Button("Log In") {
                sessionManager.clearExpiry()
                KeychainTokenManager.shared.clearAll()
                withAnimation { route = .login }
            }
        } message: {
            Text("Your login session has expired. Please log in again to continue.")
        }
    }

    @ViewBuilder
    private var routeView: some View {
        switch route {
        case .splash:      AppSplashView(router: $route)
        case .onboarding:  OnboardingView(router: $route)
        case .permissions: PermissionsView(router: $route)
        case .login:       LoginView(router: $route)
        case .verifyOtp(let phone): VerifyOTPView(phone: phone, router: $route)
        case .resetPassword(let phone): ResetPasswordView(phone: phone, router: $route)
        case .main:        MainTabView(router: $route)
        case .sosAlert(let triggerType, let alertId): SOSAlertView(triggerType: triggerType, existingAlertId: alertId, router: $route)
        case .liveMap:     LiveMapView(router: $route)
        case .contactOtpVerification(let id, let phone, let name, let expires):
            ContactOtpVerificationView(contactId: id, phone: phone, name: name, initialExpiresInSeconds: expires, router: $route)
        }
    }
}

// MARK: - App Route (mirrors Android route strings)

enum AppRoute: Equatable {
    case splash
    case onboarding
    case permissions
    case login
    case verifyOtp(phone: String)
    case resetPassword(phone: String)
    case main
    case sosAlert(triggerType: String, alertId: String?)
    case liveMap
    case contactOtpVerification(contactId: String, phone: String, name: String, expiresInSeconds: Int)
}

// MARK: - Main Tab View (mirrors bottom navigation in AppNavGraph)

struct MainTabView: View {
    @Binding var router: AppRoute
    @EnvironmentObject var autoSOSManager: AutoSOSManager
    @EnvironmentObject var iotWearableManager: IotWearableManager
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView(router: $router)
                .tabItem { Label("Home", systemImage: "house.fill") }
                .tag(0)

            SOSHistoryView(router: $router)
                .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }
                .tag(1)

            TrustedContactsView(router: $router)
                .tabItem { Label("Trusted", systemImage: "person.3.fill") }
                .tag(2)

            ProfileView(router: $router)
                .tabItem { Label("Profile", systemImage: "person.fill") }
                .tag(3)
        }
        .accentColor(Color(hex: "#E10600"))
        .onAppear {
            // Wire IoT wearable navigation callbacks
            iotWearableManager.onTriggered = { alertId in
                router = .sosAlert(triggerType: "iot_button", alertId: alertId)
            }
            autoSOSManager.onDangerDetected = { alertId, triggerType in
                router = .sosAlert(triggerType: triggerType, alertId: alertId)
            }
        }
    }
}

// MARK: - Hex Color helper
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8)  & 0xFF) / 255
        let b = Double(int         & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

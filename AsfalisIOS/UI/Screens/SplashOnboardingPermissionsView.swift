import SwiftUI

// MARK: - Splash Screen

struct AppSplashView: View {
    @Binding var router: AppRoute
    @State private var scale: CGFloat = 0.6
    @State private var opacity: Double = 0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 24) {
                Image(systemName: "shield.lefthalf.filled")
                    .font(.system(size: 72, weight: .bold))
                    .foregroundStyle(Color(hex: "#E10600"))
                    .scaleEffect(scale)
                Text("ASFALIS")
                    .font(.system(size: 36, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .opacity(opacity)
                Text("Your Safety Shield")
                    .font(.subheadline)
                    .foregroundColor(.gray)
                    .opacity(opacity)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.65)) { scale = 1.0 }
            withAnimation(.easeIn(duration: 0.5).delay(0.3)) { opacity = 1 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                if KeychainTokenManager.shared.isLoggedIn {
                    router = .main
                } else {
                    router = .onboarding
                }
            }
        }
    }
}

// MARK: - Onboarding Screen

struct OnboardingView: View {
    @Binding var router: AppRoute
    @State private var page = 0
    private let pages: [(icon: String, title: String, desc: String)] = [
        ("shield.fill", "Always Protected", "Real-time SOS alerts and auto-detection keep you safe 24/7."),
        ("waveform.path.ecg", "Smart Sensor AI", "Accelerometer and gyroscope detect danger automatically."),
        ("person.3.fill", "Trusted Network", "Your emergency contacts are notified instantly with your location.")
    ]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack {
                TabView(selection: $page) {
                    ForEach(pages.indices, id: \.self) { i in
                        VStack(spacing: 32) {
                            Spacer()
                            Image(systemName: pages[i].icon)
                                .font(.system(size: 80, weight: .bold))
                                .foregroundStyle(Color(hex: "#E10600"))
                            Text(pages[i].title)
                                .font(.title.bold())
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                            Text(pages[i].desc)
                                .font(.body)
                                .foregroundColor(.gray)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 40)
                            Spacer()
                        }
                        .tag(i)
                    }
                }
                .tabViewStyle(.page)
                .indexViewStyle(.page(backgroundDisplayMode: .always))

                Button(action: {
                    if page < pages.count - 1 { withAnimation { page += 1 } }
                    else { router = .permissions }
                }) {
                    Text(page < pages.count - 1 ? "Next" : "Get Started")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(hex: "#E10600"))
                        .cornerRadius(14)
                        .padding(.horizontal, 40)
                }
                .padding(.bottom, 50)
            }
        }
    }
}

// MARK: - Permissions Screen

struct PermissionsView: View {
    @Binding var router: AppRoute
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 32) {
                Spacer()
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 60))
                    .foregroundStyle(Color(hex: "#E10600"))
                Text("Permissions Needed")
                    .font(.title.bold()).foregroundColor(.white)
                Text("Asfalis needs Location (Always), Motion, and Bluetooth to protect you.")
                    .font(.body).foregroundColor(.gray)
                    .multilineTextAlignment(.center).padding(.horizontal, 40)
                Spacer()
                Button("Grant Permissions & Continue") {
                    requestPermissions { router = .login }
                }
                .font(.headline).foregroundColor(.white)
                .frame(maxWidth: .infinity).padding()
                .background(Color(hex: "#E10600")).cornerRadius(14)
                .padding(.horizontal, 40).padding(.bottom, 50)
            }
        }
    }
}

private func requestPermissions(completion: @escaping () -> Void) {
    import CoreLocation
    import CoreBluetooth
    let lm = CLLocationManager()
    lm.requestAlwaysAuthorization()
    completion()
}

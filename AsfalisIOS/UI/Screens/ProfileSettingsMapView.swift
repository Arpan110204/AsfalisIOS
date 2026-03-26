import SwiftUI
import MapKit

// MARK: - Profile Screen

struct ProfileView: View {
    @Binding var router: AppRoute
    @StateObject private var vm = ProfileViewModel()

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 24) {
                        // Avatar
                        Circle().fill(Color(hex: "#E10600").opacity(0.15)).frame(width: 90, height: 90)
                            .overlay(Text(vm.initials).font(.title.bold()).foregroundColor(Color(hex: "#E10600")))
                            .padding(.top, 16)
                        Text(vm.profile?.fullName ?? "Loading…").font(.title2.bold()).foregroundColor(.white)
                        Text(vm.profile?.phoneNumber ?? "").font(.subheadline).foregroundColor(.gray)

                        // Info cards
                        VStack(spacing: 1) {
                            ProfileMenuItem(icon: "gearshape.fill", title: "Settings") {
                                vm.showSettings = true
                            }
                            ProfileMenuItem(icon: "questionmark.circle.fill", title: "Help & Support") {}
                            ProfileMenuItem(icon: "doc.text.fill", title: "Privacy Policy") {}
                            ProfileMenuItem(icon: "info.circle.fill", title: "About Asfalis") {}
                            ProfileMenuItem(icon: "rectangle.portrait.and.arrow.right", title: "Log Out", color: Color(hex: "#E10600")) {
                                Task { await vm.logout { router = .login } }
                            }
                        }
                        .background(Color.white.opacity(0.05)).cornerRadius(14)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 40)
                    }
                }
            }
            .navigationTitle("Profile")
            .sheet(isPresented: $vm.showSettings) { SettingsView() }
        }
        .task { await vm.load() }
    }
}

struct ProfileMenuItem: View {
    let icon: String; let title: String; var color: Color = .white; let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: icon).foregroundColor(color).frame(width: 24)
                Text(title).foregroundColor(color)
                Spacer()
                Image(systemName: "chevron.right").foregroundColor(.gray.opacity(0.5))
            }
            .padding(.horizontal, 20).padding(.vertical, 16)
        }
    }
}

@MainActor
final class ProfileViewModel: ObservableObject {
    @Published var profile: UserProfile?; @Published var showSettings = false
    var initials: String { String((profile?.fullName ?? "?").prefix(1)) }
    private let userRepo = ServiceLocator.shared.userRepository
    private let authRepo = ServiceLocator.shared.authRepository
    func load() async {
        if case .success(let p) = await userRepo.getProfile() { profile = p }
    }
    func logout(onDone: () -> Void) async {
        let _ = await authRepo.logout(); onDone()
    }
}

// MARK: - Settings Screen

struct SettingsView: View {
    @StateObject private var vm = SettingsViewModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()
                Form {
                    Section("Auto SOS") {
                        Toggle("Enable Auto SOS", isOn: $vm.autoSosEnabled)
                            .tint(Color(hex: "#E10600"))
                        Picker("Sensor", selection: $vm.sensorType) {
                            Text("Accelerometer").tag("accelerometer")
                            Text("Gyroscope").tag("gyroscope")
                        }
                        Picker("Sensitivity", selection: $vm.sensitivity) {
                            Text("High (14 m/s²)").tag("high")
                            Text("Medium (18 m/s²)").tag("medium")
                            Text("Low (25 m/s²)").tag("low")
                        }
                    }
                    .listRowBackground(Color.white.opacity(0.07))

                    Section("SOS Message") {
                        TextField("Custom SOS message…", text: $vm.sosMessage)
                            .foregroundColor(.white)
                    }
                    .listRowBackground(Color.white.opacity(0.07))

                    Section("IoT Wearable") {
                        AsfalisTextField(placeholder: "Device BLE name (e.g. ESP32_SOS_DEVICE)", text: $vm.deviceName)
                        Button("Save & Connect") { vm.connectWearable() }
                            .foregroundColor(Color(hex: "#E10600"))
                    }
                    .listRowBackground(Color.white.opacity(0.07))

                    Section {
                        Button("Save Settings") { Task { await vm.save() } }
                            .font(.headline).foregroundColor(.white)
                            .frame(maxWidth: .infinity).padding()
                            .background(Color(hex: "#E10600")).cornerRadius(12)
                    }
                    .listRowBackground(Color.clear)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Settings")
            .toolbar { ToolbarItem(placement: .navigationBarLeading) { Button("Done") { dismiss() } } }
        }
        .task { await vm.load() }
        .preferredColorScheme(.dark)
    }
}

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var autoSosEnabled = true
    @Published var sensorType = "accelerometer"
    @Published var sensitivity = "medium"
    @Published var sosMessage = ""
    @Published var deviceName = "ESP32_SOS_DEVICE"
    private let repo = ServiceLocator.shared.settingsRepository

    func load() async {
        if case .success(let s) = await repo.getSettings() {
            autoSosEnabled = s.autoSosEnabled ?? true
            sensorType     = s.sensorType ?? "accelerometer"
            sensitivity    = s.shakeSensitivity ?? "medium"
            sosMessage     = s.customSosMessage ?? ""
        }
    }
    func save() async {
        let _ = await repo.updateSettings(sensitivity: sensitivity, sensorType: sensorType, autoSosEnabled: autoSosEnabled, sosMessage: sosMessage.isEmpty ? nil : sosMessage)
    }
    func connectWearable() {
        UserDefaults.standard.set(deviceName, forKey: "iot_device_name")
        ServiceLocator.shared.iotWearableManager.startListening(deviceName: deviceName)
    }
}

// MARK: - Live Map Screen

struct LiveMapView: View {
    @Binding var router: AppRoute
    @StateObject private var vm = LiveMapViewModel()

    var body: some View {
        ZStack {
            Map(coordinateRegion: $vm.region, showsUserLocation: true,
                userTrackingMode: .constant(.follow))
                .ignoresSafeArea()

            // Close button
            VStack {
                HStack {
                    Button(action: { router = .main }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title).foregroundStyle(.white)
                            .padding(16)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    Spacer()
                }
                .padding(.top, 60).padding(.leading, 16)
                Spacer()
            }
        }
        .onAppear { vm.centerOnUser() }
    }
}

@MainActor
final class LiveMapViewModel: ObservableObject {
    @Published var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 20.5937, longitude: 78.9629),
        span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
    )
    private let locationManager = CLLocationManager()

    func centerOnUser() {
        locationManager.requestWhenInUseAuthorization()
        if let loc = locationManager.location {
            region.center = loc.coordinate
        }
    }
}

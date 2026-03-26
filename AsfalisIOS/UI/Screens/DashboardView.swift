import SwiftUI
import Combine

// MARK: - Dashboard Screen

struct DashboardView: View {
    @Binding var router: AppRoute
    @EnvironmentObject var autoSOSManager: AutoSOSManager
    @EnvironmentObject var iotManager: IotWearableManager
    @StateObject private var vm = DashboardViewModel()

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 24) {
                        // ── Header ────────────────────────────────────────────
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Hello,").font(.subheadline).foregroundColor(.gray)
                                Text(vm.userName.isEmpty ? "Loading…" : vm.userName)
                                    .font(.title2.bold()).foregroundColor(.white)
                            }
                            Spacer()
                            Image(systemName: "shield.lefthalf.filled")
                                .font(.system(size: 28)).foregroundStyle(Color(hex: "#E10600"))
                        }
                        .padding(.horizontal, 24).padding(.top, 16)

                        // ── SOS Button ────────────────────────────────────────
                        Button(action: {
                            router = .sosAlert(triggerType: "manual", alertId: nil)
                        }) {
                            ZStack {
                                Circle()
                                    .fill(Color(hex: "#E10600").opacity(0.15))
                                    .frame(width: 200, height: 200)
                                Circle()
                                    .fill(Color(hex: "#E10600").opacity(0.3))
                                    .frame(width: 160, height: 160)
                                Circle()
                                    .fill(Color(hex: "#E10600"))
                                    .frame(width: 120, height: 120)
                                VStack(spacing: 4) {
                                    Text("SOS").font(.system(size: 36, weight: .black)).foregroundColor(.white)
                                    Text("TAP TO ALERT").font(.caption2.bold()).foregroundColor(.white.opacity(0.8))
                                }
                            }
                        }
                        .padding(.top, 8)

                        // ── Status Cards ────────────────────────────────────
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                            // Auto SOS card
                            StatusCard(
                                icon: "waveform.path.ecg",
                                title: "Auto SOS",
                                value: autoSOSManager.isArmed ? "Armed" : "Off",
                                color: autoSOSManager.isArmed ? .green : .gray
                            ) {
                                if autoSOSManager.isArmed {
                                    autoSOSManager.stop()
                                    Task { await vm.toggleProtection(active: false) }
                                } else {
                                    let s = vm.sensitivity; let st = vm.sensorType
                                    autoSOSManager.start(sensitivity: s, sensorType: st)
                                    Task { await vm.toggleProtection(active: true) }
                                }
                            }

                            // IoT wearable card
                            StatusCard(
                                icon: "applewatch.radiowaves.left.and.right",
                                title: "Wearable",
                                value: iotStatusText,
                                color: iotStatusColor
                            ) {
                                router = .main  // tap to go to settings for pairing
                            }

                            // Cooldown card
                            if autoSOSManager.isCooldownActive {
                                StatusCard(icon: "timer", title: "Cooldown", value: "10 min", color: .orange) {}
                            }

                            // Live map shortcut
                            StatusCard(icon: "map.fill", title: "Live Map", value: "View", color: Color(hex: "#E10600")) {
                                router = .liveMap
                            }
                        }
                        .padding(.horizontal, 24)

                        Spacer(minLength: 40)
                    }
                }
            }
            .navigationBarHidden(true)
        }
        .task { await vm.loadProfile(); await vm.loadSettings() }
    }

    private var iotStatusText: String {
        switch iotManager.connectionState {
        case .connected:    return String(format: "%.1fm", iotManager.proximityDistance)
        case .connecting:   return "Connecting"
        case .disconnected: return "Offline"
        }
    }
    private var iotStatusColor: Color {
        switch iotManager.connectionState {
        case .connected:    return .green
        case .connecting:   return .orange
        case .disconnected: return .gray
        }
    }
}

// MARK: - StatusCard

struct StatusCard: View {
    let icon: String; let title: String; let value: String; let color: Color; let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: icon).font(.title2).foregroundStyle(color)
                Spacer()
                Text(value).font(.headline.bold()).foregroundColor(.white)
                Text(title).font(.caption).foregroundColor(.gray)
            }
            .frame(maxWidth: .infinity, minHeight: 100, alignment: .leading)
            .padding(16)
            .background(Color.white.opacity(0.06))
            .cornerRadius(16)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.08)))
        }
    }
}

// MARK: - DashboardViewModel

@MainActor
final class DashboardViewModel: ObservableObject {
    @Published var userName = ""
    @Published var sensitivity = "medium"
    @Published var sensorType = "accelerometer"
    private let userRepo = ServiceLocator.shared.userRepository
    private let protRepo = ServiceLocator.shared.protectionRepository
    private let settRepo = ServiceLocator.shared.settingsRepository

    func loadProfile() async {
        if case .success(let p) = await userRepo.getProfile() { userName = p.fullName ?? "" }
    }
    func loadSettings() async {
        if case .success(let s) = await settRepo.getSettings() {
            sensitivity = s.shakeSensitivity ?? "medium"
            sensorType  = s.sensorType ?? "accelerometer"
        }
    }
    func toggleProtection(active: Bool) async {
        let _ = await protRepo.toggle(isActive: active)
    }
}

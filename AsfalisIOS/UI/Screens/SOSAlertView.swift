import SwiftUI
import CoreLocation

// MARK: - SOS Alert Screen (mirrors Android SOSAlertScreen.kt)

struct SOSAlertView: View {
    let triggerType: String
    let existingAlertId: String?
    @Binding var router: AppRoute

    @StateObject private var vm: SOSAlertViewModel

    init(triggerType: String, existingAlertId: String?, router: Binding<AppRoute>) {
        self.triggerType = triggerType
        self.existingAlertId = existingAlertId
        self._router = router
        self._vm = StateObject(wrappedValue: SOSAlertViewModel(triggerType: triggerType, existingAlertId: existingAlertId))
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer()

                // Status
                VStack(spacing: 16) {
                    Image(systemName: vm.isSent ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                        .font(.system(size: 70))
                        .foregroundStyle(vm.isSent ? .green : Color(hex: "#E10600"))
                        .scaleEffect(vm.isCountingDown ? 1.1 : 1.0)
                        .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: vm.isCountingDown)

                    Text(vm.statusTitle)
                        .font(.title.bold()).foregroundColor(.white).multilineTextAlignment(.center)
                    Text(vm.statusSubtitle)
                        .font(.subheadline).foregroundColor(.gray).multilineTextAlignment(.center).padding(.horizontal, 32)
                }

                // Countdown ring
                if vm.isCountingDown {
                    ZStack {
                        Circle().stroke(Color.white.opacity(0.1), lineWidth: 8)
                        Circle()
                            .trim(from: 0, to: vm.countdownProgress)
                            .stroke(Color(hex: "#E10600"), style: StrokeStyle(lineWidth: 8, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 1), value: vm.countdownProgress)
                        Text("\(vm.countdownSeconds)")
                            .font(.system(size: 48, weight: .black)).foregroundColor(.white)
                    }
                    .frame(width: 160, height: 160)
                    .padding(.top, 40)
                }

                Spacer()

                // Action buttons
                VStack(spacing: 16) {
                    if !vm.isSent {
                        Button(action: { Task { await vm.cancel { router = .main } } }) {
                            Label("I'm Safe — Cancel", systemImage: "checkmark.circle.fill")
                                .font(.headline).foregroundColor(.white)
                                .frame(maxWidth: .infinity).padding()
                                .background(Color.white.opacity(0.12)).cornerRadius(14)
                        }
                    } else {
                        Button(action: { Task { await vm.markSafe { router = .main } } }) {
                            Label("Mark as Safe", systemImage: "checkmark.shield.fill")
                                .font(.headline).foregroundColor(.white)
                                .frame(maxWidth: .infinity).padding()
                                .background(Color.green.opacity(0.8)).cornerRadius(14)
                        }
                        Button(action: { router = .main }) {
                            Text("Go to Dashboard")
                                .font(.subheadline).foregroundColor(.gray)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 50)
            }
        }
        .onAppear { Task { await vm.start() } }
        .onDisappear { vm.cleanup() }
    }
}

// MARK: - SOSAlertViewModel

@MainActor
final class SOSAlertViewModel: ObservableObject {
    @Published var isCountingDown  = false
    @Published var isSent          = false
    @Published var countdownSeconds = 10
    @Published var countdownProgress: CGFloat = 1.0
    @Published var statusTitle = ""
    @Published var statusSubtitle = ""

    private let triggerType: String
    private var alertId: String?
    private var timer: Timer?
    private let totalSeconds = 10

    private let sosRepo = ServiceLocator.shared.sosRepository
    private let locationManager = CLLocationManager()

    init(triggerType: String, existingAlertId: String?) {
        self.triggerType = triggerType
        self.alertId = existingAlertId
    }

    func start() async {
        statusTitle    = "SOS Triggered"
        statusSubtitle = "Alerting your trusted contacts in \(totalSeconds) seconds"
        isCountingDown = true

        // If no existing alertId, trigger now
        if alertId == nil {
            let loc = currentLocation()
            let result = await sosRepo.triggerSos(
                triggerType: triggerType,
                latitude: loc?.coordinate.latitude ?? 0,
                longitude: loc?.coordinate.longitude ?? 0
            )
            if case .success(let data) = result { alertId = data.alertId }
        }

        startCountdownTimer()
    }

    private func startCountdownTimer() {
        countdownSeconds = totalSeconds
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.countdownSeconds -= 1
            self.countdownProgress = CGFloat(self.countdownSeconds) / CGFloat(self.totalSeconds)
            if self.countdownSeconds <= 0 {
                self.timer?.invalidate()
                self.isCountingDown = false
                Task { await self.sendNow() }
            }
        }
    }

    private func sendNow() async {
        guard let id = alertId else { return }
        let _ = await sosRepo.sendNow(alertId: id)
        IotSosTracker.onAlertDispatched()
        isSent         = true
        isCountingDown = false
        statusTitle    = "Alert Dispatched"
        statusSubtitle = "Your contacts have been notified with your location"
    }

    func cancel(onDone: () -> Void) async {
        timer?.invalidate()
        let _ = await sosRepo.cancelSos(alertId: alertId)
        IotSosTracker.onAlertResolved()
        onDone()
    }

    func markSafe(onDone: () -> Void) async {
        guard let id = alertId else { onDone(); return }
        let _ = await sosRepo.markUserSafe(alertId: id)
        IotSosTracker.onAlertResolved()
        onDone()
    }

    func cleanup() { timer?.invalidate() }

    private func currentLocation() -> CLLocation? {
        locationManager.requestLocation()
        return locationManager.location
    }
}

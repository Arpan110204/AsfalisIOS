import Foundation
import CoreMotion
import CoreLocation

/// iOS equivalent of Android's AutoSosManager.kt
/// Uses CMMotionManager for accelerometer/gyroscope at 50 Hz.
/// Stage 1: magnitude threshold guard (same values as Android)
/// Stage 2: POST window to /api/protection/predict → navigate to SOS screen
final class AutoSOSManager: ObservableObject {

    // MARK: - Public state (observed by DashboardView)
    @Published private(set) var isArmed = false
    @Published private(set) var isCooldownActive = false

    // Emitted when backend confirms danger: (alertId, triggerType)
    var onDangerDetected: ((String, String) -> Void)?
    var onCooldownStarted: (() -> Void)?

    // MARK: - Constants (identical to Android)
    private enum Const {
        static let windowSize    = 40
        static let cooldownMs    = 600_000  // 10 minutes in ms
        static let cooldownSec   = 600.0    // 10 minutes in seconds
    }

    // MARK: - Dependencies
    private let motionManager       = CMMotionManager()
    private let locationManager     = CLLocationManager()
    private let protectionRepository: ProtectionRepository

    // MARK: - State
    private var rollingBuffer: [[Float]]  = []
    private var isWindowBeingSent         = false
    private var magnitudeThreshold: Float = 18.0
    private var activeSensorType          = "accelerometer"
    private var cooldownTimer: Timer?

    // MARK: - Init

    init(protectionRepository: ProtectionRepository) {
        self.protectionRepository = protectionRepository
        locationManager.requestAlwaysAuthorization()
    }

    // MARK: - Public API

    /// Starts monitoring. Mirrors AutoSosManager.start(sensitivity:sensorType:)
    func start(sensitivity: String = "medium", sensorType: String = "accelerometer") {
        guard !isArmed else { return }
        isArmed            = true
        activeSensorType   = sensorType
        magnitudeThreshold = thresholdFor(sensitivity: sensitivity)

        if sensorType == "gyroscope" {
            startGyroscope()
        } else {
            startAccelerometer()
        }
        print("[AutoSOS] Started (\(sensorType), sensitivity=\(sensitivity), threshold=\(magnitudeThreshold))")
    }

    func stop() {
        isArmed = false
        motionManager.stopAccelerometerUpdates()
        motionManager.stopGyroUpdates()
        rollingBuffer.removeAll()
        isCooldownActive   = false
        isWindowBeingSent  = false
        cooldownTimer?.invalidate()
        cooldownTimer = nil
        print("[AutoSOS] Stopped")
    }

    func notifySosResolved() {
        startCooldown()
    }

    // MARK: - Sensor Setup

    private func startAccelerometer() {
        guard motionManager.isAccelerometerAvailable else {
            print("[AutoSOS] Accelerometer not available")
            return
        }
        // 50 Hz — same as Android SENSOR_DELAY_GAME
        motionManager.accelerometerUpdateInterval = 0.02
        motionManager.startAccelerometerUpdates(to: .init()) { [weak self] data, error in
            guard let data = data, let self else { return }
            let gravityMultiplier = 9.80665
            let x = Float(data.acceleration.x * gravityMultiplier)
            let y = Float(data.acceleration.y * gravityMultiplier)
            let z = Float(data.acceleration.z * gravityMultiplier)
            self.handleSensorReading(x: x, y: y, z: z)
        }
    }

    private func startGyroscope() {
        guard motionManager.isGyroAvailable else {
            print("[AutoSOS] Gyroscope not available")
            return
        }
        motionManager.gyroUpdateInterval = 0.02
        motionManager.startGyroUpdates(to: .init()) { [weak self] data, error in
            guard let data = data, let self else { return }
            let x = Float(data.rotationRate.x)
            let y = Float(data.rotationRate.y)
            let z = Float(data.rotationRate.z)
            self.handleSensorReading(x: x, y: y, z: z)
        }
    }

    // MARK: - Reading handler (mirrors SensorEventListener.onSensorChanged)

    private func handleSensorReading(x: Float, y: Float, z: Float) {
        // Rolling buffer — same logic as Android
        if rollingBuffer.count >= Const.windowSize { rollingBuffer.removeFirst() }
        rollingBuffer.append([x, y, z])

        // Stage 1: magnitude threshold guard
        let magnitude = sqrt(x*x + y*y + z*z)
        guard magnitude > magnitudeThreshold,
              !isCooldownActive,
              !isWindowBeingSent,
              isArmed,
              rollingBuffer.count >= 3 else { return }

        print("[AutoSOS] Stage 1 passed — magnitude=\(magnitude) sending \(rollingBuffer.count) readings to /predict")
        Task { await sendWindowToBackend(snapshot: rollingBuffer) }
    }

    // MARK: - Stage 2 — Backend prediction

    private func sendWindowToBackend(snapshot: [[Float]]) async {
        guard isArmed else { return }
        isWindowBeingSent = true
        defer {
            isWindowBeingSent = false
            rollingBuffer.removeAll()
        }

        let loc = await getCurrentLocation()
        let result = await protectionRepository.predict(
            window: snapshot,
            sensorType: activeSensorType,
            location: loc?.address,
            latitude: loc?.latitude,
            longitude: loc?.longitude
        )

        switch result {
        case .success(let pred):
            print("[AutoSOS] Prediction: prediction=\(pred.prediction) sosSent=\(pred.sosSent) alertId=\(pred.alertId ?? "nil")")
            if pred.sosSent, let alertId = pred.alertId {
                guard isArmed else { return } // disarmed while in-flight
                startCooldown()
                await MainActor.run { onCooldownStarted?() }
                let triggerType = activeSensorType == "gyroscope" ? "auto_shake" : "auto_fall"
                await MainActor.run { onDangerDetected?(alertId, triggerType) }

            } else if let retryAfter = pred.retryAfterSeconds, retryAfter > 0 {
                startCooldown(duration: Double(retryAfter))
            } else if pred.message?.lowercased().contains("cooldown") == true
                       || pred.message?.lowercased().contains("rate") == true {
                startCooldown()
            }

        case .failure(let error):
            print("[AutoSOS] Predict failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Cooldown (same 10-min as Android)

    private func startCooldown(duration: Double = Double(Const.cooldownSec)) {
        DispatchQueue.main.async {
            self.isCooldownActive = true
            self.cooldownTimer?.invalidate()
            self.cooldownTimer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
                self?.isCooldownActive = false
                print("[AutoSOS] Cooldown expired — resuming monitoring")
            }
        }
    }

    // MARK: - Threshold mapping (mirrors Android)

    private func thresholdFor(sensitivity: String) -> Float {
        switch sensitivity.lowercased() {
        case "high": return 14.0
        case "low":  return 25.0
        default:     return 18.0
        }
    }

    // MARK: - Location helper

    private func getCurrentLocation() async -> (address: String?, latitude: Double?, longitude: Double?)? {
        return await withCheckedContinuation { continuation in
            let delegate = SingleLocationDelegate { location in
                if let location = location {
                    // Reverse geocode
                    let geocoder = CLGeocoder()
                    geocoder.reverseGeocodeLocation(location) { placemarks, _ in
                        let address = placemarks?.first.flatMap { pm -> String? in
                            [pm.thoroughfare, pm.locality, pm.administrativeArea]
                                .compactMap { $0 }
                                .joined(separator: ", ")
                                .nonEmpty
                        }
                        continuation.resume(returning: (address, location.coordinate.latitude, location.coordinate.longitude))
                    }
                } else {
                    continuation.resume(returning: (nil, nil, nil))
                }
            }
            delegate.startSingleLocationRequest(manager: self.locationManager)
        }
    }
}

// MARK: - Single-shot CLLocationManager helper

private final class SingleLocationDelegate: NSObject, CLLocationManagerDelegate {
    private var completion: ((CLLocation?) -> Void)?
    private var manager: CLLocationManager?

    init(completion: @escaping (CLLocation?) -> Void) {
        self.completion = completion
    }

    func startSingleLocationRequest(manager: CLLocationManager) {
        self.manager = manager
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.requestLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let loc = locations.last
        completion?(loc)
        completion = nil
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        completion?(nil)
        completion = nil
    }
}

private extension String {
    var nonEmpty: String? { isEmpty ? nil : self }
}

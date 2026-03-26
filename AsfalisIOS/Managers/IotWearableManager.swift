import Foundation
import CoreBluetooth

/// iOS CoreBluetooth-based IoT Wearable Manager.
/// Mirrors Android's IotWearableManager.kt.
///
/// NOTE: iOS cannot use Classic Bluetooth (RFCOMM/SPP) without MFi certification.
/// The ESP32 must expose a BLE GATT notify characteristic.
/// Required ESP32 firmware GATT setup:
///   - Service UUID: "FFE0" (common for HM-10 / ESP32 serial over BLE)
///   - Characteristic UUID: "FFE1" with NOTIFY property
///   - ESP32 sends "SOS_TRIGGER_RANDOM_MESSAGE\n" as a BLE notification on button press
///
/// The Android BLE advertising (for RSSI proximity) already exists.
/// Adding a GATT notify characteristic is a small Arduino addition.

final class IotWearableManager: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {

    // MARK: - Public State
    @Published private(set) var connectionState: ConnectionState = .disconnected
    @Published private(set) var proximityDistance: Float = 0.0

    enum ConnectionState { case disconnected, connecting, connected }

    // Callbacks mirroring IotEventBus
    var onTriggered:    ((String) -> Void)?   // alertId
    var onCancelled:    ((String?, String) -> Void)? // alertId?, message
    var onConnected:    (() -> Void)?
    var onDisconnected: (() -> Void)?
    var onConnectionFailed: ((String) -> Void)?

    // MARK: - Constants (same as Android)
    private enum Const {
        static let bleDeviceName        = "ESP32_SOS_DEVICE"
        static let triggerFrame         = "SOS_TRIGGER_RANDOM_MESSAGE"
        static let doubleTapWindowMs    = 1_500.0
        static let proximityThresholdM: Float = 5.0
        static let proximityBreachCount = 5
        static let proximityPollInterval = 10.0
        static let txPowerAt1M          = -59
        static let pathLossN: Double    = 2.5
        static let closeRssiThreshold   = -60
        // GATT UUIDs (HM-10 / ESP32 BLE serial)
        static let serviceUUID          = CBUUID(string: "FFE0")
        static let characteristicUUID   = CBUUID(string: "FFE1")
    }

    // MARK: - Dependencies
    private let sosRepository: SosRepository

    // MARK: - CoreBluetooth
    private var centralManager: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var notifyCharacteristic: CBCharacteristic?

    // MARK: - State
    private var lastPressTime: Date?
    private var pendingSingleTapTask: Task<Void, Never>?
    private var hasEverConnected    = false
    private var consecutiveBreachCount = 0
    private var proximityPollTask: Task<Void, Never>?
    private var savedDeviceName: String?

    init(sosRepository: SosRepository) {
        self.sosRepository = sosRepository
        super.init()
        centralManager = CBCentralManager(delegate: self, queue: nil)
    }

    // MARK: - Public API

    func startListening(deviceName: String) {
        savedDeviceName = deviceName
        if centralManager.state == .poweredOn {
            startScan()
        }
        // If not powered on yet, scan will begin in centralManagerDidUpdateState
    }

    func stopListening() {
        centralManager.stopScan()
        proximityPollTask?.cancel()
        proximityPollTask = nil
        pendingSingleTapTask?.cancel()
        pendingSingleTapTask = nil
        if let p = peripheral {
            centralManager.cancelPeripheralConnection(p)
        }
        peripheral = nil
        DispatchQueue.main.async { self.connectionState = .disconnected }
    }

    // MARK: - CBCentralManagerDelegate

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn, savedDeviceName != nil {
            startScan()
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String : Any], rssi RSSI: NSNumber) {
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name ?? ""
        guard name == Const.bleDeviceName || name == (savedDeviceName ?? "") else { return }
        central.stopScan()
        self.peripheral = peripheral
        peripheral.delegate = self
        DispatchQueue.main.async { self.connectionState = .connecting }
        central.connect(peripheral, options: nil)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        hasEverConnected = true
        DispatchQueue.main.async { self.connectionState = .connected }
        onConnected?()
        peripheral.discoverServices([Const.serviceUUID])
        startProximityMonitoring()
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        let msg = error?.localizedDescription ?? "Unknown connection error"
        onConnectionFailed?("Failed to connect to ESP32: \(msg)")
        DispatchQueue.main.async { self.connectionState = .disconnected }
        scheduleReconnect()
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        proximityPollTask?.cancel()
        consecutiveBreachCount = 0
        DispatchQueue.main.async { self.connectionState = .disconnected }
        if error != nil { onDisconnected?() }
        scheduleReconnect()
    }

    // MARK: - CBPeripheralDelegate

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        peripheral.services?.forEach { service in
            if service.uuid == Const.serviceUUID {
                peripheral.discoverCharacteristics([Const.characteristicUUID], for: service)
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        service.characteristics?.forEach { characteristic in
            if characteristic.uuid == Const.characteristicUUID {
                notifyCharacteristic = characteristic
                peripheral.setNotifyValue(true, for: characteristic)
                print("[IoT] Subscribed to ESP32 GATT notify characteristic")
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value,
              let message = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              message == Const.triggerFrame else { return }

        print("[IoT] ESP32 button press received via BLE")
        handleButtonPress()
    }

    func peripheral(_ peripheral: CBPeripheral, didReadRSSI RSSI: NSNumber, error: Error?) {
        guard error == nil else { return }
        let rssi = RSSI.intValue
        let dist = rssiToDistance(rssi: rssi)
        DispatchQueue.main.async { self.proximityDistance = dist }

        if rssi >= Const.closeRssiThreshold {
            consecutiveBreachCount = 0
            return
        }
        if dist > Const.proximityThresholdM {
            consecutiveBreachCount += 1
            print("[IoT] Out-of-range \(consecutiveBreachCount)/\(Const.proximityBreachCount) (\(String(format: "%.1f", dist))m)")
            if consecutiveBreachCount >= Const.proximityBreachCount && !IotSosTracker.isInHardwareCooldown() {
                consecutiveBreachCount = 0
                Task { await triggerProximitySos() }
            }
        } else {
            consecutiveBreachCount = 0
        }
    }

    // MARK: - Button Logic (mirrors Android handleButtonPress / handleSingleTap / handleDoubleTap)

    private func handleButtonPress() {
        let now = Date()
        let isDoubleTap: Bool
        if let last = lastPressTime, now.timeIntervalSince(last) * 1000 < Const.doubleTapWindowMs {
            isDoubleTap = true
        } else {
            isDoubleTap = false
        }
        lastPressTime = now

        if isDoubleTap {
            pendingSingleTapTask?.cancel()
            pendingSingleTapTask = nil
            Task { await handleDoubleTap() }
        } else {
            pendingSingleTapTask?.cancel()
            pendingSingleTapTask = Task {
                try? await Task.sleep(nanoseconds: UInt64(Const.doubleTapWindowMs * 1_000_000))
                guard !Task.isCancelled else { return }
                await handleSingleTap()
            }
        }
    }

    private func handleSingleTap() async {
        guard !IotSosTracker.isInHardwareCooldown() else {
            print("[IoT] Single tap ignored — hardware cooldown active")
            return
        }
        let result = await sosRepository.triggerSos(triggerType: "iot_button", latitude: 0, longitude: 0)
        switch result {
        case .success(let data):
            IotSosTracker.onHardwareAlertCreated(alertId: data.alertId)
            DispatchQueue.main.async { self.onTriggered?(data.alertId) }
        case .failure(let err):
            print("[IoT] SOS trigger failed: \(err.localizedDescription)")
        }
    }

    private func handleDoubleTap() async {
        guard IotSosTracker.isActiveOrRecentlyDispatched() else {
            print("[IoT] Double tap ignored — no active SOS")
            return
        }
        let alertId    = IotSosTracker.activeAlertId
        let dispatched = IotSosTracker.isDispatched
        let result: Result<EmptyResponse, NetworkError>

        if dispatched, let id = alertId {
            let r: Result<SosSafeData, NetworkError> = await sosRepository.markUserSafe(alertId: id)
            result = r.map { _ in EmptyResponse() }
        } else {
            result = await sosRepository.cancelSos(alertId: alertId)
        }

        switch result {
        case .success:
            IotSosTracker.onAlertResolved()
            DispatchQueue.main.async { self.onCancelled?(alertId, "Cancelled via wearable button") }
        case .failure(let err):
            print("[IoT] Cancel/safe failed: \(err.localizedDescription)")
        }
    }

    // MARK: - Proximity Monitoring

    private func startProximityMonitoring() {
        proximityPollTask?.cancel()
        consecutiveBreachCount = 0
        proximityPollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(Const.proximityPollInterval * 1_000_000_000))
                guard !Task.isCancelled, let self, let p = self.peripheral else { break }
                p.readRSSI()
            }
        }
    }

    // MARK: - Helpers

    private func rssiToDistance(rssi: Int) -> Float {
        let exp = Double(Const.txPowerAt1M - rssi) / (10.0 * Const.pathLossN)
        return Float(pow(10.0, exp))
    }

    private func startScan() {
        centralManager.scanForPeripherals(
            withServices: [Const.serviceUUID],
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
        )
        print("[IoT] Scanning for \(Const.bleDeviceName)...")
    }

    private func scheduleReconnect() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            guard let self, self.savedDeviceName != nil else { return }
            if self.centralManager.state == .poweredOn { self.startScan() }
        }
    }

    private func triggerProximitySos() async {
        let result = await sosRepository.triggerSos(triggerType: "proximity_sos", latitude: 0, longitude: 0)
        if case .success(let data) = result {
            IotSosTracker.onHardwareAlertCreated(alertId: data.alertId)
            DispatchQueue.main.async { self.onTriggered?(data.alertId) }
        }
    }
}

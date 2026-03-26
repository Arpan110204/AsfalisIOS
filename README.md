# 🛡️ Asfalis — iOS App (Swift + SwiftUI)

> Native iOS equivalent of the Asfalis Android women's safety app.
> Same backend, same features, built from the ground up in Swift.

---

## ✨ Features (100% parity with Android)

| Feature | iOS Technology |
|---|---|
| SOS Alert (manual, 10-s countdown) | SwiftUI + URLSession |
| Auto SOS (accelerometer / gyroscope) | **CoreMotion** `CMMotionManager` at 50 Hz |
| IoT Wearable (ESP32 button press) | **CoreBluetooth** GATT notify characteristic |
| Proximity monitoring (RSSI) | `CBPeripheral.readRSSI()` every 10 s |
| SOS History | REST `GET /api/sos/history` |
| Trusted Contacts + OTP | REST API |
| Live Map | **MapKit** following user location |
| Location sharing | `CLLocationManager` + WebSocket |
| Push Notifications | **APNs** + Firebase iOS SDK |
| JWT Auth + silent refresh | **Keychain** + `URLSession` |

---

## 🏗️ Architecture

```
AsfalisIOS/
├── AsfalisApp.swift               ← App entry, Firebase, APNs
├── Core/
│   ├── APIConstants.swift         ← Same URLs as Android
│   ├── KeychainTokenManager.swift ← Replaces DataStore
│   ├── NetworkClient.swift        ← Replaces Retrofit + AuthInterceptor
│   ├── SessionManager.swift       ← @Published session-expired flag
│   └── ServiceLocator.swift       ← Manual DI (replaces AppServiceLocator)
├── Data/
│   ├── DTOs/                      ← Codable structs mirroring Kotlin DTOs
│   └── Repositories/              ← async/await, same endpoints as Android
├── Managers/
│   ├── AutoSOSManager.swift       ← CoreMotion (replaces SensorManager)
│   ├── IotWearableManager.swift   ← CoreBluetooth (replaces BluetoothSocket)
│   ├── IotSosTracker.swift        ← Same cooldown logic as Android
│   └── LocationSocketManager.swift← URLSessionWebSocketTask
└── UI/
    ├── Navigation/ContentView.swift
    └── Screens/
        ├── SplashOnboardingPermissionsView.swift
        ├── AuthScreens.swift
        ├── DashboardView.swift
        ├── SOSAlertView.swift
        ├── HistoryAndContactsView.swift
        └── ProfileSettingsMapView.swift
```

---

## 🛠️ Tech Stack

| Category | Tool |
|---|---|
| Language | Swift 5.9 |
| UI | SwiftUI |
| Async | Swift async/await |
| Sensors | CoreMotion |
| Bluetooth | CoreBluetooth (BLE GATT) |
| Location | CoreLocation |
| Maps | MapKit |
| Networking | URLSession (no 3rd party) |
| JSON | Codable (no 3rd party) |
| Token Storage | Keychain Services |
| Push Notifications | APNs + Firebase iOS SDK |
| WebSocket | URLSessionWebSocketTask |

### Swift Package Dependencies (add in Xcode → Package Dependencies)
- `firebase-ios-sdk` — `https://github.com/firebase/firebase-ios-sdk` (FirebaseMessaging, FirebaseAnalytics)

---

## ⚠️ ESP32 Firmware Update Required

iOS cannot use Classic Bluetooth (RFCOMM/SPP). The ESP32 must expose a **BLE GATT Service**:

```cpp
// Arduino example addition (alongside existing BluetoothSerial code)
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>

#define SERVICE_UUID        "FFE0"
#define CHARACTERISTIC_UUID "FFE1"

BLECharacteristic *pCharacteristic;

void setupBLEGATT() {
    BLEDevice::init("ESP32_SOS_DEVICE");
    BLEServer *server = BLEDevice::createServer();
    BLEService *service = server->createService(SERVICE_UUID);
    pCharacteristic = service->createCharacteristic(
        CHARACTERISTIC_UUID,
        BLECharacteristic::PROPERTY_NOTIFY
    );
    pCharacteristic->addDescriptor(new BLE2902());
    service->start();
    BLEDevice::startAdvertising();
}

// In your button ISR or press handler:
void onButtonPress() {
    pCharacteristic->setValue("SOS_TRIGGER_RANDOM_MESSAGE");
    pCharacteristic->notify();  // iOS app receives this
}
```
Android keeps using SPP. Both work simultaneously on the dual-mode ESP32.

---

## 🚀 Getting Started (requires macOS + Xcode 15+)

### 1. Open in Xcode
```
Open AsfalisIOS/AsfalisIOS.xcodeproj (or .xcworkspace after SPM)
```

### 2. Add Firebase SDK (SPM)
```
Xcode → File → Add Package Dependencies
URL: https://github.com/firebase/firebase-ios-sdk
Select: FirebaseMessaging, FirebaseAnalytics
```

### 3. Add GoogleService-Info.plist
- Download from Firebase Console → iOS app
- Drag into Xcode project root

### 4. Set Signing Team
```
Xcode → Targets → AsfalisIOS → Signing & Capabilities
Select your Apple Developer Team
```

### 5. Run on physical iPhone
```
Cmd+R — sensors and Bluetooth require a real device
```

---

## 🔐 Auth Flow (identical to Android)
```
Register → POST /auth/register/phone (Twilio OTP)
         → POST /auth/verify-phone-otp → JWT → Keychain
Login    → POST /auth/login/phone → JWT → Keychain
Refresh  → automatic, triggered 60 s before expiry (same as AuthInterceptor.kt)
```

## 🆘 SOS Flow (identical to Android)
```
Tap SOS → POST /sos/trigger (sos_token, lat, lng)
        → 10-second countdown (cancellable)
        → POST /sos/send-now → backend sends SMS + FCM to all contacts
        → POST /sos/safe (mark resolved)
```

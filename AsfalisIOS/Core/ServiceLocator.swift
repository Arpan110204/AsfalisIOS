import Foundation

/// Manual dependency injection container — mirrors Kotlin AppServiceLocator.kt
/// All singletons are created here and injected via @EnvironmentObject.
final class ServiceLocator {

    static let shared = ServiceLocator()
    private init() {}

    // MARK: - Core
    let sessionManager       = SessionManager.shared
    let tokenManager         = KeychainTokenManager.shared
    let networkClient        = NetworkClient.shared

    // MARK: - Repositories
    lazy var authRepository        = AuthRepository()
    lazy var userRepository        = UserRepository()
    lazy var contactsRepository    = ContactsRepository()
    lazy var sosRepository         = SosRepository()
    lazy var locationRepository    = LocationRepository()
    lazy var protectionRepository  = ProtectionRepository()
    lazy var settingsRepository    = SettingsRepository()
    lazy var deviceRepository      = DeviceRepository()
    lazy var supportRepository     = SupportRepository()

    // MARK: - Managers (sensor + BT)
    lazy var autoSOSManager        = AutoSOSManager(protectionRepository: protectionRepository)
    lazy var iotWearableManager    = IotWearableManager(sosRepository: sosRepository)
    lazy var locationSocketManager = LocationSocketManager()
}

import Foundation

enum APIConstants {
    static let baseURLLocalEmulator = "http://localhost:5000/api/"
    static let baseURLLocalDevice   = "http://192.168.31.214:5000/api/"
    static let baseURLProduction    = "https://asfalis-backend.onrender.com/api/"

    // Toggle for dev vs prod
    static let baseURL = baseURLProduction

    // WebSocket (Socket.IO)
    static let wsURLLocalEmulator = "http://localhost:5000"
    static let wsURLLocalDevice   = "http://192.168.31.214:5000"
    static let wsURLProduction    = "https://asfalis-backend.onrender.com"
    static let wsURL              = wsURLProduction
}

import Foundation

/// UI-facing connection state. Decoupled from NetworkExtension so the sideloadable
/// Demo target can compile and run without restricted entitlements.
enum ConnectionStatus: String, Sendable {
    case invalid
    case disconnected
    case connecting
    case connected
    case disconnecting
    case reasserting

    var displayText: String {
        switch self {
        case .connected: return "已连接"
        case .connecting: return "连接中"
        case .disconnecting: return "断开中"
        case .reasserting: return "重连中"
        case .disconnected: return "未连接"
        case .invalid: return "未知"
        }
    }

    var isBusy: Bool {
        self == .connecting || self == .reasserting || self == .disconnecting
    }
}

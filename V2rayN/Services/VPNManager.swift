import Foundation
import Combine
#if !DEMO_BUILD
import NetworkExtension
#endif

/// Wraps NetworkExtension tunnel lifecycle. Requires the Packet Tunnel Provider
/// entitlement and a real device (Network Extension is unavailable in Simulator).
///
/// In DEMO_BUILD the same API is backed by a local simulator so the app can be
/// sideloaded with a free Apple ID (no restricted entitlements required).
@MainActor
final class VPNManager: ObservableObject {
    @Published private(set) var status: ConnectionStatus = .invalid
    @Published private(set) var lastError: String?

    #if !DEMO_BUILD
    private var manager: NETunnelProviderManager?
    private var statusObserver: NSObjectProtocol?
    #endif

    #if !DEMO_BUILD
    deinit {
        if let statusObserver {
            NotificationCenter.default.removeObserver(statusObserver)
        }
    }
    #endif

    /// Restores an existing tunnel configuration created by a previous launch.
    func restore() async {
        #if DEMO_BUILD
        status = .disconnected
        #else
        do {
            let managers = try await loadManagers()
            manager = managers.first { providerIdentifier(of: $0) == AppConstants.providerBundleIdentifier }
            status = Self.map(manager?.connection.status)
            startObserving()
        } catch {
            lastError = error.localizedDescription
            status = .invalid
        }
        #endif
    }

    /// Saves the selected node into the tunnel configuration and starts the tunnel.
    func connect(to node: ProxyNode, extraConfiguration: [String: Any]? = nil) async throws {
        #if DEMO_BUILD
        lastError = nil
        status = .connecting
        try await Task.sleep(nanoseconds: 600_000_000)
        status = .connected
        #else
        let managers = try await loadManagers()
        let target = managers.first { providerIdentifier(of: $0) == AppConstants.providerBundleIdentifier }
            ?? NETunnelProviderManager()

        var configuration = node.providerConfiguration
        if let extraConfiguration {
            configuration.merge(extraConfiguration) { _, new in new }
        }

        let tunnelProtocol = (target.protocolConfiguration as? NETunnelProviderProtocol)
            ?? NETunnelProviderProtocol()
        tunnelProtocol.providerBundleIdentifier = AppConstants.providerBundleIdentifier
        tunnelProtocol.serverAddress = node.address
        tunnelProtocol.username = node.id.uuidString
        tunnelProtocol.providerConfiguration = configuration
        tunnelProtocol.disconnectOnSleep = false

        target.protocolConfiguration = tunnelProtocol
        target.localizedDescription = "\(AppConstants.tunnelLocalizedDescription) - \(node.name)"
        target.isEnabled = true

        try await save(target)

        // Apple recommends reloading preferences after saving a VPN configuration.
        let reloaded = try await loadManagers()
        manager = reloaded.first { providerIdentifier(of: $0) == AppConstants.providerBundleIdentifier } ?? target

        // NEVPNConnection.startVPNTunnel(options:) uses [String : NSObject]?;
        // bridge the Swift value types (Bool/Int/String) to NSObject subclasses.
        let nsOptions = configuration.reduce(into: [String: NSObject]()) { result, pair in
            result[pair.key] = pair.value as? NSObject ?? NSNull()
        }
        do {
            // `options` is handed to NEPacketTunnelProvider.startTunnel(options:).
            // Pass the node config so the extension can build its xray config even
            // before it reads protocolConfiguration.
            try manager?.connection.startVPNTunnel(options: nsOptions)
        } catch {
            lastError = error.localizedDescription
            throw error
        }

        status = Self.map(manager?.connection.status)
        startObserving()
        #endif
    }

    func disconnect() {
        #if DEMO_BUILD
        status = .disconnected
        #else
        manager?.connection.stopVPNTunnel()
        #endif
    }

    #if !DEMO_BUILD
    private static func map(_ value: NEVPNStatus?) -> ConnectionStatus {
        guard let value else { return .invalid }
        switch value {
        case .connected: return .connected
        case .connecting: return .connecting
        case .disconnecting: return .disconnecting
        case .reasserting: return .reasserting
        case .disconnected: return .disconnected
        case .invalid: return .invalid
        @unknown default: return .invalid
        }
    }

    private func providerIdentifier(of manager: NETunnelProviderManager) -> String? {
        (manager.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier
    }

    private func loadManagers() async throws -> [NETunnelProviderManager] {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[NETunnelProviderManager], Error>) in
            NETunnelProviderManager.loadAllFromPreferences { managers, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: managers ?? [])
                }
            }
        }
    }

    private func save(_ manager: NETunnelProviderManager) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            manager.saveToPreferences { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    private func startObserving() {
        guard statusObserver == nil else { return }
        statusObserver = NotificationCenter.default.addObserver(
            forName: .NEVPNStatusDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.status = Self.map(self?.manager?.connection.status)
            }
        }
    }
    #endif
}

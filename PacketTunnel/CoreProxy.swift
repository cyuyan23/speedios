import Foundation

/// Abstraction between the Network Extension tunnel and a proxy core.
protocol CoreProxy: AnyObject {
    func start()
    func stop()
    func handle(ipPackets: [Data], protocols: [NSNumber])
}

/// Implement this in the file that links your `libxray.xcframework` (or a
/// tun2socks-capable xray wrapper) and register it once at tunnel startup.
/// Keeping this as a protocol means the project compiles without the framework
/// and switches to real forwarding as soon as a runtime is registered.
protocol LibXrayRuntime: AnyObject {
    /// Start xray with the generated JSON config and start the tun2socks layer
    /// that connects NEPacketTunnelProvider.packetFlow to xray's SOCKS inbound.
    func start(configPath: String, socksPort: Int) throws
    func stop()
    /// Feed one IP packet read from packetFlow into the tun2socks stack.
    func feed(ipPacket: Data)
}

enum LibXrayRuntimeRegistry {
    private static let lock = NSLock()
    private static var runtime: LibXrayRuntime?

    static var current: LibXrayRuntime? {
        lock.lock(); defer { lock.unlock() }
        return runtime
    }

    static func register(_ value: LibXrayRuntime) {
        lock.lock(); defer { lock.unlock() }
        runtime = value
    }
}

/// Safe placeholder: it starts the tunnel but discards packets, so a missing
/// proxy core can never black-hole the device's traffic.
final class MockCoreProxy: CoreProxy {
    func start() {
        print("[V2rayN] MockCoreProxy started - libxray not registered, no packets forwarded.")
    }

    func stop() {
        print("[V2rayN] MockCoreProxy stopped.")
    }

    func handle(ipPackets: [Data], protocols: [NSNumber]) {
        // Intentionally discard packets.
    }
}

enum CoreProxyFactory {
    static func make(configuration: [String: Any]) -> CoreProxy {
        // As soon as a libxray runtime is registered, real forwarding is used.
        guard LibXrayRuntimeRegistry.current != nil else {
            return MockCoreProxy()
        }
        return XrayCoreProxy(configuration: configuration)
    }
}

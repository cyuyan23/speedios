import Foundation

/// Full integration path for a real xray-core / libxray framework.
///
/// What this class already does:
///  - builds a complete xray v5 JSON config from the selected node,
///  - writes it into the App Group container (shared with the app),
///  - starts/stops the registered `LibXrayRuntime`,
///  - forwards every IP packet from `packetFlow` into the tun2socks stack.
///
/// What you still have to supply (see README "真实加速落地清单"):
///  - `libxray.xcframework` + a tun2socks component, linked into PacketTunnel,
///  - an object conforming to `LibXrayRuntime` registered at startup.
final class XrayCoreProxy: CoreProxy {

    private let configuration: [String: Any]
    private var configFileURL: URL?
    private var runtime: LibXrayRuntime?
    private var isRunning = false

    init(configuration: [String: Any]) {
        self.configuration = configuration
    }

    func start() {
        guard let runtime = LibXrayRuntimeRegistry.current else {
            print("[V2rayN] No LibXrayRuntime registered - falling back to no-forward mode.")
            return
        }
        self.runtime = runtime

        do {
            let url = try XrayConfigBuilder.writeConfigFile(configuration)
            configFileURL = url
            try runtime.start(
                configPath: url.path,
                socksPort: XrayConfigBuilder.defaultSocksPort
            )
            isRunning = true
            print("[V2rayN] xray core started with \(url.lastPathComponent)")
        } catch {
            isRunning = false
            print("[V2rayN] Failed to start xray core: \(error.localizedDescription)")
        }
    }

    func stop() {
        if isRunning { runtime?.stop() }
        isRunning = false
        runtime = nil
        if let configFileURL {
            try? FileManager.default.removeItem(at: configFileURL)
        }
        configFileURL = nil
    }

    func handle(ipPackets: [Data], protocols: [NSNumber]) {
        guard isRunning, let runtime else { return }
        for packet in ipPackets {
            runtime.feed(ipPacket: packet)
        }
    }
}

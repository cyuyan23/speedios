import Foundation
import NetworkExtension

final class PacketTunnelProvider: NEPacketTunnelProvider {

    private var core: CoreProxy?
    private var isReadingPackets = false

    override func startTunnel(options: [String: Any]?, completionHandler: @escaping (Error?) -> Void) {
        let configuration = options ?? [:]
        let fullTunnel = configuration["fullTunnel"] as? Bool ?? false
        let remoteAddress = configuration["address"] as? String ?? "127.0.0.1"

        let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: remoteAddress)
        let ipv4 = NEIPv4Settings(
            addresses: [AppConstants.tunnelAddress],
            subnetMasks: [AppConstants.tunnelSubnetMask]
        )
        // Demo mode installs no routes, so system traffic keeps its normal path.
        ipv4.includedRoutes = fullTunnel ? [NEIPv4Route.default()] : []
        ipv4.excludedRoutes = []
        settings.ipv4Settings = ipv4

        if fullTunnel {
            settings.dnsSettings = NEDNSSettings(servers: AppConstants.dnsServers)
        }

        let proxyCore = CoreProxyFactory.make(configuration: configuration)
        proxyCore.start()
        core = proxyCore

        setNetworkSettings(settings) { [weak self] error in
            guard let self else {
                proxyCore.stop()
                completionHandler(error)
                return
            }
            if let error {
                proxyCore.stop()
                self.core = nil
                completionHandler(error)
                return
            }
            self.startReadingPackets()
            completionHandler(nil)
        }
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        core?.stop()
        core = nil
        isReadingPackets = false
        completionHandler()
    }

    private func startReadingPackets() {
        guard !isReadingPackets else { return }
        isReadingPackets = true
        readPackets()
    }

    private func readPackets() {
        packetFlow.readPackets { [weak self] packets, protocols in
            guard let self, self.isReadingPackets else { return }
            self.core?.handle(ipPackets: packets, protocols: protocols)
            self.readPackets()
        }
    }
}

import Foundation
import NetworkExtension

final class PacketTunnelProvider: NEPacketTunnelProvider {

    private var core: CoreProxy?
    private var isReadingPackets = false

    // NEPacketTunnelProvider declares options as [String : NSObject]? in the iOS SDK.
    override func startTunnel(options: [String : NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        // The node config is persisted in NETunnelProviderProtocol.providerConfiguration.
        // startVPNTunnel(options:) also passes it; merge both so the extension always
        // has the selected node regardless of how the tunnel was started.
        var configuration: [String: Any] =
            (protocolConfiguration as? NETunnelProviderProtocol)?.providerConfiguration ?? [:]
        if let options {
            for (key, value) in options { configuration[key] = value }
        }

        let fullTunnel = configuration["fullTunnel"] as? Bool ?? false
        let remoteAddress = configuration["address"] as? String ?? "127.0.0.1"

        let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: remoteAddress)
        let ipv4 = NEIPv4Settings(
            addresses: [AppConstants.tunnelAddress],
            subnetMasks: [AppConstants.tunnelSubnetMask]
        )
        // Demo mode installs no routes, so system traffic keeps its normal path.
        // With demo mode OFF, the default route + DNS are handed to the tunnel,
        // which is what actually makes traffic go through the proxy core.
        ipv4.includedRoutes = fullTunnel ? [NEIPv4Route.default()] : []
        ipv4.excludedRoutes = []
        settings.ipv4Settings = ipv4
        settings.mtu = NSNumber(value: 1400)

        if fullTunnel {
            let dns = NEDNSSettings(servers: AppConstants.dnsServers)
            dns.matchDomains = [""]
            settings.dnsSettings = dns
        }

        let proxyCore = CoreProxyFactory.make(configuration: configuration)
        proxyCore.start()
        core = proxyCore

        setTunnelNetworkSettings(settings) { [weak self] error in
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

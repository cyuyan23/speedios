import Foundation

/// Builds an xray-core (v5) JSON configuration from the `providerConfiguration`
/// dictionary that `VPNManager` passes through `NETunnelProviderProtocol`.
///
/// The generated config exposes a local SOCKS inbound on `socksPort`. A tun2socks
/// layer reads IP packets from `NEPacketTunnelProvider.packetFlow` and forwards
/// them to that inbound; xray then sends them out through the selected node.
///
/// Keys come from `ProxyNode.providerConfiguration`:
/// address, port, protocol, uuid, password, cipher, alterId, network, tls,
/// sni, host, path, flow, rawLink, nodeID, nodeName.
enum XrayConfigBuilder {

    static let defaultSocksPort = 1080

    static func configurationDictionary(
        _ configuration: [String: Any],
        socksPort: Int = defaultSocksPort
    ) -> [String: Any] {
        [
            "log": [
                "loglevel": "warning",
                "access": "none",
                "error": "none"
            ],
            "inbounds": [
                [
                    "tag": "tun-socks-in",
                    "protocol": "socks",
                    "listen": "127.0.0.1",
                    "port": socksPort,
                    "settings": [
                        "auth": "noauth",
                        "udp": true,
                        "ip": "127.0.0.1"
                    ]
                ]
            ],
            "outbounds": [
                proxyOutbound(configuration),
                ["tag": "direct", "protocol": "freedom"],
                ["tag": "block", "protocol": "blackhole"]
            ],
            "routing": [
                "domainStrategy": "IPIfNonMatch",
                "rules": [
                    // Local/private networks must never go through the proxy.
                    ["type": "field", "ip": ["geoip:private"], "outboundTag": "direct"]
                ]
            ]
        ]
    }

    static func makeJSON(
        _ configuration: [String: Any],
        socksPort: Int = defaultSocksPort
    ) throws -> Data {
        try JSONSerialization.data(
            withJSONObject: configurationDictionary(configuration, socksPort: socksPort),
            options: [.prettyPrinted, .sortedKeys]
        )
    }

    /// Writes the config into the App Group container so both the app and the
    /// tunnel extension can read it. Falls back to the caches directory when the
    /// App Group is unavailable (e.g. unsigned simulator builds).
    @discardableResult
    static func writeConfigFile(
        _ configuration: [String: Any],
        socksPort: Int = defaultSocksPort
    ) throws -> URL {
        let data = try makeJSON(configuration, socksPort: socksPort)
        let directory = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: AppConstants.appGroupIdentifier)
            ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("xray-config.json")
        try data.write(to: url, options: .atomic)
        return url
    }

    // MARK: - Outbound

    private static func proxyOutbound(_ c: [String: Any]) -> [String: Any] {
        let address = c["address"] as? String ?? "127.0.0.1"
        let port = c["port"] as? Int ?? 443
        let uuid = c["uuid"] as? String ?? ""
        let password = c["password"] as? String ?? ""
        let cipher = c["cipher"] as? String ?? "aes-256-gcm"
        let alterId = c["alterId"] as? Int ?? 0
        let flow = c["flow"] as? String ?? ""
        let `protocol` = c["protocol"] as? String ?? "vmess"

        var outbound: [String: Any] = ["tag": "proxy", "protocol": `protocol`]

        switch `protocol` {
        case "vless":
            var user: [String: Any] = ["id": uuid, "encryption": "none"]
            if !flow.isEmpty { user["flow"] = flow }
            outbound["settings"] = [
                "vnext": [["address": address, "port": port, "users": [user]]]
            ]
        case "trojan":
            outbound["settings"] = [
                "servers": [["address": address, "port": port, "password": password]]
            ]
        case "shadowsocks":
            outbound["settings"] = [
                "servers": [
                    [
                        "address": address,
                        "port": port,
                        "method": cipher,
                        "password": password,
                        "uot": false
                    ]
                ]
            ]
        default: // vmess
            outbound["settings"] = [
                "vnext": [
                    [
                        "address": address,
                        "port": port,
                        "users": [["id": uuid, "alterId": alterId, "security": "auto"]]
                    ]
                ]
            ]
        }

        if let stream = streamSettings(c), !stream.isEmpty {
            outbound["streamSettings"] = stream
        }
        outbound["mux"] = ["enabled": false]
        return outbound
    }

    // MARK: - Stream settings

    private static func streamSettings(_ c: [String: Any]) -> [String: Any]? {
        let network = c["network"] as? String ?? "tcp"
        let hasTLS = (c["tls"] as? Bool) ?? false
        let sni = c["sni"] as? String ?? ""
        let host = c["host"] as? String ?? ""
        let path = c["path"] as? String ?? ""

        var stream: [String: Any] = ["network": network, "security": hasTLS ? "tls" : "none"]

        if hasTLS {
            var tls: [String: Any] = ["allowInsecure": false]
            let serverName = sni.isEmpty ? host : sni
            if !serverName.isEmpty { tls["serverName"] = serverName }
            stream["tlsSettings"] = tls
        }

        switch network {
        case "ws":
            var ws: [String: Any] = [:]
            if !path.isEmpty { ws["path"] = path }
            if !host.isEmpty { ws["headers"] = ["Host": host] }
            stream["wsSettings"] = ws
        case "grpc":
            if !path.isEmpty { stream["grpcSettings"] = ["serviceName": path] }
        case "h2", "http":
            var http: [String: Any] = [:]
            if !path.isEmpty { http["path"] = path }
            if !host.isEmpty { http["host"] = [host] }
            stream["httpSettings"] = http
        default:
            break
        }
        return stream
    }
}

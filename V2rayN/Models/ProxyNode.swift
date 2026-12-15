import Foundation

enum ProxyProtocol: String, Codable, CaseIterable, Identifiable, Sendable {
    case vmess
    case vless
    case trojan
    case shadowsocks

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .shadowsocks: return "Shadowsocks"
        case .vmess, .vless, .trojan: return rawValue.uppercased()
        }
    }
}

struct ProxyNode: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var name: String
    var protocolType: ProxyProtocol
    var address: String
    var port: Int
    var uuid: String?
    var password: String?
    var cipher: String?
    var alterId: Int?
    var network: String?
    var tls: Bool?
    var sni: String?
    var host: String?
    var path: String?
    var flow: String?
    var rawLink: String
    var latency: Int?

    init(
        id: UUID = UUID(),
        name: String,
        protocolType: ProxyProtocol,
        address: String,
        port: Int,
        uuid: String? = nil,
        password: String? = nil,
        cipher: String? = nil,
        alterId: Int? = nil,
        network: String? = nil,
        tls: Bool? = nil,
        sni: String? = nil,
        host: String? = nil,
        path: String? = nil,
        flow: String? = nil,
        rawLink: String,
        latency: Int? = nil
    ) {
        self.id = id
        self.name = name
        self.protocolType = protocolType
        self.address = address
        self.port = port
        self.uuid = uuid
        self.password = password
        self.cipher = cipher
        self.alterId = alterId
        self.network = network
        self.tls = tls
        self.sni = sni
        self.host = host
        self.path = path
        self.flow = flow
        self.rawLink = rawLink
        self.latency = latency
    }

    var endpoint: String {
        "\(address):\(port)"
    }

    /// Configuration passed to the Packet Tunnel Provider via NETunnelProviderProtocol.
    var providerConfiguration: [String: Any] {
        var config: [String: Any] = [
            "nodeID": id.uuidString,
            "nodeName": name,
            "address": address,
            "port": port,
            "protocol": protocolType.rawValue,
            "rawLink": rawLink
        ]
        config["uuid"] = uuid
        config["password"] = password
        if let cipher { config["cipher"] = cipher }
        if let alterId { config["alterId"] = alterId }
        if let network { config["network"] = network }
        if let tls { config["tls"] = tls }
        if let sni { config["sni"] = sni }
        if let host { config["host"] = host }
        if let path { config["path"] = path }
        if let flow { config["flow"] = flow }
        return config
    }
}

import Foundation

/// Converts a subscription body (plain links or base64-encoded links) into proxy nodes.
/// Supported formats: VMess, VLESS, Trojan and Shadowsocks (SIP002 + legacy).
enum SubscriptionParser {

    static func parse(_ content: String) -> [ProxyNode] {
        let decoded = decodeSubscriptionBody(content)
        let links = decoded
            .components(separatedBy: .newlines)
            .flatMap { $0.components(separatedBy: " ") }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        return links.compactMap(parseLink)
    }

    static func parseLink(_ rawLink: String) -> ProxyNode? {
        let link = rawLink.trimmingCharacters(in: .whitespacesAndNewlines)
        if link.hasPrefix("vmess://") { return parseVmess(link) }
        if link.hasPrefix("vless://") { return parseVLESS(link) }
        if link.hasPrefix("trojan://") { return parseTrojan(link) }
        if link.hasPrefix("ss://") { return parseShadowsocks(link) }
        return nil
    }

    // MARK: - Base64 helpers

    static func decodeBase64(_ value: String) -> String? {
        var base64 = value
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
            .filter { !$0.isWhitespace }

        let remainder = base64.count % 4
        if remainder != 0 {
            base64 += String(repeating: "=", count: 4 - remainder)
        }

        guard let data = Data(base64Encoded: base64, options: .ignoreUnknownCharacters) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    private static func decodeSubscriptionBody(_ content: String) -> String {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        // A plain-text subscription already contains URI schemes.
        if trimmed.contains("://") {
            return content
        }
        let compact = trimmed.filter { !$0.isWhitespace }
        return decodeBase64(compact) ?? content
    }

    // MARK: - Per-protocol parsers

    private static func parseVmess(_ link: String) -> ProxyNode? {
        let payload = String(link.dropFirst("vmess://".count))
        guard
            let json = decodeBase64(payload),
            let data = json.data(using: .utf8),
            let object = try? JSONSerialization.jsonObject(with: data),
            let dict = object as? [String: Any]
        else { return nil }

        let address = dict["add"] as? String ?? ""
        let port = intValue(dict["port"]) ?? 0
        guard !address.isEmpty, port > 0 else { return nil }

        let name = dict["ps"] as? String ?? "VMess \(address)"
        let tlsRaw = (dict["tls"] as? String)?.lowercased()
        let tls = tlsRaw == "tls"
        let host = dict["host"] as? String
        let sni = dict["sni"] as? String ?? (tls ? host : nil)

        return ProxyNode(
            name: name,
            protocolType: .vmess,
            address: address,
            port: port,
            uuid: dict["id"] as? String,
            cipher: dict["scy"] as? String ?? "auto",
            alterId: intValue(dict["aid"]),
            network: dict["net"] as? String ?? "tcp",
            tls: tls,
            sni: sni,
            host: host,
            path: dict["path"] as? String,
            rawLink: link
        )
    }

    private static func parseVLESS(_ link: String) -> ProxyNode? {
        guard let components = URLComponents(string: link),
              let address = components.host,
              let port = components.port,
              port > 0
        else { return nil }

        let params = queryParams(components)
        let security = params["security"]?.lowercased() ?? ""
        let tls = security == "tls" || security == "reality"
        let host = params["host"]
        let name = components.fragment?.removingPercentEncoding ?? "VLESS \(address)"

        return ProxyNode(
            name: name,
            protocolType: .vless,
            address: address,
            port: port,
            uuid: components.user?.removingPercentEncoding,
            cipher: params["encryption"] ?? "none",
            network: params["type"] ?? "tcp",
            tls: tls,
            sni: params["sni"] ?? params["host"],
            host: host,
            path: params["path"],
            flow: params["flow"],
            rawLink: link
        )
    }

    private static func parseTrojan(_ link: String) -> ProxyNode? {
        guard let components = URLComponents(string: link),
              let address = components.host,
              let port = components.port,
              port > 0
        else { return nil }

        let params = queryParams(components)
        let tls = params["security"]?.lowercased() != "none"
        let host = params["host"]
        let name = components.fragment?.removingPercentEncoding ?? "Trojan \(address)"

        return ProxyNode(
            name: name,
            protocolType: .trojan,
            address: address,
            port: port,
            password: components.user?.removingPercentEncoding,
            network: params["type"] ?? "tcp",
            tls: tls,
            sni: params["sni"] ?? params["host"],
            host: host,
            path: params["path"],
            flow: params["flow"],
            rawLink: link
        )
    }

    private static func parseShadowsocks(_ link: String) -> ProxyNode? {
        let payload = String(link.dropFirst("ss://".count))
        let withoutFragment = payload.components(separatedBy: "#").first ?? payload
        let name = link.components(separatedBy: "#").dropFirst().first?.removingPercentEncoding
            ?? "Shadowsocks"

        // SIP002: ss://base64(method:password)@host:port#name
        if withoutFragment.contains("@") {
            guard let components = URLComponents(string: link),
                  let encodedCredentials = components.user,
                  let credentials = decodeBase64(encodedCredentials),
                  let separator = credentials.firstIndex(of: ":"),
                  let address = components.host,
                  let port = components.port,
                  port > 0
            else { return nil }

            return ProxyNode(
                name: name,
                protocolType: .shadowsocks,
                address: address,
                port: port,
                cipher: String(credentials[..<separator]),
                password: String(credentials[credentials.index(after: separator)...]),
                rawLink: link
            )
        }

        // Legacy: ss://base64(method:password@host:port)#name
        guard let decoded = decodeBase64(withoutFragment),
              let at = decoded.lastIndex(of: "@"),
              let colon = decoded.lastIndex(of: ":")
        else { return nil }

        let credentials = String(decoded[..<at])
        let address = String(decoded[decoded.index(after: at)..<colon])
        let portString = String(decoded[decoded.index(after: colon)...])
        guard !address.isEmpty, let port = Int(portString), port > 0,
              let separator = credentials.firstIndex(of: ":")
        else { return nil }

        return ProxyNode(
            name: name,
            protocolType: .shadowsocks,
            address: address,
            port: port,
            cipher: String(credentials[..<separator]),
            password: String(credentials[credentials.index(after: separator)...]),
            rawLink: link
        )
    }

    // MARK: - Small utilities

    private static func queryParams(_ components: URLComponents) -> [String: String] {
        var result: [String: String] = [:]
        for item in components.queryItems ?? [] {
            result[item.name.lowercased()] = item.value
        }
        return result
    }

    private static func intValue(_ value: Any?) -> Int? {
        switch value {
        case let int as Int: return int
        case let number as NSNumber: return number.intValue
        case let string as String: return Int(string)
        default: return nil
        }
    }
}

import XCTest
@testable import ParserCore

final class XrayConfigBuilderTests: XCTestCase {

    private func outbounds(_ c: [String: Any]) -> [[String: Any]] {
        (XrayConfigBuilder.configurationDictionary(c)["outbounds"] as? [[String: Any]]) ?? []
    }

    private func firstSettings(_ c: [String: Any]) -> [String: Any] {
        outbounds(c).first?["settings"] as? [String: Any] ?? [:]
    }

    private func stream(_ c: [String: Any]) -> [String: Any] {
        outbounds(c).first?["streamSettings"] as? [String: Any] ?? [:]
    }

    func testConfigIsValidJSONWithInboundAndRouting() throws {
        let c: [String: Any] = ["address": "example.com", "port": 443, "protocol": "vmess"]
        let data = try XrayConfigBuilder.makeJSON(c)
        let object = try JSONSerialization.jsonObject(with: data)
        let root = try XCTUnwrap(object as? [String: Any])
        let inbound = try XCTUnwrap((root["inbounds"] as? [[String: Any]])?.first)
        XCTAssertEqual(inbound["protocol"] as? String, "socks")
        XCTAssertEqual(inbound["port"] as? Int, XrayConfigBuilder.defaultSocksPort)
        XCTAssertEqual((root["outbounds"] as? [[String: Any]])?.count, 3)
        XCTAssertNotNil(root["routing"])
    }

    func testVMessOutbound() {
        let c: [String: Any] = [
            "address": "example.com", "port": 443, "protocol": "vmess",
            "uuid": "12345678-abcd-efgh-ijkl-mnopqrstuvwx", "alterId": 0,
            "network": "ws", "tls": true, "host": "cdn.example.com", "path": "/web"
        ]
        XCTAssertEqual(outbounds(c).first?["protocol"] as? String, "vmess")
        let vnext = (firstSettings(c)["vnext"] as? [[String: Any]])?.first
        XCTAssertEqual(vnext?["address"] as? String, "example.com")
        XCTAssertEqual(vnext?["port"] as? Int, 443)
        let user = (vnext?["users"] as? [[String: Any]])?.first
        XCTAssertEqual(user?["id"] as? String, "12345678-abcd-efgh-ijkl-mnopqrstuvwx")
        XCTAssertEqual(stream(c)["network"] as? String, "ws")
        XCTAssertEqual(stream(c)["security"] as? String, "tls")
        XCTAssertEqual((stream(c)["wsSettings"] as? [String: Any])?["path"] as? String, "/web")
        XCTAssertEqual(((stream(c)["wsSettings"] as? [String: Any])?["headers"] as? [String: Any])?["Host"] as? String, "cdn.example.com")
    }

    func testVLESSOutboundWithSNI() {
        let c: [String: Any] = [
            "address": "example.net", "port": 8443, "protocol": "vless",
            "uuid": "uuid-1", "network": "ws", "tls": true,
            "sni": "example.net", "path": "/ws", "flow": "xtls-rprx-vision"
        ]
        XCTAssertEqual(outbounds(c).first?["protocol"] as? String, "vless")
        let vnext = (firstSettings(c)["vnext"] as? [[String: Any]])?.first
        let user = (vnext?["users"] as? [[String: Any]])?.first
        XCTAssertEqual(user?["encryption"] as? String, "none")
        XCTAssertEqual(user?["flow"] as? String, "xtls-rprx-vision")
        XCTAssertEqual((stream(c)["tlsSettings"] as? [String: Any])?["serverName"] as? String, "example.net")
    }

    func testTrojanAndShadowsocksOutbounds() {
        let trojan: [String: Any] = [
            "address": "example.org", "port": 443, "protocol": "trojan",
            "password": "password", "tls": true, "sni": "example.org"
        ]
        XCTAssertEqual(outbounds(trojan).first?["protocol"] as? String, "trojan")
        let ts = (firstSettings(trojan)["servers"] as? [[String: Any]])?.first
        XCTAssertEqual(ts?["password"] as? String, "password")

        let ss: [String: Any] = [
            "address": "ss.example.com", "port": 8388, "protocol": "shadowsocks",
            "cipher": "aes-256-gcm", "password": "password"
        ]
        XCTAssertEqual(outbounds(ss).first?["protocol"] as? String, "shadowsocks")
        let ssServer = (firstSettings(ss)["servers"] as? [[String: Any]])?.first
        XCTAssertEqual(ssServer?["method"] as? String, "aes-256-gcm")
        XCTAssertEqual(ssServer?["password"] as? String, "password")
    }

    func testNoTLSByDefault() {
        let streamSettings = stream(["address": "a", "port": 1, "protocol": "vmess"])
        XCTAssertEqual(streamSettings["security"] as? String, "none")
        XCTAssertNil(streamSettings["tlsSettings"])
    }
}

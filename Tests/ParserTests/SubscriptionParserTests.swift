import XCTest
@testable import ParserCore

final class SubscriptionParserTests: XCTestCase {

    private let plainLinks = """
    vmess://eyJ2IjoiMiIsInBzIjoiVk1lc3MgTm9kZSAxIiwiYWRkIjoiZXhhbXBsZS5jb20iLCJwb3J0IjoiNDQzIiwiaWQiOiIxMjM0NTY3OC1hYmNkLWVmZ2gtaWprbC1tbm9wcXJzdHV2dyIsImFpZCI6IjAiLCJuZXQiOiJ3cyIsInR5cGUiOiJub25lIiwiaG9zdCI6ImNkbi5leGFtcGxlLmNvbSIsInBhdGgiOiIvd2ViIiwidGxzIjoidGxzIn0=
    vless://12345678-abcd-efgh-ijkl-mnopqrstuvwx@example.net:8443?encryption=none&security=tls&type=ws&host=cdn.example.net&path=%2Fws&sni=example.net#VLESS%20Node
    trojan://password@example.org:443?security=tls&type=tcp&sni=example.org#Trojan%20Node
    ss://YWVzLTI1Ni1nY206cGFzc3dvcmQ=@ss.example.com:8388#SS%20Node
    """

    private let encodedSubscription = "dm1lc3M6Ly9leUoySWpvaU1pSXNJbkJ6SWpvaVZrMWxjM01nVG05a1pTQXhJaXdpWVdSa0lqb2laWGhoYlhCc1pTNWpiMjBpTENKd2IzSjBJam9pTkRReklpd2lhV1FpT2lJeE1qTTBOVFkzT0MxaFltTmtMV1ZtWjJndGFXcHJiQzF0Ym05d2NYSnpkSFYyZHlJc0ltRnBaQ0k2SWpBaUxDSnVaWFFpT2lKM2N5SXNJblI1Y0dVaU9pSnViMjVsSWl3aWFHOXpkQ0k2SW1Oa2JpNWxlR0Z0Y0d4bExtTnZiU0lzSW5CaGRHZ2lPaUl2ZDJWaUlpd2lkR3h6SWpvaWRHeHpJbjA9CnZsZXNzOi8vMTIzNDU2NzgtYWJjZC1lZmdoLWlqa2wtbW5vcHFyc3R1dnd4QGV4YW1wbGUubmV0Ojg0NDM/ZW5jcnlwdGlvbj1ub25lJnNlY3VyaXR5PXRscyZ0eXBlPXdzJmhvc3Q9Y2RuLmV4YW1wbGUubmV0JnBhdGg9JTJGd3Mmc25pPWV4YW1wbGUubmV0I1ZMRVNTJTIwTm9kZQp0cm9qYW46Ly9wYXNzd29yZEBleGFtcGxlLm9yZzo0NDM/c2VjdXJpdHk9dGxzJnR5cGU9dGNwJnNuaT1leGFtcGxlLm9yZyNUcm9qYW4lMjBOb2RlCnNzOi8vWVdWekxUSTFOaTFuWTIwNmNHRnpjM2R2Y21RPUBzcy5leGFtcGxlLmNvbTo4Mzg4I1NTJTIwTm9kZQo="

    func testParsePlainSubscription() {
        let nodes = SubscriptionParser.parse(plainLinks)

        XCTAssertEqual(nodes.count, 4)
        XCTAssertEqual(nodes[0].protocolType, .vmess)
        XCTAssertEqual(nodes[0].name, "VMess Node 1")
        XCTAssertEqual(nodes[0].address, "example.com")
        XCTAssertEqual(nodes[0].port, 443)
        XCTAssertEqual(nodes[0].network, "ws")
        XCTAssertEqual(nodes[0].tls, true)

        XCTAssertEqual(nodes[1].protocolType, .vless)
        XCTAssertEqual(nodes[1].name, "VLESS Node")
        XCTAssertEqual(nodes[1].port, 8443)
        XCTAssertEqual(nodes[1].path, "/ws")

        XCTAssertEqual(nodes[2].protocolType, .trojan)
        XCTAssertEqual(nodes[2].password, "password")

        XCTAssertEqual(nodes[3].protocolType, .shadowsocks)
        XCTAssertEqual(nodes[3].cipher, "aes-256-gcm")
        XCTAssertEqual(nodes[3].password, "password")
    }

    func testParseBase64Subscription() throws {
        let nodes = SubscriptionParser.parse(encodedSubscription)
        XCTAssertEqual(nodes.count, 4)
        XCTAssertEqual(Set(nodes.map(\.protocolType)), Set(ProxyProtocol.allCases))
    }

    func testBase64PaddingIsAdded() {
        XCTAssertEqual(SubscriptionParser.decodeBase64("YQ"), "a")
        XCTAssertEqual(SubscriptionParser.decodeBase64("YWI"), "ab")
    }

    func testUnsupportedLinkIsIgnored() {
        let nodes = SubscriptionParser.parse("http://example.com/not-a-node\nvmess://invalid")
        XCTAssertTrue(nodes.isEmpty)
    }
}

import Foundation

struct Subscription: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var name: String
    var url: URL
    var nodes: [ProxyNode]
    var lastUpdated: Date?
    var isEnabled: Bool

    init(
        id: UUID = UUID(),
        name: String,
        url: URL,
        nodes: [ProxyNode] = [],
        lastUpdated: Date? = nil,
        isEnabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.url = url
        self.nodes = nodes
        self.lastUpdated = lastUpdated
        self.isEnabled = isEnabled
    }
}

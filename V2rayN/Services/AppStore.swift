import Foundation
import Combine

@MainActor
final class AppStore: ObservableObject {
    @Published var subscriptions: [Subscription] = []
    @Published var selectedNodeID: UUID?
    @Published var status: ConnectionStatus = .invalid
    @Published var isRefreshing = false
    @Published var isDemoMode = AppConstants.defaultDemoMode
    @Published var errorMessage: String?
    @Published var testingNodeID: UUID?

    let vpnManager = VPNManager()

    private var cancellables = Set<AnyCancellable>()

    private struct PersistedState: Codable {
        var subscriptions: [Subscription]
        var selectedNodeID: UUID?
        var isDemoMode: Bool
    }

    private var storeURL: URL {
        let fileManager = FileManager.default
        let base = fileManager.containerURL(forSecurityApplicationGroupIdentifier: AppConstants.appGroupIdentifier)
            ?? fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        if !fileManager.fileExists(atPath: base.path) {
            try? fileManager.createDirectory(at: base, withIntermediateDirectories: true)
        }
        return base.appendingPathComponent(AppConstants.stateFileName)
    }

    init() {
        load()

        vpnManager.$status
            .sink { [weak self] newStatus in
                Task { @MainActor in self?.status = newStatus }
            }
            .store(in: &cancellables)

        Task { await vpnManager.restore() }
    }

    // MARK: - Derived state

    var allNodes: [ProxyNode] {
        subscriptions.flatMap { $0.nodes }
    }

    var selectedNode: ProxyNode? {
        allNodes.first { $0.id == selectedNodeID }
    }

    var statusText: String {
        status.displayText
    }

    var isConnecting: Bool {
        status.isBusy
    }

    // MARK: - Subscription actions

    func addSubscription(name: String, url: URL) async {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            errorMessage = "请输入订阅名称"
            return
        }
        guard !subscriptions.contains(where: { $0.url == url }) else {
            errorMessage = "该订阅链接已存在"
            return
        }

        let subscription = Subscription(name: trimmedName, url: url)
        subscriptions.append(subscription)
        save()
        await refresh(subscriptionID: subscription.id)
    }

    func refresh(subscriptionID: UUID) async {
        guard let index = subscriptions.firstIndex(where: { $0.id == subscriptionID }) else { return }

        isRefreshing = true
        defer { isRefreshing = false }

        let name = subscriptions[index].name
        let url = subscriptions[index].url

        do {
            let nodes = try await SubscriptionService.fetchNodes(from: url)
            subscriptions[index].nodes = nodes
            subscriptions[index].lastUpdated = Date()
            if selectedNodeID == nil {
                selectedNodeID = nodes.first?.id
            }
            save()
        } catch {
            errorMessage = "更新「\(name)」失败：\(error.localizedDescription)"
        }
    }

    func updateAll() async {
        let ids = subscriptions.filter(\.isEnabled).map(\.id)
        for id in ids {
            await refresh(subscriptionID: id)
        }
    }

    func deleteSubscription(id: UUID) {
        subscriptions.removeAll { $0.id == id }
        if let selected = selectedNodeID, !allNodes.contains(where: { $0.id == selected }) {
            selectedNodeID = allNodes.first?.id
        }
        save()
    }

    // MARK: - Node / connection actions

    func testLatency(for node: ProxyNode) async {
        guard testingNodeID != node.id else { return }
        testingNodeID = node.id
        defer { testingNodeID = nil }

        do {
            let latency = try await LatencyTester.measure(to: node)
            setLatency(latency, for: node.id)
        } catch {
            setLatency(nil, for: node.id)
            errorMessage = "节点 \(node.name) 测速失败：\(error.localizedDescription)"
        }
    }

    func connect() async {
        guard let node = selectedNode else {
            errorMessage = "请先选择一个节点"
            return
        }

        var configuration = node.providerConfiguration
        configuration["fullTunnel"] = !isDemoMode

        do {
            try await vpnManager.connect(to: node, extraConfiguration: configuration)
        } catch {
            errorMessage = "启动加速失败：\(error.localizedDescription)"
        }
    }

    func disconnect() {
        vpnManager.disconnect()
    }

    func clearAll() {
        disconnect()
        subscriptions = []
        selectedNodeID = nil
        try? FileManager.default.removeItem(at: storeURL)
        save()
    }

    // MARK: - Private

    private func setLatency(_ latency: Int?, for nodeID: UUID) {
        guard
            let subscriptionIndex = subscriptions.firstIndex(where: { $0.nodes.contains { $0.id == nodeID } }),
            let nodeIndex = subscriptions[subscriptionIndex].nodes.firstIndex(where: { $0.id == nodeID })
        else { return }

        subscriptions[subscriptionIndex].nodes[nodeIndex].latency = latency
        save()
    }

    private func load() {
        guard
            let data = try? Data(contentsOf: storeURL),
            let state = try? JSONDecoder().decode(PersistedState.self, from: data)
        else { return }

        subscriptions = state.subscriptions
        selectedNodeID = state.selectedNodeID
        isDemoMode = state.isDemoMode
    }

    func save() {
        let state = PersistedState(
            subscriptions: subscriptions,
            selectedNodeID: selectedNodeID,
            isDemoMode: isDemoMode
        )
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: storeURL, options: .atomic)
    }
}

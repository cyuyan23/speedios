import SwiftUI
import UIKit

struct NodesView: View {
    @EnvironmentObject private var store: AppStore
    @SceneStorage("v2rayn.selectedTab") private var selectedTab = 0
    @State private var searchText = ""

    var body: some View {
        NavigationStack {
            Group {
                if store.allNodes.isEmpty {
                    emptyState
                } else {
                    nodeList
                }
            }
            .navigationTitle("节点")
            .searchable(text: $searchText, prompt: "搜索节点名称或地址")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if store.isRefreshing {
                        ProgressView()
                            .scaleEffect(0.8)
                            .accessibilityLabel("正在更新订阅")
                    } else {
                        Button {
                            Task { await store.updateAll() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .accessibilityLabel("更新全部订阅")
                    }
                }
            }
            .safeAreaInset(edge: .bottom) { connectionBar }
        }
    }

    // MARK: - Sections

    private var nodeList: some View {
        List {
            ForEach(filteredSubscriptions) { subscription in
                Section {
                    ForEach(subscription.nodes) { node in
                        NodeRow(
                            node: node,
                            isSelected: store.selectedNodeID == node.id,
                            isTesting: store.testingNodeID == node.id
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            store.selectedNodeID = node.id
                        }
                        .contextMenu {
                            Button {
                                Task { await store.testLatency(for: node) }
                            } label: {
                                Label("测试延迟", systemImage: "gauge")
                            }
                            Button {
                                UIPasteboard.general.string = node.rawLink
                            } label: {
                                Label("复制分享链接", systemImage: "doc.on.doc")
                            }
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button {
                                Task { await store.testLatency(for: node) }
                            } label: {
                                Label("测速", systemImage: "gauge")
                            }
                            .tint(.blue)
                        }
                    }
                } header: {
                    HStack {
                        Text(subscription.name)
                        Spacer()
                        if let date = subscription.lastUpdated {
                            Text(date, style: .relative)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "network.slash")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text("还没有节点")
                .font(.headline)
            Text("前往「订阅」添加订阅链接并更新，即可在这里选择节点。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("去添加订阅") { selectedTab = 1 }
                .buttonStyle(.borderedProminent)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var connectionBar: some View {
        VStack(spacing: 8) {
            HStack {
                Text(store.selectedNode.map { "已选：\($0.name)" } ?? "未选择节点")
                    .font(.caption)
                    .lineLimit(1)
                Spacer()
                HStack(spacing: 5) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 8, height: 8)
                    Text(store.statusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Button {
                if store.status == .connected {
                    store.disconnect()
                } else {
                    Task { await store.connect() }
                }
            } label: {
                HStack(spacing: 8) {
                    if store.isConnecting {
                        ProgressView()
                            .tint(.white)
                    }
                    Text(store.status == .connected ? "断开连接" : "开启加速")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(store.selectedNode == nil || store.isConnecting || store.status == .disconnecting)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.regularMaterial)
    }

    // MARK: - Helpers

    private var filteredSubscriptions: [Subscription] {
        guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return store.subscriptions
        }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.subscriptions.compactMap { subscription in
            let matched = subscription.nodes.filter {
                $0.name.localizedCaseInsensitiveContains(query)
                    || $0.address.localizedCaseInsensitiveContains(query)
            }
            guard !matched.isEmpty else { return nil }
            var copy = subscription
            copy.nodes = matched
            return copy
        }
    }

    private var statusColor: Color {
        switch store.status {
        case .connected: return .green
        case .connecting, .reasserting: return .orange
        case .disconnecting: return .secondary
        case .disconnected, .invalid: return .secondary
        }
    }
}

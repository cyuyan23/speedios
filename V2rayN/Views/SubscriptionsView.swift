import SwiftUI

struct SubscriptionsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var isShowingEditor = false
    @State private var subscriptionToDelete: Subscription?

    var body: some View {
        NavigationStack {
            Group {
                if store.subscriptions.isEmpty {
                    emptyState
                } else {
                    subscriptionList
                }
            }
            .navigationTitle("订阅")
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
                            Image(systemName: "arrow.triangle.2.circlepath")
                        }
                        .accessibilityLabel("更新全部订阅")
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        isShowingEditor = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("新增订阅")
                }
            }
            .sheet(isPresented: $isShowingEditor) {
                SubscriptionEditorView { name, url in
                    Task { await store.addSubscription(name: name, url: url) }
                }
            }
            .refreshable {
                await store.updateAll()
            }
            .alert(
                "删除订阅",
                isPresented: Binding(
                    get: { subscriptionToDelete != nil },
                    set: { presented in
                        if !presented { subscriptionToDelete = nil }
                    }
                )
            ) {
                Button("取消", role: .cancel) { }
                Button("删除", role: .destructive) {
                    if let subscription = subscriptionToDelete {
                        store.deleteSubscription(id: subscription.id)
                    }
                }
            } message: {
                Text("将同时移除该订阅下的所有节点，此操作不可撤销。")
            }
        }
    }

    private var subscriptionList: some View {
        List {
            ForEach(store.subscriptions) { subscription in
                NavigationLink {
                    if let current = store.subscriptions.first(where: { $0.id == subscription.id }) {
                        SubscriptionDetailView(subscription: current)
                    }
                } label: {
                    SubscriptionRow(subscription: subscription)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button(role: .destructive) {
                        subscriptionToDelete = subscription
                    } label: {
                        Label("删除", systemImage: "trash")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "rectangle.stack.badge.plus")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text("还没有订阅")
                .font(.headline)
            Text("添加订阅链接后，应用会解析其中的节点供你选择。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("添加订阅") { isShowingEditor = true }
                .buttonStyle(.borderedProminent)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct SubscriptionRow: View {
    let subscription: Subscription

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(subscription.name)
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                if !subscription.isEnabled {
                    Text("已停用")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            HStack {
                Text("\(subscription.nodes.count) 个节点")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if let date = subscription.lastUpdated {
                    Text("更新于 \(date.formatted(date: .omitted, time: .shortened))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Text(subscription.url.absoluteString)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.vertical, 4)
        .frame(minHeight: 64)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(subscription.name)，\(subscription.nodes.count) 个节点")
    }
}

struct SubscriptionDetailView: View {
    @EnvironmentObject private var store: AppStore
    let subscription: Subscription

    var body: some View {
        List {
            Section {
                ForEach(subscription.nodes) { node in
                    NodeRow(
                        node: node,
                        isSelected: store.selectedNodeID == node.id,
                        isTesting: store.testingNodeID == node.id
                    )
                    .contentShape(Rectangle())
                    .onTapGesture { store.selectedNodeID = node.id }
                }
            } header: {
                Text("节点（点击选择）")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(subscription.name)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    Task { await store.refresh(subscriptionID: subscription.id) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .accessibilityLabel("更新该订阅")
            }
        }
    }
}

struct SubscriptionEditorView: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (String, URL) -> Void

    @State private var name = ""
    @State private var urlString = ""
    @State private var validationMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("订阅信息") {
                    TextField("名称（例如：我的订阅）", text: $name)
                    TextField("订阅链接 https://...", text: $urlString)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                }
                if let validationMessage {
                    Section {
                        Text(validationMessage)
                            .foregroundStyle(.red)
                            .font(.caption)
                    }
                }
            }
            .navigationTitle("新增订阅")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("保存") { save() }
                }
            }
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedURL = urlString.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty else {
            validationMessage = "请输入订阅名称"
            return
        }
        guard let url = URL(string: trimmedURL),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            validationMessage = "请输入有效的 http 或 https 订阅链接"
            return
        }

        onSave(trimmedName, url)
        dismiss()
    }
}

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @SceneStorage("v2rayn.selectedTab") private var selectedTab = 0

    var body: some View {
        NavigationStack {
            Form {
                Section("连接") {
                    LabeledContent("当前状态", value: store.statusText)
                    LabeledContent("已选节点", value: store.selectedNode?.name ?? "未选择")
                    Button(store.status == .connected ? "断开连接" : "连接所选节点") {
                        if store.status == .connected {
                            store.disconnect()
                        } else {
                            Task { await store.connect() }
                        }
                    }
                    .disabled(store.selectedNode == nil || store.isConnecting || store.status == .disconnecting)
                }

                Section("代理核心") {
                    LabeledContent("当前核心", value: "Mock（演示）")
                    Toggle("演示模式（不接管系统流量）", isOn: Binding(
                        get: { store.isDemoMode },
                        set: { store.isDemoMode = $0 }
                    ))
                    Text("演示模式下隧道不会接管默认路由，因此即使未接入真实代理核心，也不会让设备断网。接入 libxray 后可关闭此开关。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .onChange(of: store.isDemoMode) { _ in
                    store.save()
                }

                Section("数据") {
                    Button("清空本地订阅与节点", role: .destructive) {
                        store.clearAll()
                        selectedTab = 1
                    }
                }

                Section("关于") {
                    Text("V2rayN iOS 演示工程：支持订阅管理、订阅更新、节点选择与隧道连接控制。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("请遵守所在地法律法规，仅将本工具用于合法合规的网络场景。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设置")
        }
    }
}

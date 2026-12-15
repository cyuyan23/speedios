import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: AppStore
    @SceneStorage("v2rayn.selectedTab") private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            NodesView()
                .tabItem { Label("节点", systemImage: "network") }
                .tag(0)
            SubscriptionsView()
                .tabItem { Label("订阅", systemImage: "rectangle.stack") }
                .tag(1)
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape") }
                .tag(2)
        }
        .alert(
            "提示",
            isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { presented in
                    if !presented { store.errorMessage = nil }
                }
            )
        ) {
            Button("好的", role: .cancel) { }
        } message: {
            Text(store.errorMessage ?? "")
        }
        .onChange(of: store.selectedNodeID) { _ in
            store.save()
        }
    }
}

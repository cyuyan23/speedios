import SwiftUI

struct NodeRow: View {
    let node: ProxyNode
    let isSelected: Bool
    let isTesting: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                .accessibilityLabel(isSelected ? "已选择" : "未选择")

            VStack(alignment: .leading, spacing: 4) {
                Text(node.name)
                    .font(.headline)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(node.protocolType.displayName)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.quaternary, in: Capsule())

                    Text(node.endpoint)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            if isTesting {
                ProgressView()
                    .scaleEffect(0.8)
                    .accessibilityLabel("测速中")
            } else if let latency = node.latency {
                Text("\(latency) ms")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(latency < 200 ? Color.green : Color.orange)
                    .accessibilityLabel("延迟 \(latency) 毫秒")
            }
        }
        .padding(.vertical, 6)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var parts = [node.name, node.protocolType.displayName, node.endpoint]
        if let latency = node.latency { parts.append("延迟 \(latency) 毫秒") }
        if isSelected { parts.append("已选择") }
        return parts.joined(separator: "，")
    }
}

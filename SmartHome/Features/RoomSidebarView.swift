import SwiftUI
import UIKit

struct RoomSidebarView: View {
    @Environment(HomeStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("设备")
                    .font(.headline)
                    .foregroundStyle(HomeTheme.text)
                Text("\(store.activeCount) 台正在工作 · 共 \(store.devices.count) 台")
                    .font(.caption)
                    .foregroundStyle(HomeTheme.muted)
            }
            .padding(16)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    roomChip(nil, title: "全部")
                    roomChip(.living, title: "客厅")
                    roomChip(.kitchen, title: "厨房")
                }
                HStack(spacing: 8) {
                    roomChip(.bedroom, title: "主卧")
                    roomChip(.study, title: "书房")
                    roomChip(.bath, title: "卫浴")
                    roomChip(.entry, title: "玄关")
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(store.visibleDevices) { device in
                        Button {
                            store.select(device.id, presentInspector: UIDevice.current.userInterfaceIdiom != .phone)
                        } label: {
                            deviceRow(device)
                        }
                        .buttonStyle(.plain)
                        .hoverEffect(.highlight)
                        .contextMenu {
                            Button(device.kind == .curtain || device.kind == .doorLock || device.kind == .refrigerator ? "切换" : (device.isActive ? "关闭" : "打开")) {
                                store.togglePower(device.id)
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 16)
            }
        }
        .background(HomeTheme.panel)
        .overlay(alignment: .trailing) { HomeTheme.line.frame(width: 1) }
    }

    private func deviceRow(_ device: SmartDevice) -> some View {
        HStack(spacing: 12) {
            Image(systemName: device.kind.symbol)
                .frame(width: 28)
                .foregroundStyle(device.accent)
            VStack(alignment: .leading, spacing: 3) {
                Text(device.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(HomeTheme.text)
                Text("\(device.room.title) · \(device.statusText)")
                    .font(.caption)
                    .foregroundStyle(HomeTheme.muted)
            }
            Spacer()
            Circle()
                .fill(device.isActive ? HomeTheme.mint : Color.white.opacity(0.18))
                .frame(width: 8, height: 8)
        }
        .padding(12)
        .background(store.selectedDeviceID == device.id ? HomeTheme.gold.opacity(0.14) : HomeTheme.panelRaised)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func roomChip(_ room: RoomID?, title: String) -> some View {
        Button(title) { store.selectedRoom = room }
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(store.selectedRoom == room ? HomeTheme.mint.opacity(0.2) : HomeTheme.panelRaised)
            .foregroundStyle(store.selectedRoom == room ? HomeTheme.mint : HomeTheme.text)
            .clipShape(Capsule())
            .buttonStyle(.plain)
    }
}

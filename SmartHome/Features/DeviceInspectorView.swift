import SwiftUI
import UIKit

struct DeviceInspectorView: View {
    @Environment(HomeStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let device = store.selectedDevice {
                header(device)
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        statusCard(device)
                        controls(device)
                        Button {
                            store.togglePower(device.id)
                        } label: {
                            Text(primaryActionTitle(device))
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(device.isActive ? HomeTheme.danger.opacity(0.9) : HomeTheme.gold)
                                .foregroundStyle(device.isActive ? Color.white : Color.black)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(18)
                }
            } else {
                overview
            }
        }
        .background(HomeTheme.panel)
        .overlay(alignment: .leading) { HomeTheme.line.frame(width: 1) }
    }

    private func header(_ device: SmartDevice) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(device.name)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(HomeTheme.text)
                Text("\(device.room.title) · \(device.kind.title)")
                    .font(.caption)
                    .foregroundStyle(HomeTheme.muted)
            }
            Spacer()
            Button {
                if UIDevice.current.userInterfaceIdiom == .phone {
                    store.inspectorPresented = false
                } else {
                    store.select(nil)
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(HomeTheme.muted)
                    .padding(8)
                    .background(HomeTheme.panelRaised, in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .overlay(alignment: .bottom) { HomeTheme.line.frame(height: 1) }
    }

    private func statusCard(_ device: SmartDevice) -> some View {
        HStack(spacing: 14) {
            Image(systemName: device.kind.symbol)
                .font(.title2)
                .foregroundStyle(device.accent)
                .frame(width: 48, height: 48)
                .background(HomeTheme.panelRaised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(device.statusText)
                    .font(.headline)
                    .foregroundStyle(HomeTheme.text)
                Text("点选 3D 模型或设备列表即可切换")
                    .font(.caption)
                    .foregroundStyle(HomeTheme.muted)
            }
            Spacer()
        }
        .padding(14)
        .background(HomeTheme.panelRaised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private func controls(_ device: SmartDevice) -> some View {
        switch device.kind {
        case .light, .floorLamp:
            sliderRow(title: "亮度", value: device.isOn ? device.brightness : 0, range: 0.05...1) { value in
                store.update(device.id) {
                    $0.brightness = value
                    $0.isOn = value > 0.02
                }
            }
        case .airConditioner:
            sliderRow(title: "温度", value: device.temperature, range: 16...30, format: { "\(Int($0))°C" }) { value in
                store.update(device.id) {
                    $0.temperature = value
                    $0.isOn = true
                }
            }
            modeRow(device)
        case .television, .speaker:
            sliderRow(title: "音量", value: device.volume, range: 0...1) { value in
                store.update(device.id) { $0.volume = value }
            }
        case .curtain:
            sliderRow(title: "开合", value: device.curtainOpen, range: 0...1) { value in
                store.update(device.id) {
                    $0.curtainOpen = value
                    $0.isOn = value > 0.2
                }
            }
        case .waterHeater:
            sliderRow(title: "水温", value: device.temperature, range: 35...65, format: { "\(Int($0))°C" }) { value in
                store.update(device.id) { $0.temperature = value }
            }
        case .refrigerator:
            sliderRow(title: "冷藏温度", value: device.temperature, range: 2...8, format: { "\(Int($0))°C" }) { value in
                store.update(device.id) { $0.temperature = value }
            }
        default:
            Text("这台设备支持开关控制，状态会同步反映在 3D 户型中。")
                .font(.subheadline)
                .foregroundStyle(HomeTheme.muted)
        }
    }

    private func modeRow(_ device: SmartDevice) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("模式")
                .font(.caption)
                .foregroundStyle(HomeTheme.muted)
            ScrollView(.horizontal, showsIndicators: false) {
              HStack {
                ForEach(["制冷", "制热", "送风", "睡眠"], id: \.self) { mode in
                    Button(mode) {
                        store.update(device.id) {
                            $0.modeLabel = mode
                            $0.isOn = true
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(device.modeLabel == mode ? HomeTheme.mint.opacity(0.22) : HomeTheme.panelRaised)
                    .foregroundStyle(device.modeLabel == mode ? HomeTheme.mint : HomeTheme.text)
                    .clipShape(Capsule())
                    .buttonStyle(.plain)
                }
              }
            }
        }
    }

    private func sliderRow(
        title: String,
        value: Double,
        range: ClosedRange<Double>,
        format: @escaping (Double) -> String = { "\(Int($0 * 100))%" },
        onChange: @escaping (Double) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(HomeTheme.muted)
                Spacer()
                Text(format(value))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(HomeTheme.text)
            }
            Slider(value: Binding(get: { value }, set: onChange), in: range)
                .tint(HomeTheme.gold)
        }
    }

    private func primaryActionTitle(_ device: SmartDevice) -> String {
        switch device.kind {
        case .curtain: return device.curtainOpen > 0.5 ? "合上窗帘" : "拉开窗帘"
        case .doorLock: return device.locked ? "开锁" : "上锁"
        case .refrigerator: return "冰箱保持运行"
        default: return device.isOn ? "关闭" : "打开"
        }
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("住宅总览")
                .font(.title3.weight(.semibold))
                .foregroundStyle(HomeTheme.text)
            Text("在 3D 户型里点选设备，或从设备列表进入控制。旋转、平移和缩放都可以用手指完成。")
                .font(.subheadline)
                .foregroundStyle(HomeTheme.muted)
            stat("在线设备", "\(store.devices.count)")
            stat("正在工作", "\(store.activeCount)")
            stat("房间", "\(RoomID.allCases.count)")
            Spacer()
        }
        .padding(18)
    }

    private func stat(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(HomeTheme.muted)
            Spacer()
            Text(value).font(.title3.monospacedDigit().weight(.semibold)).foregroundStyle(HomeTheme.text)
        }
        .padding(14)
        .background(HomeTheme.panelRaised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

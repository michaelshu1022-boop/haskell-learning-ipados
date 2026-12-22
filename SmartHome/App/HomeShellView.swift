import SwiftUI
import UIKit

struct HomeShellView: View {
    @Environment(HomeStore.self) private var store
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var deviceListPresented = false
    @State private var phoneLayout = UIDevice.current.userInterfaceIdiom == .phone
    @State private var viewportHeight: CGFloat = 800

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                HomeTheme.canvas.ignoresSafeArea()
                VStack(spacing: 0) {
                    if phoneLayout {
                        phoneTopBar
                    } else {
                        padTopBar
                    }
                    HStack(spacing: 0) {
                        if !phoneLayout {
                            RoomSidebarView()
                                .frame(width: proxy.size.width > 1180 ? 248 : 220)
                        }
                        ZStack(alignment: .bottom) {
                            HomeSceneView(store: store)
                            if !(phoneLayout && viewportHeight < 520) {
                                gestureHint(phoneLayout: phoneLayout)
                            }
                        }
                        if !phoneLayout {
                            DeviceInspectorView()
                                .frame(width: proxy.size.width > 1180 ? 312 : 280)
                        }
                    }
                    if phoneLayout {
                        phoneDock
                    }
                }
            }
            .onAppear {
                phoneLayout = usesPhoneLayout(width: proxy.size.width)
                viewportHeight = proxy.size.height
            }
            .onChange(of: proxy.size) { _, size in
                phoneLayout = usesPhoneLayout(width: size.width)
                viewportHeight = size.height
            }
        }
        .sheet(isPresented: inspectorSheetBinding) {
            DeviceInspectorView()
                .presentationDetents([.fraction(0.42), .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(HomeTheme.panel)
                .presentationBackgroundInteraction(.enabled(upThrough: .fraction(0.42)))
        }
        .sheet(isPresented: $deviceListPresented) {
            NavigationStack {
                RoomSidebarView()
                    .navigationTitle("设备")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("完成") { deviceListPresented = false }
                        }
                    }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(HomeTheme.panel)
        }
        .onChange(of: store.selectedDeviceID) { _, id in
            if id != nil {
                deviceListPresented = false
            }
        }
    }

    private func usesPhoneLayout(width: CGFloat) -> Bool {
        UIDevice.current.userInterfaceIdiom == .phone || horizontalSizeClass == .compact || width < 760
    }

    private var inspectorSheetBinding: Binding<Bool> {
        Binding(
            get: {
                phoneLayout && store.inspectorPresented && store.selectedDeviceID != nil
            },
            set: { presented in
                store.inspectorPresented = presented
            }
        )
    }

    private var phoneTopBar: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text("栖居")
                    .font(.system(size: 20, weight: .semibold, design: .serif))
                    .foregroundStyle(HomeTheme.text)
                Text("\(store.activeCount) 台工作中")
                    .font(.caption2)
                    .foregroundStyle(HomeTheme.muted)
            }
            Spacer(minLength: 8)
            Menu {
                ForEach(HomeScenePreset.allCases) { preset in
                    Button {
                        store.applyScene(preset)
                    } label: {
                        Label(preset.title, systemImage: preset.symbol)
                    }
                }
            } label: {
                phoneChip(store.activeScene?.title ?? "场景", symbol: "sparkles")
            }
            Menu {
                ForEach([CameraPreset.overhead, .isometric, .living, .bedroom]) { preset in
                    Button(preset.title) { store.requestCamera(preset) }
                }
            } label: {
                phoneChip(store.cameraPreset == .custom ? "视角" : store.cameraPreset.title, symbol: "rotate.3d")
            }
            Button {
                deviceListPresented = true
            } label: {
                Image(systemName: "list.bullet")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(HomeTheme.text)
                    .frame(width: 36, height: 36)
                    .background(HomeTheme.panelRaised, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("设备列表")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, viewportHeight < 520 ? 4 : 8)
        .background(HomeTheme.panel)
        .overlay(alignment: .bottom) { HomeTheme.line.frame(height: 1) }
    }

    private var padTopBar: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("栖居")
                    .font(.system(size: 22, weight: .semibold, design: .serif))
                    .foregroundStyle(HomeTheme.text)
                Text("样板间 · 3D 控制")
                    .font(.caption)
                    .foregroundStyle(HomeTheme.muted)
            }
            Spacer()
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(HomeScenePreset.allCases) { preset in
                        Button {
                            store.applyScene(preset)
                        } label: {
                            Label(preset.title, systemImage: preset.symbol)
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(store.activeScene == preset ? HomeTheme.gold.opacity(0.22) : HomeTheme.panelRaised)
                                .foregroundStyle(store.activeScene == preset ? HomeTheme.gold : HomeTheme.text)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .hoverEffect(.highlight)
                    }
                    ForEach([CameraPreset.overhead, .isometric, .living, .bedroom]) { preset in
                        Button(preset.title) {
                            store.requestCamera(preset)
                        }
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(store.cameraPreset == preset ? HomeTheme.mint.opacity(0.22) : HomeTheme.panelRaised)
                        .foregroundStyle(store.cameraPreset == preset ? HomeTheme.mint : HomeTheme.text)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(HomeTheme.panel)
        .overlay(alignment: .bottom) { HomeTheme.line.frame(height: 1) }
    }

    private func gestureHint(phoneLayout: Bool) -> some View {
        Text(phoneLayout ? "单指旋转 · 双指平移 · 捏合缩放 · 点选设备" : "单指旋转 · 双指平移 · 捏合缩放 · 点选设备 · 双击复位")
            .font(.caption2)
            .foregroundStyle(HomeTheme.muted)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(.ultraThinMaterial, in: Capsule())
            .padding(.bottom, phoneLayout ? 8 : 12)
            .allowsHitTesting(false)
    }

    private var phoneDock: some View {
        VStack(spacing: 8) {
            if let device = store.selectedDevice {
                HStack(spacing: 10) {
                    Image(systemName: device.kind.symbol)
                        .foregroundStyle(device.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(device.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(HomeTheme.text)
                            .lineLimit(1)
                        Text(device.statusText)
                            .font(.caption)
                            .foregroundStyle(HomeTheme.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    Button(quickActionTitle(device)) {
                        if device.kind == .refrigerator {
                            store.inspectorPresented = true
                        } else {
                            store.togglePower(device.id)
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(HomeTheme.gold, in: Capsule())
                    .foregroundStyle(.black)
                    .buttonStyle(.plain)
                    Button("控制") {
                        store.inspectorPresented = true
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(HomeTheme.panelRaised, in: Capsule())
                    .foregroundStyle(HomeTheme.text)
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(HomeTheme.panelRaised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal, 12)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Button("全部") {
                        store.selectedRoom = nil
                        deviceListPresented = true
                    }
                    .chip(selected: store.selectedRoom == nil)
                    ForEach(RoomID.allCases) { room in
                        Button(room.title) {
                            store.selectedRoom = room
                            deviceListPresented = true
                        }
                        .chip(selected: store.selectedRoom == room)
                    }
                }
                .padding(.horizontal, 12)
            }
        }
        .padding(.top, viewportHeight < 520 ? 4 : 8)
        .padding(.bottom, viewportHeight < 520 ? 4 : 8)
        .background(HomeTheme.panel)
    }

    private func quickActionTitle(_ device: SmartDevice) -> String {
        switch device.kind {
        case .curtain: return device.curtainOpen > 0.5 ? "合上" : "拉开"
        case .doorLock: return device.locked ? "开锁" : "上锁"
        case .refrigerator: return "查看"
        default: return device.isOn ? "关闭" : "打开"
        }
    }

    private func phoneChip(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(HomeTheme.panelRaised, in: Capsule())
            .foregroundStyle(HomeTheme.text)
    }
}

private extension View {
    func chip(selected: Bool) -> some View {
        font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(selected ? HomeTheme.gold.opacity(0.22) : HomeTheme.panelRaised)
            .foregroundStyle(selected ? HomeTheme.gold : HomeTheme.text)
            .clipShape(Capsule())
    }
}

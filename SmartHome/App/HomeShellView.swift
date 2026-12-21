import SwiftUI

struct HomeShellView: View {
    @Environment(HomeStore.self) private var store
    @State private var compact = false

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                HomeTheme.canvas.ignoresSafeArea()
                VStack(spacing: 0) {
                    topBar
                    HStack(spacing: 0) {
                        if !compact {
                            RoomSidebarView()
                                .frame(width: 228)
                        }
                        ZStack(alignment: .bottom) {
                            HomeSceneView(store: store)
                            gestureHint
                        }
                        if !compact, store.inspectorPresented {
                            DeviceInspectorView()
                                .frame(width: 292)
                        }
                    }
                    if compact {
                        compactDock
                    }
                }
            }
            .onAppear { compact = proxy.size.width < proxy.size.height }
            .onChange(of: proxy.size) { _, size in
                compact = size.width < size.height
            }
        }
        .sheet(isPresented: compactInspectorBinding) {
            DeviceInspectorView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private var compactInspectorBinding: Binding<Bool> {
        Binding(
            get: { compact && store.selectedDeviceID != nil && store.inspectorPresented },
            set: { presented in
                if !presented { store.select(nil) }
            }
        )
    }

    private var topBar: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("栖居")
                    .font(.system(size: 22, weight: .semibold, design: .serif))
                    .foregroundStyle(HomeTheme.text)
                Text("样板间 · 3D 俯视控制")
                    .font(.caption)
                    .foregroundStyle(HomeTheme.muted)
            }
            Spacer()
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
            }
            HStack(spacing: 8) {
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
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(HomeTheme.panel)
        .overlay(alignment: .bottom) { HomeTheme.line.frame(height: 1) }
    }

    private var gestureHint: some View {
        Text("单指旋转 · 双指平移 · 捏合缩放 · 点选设备 · 双击复位")
            .font(.caption)
            .foregroundStyle(HomeTheme.muted)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: Capsule())
            .padding(.bottom, 18)
            .padding(.trailing, 8)
            .allowsHitTesting(false)
    }

    private var compactDock: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button("全部") { store.selectedRoom = nil }
                    .chip(selected: store.selectedRoom == nil)
                ForEach(RoomID.allCases) { room in
                    Button(room.title) { store.selectedRoom = room }
                        .chip(selected: store.selectedRoom == room)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(HomeTheme.panel)
    }
}

private extension View {
    func chip(selected: Bool) -> some View {
        font(.subheadline.weight(.medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(selected ? HomeTheme.gold.opacity(0.22) : HomeTheme.panelRaised)
            .foregroundStyle(selected ? HomeTheme.gold : HomeTheme.text)
            .clipShape(Capsule())
    }
}

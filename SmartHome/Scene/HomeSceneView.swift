import SwiftUI
import SceneKit
import UIKit

struct HomeSceneView: UIViewRepresentable {
    @Bindable var store: HomeStore

    func makeCoordinator() -> Coordinator {
        Coordinator(store: store)
    }

    func makeUIView(context: Context) -> SCNView {
        let sceneView = context.coordinator.controller.view
        sceneView.backgroundColor = UIColor(red: 0.05, green: 0.07, blue: 0.09, alpha: 1)
        context.coordinator.controller.onSelect = { [weak store] id in
            DispatchQueue.main.async {
                let phone = UIDevice.current.userInterfaceIdiom == .phone
                store?.select(id, presentInspector: !phone)
            }
        }
        context.coordinator.controller.onUserOrbit = { [weak store] in
            DispatchQueue.main.async {
                store?.cameraPreset = .custom
            }
        }
        context.coordinator.sync(from: store, forceCamera: true)
        return sceneView
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        context.coordinator.store = store
        context.coordinator.sync(from: store, forceCamera: false)
        context.coordinator.controller.relayout()
    }

    final class Coordinator {
        let controller = HomeSceneController()
        var store: HomeStore
        private var lastCameraCommand: UUID?
        private var lastDevices: [SmartDevice] = []
        private var lastSelected: String?

        init(store: HomeStore) {
            self.store = store
        }

        func sync(from store: HomeStore, forceCamera: Bool) {
            if store.devices != lastDevices || store.selectedDeviceID != lastSelected {
                controller.apply(devices: store.devices, selectedID: store.selectedDeviceID)
                lastDevices = store.devices
                lastSelected = store.selectedDeviceID
            }
            if forceCamera || lastCameraCommand != store.cameraCommandID {
                let preset = store.cameraPreset == .custom ? CameraPreset.isometric : store.cameraPreset
                controller.applyCameraPreset(preset, animated: !forceCamera)
                lastCameraCommand = store.cameraCommandID
            }
        }
    }
}

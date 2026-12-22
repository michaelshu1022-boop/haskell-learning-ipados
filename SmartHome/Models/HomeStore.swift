import Foundation
import SwiftUI
import UIKit

@Observable
final class HomeStore {
    var devices: [SmartDevice] = HomeCatalog.devices
    var selectedDeviceID: String?
    var selectedRoom: RoomID?
    var activeScene: HomeScenePreset?
    var cameraPreset: CameraPreset = .isometric
    var cameraCommandID = UUID()
    var inspectorPresented = true

    var selectedDevice: SmartDevice? {
        devices.first { $0.id == selectedDeviceID }
    }

    var visibleDevices: [SmartDevice] {
        guard let selectedRoom else { return devices }
        return devices.filter { $0.room == selectedRoom }
    }

    var activeCount: Int { devices.filter(\.isActive).count }

    func device(id: String) -> SmartDevice? {
        devices.first { $0.id == id }
    }

    func select(_ id: String?, presentInspector: Bool = true) {
        selectedDeviceID = id
        if id != nil {
            inspectorPresented = presentInspector
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } else {
            inspectorPresented = false
        }
    }

    func update(_ id: String, mutate: (inout SmartDevice) -> Void) {
        guard let index = devices.firstIndex(where: { $0.id == id }) else { return }
        mutate(&devices[index])
        activeScene = nil
    }

    func togglePower(_ id: String) {
        update(id) { device in
            switch device.kind {
            case .curtain:
                device.curtainOpen = device.curtainOpen > 0.5 ? 0 : 1
                device.isOn = device.curtainOpen > 0.5
            case .doorLock:
                device.locked.toggle()
                device.isOn = !device.locked
            case .refrigerator:
                break
            default:
                device.isOn.toggle()
                if device.kind == .light || device.kind == .floorLamp, device.isOn, device.brightness < 0.15 {
                    device.brightness = 0.7
                }
            }
        }
    }

    func requestCamera(_ preset: CameraPreset) {
        cameraPreset = preset
        cameraCommandID = UUID()
    }

    func applyScene(_ preset: HomeScenePreset) {
        activeScene = preset
        switch preset {
        case .arrive:
            setPower(["living-main-light", "living-floor-lamp", "kitchen-light", "study-light", "entry-camera"], on: true)
            setPower(["living-tv", "living-speaker", "living-vacuum", "kitchen-hood"], on: false)
            setCurtain("living-curtain", 1)
            setCurtain("bedroom-curtain", 0.6)
            setAC("living-ac", on: true, temp: 24, mode: "制冷")
            setLock(false)
        case .leave:
            for device in devices where device.kind != .refrigerator && device.kind != .camera && device.kind != .doorLock {
                if device.kind == .curtain {
                    setCurtain(device.id, 0)
                } else {
                    setPower([device.id], on: false)
                }
            }
            setPower(["entry-camera", "living-vacuum"], on: true)
            setLock(true)
        case .sleep:
            setPower(["living-main-light", "living-floor-lamp", "kitchen-light", "study-light", "bath-light", "living-tv", "living-speaker", "living-vacuum", "kitchen-hood"], on: false)
            setPower(["bedroom-light"], on: true)
            setBrightness("bedroom-light", 0.22)
            setCurtain("living-curtain", 0)
            setCurtain("bedroom-curtain", 0)
            setAC("living-ac", on: false, temp: 24, mode: "制冷")
            setAC("bedroom-ac", on: true, temp: 26, mode: "睡眠")
            setLock(true)
        case .cinema:
            setPower(["living-main-light", "kitchen-light", "study-light"], on: false)
            setPower(["living-floor-lamp", "living-tv", "living-speaker"], on: true)
            setBrightness("living-floor-lamp", 0.18)
            setVolume("living-tv", 0.42)
            setVolume("living-speaker", 0.5)
            setCurtain("living-curtain", 0)
            setAC("living-ac", on: true, temp: 23, mode: "制冷")
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private func setPower(_ ids: [String], on: Bool) {
        for id in ids {
            updateKeepingScene(id) { $0.isOn = on }
        }
    }

    private func setBrightness(_ id: String, _ value: Double) {
        updateKeepingScene(id) {
            $0.brightness = value
            $0.isOn = value > 0.02
        }
    }

    private func setCurtain(_ id: String, _ value: Double) {
        updateKeepingScene(id) {
            $0.curtainOpen = value
            $0.isOn = value > 0.2
        }
    }

    private func setVolume(_ id: String, _ value: Double) {
        updateKeepingScene(id) { $0.volume = value }
    }

    private func setAC(_ id: String, on: Bool, temp: Double, mode: String) {
        updateKeepingScene(id) {
            $0.isOn = on
            $0.temperature = temp
            $0.modeLabel = mode
        }
    }

    private func setLock(_ locked: Bool) {
        updateKeepingScene("entry-lock") {
            $0.locked = locked
            $0.isOn = !locked
        }
    }

    private func updateKeepingScene(_ id: String, mutate: (inout SmartDevice) -> Void) {
        guard let index = devices.firstIndex(where: { $0.id == id }) else { return }
        mutate(&devices[index])
    }
}

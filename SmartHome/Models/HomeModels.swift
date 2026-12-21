import Foundation
import SwiftUI
import UIKit

enum RoomID: String, CaseIterable, Identifiable, Codable {
    case living, kitchen, bedroom, study, bath, entry

    var id: String { rawValue }

    var title: String {
        switch self {
        case .living: return "客厅"
        case .kitchen: return "厨房"
        case .bedroom: return "主卧"
        case .study: return "书房"
        case .bath: return "卫浴"
        case .entry: return "玄关"
        }
    }

    var symbol: String {
        switch self {
        case .living: return "sofa.fill"
        case .kitchen: return "fork.knife"
        case .bedroom: return "bed.double.fill"
        case .study: return "book.fill"
        case .bath: return "shower.fill"
        case .entry: return "door.left.hand.closed"
        }
    }
}

enum DeviceKind: String, Codable {
    case light, floorLamp, airConditioner, television, curtain
    case speaker, rangeHood, refrigerator, waterHeater
    case purifier, doorLock, camera, vacuum

    var title: String {
        switch self {
        case .light: return "灯光"
        case .floorLamp: return "落地灯"
        case .airConditioner: return "空调"
        case .television: return "电视"
        case .curtain: return "窗帘"
        case .speaker: return "音箱"
        case .rangeHood: return "油烟机"
        case .refrigerator: return "冰箱"
        case .waterHeater: return "热水器"
        case .purifier: return "净化器"
        case .doorLock: return "门锁"
        case .camera: return "摄像头"
        case .vacuum: return "扫地机"
        }
    }

    var symbol: String {
        switch self {
        case .light: return "lightbulb.fill"
        case .floorLamp: return "lamp.floor.fill"
        case .airConditioner: return "air.conditioner.horizontal.fill"
        case .television: return "tv.fill"
        case .curtain: return "curtains.closed"
        case .speaker: return "hifispeaker.fill"
        case .rangeHood: return "fan.fill"
        case .refrigerator: return "refrigerator.fill"
        case .waterHeater: return "drop.fill"
        case .purifier: return "aqi.medium"
        case .doorLock: return "lock.fill"
        case .camera: return "web.camera.fill"
        case .vacuum: return "dryer.fill"
        }
    }
}

enum HomeScenePreset: String, CaseIterable, Identifiable {
    case arrive, leave, sleep, cinema

    var id: String { rawValue }

    var title: String {
        switch self {
        case .arrive: return "回家"
        case .leave: return "离家"
        case .sleep: return "睡眠"
        case .cinema: return "影院"
        }
    }

    var symbol: String {
        switch self {
        case .arrive: return "house.fill"
        case .leave: return "figure.walk"
        case .sleep: return "moon.stars.fill"
        case .cinema: return "film.fill"
        }
    }
}

enum CameraPreset: String, CaseIterable, Identifiable {
    case overhead, isometric, living, bedroom, custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overhead: return "俯视"
        case .isometric: return "斜视"
        case .living: return "客厅"
        case .bedroom: return "主卧"
        case .custom: return "自由"
        }
    }
}

struct SmartDevice: Identifiable, Equatable {
    var id: String
    var name: String
    var room: RoomID
    var kind: DeviceKind
    var isOn: Bool
    var brightness: Double
    var temperature: Double
    var curtainOpen: Double
    var volume: Double
    var locked: Bool
    var modeLabel: String

    var statusText: String {
        switch kind {
        case .light, .floorLamp:
            return isOn ? "已开启 · \(Int(brightness * 100))%" : "已关闭"
        case .airConditioner:
            return isOn ? "\(Int(temperature))°C · \(modeLabel)" : "已关闭"
        case .television:
            return isOn ? "播放中 · 音量 \(Int(volume * 100))" : "已关闭"
        case .curtain:
            return curtainOpen > 0.85 ? "已拉开" : (curtainOpen < 0.15 ? "已合上" : "半开 \(Int(curtainOpen * 100))%")
        case .speaker:
            return isOn ? "播放中 · 音量 \(Int(volume * 100))" : "已关闭"
        case .rangeHood, .purifier, .camera, .vacuum:
            return isOn ? "运行中" : "待机"
        case .refrigerator:
            return "冷藏 \(Int(temperature))°C"
        case .waterHeater:
            return isOn ? "加热中 · \(Int(temperature))°C" : "保温 \(Int(temperature))°C"
        case .doorLock:
            return locked ? "已上锁" : "已开锁"
        }
    }

    var accent: Color {
        isActive ? Color(red: 0.95, green: 0.74, blue: 0.32) : Color.white.opacity(0.45)
    }

    var isActive: Bool {
        switch kind {
        case .curtain: return curtainOpen > 0.2
        case .doorLock: return !locked
        case .refrigerator: return true
        default: return isOn
        }
    }
}

enum HomeCatalog {
    static let devices: [SmartDevice] = [
        SmartDevice(id: "living-main-light", name: "客厅主灯", room: .living, kind: .light, isOn: true, brightness: 0.82, temperature: 0, curtainOpen: 0, volume: 0, locked: false, modeLabel: ""),
        SmartDevice(id: "living-floor-lamp", name: "阅读落地灯", room: .living, kind: .floorLamp, isOn: true, brightness: 0.55, temperature: 0, curtainOpen: 0, volume: 0, locked: false, modeLabel: ""),
        SmartDevice(id: "living-ac", name: "客厅空调", room: .living, kind: .airConditioner, isOn: true, brightness: 0, temperature: 24, curtainOpen: 0, volume: 0, locked: false, modeLabel: "制冷"),
        SmartDevice(id: "living-tv", name: "客厅电视", room: .living, kind: .television, isOn: false, brightness: 0, temperature: 0, curtainOpen: 0, volume: 0.36, locked: false, modeLabel: ""),
        SmartDevice(id: "living-curtain", name: "客厅落地帘", room: .living, kind: .curtain, isOn: true, brightness: 0, temperature: 0, curtainOpen: 0.72, volume: 0, locked: false, modeLabel: ""),
        SmartDevice(id: "living-speaker", name: "客厅音箱", room: .living, kind: .speaker, isOn: false, brightness: 0, temperature: 0, curtainOpen: 0, volume: 0.28, locked: false, modeLabel: ""),
        SmartDevice(id: "kitchen-light", name: "厨房主灯", room: .kitchen, kind: .light, isOn: true, brightness: 0.58, temperature: 0, curtainOpen: 0, volume: 0, locked: false, modeLabel: ""),
        SmartDevice(id: "kitchen-hood", name: "厨房油烟机", room: .kitchen, kind: .rangeHood, isOn: false, brightness: 0, temperature: 0, curtainOpen: 0, volume: 0, locked: false, modeLabel: ""),
        SmartDevice(id: "kitchen-fridge", name: "对开门冰箱", room: .kitchen, kind: .refrigerator, isOn: true, brightness: 0, temperature: 4, curtainOpen: 0, volume: 0, locked: false, modeLabel: ""),
        SmartDevice(id: "bedroom-light", name: "主卧主灯", room: .bedroom, kind: .light, isOn: false, brightness: 0.4, temperature: 0, curtainOpen: 0, volume: 0, locked: false, modeLabel: ""),
        SmartDevice(id: "bedroom-ac", name: "主卧空调", room: .bedroom, kind: .airConditioner, isOn: false, brightness: 0, temperature: 26, curtainOpen: 0, volume: 0, locked: false, modeLabel: "睡眠"),
        SmartDevice(id: "bedroom-curtain", name: "主卧窗帘", room: .bedroom, kind: .curtain, isOn: false, brightness: 0, temperature: 0, curtainOpen: 0.18, volume: 0, locked: false, modeLabel: ""),
        SmartDevice(id: "study-light", name: "书房台灯", room: .study, kind: .light, isOn: true, brightness: 0.7, temperature: 0, curtainOpen: 0, volume: 0, locked: false, modeLabel: ""),
        SmartDevice(id: "study-purifier", name: "书房净化器", room: .study, kind: .purifier, isOn: true, brightness: 0, temperature: 0, curtainOpen: 0, volume: 0, locked: false, modeLabel: ""),
        SmartDevice(id: "bath-light", name: "卫浴灯", room: .bath, kind: .light, isOn: false, brightness: 0.8, temperature: 0, curtainOpen: 0, volume: 0, locked: false, modeLabel: ""),
        SmartDevice(id: "bath-heater", name: "电热水器", room: .bath, kind: .waterHeater, isOn: true, brightness: 0, temperature: 48, curtainOpen: 0, volume: 0, locked: false, modeLabel: ""),
        SmartDevice(id: "entry-lock", name: "入户门锁", room: .entry, kind: .doorLock, isOn: false, brightness: 0, temperature: 0, curtainOpen: 0, volume: 0, locked: true, modeLabel: ""),
        SmartDevice(id: "entry-camera", name: "门口摄像头", room: .entry, kind: .camera, isOn: true, brightness: 0, temperature: 0, curtainOpen: 0, volume: 0, locked: false, modeLabel: ""),
        SmartDevice(id: "living-vacuum", name: "扫地机器人", room: .living, kind: .vacuum, isOn: false, brightness: 0, temperature: 0, curtainOpen: 0, volume: 0, locked: false, modeLabel: "")
    ]
}

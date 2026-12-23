//
//  Models.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只放数据模型和全局常量。
//  2. 不要在这里写界面 View。
//  3. 不要在这里写蓝牙扫描逻辑。
//  4. 修改后先 Command + B 检查编译。
//

import SwiftUI
import Foundation
import IOBluetooth


// ======== newADD start======
/// 表示一个蓝牙设备当前状态的数据结构。
struct BluetoothDeviceState: Identifiable, Equatable {
    let id: String
    let name: String
    let address: String
    let isConnected: Bool

    var kind: BluetoothDeviceKind? = nil

    var symbolName: String { DeviceIcon.symbol(for: name, kind: kind) }

    var displayAddress: String {
        if address.hasPrefix("gamecontroller:") {
            return "GameController 在线"
        }

        return address
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 表示一次蓝牙连接状态变化事件。
struct BluetoothDeviceEvent: Identifiable, Equatable {
    let id = UUID()
    let deviceName: String
    let displayAddress: String
    let isConnected: Bool
    let timestamp: Date
    var globalPreview = false

    var kind: BluetoothDeviceKind? = nil

    var symbolName: String { DeviceIcon.symbol(for: deviceName, kind: kind) }

    var defaultStateText: String {
        isConnected ? "已连接" : "已断开"
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 统一管理弹窗素材尺寸、缩放因子、中心偏移、标语字号与弹窗尺寸。
struct ToastLayout {
    static let panelInset: CGFloat = 14
    static let defaultMediaWidth: Double = 132
    static let defaultMediaHeight: Double = 104
    static let defaultMediaScale: Double = 1.0
    static let defaultMediaOffset: Double = 0

    static let minMediaWidth: Double = 56
    static let maxMediaWidth: Double = 220

    static let minMediaHeight: Double = 56
    static let maxMediaHeight: Double = 180

    static let minMediaScale: Double = 0.2
    static let maxMediaScale: Double = 2.5

    static let minMediaOffset: Double = -200
    static let maxMediaOffset: Double = 200

    static let defaultSloganFontSize: Double = 17
    static let minSloganFontSize: Double = 10
    static let maxSloganFontSize: Double = 32

    static let textWidth: CGFloat = 188

    static func mediaWidth(from rawValue: Double) -> CGFloat {
        let value = rawValue == 0 ? defaultMediaWidth : rawValue
        return CGFloat(max(minMediaWidth, min(value, maxMediaWidth)))
    }

    static func mediaHeight(from rawValue: Double) -> CGFloat {
        let value = rawValue == 0 ? defaultMediaHeight : rawValue
        return CGFloat(max(minMediaHeight, min(value, maxMediaHeight)))
    }

    static func mediaScale(from rawValue: Double) -> CGFloat {
        let value = rawValue == 0 ? defaultMediaScale : rawValue
        return CGFloat(max(minMediaScale, min(value, maxMediaScale)))
    }

    // 旧版按原图尺寸缩放。尽量保留手调后的显示大小，已缩到下限仍溢出的素材改为适配。
    static func convertedMediaScale(_ scale: Double, path: String, width: Double, height: Double) -> Double {
        guard scale > 0, scale != defaultMediaScale, !path.isEmpty,
              let size = NSImage(contentsOfFile: path)?.size, size.width > 0, size.height > 0 else {
            return mediaScale(from: scale)
        }
        let fit = min(mediaWidth(from: width) / size.width, mediaHeight(from: height) / size.height)
        let relative = scale / fit
        return mediaScale(from: scale <= minMediaScale ? min(1, relative) : relative)
    }

    static func migrateMediaScales(in defaults: UserDefaults) {
        let key = "didMigrateCanvasScale"
        guard !defaults.bool(forKey: key) else { return }
        for prefix in ["toastConnectMedia", "toastDisconnectMedia"] {
            guard let path = defaults.string(forKey: prefix + "Path"), !path.isEmpty else { continue }
            let scale = convertedMediaScale(defaults.double(forKey: prefix + "Scale"), path: path,
                                            width: defaults.double(forKey: prefix + "Width"),
                                            height: defaults.double(forKey: prefix + "Height"))
            defaults.set(scale, forKey: prefix + "Scale")
        }
        defaults.set(true, forKey: key)
    }

    static func mediaOffset(from rawValue: Double) -> CGFloat {
        return CGFloat(max(minMediaOffset, min(rawValue, maxMediaOffset)))
    }

    static func sloganFontSize(from rawValue: Double) -> CGFloat {
        let value = rawValue == 0 ? defaultSloganFontSize : rawValue
        return CGFloat(max(minSloganFontSize, min(value, maxSloganFontSize)))
    }

    static func toastWidth(from rawMediaWidth: Double) -> CGFloat {
        let mediaWidth = mediaWidth(from: rawMediaWidth)
        return min(460, max(292, 8 + mediaWidth + 10 + textWidth + 10))
    }

    static func toastHeight(from rawMediaHeight: Double, fontSize: Double = 17, showAddress: Bool = false) -> CGFloat {
        let mediaHeight = mediaHeight(from: rawMediaHeight)
        let textHeight = sloganFontSize(from: fontSize) * (showAddress ? 3.1 : 2.32) + 20
        return ceil(max(82, mediaHeight + 16, textHeight))
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 右上角弹窗的主题默认值。
struct BluetoothThemeDefaults {
    static let connectedColorHex = "#22C55E"
    static let disconnectedColorHex = "#EF4444"

    static let connectedSlogan = "已连接"
    static let disconnectedSlogan = "已断开"

    static let connectedFontName = ""
    static let disconnectedFontName = ""

    static let connectedFontSize = ToastLayout.defaultSloganFontSize
    static let disconnectedFontSize = ToastLayout.defaultSloganFontSize
}
// =========== newADD end ========

/// 系统分类决定设备种类，名称仅用于细分图标或补充未上报类别的设备。
enum BluetoothDeviceKind: String, Codable, Equatable {
    case headphones, speaker, keyboard, pointing, controller, microphone, car

    nonisolated static func from(classOfDevice code: UInt32) -> Self? {
        // Class of Device 的主类在 8...12 位，子类在 2...7 位。
        let major = Int((code >> 8) & 0x1f)
        let minor = Int((code >> 2) & 0x3f)
        switch major {
        case kBluetoothDeviceClassMajorAudio:
            switch minor {
            case kBluetoothDeviceClassMinorAudioHeadphones, kBluetoothDeviceClassMinorAudioHeadset: return .headphones
            case kBluetoothDeviceClassMinorAudioLoudspeaker, kBluetoothDeviceClassMinorAudioHiFi: return .speaker
            case kBluetoothDeviceClassMinorAudioMicrophone: return .microphone
            case kBluetoothDeviceClassMinorAudioCar: return .car
            default: return nil
            }
        case kBluetoothDeviceClassMajorPeripheral:
            switch minor & 0x30 {
            case kBluetoothDeviceClassMinorPeripheral1Keyboard: return .keyboard
            case kBluetoothDeviceClassMinorPeripheral1Pointing: return .pointing
            default: break
            }
            switch minor & 0x0f {
            case kBluetoothDeviceClassMinorPeripheral2Gamepad, kBluetoothDeviceClassMinorPeripheral2Joystick: return .controller
            default: return nil
            }
        default: return nil
        }
    }

    nonisolated static func from(profiler type: String?) -> Self? {
        switch type?.lowercased() {
        case "headphones", "headset", "earbuds": return .headphones
        case "loudspeaker", "speaker": return .speaker
        case "keyboard": return .keyboard
        case "mouse", "pointing device", "trackpad": return .pointing
        case "gamepad", "joystick", "game controller": return .controller
        case "microphone": return .microphone
        case "car audio": return .car
        default: return nil
        }
    }
}

enum DeviceIcon {
    static func symbol(for name: String, kind: BluetoothDeviceKind? = nil) -> String {
        let lower = name.lowercased()
        func matches(_ fragments: String...) -> Bool { fragments.contains(where: lower.contains) }
        if kind == .headphones || kind == nil {
            if matches("airpods max") { return "airpodsmax" }
            if matches("airpods pro") { return "airpodspro" }
            if matches("airpods") { return "airpods" }
            if matches("freeclip", "free clip", "buds", "earpod", "wf-", "耳夹", "耳塞") { return "earbuds" }
        }
        if kind == .pointing || kind == nil {
            if matches("magic mouse") { return "magicmouse" }
            if matches("trackpad", "触控板") { return "rectangle.and.hand.point.up.left" }
        }
        switch kind {
        case .headphones: return "headphones"
        case .speaker: return "hifispeaker"
        case .keyboard: return "keyboard"
        case .pointing: return "computermouse"
        case .controller: return "gamecontroller"
        case .microphone: return "mic"
        case .car: return "car"
        case nil: break
        }
        if matches("keyboard", "键盘", "keychron", "mx keys", "bt kb", "ek810") { return "keyboard" }
        if matches("mouse", "鼠标", "mx master", "mx anywhere", "sc580se") { return "computermouse" }
        if matches("controller", "手柄", "gamepad", "xbox", "dualsense") { return "gamecontroller" }
        if matches("speaker", "音箱", "音响", "soundlink", "homepod") { return "hifispeaker" }
        if matches("headset", "headphone", "耳机", "beats", "wh-", "bose", "qcy h3", "qcy-h3") { return "headphones" }
        if matches("iphone") { return "iphone" }
        if matches("ipad") { return "ipad" }
        if matches("watch") { return "applewatch" }
        return "dot.radiowaves.left.and.right"
    }
}

enum ToastCorner: String, CaseIterable {
    case topRight = "右上角", topLeft = "左上角", bottomRight = "右下角", bottomLeft = "左下角"

    func origin(in frame: CGRect, size: CGSize, margin: CGFloat = 14) -> CGPoint {
        let x = self == .topLeft || self == .bottomLeft ? frame.minX + margin : frame.maxX - size.width - margin
        let y = self == .bottomLeft || self == .bottomRight ? frame.minY + margin : frame.maxY - size.height - margin
        return CGPoint(x: x, y: y)
    }

    static func duration(_ seconds: Double) -> Double {
        seconds.isFinite && seconds > 0 ? min(15, max(1, seconds)) : 2.4
    }
}

struct ToastStyle: Codable, Equatable {
    var slogan: String
    var color: String
    var font: String = ""
    var fontSize = ToastLayout.defaultSloganFontSize
    var path: String = ""
    var width = ToastLayout.defaultMediaWidth
    var height = ToastLayout.defaultMediaHeight
    var scale = ToastLayout.defaultMediaScale
    var x = 0.0
    var y = 0.0

    var convertedScale: Double {
        ToastLayout.convertedMediaScale(scale, path: path, width: width, height: height)
    }

    static func standard(connected: Bool) -> Self {
        Self(slogan: connected ? BluetoothThemeDefaults.connectedSlogan : BluetoothThemeDefaults.disconnectedSlogan,
             color: connected ? BluetoothThemeDefaults.connectedColorHex : BluetoothThemeDefaults.disconnectedColorHex)
    }

    func copyingAppearance(from other: Self) -> Self {
        var copy = other
        copy.slogan = slogan
        return copy
    }
}

struct ToastTheme: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var connected: ToastStyle
    var disconnected: ToastStyle
    var usesCanvasScale: Bool?

    var paths: Set<String> { Set([connected.path, disconnected.path]).subtracting([""]) }
}

extension BluetoothDeviceEvent {
    static func sample(connected: Bool) -> Self {
        Self(deviceName: "AirPods Pro", displayAddress: "00-11-22-33-44-55",
             isConnected: connected, timestamp: Date(), globalPreview: true)
    }
}

extension ToastTheme {
    /// 即使预设损坏也保留素材，避免在切换样式时误清理仍被引用的文件。
    static func canRemove(path: String, active: Set<String>, library: Data, undo: Data, deviceData: Data = Data()) -> Bool {
        guard !path.isEmpty, !active.contains(path),
              let devices = try? DeviceToastLibrary.read(deviceData), !devices.uses(path) else { return false }
        let decoder = JSONDecoder()
        if !library.isEmpty {
            guard let entries = try? decoder.decode([Self].self, from: library),
                  !entries.contains(where: { $0.paths.contains(path) }) else { return false }
        }
        if !undo.isEmpty {
            guard let saved = try? decoder.decode(Self.self, from: undo),
                  !saved.paths.contains(path) else { return false }
        }
        return true
    }
}

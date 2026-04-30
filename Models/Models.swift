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


// ======== newADD start======
/// 表示一个蓝牙设备当前状态的数据结构。
struct BluetoothDeviceState: Identifiable, Equatable {
    let id: String
    let name: String
    let address: String
    let isConnected: Bool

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

    var symbolName: String {
        isConnected ? "checkmark.circle.fill" : "xmark.circle.fill"
    }

    var defaultStateText: String {
        isConnected ? "已连接" : "已断开"
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 统一管理弹窗素材尺寸、缩放因子、中心偏移、标语字号与弹窗尺寸。
struct ToastLayout {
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

    static func toastHeight(from rawMediaHeight: Double) -> CGFloat {
        let mediaHeight = mediaHeight(from: rawMediaHeight)
        return max(82, mediaHeight + 16)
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

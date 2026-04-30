//
//  Color+Hex.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只放 Color 和十六进制颜色字符串互转逻辑。
//  2. 其他文件可以直接使用 Color(hexString:) 和 toHexString(defaultHex:)。
//  3. 修改后先 Command + B 检查编译。
//

import SwiftUI
import AppKit


// ======== newADD start======
/// Color 和十六进制字符串互转。
extension Color {
    init(hexString: String, fallback: Color = .green) {
        let cleaned = hexString
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")

        guard cleaned.count == 6 else {
            self = fallback
            return
        }

        var value: UInt64 = 0

        guard Scanner(string: cleaned).scanHexInt64(&value) else {
            self = fallback
            return
        }

        let red = Double((value >> 16) & 0xFF) / 255.0
        let green = Double((value >> 8) & 0xFF) / 255.0
        let blue = Double(value & 0xFF) / 255.0

        self = Color(red: red, green: green, blue: blue)
    }

    func toHexString(defaultHex: String) -> String {
        let nsColor = NSColor(self)

        guard let rgbColor = nsColor.usingColorSpace(.sRGB) else {
            return defaultHex
        }

        let red = Int(round(rgbColor.redComponent * 255))
        let green = Int(round(rgbColor.greenComponent * 255))
        let blue = Int(round(rgbColor.blueComponent * 255))

        return String(format: "#%02X%02X%02X", red, green, blue)
    }
}
// =========== newADD end ========

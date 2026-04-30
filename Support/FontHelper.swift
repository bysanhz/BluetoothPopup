//
//  FontHelper.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只放字体相关的辅助函数。
//  2. 其他 SwiftUI View 可以直接调用 customSloganFont(fontName:fontSize:)。
//  3. 修改后先 Command + B 检查编译。
//

import SwiftUI


// ======== newADD start======
/// 根据字体名和字号构造 SwiftUI Font。
///
/// 详细说明：
/// - 如果 fontName 为空，返回系统默认半粗体；
/// - 如果 fontName 不为空，使用 SwiftUI 的 .custom 字体；
/// - fontSize 会经过 ToastLayout.sloganFontSize(from:) 限制在合法范围内。
///
/// Args:
/// - fontName: 字体 PostScript 名称，例如 "PingFangSC-Regular"。
/// - fontSize: 字号原始值。
///
/// Returns:
/// - 可直接用于 SwiftUI Text 的 Font。
func customSloganFont(fontName: String, fontSize: Double) -> Font {
    let trimmedName = fontName.trimmingCharacters(in: .whitespacesAndNewlines)
    let size = ToastLayout.sloganFontSize(from: fontSize)

    if trimmedName.isEmpty {
        return .system(size: size, weight: .semibold)
    }

    return .custom(trimmedName, size: size)
}
// =========== newADD end ========

//
//  CommitTextFields.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只放“按 Enter 才提交”的数字输入框组件。
//  2. CommitDoubleTextField 用于 Double 数值。
//  3. CommitIntTextField 用于 Int 数值。
//  4. 修改后先 Command + B 检查编译。
//

import SwiftUI


// ======== newADD start======
/// 只有按下 Enter 才会把文本框内容提交到 Double 参数。
///
/// 详细说明：
/// - value 是外部真正生效的 Double 数值；
/// - text 是输入框内正在编辑的字符串；
/// - 用户输入时不会立刻修改 value；
/// - 只有按 Enter 触发 onSubmit 后，才会解析 text 并写回 value；
/// - 如果输入非法，会恢复成当前有效值。
///
/// Args:
/// - value: 外部绑定的 Double 数值。
/// - range: 允许的数值范围。
/// - fractionDigits: 显示的小数位数。
/// - width: 输入框宽度。
///
/// Returns:
/// - 一个 SwiftUI 数字输入框 View。
struct CommitDoubleTextField: View {
    @Binding var value: Double

    let range: ClosedRange<Double>
    let fractionDigits: Int
    let width: CGFloat

    @State private var text: String = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField("", text: $text)
            .textFieldStyle(.roundedBorder)
            .font(.caption)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .frame(width: width)
            .focused($isFocused)
            .onAppear {
                syncTextFromValue()
            }
            .onSubmit {
                commitText()
            }
            .onChange(of: value) { _ in
                if !isFocused {
                    syncTextFromValue()
                }
            }
            .onChange(of: isFocused) { focused in
                if focused {
                    syncTextFromValue()
                } else {
                    syncTextFromValue()
                }
            }
    }

    private func commitText() {
        let normalizedText = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")

        guard let rawValue = Double(normalizedText) else {
            syncTextFromValue()
            return
        }

        let clampedValue = max(range.lowerBound, min(rawValue, range.upperBound))
        value = clampedValue
        syncTextFromValue()
    }

    private func syncTextFromValue() {
        let clampedValue = max(range.lowerBound, min(value, range.upperBound))

        if value != clampedValue {
            value = clampedValue
        }

        if fractionDigits <= 0 {
            text = String(Int(round(clampedValue)))
        } else {
            text = String(format: "%.\(fractionDigits)f", clampedValue)
        }
    }
}


/// 只有按下 Enter 才会把文本框内容提交到 Int 参数。
///
/// 详细说明：
/// - value 是外部真正生效的 Int 数值；
/// - text 是输入框内正在编辑的字符串；
/// - 用户输入时不会立刻修改 value；
/// - 只有按 Enter 触发 onSubmit 后，才会解析 text 并写回 value；
/// - 如果输入非法，会恢复成当前有效值。
///
/// Args:
/// - value: 外部绑定的 Int 数值。
/// - range: 允许的整数范围。
/// - width: 输入框宽度。
/// - placeholder: 占位提示文本。
///
/// Returns:
/// - 一个 SwiftUI 整数输入框 View。
struct CommitIntTextField: View {
    @Binding var value: Int

    let range: ClosedRange<Int>
    let width: CGFloat
    let placeholder: String

    @State private var text: String = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(placeholder, text: $text)
            .textFieldStyle(.roundedBorder)
            .font(.body)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .frame(width: width)
            .focused($isFocused)
            .onAppear {
                syncTextFromValue()
            }
            .onSubmit {
                commitText()
            }
            .onChange(of: value) { _ in
                if !isFocused {
                    syncTextFromValue()
                }
            }
            .onChange(of: isFocused) { focused in
                if focused {
                    syncTextFromValue()
                } else {
                    syncTextFromValue()
                }
            }
    }

    private func commitText() {
        let normalizedText = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: "")

        guard let rawValue = Int(normalizedText) else {
            syncTextFromValue()
            return
        }

        let clampedValue = max(range.lowerBound, min(rawValue, range.upperBound))
        value = clampedValue
        syncTextFromValue()
    }

    private func syncTextFromValue() {
        let clampedValue = max(range.lowerBound, min(value, range.upperBound))

        if value != clampedValue {
            value = clampedValue
        }

        text = String(clampedValue)
    }
}
// =========== newADD end ========

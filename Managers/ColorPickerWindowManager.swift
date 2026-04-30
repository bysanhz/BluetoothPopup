//
//  ColorPickerWindowManager.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只负责颜色选择窗口。
//  2. ColorPickerWindowManager.shared.show(...) 用于打开颜色选择窗口。
//  3. ColorPickerPanelView 是颜色选择窗口内容。
//  4. TopLevelColorPickerButton 是菜单设置区里点击打开颜色窗口的按钮。
//  5. 修改后先 Command + B 检查编译。
//

import SwiftUI
import AppKit
import Foundation


// ======== newADD start======
/// 自定义颜色选择窗口管理器。
///
/// 详细说明：
/// - 使用 NSPanel 创建独立颜色选择窗口；
/// - 不直接使用系统 NSColorPanel 的实时写入逻辑；
/// - 用户点击“应用”后才真正写回颜色；
/// - 用户点击“取消”不会改变当前颜色。
final class ColorPickerWindowManager {
    static let shared = ColorPickerWindowManager()

    private var panel: NSPanel?

    private init() {}

    /// 打开颜色选择窗口。
    ///
    /// Args:
    /// - title: 窗口标题。
    /// - initialHex: 当前颜色。
    /// - fallbackHex: 默认颜色。
    /// - onApply: 用户点击“应用”后的回调。
    func show(
        title: String,
        initialHex: String,
        fallbackHex: String,
        onApply: @escaping (String) -> Void
    ) {
        close()

        NSApplication.shared.activate(ignoringOtherApps: true)

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 260),
            styleMask: [.titled, .closable, .utilityWindow],
            backing: .buffered,
            defer: false
        )

        panel.title = title
        panel.isReleasedWhenClosed = false
        panel.level = .modalPanel
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let rootView = ColorPickerPanelView(
            title: title,
            initialHex: initialHex,
            fallbackHex: fallbackHex,
            onCancel: { [weak self] in
                self?.close()
            },
            onApply: { [weak self] selectedHex in
                onApply(selectedHex)
                self?.close()
            }
        )

        panel.contentView = NSHostingView(rootView: rootView)

        self.panel = panel

        panel.center()
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
    }

    /// 关闭颜色选择窗口。
    func close() {
        panel?.orderOut(nil)
        panel = nil
    }
}


/// 自定义颜色选择窗口 View。
///
/// 详细说明：
/// - selectedHex 是窗口内部临时颜色；
/// - 用户拖动 ColorPicker 时，只修改 selectedHex；
/// - 只有点击“应用”时，才通过 onApply 写回外部设置。
struct ColorPickerPanelView: View {
    let title: String
    let initialHex: String
    let fallbackHex: String
    let onCancel: () -> Void
    let onApply: (String) -> Void

    @State private var selectedHex: String

    init(
        title: String,
        initialHex: String,
        fallbackHex: String,
        onCancel: @escaping () -> Void,
        onApply: @escaping (String) -> Void
    ) {
        self.title = title
        self.initialHex = initialHex
        self.fallbackHex = fallbackHex
        self.onCancel = onCancel
        self.onApply = onApply

        let normalizedInitial = ColorPickerPanelView.normalizedHexString(initialHex)
        let normalizedFallback = ColorPickerPanelView.normalizedHexString(fallbackHex)

        self._selectedHex = State(initialValue: normalizedInitial.isEmpty ? normalizedFallback : normalizedInitial)
    }

    private var selectedColorBinding: Binding<Color> {
        Binding<Color>(
            get: {
                Color(hexString: selectedHex, fallback: Color(hexString: fallbackHex))
            },
            set: { newColor in
                selectedHex = newColor.toHexString(defaultHex: fallbackHex)
            }
        )
    }

    private var currentColor: Color {
        Color(hexString: selectedHex, fallback: Color(hexString: fallbackHex))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            headerView

            HStack(spacing: 14) {
                ColorPicker(
                    "选择颜色",
                    selection: selectedColorBinding,
                    supportsOpacity: false
                )
                .font(.body)

                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(currentColor)
                    .frame(width: 54, height: 32)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(.secondary.opacity(0.35), lineWidth: 1)
                    )

                TextField("#RRGGBB", text: $selectedHex)
                    .textFieldStyle(.roundedBorder)
                    .font(.body.monospacedDigit())
                    .frame(width: 110)
                    .onSubmit {
                        normalizeSelectedHexOrFallback()
                    }
            }

            previewView

            Spacer()

            footerView
        }
        .padding(16)
        .frame(width: 440, height: 260)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var headerView: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)

            Text("颜色只会在点击“应用”后写入；点击“取消”不会改变当前设置。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var previewView: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(currentColor)
                .frame(width: 10, height: 10)

            Text("弹窗标题颜色预览")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(currentColor)

            Spacer()

            Text(selectedHex)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(currentColor.opacity(0.08))
        )
    }

    private var footerView: some View {
        HStack {
            Button("取消") {
                onCancel()
            }

            Spacer()

            Button("恢复系统默认") {
                selectedHex = ColorPickerPanelView.normalizedHexString(fallbackHex)
            }

            Button("应用") {
                normalizeSelectedHexOrFallback()
                onApply(selectedHex)
            }
            .keyboardShortcut(.defaultAction)
        }
    }

    /// 如果输入框里的颜色非法，则恢复默认颜色。
    private func normalizeSelectedHexOrFallback() {
        let normalized = ColorPickerPanelView.normalizedHexString(selectedHex)
        let normalizedFallback = ColorPickerPanelView.normalizedHexString(fallbackHex)

        if normalized.isEmpty {
            selectedHex = normalizedFallback
        } else {
            selectedHex = normalized
        }
    }

    /// 标准化 hex 字符串。
    private static func normalizedHexString(_ rawValue: String) -> String {
        let cleaned = rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
            .uppercased()

        guard cleaned.count == 6 else {
            return ""
        }

        guard cleaned.allSatisfy({ character in
            character.isHexDigit
        }) else {
            return ""
        }

        return "#\(cleaned)"
    }
}


/// 自定义置顶颜色选择按钮。
///
/// 详细说明：
/// - 这个按钮显示在连接素材/断开素材设置区；
/// - 点击后打开 ColorPickerWindowManager 管理的独立颜色窗口；
/// - 用户点击颜色窗口里的“应用”后，才调用 onApply。
struct TopLevelColorPickerButton: View {
    let label: String
    @Binding var hexString: String
    let fallbackHex: String
    let title: String
    let onApply: (String) -> Void

    private var currentColor: Color {
        Color(hexString: hexString, fallback: Color(hexString: fallbackHex))
    }

    var body: some View {
        Button {
            ColorPickerWindowManager.shared.show(
                title: title,
                initialHex: hexString,
                fallbackHex: fallbackHex
            ) { newHex in
                onApply(newHex)
            }
        } label: {
            HStack(spacing: 6) {
                Text(label)
                    .font(.caption)

                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(currentColor)
                    .frame(width: 38, height: 18)
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(Color.secondary.opacity(0.35), lineWidth: 1)
                    )
            }
        }
    }
}
// =========== newADD end ========

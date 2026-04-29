//
//  BluetoothPopupApp.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 用 Xcode 打开本项目。
//  2. 确认 TARGETS -> BluetoothPopup -> Info 中已经添加：
//     Privacy - Bluetooth Always Usage Description
//  3. 确认 TARGETS -> BluetoothPopup -> Signing & Capabilities -> App Sandbox -> Hardware 中 Bluetooth 已勾选。
//  4. 点击左上角运行按钮，或者按 Command + R。
//  5. 运行后，在 macOS 顶部菜单栏右侧查看蓝牙图标。
//  6. 菜单中可开启/关闭自动刷新，并设置刷新间隔，单位为 ms。
//  7. 刷新间隔最低 100ms，Stepper 每次加减 100ms。
//  8. 默认高频刷新只使用 IOBluetooth / GameController，避免 system_profiler 导致卡顿。
//  9. 如需补全蓝牙系统信息，可打开“深度扫描”，深度扫描会按设定秒数低频调用 system_profiler。
//  10. 菜单设置区可选择是否播放 GIF；关闭时只显示静态预览。
//  11. 右上角真实弹窗会播放 GIF。
//  12. 真实弹窗播放 GIF 时会创建新的 NSImage，避免和菜单预览共用动画状态导致跳帧。
//  13. 连接素材和断开素材可分别调节宽度、高度、缩放因子、中心 X 偏移、中心 Y 偏移。
//  14. 宽度、高度、缩放、中心 X、中心 Y 支持滑块调节，也支持数字输入。
//  15. 数字输入框只有按 Enter 后才提交生效。
//  16. 点击“更换图片/GIF”后，文件选择器作为独立面板弹出，不依赖 MenuBarExtra 的 sheet。
//  17. 用户可分别自定义连接弹窗/断开弹窗的标题颜色、标语、字体和字号。
//  18. 颜色选择使用独立置顶窗口，支持取消、恢复系统默认、应用。
//  19. 字体选择使用独立置顶窗口，支持取消、恢复系统默认、应用。
//  20. 字体“应用上次”会分别在连接区/断开区内恢复切换前的字体。
//  21. 颜色“应用上次”会分别在连接区/断开区内恢复切换前的颜色。
//  22. 弹窗里的标语、设备名、地址会统一使用用户自定义颜色和字体。
//  23. 菜单栏设备列表不受自定义标语影响，只显示真实连接状态。
//  24. 检测到设备连接时，弹窗显示连接标语、连接颜色和连接素材；检测到设备断开时，弹窗显示断开标语、断开颜色和断开素材。
//

import SwiftUI
import Foundation
import AppKit
import Combine
import IOBluetooth
import GameController
import UniformTypeIdentifiers
import CoreText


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
/// 浮动动画弹窗的数据模型。
final class FloatingToastModel: ObservableObject {
    @Published var event: BluetoothDeviceEvent
    @Published var isVisible: Bool = false

    init(event: BluetoothDeviceEvent) {
        self.event = event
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


// ======== newADD start======
/// 根据字体名和字号构造 SwiftUI Font。
func customSloganFont(fontName: String, fontSize: Double) -> Font {
    let trimmedName = fontName.trimmingCharacters(in: .whitespacesAndNewlines)
    let size = ToastLayout.sloganFontSize(from: fontSize)

    if trimmedName.isEmpty {
        return .system(size: size, weight: .semibold)
    }

    return .custom(trimmedName, size: size)
}
// =========== newADD end ========


// ======== newADD start======
/// 自定义颜色选择窗口管理器。
final class ColorPickerWindowManager {
    static let shared = ColorPickerWindowManager()

    private var panel: NSPanel?

    private init() {}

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

    func close() {
        panel?.orderOut(nil)
        panel = nil
    }
}


/// 自定义颜色选择窗口 View。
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

    private func normalizeSelectedHexOrFallback() {
        let normalized = ColorPickerPanelView.normalizedHexString(selectedHex)
        let normalizedFallback = ColorPickerPanelView.normalizedHexString(fallbackHex)

        if normalized.isEmpty {
            selectedHex = normalizedFallback
        } else {
            selectedHex = normalized
        }
    }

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


// ======== newADD start======
/// 系统字体目录。
final class FontCatalog {
    static let shared = FontCatalog()

    let postScriptFontNames: [String]
    let commonFontNames: [String]

    private init() {
        let rawNames = CTFontManagerCopyAvailablePostScriptNames() as NSArray

        let names = rawNames.compactMap { item -> String? in
            guard let name = item as? String else {
                return nil
            }

            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }

        let allNames = Array(Set(names)).sorted {
            $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
        }

        self.postScriptFontNames = allNames

        let preferredNames = [
            "PingFangSC-Regular",
            "PingFangSC-Semibold",
            "PingFangSC-Medium",
            "PingFangSC-Light",
            "PingFangSC-Thin",
            "PingFangSC-Ultralight",
            "HiraginoSans-W3",
            "HiraginoSans-W6",
            "HiraginoSansGB-W3",
            "HiraginoSansGB-W6",
            "HanziPenSC-W3",
            "HanziPenSC-W5",
            "STHeitiSC-Light",
            "STHeitiSC-Medium",
            "Songti-SC-Regular",
            "Songti-SC-Bold",
            "Kaiti-SC-Regular",
            "Kaiti-SC-Bold",
            "HelveticaNeue",
            "HelveticaNeue-Medium",
            "HelveticaNeue-Bold",
            "ArialMT",
            "Arial-BoldMT",
            "Avenir-Book",
            "Avenir-Medium",
            "Avenir-Heavy",
            "Menlo-Regular",
            "Menlo-Bold",
            "CourierNewPSMT",
            "CourierNewPS-BoldMT",
            "SFPro-Regular",
            "SFPro-Semibold"
        ]

        let nameSet = Set(allNames)
        let validPreferred = preferredNames.filter { nameSet.contains($0) }

        if validPreferred.isEmpty {
            self.commonFontNames = Array(allNames.prefix(40))
        } else {
            self.commonFontNames = validPreferred
        }
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 独立字体选择窗口。
final class FontPickerWindowManager {
    static let shared = FontPickerWindowManager()

    private var panel: NSPanel?

    private init() {}

    func show(
        title: String,
        initialFontName: String,
        previewText: String,
        tintColor: Color,
        onApply: @escaping (String) -> Void
    ) {
        close()

        NSApplication.shared.activate(ignoringOtherApps: true)

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 520),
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

        let rootView = FontPickerPanelView(
            title: title,
            initialFontName: initialFontName,
            previewText: previewText,
            tintColor: tintColor,
            onCancel: { [weak self] in
                self?.close()
            },
            onApply: { [weak self] selectedFontName in
                onApply(selectedFontName)
                self?.close()
            }
        )

        panel.contentView = NSHostingView(rootView: rootView)

        self.panel = panel

        panel.center()
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
    }

    func close() {
        panel?.orderOut(nil)
        panel = nil
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 自定义字体选择面板 View。
struct FontPickerPanelView: View {
    let title: String
    let initialFontName: String
    let previewText: String
    let tintColor: Color
    let onCancel: () -> Void
    let onApply: (String) -> Void

    @State private var searchText: String = ""
    @State private var selectedFontName: String
    @State private var showAllFontsWhenEmptySearch: Bool = false

    private let allFontNames: [String] = FontCatalog.shared.postScriptFontNames
    private let commonFontNames: [String] = FontCatalog.shared.commonFontNames

    init(
        title: String,
        initialFontName: String,
        previewText: String,
        tintColor: Color,
        onCancel: @escaping () -> Void,
        onApply: @escaping (String) -> Void
    ) {
        self.title = title
        self.initialFontName = initialFontName
        self.previewText = previewText
        self.tintColor = tintColor
        self.onCancel = onCancel
        self.onApply = onApply
        self._selectedFontName = State(initialValue: initialFontName)
    }

    private var cleanedPreviewText: String {
        let trimmed = previewText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "弹窗标语预览 Bluetooth Popup 123" : trimmed
    }

    private var displayedFontNames: [String] {
        let trimmedSearchText = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSelectedFontName = selectedFontName.trimmingCharacters(in: .whitespacesAndNewlines)

        var result: [String]

        if trimmedSearchText.isEmpty {
            result = showAllFontsWhenEmptySearch ? allFontNames : commonFontNames
        } else {
            result = allFontNames.filter { fontName in
                fontName.localizedCaseInsensitiveContains(trimmedSearchText)
            }
        }

        if !trimmedSelectedFontName.isEmpty && !result.contains(trimmedSelectedFontName) {
            result.insert(trimmedSelectedFontName, at: 0)
        }

        return result
    }

    private var selectedFontDisplayName: String {
        selectedFontName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "系统默认" : selectedFontName
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerView

            searchBarView

            fontListView

            previewView

            footerView
        }
        .padding(16)
        .frame(width: 560, height: 520)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var headerView: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)

            Text("搜索使用系统全部字体；未搜索时默认只显示常用字体，以避免列表卡顿。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var searchBarView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)

                TextField("搜索字体 PostScript 名称，例如 PingFang、Hei、Arial、Menlo", text: $searchText)
                    .textFieldStyle(.roundedBorder)

                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
            }

            Toggle("未搜索时显示全部字体", isOn: $showAllFontsWhenEmptySearch)
                .font(.caption)
        }
    }

    private var fontListView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("字体列表")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Text("\(displayedFontNames.count) 个结果")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 5) {
                    systemDefaultRow

                    ForEach(displayedFontNames, id: \.self) { fontName in
                        fontRow(fontName)
                    }
                }
                .padding(6)
            }
            .frame(height: 250)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(.quaternary, lineWidth: 1)
            )
        }
    }

    private var systemDefaultRow: some View {
        Button {
            selectedFontName = ""
        } label: {
            HStack(spacing: 8) {
                Image(systemName: selectedFontName.isEmpty ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selectedFontName.isEmpty ? tintColor : .secondary)

                VStack(alignment: .leading, spacing: 2) {
                    Text("系统默认")
                        .font(.system(size: 13, weight: .semibold))

                    Text(cleanedPreviewText)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(tintColor)
                        .lineLimit(1)
                }

                Spacer()
            }
            .padding(.vertical, 7)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selectedFontName.isEmpty ? tintColor.opacity(0.12) : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }

    private func fontRow(_ fontName: String) -> some View {
        let isSelected = fontName == selectedFontName

        return Button {
            selectedFontName = fontName
        } label: {
            HStack(spacing: 8) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? tintColor : .secondary)

                VStack(alignment: .leading, spacing: 2) {
                    Text(fontName)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Text(cleanedPreviewText)
                        .font(.custom(fontName, size: 14))
                        .foregroundStyle(tintColor)
                        .lineLimit(1)
                }

                Spacer()
            }
            .padding(.vertical, 7)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? tintColor.opacity(0.12) : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }

    private var previewView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("当前选择：\(selectedFontDisplayName)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)

            Text(cleanedPreviewText)
                .font(customSloganFont(fontName: selectedFontName, fontSize: 22))
                .foregroundStyle(tintColor)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(tintColor.opacity(0.08))
                )
        }
    }

    private var footerView: some View {
        HStack {
            Button("取消") {
                onCancel()
            }

            Spacer()

            Button("恢复系统默认") {
                selectedFontName = ""
            }

            Button("应用") {
                onApply(selectedFontName)
            }
            .keyboardShortcut(.defaultAction)
        }
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 素材图片/GIF 缓存。
final class MediaImageCache {
    static let shared = MediaImageCache()

    private let staticPreviewCache = NSCache<NSString, NSImage>()

    private init() {}

    /// 静态预览用：可缓存。
    func staticPreviewImage(for path: String) -> NSImage? {
        let key = path as NSString

        if let cachedImage = staticPreviewCache.object(forKey: key) {
            return cachedImage
        }

        guard FileManager.default.fileExists(atPath: path) else {
            return nil
        }

        guard let image = NSImage(contentsOfFile: path) else {
            return nil
        }

        staticPreviewCache.setObject(image, forKey: key)
        return image
    }

    /// 动画弹窗用：不复用缓存里的 NSImage，尽量避免 GIF 播放状态被菜单预览干扰。
    func freshAnimatedImage(for path: String) -> NSImage? {
        guard FileManager.default.fileExists(atPath: path) else {
            return nil
        }

        guard let image = NSImage(contentsOfFile: path) else {
            return nil
        }

        image.cacheMode = .never
        return image
    }

    /// 兼容旧调用：默认返回静态预览图。
    func image(for path: String) -> NSImage? {
        staticPreviewImage(for: path)
    }

    func preload(path: String) {
        _ = staticPreviewImage(for: path)
    }

    func remove(path: String) {
        staticPreviewCache.removeObject(forKey: path as NSString)
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 独立文件选择器管理器。
final class MediaPickerCoordinator {
    static let shared = MediaPickerCoordinator()

    private var retainedPanel: NSOpenPanel?

    private init() {}

    func pickImageOrGIF(
        title: String,
        completion: @escaping (URL?) -> Void
    ) {
        NSApplication.shared.activate(ignoringOtherApps: true)

        let panel = NSOpenPanel()
        panel.title = title
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image]
        panel.level = .modalPanel
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false

        retainedPanel = panel

        panel.begin { [weak self] response in
            guard let self else {
                completion(nil)
                return
            }

            let selectedURL = response == .OK ? panel.url : nil

            panel.orderOut(nil)
            self.retainedPanel = nil

            completion(selectedURL)

            NSApplication.shared.activate(ignoringOtherApps: true)
        }

        panel.center()
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 管理右上角浮动动画弹窗。
final class FloatingToastWindowManager {
    static let shared = FloatingToastWindowManager()

    private var panel: NSPanel?
    private var model: FloatingToastModel?
    private var hideWorkItem: DispatchWorkItem?

    private init() {}

    private func storedDouble(
        forKey key: String,
        fallbackKey: String? = nil,
        defaultValue: Double
    ) -> Double {
        let defaults = UserDefaults.standard

        if let number = defaults.object(forKey: key) as? NSNumber {
            return number.doubleValue
        }

        if let fallbackKey,
           let number = defaults.object(forKey: fallbackKey) as? NSNumber {
            return number.doubleValue
        }

        return defaultValue
    }

    private func mediaWidthRaw(for event: BluetoothDeviceEvent) -> Double {
        if event.isConnected {
            return storedDouble(
                forKey: "toastConnectMediaWidth",
                fallbackKey: "toastMediaWidth",
                defaultValue: ToastLayout.defaultMediaWidth
            )
        } else {
            return storedDouble(
                forKey: "toastDisconnectMediaWidth",
                fallbackKey: "toastMediaWidth",
                defaultValue: ToastLayout.defaultMediaWidth
            )
        }
    }

    private func mediaHeightRaw(for event: BluetoothDeviceEvent) -> Double {
        if event.isConnected {
            return storedDouble(
                forKey: "toastConnectMediaHeight",
                fallbackKey: "toastMediaHeight",
                defaultValue: ToastLayout.defaultMediaHeight
            )
        } else {
            return storedDouble(
                forKey: "toastDisconnectMediaHeight",
                fallbackKey: "toastMediaHeight",
                defaultValue: ToastLayout.defaultMediaHeight
            )
        }
    }

    private func toastWidth(for event: BluetoothDeviceEvent) -> CGFloat {
        ToastLayout.toastWidth(from: mediaWidthRaw(for: event))
    }

    private func toastHeight(for event: BluetoothDeviceEvent) -> CGFloat {
        ToastLayout.toastHeight(from: mediaHeightRaw(for: event))
    }

    func show(event: BluetoothDeviceEvent) {
        DispatchQueue.main.async {
            self.hideWorkItem?.cancel()

            let width = self.toastWidth(for: event)
            let height = self.toastHeight(for: event)

            if let model = self.model, let panel = self.panel {
                model.event = event

                panel.setContentSize(
                    NSSize(width: width, height: height)
                )

                self.position(panel: panel, event: event)
                panel.orderFrontRegardless()

                withAnimation(.easeOut(duration: 0.16)) {
                    model.isVisible = true
                }

                self.scheduleHide(for: model)
                return
            }

            let model = FloatingToastModel(event: event)

            let panel = NSPanel(
                contentRect: NSRect(
                    x: 0,
                    y: 0,
                    width: width,
                    height: height
                ),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )

            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.level = .floating
            panel.hidesOnDeactivate = false
            panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
            panel.contentView = NSHostingView(rootView: FloatingToastView(model: model))

            self.model = model
            self.panel = panel

            self.position(panel: panel, event: event)
            panel.orderFrontRegardless()

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) {
                withAnimation(.easeOut(duration: 0.16)) {
                    model.isVisible = true
                }
            }

            self.scheduleHide(for: model)
        }
    }

    private func position(panel: NSPanel, event: BluetoothDeviceEvent) {
        guard let screen = NSScreen.main else {
            return
        }

        let margin: CGFloat = 14
        let frame = screen.visibleFrame
        let width = toastWidth(for: event)
        let height = toastHeight(for: event)

        let x = frame.maxX - width - margin
        let y = frame.maxY - height - margin

        panel.setFrame(
            NSRect(x: x, y: y, width: width, height: height),
            display: true
        )
    }

    private func scheduleHide(for model: FloatingToastModel) {
        let workItem = DispatchWorkItem { [weak self, weak model] in
            guard let self, let model else {
                return
            }

            withAnimation(.easeInOut(duration: 0.14)) {
                model.isVisible = false
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self, weak model] in
                guard let self, let model else {
                    return
                }

                if self.model === model {
                    self.panel?.orderOut(nil)
                    self.panel = nil
                    self.model = nil
                }
            }
        }

        hideWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4, execute: workItem)
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 支持 GIF 动画的 NSImageView 包装。
struct AnimatedMediaView: NSViewRepresentable {
    let filePath: String
    let shouldAnimate: Bool

    final class Coordinator {
        var lastFilePath: String = ""
        var lastShouldAnimate: Bool = false
        weak var imageView: NSImageView?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        container.wantsLayer = true
        container.layer?.masksToBounds = true

        let imageView = NSImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.imageAlignment = .alignCenter
        imageView.animates = shouldAnimate
        imageView.wantsLayer = true
        imageView.layer?.masksToBounds = true

        container.addSubview(imageView)

        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            imageView.topAnchor.constraint(equalTo: container.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        context.coordinator.imageView = imageView
        context.coordinator.lastShouldAnimate = shouldAnimate

        return container
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard let imageView = context.coordinator.imageView else {
            return
        }

        let fileChanged = context.coordinator.lastFilePath != filePath
        let animateChanged = context.coordinator.lastShouldAnimate != shouldAnimate

        guard fileChanged || animateChanged else {
            return
        }

        context.coordinator.lastFilePath = filePath
        context.coordinator.lastShouldAnimate = shouldAnimate

        imageView.animates = false
        imageView.image = nil

        if shouldAnimate {
            imageView.image = MediaImageCache.shared.freshAnimatedImage(for: filePath)
        } else {
            imageView.image = MediaImageCache.shared.staticPreviewImage(for: filePath)
        }

        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.imageAlignment = .alignCenter
        imageView.animates = shouldAnimate
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 在固定素材画布中显示图片/GIF，并应用缩放因子和中心偏移。
struct ScaledMediaCanvasView: View {
    let filePath: String
    let hasMedia: Bool
    let tint: Color
    let shouldAnimate: Bool
    let widthRaw: Double
    let heightRaw: Double
    let scaleRaw: Double
    let offsetXRaw: Double
    let offsetYRaw: Double
    let placeholderSystemImage: String

    private var canvasWidth: CGFloat {
        ToastLayout.mediaWidth(from: widthRaw)
    }

    private var canvasHeight: CGFloat {
        ToastLayout.mediaHeight(from: heightRaw)
    }

    private var scale: CGFloat {
        ToastLayout.mediaScale(from: scaleRaw)
    }

    private var offsetX: CGFloat {
        ToastLayout.mediaOffset(from: offsetXRaw)
    }

    private var offsetY: CGFloat {
        ToastLayout.mediaOffset(from: offsetYRaw)
    }

    private var cornerRadius: CGFloat {
        min(canvasWidth, canvasHeight) * 0.18
    }

    var body: some View {
        ZStack {
            Color.clear

            if hasMedia {
                AnimatedMediaView(filePath: filePath, shouldAnimate: shouldAnimate)
                    .frame(width: canvasWidth, height: canvasHeight)
                    .scaleEffect(scale, anchor: .center)
                    .offset(x: offsetX, y: offsetY)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: max(10, cornerRadius), style: .continuous)
                        .fill(tint.opacity(0.10))

                    Image(systemName: placeholderSystemImage)
                        .font(.system(size: max(16, min(canvasWidth, canvasHeight) * 0.32), weight: .medium))
                        .foregroundStyle(tint.opacity(0.75))
                }
                .frame(width: canvasWidth, height: canvasHeight)
                .scaleEffect(scale, anchor: .center)
                .offset(x: offsetX, y: offsetY)
            }
        }
        .frame(width: canvasWidth, height: canvasHeight)
        .clipShape(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(tint.opacity(0.35), lineWidth: 1.2)
        )
        .contentShape(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        )
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 只有按下 Enter 才会把文本框内容提交到 Double 参数。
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


// ======== newADD start======
/// 默认动画图标。
struct DefaultToastAnimatedIconView: View {
    let symbolName: String
    let tintColor: Color

    var body: some View {
        ZStack {
            Circle()
                .fill(tintColor.opacity(0.14))
                .frame(width: 42, height: 42)

            Image(systemName: symbolName)
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(tintColor)
        }
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 浮动动画弹窗根 View。
struct FloatingToastView: View {
    @ObservedObject var model: FloatingToastModel

    @AppStorage("toastConnectMediaWidth") private var toastConnectMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastConnectMediaHeight") private var toastConnectMediaHeightRaw: Double = ToastLayout.defaultMediaHeight
    @AppStorage("toastDisconnectMediaWidth") private var toastDisconnectMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastDisconnectMediaHeight") private var toastDisconnectMediaHeightRaw: Double = ToastLayout.defaultMediaHeight

    private var currentMediaWidthRaw: Double {
        model.event.isConnected ? toastConnectMediaWidthRaw : toastDisconnectMediaWidthRaw
    }

    private var currentMediaHeightRaw: Double {
        model.event.isConnected ? toastConnectMediaHeightRaw : toastDisconnectMediaHeightRaw
    }

    private var toastWidth: CGFloat {
        ToastLayout.toastWidth(from: currentMediaWidthRaw)
    }

    private var toastHeight: CGFloat {
        ToastLayout.toastHeight(from: currentMediaHeightRaw)
    }

    var body: some View {
        ZStack {
            FloatingToastCardView(event: model.event)
                .opacity(model.isVisible ? 1.0 : 0.0)
                .scaleEffect(model.isVisible ? 1.0 : 0.985, anchor: .topTrailing)
                .offset(x: model.isVisible ? 0 : 10, y: model.isVisible ? 0 : -3)
        }
        .frame(width: toastWidth, height: toastHeight)
        .animation(
            .easeOut(duration: 0.16),
            value: model.isVisible
        )
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 浮动动画卡片 View。
struct FloatingToastCardView: View {
    let event: BluetoothDeviceEvent

    @AppStorage("toastConnectMediaPath") private var toastConnectMediaPath: String = ""
    @AppStorage("toastDisconnectMediaPath") private var toastDisconnectMediaPath: String = ""

    @AppStorage("toastConnectMediaWidth") private var toastConnectMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastConnectMediaHeight") private var toastConnectMediaHeightRaw: Double = ToastLayout.defaultMediaHeight
    @AppStorage("toastConnectMediaScale") private var toastConnectMediaScaleRaw: Double = ToastLayout.defaultMediaScale
    @AppStorage("toastConnectMediaOffsetX") private var toastConnectMediaOffsetXRaw: Double = ToastLayout.defaultMediaOffset
    @AppStorage("toastConnectMediaOffsetY") private var toastConnectMediaOffsetYRaw: Double = ToastLayout.defaultMediaOffset

    @AppStorage("toastDisconnectMediaWidth") private var toastDisconnectMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastDisconnectMediaHeight") private var toastDisconnectMediaHeightRaw: Double = ToastLayout.defaultMediaHeight
    @AppStorage("toastDisconnectMediaScale") private var toastDisconnectMediaScaleRaw: Double = ToastLayout.defaultMediaScale
    @AppStorage("toastDisconnectMediaOffsetX") private var toastDisconnectMediaOffsetXRaw: Double = ToastLayout.defaultMediaOffset
    @AppStorage("toastDisconnectMediaOffsetY") private var toastDisconnectMediaOffsetYRaw: Double = ToastLayout.defaultMediaOffset

    @AppStorage("connectedColorHex") private var connectedColorHex: String = BluetoothThemeDefaults.connectedColorHex
    @AppStorage("disconnectedColorHex") private var disconnectedColorHex: String = BluetoothThemeDefaults.disconnectedColorHex

    @AppStorage("connectedSlogan") private var connectedSlogan: String = BluetoothThemeDefaults.connectedSlogan
    @AppStorage("disconnectedSlogan") private var disconnectedSlogan: String = BluetoothThemeDefaults.disconnectedSlogan

    @AppStorage("connectedFontName") private var connectedFontName: String = BluetoothThemeDefaults.connectedFontName
    @AppStorage("disconnectedFontName") private var disconnectedFontName: String = BluetoothThemeDefaults.disconnectedFontName

    @AppStorage("connectedFontSize") private var connectedFontSizeRaw: Double = BluetoothThemeDefaults.connectedFontSize
    @AppStorage("disconnectedFontSize") private var disconnectedFontSizeRaw: Double = BluetoothThemeDefaults.disconnectedFontSize

    @AppStorage("lightweightRenderingEnabled") private var lightweightRenderingEnabled: Bool = true

    private var currentMediaPath: String {
        event.isConnected ? toastConnectMediaPath : toastDisconnectMediaPath
    }

    private var currentMediaWidthRaw: Double {
        event.isConnected ? toastConnectMediaWidthRaw : toastDisconnectMediaWidthRaw
    }

    private var currentMediaHeightRaw: Double {
        event.isConnected ? toastConnectMediaHeightRaw : toastDisconnectMediaHeightRaw
    }

    private var currentMediaScaleRaw: Double {
        event.isConnected ? toastConnectMediaScaleRaw : toastDisconnectMediaScaleRaw
    }

    private var currentMediaOffsetXRaw: Double {
        event.isConnected ? toastConnectMediaOffsetXRaw : toastDisconnectMediaOffsetXRaw
    }

    private var currentMediaOffsetYRaw: Double {
        event.isConnected ? toastConnectMediaOffsetYRaw : toastDisconnectMediaOffsetYRaw
    }

    private var currentTintColor: Color {
        if event.isConnected {
            return Color(hexString: connectedColorHex, fallback: Color(hexString: BluetoothThemeDefaults.connectedColorHex))
        } else {
            return Color(hexString: disconnectedColorHex, fallback: Color(hexString: BluetoothThemeDefaults.disconnectedColorHex))
        }
    }

    private var currentSlogan: String {
        let rawText = event.isConnected ? connectedSlogan : disconnectedSlogan
        let trimmedText = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedText.isEmpty ? event.defaultStateText : trimmedText
    }

    private var currentFontName: String {
        event.isConnected ? connectedFontName : disconnectedFontName
    }

    private var currentFontSize: Double {
        event.isConnected ? connectedFontSizeRaw : disconnectedFontSizeRaw
    }

    private var deviceNameFontSize: Double {
        max(11, currentFontSize * 0.82)
    }

    private var addressFontSize: Double {
        max(9, currentFontSize * 0.62)
    }

    private var toastWidth: CGFloat {
        ToastLayout.toastWidth(from: currentMediaWidthRaw)
    }

    private var toastHeight: CGFloat {
        ToastLayout.toastHeight(from: currentMediaHeightRaw)
    }

    private var hasCustomMedia: Bool {
        !currentMediaPath.isEmpty && FileManager.default.fileExists(atPath: currentMediaPath)
    }

    var body: some View {
        HStack(spacing: 10) {
            mediaView

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(currentTintColor)
                        .frame(width: 8, height: 8)

                    Text(currentSlogan)
                        .font(customSloganFont(fontName: currentFontName, fontSize: currentFontSize))
                        .foregroundStyle(currentTintColor)
                        .lineLimit(1)
                }

                Text(event.deviceName)
                    .font(customSloganFont(fontName: currentFontName, fontSize: deviceNameFontSize))
                    .foregroundStyle(currentTintColor)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Text(event.displayAddress)
                    .font(customSloganFont(fontName: currentFontName, fontSize: addressFontSize))
                    .foregroundStyle(currentTintColor.opacity(0.78))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(width: ToastLayout.textWidth, alignment: .leading)

            Spacer(minLength: 0)
        }
        .padding(.leading, 8)
        .padding(.trailing, 10)
        .padding(.vertical, 8)
        .frame(width: toastWidth, height: toastHeight)
        .background {
            toastBackground
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(currentTintColor.opacity(0.28), lineWidth: 1.2)
        )
        .shadow(
            color: lightweightRenderingEnabled ? .clear : currentTintColor.opacity(0.16),
            radius: lightweightRenderingEnabled ? 0 : 12,
            x: 0,
            y: lightweightRenderingEnabled ? 0 : 6
        )
    }

    @ViewBuilder
    private var toastBackground: some View {
        if lightweightRenderingEnabled {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(nsColor: NSColor.windowBackgroundColor).opacity(0.96))
        } else {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
        }
    }

    private var mediaView: some View {
        Group {
            if hasCustomMedia {
                ScaledMediaCanvasView(
                    filePath: currentMediaPath,
                    hasMedia: true,
                    tint: currentTintColor,
                    shouldAnimate: true,
                    widthRaw: currentMediaWidthRaw,
                    heightRaw: currentMediaHeightRaw,
                    scaleRaw: currentMediaScaleRaw,
                    offsetXRaw: currentMediaOffsetXRaw,
                    offsetYRaw: currentMediaOffsetYRaw,
                    placeholderSystemImage: "photo"
                )
            } else {
                DefaultToastAnimatedIconView(
                    symbolName: event.symbolName,
                    tintColor: currentTintColor
                )
                .frame(
                    width: ToastLayout.mediaWidth(from: currentMediaWidthRaw),
                    height: ToastLayout.mediaHeight(from: currentMediaHeightRaw)
                )
            }
        }
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 负责读取蓝牙设备并更新连接状态。
final class BluetoothMonitor: ObservableObject {
    @Published var devices: [BluetoothDeviceState] = []
    @Published var lastUpdateText: String = "尚未刷新"
    @Published var isRefreshing: Bool = false
    @Published var autoRefreshDescription: String = "自动刷新未启动"

    var onDeviceEvent: ((BluetoothDeviceEvent) -> Void)?

    private var timer: Timer?
    private var currentAutoRefreshInterval: TimeInterval?
    private var refreshInFlight = false

    private var hasLoadedInitialSnapshot = false
    private var previousConnectionStates: [String: Bool] = [:]
    private var previousDeviceInfo: [String: BluetoothDeviceState] = [:]

    private var deepScanEnabled: Bool = false
    private var deepScanInterval: TimeInterval = 10.0

    private var cachedProfilerDevices: [BluetoothDeviceState] = []
    private var lastProfilerRefreshAt: Date = .distantPast

    private var lastVisibleUpdateAt: Date = .distantPast

    init() {
        GCController.startWirelessControllerDiscovery(completionHandler: nil)
    }

    deinit {
        stopAutoRefresh()
        GCController.stopWirelessControllerDiscovery()
    }

    func applyAutoRefreshSettings(
        isEnabled: Bool,
        intervalMs: Int,
        deepScanEnabled: Bool,
        deepScanIntervalSec: Int
    ) {
        let clampedIntervalMs = max(100, min(intervalMs, 600000))
        let interval = TimeInterval(clampedIntervalMs) / 1000.0

        self.deepScanEnabled = deepScanEnabled
        self.deepScanInterval = TimeInterval(max(5, min(deepScanIntervalSec, 600)))

        if !isEnabled {
            stopAutoRefresh()
            autoRefreshDescription = "自动刷新已关闭"
            return
        }

        let deepText = deepScanEnabled ? "深度扫描：\(Int(self.deepScanInterval))s" : "深度扫描：关"
        autoRefreshDescription = "自动刷新：\(clampedIntervalMs) ms · \(deepText)"

        if timer != nil, currentAutoRefreshInterval == interval {
            return
        }

        stopAutoRefresh()
        startAutoRefresh(interval: interval, fireImmediately: devices.isEmpty)
    }

    private func startAutoRefresh(interval: TimeInterval, fireImmediately: Bool) {
        if fireImmediately {
            refreshDevices(forceDeepScan: false, showRefreshing: false)
        }

        let newTimer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.refreshDevices(forceDeepScan: false, showRefreshing: false)
        }

        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
        currentAutoRefreshInterval = interval
    }

    func stopAutoRefresh() {
        timer?.invalidate()
        timer = nil
        currentAutoRefreshInterval = nil
    }

    /// 刷新蓝牙设备列表。
    func refreshDevices(forceDeepScan: Bool = false, showRefreshing: Bool = false) {
        guard !refreshInFlight else {
            return
        }

        refreshInFlight = true

        if showRefreshing {
            isRefreshing = true
        }

        let now = Date()
        let shouldRefreshProfiler =
            forceDeepScan ||
            (deepScanEnabled && now.timeIntervalSince(lastProfilerRefreshAt) >= deepScanInterval)

        let cachedProfilerSnapshot = cachedProfilerDevices
        let shouldUpdateVisibleText = showRefreshing || now.timeIntervalSince(lastVisibleUpdateAt) >= 1.0

        DispatchQueue.global(qos: .utility).async {
            let profilerDevices: [BluetoothDeviceState]
            let refreshedProfilerDevices: [BluetoothDeviceState]?

            if shouldRefreshProfiler {
                let freshProfilerDevices = self.readDevicesFromSystemProfiler()
                profilerDevices = freshProfilerDevices
                refreshedProfilerDevices = freshProfilerDevices
            } else {
                profilerDevices = cachedProfilerSnapshot
                refreshedProfilerDevices = nil
            }

            let ioBluetoothDevices = self.readDevicesFromIOBluetooth()
            let gameControllerDevices = self.readDevicesFromGameController()

            let outputDevices = self.mergeDeviceSources([
                profilerDevices,
                ioBluetoothDevices,
                gameControllerDevices
            ])

            let cleanDevices = outputDevices
                .filter { self.isUsefulDeviceName($0.name) }
                .sorted { first, second in
                    if first.isConnected != second.isConnected {
                        return first.isConnected && !second.isConnected
                    }

                    return first.name.localizedCaseInsensitiveCompare(second.name) == .orderedAscending
                }

            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm:ss"
            let updateText = "上次刷新：\(formatter.string(from: Date()))"

            DispatchQueue.main.async {
                if let refreshedProfilerDevices {
                    self.cachedProfilerDevices = refreshedProfilerDevices
                    self.lastProfilerRefreshAt = Date()
                }

                self.detectStateChangesAndEmitEvents(cleanDevices)

                if self.devices != cleanDevices {
                    self.devices = cleanDevices
                }

                if shouldUpdateVisibleText {
                    self.lastUpdateText = updateText
                    self.lastVisibleUpdateAt = Date()
                }

                if showRefreshing {
                    self.isRefreshing = false
                }

                self.refreshInFlight = false
            }
        }
    }

    private func detectStateChangesAndEmitEvents(_ currentDevices: [BluetoothDeviceState]) {
        var currentStates: [String: Bool] = [:]
        var currentInfo: [String: BluetoothDeviceState] = [:]

        for device in currentDevices {
            let key = stableEventKey(for: device)
            currentStates[key] = device.isConnected
            currentInfo[key] = device
        }

        if !hasLoadedInitialSnapshot {
            previousConnectionStates = currentStates
            previousDeviceInfo = currentInfo
            hasLoadedInitialSnapshot = true
            return
        }

        for device in currentDevices {
            let key = stableEventKey(for: device)
            let oldConnected = previousConnectionStates[key]
            let newConnected = device.isConnected

            guard let oldConnected else {
                continue
            }

            if oldConnected != newConnected {
                let event = BluetoothDeviceEvent(
                    deviceName: device.name,
                    displayAddress: device.displayAddress,
                    isConnected: newConnected,
                    timestamp: Date()
                )

                onDeviceEvent?(event)
            }
        }

        for (key, oldConnected) in previousConnectionStates {
            if oldConnected && currentStates[key] == nil {
                let oldDevice = previousDeviceInfo[key]

                let event = BluetoothDeviceEvent(
                    deviceName: oldDevice?.name ?? "未知蓝牙设备",
                    displayAddress: oldDevice?.displayAddress ?? key,
                    isConnected: false,
                    timestamp: Date()
                )

                onDeviceEvent?(event)
            }
        }

        previousConnectionStates = currentStates
        previousDeviceInfo = currentInfo
    }

    private func stableEventKey(for device: BluetoothDeviceState) -> String {
        if looksLikeRealBluetoothAddress(device.address) {
            return device.address.lowercased()
        }

        return normalizedDeviceName(device.name)
    }

    private func readDevicesFromSystemProfiler() -> [BluetoothDeviceState] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["-json", "SPBluetoothDataType"]

        let outputPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return []
        }

        guard process.terminationStatus == 0 else {
            return []
        }

        let data = outputPipe.fileHandleForReading.readDataToEndOfFile()

        guard !data.isEmpty else {
            return []
        }

        do {
            let json = try JSONSerialization.jsonObject(with: data, options: [])
            var devicesByID: [String: BluetoothDeviceState] = [:]
            visitJSON(json, parentKey: nil, devicesByID: &devicesByID)
            return Array(devicesByID.values)
        } catch {
            return []
        }
    }

    private func visitJSON(
        _ object: Any,
        parentKey: String?,
        devicesByID: inout [String: BluetoothDeviceState]
    ) {
        if let dict = object as? [String: Any] {
            captureDeviceIfPossible(dict, parentKey: parentKey, devicesByID: &devicesByID)

            for (key, value) in dict {
                visitJSON(value, parentKey: key, devicesByID: &devicesByID)
            }
        } else if let array = object as? [Any] {
            for item in array {
                visitJSON(item, parentKey: parentKey, devicesByID: &devicesByID)
            }
        }
    }

    private func captureDeviceIfPossible(
        _ dict: [String: Any],
        parentKey: String?,
        devicesByID: inout [String: BluetoothDeviceState]
    ) {
        let address = stringValue(
            for: [
                "device_address",
                "address",
                "Address",
                "device_addr"
            ],
            in: dict
        )

        let connectedRaw = stringValue(
            for: [
                "device_connected",
                "connected",
                "Connected",
                "is_connected",
                "device_isconnected"
            ],
            in: dict
        )

        let nameFromField = stringValue(
            for: [
                "_name",
                "device_title",
                "device_name",
                "name",
                "Name"
            ],
            in: dict
        )

        let nameFromParent = guessDeviceNameFromParent(parentKey, dict: dict)
        let name = nameFromField ?? nameFromParent

        guard let finalName = name else {
            return
        }

        let looksLikeDevice =
            address != nil ||
            connectedRaw != nil ||
            dict.keys.contains("device_paired") ||
            dict.keys.contains("device_majorType") ||
            dict.keys.contains("device_minorType")

        guard looksLikeDevice else {
            return
        }

        let finalAddress = address ?? finalName
        let connected = isBluetoothYesValue(connectedRaw)

        let newState = BluetoothDeviceState(
            id: finalAddress,
            name: finalName,
            address: finalAddress,
            isConnected: connected
        )

        if let oldState = devicesByID[finalAddress] {
            let mergedState = BluetoothDeviceState(
                id: finalAddress,
                name: chooseBetterDeviceName(oldState.name, newState.name),
                address: finalAddress,
                isConnected: oldState.isConnected || newState.isConnected
            )

            devicesByID[finalAddress] = mergedState
        } else {
            devicesByID[finalAddress] = newState
        }
    }

    private func readDevicesFromIOBluetooth() -> [BluetoothDeviceState] {
        guard let pairedDevices = IOBluetoothDevice.pairedDevices() else {
            return []
        }

        var currentDevices: [BluetoothDeviceState] = []

        for item in pairedDevices {
            guard let device = item as? IOBluetoothDevice else {
                continue
            }

            guard let rawName = device.name ?? device.addressString else {
                continue
            }

            let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)

            guard !name.isEmpty else {
                continue
            }

            let address = device.addressString ?? name
            let connected = device.isConnected()

            guard isUsefulDeviceName(name) else {
                continue
            }

            let state = BluetoothDeviceState(
                id: address,
                name: name,
                address: address,
                isConnected: connected
            )

            currentDevices.append(state)
        }

        return currentDevices
    }

    private func readDevicesFromGameController() -> [BluetoothDeviceState] {
        let controllers = GCController.controllers()
        var result: [BluetoothDeviceState] = []

        for controller in controllers {
            let vendorName = controller.vendorName?
                .trimmingCharacters(in: .whitespacesAndNewlines)

            let productCategory = controller.productCategory
                .trimmingCharacters(in: .whitespacesAndNewlines)

            let name: String

            if let vendorName, !vendorName.isEmpty {
                name = vendorName
            } else if !productCategory.isEmpty {
                name = productCategory
            } else {
                name = "Game Controller"
            }

            let id = "gamecontroller:\(normalizedDeviceName(name))"

            let state = BluetoothDeviceState(
                id: id,
                name: name,
                address: id,
                isConnected: true
            )

            result.append(state)
        }

        return result
    }

    private func mergeDeviceSources(_ sources: [[BluetoothDeviceState]]) -> [BluetoothDeviceState] {
        var mergedDevices: [BluetoothDeviceState] = []

        for source in sources {
            for device in source {
                guard isUsefulDeviceName(device.name) else {
                    continue
                }

                let newNameKey = normalizedDeviceName(device.name)

                if let existingIndex = mergedDevices.firstIndex(where: { existing in
                    let existingNameKey = normalizedDeviceName(existing.name)

                    return existing.address == device.address ||
                        existingNameKey == newNameKey ||
                        namesLookLikeSameDevice(existing.name, device.name)
                }) {
                    let old = mergedDevices[existingIndex]

                    let mergedName = chooseBetterDeviceName(old.name, device.name)
                    let mergedAddress = chooseBetterAddress(old.address, device.address)
                    let mergedConnected = old.isConnected || device.isConnected

                    mergedDevices[existingIndex] = BluetoothDeviceState(
                        id: mergedAddress,
                        name: mergedName,
                        address: mergedAddress,
                        isConnected: mergedConnected
                    )
                } else {
                    mergedDevices.append(device)
                }
            }
        }

        return mergedDevices
    }

    private func stringValue(for keys: [String], in dict: [String: Any]) -> String? {
        for key in keys {
            guard let value = dict[key] else {
                continue
            }

            if let stringValue = value as? String {
                let trimmed = stringValue.trimmingCharacters(in: .whitespacesAndNewlines)

                if !trimmed.isEmpty {
                    return trimmed
                }
            } else {
                let stringValue = String(describing: value)
                    .trimmingCharacters(in: .whitespacesAndNewlines)

                if !stringValue.isEmpty {
                    return stringValue
                }
            }
        }

        return nil
    }

    private func guessDeviceNameFromParent(
        _ parentKey: String?,
        dict: [String: Any]
    ) -> String? {
        guard let parentKey else {
            return nil
        }

        let lower = parentKey.lowercased()

        let badKeywords = [
            "spbluetoothdatatype",
            "controller",
            "properties",
            "services",
            "devices",
            "title",
            "list"
        ]

        for keyword in badKeywords {
            if lower.contains(keyword) {
                return nil
            }
        }

        let hasDeviceLikeField =
            dict.keys.contains("device_address") ||
            dict.keys.contains("device_connected") ||
            dict.keys.contains("device_paired") ||
            dict.keys.contains("device_majorType") ||
            dict.keys.contains("device_minorType")

        return hasDeviceLikeField ? parentKey : nil
    }

    private func isBluetoothYesValue(_ rawValue: String?) -> Bool {
        guard let rawValue else {
            return false
        }

        let lower = rawValue.lowercased()

        return lower.contains("attrib_yes") ||
            lower == "yes" ||
            lower == "true" ||
            lower == "1" ||
            lower.contains("已连接") ||
            lower.contains("是")
    }

    private func isUsefulDeviceName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.isEmpty {
            return false
        }

        let lower = trimmed.lowercased()

        let badNames = [
            "unknown device",
            "no name",
            "no name or address",
            "bluetooth",
            "devices",
            "controller properties",
            "services",
            "file browsing",
            "object push",
            "internet sharing",
            "apple internal keyboard",
            "apple internal trackpad"
        ]

        for badName in badNames {
            if lower.contains(badName) {
                return false
            }
        }

        return true
    }

    private func normalizedDeviceName(_ name: String) -> String {
        return name
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: "（", with: "")
            .replacingOccurrences(of: "）", with: "")
            .replacingOccurrences(of: "(", with: "")
            .replacingOccurrences(of: ")", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func namesLookLikeSameDevice(_ first: String, _ second: String) -> Bool {
        let a = normalizedDeviceName(first)
        let b = normalizedDeviceName(second)

        if a == b {
            return true
        }

        if a.contains(b) || b.contains(a) {
            return true
        }

        let bothXbox = a.contains("xbox") && b.contains("xbox")
        let bothController = a.contains("controller") && b.contains("controller")

        if bothXbox && bothController {
            return true
        }

        let bothHuawei = a.contains("huawei") && b.contains("huawei")

        if bothHuawei {
            return true
        }

        return false
    }

    private func chooseBetterDeviceName(_ first: String, _ second: String) -> String {
        let firstTrimmed = first.trimmingCharacters(in: .whitespacesAndNewlines)
        let secondTrimmed = second.trimmingCharacters(in: .whitespacesAndNewlines)

        if secondTrimmed.count > firstTrimmed.count {
            return secondTrimmed
        }

        return firstTrimmed
    }

    private func chooseBetterAddress(_ first: String, _ second: String) -> String {
        if looksLikeRealBluetoothAddress(first) {
            return first
        }

        if looksLikeRealBluetoothAddress(second) {
            return second
        }

        if isVirtualAddress(first) && !isVirtualAddress(second) {
            return second
        }

        if isVirtualAddress(second) && !isVirtualAddress(first) {
            return first
        }

        return first.count >= second.count ? first : second
    }

    private func looksLikeRealBluetoothAddress(_ value: String) -> Bool {
        let lower = value.lowercased()

        if isVirtualAddress(lower) {
            return false
        }

        let parts = lower.split(separator: "-")

        if parts.count != 6 {
            return false
        }

        return parts.allSatisfy { part in
            part.count == 2 && part.allSatisfy { character in
                character.isHexDigit
            }
        }
    }

    private func isVirtualAddress(_ value: String) -> Bool {
        let lower = value.lowercased()

        return lower.hasPrefix("gamecontroller:")
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 菜单栏弹窗主界面。
struct BluetoothMenuContentView: View {
    @ObservedObject var monitor: BluetoothMonitor

    @AppStorage("autoRefreshEnabled") private var autoRefreshEnabled: Bool = true
    @AppStorage("refreshIntervalMs") private var refreshIntervalMs: Int = 1000

    @AppStorage("deepScanEnabled") private var deepScanEnabled: Bool = false
    @AppStorage("deepScanIntervalSec") private var deepScanIntervalSec: Int = 10

    @AppStorage("menuPreviewGIFEnabled") private var menuPreviewGIFEnabled: Bool = false
    @AppStorage("lightweightRenderingEnabled") private var lightweightRenderingEnabled: Bool = true

    @AppStorage("toastMediaPath") private var legacyToastMediaPath: String = ""
    @AppStorage("toastMediaWidth") private var legacyToastMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastMediaHeight") private var legacyToastMediaHeightRaw: Double = ToastLayout.defaultMediaHeight

    @AppStorage("toastConnectMediaPath") private var toastConnectMediaPath: String = ""
    @AppStorage("toastDisconnectMediaPath") private var toastDisconnectMediaPath: String = ""

    @AppStorage("toastConnectMediaWidth") private var toastConnectMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastConnectMediaHeight") private var toastConnectMediaHeightRaw: Double = ToastLayout.defaultMediaHeight
    @AppStorage("toastConnectMediaScale") private var toastConnectMediaScaleRaw: Double = ToastLayout.defaultMediaScale
    @AppStorage("toastConnectMediaOffsetX") private var toastConnectMediaOffsetXRaw: Double = ToastLayout.defaultMediaOffset
    @AppStorage("toastConnectMediaOffsetY") private var toastConnectMediaOffsetYRaw: Double = ToastLayout.defaultMediaOffset

    @AppStorage("toastDisconnectMediaWidth") private var toastDisconnectMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastDisconnectMediaHeight") private var toastDisconnectMediaHeightRaw: Double = ToastLayout.defaultMediaHeight
    @AppStorage("toastDisconnectMediaScale") private var toastDisconnectMediaScaleRaw: Double = ToastLayout.defaultMediaScale
    @AppStorage("toastDisconnectMediaOffsetX") private var toastDisconnectMediaOffsetXRaw: Double = ToastLayout.defaultMediaOffset
    @AppStorage("toastDisconnectMediaOffsetY") private var toastDisconnectMediaOffsetYRaw: Double = ToastLayout.defaultMediaOffset

    @AppStorage("connectedColorHex") private var connectedColorHex: String = BluetoothThemeDefaults.connectedColorHex
    @AppStorage("disconnectedColorHex") private var disconnectedColorHex: String = BluetoothThemeDefaults.disconnectedColorHex

    @AppStorage("connectedSlogan") private var connectedSlogan: String = BluetoothThemeDefaults.connectedSlogan
    @AppStorage("disconnectedSlogan") private var disconnectedSlogan: String = BluetoothThemeDefaults.disconnectedSlogan

    @AppStorage("connectedFontName") private var connectedFontName: String = BluetoothThemeDefaults.connectedFontName
    @AppStorage("disconnectedFontName") private var disconnectedFontName: String = BluetoothThemeDefaults.disconnectedFontName

    @AppStorage("connectedFontSize") private var connectedFontSizeRaw: Double = BluetoothThemeDefaults.connectedFontSize
    @AppStorage("disconnectedFontSize") private var disconnectedFontSizeRaw: Double = BluetoothThemeDefaults.disconnectedFontSize

    @AppStorage("lastConnectedToastFontName") private var lastConnectedToastFontName: String = ""
    @AppStorage("lastDisconnectedToastFontName") private var lastDisconnectedToastFontName: String = ""
    @AppStorage("hasLastConnectedToastFontName") private var hasLastConnectedToastFontName: Bool = false
    @AppStorage("hasLastDisconnectedToastFontName") private var hasLastDisconnectedToastFontName: Bool = false

    @AppStorage("lastConnectedToastColorHex") private var lastConnectedToastColorHex: String = ""
    @AppStorage("lastDisconnectedToastColorHex") private var lastDisconnectedToastColorHex: String = ""
    @AppStorage("hasLastConnectedToastColorHex") private var hasLastConnectedToastColorHex: Bool = false
    @AppStorage("hasLastDisconnectedToastColorHex") private var hasLastDisconnectedToastColorHex: Bool = false

    private var clampedRefreshIntervalMs: Int {
        max(100, min(refreshIntervalMs, 600000))
    }

    private var clampedDeepScanIntervalSec: Int {
        max(5, min(deepScanIntervalSec, 600))
    }

    private var hasConnectMedia: Bool {
        !toastConnectMediaPath.isEmpty && FileManager.default.fileExists(atPath: toastConnectMediaPath)
    }

    private var hasDisconnectMedia: Bool {
        !toastDisconnectMediaPath.isEmpty && FileManager.default.fileExists(atPath: toastDisconnectMediaPath)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            headerView

            compactStatusView

            Divider()

            deviceListView
                .frame(height: 260)

            Divider()

            ScrollView {
                settingsView
            }
            .frame(maxHeight: 450)
            .scrollIndicators(.visible)

            Divider()

            footerView
        }
        .padding(12)
        .frame(width: 540, height: 860)
        .background(.regularMaterial)
        .onAppear {
            migrateLegacyToastMediaIfNeeded()
            migrateLegacyMediaSizeIfNeeded()
            normalizeRefreshIntervalIfNeeded()
            normalizeDeepScanIntervalIfNeeded()
            normalizeToastMediaSettingsIfNeeded()
            normalizeThemeSettingsIfNeeded()

            applyRefreshSettings()
        }
        .onChange(of: autoRefreshEnabled) { _ in
            applyRefreshSettings()
        }
        .onChange(of: refreshIntervalMs) { _ in
            normalizeRefreshIntervalIfNeeded()
            applyRefreshSettings()
        }
        .onChange(of: deepScanEnabled) { _ in
            applyRefreshSettings()
        }
        .onChange(of: deepScanIntervalSec) { _ in
            normalizeDeepScanIntervalIfNeeded()
            applyRefreshSettings()
        }
    }

    private func applyRefreshSettings() {
        monitor.applyAutoRefreshSettings(
            isEnabled: autoRefreshEnabled,
            intervalMs: clampedRefreshIntervalMs,
            deepScanEnabled: deepScanEnabled,
            deepScanIntervalSec: clampedDeepScanIntervalSec
        )
    }

    private var headerView: some View {
        HStack(spacing: 8) {
            Image(systemName: "dot.radiowaves.left.and.right")
                .font(.title3)

            VStack(alignment: .leading, spacing: 1) {
                Text("蓝牙弹窗助手")
                    .font(.headline)

                Text("Bluetooth Popup")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if monitor.isRefreshing {
                Text("更新中")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var compactStatusView: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(monitor.lastUpdateText)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(monitor.autoRefreshDescription)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var settingsView: some View {
        VStack(alignment: .leading, spacing: 10) {
            performanceSettingsView

            mediaEditorBlock(
                title: "连接素材",
                kind: .connect,
                path: toastConnectMediaPath,
                hasMedia: hasConnectMedia,
                tint: connectedColor,
                colorHex: $connectedColorHex,
                fallbackHex: BluetoothThemeDefaults.connectedColorHex,
                slogan: $connectedSlogan,
                fontName: $connectedFontName,
                fontSize: $connectedFontSizeRaw,
                width: $toastConnectMediaWidthRaw,
                height: $toastConnectMediaHeightRaw,
                scale: $toastConnectMediaScaleRaw,
                offsetX: $toastConnectMediaOffsetXRaw,
                offsetY: $toastConnectMediaOffsetYRaw
            )

            mediaEditorBlock(
                title: "断开素材",
                kind: .disconnect,
                path: toastDisconnectMediaPath,
                hasMedia: hasDisconnectMedia,
                tint: disconnectedColor,
                colorHex: $disconnectedColorHex,
                fallbackHex: BluetoothThemeDefaults.disconnectedColorHex,
                slogan: $disconnectedSlogan,
                fontName: $disconnectedFontName,
                fontSize: $disconnectedFontSizeRaw,
                width: $toastDisconnectMediaWidthRaw,
                height: $toastDisconnectMediaHeightRaw,
                scale: $toastDisconnectMediaScaleRaw,
                offsetX: $toastDisconnectMediaOffsetXRaw,
                offsetY: $toastDisconnectMediaOffsetYRaw
            )

            settingsGuideView
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.thinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(.quaternary, lineWidth: 1)
        )
    }

    private var performanceSettingsView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Toggle("自动刷新", isOn: $autoRefreshEnabled)

                Spacer()

                CommitIntTextField(
                    value: $refreshIntervalMs,
                    range: 100...600000,
                    width: 86,
                    placeholder: "1000"
                )

                Text("ms")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Stepper("", value: $refreshIntervalMs, in: 100...600000, step: 100)
                    .labelsHidden()
            }

            HStack(spacing: 12) {
                Toggle("深度扫描", isOn: $deepScanEnabled)

                Spacer()

                CommitIntTextField(
                    value: $deepScanIntervalSec,
                    range: 5...600,
                    width: 70,
                    placeholder: "10"
                )

                Text("秒")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Stepper("", value: $deepScanIntervalSec, in: 5...600, step: 5)
                    .labelsHidden()
            }

            HStack(spacing: 12) {
                Toggle("设置区播放 GIF", isOn: $menuPreviewGIFEnabled)

                Spacer()

                Toggle("轻量弹窗渲染", isOn: $lightweightRenderingEnabled)
            }
        }
        .font(.caption)
    }

    private var settingsGuideView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("说明书")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(.primary)

            VStack(alignment: .leading, spacing: 4) {
                Text("1. 自动刷新：用于持续检测蓝牙连接/断开；间隔越小，响应越快，但系统负载越高。")
                Text("2. 深度扫描：会调用 system_profiler 补全设备信息；如出现卡顿，建议关闭。")
                Text("3. 设置区播放 GIF：只影响菜单里的素材预览；右上角连接/断开弹窗仍会正常播放 GIF。")
                Text("4. 轻量弹窗渲染：开启后会减少毛玻璃和阴影效果，弹窗更流畅。")
                Text("5. 连接素材/断开素材：可分别选择图片或 GIF，也可分别调整宽度、高度、缩放和中心偏移。")
                Text("6. 字体：点击“选择字体...”会打开独立字体窗口；“系统默认”会切回默认；“应用上次”会恢复切换前字体。")
                Text("7. 颜色：点击“标题颜色”会打开独立颜色窗口；“恢复系统默认”会切回默认；“应用上次”会恢复切换前颜色。")
                Text("8. 数值输入：宽度、高度、缩放、中心 X、中心 Y 的输入框需要按 Enter 才会生效。")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: NSColor.controlBackgroundColor).opacity(0.55))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.quaternary, lineWidth: 1)
        )
    }

    private var connectedColor: Color {
        Color(hexString: connectedColorHex, fallback: Color(hexString: BluetoothThemeDefaults.connectedColorHex))
    }

    private var disconnectedColor: Color {
        Color(hexString: disconnectedColorHex, fallback: Color(hexString: BluetoothThemeDefaults.disconnectedColorHex))
    }

    private func mediaEditorBlock(
        title: String,
        kind: ToastMediaKind,
        path: String,
        hasMedia: Bool,
        tint: Color,
        colorHex: Binding<String>,
        fallbackHex: String,
        slogan: Binding<String>,
        fontName: Binding<String>,
        fontSize: Binding<Double>,
        width: Binding<Double>,
        height: Binding<Double>,
        scale: Binding<Double>,
        offsetX: Binding<Double>,
        offsetY: Binding<Double>
    ) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(tint)
                        .frame(width: 7, height: 7)

                    Text(title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button(hasMedia ? "更换图片/GIF" : "选择图片/GIF") {
                    selectToastMedia(kind: kind)
                }

                if hasMedia {
                    Button("清除") {
                        clearToastMedia(kind: kind)
                    }
                }
            }

            popupStyleControls(
                title: title,
                kind: kind,
                tint: tint,
                colorHex: colorHex,
                fallbackHex: fallbackHex,
                slogan: slogan,
                fontName: fontName,
                fontSize: fontSize
            )

            HStack(alignment: .center, spacing: 12) {
                ScaledMediaCanvasView(
                    filePath: path,
                    hasMedia: hasMedia,
                    tint: tint,
                    shouldAnimate: menuPreviewGIFEnabled,
                    widthRaw: width.wrappedValue,
                    heightRaw: height.wrappedValue,
                    scaleRaw: scale.wrappedValue,
                    offsetXRaw: offsetX.wrappedValue,
                    offsetYRaw: offsetY.wrappedValue,
                    placeholderSystemImage: "photo"
                )
                .layoutPriority(1)

                VStack(alignment: .leading, spacing: 7) {
                    sliderInputRow(
                        title: "宽度",
                        value: width,
                        range: ToastLayout.minMediaWidth...ToastLayout.maxMediaWidth,
                        step: 2,
                        fractionDigits: 0,
                        suffix: "px"
                    )

                    sliderInputRow(
                        title: "高度",
                        value: height,
                        range: ToastLayout.minMediaHeight...ToastLayout.maxMediaHeight,
                        step: 2,
                        fractionDigits: 0,
                        suffix: "px"
                    )

                    sliderInputRow(
                        title: "缩放",
                        value: scale,
                        range: ToastLayout.minMediaScale...ToastLayout.maxMediaScale,
                        step: 0.05,
                        fractionDigits: 2,
                        suffix: "x"
                    )

                    sliderInputRow(
                        title: "中心X",
                        value: offsetX,
                        range: ToastLayout.minMediaOffset...ToastLayout.maxMediaOffset,
                        step: 1,
                        fractionDigits: 0,
                        suffix: "px"
                    )

                    sliderInputRow(
                        title: "中心Y",
                        value: offsetY,
                        range: ToastLayout.minMediaOffset...ToastLayout.maxMediaOffset,
                        step: 1,
                        fractionDigits: 0,
                        suffix: "px"
                    )

                    Text("滑块实时生效；输入数值需按 Enter 生效")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(9)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(tint.opacity(0.18), lineWidth: 1)
        )
    }

    private func popupStyleControls(
        title: String,
        kind: ToastMediaKind,
        tint: Color,
        colorHex: Binding<String>,
        fallbackHex: String,
        slogan: Binding<String>,
        fontName: Binding<String>,
        fontSize: Binding<Double>
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                TopLevelColorPickerButton(
                    label: "标题颜色",
                    hexString: colorHex,
                    fallbackHex: fallbackHex,
                    title: "\(title)颜色"
                ) { newHex in
                    applyColorSelection(newHex, fallbackHex: fallbackHex, kind: kind, to: colorHex)
                }
                .frame(width: 118)

                TextField("弹窗标语", text: slogan)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)
                    .frame(width: 130)

                Text(colorHex.wrappedValue)
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 76, alignment: .leading)

                Button("应用上次") {
                    applyLastColor(kind: kind, to: colorHex)
                }
                .disabled(!canApplyLastColor(kind: kind, currentHex: colorHex.wrappedValue))

                Spacer()
            }

            HStack(spacing: 8) {
                Text("字体")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 38, alignment: .leading)

                Text(fontName.wrappedValue.isEmpty ? "系统默认" : fontName.wrappedValue)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(width: 112, alignment: .leading)

                Button("选择字体...") {
                    openFontPicker(
                        title: "\(title)字体",
                        kind: kind,
                        fontName: fontName,
                        slogan: slogan,
                        tint: tint
                    )
                }

                Button("系统默认") {
                    applyFontSelection("", kind: kind, to: fontName)
                }

                Button("应用上次") {
                    applyLastFont(kind: kind, to: fontName)
                }
                .disabled(!canApplyLastFont(kind: kind, currentFontName: fontName.wrappedValue))
            }

            HStack(spacing: 8) {
                Text("字号")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 38, alignment: .leading)

                Slider(
                    value: fontSize,
                    in: ToastLayout.minSloganFontSize...ToastLayout.maxSloganFontSize,
                    step: 1
                )
                .frame(minWidth: 120)

                CommitDoubleTextField(
                    value: fontSize,
                    range: ToastLayout.minSloganFontSize...ToastLayout.maxSloganFontSize,
                    fractionDigits: 0,
                    width: 58
                )

                Text("pt")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 20, alignment: .leading)

                Text("预览")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Text(slogan.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "弹窗标语" : slogan.wrappedValue)
                    .font(customSloganFont(fontName: fontName.wrappedValue, fontSize: fontSize.wrappedValue))
                    .foregroundStyle(tint)
                    .lineLimit(1)
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.thinMaterial)
        )
    }

    private func openFontPicker(
        title: String,
        kind: ToastMediaKind,
        fontName: Binding<String>,
        slogan: Binding<String>,
        tint: Color
    ) {
        let preview = slogan.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "弹窗标语预览 Bluetooth Popup 123"
            : slogan.wrappedValue

        FontPickerWindowManager.shared.show(
            title: title,
            initialFontName: fontName.wrappedValue,
            previewText: preview,
            tintColor: tint
        ) { selectedFontName in
            applyFontSelection(selectedFontName, kind: kind, to: fontName)
        }
    }

    private func normalizedFontName(_ rawValue: String) -> String {
        rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func applyFontSelection(_ newFontName: String, kind: ToastMediaKind, to fontName: Binding<String>) {
        let current = normalizedFontName(fontName.wrappedValue)
        let next = normalizedFontName(newFontName)

        guard current != next else {
            return
        }

        saveLastFontName(current, for: kind)
        fontName.wrappedValue = next
    }

    private func saveLastFontName(_ fontName: String, for kind: ToastMediaKind) {
        let normalized = normalizedFontName(fontName)

        switch kind {
        case .connect:
            lastConnectedToastFontName = normalized
            hasLastConnectedToastFontName = true

        case .disconnect:
            lastDisconnectedToastFontName = normalized
            hasLastDisconnectedToastFontName = true
        }
    }

    private func lastFontName(for kind: ToastMediaKind) -> String? {
        switch kind {
        case .connect:
            if hasLastConnectedToastFontName || !lastConnectedToastFontName.isEmpty {
                return normalizedFontName(lastConnectedToastFontName)
            }

        case .disconnect:
            if hasLastDisconnectedToastFontName || !lastDisconnectedToastFontName.isEmpty {
                return normalizedFontName(lastDisconnectedToastFontName)
            }
        }

        return nil
    }

    private func canApplyLastFont(kind: ToastMediaKind, currentFontName: String) -> Bool {
        guard let previous = lastFontName(for: kind) else {
            return false
        }

        return previous != normalizedFontName(currentFontName)
    }

    private func applyLastFont(kind: ToastMediaKind, to fontName: Binding<String>) {
        guard let previous = lastFontName(for: kind) else {
            return
        }

        let current = normalizedFontName(fontName.wrappedValue)

        guard previous != current else {
            return
        }

        saveLastFontName(current, for: kind)
        fontName.wrappedValue = previous
    }

    private func applyColorSelection(
        _ newColorHex: String,
        fallbackHex: String,
        kind: ToastMediaKind,
        to colorHex: Binding<String>
    ) {
        let current = normalizedHexString(colorHex.wrappedValue)
        let fallback = normalizedHexString(fallbackHex)
        let next = normalizedHexString(newColorHex).isEmpty ? fallback : normalizedHexString(newColorHex)

        guard !next.isEmpty else {
            return
        }

        guard current != next else {
            return
        }

        saveLastColorHex(current.isEmpty ? fallback : current, for: kind)
        colorHex.wrappedValue = next
    }

    private func saveLastColorHex(_ colorHex: String, for kind: ToastMediaKind) {
        let normalized = normalizedHexString(colorHex)

        guard !normalized.isEmpty else {
            return
        }

        switch kind {
        case .connect:
            lastConnectedToastColorHex = normalized
            hasLastConnectedToastColorHex = true

        case .disconnect:
            lastDisconnectedToastColorHex = normalized
            hasLastDisconnectedToastColorHex = true
        }
    }

    private func lastColorHex(for kind: ToastMediaKind) -> String? {
        switch kind {
        case .connect:
            let normalized = normalizedHexString(lastConnectedToastColorHex)

            if hasLastConnectedToastColorHex || !normalized.isEmpty {
                return normalized.isEmpty ? nil : normalized
            }

        case .disconnect:
            let normalized = normalizedHexString(lastDisconnectedToastColorHex)

            if hasLastDisconnectedToastColorHex || !normalized.isEmpty {
                return normalized.isEmpty ? nil : normalized
            }
        }

        return nil
    }

    private func canApplyLastColor(kind: ToastMediaKind, currentHex: String) -> Bool {
        guard let previous = lastColorHex(for: kind) else {
            return false
        }

        return previous != normalizedHexString(currentHex)
    }

    private func applyLastColor(kind: ToastMediaKind, to colorHex: Binding<String>) {
        guard let previous = lastColorHex(for: kind) else {
            return
        }

        let current = normalizedHexString(colorHex.wrappedValue)

        guard previous != current else {
            return
        }

        saveLastColorHex(current, for: kind)
        colorHex.wrappedValue = previous
    }

    private func normalizedHexString(_ rawValue: String) -> String {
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

    private func sliderInputRow(
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
        fractionDigits: Int,
        suffix: String
    ) -> some View {
        let clampedValue = Binding<Double>(
            get: {
                max(range.lowerBound, min(value.wrappedValue, range.upperBound))
            },
            set: { newValue in
                value.wrappedValue = max(range.lowerBound, min(newValue, range.upperBound))
            }
        )

        return HStack(spacing: 8) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 38, alignment: .leading)

            Slider(value: clampedValue, in: range, step: step)
                .frame(minWidth: 120)
                .controlSize(.regular)

            CommitDoubleTextField(
                value: clampedValue,
                range: range,
                fractionDigits: fractionDigits,
                width: fractionDigits == 0 ? 58 : 62
            )

            Text(suffix)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 20, alignment: .leading)
        }
    }

    private var deviceListView: some View {
        Group {
            if monitor.devices.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "antenna.radiowaves.left.and.right.slash")
                        .font(.title)
                        .foregroundStyle(.secondary)

                    Text("暂无蓝牙设备")
                        .font(.body)
                        .foregroundStyle(.secondary)

                    Text("请确认设备已配对，并点击刷新设备。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(monitor.devices) { device in
                            BluetoothDeviceRowView(device: device)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .transaction { transaction in
                    transaction.animation = nil
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footerView: some View {
        HStack(spacing: 10) {
            Button {
                monitor.refreshDevices(forceDeepScan: true, showRefreshing: true)
            } label: {
                Label("刷新设备", systemImage: "arrow.clockwise")
            }
            .keyboardShortcut("r")
            .disabled(monitor.isRefreshing)

            Spacer()

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Label("退出", systemImage: "power")
            }
        }
    }

    private enum ToastMediaKind {
        case connect
        case disconnect

        var filePrefix: String {
            switch self {
            case .connect:
                return "toast_connect_media"
            case .disconnect:
                return "toast_disconnect_media"
            }
        }

        var panelTitle: String {
            switch self {
            case .connect:
                return "选择连接弹窗图片或 GIF"
            case .disconnect:
                return "选择断开弹窗图片或 GIF"
            }
        }
    }

    private func currentToastMediaPath(kind: ToastMediaKind) -> String {
        switch kind {
        case .connect:
            return toastConnectMediaPath
        case .disconnect:
            return toastDisconnectMediaPath
        }
    }

    private func setToastMediaPath(_ path: String, kind: ToastMediaKind) {
        switch kind {
        case .connect:
            toastConnectMediaPath = path
        case .disconnect:
            toastDisconnectMediaPath = path
        }
    }

    private func selectToastMedia(kind: ToastMediaKind) {
        MediaPickerCoordinator.shared.pickImageOrGIF(title: kind.panelTitle) { sourceURL in
            if let sourceURL {
                saveSelectedToastMedia(from: sourceURL, kind: kind)
            }

            DispatchQueue.main.async {
                monitor.refreshDevices(forceDeepScan: false, showRefreshing: false)
            }
        }
    }

    private func saveSelectedToastMedia(from sourceURL: URL, kind: ToastMediaKind) {
        do {
            let fileManager = FileManager.default
            let appSupportURL = try appSupportDirectoryURL()
            let oldPath = currentToastMediaPath(kind: kind)
            let fileExtension = sourceURL.pathExtension.isEmpty ? "image" : sourceURL.pathExtension.lowercased()
            let uniqueFileName = "\(kind.filePrefix)_\(UUID().uuidString).\(fileExtension)"
            let destinationURL = appSupportURL.appendingPathComponent(uniqueFileName)

            if !oldPath.isEmpty, fileManager.fileExists(atPath: oldPath) {
                MediaImageCache.shared.remove(path: oldPath)
                try? fileManager.removeItem(atPath: oldPath)
            }

            try fileManager.copyItem(at: sourceURL, to: destinationURL)
            MediaImageCache.shared.preload(path: destinationURL.path)
            setToastMediaPath(destinationURL.path, kind: kind)
        } catch {
            print("选择弹窗素材失败：\(error)")
        }
    }

    private func clearToastMedia(kind: ToastMediaKind) {
        let path = currentToastMediaPath(kind: kind)

        setToastMediaPath("", kind: kind)

        if !path.isEmpty {
            MediaImageCache.shared.remove(path: path)
            try? FileManager.default.removeItem(atPath: path)
        }
    }

    private func appSupportDirectoryURL() throws -> URL {
        let fileManager = FileManager.default

        let baseURL = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )

        let appURL = baseURL.appendingPathComponent("BluetoothPopup", isDirectory: true)

        if !fileManager.fileExists(atPath: appURL.path) {
            try fileManager.createDirectory(at: appURL, withIntermediateDirectories: true)
        }

        return appURL
    }

    private func migrateLegacyToastMediaIfNeeded() {
        guard !legacyToastMediaPath.isEmpty else {
            return
        }

        guard FileManager.default.fileExists(atPath: legacyToastMediaPath) else {
            legacyToastMediaPath = ""
            return
        }

        if toastConnectMediaPath.isEmpty {
            toastConnectMediaPath = legacyToastMediaPath
            MediaImageCache.shared.preload(path: legacyToastMediaPath)
        }

        if toastDisconnectMediaPath.isEmpty {
            toastDisconnectMediaPath = legacyToastMediaPath
            MediaImageCache.shared.preload(path: legacyToastMediaPath)
        }
    }

    private func storedDoubleExists(forKey key: String) -> Bool {
        UserDefaults.standard.object(forKey: key) != nil
    }

    private func migrateLegacyMediaSizeIfNeeded() {
        if !storedDoubleExists(forKey: "toastConnectMediaWidth") {
            toastConnectMediaWidthRaw = legacyToastMediaWidthRaw
        }

        if !storedDoubleExists(forKey: "toastConnectMediaHeight") {
            toastConnectMediaHeightRaw = legacyToastMediaHeightRaw
        }

        if !storedDoubleExists(forKey: "toastDisconnectMediaWidth") {
            toastDisconnectMediaWidthRaw = legacyToastMediaWidthRaw
        }

        if !storedDoubleExists(forKey: "toastDisconnectMediaHeight") {
            toastDisconnectMediaHeightRaw = legacyToastMediaHeightRaw
        }

        if !storedDoubleExists(forKey: "toastConnectMediaScale") {
            toastConnectMediaScaleRaw = ToastLayout.defaultMediaScale
        }

        if !storedDoubleExists(forKey: "toastDisconnectMediaScale") {
            toastDisconnectMediaScaleRaw = ToastLayout.defaultMediaScale
        }

        if !storedDoubleExists(forKey: "toastConnectMediaOffsetX") {
            toastConnectMediaOffsetXRaw = ToastLayout.defaultMediaOffset
        }

        if !storedDoubleExists(forKey: "toastConnectMediaOffsetY") {
            toastConnectMediaOffsetYRaw = ToastLayout.defaultMediaOffset
        }

        if !storedDoubleExists(forKey: "toastDisconnectMediaOffsetX") {
            toastDisconnectMediaOffsetXRaw = ToastLayout.defaultMediaOffset
        }

        if !storedDoubleExists(forKey: "toastDisconnectMediaOffsetY") {
            toastDisconnectMediaOffsetYRaw = ToastLayout.defaultMediaOffset
        }
    }

    private func normalizeRefreshIntervalIfNeeded() {
        let normalizedValue = max(100, min(refreshIntervalMs, 600000))

        if refreshIntervalMs != normalizedValue {
            refreshIntervalMs = normalizedValue
        }
    }

    private func normalizeDeepScanIntervalIfNeeded() {
        let normalizedValue = max(5, min(deepScanIntervalSec, 600))

        if deepScanIntervalSec != normalizedValue {
            deepScanIntervalSec = normalizedValue
        }
    }

    private func normalizeToastMediaSettingsIfNeeded() {
        let normalizedConnectWidth = Double(ToastLayout.mediaWidth(from: toastConnectMediaWidthRaw))
        let normalizedConnectHeight = Double(ToastLayout.mediaHeight(from: toastConnectMediaHeightRaw))
        let normalizedConnectScale = Double(ToastLayout.mediaScale(from: toastConnectMediaScaleRaw))
        let normalizedConnectOffsetX = Double(ToastLayout.mediaOffset(from: toastConnectMediaOffsetXRaw))
        let normalizedConnectOffsetY = Double(ToastLayout.mediaOffset(from: toastConnectMediaOffsetYRaw))

        let normalizedDisconnectWidth = Double(ToastLayout.mediaWidth(from: toastDisconnectMediaWidthRaw))
        let normalizedDisconnectHeight = Double(ToastLayout.mediaHeight(from: toastDisconnectMediaHeightRaw))
        let normalizedDisconnectScale = Double(ToastLayout.mediaScale(from: toastDisconnectMediaScaleRaw))
        let normalizedDisconnectOffsetX = Double(ToastLayout.mediaOffset(from: toastDisconnectMediaOffsetXRaw))
        let normalizedDisconnectOffsetY = Double(ToastLayout.mediaOffset(from: toastDisconnectMediaOffsetYRaw))

        if toastConnectMediaWidthRaw != normalizedConnectWidth {
            toastConnectMediaWidthRaw = normalizedConnectWidth
        }

        if toastConnectMediaHeightRaw != normalizedConnectHeight {
            toastConnectMediaHeightRaw = normalizedConnectHeight
        }

        if toastConnectMediaScaleRaw != normalizedConnectScale {
            toastConnectMediaScaleRaw = normalizedConnectScale
        }

        if toastConnectMediaOffsetXRaw != normalizedConnectOffsetX {
            toastConnectMediaOffsetXRaw = normalizedConnectOffsetX
        }

        if toastConnectMediaOffsetYRaw != normalizedConnectOffsetY {
            toastConnectMediaOffsetYRaw = normalizedConnectOffsetY
        }

        if toastDisconnectMediaWidthRaw != normalizedDisconnectWidth {
            toastDisconnectMediaWidthRaw = normalizedDisconnectWidth
        }

        if toastDisconnectMediaHeightRaw != normalizedDisconnectHeight {
            toastDisconnectMediaHeightRaw = normalizedDisconnectHeight
        }

        if toastDisconnectMediaScaleRaw != normalizedDisconnectScale {
            toastDisconnectMediaScaleRaw = normalizedDisconnectScale
        }

        if toastDisconnectMediaOffsetXRaw != normalizedDisconnectOffsetX {
            toastDisconnectMediaOffsetXRaw = normalizedDisconnectOffsetX
        }

        if toastDisconnectMediaOffsetYRaw != normalizedDisconnectOffsetY {
            toastDisconnectMediaOffsetYRaw = normalizedDisconnectOffsetY
        }
    }

    private func normalizeThemeSettingsIfNeeded() {
        let normalizedConnectedFontSize = Double(ToastLayout.sloganFontSize(from: connectedFontSizeRaw))
        let normalizedDisconnectedFontSize = Double(ToastLayout.sloganFontSize(from: disconnectedFontSizeRaw))

        if connectedFontSizeRaw != normalizedConnectedFontSize {
            connectedFontSizeRaw = normalizedConnectedFontSize
        }

        if disconnectedFontSizeRaw != normalizedDisconnectedFontSize {
            disconnectedFontSizeRaw = normalizedDisconnectedFontSize
        }

        if connectedSlogan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            connectedSlogan = BluetoothThemeDefaults.connectedSlogan
        }

        if disconnectedSlogan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            disconnectedSlogan = BluetoothThemeDefaults.disconnectedSlogan
        }
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 单个蓝牙设备行。
struct BluetoothDeviceRowView: View {
    let device: BluetoothDeviceState

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            statusDot

            VStack(alignment: .leading, spacing: 3) {
                Text(device.name)
                    .font(.body)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Text(device.displayAddress)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 8)

            statusBadge
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.thinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(.quaternary, lineWidth: 1)
        )
    }

    private var statusDot: some View {
        Circle()
            .frame(width: 9, height: 9)
            .foregroundStyle(device.isConnected ? .green : .gray)
    }

    private var statusBadge: some View {
        Text(device.isConnected ? "已连接" : "未连接")
            .font(.caption)
            .fontWeight(.medium)
            .foregroundStyle(device.isConnected ? .green : .secondary)
            .padding(.vertical, 3)
            .padding(.horizontal, 7)
            .background(
                Capsule()
                    .fill(device.isConnected ? Color.green.opacity(0.12) : Color.gray.opacity(0.12))
            )
    }
}
// =========== newADD end ========


@main
struct BluetoothPopupApp: App {
    @StateObject private var monitor = BluetoothMonitor()

    var body: some Scene {
        MenuBarExtra("蓝牙弹窗", systemImage: "dot.radiowaves.left.and.right") {
            BluetoothMenuContentView(monitor: monitor)
                .onAppear {
                    monitor.onDeviceEvent = { event in
                        FloatingToastWindowManager.shared.show(event: event)
                    }
                }
        }
        .menuBarExtraStyle(.window)
    }
}

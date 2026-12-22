//
//  BluetoothMenuContentView.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只负责菜单栏主设置界面。
//  2. 设备扫描逻辑在 BluetoothMonitor.swift。
//  3. 弹窗显示逻辑在 ToastViews.swift 和 FloatingToastWindowManager.swift。
//  4. 修改后先 Command + B 检查编译。
//

import SwiftUI
import AppKit
import Foundation
import Combine

/// 菜单关闭后 SwiftUI 仍保留视图。只转发可见时的变化，重新显示时读取最新快照。
private final class MenuUpdates: ObservableObject {
    let objectWillChange = ObservableObjectPublisher()
    weak var window: NSWindow?

    func refreshIfVisible() {
        if window?.occlusionState.contains(.visible) == true {
            objectWillChange.send()
        }
    }
}

private struct MenuWindowReader: NSViewRepresentable {
    let updates: MenuUpdates

    final class Reader: NSView {
        weak var updates: MenuUpdates?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            updates?.window = window
        }
    }

    func makeNSView(context: Context) -> Reader {
        let reader = Reader()
        reader.updates = updates
        return reader
    }

    func updateNSView(_ nsView: Reader, context: Context) {}
}


// ======== newADD start======
/// 菜单栏弹窗主界面。
struct BluetoothMenuContentView: View {
    let monitor: BluetoothMonitor
    @StateObject private var menuUpdates = MenuUpdates()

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
        .background(MenuWindowReader(updates: menuUpdates).allowsHitTesting(false))
        .onReceive(monitor.objectWillChange) { _ in
            menuUpdates.refreshIfVisible()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification)) { notification in
            guard let window = notification.object as? NSWindow, window === menuUpdates.window else { return }
            menuUpdates.refreshIfVisible()
        }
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


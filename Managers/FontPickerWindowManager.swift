//
//  FontPickerWindowManager.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只负责字体选择窗口。
//  2. FontCatalog 负责读取系统可用字体。
//  3. FontPickerWindowManager.shared.show(...) 用于打开字体选择窗口。
//  4. FontPickerPanelView 是字体选择窗口内容。
//  5. 修改后先 Command + B 检查编译。
//

import SwiftUI
import AppKit
import Foundation
import CoreText


// ======== newADD start======
/// 系统字体目录。
///
/// 详细说明：
/// - 使用 CoreText 读取系统全部可用 PostScript 字体名；
/// - postScriptFontNames 保存完整字体列表；
/// - commonFontNames 保存常用字体列表，用于未搜索时减少列表渲染负担。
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


/// 独立字体选择窗口。
///
/// 详细说明：
/// - 使用 NSPanel 创建独立浮动窗口；
/// - 避免在菜单栏窗口里直接渲染大量字体造成卡顿；
/// - 用户点击“应用”后，通过 onApply 把字体名回传给外部。
final class FontPickerWindowManager {
    static let shared = FontPickerWindowManager()

    private var panel: NSPanel?

    private init() {}

    /// 打开字体选择窗口。
    ///
    /// Args:
    /// - title: 窗口标题。
    /// - initialFontName: 当前字体名，空字符串表示系统默认。
    /// - previewText: 预览文本。
    /// - tintColor: 预览颜色。
    /// - onApply: 用户点击应用后的回调。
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

    /// 关闭字体选择窗口。
    func close() {
        panel?.orderOut(nil)
        panel = nil
    }
}


/// 自定义字体选择面板 View。
///
/// 详细说明：
/// - 搜索框使用 postScriptFontNames 搜索系统全部字体；
/// - 未搜索时默认显示 commonFontNames，避免一次性渲染所有字体造成菜单卡顿；
/// - selectedFontName 为空字符串时表示“系统默认”。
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

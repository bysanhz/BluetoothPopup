//
//  ToastViews.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只负责右上角连接/断开弹窗的 SwiftUI 显示。
//  2. FloatingToastWindowManager 负责创建窗口。
//  3. FloatingToastView 和 FloatingToastCardView 负责窗口内部 UI。
//  4. 修改后先 Command + B 检查编译。
//

import SwiftUI
import AppKit


// ======== newADD start======
/// 默认动画图标。
///
/// 详细说明：
/// - 当用户没有设置自定义连接/断开图片或 GIF 时使用；
/// - symbolName 控制系统图标；
/// - tintColor 控制图标和背景的主题色。
struct DefaultToastAnimatedIconView: View {
    let symbolName: String
    let tintColor: Color

    var body: some View {
        ZStack {
            Circle()
                .fill(tintColor.opacity(0.14))
                .frame(width: 50, height: 50)

            Image(systemName: symbolName)
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(tintColor)
        }
    }
}


/// 浮动动画弹窗根 View。
///
/// 详细说明：
/// - 观察 FloatingToastModel；
/// - 根据 model.isVisible 控制弹窗淡入、缩放、位移动画；
/// - 内部真正显示内容的是 FloatingToastCardView。
struct FloatingToastView: View {
    @ObservedObject var model: FloatingToastModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("toastCorner") private var corner = ToastCorner.topRight
    @AppStorage("toastShowAddress") private var showAddress = false
    @AppStorage("connectedFontSize") private var connectedSize = 17.0
    @AppStorage("disconnectedFontSize") private var disconnectedSize = 17.0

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
        ToastLayout.toastHeight(from: currentMediaHeightRaw, fontSize: model.event.isConnected ? connectedSize : disconnectedSize, showAddress: showAddress)
    }

    var body: some View {
        let leading = corner == .topLeft || corner == .bottomLeft
        let shift: CGFloat = model.isVisible || reduceMotion ? 0 : (leading ? -14 : 14)
        FloatingToastCardView(event: model.event)
            .frame(width: toastWidth, height: toastHeight)
            .opacity(model.isVisible ? 1 : 0)
            .scaleEffect(model.isVisible || reduceMotion ? 1 : 0.966, anchor: leading ? .leading : .trailing)
            .offset(x: shift)
            .padding(ToastLayout.panelInset)
    }
}

/// 透明面板使用窗口背后的内容做模糊，轻量模式完全跳过这个视图。
private struct ToastGlass: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let glass = NSVisualEffectView()
        glass.material = .popover
        glass.blendingMode = .behindWindow
        glass.state = .active
        glass.wantsLayer = true
        glass.layer?.cornerRadius = 20
        glass.layer?.cornerCurve = .continuous
        glass.layer?.masksToBounds = true
        return glass
    }
    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

/// 浮动动画卡片 View。
///
/// 详细说明：
/// - 根据连接/断开状态读取对应图片、颜色、标语、字体；
/// - 有自定义素材时显示 ScaledMediaCanvasView；
/// - 没有自定义素材时显示 DefaultToastAnimatedIconView；
/// - 标语使用自选主题色，设备名和可选地址跟随系统对比度。
struct FloatingToastCardView: View {
    let event: BluetoothDeviceEvent
    var animateMedia = true
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(DeviceToastLibrary.storageKey) private var deviceData = Data()
    @AppStorage("toastShowAddress") private var showAddress = false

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

    private var deviceContent: DeviceToastContent {
        guard !event.globalPreview, !deviceData.isEmpty,
              let library = try? DeviceToastLibrary.read(deviceData) else { return .init() }
        return library.content(for: event)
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

    private var currentFontName: String {
        event.isConnected ? connectedFontName : disconnectedFontName
    }

    private var currentFontSize: Double {
        event.isConnected ? connectedFontSizeRaw : disconnectedFontSizeRaw
    }

    private var deviceNameFontSize: Double {
        min(18, max(12, currentFontSize * 0.8))
    }

    private var addressFontSize: Double {
        min(13, max(10, currentFontSize * 0.62))
    }

    private var toastWidth: CGFloat {
        ToastLayout.toastWidth(from: currentMediaWidthRaw)
    }

    private var toastHeight: CGFloat {
        ToastLayout.toastHeight(from: currentMediaHeightRaw, fontSize: currentFontSize, showAddress: showAddress)
    }

    var body: some View {
        let content = deviceContent
        let path = content.media(global: event.isConnected ? toastConnectMediaPath : toastDisconnectMediaPath)
        let message = content.text(global: event.isConnected ? connectedSlogan : disconnectedSlogan,
                                   fallback: event.defaultStateText)
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        HStack(spacing: 10) {
            mediaView(path: path)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: event.isConnected ? "checkmark.circle.fill" : "minus.circle.fill")
                        .font(.system(size: min(20, max(12, currentFontSize * 0.85)), weight: .semibold))
                        .accessibilityLabel(event.defaultStateText)
                    Text(message)
                        .font(customSloganFont(fontName: currentFontName, fontSize: currentFontSize))
                        .minimumScaleFactor(0.73).lineLimit(1)
                }.foregroundStyle(currentTintColor)
                Text(event.deviceName)
                    .font(.system(size: deviceNameFontSize, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1).truncationMode(.middle)
                if showAddress {
                    Text(event.displayAddress)
                        .font(.system(size: addressFontSize, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1).truncationMode(.middle)
                }
            }
            .frame(width: ToastLayout.textWidth, alignment: .leading)
            Spacer(minLength: 0)
        }
        .padding(.leading, 8).padding(.trailing, 10).padding(.vertical, 8)
        .frame(width: toastWidth, height: toastHeight)
        .background {
            ZStack {
                if lightweightRenderingEnabled || reduceTransparency {
                    Color(nsColor: .windowBackgroundColor).opacity(reduceTransparency ? 1 : 0.965)
                } else {
                    ToastGlass()
                    Color(nsColor: .windowBackgroundColor).opacity(0.23)
                }
                LinearGradient(colors: [currentTintColor.opacity(colorScheme == .dark ? 0.13 : 0.085), .clear],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(.primary.opacity(colorScheme == .dark ? 0.12 : 0.065), lineWidth: 0.7))
        .shadow(color: lightweightRenderingEnabled ? .clear : .black.opacity(0.15), radius: 7, y: 3)
    }

    private func mediaView(path: String) -> some View {
        Group {
            if !path.isEmpty && FileManager.default.fileExists(atPath: path) {
                ScaledMediaCanvasView(
                    filePath: path,
                    hasMedia: true,
                    tint: currentTintColor,
                    shouldAnimate: animateMedia,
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

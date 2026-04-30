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
                .frame(width: 42, height: 42)

            Image(systemName: symbolName)
                .font(.system(size: 21, weight: .semibold))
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


/// 浮动动画卡片 View。
///
/// 详细说明：
/// - 根据连接/断开状态读取对应图片、颜色、标语、字体；
/// - 有自定义素材时显示 ScaledMediaCanvasView；
/// - 没有自定义素材时显示 DefaultToastAnimatedIconView；
/// - 弹窗里的标语、设备名、地址统一使用用户设置的颜色和字体。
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

//
//  ScaledMediaCanvasView.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只负责在固定素材画布里显示图片/GIF。
//  2. 支持素材宽度、高度、缩放因子、中心 X 偏移、中心 Y 偏移。
//  3. hasMedia 为 false 时显示占位图标。
//  4. 修改后先 Command + B 检查编译。
//

import SwiftUI


// ======== newADD start======
/// 在固定素材画布中显示图片/GIF，并应用缩放因子和中心偏移。
///
/// 详细说明：
/// - canvasWidth / canvasHeight 决定外层透明画布大小；
/// - scale 控制素材在画布内的缩放；
/// - offsetX / offsetY 控制素材中心位置；
/// - 超出画布的部分会被 clipShape 裁剪；
/// - 没有自定义素材时显示系统占位图标。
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

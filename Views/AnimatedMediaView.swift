//
//  AnimatedMediaView.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只负责把 NSImageView 包装成 SwiftUI View。
//  2. AnimatedMediaView 用于显示图片或 GIF。
//  3. shouldAnimate 为 true 时，GIF 会尝试播放动画。
//  4. 修改后先 Command + B 检查编译。
//

import SwiftUI
import AppKit


/// MenuBarExtra 收起时仍可能保留整个视图。依据实际窗口可见性暂停动画，
/// 不改变用户的 GIF 开关，也不依赖 SwiftUI 何时释放菜单。
final class WindowAwareImageView: NSImageView {
    var wantsAnimation = false {
        didSet { updateAnimation() }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let center = NotificationCenter.default
        center.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        if let window {
            center.addObserver(self, selector: #selector(updateAnimation),
                               name: NSWindow.didChangeOcclusionStateNotification, object: window)
        }
        updateAnimation()
    }

    override func viewDidHide() {
        super.viewDidHide()
        animates = false
    }

    override func viewDidUnhide() {
        super.viewDidUnhide()
        updateAnimation()
    }

    @objc private func updateAnimation() {
        let active = wantsAnimation && !isHiddenOrHasHiddenAncestor
            && window?.occlusionState.contains(.visible) == true
        if animates != active { animates = active }
    }
}

/// 支持 GIF 动画的 NSImageView 包装。
///
/// 详细说明：
/// - NSImageView 本身支持 GIF 动画播放；
/// - 这里用 NSViewRepresentable 把 AppKit 的 NSImageView 包装给 SwiftUI 使用；
/// - shouldAnimate == true 时使用 freshAnimatedImage，避免复用缓存 GIF 状态；
/// - shouldAnimate == false 时使用 staticPreviewImage，适合菜单设置区静态预览。
struct AnimatedMediaView: NSViewRepresentable {
    let filePath: String
    let shouldAnimate: Bool

    final class Coordinator {
        var lastFilePath: String = ""
        var lastShouldAnimate: Bool = false
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    // SwiftUI 给出画布缩放后的尺寸。避免 NSImageView 按原图尺寸撑开布局。
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: WindowAwareImageView, context: Context) -> CGSize? {
        guard let width = proposal.width, let height = proposal.height,
              width.isFinite, height.isFinite else { return nil }
        return CGSize(width: width, height: height)
    }

    func makeNSView(context: Context) -> WindowAwareImageView {
        let imageView = WindowAwareImageView(frame: .zero)
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.imageAlignment = .alignCenter
        imageView.animates = false
        imageView.wantsLayer = true
        imageView.layer?.masksToBounds = true
        return imageView
    }

    func updateNSView(_ imageView: WindowAwareImageView, context: Context) {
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

        imageView.wantsAnimation = shouldAnimate
    }

    static func dismantleNSView(_ nsView: WindowAwareImageView, coordinator: Coordinator) {
        nsView.wantsAnimation = false
        nsView.image = nil
    }
}

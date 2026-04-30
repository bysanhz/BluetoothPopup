//
//  MediaPickerCoordinator.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只负责打开图片/GIF 文件选择器。
//  2. pickImageOrGIF(title:completion:) 会弹出 NSOpenPanel。
//  3. 选择文件后通过 completion 返回 URL；取消则返回 nil。
//  4. 修改后先 Command + B 检查编译。
//

import AppKit
import Foundation
import UniformTypeIdentifiers


// ======== newADD start======
/// 独立文件选择器管理器。
///
/// 详细说明：
/// - 用 NSOpenPanel 打开图片/GIF 选择器；
/// - 不使用 SwiftUI sheet，避免菜单栏 App 中 sheet 被遮挡或自动消失；
/// - retainedPanel 用来强引用面板，避免用户还没点 Open/Cancel 面板就被释放。
final class MediaPickerCoordinator {
    static let shared = MediaPickerCoordinator()

    private var retainedPanel: NSOpenPanel?

    private init() {}

    /// 打开图片或 GIF 选择器。
    ///
    /// 详细说明：
    /// - title 会显示在文件选择窗口标题中；
    /// - completion 在用户点击 Open 或 Cancel 后调用；
    /// - 如果用户选择文件，返回文件 URL；
    /// - 如果用户取消，返回 nil。
    ///
    /// Args:
    /// - title: 文件选择器标题。
    /// - completion: 文件选择完成后的回调。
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

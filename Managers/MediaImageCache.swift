//
//  MediaImageCache.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只负责图片/GIF 的加载与缓存。
//  2. staticPreviewImage(for:) 用于菜单设置区静态预览。
//  3. freshAnimatedImage(for:) 用于真实弹窗播放 GIF。
//  4. 修改后先 Command + B 检查编译。
//

import AppKit
import Foundation


// ======== newADD start======
/// 素材图片/GIF 缓存。
///
/// 详细说明：
/// - 静态预览使用缓存，避免菜单界面重复从磁盘加载图片；
/// - 真实弹窗播放 GIF 时使用 freshAnimatedImage，每次创建新的 NSImage；
/// - 这样可以避免菜单预览和右上角弹窗共用同一个 GIF 动画状态，减少弹窗 GIF 跳帧。
final class MediaImageCache {
    static let shared = MediaImageCache()

    private let staticPreviewCache = NSCache<NSString, NSImage>()

    private init() {}

    /// 静态预览用：可缓存。
    ///
    /// 详细说明：
    /// - 如果缓存中已经存在对应图片，直接返回缓存；
    /// - 如果缓存中没有，就从磁盘读取；
    /// - 读取成功后放入 NSCache，方便下次复用。
    ///
    /// Args:
    /// - path: 图片或 GIF 文件路径。
    ///
    /// Returns:
    /// - 成功时返回 NSImage；失败时返回 nil。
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

    /// 动画弹窗用：每次创建新的 NSImage。
    ///
    /// 详细说明：
    /// - 不复用缓存里的 NSImage；
    /// - 避免菜单预览和真实弹窗共享同一个 GIF 动画状态；
    /// - 对右上角弹窗播放 GIF 更稳定。
    ///
    /// Args:
    /// - path: 图片或 GIF 文件路径。
    ///
    /// Returns:
    /// - 成功时返回新的 NSImage；失败时返回 nil。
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
    ///
    /// Args:
    /// - path: 图片或 GIF 文件路径。
    ///
    /// Returns:
    /// - 成功时返回 NSImage；失败时返回 nil。
    func image(for path: String) -> NSImage? {
        staticPreviewImage(for: path)
    }

    /// 预加载图片到静态缓存。
    ///
    /// Args:
    /// - path: 图片或 GIF 文件路径。
    func preload(path: String) {
        _ = staticPreviewImage(for: path)
    }

    /// 从缓存中移除指定路径的图片。
    ///
    /// Args:
    /// - path: 图片或 GIF 文件路径。
    func remove(path: String) {
        staticPreviewCache.removeObject(forKey: path as NSString)
    }
}
// =========== newADD end ========

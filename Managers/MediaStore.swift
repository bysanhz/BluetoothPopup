import Foundation
import ImageIO

enum MediaStore {
    static func directory() throws -> URL {
        let base = try FileManager.default.url(for: .applicationSupportDirectory,
            in: .userDomainMask, appropriateFor: nil, create: true)
        return base.appendingPathComponent("BluetoothPopup", isDirectory: true)
    }

    /// 先复制并验证，再交给调用方切换路径；失败时原素材保持可用。
    static func importImage(from source: URL, prefix: String, into root: URL? = nil) throws -> URL {
        guard ["toast_connect_media", "toast_disconnect_media"].contains(prefix), source.isFileURL else {
            throw failure("不支持的素材来源。")
        }
        let accessing = source.startAccessingSecurityScopedResource()
        defer { if accessing { source.stopAccessingSecurityScopedResource() } }
        let values = try source.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true,
              let size = values.fileSize, size > 0, size <= 25 * 1024 * 1024 else {
            throw failure("请选择不超过 25 MB 的普通图片或 GIF 文件。")
        }
        let folder = try root ?? directory()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let ext = source.pathExtension.lowercased()
        guard ext.isEmpty || ext.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else {
            throw failure("文件扩展名无效。")
        }
        let destination = folder.appendingPathComponent("\(prefix)_\(UUID().uuidString).\(ext.isEmpty ? "image" : ext)")
        do {
            try FileManager.default.copyItem(at: source, to: destination)
            try validateImage(at: destination)
            return destination
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }

    static func validateImage(at url: URL) throws {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, options) else {
            throw failure("无法读取图片，请选择有效的图片或 GIF。")
        }
        let count = CGImageSourceGetCount(source)
        guard count > 0, count <= 500 else { throw failure("动画帧数过多（最多 500 帧）。") }
        var totalPixels: Double = 0
        for index in 0..<count {
            guard let properties = CGImageSourceCopyPropertiesAtIndex(source, index, options) as? [CFString: Any],
                  let width = properties[kCGImagePropertyPixelWidth] as? NSNumber,
                  let height = properties[kCGImagePropertyPixelHeight] as? NSNumber else {
                throw failure("图片数据不完整。")
            }
            let pixels = width.doubleValue * height.doubleValue
            totalPixels += pixels
            guard pixels > 0, pixels <= 16_000_000, totalPixels <= 64_000_000 else {
                throw failure("图片分辨率或动画总像素过大，请缩小后导入。")
            }
        }
    }

    /// 绝不按任意配置路径删除文件，只允许删除本应用生成的素材。
    static func removeOwnedImage(at path: String, in root: URL? = nil) throws {
        let url = URL(fileURLWithPath: path).standardizedFileURL
        let folder = try (root ?? directory()).standardizedFileURL
        let pattern = #"^toast_(connect|disconnect)_media_[0-9A-Fa-f-]{36}\.[A-Za-z0-9]+$"#
        guard url.deletingLastPathComponent() == folder,
              url.resolvingSymlinksInPath().deletingLastPathComponent() == folder.resolvingSymlinksInPath(),
              url.lastPathComponent.range(of: pattern, options: .regularExpression) != nil else { return }
        guard FileManager.default.fileExists(atPath: path) else { return }
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true else { return }
        try FileManager.default.removeItem(at: url)
    }

    private static func failure(_ message: String) -> NSError {
        NSError(domain: "BluetoothPopup.Media", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}

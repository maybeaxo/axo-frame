import AppKit
import FrameCore
import ImageIO

/// Serial decoding keeps a wall of thumbnails from allocating many full-size images at once.
actor Rasterizer {
    static let shared = Rasterizer()

    func png(_ frame: Frame, folder: URL) -> Data? {
        guard let bitmap = image(frame, folder: folder, maxPixels: nil) else { return nil }
        return NSBitmapImageRep(cgImage: bitmap).representation(using: .png, properties: [:])
    }

    func image(_ frame: Frame, folder: URL, maxPixels: Int?) -> CGImage? {
        guard !Task.isCancelled, let data = try? Inbox.read(frame, in: folder),
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let w = info[kCGImagePropertyPixelWidth] as? Double,
              let h = info[kCGImagePropertyPixelHeight] as? Double,
              w > 0, h > 0, max(w, h) <= 32_768,
              w * h <= (maxPixels == nil ? 25_000_000 : 64_000_000),
              !Task.isCancelled else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels ?? Int(max(w, h)),
            kCGImageSourceShouldCacheImmediately: true
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

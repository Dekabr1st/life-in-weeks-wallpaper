import AppKit
import CoreImage
import ImageIO

enum Photo {
    static func decode(_ file: URL) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil) else {
            throw Failure(tr("Файл недоступен или формат не распознан.", "File unavailable or format not recognized."))
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 4096
        ]
        let index = CGImageSourceGetPrimaryImageIndex(source)
        if let image = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary),
           let result = normalized(image) { return result }
        if let ci = CIImage(contentsOf: file, options: [.applyOrientationProperty: true]) {
            let edge = max(ci.extent.width, ci.extent.height)
            if edge.isFinite && edge > 0 {
                let scale = min(1, 4096 / edge)
                let small = ci.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
                if let image = CIContext(options: [.useSoftwareRenderer: true]).createCGImage(small, from: small.extent),
                   let result = normalized(image) { return result }
            }
        }
        throw Failure(tr("Не удалось получить видимое изображение. Откройте файл в «Просмотре» и экспортируйте в JPEG или PNG.", "No visible image found. Open the file in Preview and export it as JPEG or PNG."))
    }

    private static func normalized(_ image: CGImage) -> CGImage? {
        let w = image.width, h = image.height
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                  bytesPerRow: w*4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let raw = ctx.data else { return nil }
        let rect = CGRect(x: 0, y: 0, width: w, height: h)
        ctx.clear(rect)
        ctx.draw(image, in: rect)
        let bytes = raw.assumingMemoryBound(to: UInt8.self)
        for offset in stride(from: 3, to: w*h*4, by: 4) where bytes[offset] != 0 {
            return ctx.makeImage()
        }
        return nil
    }
}

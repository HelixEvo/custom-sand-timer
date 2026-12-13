import Foundation
import ImageIO
import PhotosUI
import SwiftUI
import UIKit

enum PhotoStore {
    private static let directory = URL.applicationSupportDirectory
        .appending(path: "Backgrounds", directoryHint: .isDirectory)

    private static func url(for id: UUID) -> URL {
        directory.appending(path: id.uuidString + ".jpg")
    }

    static func prepare(_ item: PhotosPickerItem) async throws -> Data {
        guard let data = try await item.loadTransferable(type: Data.self) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try Task.checkCancellation()

        // Apply the camera orientation during downsampling, before decoding a full-size photo.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 3072
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(
                source, CGImageSourceGetPrimaryImageIndex(source), options as CFDictionary
              ),
              let context = CGContext(
                data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              ) else {
            throw CocoaError(.fileReadCorruptFile)
        }

        // Flatten transparent images on white and re-encode pixels only, dropping EXIF and GPS.
        let bounds = CGRect(x: 0, y: 0, width: CGFloat(image.width), height: CGFloat(image.height))
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(bounds)
        context.draw(image, in: bounds)
        try Task.checkCancellation()
        guard let pixels = context.makeImage(),
              let jpeg = UIImage(cgImage: pixels).jpegData(compressionQuality: 0.9) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return jpeg
    }

    static func save(_ data: Data, id: UUID) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: url(for: id), options: .atomic)
    }

    static func load(id: UUID, thumbnail: Bool) async -> UIImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: thumbnail ? 640 : 3072,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard !Task.isCancelled,
              let source = CGImageSourceCreateWithURL(url(for: id) as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }

    static func remove(id: UUID) {
        try? FileManager.default.removeItem(at: url(for: id))
    }
}

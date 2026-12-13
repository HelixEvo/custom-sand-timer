import Foundation
import ImageIO
import UIKit
#if !WIDGET_EXTENSION
import WidgetKit
#endif

enum WidgetArtwork {
    private static var directory: URL? {
        TimerStorage.containerURL?.appending(path: "WidgetPhoto", directoryHint: .isDirectory)
    }

    // An old timeline can only request its own photo, never a newer timer's picture.
    private static func photoURL(_ id: UUID) -> URL? {
        directory?.appending(path: id.uuidString + ".jpg")
    }

    #if WIDGET_EXTENSION
    static func image(for backdrop: Backdrop, maxPixels: Int) -> UIImage? {
        let url: URL?
        switch backdrop {
        case let .illustration(scene):
            url = Bundle.main.url(forResource: scene.rawValue, withExtension: "jpg")
        case let .photo(id):
            url = photoURL(id)
        }

        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard maxPixels > 0, let url,
              let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }
    #else
    @MainActor private static var export: Task<Void, Never>?

    @MainActor static func syncPhoto(id: UUID?) {
        export?.cancel()
        guard let directory else { return }

        let files = FileManager.default
        let destination = id.flatMap(photoURL)
        let existing = (try? files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        for file in existing where file.lastPathComponent != destination?.lastPathComponent {
            try? files.removeItem(at: file)
        }
        guard let id, let destination, !files.fileExists(atPath: destination.path) else { return }

        export = Task {
            // No suspension between the cancellation check and publishing the atomic file.
            guard let jpeg = await thumbnail(id), !Task.isCancelled else { return }
            do {
                try files.createDirectory(at: directory, withIntermediateDirectories: true)
                try jpeg.write(to: destination, options: .atomic)
                WidgetCenter.shared.reloadAllTimelines()
            } catch {
                // Leave the widget on its fallback background until the next sync.
            }
        }
    }

    private static func thumbnail(_ id: UUID) async -> Data? {
        let image = await PhotoStore.load(id: id, thumbnail: true)
        return image?.jpegData(compressionQuality: 0.88)
    }
    #endif
}

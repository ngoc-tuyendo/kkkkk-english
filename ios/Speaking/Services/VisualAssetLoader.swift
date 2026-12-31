import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// MARK: - Cross-Platform Bundled Visual Asset Loader (SwiftPM + Xcode App Target)

public enum VisualAssetLoader {
    #if os(iOS)
    private nonisolated(unsafe) static let cache = NSCache<NSString, UIImage>()
    #elseif os(macOS)
    private nonisolated(unsafe) static let cache = NSCache<NSString, NSImage>()
    #endif

    public static func imageURL(named name: String, in bundle: Bundle = .speakingResources) -> URL? {
        let extensions = ["jpg", "jpeg", "png", "webp"]
        let subdirectories: [String?] = ["Visuals", "Resources/Visuals", nil, "Resources"]

        for ext in extensions {
            for subdir in subdirectories {
                if let subdir {
                    if let url = bundle.url(forResource: name, withExtension: ext, subdirectory: subdir) {
                        return url
                    }
                } else {
                    if let url = bundle.url(forResource: name, withExtension: ext) {
                        return url
                    }
                }
            }
        }
        return nil
    }

    public static func image(named name: String, in bundle: Bundle = .speakingResources) -> Image? {
        let key = name as NSString
        #if os(iOS)
        if let cached = cache.object(forKey: key) {
            return Image(uiImage: cached)
        }
        guard let url = imageURL(named: name, in: bundle),
              let uiImage = UIImage(contentsOfFile: url.path) else {
            return nil
        }
        cache.setObject(uiImage, forKey: key)
        return Image(uiImage: uiImage)
        #elseif os(macOS)
        if let cached = cache.object(forKey: key) {
            return Image(nsImage: cached)
        }
        guard let url = imageURL(named: name, in: bundle),
              let nsImage = NSImage(contentsOfFile: url.path) else {
            return nil
        }
        cache.setObject(nsImage, forKey: key)
        return Image(nsImage: nsImage)
        #else
        return nil
        #endif
    }

    public static func assetExists(named name: String, in bundle: Bundle = .speakingResources) -> Bool {
        imageURL(named: name, in: bundle) != nil
    }

    public static func naturalAspectRatio(named name: String, in bundle: Bundle = .speakingResources) -> CGFloat? {
        let key = name as NSString
        #if os(iOS)
        if let cached = cache.object(forKey: key), cached.size.height > 0 {
            return cached.size.width / cached.size.height
        }
        guard let url = imageURL(named: name, in: bundle),
              let uiImage = UIImage(contentsOfFile: url.path),
              uiImage.size.height > 0 else {
            return nil
        }
        cache.setObject(uiImage, forKey: key)
        return uiImage.size.width / uiImage.size.height
        #elseif os(macOS)
        if let cached = cache.object(forKey: key), cached.size.height > 0 {
            return cached.size.width / cached.size.height
        }
        guard let url = imageURL(named: name, in: bundle),
              let nsImage = NSImage(contentsOfFile: url.path),
              nsImage.size.height > 0 else {
            return nil
        }
        cache.setObject(nsImage, forKey: key)
        return nsImage.size.width / nsImage.size.height
        #else
        return nil
        #endif
    }
}

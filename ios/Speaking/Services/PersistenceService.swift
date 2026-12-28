import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// MARK: - Profile Avatar Image Compression (max 400px square, JPEG 0.82 per ui_ux.md §5.5)

public enum ProfileImageError: LocalizedError, Sendable {
    case invalidImageData
    case encodingFailed

    public var errorDescription: String? {
        switch self {
        case .invalidImageData:
            return "Could not read the selected image."
        case .encodingFailed:
            return "Could not save the profile photo."
        }
    }
}

public enum ProfileImageProcessor {
    public static func compressAvatar(
        _ rawData: Data,
        maxDimension: Int = 400,
        quality: Double = 0.82
    ) throws -> Data {
        guard let source = CGImageSourceCreateWithData(rawData as CFData, nil) else {
            throw ProfileImageError.invalidImageData
        }

        let targetCap = max(64, maxDimension)
        var decodeMax = targetCap * 2

        if let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let width = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
           let height = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue,
           width > 0, height > 0 {
            let ratio = max(width, height) / min(width, height)
            let needed = Int(ceil(Double(targetCap) * min(ratio, 4.0)))
            decodeMax = min(max(Int(max(width, height)), targetCap), max(targetCap, needed))
        }

        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: decodeMax
        ]

        guard let orientedImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary)
            ?? CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw ProfileImageError.invalidImageData
        }

        let srcW = orientedImage.width
        let srcH = orientedImage.height
        guard srcW > 0, srcH > 0 else {
            throw ProfileImageError.invalidImageData
        }

        let side = min(srcW, srcH)
        let cropRect = CGRect(
            x: (srcW - side) / 2,
            y: (srcH - side) / 2,
            width: side,
            height: side
        )
        let squareImage = orientedImage.cropping(to: cropRect) ?? orientedImage
        let outSize = min(side, targetCap)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue)
        guard let context = CGContext(
            data: nil,
            width: outSize,
            height: outSize,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo.rawValue
        ) else {
            throw ProfileImageError.encodingFailed
        }

        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: outSize, height: outSize))
        context.interpolationQuality = .high
        context.draw(squareImage, in: CGRect(x: 0, y: 0, width: outSize, height: outSize))

        guard let finalImage = context.makeImage() else {
            throw ProfileImageError.encodingFailed
        }

        let outputData = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            outputData,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else {
            throw ProfileImageError.encodingFailed
        }

        let destOptions: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: min(1.0, max(0.1, quality))
        ]
        CGImageDestinationAddImage(destination, finalImage, destOptions as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw ProfileImageError.encodingFailed
        }

        return outputData as Data
    }
}

// MARK: - Local JSON & UserDefaults Persistence (spec.md §1 & §5.5)

public final class PersistenceService: @unchecked Sendable {
    private let baseDirectory: URL
    private let userDefaults: UserDefaults
    private let fileManager: FileManager

    private let settingsKey = "speaking_app_settings_v1"

    public static let dataDirectoryEnvKey = "SPEAKING_DATA_DIR"
    public static let dataDirectoryInfoKey = "SpeakingDataDirectory"

    public static func resolveDefaultBaseDirectory(
        fileManager: FileManager = .default,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        infoDictionary: [String: Any]? = Bundle.main.infoDictionary
    ) -> URL {
        #if os(macOS)
        if let rawEnv = environment[dataDirectoryEnvKey]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawEnv.isEmpty {
            let expanded = (rawEnv as NSString).expandingTildeInPath
            return URL(fileURLWithPath: expanded, isDirectory: true)
        }
        if let rawPlist = (infoDictionary?[dataDirectoryInfoKey] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !rawPlist.isEmpty {
            let expanded = (rawPlist as NSString).expandingTildeInPath
            return URL(fileURLWithPath: expanded, isDirectory: true)
        }
        #endif
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        return docs.appendingPathComponent("SpeakingData", isDirectory: true)
    }

    public var storageDirectoryURL: URL {
        baseDirectory
    }

    public init(
        baseDirectory: URL? = nil,
        userDefaults: UserDefaults = .standard,
        fileManager: FileManager = .default
    ) {
        self.baseDirectory = baseDirectory ?? Self.resolveDefaultBaseDirectory(fileManager: fileManager)
        self.userDefaults = userDefaults
        self.fileManager = fileManager
        ensureDirectoriesExist()
    }

    private var userStateURL: URL {
        baseDirectory.appendingPathComponent("user_state.json")
    }

    private var userProfileURL: URL {
        baseDirectory.appendingPathComponent("user_profile.json")
    }

    private var profileAvatarURL: URL {
        baseDirectory.appendingPathComponent("profile_avatar.jpg")
    }

    private var importedPacksDirectory: URL {
        baseDirectory.appendingPathComponent("imported_packs", isDirectory: true)
    }

    private func ensureDirectoriesExist() {
        try? fileManager.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: importedPacksDirectory, withIntermediateDirectories: true)
    }

    // MARK: - User State (masteredIds & Academic Progress)

    public func loadUserState() -> PersistedUserState {
        guard let data = try? Data(contentsOf: userStateURL) else {
            return PersistedUserState()
        }
        return (try? DataLoaderService.makeJSONDecoder().decode(PersistedUserState.self, from: data))
            ?? PersistedUserState()
    }

    public func saveUserState(_ state: PersistedUserState) {
        ensureDirectoriesExist()
        guard let data = try? DataLoaderService.makeJSONEncoder().encode(state) else { return }
        try? data.write(to: userStateURL, options: .atomic)
    }

    // MARK: - App Settings (UserDefaults)

    public func loadSettings() -> AppSettings {
        guard let data = userDefaults.data(forKey: settingsKey),
              let decoded = try? DataLoaderService.makeJSONDecoder().decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return decoded
    }

    public func saveSettings(_ settings: AppSettings) {
        guard let data = try? DataLoaderService.makeJSONEncoder().encode(settings) else { return }
        userDefaults.set(data, forKey: settingsKey)
    }

    // MARK: - User Profile & Avatar (Documents/SpeakingData/user_profile.json & profile_avatar.jpg)

    public func loadUserProfile() -> UserProfile {
        guard let data = try? Data(contentsOf: userProfileURL) else {
            return UserProfile()
        }
        return (try? DataLoaderService.makeJSONDecoder().decode(UserProfile.self, from: data))
            ?? UserProfile()
    }

    public func saveUserProfile(_ profile: UserProfile) {
        ensureDirectoriesExist()
        guard let data = try? DataLoaderService.makeJSONEncoder().encode(profile) else { return }
        try? data.write(to: userProfileURL, options: .atomic)
    }

    public func loadProfileAvatarData() -> Data? {
        try? Data(contentsOf: profileAvatarURL)
    }

    public func saveProfileAvatarData(_ data: Data) throws {
        ensureDirectoriesExist()
        try data.write(to: profileAvatarURL, options: .atomic)
    }

    public func removeProfileAvatar() {
        try? fileManager.removeItem(at: profileAvatarURL)
    }

    // MARK: - Imported Content Packs (Documents/imported_packs/<packId>.json)

    public func loadImportedPacks() -> [ContentPackDocument] {
        ensureDirectoriesExist()
        guard let urls = try? fileManager.contentsOfDirectory(
            at: importedPacksDirectory,
            includingPropertiesForKeys: [.creationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let sorted = urls
            .filter { $0.pathExtension.lowercased() == "json" }
            .sorted { lhs, rhs in
                let d1 = (try? lhs.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                let d2 = (try? rhs.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                if d1 == d2 { return lhs.lastPathComponent < rhs.lastPathComponent }
                return d1 < d2
            }

        var packs: [ContentPackDocument] = []
        for url in sorted {
            if let data = try? Data(contentsOf: url),
               let pack = try? DataLoaderService.decodeContentPack(from: data) {
                packs.append(pack)
            }
        }
        return packs
    }

    public func saveImportedPack(_ pack: ContentPackDocument) throws {
        ensureDirectoriesExist()
        let url = importedPacksDirectory.appendingPathComponent("\(pack.packId).json")
        let data = try DataLoaderService.makeJSONEncoder().encode(pack)
        try data.write(to: url, options: .atomic)
    }

    public func removeImportedPack(packId: String) {
        let url = importedPacksDirectory.appendingPathComponent("\(packId).json")
        try? fileManager.removeItem(at: url)
    }

    public func replaceAllImportedPacks(_ packs: [ContentPackDocument]) throws {
        ensureDirectoriesExist()
        if let existing = try? fileManager.contentsOfDirectory(at: importedPacksDirectory, includingPropertiesForKeys: nil) {
            for url in existing where url.pathExtension.lowercased() == "json" {
                try? fileManager.removeItem(at: url)
            }
        }
        for pack in packs {
            try saveImportedPack(pack)
        }
    }
}

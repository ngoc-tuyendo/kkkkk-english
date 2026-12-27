import Foundation

// MARK: - Local JSON & UserDefaults Persistence (spec.md §1 & §5.5)

public final class PersistenceService: @unchecked Sendable {
    private let baseDirectory: URL
    private let userDefaults: UserDefaults
    private let fileManager: FileManager

    private let settingsKey = "speaking_app_settings_v1"

    public init(
        baseDirectory: URL? = nil,
        userDefaults: UserDefaults = .standard,
        fileManager: FileManager = .default
    ) {
        if let baseDirectory {
            self.baseDirectory = baseDirectory
        } else {
            let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
            self.baseDirectory = docs.appendingPathComponent("SpeakingData", isDirectory: true)
        }
        self.userDefaults = userDefaults
        self.fileManager = fileManager
        ensureDirectoriesExist()
    }

    private var userStateURL: URL {
        baseDirectory.appendingPathComponent("user_state.json")
    }

    private var importedPacksDirectory: URL {
        baseDirectory.appendingPathComponent("imported_packs", isDirectory: true)
    }

    private func ensureDirectoriesExist() {
        try? fileManager.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: importedPacksDirectory, withIntermediateDirectories: true)
    }

    // MARK: - User State (masteredIds + quizStats)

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

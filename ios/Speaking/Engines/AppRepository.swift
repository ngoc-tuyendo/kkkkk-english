import Foundation
import Observation

// MARK: - Undo Snapshot for Destructive / Restore Operations (spec.md §5.5)

public struct RepositoryUndoSnapshot: Sendable {
    public let masteredIds: Set<String>
    public let studioMasteredIds: Set<String>
    public let settings: AppSettings
    public let importedPacks: [ContentPackDocument]
    public let userProfile: UserProfile
    public let profileAvatarData: Data?
    public let academicMasteredIds: Set<String>
    public let academicNeedsPracticeIds: Set<String>
    public let pinnedAcademicCombos: [PinnedAcademicCombo]
    public let customAcademicPresets: [AcademicDomainPreset]
}

// MARK: - Single Source of Truth Repository

@MainActor
@Observable
public final class AppRepository {
    public private(set) var isLoading: Bool = true
    public private(set) var loadError: String?

    public private(set) var seedPack: ContentPackDocument?
    public private(set) var importedPacks: [ContentPackDocument] = []
    public private(set) var dataset: MergedDataset = MergedDataset(
        verbs: VerbDefinition.coreDefaults,
        verbMap: Dictionary(uniqueKeysWithValues: VerbDefinition.coreDefaults.map { ($0.id, $0) }),
        phrases: [],
        phraseMap: [:],
        lanes: [],
        chains: [],
        laneIdsByPhrase: [:]
    )

    public private(set) var masteredIds: Set<String> = []
    public private(set) var studioMasteredIds: Set<String> = []
    public private(set) var academicMasteredIds: Set<String> = []
    public private(set) var academicNeedsPracticeIds: Set<String> = []
    public private(set) var pinnedAcademicCombos: [PinnedAcademicCombo] = []
    public private(set) var customAcademicPresets: [AcademicDomainPreset] = []
    public var settings: AppSettings = AppSettings()
    public private(set) var userProfile: UserProfile = UserProfile()
    public private(set) var profileAvatarData: Data? = nil

    private let persistence: PersistenceService
    private let bundle: Bundle

    public init(
        persistence: PersistenceService = PersistenceService(),
        bundle: Bundle = .speakingResources
    ) {
        self.persistence = persistence
        self.bundle = bundle
        loadAll()
    }

    public func loadAll() {
        isLoading = true
        loadError = nil

        do {
            let seed = try DataLoaderService.loadSeedPack(from: bundle)
            let packs = persistence.loadImportedPacks()
            let userState = persistence.loadUserState()
            let loadedSettings = persistence.loadSettings()
            let loadedProfile = persistence.loadUserProfile()
            let loadedAvatar = persistence.loadProfileAvatarData()

            self.seedPack = seed
            self.importedPacks = packs
            self.dataset = DataLoaderService.merge(seed: seed, importedPacks: packs)
            self.masteredIds = Set(userState.masteredIds)
            self.studioMasteredIds = Set(userState.studioMasteredIds ?? [])
            self.academicMasteredIds = Set(userState.academicMasteredIds ?? [])
            self.academicNeedsPracticeIds = Set(userState.academicNeedsPracticeIds ?? [])
            self.pinnedAcademicCombos = userState.pinnedAcademicCombos ?? []
            self.customAcademicPresets = userState.customAcademicPresets ?? []
            self.settings = loadedSettings
            self.userProfile = loadedProfile
            self.profileAvatarData = loadedAvatar
            self.isLoading = false
        } catch {
            self.loadError = error.localizedDescription
            self.isLoading = false
        }
    }

    // MARK: - Palette Lookup (Centralized VerbPalette)

    public func palette(for verb: VerbID) -> DomainPalette {
        if let def = dataset.verbMap[verb] {
            return def.palette.domainPalette
        }
        let hash = verb.rawValue.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return DomainPalette.forIndex(hash)
    }

    public var masteredCountInDataset: Int {
        dataset.phrases.reduce(0) { $0 + (masteredIds.contains($1.id) ? 1 : 0) }
    }

    public func isMastered(_ phraseId: String) -> Bool {
        masteredIds.contains(phraseId)
    }

    public func toggleMastered(_ phraseId: String) {
        if masteredIds.contains(phraseId) {
            masteredIds.remove(phraseId)
        } else {
            masteredIds.insert(phraseId)
        }
        persistUserState()
    }

    // MARK: - Studio Flow Mastery (2-Stop & 3-Stop Cards)

    public func isStudioMastered(_ itemId: String) -> Bool {
        studioMasteredIds.contains(itemId)
    }

    public func toggleStudioMastered(_ itemId: String) {
        if studioMasteredIds.contains(itemId) {
            studioMasteredIds.remove(itemId)
        } else {
            studioMasteredIds.insert(itemId)
        }
        persistUserState()
    }

    // MARK: - Academic Mastery, Drill Priority & Talk Cheat Sheet Pins

    public func isAcademicMastered(_ id: String) -> Bool {
        academicMasteredIds.contains(id)
    }

    public func toggleAcademicMastered(_ id: String) {
        if academicMasteredIds.contains(id) {
            academicMasteredIds.remove(id)
        } else {
            academicMasteredIds.insert(id)
        }
        persistUserState()
    }

    public func markAcademicPrompt(_ promptId: String, needsPractice: Bool) {
        if needsPractice {
            academicNeedsPracticeIds.insert(promptId)
            academicMasteredIds.remove(promptId)
        } else {
            academicNeedsPracticeIds.remove(promptId)
            academicMasteredIds.insert(promptId)
        }
        persistUserState()
    }

    @discardableResult
    public func pinAcademicCombo(
        sentenceEn: String,
        note: String = "",
        openerId: String? = nil,
        coreId: String? = nil,
        closerId: String? = nil
    ) -> PinnedAcademicCombo {
        let trimmed = sentenceEn.trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing = pinnedAcademicCombos.first(where: { $0.sentenceEn.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            return existing
        }
        let combo = PinnedAcademicCombo(
            sentenceEn: trimmed,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            openerId: openerId,
            coreId: coreId,
            closerId: closerId
        )
        pinnedAcademicCombos.insert(combo, at: 0)
        persistUserState()
        return combo
    }

    public func removePinnedAcademicCombo(id: String) -> RepositoryUndoSnapshot? {
        guard pinnedAcademicCombos.contains(where: { $0.id == id }) else { return nil }
        let snapshot = makeUndoSnapshot()
        pinnedAcademicCombos.removeAll { $0.id == id }
        persistUserState()
        return snapshot
    }

    @discardableResult
    public func saveCustomAcademicPreset(
        label: String,
        subject: String,
        topic: String,
        slotX: String,
        slotY: String,
        condition: String
    ) -> AcademicDomainPreset {
        let cleanLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let slug = cleanLabel
            .lowercased()
            .replacingOccurrences(of: "[^a-z0-9]+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let presetId = "custom-\(slug.isEmpty ? UUID().uuidString.prefix(8).lowercased() : slug)"
        let preset = AcademicDomainPreset(
            id: presetId,
            label: cleanLabel.isEmpty ? "My Topic" : cleanLabel,
            subject: subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "our approach" : subject.trimmingCharacters(in: .whitespacesAndNewlines),
            topic: topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : topic.trimmingCharacters(in: .whitespacesAndNewlines),
            slotX: slotX.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "key factors" : slotX.trimmingCharacters(in: .whitespacesAndNewlines),
            slotY: slotY.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "the baseline" : slotY.trimmingCharacters(in: .whitespacesAndNewlines),
            condition: condition.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : condition.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        customAcademicPresets.removeAll { $0.id == preset.id }
        customAcademicPresets.insert(preset, at: 0)
        persistUserState()
        return preset
    }

    public func removeCustomAcademicPreset(id: String) -> RepositoryUndoSnapshot? {
        guard customAcademicPresets.contains(where: { $0.id == id }) else { return nil }
        let snapshot = makeUndoSnapshot()
        customAcademicPresets.removeAll { $0.id == id }
        persistUserState()
        return snapshot
    }

    public func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        var copy = settings
        mutate(&copy)
        copy.ttsRate = AppSettings.sanitizedRate(copy.ttsRate)
        settings = copy
        persistence.saveSettings(copy)
    }

    // MARK: - User Profile & Avatar

    public func updateProfileName(_ name: String) {
        var copy = userProfile
        copy.displayName = name
        userProfile = copy
        persistence.saveUserProfile(copy)
    }

    public func updateProfileAvatar(from rawImageData: Data) throws {
        let compressed = try ProfileImageProcessor.compressAvatar(rawImageData)
        try persistence.saveProfileAvatarData(compressed)
        profileAvatarData = compressed
    }

    @discardableResult
    public func removeProfileAvatar() -> RepositoryUndoSnapshot? {
        guard profileAvatarData != nil else { return nil }
        let snapshot = makeUndoSnapshot()
        persistence.removeProfileAvatar()
        profileAvatarData = nil
        return snapshot
    }

    // MARK: - Content Pack Import / Remove

    @discardableResult
    public func importContentPack(from data: Data) throws -> ContentPackDocument {
        guard let seedPack else {
            throw DataLoaderError.seedFileNotFound
        }
        let pack = try DataLoaderService.decodeContentPack(from: data)
        if pack.packId == seedPack.packId {
            throw DataValidationError.failed(errors: ["Pack ID '\(pack.packId)' conflicts with built-in seed pack."])
        }

        let report = DataValidator.validate(
            pack: pack,
            existingPhraseMap: dataset.phraseMap,
            strictCoverage: false
        )
        guard report.isValid else {
            throw DataLoaderError.validationFailed(report.errors)
        }

        try persistence.saveImportedPack(pack)
        importedPacks.removeAll { $0.packId == pack.packId }
        importedPacks.append(pack)
        dataset = DataLoaderService.merge(seed: seedPack, importedPacks: importedPacks)
        return pack
    }

    public func removeImportedPack(packId: String) -> RepositoryUndoSnapshot? {
        guard let seedPack, importedPacks.contains(where: { $0.packId == packId }) else {
            return nil
        }
        let snapshot = makeUndoSnapshot()
        persistence.removeImportedPack(packId: packId)
        importedPacks.removeAll { $0.packId == packId }
        dataset = DataLoaderService.merge(seed: seedPack, importedPacks: importedPacks)
        return snapshot
    }

    // MARK: - Backup Export / Restore & Progress Reset (with Undo Snapshot)

    public func makeBackupData() throws -> Data {
        let doc = UserBackupDocument(
            schemaVersion: 1,
            exportedAt: Date(),
            masteredIds: masteredIds.sorted(),
            studioMasteredIds: studioMasteredIds.sorted(),
            settings: settings,
            importedPacks: importedPacks,
            profile: userProfile,
            profileAvatarBase64: profileAvatarData?.base64EncodedString(),
            academicMasteredIds: academicMasteredIds.sorted(),
            academicNeedsPracticeIds: academicNeedsPracticeIds.sorted(),
            pinnedAcademicCombos: pinnedAcademicCombos,
            customAcademicPresets: customAcademicPresets
        )
        return try DataLoaderService.encodeBackup(doc)
    }

    public func restoreBackup(from data: Data) throws -> RepositoryUndoSnapshot {
        guard let seedPack else {
            throw DataLoaderError.seedFileNotFound
        }
        let backup = try DataLoaderService.decodeBackup(from: data)
        guard backup.schemaVersion == 1 else {
            throw DataValidationError.failed(errors: ["Unsupported backup schemaVersion \(backup.schemaVersion)."])
        }

        // Validate every imported pack progressively against seed + prior packs
        var runningMap = Dictionary(uniqueKeysWithValues: seedPack.phrases.map { ($0.id, $0) })
        for pack in backup.importedPacks {
            let report = DataValidator.validate(pack: pack, existingPhraseMap: runningMap, strictCoverage: false)
            guard report.isValid else {
                throw DataLoaderError.validationFailed(report.errors)
            }
            for p in pack.phrases {
                runningMap[p.id] = p
            }
        }

        let snapshot = makeUndoSnapshot()
        try persistence.replaceAllImportedPacks(backup.importedPacks)
        importedPacks = backup.importedPacks
        dataset = DataLoaderService.merge(seed: seedPack, importedPacks: importedPacks)
        masteredIds = Set(backup.masteredIds)
        studioMasteredIds = Set(backup.studioMasteredIds ?? [])
        academicMasteredIds = Set(backup.academicMasteredIds ?? [])
        academicNeedsPracticeIds = Set(backup.academicNeedsPracticeIds ?? [])
        pinnedAcademicCombos = backup.pinnedAcademicCombos ?? []
        customAcademicPresets = backup.customAcademicPresets ?? []
        settings = backup.settings
        if let restoredProfile = backup.profile {
            userProfile = restoredProfile
            persistence.saveUserProfile(restoredProfile)
            if let base64 = backup.profileAvatarBase64, let avatarData = Data(base64Encoded: base64) {
                try? persistence.saveProfileAvatarData(avatarData)
                profileAvatarData = avatarData
            } else {
                persistence.removeProfileAvatar()
                profileAvatarData = nil
            }
        } else if let base64 = backup.profileAvatarBase64, let avatarData = Data(base64Encoded: base64) {
            try? persistence.saveProfileAvatarData(avatarData)
            profileAvatarData = avatarData
        }

        persistUserState()
        persistence.saveSettings(settings)
        return snapshot
    }

    public func resetProgress() -> RepositoryUndoSnapshot {
        let snapshot = makeUndoSnapshot()
        masteredIds = []
        studioMasteredIds = []
        academicMasteredIds = []
        academicNeedsPracticeIds = []
        persistUserState()
        return snapshot
    }

    public func restoreUndoSnapshot(_ snapshot: RepositoryUndoSnapshot) {
        guard let seedPack else { return }
        try? persistence.replaceAllImportedPacks(snapshot.importedPacks)
        importedPacks = snapshot.importedPacks
        dataset = DataLoaderService.merge(seed: seedPack, importedPacks: importedPacks)
        masteredIds = snapshot.masteredIds
        studioMasteredIds = snapshot.studioMasteredIds
        academicMasteredIds = snapshot.academicMasteredIds
        academicNeedsPracticeIds = snapshot.academicNeedsPracticeIds
        pinnedAcademicCombos = snapshot.pinnedAcademicCombos
        customAcademicPresets = snapshot.customAcademicPresets
        settings = snapshot.settings
        userProfile = snapshot.userProfile
        profileAvatarData = snapshot.profileAvatarData
        persistUserState()
        persistence.saveSettings(settings)
        persistence.saveUserProfile(snapshot.userProfile)
        if let avatarData = snapshot.profileAvatarData {
            try? persistence.saveProfileAvatarData(avatarData)
        } else {
            persistence.removeProfileAvatar()
        }
    }

    private func makeUndoSnapshot() -> RepositoryUndoSnapshot {
        RepositoryUndoSnapshot(
            masteredIds: masteredIds,
            studioMasteredIds: studioMasteredIds,
            settings: settings,
            importedPacks: importedPacks,
            userProfile: userProfile,
            profileAvatarData: profileAvatarData,
            academicMasteredIds: academicMasteredIds,
            academicNeedsPracticeIds: academicNeedsPracticeIds,
            pinnedAcademicCombos: pinnedAcademicCombos,
            customAcademicPresets: customAcademicPresets
        )
    }

    private func persistUserState() {
        let state = PersistedUserState(
            schemaVersion: 1,
            masteredIds: masteredIds.sorted(),
            studioMasteredIds: studioMasteredIds.sorted(),
            academicMasteredIds: academicMasteredIds.sorted(),
            academicNeedsPracticeIds: academicNeedsPracticeIds.sorted(),
            pinnedAcademicCombos: pinnedAcademicCombos,
            customAcademicPresets: customAcademicPresets
        )
        persistence.saveUserState(state)
    }
}

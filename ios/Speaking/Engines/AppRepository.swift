import Foundation
import Observation

// MARK: - Undo Snapshot for Destructive / Restore Operations (spec.md §5.5)

public struct RepositoryUndoSnapshot: Sendable {
    public let masteredIds: Set<String>
    public let quizStats: QuizStats
    public let settings: AppSettings
    public let importedPacks: [ContentPackDocument]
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
    public private(set) var quizStats: QuizStats = QuizStats()
    public var settings: AppSettings = AppSettings()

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

            self.seedPack = seed
            self.importedPacks = packs
            self.dataset = DataLoaderService.merge(seed: seed, importedPacks: packs)
            self.masteredIds = Set(userState.masteredIds)
            self.quizStats = userState.quizStats
            self.settings = loadedSettings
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

    public func recordQuizResult(_ result: QuizSessionResult) {
        quizStats.totalSessions += 1
        quizStats.bestScore = max(quizStats.bestScore, result.correctCount)
        quizStats.bestStreak = max(quizStats.bestStreak, result.bestStreak)
        for missed in result.missedRecords {
            let pid = missed.question.correctPhrase.id
            quizStats.missedCounts[pid, default: 0] += 1
        }
        persistUserState()
    }

    public func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        var copy = settings
        mutate(&copy)
        copy.ttsRate = AppSettings.sanitizedRate(copy.ttsRate)
        settings = copy
        persistence.saveSettings(copy)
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
            quizStats: quizStats,
            settings: settings,
            importedPacks: importedPacks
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
        quizStats = backup.quizStats
        settings = backup.settings

        persistUserState()
        persistence.saveSettings(settings)
        return snapshot
    }

    public func resetProgress() -> RepositoryUndoSnapshot {
        let snapshot = makeUndoSnapshot()
        masteredIds = []
        quizStats = QuizStats()
        persistUserState()
        return snapshot
    }

    public func restoreUndoSnapshot(_ snapshot: RepositoryUndoSnapshot) {
        guard let seedPack else { return }
        try? persistence.replaceAllImportedPacks(snapshot.importedPacks)
        importedPacks = snapshot.importedPacks
        dataset = DataLoaderService.merge(seed: seedPack, importedPacks: importedPacks)
        masteredIds = snapshot.masteredIds
        quizStats = snapshot.quizStats
        settings = snapshot.settings
        persistUserState()
        persistence.saveSettings(settings)
    }

    private func makeUndoSnapshot() -> RepositoryUndoSnapshot {
        RepositoryUndoSnapshot(
            masteredIds: masteredIds,
            quizStats: quizStats,
            settings: settings,
            importedPacks: importedPacks
        )
    }

    private func persistUserState() {
        let state = PersistedUserState(
            schemaVersion: 1,
            masteredIds: masteredIds.sorted(),
            quizStats: quizStats
        )
        persistence.saveUserState(state)
    }
}

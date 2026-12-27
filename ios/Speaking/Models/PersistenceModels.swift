import Foundation

// MARK: - Root Documents (Seed / Import Pack / Backup) (spec.md §3)

public struct ContentPackDocument: Codable, Identifiable, Hashable, Sendable {
    public let schemaVersion: Int
    public let packId: String
    public let title: String
    public let verbs: [VerbDefinition]?
    public let phrases: [PhraseItem]
    public let lanes: [SpectrumLane]
    public let chains: [StoryChain]
    public let axes: [NuanceAxis]?

    public var id: String { packId }

    public init(
        schemaVersion: Int = 1,
        packId: String,
        title: String,
        verbs: [VerbDefinition]? = nil,
        phrases: [PhraseItem],
        lanes: [SpectrumLane],
        chains: [StoryChain],
        axes: [NuanceAxis]? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.packId = packId
        self.title = title
        self.verbs = verbs
        self.phrases = phrases
        self.lanes = lanes
        self.chains = chains
        self.axes = axes
    }
}

public struct QuizStats: Codable, Hashable, Sendable {
    public var totalSessions: Int
    public var bestScore: Int
    public var bestStreak: Int
    public var missedCounts: [String: Int]

    public init(
        totalSessions: Int = 0,
        bestScore: Int = 0,
        bestStreak: Int = 0,
        missedCounts: [String: Int] = [:]
    ) {
        self.totalSessions = totalSessions
        self.bestScore = bestScore
        self.bestStreak = bestStreak
        self.missedCounts = missedCounts
    }
}

public struct AppSettings: Codable, Hashable, Sendable {
    public var ttsRate: Double
    public var preferredVoiceId: String?
    public var themeMode: ThemeMode
    public var defaultTierFilter: Int?

    public static let supportedRates: [Double] = [0.8, 1.0, 1.15]

    public init(
        ttsRate: Double = 1.0,
        preferredVoiceId: String? = nil,
        themeMode: ThemeMode = .system,
        defaultTierFilter: Int? = nil
    ) {
        self.ttsRate = Self.sanitizedRate(ttsRate)
        self.preferredVoiceId = preferredVoiceId
        self.themeMode = themeMode
        self.defaultTierFilter = (defaultTierFilter == 1 || defaultTierFilter == 2) ? defaultTierFilter : nil
    }

    public static func sanitizedRate(_ rate: Double) -> Double {
        if supportedRates.contains(rate) { return rate }
        return 1.0
    }
}

public struct PersistedUserState: Codable, Hashable, Sendable {
    public var schemaVersion: Int
    public var masteredIds: [String]
    public var quizStats: QuizStats

    public init(
        schemaVersion: Int = 1,
        masteredIds: [String] = [],
        quizStats: QuizStats = QuizStats()
    ) {
        self.schemaVersion = schemaVersion
        self.masteredIds = masteredIds
        self.quizStats = quizStats
    }
}

public struct UserBackupDocument: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let masteredIds: [String]
    public let quizStats: QuizStats
    public let settings: AppSettings
    public let importedPacks: [ContentPackDocument]

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        masteredIds: [String],
        quizStats: QuizStats,
        settings: AppSettings,
        importedPacks: [ContentPackDocument]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.masteredIds = masteredIds
        self.quizStats = quizStats
        self.settings = settings
        self.importedPacks = importedPacks
    }
}

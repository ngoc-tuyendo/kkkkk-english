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
    public let academic: AcademicPack?

    public var id: String { packId }

    public init(
        schemaVersion: Int = 1,
        packId: String,
        title: String,
        verbs: [VerbDefinition]? = nil,
        phrases: [PhraseItem],
        lanes: [SpectrumLane],
        chains: [StoryChain],
        axes: [NuanceAxis]? = nil,
        academic: AcademicPack? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.packId = packId
        self.title = title
        self.verbs = verbs
        self.phrases = phrases
        self.lanes = lanes
        self.chains = chains
        self.axes = axes
        self.academic = academic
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

public struct UserProfile: Codable, Hashable, Sendable {
    public var displayName: String

    public init(displayName: String = "") {
        self.displayName = displayName
    }

    public var trimmedName: String {
        displayName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var initials: String {
        let parts = trimmedName.split(whereSeparator: { $0.isWhitespace })
        if parts.isEmpty { return "" }
        if parts.count == 1 {
            return String(parts[0].prefix(2)).uppercased()
        }
        let first = parts.first?.first.map(String.init) ?? ""
        let last = parts.last?.first.map(String.init) ?? ""
        return (first + last).uppercased()
    }
}

public struct PersistedUserState: Codable, Hashable, Sendable {
    public var schemaVersion: Int
    public var masteredIds: [String]
    public var quizStats: QuizStats
    public var academicMasteredIds: [String]?
    public var academicNeedsPracticeIds: [String]?
    public var pinnedAcademicCombos: [PinnedAcademicCombo]?
    public var customAcademicPresets: [AcademicDomainPreset]?

    public init(
        schemaVersion: Int = 1,
        masteredIds: [String] = [],
        quizStats: QuizStats = QuizStats(),
        academicMasteredIds: [String]? = nil,
        academicNeedsPracticeIds: [String]? = nil,
        pinnedAcademicCombos: [PinnedAcademicCombo]? = nil,
        customAcademicPresets: [AcademicDomainPreset]? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.masteredIds = masteredIds
        self.quizStats = quizStats
        self.academicMasteredIds = academicMasteredIds
        self.academicNeedsPracticeIds = academicNeedsPracticeIds
        self.pinnedAcademicCombos = pinnedAcademicCombos
        self.customAcademicPresets = customAcademicPresets
    }
}

public struct UserBackupDocument: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let masteredIds: [String]
    public let quizStats: QuizStats
    public let settings: AppSettings
    public let importedPacks: [ContentPackDocument]
    public let profile: UserProfile?
    public let profileAvatarBase64: String?
    public let academicMasteredIds: [String]?
    public let academicNeedsPracticeIds: [String]?
    public let pinnedAcademicCombos: [PinnedAcademicCombo]?
    public let customAcademicPresets: [AcademicDomainPreset]?

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        masteredIds: [String],
        quizStats: QuizStats,
        settings: AppSettings,
        importedPacks: [ContentPackDocument],
        profile: UserProfile? = nil,
        profileAvatarBase64: String? = nil,
        academicMasteredIds: [String]? = nil,
        academicNeedsPracticeIds: [String]? = nil,
        pinnedAcademicCombos: [PinnedAcademicCombo]? = nil,
        customAcademicPresets: [AcademicDomainPreset]? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.masteredIds = masteredIds
        self.quizStats = quizStats
        self.settings = settings
        self.importedPacks = importedPacks
        self.profile = profile
        self.profileAvatarBase64 = profileAvatarBase64
        self.academicMasteredIds = academicMasteredIds
        self.academicNeedsPracticeIds = academicNeedsPracticeIds
        self.pinnedAcademicCombos = pinnedAcademicCombos
        self.customAcademicPresets = customAcademicPresets
    }
}

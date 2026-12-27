import Foundation

// MARK: - Spectrum Spotlight State

public enum CardHighlightState: Equatable, Sendable {
    case normal
    case selected
    case linkedTarget
    case dimmed
}

// MARK: - Studio Models

public enum StudioMode: String, CaseIterable, Identifiable, Sendable {
    case twoStop = "2-Stop"
    case threeStop = "3-Stop"

    public var id: String { rawValue }
    public var title: String { rawValue }
}

public struct StudioCardItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let nodes: [PhraseItem]
    public let links: [LogicType]
    public let spans: [String]
    public let fullEn: String
    public let fullVi: String

    public init(
        id: String,
        title: String,
        nodes: [PhraseItem],
        links: [LogicType],
        spans: [String],
        fullEn: String,
        fullVi: String
    ) {
        self.id = id
        self.title = title
        self.nodes = nodes
        self.links = links
        self.spans = spans
        self.fullEn = fullEn
        self.fullVi = fullVi
    }
}

// MARK: - Quiz Models

public enum QuizQuestionKind: String, Sendable {
    case crossVerbCompletion
    case nuanceTrap

    public var badgeLabel: String {
        switch self {
        case .crossVerbCompletion: return "Cross-Verb"
        case .nuanceTrap: return "Nuance Trap"
        }
    }
}

public struct QuizOption: Identifiable, Hashable, Sendable {
    public let id: String       // PhraseItem.id
    public let phrase: String   // Base form (PhraseItem.phrase) per spec.md §1
    public let verb: VerbID

    public init(id: String, phrase: String, verb: VerbID) {
        self.id = id
        self.phrase = phrase
        self.verb = verb
    }
}

public struct QuizQuestion: Identifiable, Hashable, Sendable {
    public let id: String
    public let index: Int
    public let kind: QuizQuestionKind
    public let sourcePhrase: PhraseItem
    public let correctPhrase: PhraseItem
    public let promptSentence: String
    public let highlightedAnchorSpan: String?
    public let anchorVerb: VerbID?
    public let logicType: LogicType
    public let fullSentenceEn: String
    public let fullSentenceVi: String
    public let options: [QuizOption]
    public let trapNote: String

    public init(
        id: String,
        index: Int,
        kind: QuizQuestionKind,
        sourcePhrase: PhraseItem,
        correctPhrase: PhraseItem,
        promptSentence: String,
        highlightedAnchorSpan: String?,
        anchorVerb: VerbID?,
        logicType: LogicType,
        fullSentenceEn: String,
        fullSentenceVi: String,
        options: [QuizOption],
        trapNote: String
    ) {
        self.id = id
        self.index = index
        self.kind = kind
        self.sourcePhrase = sourcePhrase
        self.correctPhrase = correctPhrase
        self.promptSentence = promptSentence
        self.highlightedAnchorSpan = highlightedAnchorSpan
        self.anchorVerb = anchorVerb
        self.logicType = logicType
        self.fullSentenceEn = fullSentenceEn
        self.fullSentenceVi = fullSentenceVi
        self.options = options
        self.trapNote = trapNote
    }
}

public struct QuizAnswerRecord: Identifiable, Hashable, Sendable {
    public var id: String { question.id }
    public let question: QuizQuestion
    public let selectedPhraseId: String
    public let isCorrect: Bool

    public init(question: QuizQuestion, selectedPhraseId: String, isCorrect: Bool) {
        self.question = question
        self.selectedPhraseId = selectedPhraseId
        self.isCorrect = isCorrect
    }
}

public struct QuizSessionResult: Hashable, Sendable {
    public let totalQuestions: Int
    public let correctCount: Int
    public let bestStreak: Int
    public let records: [QuizAnswerRecord]

    public var missedRecords: [QuizAnswerRecord] {
        records.filter { !$0.isCorrect }
    }

    public var percent: Double {
        guard totalQuestions > 0 else { return 0 }
        return (Double(correctCount) / Double(totalQuestions)) * 100.0
    }

    public init(
        totalQuestions: Int,
        correctCount: Int,
        bestStreak: Int,
        records: [QuizAnswerRecord]
    ) {
        self.totalQuestions = totalQuestions
        self.correctCount = correctCount
        self.bestStreak = bestStreak
        self.records = records
    }
}

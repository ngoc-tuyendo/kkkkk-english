import Foundation

// MARK: - 1. Core Identifiers & Enums (spec.md §3)

/// Extensible core verb identifier supporting future Content Packs (PUT, KEEP, GIVE...).
public struct VerbID: RawRepresentable, Codable, Hashable, Identifiable, Sendable {
    public let rawValue: String
    public var id: String { rawValue }

    public init(rawValue: String) {
        self.rawValue = rawValue.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        self.init(rawValue: raw)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public static let get  = VerbID(rawValue: "GET")
    public static let take = VerbID(rawValue: "TAKE")
    public static let make = VerbID(rawValue: "MAKE")
    public static let have = VerbID(rawValue: "HAVE")
    public static let go   = VerbID(rawValue: "GO")
    public static let come = VerbID(rawValue: "COME")

    public static let coreSix: [VerbID] = [.get, .take, .make, .have, .go, .come]
}

public enum PaletteColorKey: String, Codable, CaseIterable, Sendable {
    case blue, violet, orange, teal, emerald, rose, indigo, amber

    public var domainPalette: DomainPalette {
        switch self {
        case .blue: return .blue
        case .violet: return .violet
        case .orange: return .orange
        case .teal: return .teal
        case .emerald: return .emerald
        case .rose: return .rose
        case .indigo: return .indigo
        case .amber: return .amber
        }
    }
}

public struct VerbDefinition: Codable, Hashable, Identifiable, Sendable {
    public let id: VerbID
    public let label: String
    public let palette: PaletteColorKey

    public init(id: VerbID, label: String, palette: PaletteColorKey) {
        self.id = id
        self.label = label
        self.palette = palette
    }

    public static let coreDefaults: [VerbDefinition] = [
        VerbDefinition(id: .get, label: "GET", palette: .blue),
        VerbDefinition(id: .take, label: "TAKE", palette: .violet),
        VerbDefinition(id: .make, label: "MAKE", palette: .orange),
        VerbDefinition(id: .have, label: "HAVE", palette: .teal),
        VerbDefinition(id: .go, label: "GO", palette: .emerald),
        VerbDefinition(id: .come, label: "COME", palette: .rose)
    ]
}

public enum ChunkClass: String, Codable, CaseIterable, Sendable {
    case core = "core"
    case semiFixed = "semi-fixed"
    case fixed = "fixed"

    public var shortLabel: String {
        switch self {
        case .core: return "Core"
        case .semiFixed: return "Semi-Fixed"
        case .fixed: return "Fixed"
        }
    }
}

public enum LaneShape: String, Codable, CaseIterable, Identifiable, Sendable {
    case scale
    case contrast
    case perspective

    public var id: String { rawValue }

    public var shortLabel: String {
        switch self {
        case .scale: return "Scale"
        case .contrast: return "Contrast"
        case .perspective: return "Perspective"
        }
    }

    public var symbolName: String {
        switch self {
        case .scale: return "arrow.up.right"
        case .contrast: return "arrow.left.arrow.right.square"
        case .perspective: return "arrow.left.arrow.right"
        }
    }
}

public enum LogicType: String, Codable, CaseIterable, Identifiable, Sendable {
    case causeEffect = "cause-effect"
    case problemSolution = "problem-solution"
    case causeResult = "cause-result"
    case contrastShift = "contrast-shift"
    case conditionOutcome = "condition-outcome"

    public var id: String { rawValue }

    public var shortLabel: String {
        switch self {
        case .causeEffect: return "Cause → Effect"
        case .problemSolution: return "Problem → Fix"
        case .causeResult: return "Action → Result"
        case .contrastShift: return "Contrast → Shift"
        case .conditionOutcome: return "If → Outcome"
        }
    }

    public var compactLabel: String {
        switch self {
        case .causeEffect: return "Cause"
        case .problemSolution: return "Solution"
        case .causeResult: return "Result"
        case .contrastShift: return "Shift"
        case .conditionOutcome: return "Condition"
        }
    }
}

// MARK: - 2. Content Entities

public struct CrossExample: Codable, Hashable, Sendable {
    public let logicType: LogicType
    public let targetId: String
    public let clause1En: String
    public let clause2En: String
    public let fullSentenceEn: String
    public let fullSentenceVi: String

    public init(
        logicType: LogicType,
        targetId: String,
        clause1En: String,
        clause2En: String,
        fullSentenceEn: String,
        fullSentenceVi: String
    ) {
        self.logicType = logicType
        self.targetId = targetId
        self.clause1En = clause1En
        self.clause2En = clause2En
        self.fullSentenceEn = fullSentenceEn
        self.fullSentenceVi = fullSentenceVi
    }
}

public struct PhraseItem: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let verb: VerbID
    public let phrase: String
    public let chunkClass: ChunkClass
    public let tier: Int
    public let icon: String
    public let nuanceTag: String
    public let meaning: String
    public let trapNote: String
    public let vIngTrap: Bool
    public let example: CrossExample

    public init(
        id: String,
        verb: VerbID,
        phrase: String,
        chunkClass: ChunkClass,
        tier: Int,
        icon: String,
        nuanceTag: String,
        meaning: String,
        trapNote: String,
        vIngTrap: Bool,
        example: CrossExample
    ) {
        self.id = id
        self.verb = verb
        self.phrase = phrase
        self.chunkClass = chunkClass
        self.tier = tier
        self.icon = icon
        self.nuanceTag = nuanceTag
        self.meaning = meaning
        self.trapNote = trapNote
        self.vIngTrap = vIngTrap
        self.example = example
    }
}

public struct PerspectivePair: Codable, Hashable, Identifiable, Sendable {
    public let a: String
    public let b: String
    public let label: String

    public var id: String { "\(a)_\(b)" }

    public init(a: String, b: String, label: String) {
        self.a = a
        self.b = b
        self.label = label
    }
}

public struct SpectrumLane: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let shape: LaneShape
    public let title: String
    public let subtitle: String
    public let items: [String]?
    public let uturnId: String?
    public let leftTitle: String?
    public let rightTitle: String?
    public let leftIds: [String]?
    public let rightIds: [String]?
    public let pairs: [PerspectivePair]?

    public init(
        id: String,
        shape: LaneShape,
        title: String,
        subtitle: String,
        items: [String]? = nil,
        uturnId: String? = nil,
        leftTitle: String? = nil,
        rightTitle: String? = nil,
        leftIds: [String]? = nil,
        rightIds: [String]? = nil,
        pairs: [PerspectivePair]? = nil
    ) {
        self.id = id
        self.shape = shape
        self.title = title
        self.subtitle = subtitle
        self.items = items
        self.uturnId = uturnId
        self.leftTitle = leftTitle
        self.rightTitle = rightTitle
        self.leftIds = leftIds
        self.rightIds = rightIds
        self.pairs = pairs
    }

    public var allReferencedPhraseIds: [String] {
        switch shape {
        case .scale:
            return items ?? []
        case .contrast:
            return (leftIds ?? []) + (rightIds ?? [])
        case .perspective:
            return (pairs ?? []).flatMap { [$0.a, $0.b] }
        }
    }
}

public struct StoryChain: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let nodeIds: [String]
    public let links: [LogicType]
    public let spans: [String]
    public let fullEn: String
    public let fullVi: String

    public init(
        id: String,
        title: String,
        nodeIds: [String],
        links: [LogicType],
        spans: [String],
        fullEn: String,
        fullVi: String
    ) {
        self.id = id
        self.title = title
        self.nodeIds = nodeIds
        self.links = links
        self.spans = spans
        self.fullEn = fullEn
        self.fullVi = fullVi
    }
}

// MARK: - 3. Nuance Axes (Horizontal Boundary & Progression Tracks — extension.md)

public struct NuanceAxisStop: Codable, Hashable, Identifiable, Sendable {
    public let phraseId: String
    public let shortTag: String         // 2-3 word nuance label on card
    public let shortMeaning: String     // Ultra-short Vietnamese meaning on card
    public let boundaryNote: String     // Why it cannot be swapped with adjacent stops on this axis

    public var id: String { phraseId }

    public init(
        phraseId: String,
        shortTag: String,
        shortMeaning: String,
        boundaryNote: String
    ) {
        self.phraseId = phraseId
        self.shortTag = shortTag
        self.shortMeaning = shortMeaning
        self.boundaryNote = boundaryNote
    }
}

public struct NuanceAxis: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let leftAnchor: String
    public let rightAnchor: String
    public let stops: [NuanceAxisStop]

    public init(
        id: String,
        title: String,
        leftAnchor: String,
        rightAnchor: String,
        stops: [NuanceAxisStop]
    ) {
        self.id = id
        self.title = title
        self.leftAnchor = leftAnchor
        self.rightAnchor = rightAnchor
        self.stops = stops
    }
}

// MARK: - 4. Spectrum Spotlight & Studio Models

public enum CardHighlightState: Equatable, Sendable {
    case normal
    case selected
    case linkedTarget
    case dimmed
}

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

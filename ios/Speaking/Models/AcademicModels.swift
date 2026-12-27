import Foundation

// MARK: - Academic Speaking & Q&A Models (academic_spec.md)

public enum AcademicSlot: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case opener
    case core
    case closer

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .opener: return "Opener"
        case .core: return "Core"
        case .closer: return "Closer"
        }
    }

    public var subtitle: String {
        switch self {
        case .opener: return "Frame & Transition"
        case .core: return "Action & Argument"
        case .closer: return "Scope & Nuance"
        }
    }

    public var stepNumber: String {
        switch self {
        case .opener: return "1"
        case .core: return "2"
        case .closer: return "3"
        }
    }

    public var palette: DomainPalette {
        switch self {
        case .opener: return .blue
        case .core: return .violet
        case .closer: return .teal
        }
    }

    public var symbolName: String {
        switch self {
        case .opener: return "text.quote"
        case .core: return "bolt.horizontal.fill"
        case .closer: return "slider.horizontal.3"
        }
    }
}

public enum AcademicContext: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case presentation
    case qa

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .presentation: return "Presentation"
        case .qa: return "Q&A"
        }
    }

    public var fullLabel: String {
        switch self {
        case .presentation: return "Presentation Flow"
        case .qa: return "Q&A & Defense"
        }
    }

    public var symbolName: String {
        switch self {
        case .presentation: return "rectangle.on.rectangle.angled"
        case .qa: return "bubble.left.and.exclamationmark.bubble.right"
        }
    }

    public var palette: DomainPalette {
        switch self {
        case .presentation: return .indigo
        case .qa: return .orange
        }
    }
}

public struct AcademicChunkGroup: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let slot: AcademicSlot
    public let title: String
    public let subtitleVi: String
    public let icon: String

    public init(
        id: String,
        slot: AcademicSlot,
        title: String,
        subtitleVi: String,
        icon: String
    ) {
        self.id = id
        self.slot = slot
        self.title = title
        self.subtitleVi = subtitleVi
        self.icon = icon
    }
}

public struct AcademicChunk: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let slot: AcademicSlot
    public let groupId: String
    public let template: String
    public let spokenForm: String
    public let grammarTag: String
    public let meaningVi: String
    public let nuanceNote: String
    public let defaultX: String?
    public let defaultY: String?

    public var hasSlotX: Bool {
        spokenForm.contains("[X]") || template.contains("[X]")
    }

    public var hasSlotY: Bool {
        spokenForm.contains("[Y]") || template.contains("[Y]")
    }

    public init(
        id: String,
        slot: AcademicSlot,
        groupId: String,
        template: String,
        spokenForm: String,
        grammarTag: String,
        meaningVi: String,
        nuanceNote: String,
        defaultX: String? = nil,
        defaultY: String? = nil
    ) {
        self.id = id
        self.slot = slot
        self.groupId = groupId
        self.template = template
        self.spokenForm = spokenForm
        self.grammarTag = grammarTag
        self.meaningVi = meaningVi
        self.nuanceNote = nuanceNote
        self.defaultX = defaultX
        self.defaultY = defaultY
    }
}

public struct AcademicExample: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let openerId: String
    public let coreId: String
    public let closerId: String
    public let openerSpan: String
    public let coreSpan: String
    public let closerSpan: String
    public let fullEn: String
    public let fullVi: String

    public init(
        id: String,
        openerId: String,
        coreId: String,
        closerId: String,
        openerSpan: String,
        coreSpan: String,
        closerSpan: String,
        fullEn: String,
        fullVi: String
    ) {
        self.id = id
        self.openerId = openerId
        self.coreId = coreId
        self.closerId = closerId
        self.openerSpan = openerSpan
        self.coreSpan = coreSpan
        self.closerSpan = closerSpan
        self.fullEn = fullEn
        self.fullVi = fullVi
    }

    public func chunkId(for slot: AcademicSlot) -> String {
        switch slot {
        case .opener: return openerId
        case .core: return coreId
        case .closer: return closerId
        }
    }

    public func span(for slot: AcademicSlot) -> String {
        switch slot {
        case .opener: return openerSpan
        case .core: return coreSpan
        case .closer: return closerSpan
        }
    }
}

public struct AcademicFormula: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let context: AcademicContext
    public let order: Int
    public let title: String
    public let subtitleVi: String
    public let triggerVi: String
    public let icon: String
    public let openerGroupIds: [String]
    public let coreGroupIds: [String]
    public let closerGroupIds: [String]
    public let examples: [AcademicExample]

    public init(
        id: String,
        context: AcademicContext,
        order: Int,
        title: String,
        subtitleVi: String,
        triggerVi: String,
        icon: String,
        openerGroupIds: [String],
        coreGroupIds: [String],
        closerGroupIds: [String],
        examples: [AcademicExample]
    ) {
        self.id = id
        self.context = context
        self.order = order
        self.title = title
        self.subtitleVi = subtitleVi
        self.triggerVi = triggerVi
        self.icon = icon
        self.openerGroupIds = openerGroupIds
        self.coreGroupIds = coreGroupIds
        self.closerGroupIds = closerGroupIds
        self.examples = examples
    }

    public func groupIds(for slot: AcademicSlot) -> [String] {
        switch slot {
        case .opener: return openerGroupIds
        case .core: return coreGroupIds
        case .closer: return closerGroupIds
        }
    }
}

public struct AcademicQAPrompt: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let formulaId: String
    public let roleLabel: String
    public let questionEn: String
    public let questionVi: String
    public let modelAnswerEn: String
    public let modelAnswerVi: String
    public let openerSpan: String
    public let coreSpan: String
    public let closerSpan: String
    public let tipVi: String

    public init(
        id: String,
        formulaId: String,
        roleLabel: String,
        questionEn: String,
        questionVi: String,
        modelAnswerEn: String,
        modelAnswerVi: String,
        openerSpan: String,
        coreSpan: String,
        closerSpan: String,
        tipVi: String
    ) {
        self.id = id
        self.formulaId = formulaId
        self.roleLabel = roleLabel
        self.questionEn = questionEn
        self.questionVi = questionVi
        self.modelAnswerEn = modelAnswerEn
        self.modelAnswerVi = modelAnswerVi
        self.openerSpan = openerSpan
        self.coreSpan = coreSpan
        self.closerSpan = closerSpan
        self.tipVi = tipVi
    }
}

public struct AcademicFlowStep: Codable, Hashable, Sendable {
    public let stageLabel: String
    public let formulaId: String
    public let lineEn: String
    public let lineVi: String
    public let openerSpan: String
    public let coreSpan: String
    public let closerSpan: String

    public init(
        stageLabel: String,
        formulaId: String,
        lineEn: String,
        lineVi: String,
        openerSpan: String,
        coreSpan: String,
        closerSpan: String
    ) {
        self.stageLabel = stageLabel
        self.formulaId = formulaId
        self.lineEn = lineEn
        self.lineVi = lineVi
        self.openerSpan = openerSpan
        self.coreSpan = coreSpan
        self.closerSpan = closerSpan
    }
}

public struct AcademicFlowSprint: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let context: AcademicContext
    public let subtitleVi: String
    public let steps: [AcademicFlowStep]

    public init(
        id: String,
        title: String,
        context: AcademicContext,
        subtitleVi: String,
        steps: [AcademicFlowStep]
    ) {
        self.id = id
        self.title = title
        self.context = context
        self.subtitleVi = subtitleVi
        self.steps = steps
    }
}

public struct AcademicDomainPreset: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let label: String
    public let subject: String
    public let topic: String?
    public let slotX: String
    public let slotY: String
    public let condition: String?

    public init(
        id: String,
        label: String,
        subject: String,
        topic: String? = nil,
        slotX: String,
        slotY: String,
        condition: String? = nil
    ) {
        self.id = id
        self.label = label
        self.subject = subject
        self.topic = topic
        self.slotX = slotX
        self.slotY = slotY
        self.condition = condition
    }
}

public struct AcademicPack: Codable, Hashable, Sendable {
    public let groups: [AcademicChunkGroup]
    public let chunks: [AcademicChunk]
    public let formulas: [AcademicFormula]
    public let qaPrompts: [AcademicQAPrompt]
    public let flowSprints: [AcademicFlowSprint]
    public let domainPresets: [AcademicDomainPreset]

    public static let empty = AcademicPack(
        groups: [],
        chunks: [],
        formulas: [],
        qaPrompts: [],
        flowSprints: [],
        domainPresets: []
    )

    public init(
        groups: [AcademicChunkGroup] = [],
        chunks: [AcademicChunk] = [],
        formulas: [AcademicFormula] = [],
        qaPrompts: [AcademicQAPrompt] = [],
        flowSprints: [AcademicFlowSprint] = [],
        domainPresets: [AcademicDomainPreset] = []
    ) {
        self.groups = groups
        self.chunks = chunks
        self.formulas = formulas
        self.qaPrompts = qaPrompts
        self.flowSprints = flowSprints
        self.domainPresets = domainPresets
    }

    public var isEmpty: Bool {
        chunks.isEmpty && formulas.isEmpty
    }
}

// MARK: - User Pinned Talk Cheat Sheet Item

public struct PinnedAcademicCombo: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let sentenceEn: String
    public let note: String
    public let openerId: String?
    public let coreId: String?
    public let closerId: String?
    public let createdAt: Date

    public init(
        id: String = UUID().uuidString,
        sentenceEn: String,
        note: String = "",
        openerId: String? = nil,
        coreId: String? = nil,
        closerId: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.sentenceEn = sentenceEn
        self.note = note
        self.openerId = openerId
        self.coreId = coreId
        self.closerId = closerId
        self.createdAt = createdAt
    }
}

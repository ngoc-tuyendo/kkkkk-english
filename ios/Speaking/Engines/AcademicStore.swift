import Foundation
import SwiftUI
import Observation

// MARK: - Academic Sub-Tabs & Drill Enums

public enum AcademicSubTab: String, CaseIterable, Identifiable, Hashable, Sendable {
    case playbook
    case drill
    case chunks

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .playbook: return "Playbook"
        case .drill: return "Live Drill"
        case .chunks: return "Chunks"
        }
    }
}

public enum AcademicDrillMode: String, CaseIterable, Identifiable, Hashable, Sendable {
    case qaSim
    case slideSprint

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .qaSim: return "Q&A Sim"
        case .slideSprint: return "Slide Sprint"
        }
    }
}

public enum AcademicDrillDifficulty: String, CaseIterable, Identifiable, Hashable, Sendable {
    case guided
    case realQA

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .guided: return "Guided"
        case .realQA: return "Real Q&A"
        }
    }
}

public struct ResolvedAcademicSentence: Hashable, Sendable {
    public let fullEn: String
    public let openerSpan: String
    public let coreSpan: String
    public let closerSpan: String
    public let openerId: String?
    public let coreId: String?
    public let closerId: String?
    public let isSwapped: Bool
}

public struct ComposerSlotRequirements: Hashable, Sendable {
    public let needsSubject: Bool
    public let needsOpenerTopic: Bool
    public let needsCoreX: Bool
    public let needsCoreY: Bool
    public let needsCloserCondition: Bool
    public let subjectPlaceholder: String
    public let openerTopicPlaceholder: String
    public let coreXPlaceholder: String
    public let coreYPlaceholder: String
    public let closerConditionPlaceholder: String
}

// MARK: - Academic Store (Playbook + Live Drill + 3-Slot Composer)

@MainActor
@Observable
public final class AcademicStore {
    // Root Sub-Tab & Shared Search
    public var subTab: AcademicSubTab = .playbook
    public var isSearchVisible: Bool = false
    public var query: String = ""
    public var showPinnedSheet: Bool = false

    // MARK: Playbook State
    public var contextFilter: AcademicContext? = nil
    public var expandedFormulaId: String? = nil
    public var playbookHideMode: Bool = false
    public var playbookShowVietnamese: Bool = false
    public var revealedSlotsByExample: [String: Set<AcademicSlot>] = [:]
    public var swappedChunksByExample: [String: [AcademicSlot: String]] = [:]

    // MARK: Live Drill State
    public var drillMode: AcademicDrillMode = .qaSim
    public var drillDifficulty: AcademicDrillDifficulty = .guided
    public var prioritizeNeedsPractice: Bool = true
    public var qaIndex: Int = 0
    public var isQARevealed: Bool = false
    public var showQAVietnamese: Bool = false
    public var timerDuration: Int = 8 // 0 = Off, 5, 8
    public var remainingSeconds: Int = 8
    public var isTimerRunning: Bool = false
    private var timerTask: Task<Void, Never>?

    public var sprintContextFilter: AcademicContext? = nil
    public var sprintIndex: Int = 0
    public var sprintHideMode: Bool = true
    public var revealedSprintSteps: Set<Int> = []
    public var showSprintVietnamese: Bool = false

    // MARK: Chunks & Composer State
    public var activeComposerSlot: AcademicSlot = .opener
    public var selectedOpenerId: String? = nil
    public var selectedCoreId: String? = nil
    public var selectedCloserId: String? = nil
    public var composerIntentFormulaId: String? = nil
    public var composerGroupFilter: [AcademicSlot: String] = [:]
    public var activePresetId: String? = nil
    public var subjectText: String = ""
    public var openerTopicText: String = ""
    public var coreXText: String = ""
    public var coreYText: String = ""
    public var closerConditionText: String = ""
    public var inspectedChunkId: String? = nil

    public init() {}

    // MARK: - Double-Tap-to-Root Reset

    public func resetToRoot(tts: TTSService? = nil) {
        tts?.stop()
        stopTimer()
        isSearchVisible = false
        query = ""
        contextFilter = nil
        expandedFormulaId = nil
        inspectedChunkId = nil
        showPinnedSheet = false
        composerIntentFormulaId = nil
        composerGroupFilter = [:]
    }

    // MARK: - Playbook Logic

    public func filteredFormulas(in dataset: MergedDataset) -> [AcademicFormula] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return dataset.academic.formulas.filter { formula in
            if let contextFilter, formula.context != contextFilter {
                return false
            }
            if trimmed.isEmpty { return true }
            if formula.title.matchesQuery(trimmed) ||
                formula.subtitleVi.matchesQuery(trimmed) ||
                formula.triggerVi.matchesQuery(trimmed) {
                return true
            }
            return formula.examples.contains { ex in
                ex.fullEn.matchesQuery(trimmed) || ex.fullVi.matchesQuery(trimmed)
            }
        }
    }

    public func toggleFormula(_ formulaId: String) {
        if expandedFormulaId == formulaId {
            expandedFormulaId = nil
        } else {
            expandedFormulaId = formulaId
        }
    }

    public func isFormulaExpanded(_ formulaId: String) -> Bool {
        expandedFormulaId == formulaId
    }

    public func revealedSlots(for exampleId: String) -> Set<AcademicSlot> {
        revealedSlotsByExample[exampleId] ?? []
    }

    public func toggleRevealSlot(_ slot: AcademicSlot, for exampleId: String) {
        var current = revealedSlotsByExample[exampleId] ?? []
        if current.contains(slot) {
            current.remove(slot)
        } else {
            current.insert(slot)
        }
        revealedSlotsByExample[exampleId] = current
    }

    public func revealAllSlots(for exampleId: String) {
        revealedSlotsByExample[exampleId] = Set(AcademicSlot.allCases)
    }

    public func hideAllSlots(for exampleId: String) {
        revealedSlotsByExample[exampleId] = []
    }

    /// Cycles the active chunk for a slot on an example among sibling chunks in the same group.
    public func cycleSwap(slot: AcademicSlot, for example: AcademicExample, in dataset: MergedDataset) {
        let baseChunkId = example.chunkId(for: slot)
        guard let baseChunk = dataset.academicChunkMap[baseChunkId] else { return }
        let siblings = dataset.academic.chunks.filter { $0.groupId == baseChunk.groupId && $0.slot == slot }
        guard siblings.count > 1 else { return }

        let activeId = swappedChunksByExample[example.id]?[slot] ?? baseChunkId
        let currentIdx = siblings.firstIndex(where: { $0.id == activeId }) ?? 0
        let nextChunk = siblings[(currentIdx + 1) % siblings.count]

        var map = swappedChunksByExample[example.id] ?? [:]
        if nextChunk.id == baseChunkId {
            map.removeValue(forKey: slot)
        } else {
            map[slot] = nextChunk.id
        }
        swappedChunksByExample[example.id] = map
    }

    public func resetSwaps(for exampleId: String) {
        swappedChunksByExample.removeValue(forKey: exampleId)
    }

    public func activeChunkId(for slot: AcademicSlot, example: AcademicExample) -> String {
        swappedChunksByExample[example.id]?[slot] ?? example.chunkId(for: slot)
    }

    public func resolvedExample(_ example: AcademicExample, in dataset: MergedDataset) -> ResolvedAcademicSentence {
        let swaps = swappedChunksByExample[example.id] ?? [:]
        guard !swaps.isEmpty else {
            return ResolvedAcademicSentence(
                fullEn: example.fullEn,
                openerSpan: example.openerSpan,
                coreSpan: example.coreSpan,
                closerSpan: example.closerSpan,
                openerId: example.openerId,
                coreId: example.coreId,
                closerId: example.closerId,
                isSwapped: false
            )
        }

        var sentence = example.fullEn
        var openerSpan = example.openerSpan
        var coreSpan = example.coreSpan
        var closerSpan = example.closerSpan

        // Substitute swapped spans cleanly using each chunk's own natural smart default (no cross-slot collision!)
        if let newOpenerId = swaps[.opener], let chunk = dataset.academicChunkMap[newOpenerId] {
            let replacement = Self.instantiateChunk(chunk)
            if let range = sentence.range(of: openerSpan) {
                sentence.replaceSubrange(range, with: replacement)
                openerSpan = replacement
            }
        }
        if let newCoreId = swaps[.core], let chunk = dataset.academicChunkMap[newCoreId] {
            let replacement = Self.instantiateChunk(chunk)
            if let range = sentence.range(of: coreSpan) {
                sentence.replaceSubrange(range, with: replacement)
                coreSpan = replacement
            }
        }
        if let newCloserId = swaps[.closer], let chunk = dataset.academicChunkMap[newCloserId] {
            let replacement = Self.instantiateChunk(chunk)
            if let range = sentence.range(of: closerSpan) {
                sentence.replaceSubrange(range, with: replacement)
                closerSpan = replacement
            }
        }

        return ResolvedAcademicSentence(
            fullEn: sentence,
            openerSpan: openerSpan,
            coreSpan: coreSpan,
            closerSpan: closerSpan,
            openerId: swaps[.opener] ?? example.openerId,
            coreId: swaps[.core] ?? example.coreId,
            closerId: swaps[.closer] ?? example.closerId,
            isSwapped: true
        )
    }

    // MARK: - Live Drill: Q&A Simulator

    public func orderedQAPrompts(
        in dataset: MergedDataset,
        needsPracticeIds: Set<String>
    ) -> [AcademicQAPrompt] {
        let all = dataset.academic.qaPrompts
        guard prioritizeNeedsPractice, !needsPracticeIds.isEmpty else { return all }
        let priority = all.filter { needsPracticeIds.contains($0.id) }
        let rest = all.filter { !needsPracticeIds.contains($0.id) }
        return priority + rest
    }

    public func currentQAPrompt(
        in dataset: MergedDataset,
        needsPracticeIds: Set<String>
    ) -> AcademicQAPrompt? {
        let pool = orderedQAPrompts(in: dataset, needsPracticeIds: needsPracticeIds)
        guard !pool.isEmpty else { return nil }
        return pool[min(qaIndex, pool.count - 1)]
    }

    public func stepQA(
        by delta: Int,
        in dataset: MergedDataset,
        needsPracticeIds: Set<String>,
        tts: TTSService? = nil
    ) {
        let pool = orderedQAPrompts(in: dataset, needsPracticeIds: needsPracticeIds)
        guard !pool.isEmpty else { return }
        tts?.stop()
        stopTimer()
        qaIndex = (qaIndex + delta + pool.count) % pool.count
        isQARevealed = false
        showQAVietnamese = false
        remainingSeconds = timerDuration
    }

    public func shuffleQA(
        in dataset: MergedDataset,
        needsPracticeIds: Set<String>,
        tts: TTSService? = nil
    ) {
        let pool = orderedQAPrompts(in: dataset, needsPracticeIds: needsPracticeIds)
        guard pool.count > 1 else { return }
        tts?.stop()
        stopTimer()
        var next = Int.random(in: 0..<pool.count)
        if next == qaIndex {
            next = (qaIndex + 1) % pool.count
        }
        qaIndex = next
        isQARevealed = false
        showQAVietnamese = false
        remainingSeconds = timerDuration
    }

    public func setTimerDuration(_ seconds: Int) {
        stopTimer()
        timerDuration = seconds
        remainingSeconds = seconds
    }

    public func toggleTimer() {
        if isTimerRunning {
            stopTimer()
        } else {
            startTimer()
        }
    }

    public func startTimer() {
        guard timerDuration > 0 else { return }
        stopTimer()
        remainingSeconds = timerDuration
        isTimerRunning = true
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard let self, self.isTimerRunning else { return }
                    if self.remainingSeconds > 1 {
                        self.remainingSeconds -= 1
                    } else {
                        self.remainingSeconds = 0
                        self.isTimerRunning = false
                        self.timerTask = nil
                    }
                }
            }
        }
    }

    public func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
        isTimerRunning = false
    }

    // MARK: - Live Drill: Slide Flow Sprint

    public func filteredSprints(in dataset: MergedDataset) -> [AcademicFlowSprint] {
        dataset.academic.flowSprints.filter { sprint in
            if let sprintContextFilter, sprint.context != sprintContextFilter {
                return false
            }
            return true
        }
    }

    public func currentSprint(in dataset: MergedDataset) -> AcademicFlowSprint? {
        let pool = filteredSprints(in: dataset)
        guard !pool.isEmpty else { return nil }
        return pool[min(sprintIndex, pool.count - 1)]
    }

    public func stepSprint(by delta: Int, in dataset: MergedDataset, tts: TTSService? = nil) {
        let pool = filteredSprints(in: dataset)
        guard !pool.isEmpty else { return }
        tts?.stop()
        sprintIndex = (sprintIndex + delta + pool.count) % pool.count
        revealedSprintSteps = []
        showSprintVietnamese = false
    }

    public func shuffleSprint(in dataset: MergedDataset, tts: TTSService? = nil) {
        let pool = filteredSprints(in: dataset)
        guard pool.count > 1 else { return }
        tts?.stop()
        var next = Int.random(in: 0..<pool.count)
        if next == sprintIndex {
            next = (sprintIndex + 1) % pool.count
        }
        sprintIndex = next
        revealedSprintSteps = []
        showSprintVietnamese = false
    }

    public func toggleSprintStepReveal(_ stepIndex: Int) {
        if revealedSprintSteps.contains(stepIndex) {
            revealedSprintSteps.remove(stepIndex)
        } else {
            revealedSprintSteps.insert(stepIndex)
        }
    }

    // MARK: - Chunks & Composer Logic

    public func ensureDefaultComposerSelection(in dataset: MergedDataset) {
        if selectedOpenerId == nil {
            selectedOpenerId = dataset.academic.chunks.first(where: { $0.slot == .opener })?.id
        }
        if selectedCoreId == nil {
            selectedCoreId = dataset.academic.chunks.first(where: { $0.slot == .core })?.id
        }
        if selectedCloserId == nil {
            selectedCloserId = dataset.academic.chunks.first(where: { $0.slot == .closer })?.id
        }
    }

    public var isUsingSmartAuto: Bool {
        activePresetId == nil &&
        subjectText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        openerTopicText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        coreXText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        coreYText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        closerConditionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public func clearToSmartAuto() {
        activePresetId = nil
        subjectText = ""
        openerTopicText = ""
        coreXText = ""
        coreYText = ""
        closerConditionText = ""
    }

    public func applyPreset(_ preset: AcademicDomainPreset) {
        activePresetId = preset.id
        subjectText = preset.subject
        openerTopicText = preset.topic ?? ""
        coreXText = preset.slotX
        coreYText = preset.slotY
        closerConditionText = preset.condition ?? ""
    }

    /// Randomizes realistic academic slot terms so the user can drill the same frame across fresh contexts.
    public func randomizeTopicSlots() {
        let subjects = ["our model", "this framework", "our pipeline", "the proposed method", "our scheduler", "this estimator"]
        let topics = ["long-context inference", "tail latency", "generalization", "memory overhead", "cross-domain transfer", "streaming workloads"]
        let xTerms = ["sparse attention", "label noise", "lock contention", "gradient drift", "sampling bias", "quantization error", "caching overhead"]
        let yTerms = ["the dense baseline", "numerical stability", "peak throughput", "theoretical bounds", "strict latency budgets", "real-time deployment"]
        let conditions = ["low-resource", "high-noise", "out-of-distribution", "strict memory", "high-concurrency", "small-sample"]

        activePresetId = nil
        subjectText = subjects.filter { $0 != subjectText }.randomElement() ?? subjects[0]
        openerTopicText = topics.filter { $0 != openerTopicText }.randomElement() ?? topics[0]
        coreXText = xTerms.filter { $0 != coreXText }.randomElement() ?? xTerms[0]
        coreYText = yTerms.filter { $0 != coreYText }.randomElement() ?? yTerms[0]
        closerConditionText = conditions.filter { $0 != closerConditionText }.randomElement() ?? conditions[0]
    }

    public func slotRequirements(in dataset: MergedDataset) -> ComposerSlotRequirements {
        let opener = selectedOpenerId.flatMap { dataset.academicChunkMap[$0] }
        let core = selectedCoreId.flatMap { dataset.academicChunkMap[$0] }
        let closer = selectedCloserId.flatMap { dataset.academicChunkMap[$0] }
        let usesInfinitive = opener?.grammarTag.contains("V-inf") ?? false

        return ComposerSlotRequirements(
            needsSubject: !usesInfinitive,
            needsOpenerTopic: opener?.hasSlotX ?? false,
            needsCoreX: core?.hasSlotX ?? false,
            needsCoreY: core?.hasSlotY ?? false,
            needsCloserCondition: closer?.hasSlotX ?? false,
            subjectPlaceholder: "our model",
            openerTopicPlaceholder: opener?.defaultX ?? "scalability",
            coreXPlaceholder: core?.defaultX ?? "key factors",
            coreYPlaceholder: core?.defaultY ?? "the baseline",
            closerConditionPlaceholder: closer?.defaultX ?? "low-resource"
        )
    }

    public func selectedChunkId(for slot: AcademicSlot) -> String? {
        switch slot {
        case .opener: return selectedOpenerId
        case .core: return selectedCoreId
        case .closer: return selectedCloserId
        }
    }

    public func selectChunk(_ chunk: AcademicChunk) {
        switch chunk.slot {
        case .opener: selectedOpenerId = chunk.id
        case .core: selectedCoreId = chunk.id
        case .closer: selectedCloserId = chunk.id
        }
    }

    public func groups(for slot: AcademicSlot, in dataset: MergedDataset) -> [AcademicChunkGroup] {
        dataset.academic.groups.filter { $0.slot == slot }
    }

    public func isGroupRecommended(_ groupId: String, for slot: AcademicSlot, in dataset: MergedDataset) -> Bool {
        guard let formulaId = composerIntentFormulaId,
              let formula = dataset.academicFormulaMap[formulaId] else {
            return true
        }
        return formula.groupIds(for: slot).contains(groupId)
    }

    public func filteredChunks(for slot: AcademicSlot, in dataset: MergedDataset) -> [AcademicChunk] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let activeGroup = composerGroupFilter[slot]
        let all = dataset.academic.chunks.filter { chunk in
            guard chunk.slot == slot else { return false }
            if let activeGroup, chunk.groupId != activeGroup {
                return false
            }
            if trimmed.isEmpty { return true }
            return chunk.template.matchesQuery(trimmed) ||
                chunk.meaningVi.matchesQuery(trimmed) ||
                chunk.nuanceNote.matchesQuery(trimmed) ||
                (dataset.academicGroupMap[chunk.groupId]?.title.matchesQuery(trimmed) ?? false)
        }

        // If an intent formula is active, bubble recommended chunks to the top
        guard let formulaId = composerIntentFormulaId,
              let formula = dataset.academicFormulaMap[formulaId] else {
            return all
        }
        let recGroups = Set(formula.groupIds(for: slot))
        let recommended = all.filter { recGroups.contains($0.groupId) }
        let others = all.filter { !recGroups.contains($0.groupId) }
        return recommended + others
    }

    public func applyIntentFormulaToComposer(_ formula: AcademicFormula, in dataset: MergedDataset) {
        composerIntentFormulaId = formula.id
        composerGroupFilter = [:]
        if let ex = formula.examples.first {
            selectedOpenerId = ex.openerId
            selectedCoreId = ex.coreId
            selectedCloserId = ex.closerId
        }
    }

    public func shuffleComposer(in dataset: MergedDataset) {
        let formula = composerIntentFormulaId.flatMap { dataset.academicFormulaMap[$0] }

        func pick(for slot: AcademicSlot, current: String?) -> String? {
            var pool = dataset.academic.chunks.filter { $0.slot == slot }
            if let formula {
                let rec = Set(formula.groupIds(for: slot))
                let scoped = pool.filter { rec.contains($0.groupId) }
                if !scoped.isEmpty { pool = scoped }
            }
            guard !pool.isEmpty else { return current }
            if pool.count == 1 { return pool[0].id }
            let filtered = pool.filter { $0.id != current }
            return (filtered.randomElement() ?? pool.randomElement())?.id
        }

        selectedOpenerId = pick(for: .opener, current: selectedOpenerId)
        selectedCoreId = pick(for: .core, current: selectedCoreId)
        selectedCloserId = pick(for: .closer, current: selectedCloserId)
    }

    /// Assembles a grammatically clean spoken English sentence from the 3 selected chunks + per-role dynamic slots.
    public func composedSentence(in dataset: MergedDataset) -> ResolvedAcademicSentence? {
        guard let oId = selectedOpenerId, let opener = dataset.academicChunkMap[oId],
              let cId = selectedCoreId, let core = dataset.academicChunkMap[cId],
              let clId = selectedCloserId, let closer = dataset.academicChunkMap[clId] else {
            return nil
        }

        let cleanSubject = Self.nonEmpty(subjectText) ?? "our model"
        let openerSpan = Self.instantiateChunk(opener, overrideX: Self.nonEmpty(openerTopicText))
        let closerSpan = Self.instantiateChunk(closer, overrideX: Self.nonEmpty(closerConditionText))

        let usesInfinitive = opener.grammarTag.contains("V-inf")
        let rawCore = usesInfinitive ? core.template : core.spokenForm
        let resolvedCoreX = Self.nonEmpty(coreXText) ?? core.defaultX ?? "key factors"
        let resolvedCoreY = Self.nonEmpty(coreYText) ?? core.defaultY ?? "the baseline"
        let coreSpan = Self.substituteSlots(rawCore, slotX: resolvedCoreX, slotY: resolvedCoreY)

        let sentence: String
        if usesInfinitive {
            sentence = "\(openerSpan) \(coreSpan) \(closerSpan)."
        } else {
            sentence = "\(openerSpan) \(cleanSubject) \(coreSpan) \(closerSpan)."
        }

        return ResolvedAcademicSentence(
            fullEn: sentence,
            openerSpan: openerSpan,
            coreSpan: coreSpan,
            closerSpan: closerSpan,
            openerId: opener.id,
            coreId: core.id,
            closerId: closer.id,
            isSwapped: false
        )
    }

    // MARK: - Helpers: Substitution & 3-Slot AttributedString Highlighting

    private static func nonEmpty(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    public static func instantiateChunk(
        _ chunk: AcademicChunk,
        overrideX: String? = nil,
        overrideY: String? = nil
    ) -> String {
        let x = nonEmpty(overrideX) ?? chunk.defaultX ?? "key factors"
        let y = nonEmpty(overrideY) ?? chunk.defaultY ?? "the baseline"
        return substituteSlots(chunk.spokenForm, slotX: x, slotY: y)
    }

    public static func substituteSlots(_ raw: String, slotX: String, slotY: String) -> String {
        raw
            .replacingOccurrences(of: "[X]", with: slotX)
            .replacingOccurrences(of: "[Y]", with: slotY)
    }

    public static func buildAttributedSentence(
        fullSentence: String,
        openerSpan: String,
        coreSpan: String,
        closerSpan: String,
        isHideMode: Bool,
        revealedSlots: Set<AcademicSlot>,
        hiddenSlots: Set<AcademicSlot> = Set(AcademicSlot.allCases),
        revealBaseURL: String = "academic://reveal"
    ) -> AttributedString {
        var attributed = AttributedString(fullSentence)
        attributed.foregroundColor = AppTheme.textPrimary

        let slotEntries: [(AcademicSlot, String)] = [
            (.opener, openerSpan),
            (.core, coreSpan),
            (.closer, closerSpan)
        ]

        var located: [(slot: AcademicSlot, range: Range<AttributedString.Index>)] = []
        for (slot, span) in slotEntries {
            guard !span.isEmpty, let range = attributed.range(of: span) else { continue }
            located.append((slot, range))
        }

        // Replace in descending order so indices remain valid
        located.sort { $0.range.lowerBound > $1.range.lowerBound }

        for entry in located {
            let palette = entry.slot.palette
            let shouldHide = isHideMode && hiddenSlots.contains(entry.slot) && !revealedSlots.contains(entry.slot)
            if shouldHide {
                var mask = AttributedString(" [ ??? · \(entry.slot.label.uppercased()) ] ")
                mask.foregroundColor = palette.text
                mask.backgroundColor = palette.softBg
                mask.font = .system(size: 13.5, weight: .bold)
                mask.link = URL(string: "\(revealBaseURL)/\(entry.slot.rawValue)")
                attributed.replaceSubrange(entry.range, with: mask)
            } else {
                attributed[entry.range].foregroundColor = palette.text
                attributed[entry.range].backgroundColor = palette.softBg
                attributed[entry.range].font = .system(size: 15.5, weight: .semibold)
            }
        }

        return attributed
    }
}

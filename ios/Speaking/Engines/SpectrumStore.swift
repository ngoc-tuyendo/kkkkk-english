import Foundation
import Observation

// MARK: - Multi-Dimensional Filter State (spec.md §5.1)

public enum MasteryFilter: String, Equatable, Hashable, CaseIterable, Sendable {
    case unmastered
    case mastered
}

public struct SpectrumFilter: Equatable, Hashable, Sendable {
    public var tier: Int? = nil           // nil = All, 1 = Tier 1 (80/20), 2 = Tier 2
    public var verb: VerbID? = nil
    public var shape: LaneShape? = nil
    public var onlyVIngTrap: Bool = false
    public var mastery: MasteryFilter? = nil
    public var query: String = ""

    public var onlyUnmastered: Bool {
        get { mastery == .unmastered }
        set { mastery = newValue ? .unmastered : (mastery == .unmastered ? nil : mastery) }
    }

    public var onlyMastered: Bool {
        get { mastery == .mastered }
        set { mastery = newValue ? .mastered : (mastery == .mastered ? nil : mastery) }
    }

    public init(
        tier: Int? = nil,
        verb: VerbID? = nil,
        shape: LaneShape? = nil,
        onlyVIngTrap: Bool = false,
        onlyUnmastered: Bool = false,
        mastery: MasteryFilter? = nil,
        query: String = ""
    ) {
        self.tier = tier
        self.verb = verb
        self.shape = shape
        self.onlyVIngTrap = onlyVIngTrap
        self.mastery = mastery ?? (onlyUnmastered ? .unmastered : nil)
        self.query = query
    }

    public var hasActivePhraseFilter: Bool {
        tier != nil ||
        verb != nil ||
        onlyVIngTrap ||
        mastery != nil ||
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var hasAnyFilter: Bool {
        hasActivePhraseFilter || shape != nil
    }
}

// MARK: - Spectrum & Spotlight Graph Engine (spec.md §5.1)

@MainActor
@Observable
public final class SpectrumStore {
    public var filter: SpectrumFilter
    public var isSearchVisible: Bool = false

    public var selectedId: String? = nil
    public var isClause2Revealed: Bool = false
    public var scrollToPhraseId: String? = nil
    public var expandedLaneId: String? = nil

    private var cachedSearchIndex: [String: String] = [:]
    private var indexedPhraseCount: Int = -1

    public init(defaultTierFilter: Int? = nil) {
        self.filter = SpectrumFilter(tier: defaultTierFilter)
    }

    // MARK: - Search Index (Diacritic-Insensitive + đ/Đ -> d)

    private func ensureSearchIndex(for dataset: MergedDataset) {
        if indexedPhraseCount == dataset.phrases.count && !cachedSearchIndex.isEmpty {
            return
        }
        var index: [String: String] = [:]
        index.reserveCapacity(dataset.phrases.count)
        for p in dataset.phrases {
            let combined = "\(p.phrase) \(p.verb.rawValue) \(p.nuanceTag) \(p.meaning) \(p.trapNote) \(p.example.fullSentenceEn) \(p.example.fullSentenceVi)"
            index[p.id] = combined.normalizedForSearch()
        }
        cachedSearchIndex = index
        indexedPhraseCount = dataset.phrases.count
    }

    public func invalidateIndex() {
        cachedSearchIndex = [:]
        indexedPhraseCount = -1
    }

    // MARK: - Filtering & Spotlight Queries

    public func matchingPhraseIds(in dataset: MergedDataset, masteredIds: Set<String>) -> Set<String> {
        ensureSearchIndex(for: dataset)
        let normalizedQuery = filter.query
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .normalizedForSearch()

        var matched = Set<String>()
        matched.reserveCapacity(dataset.phrases.count)

        for phrase in dataset.phrases {
            if let tier = filter.tier, phrase.tier != tier { continue }
            if let verb = filter.verb, phrase.verb != verb { continue }
            if filter.onlyVIngTrap && !phrase.vIngTrap { continue }
            switch filter.mastery {
            case .unmastered:
                if masteredIds.contains(phrase.id) { continue }
            case .mastered:
                if !masteredIds.contains(phrase.id) { continue }
            case nil:
                break
            }
            if !normalizedQuery.isEmpty {
                let haystack = cachedSearchIndex[phrase.id] ?? ""
                if !haystack.contains(normalizedQuery) { continue }
            }
            matched.insert(phrase.id)
        }
        return matched
    }

    public func visibleLanes(in dataset: MergedDataset, masteredIds: Set<String>) -> [SpectrumLane] {
        let matchedIds = matchingPhraseIds(in: dataset, masteredIds: masteredIds)
        return dataset.lanes.filter { lane in
            if let shape = filter.shape, lane.shape != shape {
                return false
            }
            if !filter.hasActivePhraseFilter {
                return true
            }
            return lane.allReferencedPhraseIds.contains { matchedIds.contains($0) }
        }
    }

    public func highlightState(
        for phraseId: String,
        in dataset: MergedDataset,
        matchedIds: Set<String>
    ) -> CardHighlightState {
        if let selectedId, let selectedPhrase = dataset.phraseMap[selectedId] {
            if phraseId == selectedId {
                return .selected
            }
            if phraseId == selectedPhrase.example.targetId {
                return .linkedTarget
            }
            return .dimmed
        }
        if filter.hasActivePhraseFilter {
            return matchedIds.contains(phraseId) ? .normal : .dimmed
        }
        return .normal
    }

    public func selectedPhrase(in dataset: MergedDataset) -> PhraseItem? {
        guard let selectedId else { return nil }
        return dataset.phraseMap[selectedId]
    }

    public func linkedTargetPhrase(in dataset: MergedDataset) -> PhraseItem? {
        guard let current = selectedPhrase(in: dataset) else { return nil }
        return dataset.phraseMap[current.example.targetId]
    }

    // MARK: - Actions

    public func toggleLane(_ laneId: String) {
        if expandedLaneId == laneId {
            expandedLaneId = nil
        } else {
            expandedLaneId = laneId
        }
    }

    public func isLaneExpanded(_ laneId: String) -> Bool {
        expandedLaneId == laneId
    }

    public func selectPhrase(_ id: String?, tts: TTSService? = nil) {
        tts?.stop()
        if selectedId == id {
            selectedId = nil
            isClause2Revealed = false
        } else {
            selectedId = id
            isClause2Revealed = false
        }
    }

    public func closeInspector(tts: TTSService? = nil) {
        tts?.stop()
        selectedId = nil
        isClause2Revealed = false
    }

    public func revealClause2() {
        isClause2Revealed = true
    }

    /// Jumps from the currently selected phrase to its cross-verb target phrase,
    /// relaxing any incompatible filters so the target card is guaranteed to be visible.
    public func jumpToPartner(in dataset: MergedDataset, masteredIds: Set<String>, tts: TTSService? = nil) {
        guard let current = selectedPhrase(in: dataset) else {
            return
        }
        focusPhrase(current.example.targetId, in: dataset, masteredIds: masteredIds, tts: tts)
    }

    /// Focuses any phrase in Spectrum: relaxes incompatible filters, expands its lane,
    /// selects it, and sets scrollToPhraseId.
    public func focusPhrase(_ phraseId: String, in dataset: MergedDataset, masteredIds: Set<String>, tts: TTSService? = nil) {
        guard let target = dataset.phraseMap[phraseId] else {
            return
        }
        tts?.stop()

        // Ensure target is visible under active filters
        if let activeVerb = filter.verb, activeVerb != target.verb {
            filter.verb = nil
        }
        if let activeTier = filter.tier, activeTier != target.tier {
            filter.tier = nil
        }
        if filter.onlyVIngTrap && !target.vIngTrap {
            filter.onlyVIngTrap = false
        }
        if filter.mastery == .unmastered && masteredIds.contains(target.id) {
            filter.mastery = nil
        } else if filter.mastery == .mastered && !masteredIds.contains(target.id) {
            filter.mastery = nil
        }
        if !filter.query.isEmpty {
            filter.query = ""
        }
        if let activeShape = filter.shape {
            let targetLaneIds = Set(dataset.laneIdsByPhrase[target.id] ?? [])
            let targetInShape = dataset.lanes.contains { targetLaneIds.contains($0.id) && $0.shape == activeShape }
            if !targetInShape {
                filter.shape = nil
            }
        }

        selectedId = target.id
        isClause2Revealed = false
        let targetLanes = dataset.laneIdsByPhrase[target.id] ?? []
        if let currentExpanded = expandedLaneId, targetLanes.contains(currentExpanded) {
            // Keep current lane expanded if target is in the same lane
        } else if let firstTargetLane = targetLanes.first {
            expandedLaneId = firstTargetLane
        }
        scrollToPhraseId = target.id
    }

    public func clearScrollTarget() {
        scrollToPhraseId = nil
    }

    public func clearAllFilters() {
        filter = SpectrumFilter()
        isSearchVisible = false
    }

    public func resetToRoot(tts: TTSService? = nil) {
        tts?.stop()
        selectedId = nil
        isClause2Revealed = false
        expandedLaneId = nil
        isSearchVisible = false
        filter = SpectrumFilter()
    }
}

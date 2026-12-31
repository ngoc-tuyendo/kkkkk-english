import Foundation
import Observation

// MARK: - Selection Identifier for a Stop inside a Specific Axis

public struct SelectedAxisStop: Identifiable, Hashable, Sendable {
    public let axisId: String
    public let phraseId: String

    public var id: String { "\(axisId)::\(phraseId)" }

    public init(axisId: String, phraseId: String) {
        self.axisId = axisId
        self.phraseId = phraseId
    }
}

// MARK: - Nuance Axes Store (extension.md)

@MainActor
@Observable
public final class NuanceAxesStore {
    public var verbFilter: VerbID? = nil
    public var query: String = ""
    public var isSearchVisible: Bool = false
    public var selected: SelectedAxisStop? = nil
    public var expandedAxisId: String? = nil

    public init() {}

    public var hasActiveFilter: Bool {
        verbFilter != nil || !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public func filteredAxes(in dataset: MergedDataset) -> [NuanceAxis] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedQuery = trimmedQuery.normalizedForSearch()

        return dataset.axes.filter { axis in
            if let verbFilter {
                let containsVerb = axis.stops.contains { stop in
                    dataset.phraseMap[stop.phraseId]?.verb == verbFilter
                }
                if !containsVerb { return false }
            }

            if !normalizedQuery.isEmpty {
                let axisHeaderMatch = "\(axis.title) \(axis.leftAnchor) \(axis.rightAnchor)"
                    .normalizedForSearch()
                    .contains(normalizedQuery)
                if axisHeaderMatch { return true }

                return axis.stops.contains { stop in
                    stopMatchesQuery(stop, normalizedQuery: normalizedQuery, dataset: dataset)
                }
            }

            return true
        }
    }

    public func isStopHighlighted(_ stop: NuanceAxisStop, in dataset: MergedDataset) -> Bool {
        guard hasActiveFilter else { return true }

        let verbMatches: Bool = {
            guard let verbFilter else { return true }
            return dataset.phraseMap[stop.phraseId]?.verb == verbFilter
        }()

        let normalizedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines).normalizedForSearch()
        let queryMatches = normalizedQuery.isEmpty
            ? true
            : stopMatchesQuery(stop, normalizedQuery: normalizedQuery, dataset: dataset)

        return verbMatches && queryMatches
    }

    public func axisCount(for verb: VerbID, in dataset: MergedDataset) -> Int {
        dataset.axes.filter { axis in
            axis.stops.contains { dataset.phraseMap[$0.phraseId]?.verb == verb }
        }.count
    }

    public func masteryProgress(
        in dataset: MergedDataset,
        masteredIds: Set<String>
    ) -> (mastered: Int, total: Int) {
        let uniquePhraseIds = Set(
            dataset.axes
                .flatMap { $0.stops.map(\.phraseId) }
                .filter { dataset.phraseMap[$0] != nil }
        )
        let mastered = uniquePhraseIds.filter { masteredIds.contains($0) }.count
        return (mastered, uniquePhraseIds.count)
    }

    public func resolvedSelection(in dataset: MergedDataset) -> (axis: NuanceAxis, stopIndex: Int, stop: NuanceAxisStop, phrase: PhraseItem)? {
        guard let selected,
              let axis = dataset.axes.first(where: { $0.id == selected.axisId }),
              let idx = axis.stops.firstIndex(where: { $0.phraseId == selected.phraseId }),
              let phrase = dataset.phraseMap[selected.phraseId] else {
            return nil
        }
        return (axis, idx, axis.stops[idx], phrase)
    }

    public func toggleAxis(_ axisId: String) {
        if expandedAxisId == axisId {
            expandedAxisId = nil
        } else {
            expandedAxisId = axisId
        }
    }

    public func isAxisExpanded(_ axisId: String) -> Bool {
        expandedAxisId == axisId
    }

    public func select(axisId: String, phraseId: String, tts: TTSService? = nil) {
        tts?.stop()
        let candidate = SelectedAxisStop(axisId: axisId, phraseId: phraseId)
        if selected == candidate {
            selected = nil
        } else {
            selected = candidate
            expandedAxisId = axisId
        }
    }

    public func selectStop(axisId: String, phraseId: String, tts: TTSService? = nil) {
        tts?.stop()
        selected = SelectedAxisStop(axisId: axisId, phraseId: phraseId)
        expandedAxisId = axisId
    }

    public func closeInspector(tts: TTSService? = nil) {
        tts?.stop()
        selected = nil
    }

    public func stepOnAxis(delta: Int, in dataset: MergedDataset, tts: TTSService? = nil) {
        guard let current = resolvedSelection(in: dataset) else { return }
        let nextIndex = current.stopIndex + delta
        guard nextIndex >= 0, nextIndex < current.axis.stops.count else { return }
        tts?.stop()
        selected = SelectedAxisStop(
            axisId: current.axis.id,
            phraseId: current.axis.stops[nextIndex].phraseId
        )
    }

    public func clearFilters() {
        verbFilter = nil
        query = ""
        isSearchVisible = false
    }

    public func resetToRoot(tts: TTSService? = nil) {
        tts?.stop()
        selected = nil
        expandedAxisId = nil
        clearFilters()
    }

    private func stopMatchesQuery(
        _ stop: NuanceAxisStop,
        normalizedQuery: String,
        dataset: MergedDataset
    ) -> Bool {
        guard let phrase = dataset.phraseMap[stop.phraseId] else { return false }
        let haystack = "\(phrase.phrase) \(phrase.verb.rawValue) \(stop.shortTag) \(stop.shortMeaning) \(stop.boundaryNote) \(phrase.meaning)"
            .normalizedForSearch()
        return haystack.contains(normalizedQuery)
    }
}

import Foundation
import SwiftUI
import Observation

// MARK: - Cross-Verb Shuffle & Active Recall Engine (spec.md §5.2)

@MainActor
@Observable
public final class StudioEngine {
    public var mode: StudioMode = .twoStop {
        didSet {
            if oldValue != mode {
                currentIndex = 0
                revealedIndices = []
                showVietnamese = false
            }
        }
    }

    public var startVerb: VerbID? = nil {
        didSet {
            if oldValue != startVerb {
                currentIndex = 0
                revealedIndices = []
            }
        }
    }

    public var logicFilter: LogicType? = nil {
        didSet {
            if oldValue != logicFilter {
                currentIndex = 0
                revealedIndices = []
            }
        }
    }

    public var tierFilter: Int? = nil {
        didSet {
            if oldValue != tierFilter {
                currentIndex = 0
                revealedIndices = []
            }
        }
    }

    public var currentIndex: Int = 0
    public var isHideMode: Bool = true
    public var revealedIndices: Set<Int> = []
    public var showVietnamese: Bool = false
    public private(set) var isShuffling: Bool = false

    private var shuffleTask: Task<Void, Never>?

    public init(defaultTierFilter: Int? = nil) {
        self.tierFilter = defaultTierFilter
    }

    // MARK: - Filtered Pool

    public func pool(from dataset: MergedDataset) -> [StudioCardItem] {
        switch mode {
        case .twoStop:
            return dataset.phrases.compactMap { phrase in
                if let startVerb, phrase.verb != startVerb { return nil }
                if let logicFilter, phrase.example.logicType != logicFilter { return nil }
                if let tierFilter, phrase.tier != tierFilter { return nil }
                guard let target = dataset.phraseMap[phrase.example.targetId] else { return nil }
                return StudioCardItem(
                    id: "2stop-\(phrase.id)",
                    title: "\(phrase.verb.rawValue) → \(target.verb.rawValue)",
                    nodes: [phrase, target],
                    links: [phrase.example.logicType],
                    spans: [phrase.example.clause1En, phrase.example.clause2En],
                    fullEn: phrase.example.fullSentenceEn,
                    fullVi: phrase.example.fullSentenceVi
                )
            }

        case .threeStop:
            return dataset.chains.compactMap { chain in
                let nodes = chain.nodeIds.compactMap { dataset.phraseMap[$0] }
                guard nodes.count == 3 else { return nil }
                if let startVerb, nodes[0].verb != startVerb { return nil }
                if let logicFilter, !chain.links.contains(logicFilter) { return nil }
                if let tierFilter, nodes[0].tier != tierFilter { return nil }
                return StudioCardItem(
                    id: chain.id,
                    title: chain.title,
                    nodes: nodes,
                    links: chain.links,
                    spans: chain.spans,
                    fullEn: chain.fullEn,
                    fullVi: chain.fullVi
                )
            }
        }
    }

    public func currentItem(from dataset: MergedDataset) -> StudioCardItem? {
        let items = pool(from: dataset)
        guard !items.isEmpty else { return nil }
        let safeIndex = min(max(0, currentIndex), items.count - 1)
        return items[safeIndex]
    }

    public func masteryProgress(
        for targetMode: StudioMode? = nil,
        in dataset: MergedDataset,
        studioMasteredIds: Set<String>
    ) -> (mastered: Int, total: Int) {
        let activeMode = targetMode ?? mode
        let allIds: [String]
        switch activeMode {
        case .twoStop:
            allIds = dataset.phrases.compactMap { phrase in
                dataset.phraseMap[phrase.example.targetId] != nil ? "2stop-\(phrase.id)" : nil
            }
        case .threeStop:
            allIds = dataset.chains.compactMap { chain in
                let validCount = chain.nodeIds.reduce(0) { $0 + (dataset.phraseMap[$1] != nil ? 1 : 0) }
                return validCount == 3 ? chain.id : nil
            }
        }
        let mastered = allIds.reduce(0) { $0 + (studioMasteredIds.contains($1) ? 1 : 0) }
        return (mastered, allIds.count)
    }

    // MARK: - Shuffle & Active Recall Actions

    public func shuffle(in dataset: MergedDataset, tts: TTSService? = nil, reduceMotion: Bool = false) {
        let items = pool(from: dataset)
        guard !items.isEmpty else { return }

        tts?.stop()
        shuffleTask?.cancel()
        revealedIndices = []
        showVietnamese = false

        guard items.count >= 2 else {
            currentIndex = 0
            return
        }

        let targetIndex = pickDifferentIndex(count: items.count, excluding: currentIndex)

        if reduceMotion {
            currentIndex = targetIndex
            isShuffling = false
            return
        }

        isShuffling = true
        shuffleTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let previewSteps = min(3, items.count)
            for _ in 0..<previewSteps {
                guard !Task.isCancelled else { return }
                self.currentIndex = Int.random(in: 0..<items.count)
                try? await Task.sleep(for: .milliseconds(90))
            }
            guard !Task.isCancelled else { return }
            self.currentIndex = targetIndex
            self.isShuffling = false
        }
    }

    public func step(by delta: Int, in dataset: MergedDataset, tts: TTSService? = nil) {
        let items = pool(from: dataset)
        guard !items.isEmpty else { return }
        tts?.stop()
        shuffleTask?.cancel()
        isShuffling = false
        revealedIndices = []
        showVietnamese = false
        let next = (currentIndex + delta + items.count) % items.count
        currentIndex = next
    }

    public func toggleReveal(index: Int) {
        if revealedIndices.contains(index) {
            revealedIndices.remove(index)
        } else {
            revealedIndices.insert(index)
        }
    }

    public func revealAll(nodeCount: Int) {
        for idx in 1..<nodeCount {
            revealedIndices.insert(idx)
        }
    }

    public func hideAll() {
        revealedIndices.removeAll()
    }

    public func allHiddenStopsRevealed(nodeCount: Int) -> Bool {
        guard isHideMode, nodeCount > 1 else { return true }
        return (1..<nodeCount).allSatisfy { revealedIndices.contains($0) }
    }

    public func clearFilters() {
        startVerb = nil
        logicFilter = nil
        tierFilter = nil
        currentIndex = 0
        revealedIndices = []
    }

    private func pickDifferentIndex(count: Int, excluding excluded: Int) -> Int {
        guard count > 1 else { return 0 }
        var candidate = Int.random(in: 0..<count)
        if candidate == excluded {
            candidate = (candidate + 1) % count
        }
        return candidate
    }

    // MARK: - AttributedString Highlight & Active Recall Builder (spec.md §5.2)

    public static func buildAttributedSentence(
        fullSentence: String,
        spans: [String],
        verbs: [VerbID],
        isHideMode: Bool,
        revealedIndices: Set<Int>,
        paletteResolver: (VerbID) -> DomainPalette
    ) -> AttributedString {
        struct LocatedSpan {
            let stopIndex: Int
            let range: Range<String.Index>
            let text: String
            let verb: VerbID
        }

        var located: [LocatedSpan] = []
        for (idx, span) in spans.enumerated() where idx < verbs.count {
            if let range = DataValidator.exactRanges(of: span, in: fullSentence).first {
                located.append(LocatedSpan(stopIndex: idx, range: range, text: span, verb: verbs[idx]))
            }
        }
        located.sort { $0.range.lowerBound < $1.range.lowerBound }

        var result = AttributedString()
        var cursor = fullSentence.startIndex

        for item in located {
            if item.range.lowerBound < cursor {
                continue
            }
            if cursor < item.range.lowerBound {
                var plain = AttributedString(String(fullSentence[cursor..<item.range.lowerBound]))
                plain.foregroundColor = AppTheme.textPrimary
                result.append(plain)
            }

            let palette = paletteResolver(item.verb)
            let isMasked = item.stopIndex >= 1 && isHideMode && !revealedIndices.contains(item.stopIndex)

            if isMasked {
                var token = AttributedString(" [ ??? · \(item.verb.rawValue) ] ")
                token.foregroundColor = palette.text
                token.backgroundColor = palette.softBg
                token.font = .system(size: 14, weight: .bold)
                token.link = URL(string: "speaking://reveal/\(item.stopIndex)")
                result.append(token)
            } else {
                var highlighted = AttributedString(item.text)
                highlighted.foregroundColor = palette.text
                highlighted.backgroundColor = palette.softBg
                highlighted.font = .system(size: 15, weight: .bold)
                if item.stopIndex >= 1 && isHideMode {
                    highlighted.link = URL(string: "speaking://reveal/\(item.stopIndex)")
                }
                result.append(highlighted)
            }

            cursor = item.range.upperBound
        }

        if cursor < fullSentence.endIndex {
            var tail = AttributedString(String(fullSentence[cursor..<fullSentence.endIndex]))
            tail.foregroundColor = AppTheme.textPrimary
            result.append(tail)
        }

        return result
    }
}

import Foundation
import Observation

// MARK: - Atlas Sub-Tabs (3 Separate Visual Styles for Pure Trial)

public enum AtlasSubTab: String, CaseIterable, Identifiable, Hashable, Sendable {
    case scenes
    case forces
    case storyboards

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .scenes: return "Scenes"
        case .forces: return "Forces"
        case .storyboards: return "Storyboards"
        }
    }

    public var subtitleEn: String {
        switch self {
        case .scenes: return "Tap spatial hotspots across 6 everyday scenes"
        case .forces: return "Master the physical motion behind every core verb"
        case .storyboards: return "Speak 3-beat English stories from silent comic strips"
        }
    }

    public var subtitleVi: String {
        switch self {
        case .scenes: return "Chạm điểm nóng không gian trên 6 bức tranh đời sống"
        case .forces: return "Hiểu trực giác lực vật lý & hình học của 6 động từ lõi"
        case .storyboards: return "Nhìn truyện tranh câm 3 khung → tự kể chuyện tiếng Anh"
        }
    }

    public var sprintTitle: String {
        switch self {
        case .scenes: return "Spot & Speak Sprint"
        case .forces: return "Force Diagram Sprint"
        case .storyboards: return "Silent Comic Sprint"
        }
    }
}

// MARK: - Pure Style-Specific Visual Reflex Sprint Models

public enum VisualSprintKind: Hashable, Sendable {
    case sceneHotspot(scene: IllustratedScene, hotspot: SceneHotspot)
    case forceDiagram(boardTitle: String, item: ForceDiagramItem)
    case storyboard(storyboard: VisualStoryboard, chain: StoryChain)
}

public struct VisualSprintCard: Identifiable, Hashable, Sendable {
    public let id: String
    public let kind: VisualSprintKind
    public let primaryPhraseId: String
    public let verb: VerbID
    public let enCue: String

    public init(
        id: String,
        kind: VisualSprintKind,
        primaryPhraseId: String,
        verb: VerbID,
        enCue: String
    ) {
        self.id = id
        self.kind = kind
        self.primaryPhraseId = primaryPhraseId
        self.verb = verb
        self.enCue = enCue
    }
}

public struct VisualSprintSession: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let subTab: AtlasSubTab
    public let cards: [VisualSprintCard]
    public var currentIndex: Int = 0
    public var isRevealed: Bool = false
    public var gotItCount: Int = 0
    public var retryCount: Int = 0
    public var isComplete: Bool = false

    public var currentCard: VisualSprintCard? {
        guard currentIndex >= 0 && currentIndex < cards.count else { return nil }
        return cards[currentIndex]
    }

    public var progress: Double {
        guard !cards.isEmpty else { return 0 }
        if isComplete { return 1.0 }
        return Double(currentIndex) / Double(cards.count)
    }

    public var scorePercent: Double {
        let total = gotItCount + retryCount
        guard total > 0 else { return 0 }
        return (Double(gotItCount) / Double(total)) * 100.0
    }
}

// MARK: - Selected Force Diagram Resolution

public struct ResolvedForceSelection: Equatable, Sendable {
    public let board: ForceDiagramBoard
    public let itemIndex: Int
    public let item: ForceDiagramItem
    public let phrase: PhraseItem
}

// MARK: - Atlas Sub-Tab Mastery Progress

public struct AtlasTabProgress: Equatable, Sendable {
    public let mastered: Int
    public let total: Int

    public init(mastered: Int, total: Int) {
        self.mastered = mastered
        self.total = total
    }

    public var percent: Double {
        guard total > 0 else { return 0 }
        return (Double(mastered) / Double(total)) * 100.0
    }
}

// MARK: - Visual Atlas Store

@MainActor
@Observable
public final class VisualAtlasStore {
    public var subTab: AtlasSubTab = .scenes
    public var query: String = ""
    public var isSearchVisible: Bool = false
    public var tierFilter: Int? = nil

    // Style 1: Illustrated Life Scenes
    public var selectedSceneId: String? = nil
    public var selectedHotspotId: String? = nil
    public var isSceneRecallMode: Bool = false
    public var isSceneHotspotRevealed: Bool = false
    public var peekSceneVietnamese: Bool = false

    // Style 2: Animated Geometric Force Diagrams
    public var selectedPhysicsVerb: VerbID? = nil
    public var selectedForceBoardId: String? = nil
    public var selectedForcePhraseId: String? = nil
    public var peekForceVietnamese: Bool = false

    // Style 3: Silent 3-Panel Comic Storyboards
    public var storyboardVerbFilter: VerbID? = nil
    public var selectedStoryboardId: String? = nil
    public var revealedPanelIndices: Set<Int> = []
    public var isSilentNarrateMode: Bool = true
    public var peekStoryboardVietnamese: Bool = false

    // Pure Visual Reflex Sprint Modal
    public var activeSprint: VisualSprintSession? = nil

    public init(defaultTierFilter: Int? = nil) {
        self.tierFilter = defaultTierFilter
    }

    // MARK: - Tab Reset & Navigation

    public func resetToRoot(tts: TTSService? = nil, defaultTierFilter: Int? = nil) {
        tts?.stop()
        query = ""
        isSearchVisible = false
        tierFilter = defaultTierFilter
        selectedSceneId = nil
        selectedHotspotId = nil
        isSceneHotspotRevealed = false
        peekSceneVietnamese = false

        selectedPhysicsVerb = nil
        selectedForceBoardId = nil
        selectedForcePhraseId = nil
        peekForceVietnamese = false

        storyboardVerbFilter = nil
        selectedStoryboardId = nil
        revealedPanelIndices = []
        peekStoryboardVietnamese = false
        activeSprint = nil
    }

    public func matchesTier(_ phraseId: String, in dataset: MergedDataset) -> Bool {
        guard let tier = tierFilter else { return true }
        return dataset.phraseMap[phraseId]?.tier == tier
    }

    public func masteryProgress(
        for tab: AtlasSubTab? = nil,
        in dataset: MergedDataset,
        masteredIds: Set<String>
    ) -> AtlasTabProgress {
        let target = tab ?? subTab
        let phraseIds: Set<String>
        switch target {
        case .scenes:
            phraseIds = Set(dataset.visuals.scenes.flatMap { $0.hotspots.map(\.phraseId) })
        case .forces:
            phraseIds = Set(dataset.visuals.forceBoards.flatMap { $0.items.map(\.phraseId) })
        case .storyboards:
            phraseIds = Set(
                dataset.visuals.storyboards
                    .compactMap { dataset.chainMap[$0.chainId] }
                    .flatMap(\.nodeIds)
            )
        }
        let validIds = phraseIds.filter {
            dataset.phraseMap[$0] != nil && matchesTier($0, in: dataset)
        }
        let mastered = validIds.filter { masteredIds.contains($0) }.count
        return AtlasTabProgress(mastered: mastered, total: validIds.count)
    }

    // MARK: - Style 1: Scenes Logic

    public func visibleHotspots(in scene: IllustratedScene, dataset: MergedDataset) -> [SceneHotspot] {
        guard tierFilter != nil else { return scene.hotspots }
        return scene.hotspots.filter { matchesTier($0.phraseId, in: dataset) }
    }

    public func tierFilteredScenes(in dataset: MergedDataset) -> [IllustratedScene] {
        guard tierFilter != nil else { return dataset.visuals.scenes }
        return dataset.visuals.scenes.filter { !visibleHotspots(in: $0, dataset: dataset).isEmpty }
    }

    public func filteredScenes(in dataset: MergedDataset) -> [IllustratedScene] {
        let scenes = tierFilteredScenes(in: dataset)
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return scenes }
        return scenes.filter { scene in
            if scene.title.matchesQuery(q) || scene.subtitleEn.matchesQuery(q) || scene.subtitleVi.matchesQuery(q) {
                return true
            }
            return visibleHotspots(in: scene, dataset: dataset).contains { hs in
                if hs.enCue.matchesQuery(q) { return true }
                guard let phrase = dataset.phraseMap[hs.phraseId] else { return false }
                return phrase.phrase.matchesQuery(q)
                    || phrase.meaning.matchesQuery(q)
                    || phrase.nuanceTag.matchesQuery(q)
                    || phrase.verb.rawValue.matchesQuery(q)
            }
        }
    }

    public func selectedScene(in dataset: MergedDataset) -> IllustratedScene? {
        guard let id = selectedSceneId else { return nil }
        return dataset.visuals.scenes.first { $0.id == id }
    }

    public func openScene(_ sceneId: String, in dataset: MergedDataset, tts: TTSService? = nil) {
        tts?.stop()
        selectedSceneId = sceneId
        if let scene = dataset.visuals.scenes.first(where: { $0.id == sceneId }) {
            selectedHotspotId = visibleHotspots(in: scene, dataset: dataset).first?.id ?? scene.hotspots.first?.id
        } else {
            selectedHotspotId = nil
        }
        isSceneHotspotRevealed = !isSceneRecallMode
        peekSceneVietnamese = false
    }

    public func closeScene(tts: TTSService? = nil) {
        tts?.stop()
        selectedSceneId = nil
        selectedHotspotId = nil
        isSceneHotspotRevealed = false
        peekSceneVietnamese = false
    }

    public func selectHotspot(_ hotspotId: String, tts: TTSService? = nil) {
        tts?.stop()
        selectedHotspotId = hotspotId
        isSceneHotspotRevealed = !isSceneRecallMode
        peekSceneVietnamese = false
    }

    public func stepHotspot(delta: Int, in scene: IllustratedScene, tts: TTSService? = nil) {
        guard !scene.hotspots.isEmpty else { return }
        let currentIdx = scene.hotspots.firstIndex { $0.id == selectedHotspotId } ?? 0
        let nextIdx = (currentIdx + delta + scene.hotspots.count) % scene.hotspots.count
        selectHotspot(scene.hotspots[nextIdx].id, tts: tts)
    }

    public func stepHotspot(delta: Int, in scene: IllustratedScene, dataset: MergedDataset, tts: TTSService? = nil) {
        let hotspots = visibleHotspots(in: scene, dataset: dataset)
        guard !hotspots.isEmpty else { return }
        let currentIdx = hotspots.firstIndex { $0.id == selectedHotspotId } ?? 0
        let nextIdx = (currentIdx + delta + hotspots.count) % hotspots.count
        selectHotspot(hotspots[nextIdx].id, tts: tts)
    }

    public func toggleSceneRecallMode() {
        isSceneRecallMode.toggle()
        isSceneHotspotRevealed = !isSceneRecallMode
        peekSceneVietnamese = false
    }

    public func sceneMasteryProgress(
        for scene: IllustratedScene,
        dataset: MergedDataset? = nil,
        masteredIds: Set<String>
    ) -> Double {
        let hotspots = dataset.map { visibleHotspots(in: scene, dataset: $0) } ?? scene.hotspots
        guard !hotspots.isEmpty else { return 0 }
        let mastered = hotspots.filter { masteredIds.contains($0.phraseId) }.count
        return Double(mastered) / Double(hotspots.count)
    }

    // MARK: - Style 2: Forces Logic

    public func togglePhysicsVerb(_ verb: VerbID) {
        if selectedPhysicsVerb == verb {
            selectedPhysicsVerb = nil
        } else {
            selectedPhysicsVerb = verb
        }
    }

    public func tierFilteredForceBoards(in dataset: MergedDataset) -> [ForceDiagramBoard] {
        guard tierFilter != nil else { return dataset.visuals.forceBoards }
        return dataset.visuals.forceBoards.filter { board in
            board.items.contains { matchesTier($0.phraseId, in: dataset) }
        }
    }

    public func filteredForceBoards(in dataset: MergedDataset) -> [ForceDiagramBoard] {
        var boards = tierFilteredForceBoards(in: dataset)
        if let verb = selectedPhysicsVerb {
            boards = boards.filter { board in
                board.items.contains { item in
                    matchesTier(item.phraseId, in: dataset)
                        && dataset.phraseMap[item.phraseId]?.verb == verb
                }
            }
        }
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return boards }
        return boards.filter { board in
            if board.title.matchesQuery(q) || board.subtitleEn.matchesQuery(q) || board.subtitleVi.matchesQuery(q) {
                return true
            }
            return board.items.contains { item in
                matchesTier(item.phraseId, in: dataset)
                    && (selectedPhysicsVerb == nil || dataset.phraseMap[item.phraseId]?.verb == selectedPhysicsVerb)
                    && matchesForceQuery(item, query: q, in: dataset)
            }
        }
    }

    public func isForceItemHighlighted(_ item: ForceDiagramItem, in dataset: MergedDataset) -> Bool {
        if !matchesTier(item.phraseId, in: dataset) {
            return false
        }
        if let verb = selectedPhysicsVerb, dataset.phraseMap[item.phraseId]?.verb != verb {
            return false
        }
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty {
            return matchesForceQuery(item, query: q, in: dataset)
        }
        return true
    }

    public func matchingForceItemCount(in board: ForceDiagramBoard, dataset: MergedDataset) -> Int {
        board.items.filter { isForceItemHighlighted($0, in: dataset) }.count
    }

    private func matchesForceQuery(_ item: ForceDiagramItem, query q: String, in dataset: MergedDataset) -> Bool {
        if item.shortLabelEn.matchesQuery(q) || item.enCue.matchesQuery(q) || item.microContrastEn.matchesQuery(q) {
            return true
        }
        guard let phrase = dataset.phraseMap[item.phraseId] else { return false }
        return phrase.phrase.matchesQuery(q)
            || phrase.meaning.matchesQuery(q)
            || phrase.nuanceTag.matchesQuery(q)
            || phrase.verb.rawValue.matchesQuery(q)
    }

    public func selectForceItem(boardId: String, phraseId: String, tts: TTSService? = nil) {
        tts?.stop()
        if selectedForceBoardId == boardId && selectedForcePhraseId == phraseId {
            selectedForceBoardId = nil
            selectedForcePhraseId = nil
            peekForceVietnamese = false
        } else {
            selectedForceBoardId = boardId
            selectedForcePhraseId = phraseId
            peekForceVietnamese = false
        }
    }

    public func closeForceInspector(tts: TTSService? = nil) {
        tts?.stop()
        selectedForceBoardId = nil
        selectedForcePhraseId = nil
        peekForceVietnamese = false
    }

    public func resolvedForceSelection(in dataset: MergedDataset) -> ResolvedForceSelection? {
        guard let boardId = selectedForceBoardId,
              let phraseId = selectedForcePhraseId,
              let board = dataset.visuals.forceBoards.first(where: { $0.id == boardId }),
              let idx = board.items.firstIndex(where: { $0.phraseId == phraseId }),
              let phrase = dataset.phraseMap[phraseId] else {
            return nil
        }
        return ResolvedForceSelection(board: board, itemIndex: idx, item: board.items[idx], phrase: phrase)
    }

    public func stepForceItem(delta: Int, in dataset: MergedDataset, tts: TTSService? = nil) {
        guard let resolved = resolvedForceSelection(in: dataset) else { return }
        let items = resolved.board.items
        guard items.count > 1 else { return }
        let nextIdx = (resolved.itemIndex + delta + items.count) % items.count
        tts?.stop()
        selectedForcePhraseId = items[nextIdx].phraseId
        peekForceVietnamese = false
    }

    // MARK: - Style 3: Storyboards Logic

    public func tierFilteredStoryboards(in dataset: MergedDataset) -> [VisualStoryboard] {
        guard tierFilter != nil else { return dataset.visuals.storyboards }
        return dataset.visuals.storyboards.filter { sb in
            guard let chain = dataset.chainMap[sb.chainId] else { return false }
            return chain.nodeIds.contains { matchesTier($0, in: dataset) }
        }
    }

    public func filteredStoryboards(in dataset: MergedDataset) -> [VisualStoryboard] {
        var list = tierFilteredStoryboards(in: dataset)
        if let verb = storyboardVerbFilter {
            list = list.filter { sb in
                guard let chain = dataset.chainMap[sb.chainId],
                      let firstNodeId = chain.nodeIds.first,
                      let firstPhrase = dataset.phraseMap[firstNodeId] else {
                    return false
                }
                return firstPhrase.verb == verb
            }
        }
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return list }
        return list.filter { sb in
            if sb.moodTagEn.matchesQuery(q) { return true }
            if sb.panels.contains(where: { $0.enCue.matchesQuery(q) }) { return true }
            guard let chain = dataset.chainMap[sb.chainId] else { return false }
            if chain.title.matchesQuery(q) || chain.fullEn.matchesQuery(q) || chain.fullVi.matchesQuery(q) {
                return true
            }
            return chain.nodeIds.contains { nid in
                guard let p = dataset.phraseMap[nid] else { return false }
                return p.phrase.matchesQuery(q) || p.meaning.matchesQuery(q) || p.verb.rawValue.matchesQuery(q)
            }
        }
    }

    public func currentStoryboard(in dataset: MergedDataset) -> VisualStoryboard? {
        let list = filteredStoryboards(in: dataset)
        guard !list.isEmpty else { return nil }
        if let id = selectedStoryboardId, let match = list.first(where: { $0.id == id }) {
            return match
        }
        return list.first
    }

    public func selectStoryboard(_ storyboardId: String, tts: TTSService? = nil) {
        tts?.stop()
        selectedStoryboardId = storyboardId
        revealedPanelIndices = isSilentNarrateMode ? [] : [0, 1, 2]
        peekStoryboardVietnamese = false
    }

    public func stepStoryboard(delta: Int, in dataset: MergedDataset, tts: TTSService? = nil) {
        let list = filteredStoryboards(in: dataset)
        guard list.count > 1 else { return }
        let current = currentStoryboard(in: dataset)
        let idx = list.firstIndex { $0.id == current?.id } ?? 0
        let nextIdx = (idx + delta + list.count) % list.count
        selectStoryboard(list[nextIdx].id, tts: tts)
    }

    public func shuffleStoryboard(in dataset: MergedDataset, tts: TTSService? = nil) {
        let list = filteredStoryboards(in: dataset)
        guard list.count > 1 else { return }
        let currentId = currentStoryboard(in: dataset)?.id
        let candidates = list.filter { $0.id != currentId }
        if let picked = candidates.randomElement() {
            selectStoryboard(picked.id, tts: tts)
        }
    }

    public func togglePanelReveal(_ index: Int) {
        if revealedPanelIndices.contains(index) {
            revealedPanelIndices.remove(index)
        } else {
            revealedPanelIndices.insert(index)
        }
    }

    public func revealAllPanels() {
        revealedPanelIndices = [0, 1, 2]
    }

    public func hideAllPanels() {
        revealedPanelIndices = []
    }

    public func toggleSilentNarrateMode() {
        isSilentNarrateMode.toggle()
        revealedPanelIndices = isSilentNarrateMode ? [] : [0, 1, 2]
    }

    // MARK: - Style-Pure Visual Reflex Sprint Engine

    public func startSprint(
        for targetSubTab: AtlasSubTab? = nil,
        in dataset: MergedDataset,
        sceneIdFilter: String? = nil,
        tts: TTSService? = nil
    ) {
        tts?.stop()
        let style = targetSubTab ?? subTab
        var cards: [VisualSprintCard] = []

        switch style {
        case .scenes:
            let scenesPool: [IllustratedScene]
            if let sceneIdFilter,
               let single = dataset.visuals.scenes.first(where: { $0.id == sceneIdFilter }) {
                scenesPool = [single]
            } else {
                scenesPool = tierFilteredScenes(in: dataset)
            }
            for scene in scenesPool {
                for hs in visibleHotspots(in: scene, dataset: dataset) {
                    guard let phrase = dataset.phraseMap[hs.phraseId] else { continue }
                    cards.append(
                        VisualSprintCard(
                            id: "sprint-scene-\(scene.id)-\(hs.id)",
                            kind: .sceneHotspot(scene: scene, hotspot: hs),
                            primaryPhraseId: phrase.id,
                            verb: phrase.verb,
                            enCue: hs.enCue
                        )
                    )
                }
            }
            cards.shuffle()
            cards = Array(cards.prefix(8))

        case .forces:
            let boards = filteredForceBoards(in: dataset)
            var seenPhraseIds = Set<String>()
            for board in boards {
                for item in board.items {
                    guard matchesTier(item.phraseId, in: dataset),
                          seenPhraseIds.insert(item.phraseId).inserted,
                          let phrase = dataset.phraseMap[item.phraseId] else { continue }
                    if let verbFilter = selectedPhysicsVerb, phrase.verb != verbFilter { continue }
                    cards.append(
                        VisualSprintCard(
                            id: "sprint-force-\(board.id)-\(item.phraseId)",
                            kind: .forceDiagram(boardTitle: board.title, item: item),
                            primaryPhraseId: phrase.id,
                            verb: phrase.verb,
                            enCue: item.enCue
                        )
                    )
                }
            }
            cards.shuffle()
            cards = Array(cards.prefix(8))

        case .storyboards:
            let list = filteredStoryboards(in: dataset)
            for sb in list {
                guard let chain = dataset.chainMap[sb.chainId],
                      let firstId = chain.nodeIds.first,
                      let firstPhrase = dataset.phraseMap[firstId] else { continue }
                cards.append(
                    VisualSprintCard(
                        id: "sprint-sb-\(sb.id)",
                        kind: .storyboard(storyboard: sb, chain: chain),
                        primaryPhraseId: firstPhrase.id,
                        verb: firstPhrase.verb,
                        enCue: sb.moodTagEn
                    )
                )
            }
            cards.shuffle()
            cards = Array(cards.prefix(6))
        }

        guard !cards.isEmpty else { return }
        activeSprint = VisualSprintSession(subTab: style, cards: cards)
    }

    public func revealCurrentSprintCard() {
        guard var session = activeSprint else { return }
        session.isRevealed = true
        activeSprint = session
    }

    public func gradeCurrentSprintCard(gotIt: Bool, tts: TTSService? = nil) {
        tts?.stop()
        guard var session = activeSprint else { return }
        if gotIt {
            session.gotItCount += 1
        } else {
            session.retryCount += 1
        }
        if session.currentIndex + 1 < session.cards.count {
            session.currentIndex += 1
            session.isRevealed = false
        } else {
            session.isComplete = true
        }
        activeSprint = session
    }

    public func closeSprint(tts: TTSService? = nil) {
        tts?.stop()
        activeSprint = nil
    }
}

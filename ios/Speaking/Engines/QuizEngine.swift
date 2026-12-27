import Foundation
import Observation

// MARK: - Reflex Quiz Generator — 12 Dynamic Questions/Session (spec.md §5.3)

@MainActor
@Observable
public final class QuizEngine {
    public private(set) var questions: [QuizQuestion] = []
    public private(set) var currentIndex: Int = 0
    public private(set) var selectedOptionId: String? = nil
    public private(set) var showHintVi: Bool = false

    public private(set) var score: Int = 0
    public private(set) var currentStreak: Int = 0
    public private(set) var bestStreak: Int = 0
    public private(set) var records: [QuizAnswerRecord] = []
    public private(set) var completedResult: QuizSessionResult? = nil

    public var tierFilter: Int? = nil

    public init(defaultTierFilter: Int? = nil) {
        self.tierFilter = defaultTierFilter
    }

    public var currentQuestion: QuizQuestion? {
        guard currentIndex >= 0, currentIndex < questions.count else { return nil }
        return questions[currentIndex]
    }

    public var hasAnsweredCurrent: Bool {
        selectedOptionId != nil
    }

    public var isLastQuestion: Bool {
        !questions.isEmpty && currentIndex == questions.count - 1
    }

    public var progressFraction: Double {
        guard !questions.isEmpty else { return 0 }
        let completed = records.count
        return Double(completed) / Double(questions.count)
    }

    // MARK: - Session Generation (6 Cross-Verb + 6 Nuance Trap)

    public func startNewSession(
        dataset: MergedDataset,
        masteredIds: Set<String>,
        quizStats: QuizStats,
        targetCount: Int = 12
    ) {
        let scopedPhrases: [PhraseItem]
        if let tierFilter {
            let filtered = dataset.phrases.filter { $0.tier == tierFilter }
            scopedPhrases = filtered.isEmpty ? dataset.phrases : filtered
        } else {
            scopedPhrases = dataset.phrases
        }

        guard !scopedPhrases.isEmpty else {
            resetState()
            return
        }

        let effectiveTotal = min(targetCount, scopedPhrases.count)
        let crossTargetCount = effectiveTotal / 2
        let trapTargetCount = effectiveTotal - crossTargetCount

        // Weight unmastered & previously missed items higher without being rigid
        let prioritized = prioritize(phrases: scopedPhrases, masteredIds: masteredIds, missedCounts: quizStats.missedCounts)

        // Identify lanes with contrast or perspective shapes for nuance traps
        let contrastOrPerspectiveLaneIds = Set(
            dataset.lanes
                .filter { $0.shape == .contrast || $0.shape == .perspective }
                .map(\.id)
        )
        let lanesById = Dictionary(uniqueKeysWithValues: dataset.lanes.map { ($0.id, $0) })

        var builtQuestions: [QuizQuestion] = []
        var usedSourceIds = Set<String>()

        // 1. Nuance & V-ing Trap Questions (6)
        let trapCandidates = prioritized.filter { p in
            if p.vIngTrap || !p.trapNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return true
            }
            let pLanes = dataset.laneIdsByPhrase[p.id] ?? []
            return pLanes.contains { contrastOrPerspectiveLaneIds.contains($0) }
        }
        let trapPool = trapCandidates.count >= trapTargetCount ? trapCandidates : prioritized

        for source in trapPool where builtQuestions.count < trapTargetCount {
            if usedSourceIds.contains(source.id) { continue }
            guard let prompt = replaceExactSpan(source.example.clause1En, in: source.example.fullSentenceEn) else {
                continue
            }
            let options = buildTrapOptions(
                correct: source,
                dataset: dataset,
                lanesById: lanesById
            )
            guard options.count >= 2 else { continue }
            usedSourceIds.insert(source.id)
            builtQuestions.append(
                QuizQuestion(
                    id: "trap-\(source.id)-\(UUID().uuidString.prefix(6))",
                    index: 0,
                    kind: .nuanceTrap,
                    sourcePhrase: source,
                    correctPhrase: source,
                    promptSentence: prompt,
                    highlightedAnchorSpan: source.example.clause2En,
                    anchorVerb: dataset.phraseMap[source.example.targetId]?.verb,
                    logicType: source.example.logicType,
                    fullSentenceEn: source.example.fullSentenceEn,
                    fullSentenceVi: source.example.fullSentenceVi,
                    options: options,
                    trapNote: source.trapNote
                )
            )
        }

        // 2. Cross-Verb Completion Questions (6)
        let crossCandidates = prioritized.filter { !usedSourceIds.contains($0.id) } +
            prioritized.filter { usedSourceIds.contains($0.id) }

        for source in crossCandidates where builtQuestions.count < effectiveTotal {
            guard let target = dataset.phraseMap[source.example.targetId] else { continue }
            guard let prompt = replaceExactSpan(source.example.clause2En, in: source.example.fullSentenceEn) else {
                continue
            }
            let options = buildCrossVerbOptions(
                source: source,
                target: target,
                allPhrases: dataset.phrases
            )
            guard options.count >= 2 else { continue }
            usedSourceIds.insert(source.id)
            builtQuestions.append(
                QuizQuestion(
                    id: "cross-\(source.id)-\(UUID().uuidString.prefix(6))",
                    index: 0,
                    kind: .crossVerbCompletion,
                    sourcePhrase: source,
                    correctPhrase: target,
                    promptSentence: prompt,
                    highlightedAnchorSpan: source.example.clause1En,
                    anchorVerb: source.verb,
                    logicType: source.example.logicType,
                    fullSentenceEn: source.example.fullSentenceEn,
                    fullSentenceVi: source.example.fullSentenceVi,
                    options: options,
                    trapNote: target.trapNote.isEmpty ? source.trapNote : target.trapNote
                )
            )
        }

        // Shuffle final sequence and re-index 1..N
        builtQuestions.shuffle()
        self.questions = builtQuestions.enumerated().map { idx, q in
            QuizQuestion(
                id: q.id,
                index: idx + 1,
                kind: q.kind,
                sourcePhrase: q.sourcePhrase,
                correctPhrase: q.correctPhrase,
                promptSentence: q.promptSentence,
                highlightedAnchorSpan: q.highlightedAnchorSpan,
                anchorVerb: q.anchorVerb,
                logicType: q.logicType,
                fullSentenceEn: q.fullSentenceEn,
                fullSentenceVi: q.fullSentenceVi,
                options: q.options,
                trapNote: q.trapNote
            )
        }
        self.currentIndex = 0
        self.selectedOptionId = nil
        self.showHintVi = false
        self.score = 0
        self.currentStreak = 0
        self.bestStreak = 0
        self.records = []
        self.completedResult = nil
    }

    // MARK: - Answer & Progression

    @discardableResult
    public func submitAnswer(phraseId: String) -> Bool {
        guard let question = currentQuestion, selectedOptionId == nil else { return false }
        selectedOptionId = phraseId
        let isCorrect = (phraseId == question.correctPhrase.id)
        if isCorrect {
            score += 1
            currentStreak += 1
            bestStreak = max(bestStreak, currentStreak)
        } else {
            currentStreak = 0
        }
        records.append(QuizAnswerRecord(question: question, selectedPhraseId: phraseId, isCorrect: isCorrect))
        return isCorrect
    }

    public func toggleHint() {
        showHintVi.toggle()
    }

    @discardableResult
    public func advance(tts: TTSService? = nil) -> QuizSessionResult? {
        tts?.stop()
        guard hasAnsweredCurrent else { return nil }
        if currentIndex + 1 < questions.count {
            currentIndex += 1
            selectedOptionId = nil
            showHintVi = false
            return nil
        } else {
            let result = QuizSessionResult(
                totalQuestions: questions.count,
                correctCount: score,
                bestStreak: bestStreak,
                records: records
            )
            completedResult = result
            return result
        }
    }

    public func resetState() {
        questions = []
        currentIndex = 0
        selectedOptionId = nil
        showHintVi = false
        score = 0
        currentStreak = 0
        bestStreak = 0
        records = []
        completedResult = nil
    }

    // MARK: - Distractor Selection Helpers (Base Form PhraseItem.phrase)

    private func prioritize(
        phrases: [PhraseItem],
        masteredIds: Set<String>,
        missedCounts: [String: Int]
    ) -> [PhraseItem] {
        // Bucket 0: previously missed; Bucket 1: unmastered; Bucket 2: mastered
        var missed: [PhraseItem] = []
        var unmastered: [PhraseItem] = []
        var mastered: [PhraseItem] = []

        for p in phrases.shuffled() {
            if (missedCounts[p.id] ?? 0) > 0 {
                missed.append(p)
            } else if !masteredIds.contains(p.id) {
                unmastered.append(p)
            } else {
                mastered.append(p)
            }
        }
        return missed + unmastered + mastered
    }

    private func buildCrossVerbOptions(
        source: PhraseItem,
        target: PhraseItem,
        allPhrases: [PhraseItem]
    ) -> [QuizOption] {
        var chosen: [PhraseItem] = [target]
        var seenPhrases = Set<String>([target.phrase.lowercased()])

        let eligible = allPhrases.filter { $0.id != target.id && $0.id != source.id }.shuffled()

        // Prefer at least 1 distractor sharing target's verb + 1 different verb
        if let sameVerb = eligible.first(where: { $0.verb == target.verb && !seenPhrases.contains($0.phrase.lowercased()) }) {
            chosen.append(sameVerb)
            seenPhrases.insert(sameVerb.phrase.lowercased())
        }
        if let diffVerb = eligible.first(where: { $0.verb != target.verb && !seenPhrases.contains($0.phrase.lowercased()) }) {
            chosen.append(diffVerb)
            seenPhrases.insert(diffVerb.phrase.lowercased())
        }
        for candidate in eligible where chosen.count < 4 {
            let key = candidate.phrase.lowercased()
            if !seenPhrases.contains(key) {
                chosen.append(candidate)
                seenPhrases.insert(key)
            }
        }

        return chosen.shuffled().map {
            QuizOption(id: $0.id, phrase: $0.phrase, verb: $0.verb)
        }
    }

    private func buildTrapOptions(
        correct: PhraseItem,
        dataset: MergedDataset,
        lanesById: [String: SpectrumLane]
    ) -> [QuizOption] {
        var chosen: [PhraseItem] = [correct]
        var seenPhrases = Set<String>([correct.phrase.lowercased()])

        // 1. Gather same-lane peers (especially contrast / perspective pairs)
        var lanePeers: [PhraseItem] = []
        let laneIds = dataset.laneIdsByPhrase[correct.id] ?? []
        for lid in laneIds {
            guard let lane = lanesById[lid] else { continue }
            for peerId in lane.allReferencedPhraseIds where peerId != correct.id {
                if let peer = dataset.phraseMap[peerId] {
                    lanePeers.append(peer)
                }
            }
        }

        // Prioritize peers in same lane with different verb or contrast/perspective neighbors
        for peer in lanePeers.shuffled() where chosen.count < 4 {
            let key = peer.phrase.lowercased()
            if !seenPhrases.contains(key) {
                chosen.append(peer)
                seenPhrases.insert(key)
            }
        }

        // Fill any remaining slots with random phrases from dataset
        for candidate in dataset.phrases.shuffled() where chosen.count < 4 {
            guard candidate.id != correct.id else { continue }
            let key = candidate.phrase.lowercased()
            if !seenPhrases.contains(key) {
                chosen.append(candidate)
                seenPhrases.insert(key)
            }
        }

        return chosen.shuffled().map {
            QuizOption(id: $0.id, phrase: $0.phrase, verb: $0.verb)
        }
    }

    private func replaceExactSpan(_ span: String, in sentence: String) -> String? {
        guard let range = DataValidator.exactRanges(of: span, in: sentence).first else {
            return nil
        }
        return sentence.replacingCharacters(in: range, with: "________")
    }
}

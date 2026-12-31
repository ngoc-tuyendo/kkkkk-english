import Foundation

// MARK: - Data Validation Report & Error (spec.md §4 — All 8 Rules)

public struct DataValidationReport: Sendable {
    public let errors: [String]
    public let warnings: [String]

    public var isValid: Bool { errors.isEmpty }

    public var primaryErrorMessage: String? {
        errors.first
    }
}

public enum DataValidationError: LocalizedError, Sendable {
    case failed(errors: [String])

    public var errorDescription: String? {
        switch self {
        case .failed(let errors):
            let head = errors.prefix(3).joined(separator: "\n")
            if errors.count > 3 {
                return "\(head)\n(+\(errors.count - 3) more errors)"
            }
            return head
        }
    }
}

public enum DataValidator {
    private static let kebabRegex = try! NSRegularExpression(pattern: "^[a-z0-9]+(?:-[a-z0-9]+)*$")
    private static let verbRegex = try! NSRegularExpression(pattern: "^[A-Z][A-Z0-9_]{1,15}$")
    private static let sfSymbolRegex = try! NSRegularExpression(pattern: "^[a-z0-9]+(?:\\.[a-z0-9]+)*$")

    /// Validates a ContentPackDocument against all 8 DataValidator rules.
    /// - Parameters:
    ///   - pack: The ContentPackDocument to validate.
    ///   - existingPhraseMap: Existing phrase lookup (used when validating an imported pack referencing seed phrases).
    ///   - strictCoverage: When true (for `seed_data.json`), orphan phrases outside lanes are errors; otherwise warnings.
    public static func validate(
        pack: ContentPackDocument,
        existingPhraseMap: [String: PhraseItem] = [:],
        strictCoverage: Bool = false
    ) -> DataValidationReport {
        var errors: [String] = []
        var warnings: [String] = []

        // Rule 1: Schema Version
        if pack.schemaVersion != 1 {
            errors.append("[Rule 1] Unsupported schemaVersion \(pack.schemaVersion); expected 1.")
        }

        // Rule 2: Pack ID & title
        if !matches(kebabRegex, pack.packId) {
            errors.append("[Rule 2] Invalid packId '\(pack.packId)' (must be kebab-case).")
        }
        if pack.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errors.append("[Rule 7] Pack title must not be empty.")
        }

        // Verb definitions check
        if let verbs = pack.verbs {
            var seenVerbs = Set<VerbID>()
            for v in verbs {
                if !matches(verbRegex, v.id.rawValue) {
                    errors.append("[Rule 7] Invalid verb id '\(v.id.rawValue)'.")
                }
                if !seenVerbs.insert(v.id).inserted {
                    errors.append("[Rule 2] Duplicate verb definition '\(v.id.rawValue)'.")
                }
            }
        }

        // Rule 2 & 7: Phrases basic checks + build merged phrase map
        if pack.phrases.isEmpty {
            errors.append("[Rule 7] Pack '\(pack.packId)' contains no phrases.")
        }

        var localPhraseIds = Set<String>()
        var combinedPhraseMap = existingPhraseMap

        for phrase in pack.phrases {
            if !matches(kebabRegex, phrase.id) {
                errors.append("[Rule 2] Invalid phrase id '\(phrase.id)'.")
            }
            if !localPhraseIds.insert(phrase.id).inserted {
                errors.append("[Rule 2] Duplicate phrase id '\(phrase.id)' in pack.")
            }
            if !matches(verbRegex, phrase.verb.rawValue) {
                errors.append("[Rule 7] Phrase '\(phrase.id)' has invalid verb '\(phrase.verb.rawValue)'.")
            }
            if phrase.tier != 1 && phrase.tier != 2 {
                errors.append("[Rule 7] Phrase '\(phrase.id)' has invalid tier \(phrase.tier); expected 1 or 2.")
            }
            if !matches(sfSymbolRegex, phrase.icon) {
                errors.append("[Rule 7] Phrase '\(phrase.id)' has invalid SF Symbol name '\(phrase.icon)'.")
            }
            if phrase.phrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                phrase.nuanceTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                phrase.meaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                phrase.example.fullSentenceEn.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                phrase.example.fullSentenceVi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                errors.append("[Rule 7] Phrase '\(phrase.id)' has empty required text fields.")
            }
            combinedPhraseMap[phrase.id] = phrase
        }

        // Rule 3 & 4: CrossExample target & span safety
        for phrase in pack.phrases {
            let ex = phrase.example
            if let target = combinedPhraseMap[ex.targetId] {
                if target.verb == phrase.verb {
                    errors.append("[Rule 3] Phrase '\(phrase.id)' (\(phrase.verb.rawValue)) points to same-verb target '\(ex.targetId)'.")
                }
            } else {
                errors.append("[Rule 3] Phrase '\(phrase.id)' references missing targetId '\(ex.targetId)'.")
            }

            let m1 = exactRanges(of: ex.clause1En, in: ex.fullSentenceEn)
            let m2 = exactRanges(of: ex.clause2En, in: ex.fullSentenceEn)
            if m1.count != 1 {
                errors.append("[Rule 4] Phrase '\(phrase.id)' clause1En matched \(m1.count) times (must be 1).")
            }
            if m2.count != 1 {
                errors.append("[Rule 4] Phrase '\(phrase.id)' clause2En matched \(m2.count) times (must be 1).")
            }
            if m1.count == 1, m2.count == 1, rangesOverlap(m1[0], m2[0]) {
                errors.append("[Rule 4] Phrase '\(phrase.id)' clause1En and clause2En overlap.")
            }
        }

        // Rule 5: SpectrumLane integrity + coverage tracking
        var seenLaneIds = Set<String>()
        var coveredPhraseIds = Set<String>()

        for lane in pack.lanes {
            if !matches(kebabRegex, lane.id) {
                errors.append("[Rule 2] Invalid lane id '\(lane.id)'.")
            }
            if !seenLaneIds.insert(lane.id).inserted {
                errors.append("[Rule 2] Duplicate lane id '\(lane.id)'.")
            }
            if lane.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                lane.subtitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                errors.append("[Rule 7] Lane '\(lane.id)' missing title or subtitle.")
            }

            switch lane.shape {
            case .scale:
                guard let items = lane.items, items.count >= 2 else {
                    errors.append("[Rule 5] Scale lane '\(lane.id)' must have >= 2 items.")
                    continue
                }
                if Set(items).count != items.count {
                    errors.append("[Rule 5] Scale lane '\(lane.id)' contains duplicate item IDs.")
                }
                for refId in items {
                    if combinedPhraseMap[refId] == nil {
                        errors.append("[Rule 5] Scale lane '\(lane.id)' references missing phrase '\(refId)'.")
                    } else {
                        coveredPhraseIds.insert(refId)
                    }
                }
                if let uturn = lane.uturnId, !items.contains(uturn) {
                    errors.append("[Rule 5] Scale lane '\(lane.id)' uturnId '\(uturn)' is not in items.")
                }

            case .contrast:
                let lt = lane.leftTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let rt = lane.rightTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if lt.isEmpty || rt.isEmpty {
                    errors.append("[Rule 5] Contrast lane '\(lane.id)' missing leftTitle or rightTitle.")
                }
                let leftIds = lane.leftIds ?? []
                let rightIds = lane.rightIds ?? []
                if leftIds.isEmpty || rightIds.isEmpty {
                    errors.append("[Rule 5] Contrast lane '\(lane.id)' must have >= 1 leftIds and >= 1 rightIds.")
                }
                if Set(leftIds).count != leftIds.count || Set(rightIds).count != rightIds.count {
                    errors.append("[Rule 5] Contrast lane '\(lane.id)' has duplicate IDs.")
                }
                let overlap = Set(leftIds).intersection(Set(rightIds))
                if !overlap.isEmpty {
                    errors.append("[Rule 5] Contrast lane '\(lane.id)' shares IDs across left & right columns.")
                }
                for refId in leftIds + rightIds {
                    if combinedPhraseMap[refId] == nil {
                        errors.append("[Rule 5] Contrast lane '\(lane.id)' references missing phrase '\(refId)'.")
                    } else {
                        coveredPhraseIds.insert(refId)
                    }
                }

            case .perspective:
                guard let pairs = lane.pairs, !pairs.isEmpty else {
                    errors.append("[Rule 5] Perspective lane '\(lane.id)' must have >= 1 pair.")
                    continue
                }
                for pair in pairs {
                    if pair.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        errors.append("[Rule 5] Perspective lane '\(lane.id)' pair has empty label.")
                    }
                    if pair.a == pair.b {
                        errors.append("[Rule 5] Perspective lane '\(lane.id)' pair has identical a == b ('\(pair.a)').")
                    }
                    for refId in [pair.a, pair.b] {
                        if combinedPhraseMap[refId] == nil {
                            errors.append("[Rule 5] Perspective lane '\(lane.id)' references missing phrase '\(refId)'.")
                        } else {
                            coveredPhraseIds.insert(refId)
                        }
                    }
                }
            }
        }

        // Rule 6: StoryChain 3-stop invariants
        var seenChainIds = Set<String>()
        for chain in pack.chains {
            if !matches(kebabRegex, chain.id) {
                errors.append("[Rule 2] Invalid chain id '\(chain.id)'.")
            }
            if !seenChainIds.insert(chain.id).inserted {
                errors.append("[Rule 2] Duplicate chain id '\(chain.id)'.")
            }
            if chain.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                errors.append("[Rule 7] Chain '\(chain.id)' missing title.")
            }
            if chain.nodeIds.count != 3 {
                errors.append("[Rule 6] Chain '\(chain.id)' must have 3 nodeIds.")
                continue
            }
            if chain.links.count != 2 {
                errors.append("[Rule 6] Chain '\(chain.id)' must have 2 links.")
            }
            if chain.spans.count != 3 {
                errors.append("[Rule 6] Chain '\(chain.id)' must have 3 spans.")
                continue
            }

            var verbsInChain: [VerbID] = []
            for nid in chain.nodeIds {
                if let p = combinedPhraseMap[nid] {
                    verbsInChain.append(p.verb)
                } else {
                    errors.append("[Rule 6] Chain '\(chain.id)' references missing nodeId '\(nid)'.")
                }
            }
            if verbsInChain.count == 3 && Set(verbsInChain).count != 3 {
                errors.append("[Rule 6] Chain '\(chain.id)' must span 3 distinct verbs.")
            }

            var spanRanges: [Range<String.Index>] = []
            for (idx, span) in chain.spans.enumerated() {
                let found = exactRanges(of: span, in: chain.fullEn)
                if found.count != 1 {
                    errors.append("[Rule 6] Chain '\(chain.id)' spans[\(idx)] matched \(found.count) times (must be 1).")
                } else {
                    spanRanges.append(found[0])
                }
            }
            if spanRanges.count == 3 {
                for i in 0..<3 {
                    for j in (i + 1)..<3 {
                        if rangesOverlap(spanRanges[i], spanRanges[j]) {
                            errors.append("[Rule 6] Chain '\(chain.id)' spans[\(i)] and spans[\(j)] overlap.")
                        }
                    }
                }
            }
        }

        // Rule 8: Coverage check
        let orphans = localPhraseIds.subtracting(coveredPhraseIds).sorted()
        if !orphans.isEmpty {
            let msg = "[Rule 8] \(orphans.count) orphan phrases not in any SpectrumLane: \(orphans.prefix(5).joined(separator: ", "))."
            if strictCoverage {
                errors.append(msg)
            } else {
                warnings.append(msg)
            }
        }

        // Nuance Axes integrity (optional extension field)
        if let axes = pack.axes {
            var seenAxisIds = Set<String>()
            for axis in axes {
                if !matches(kebabRegex, axis.id) {
                    errors.append("[Rule 2] Invalid axis id '\(axis.id)'.")
                }
                if !seenAxisIds.insert(axis.id).inserted {
                    errors.append("[Rule 2] Duplicate axis id '\(axis.id)'.")
                }
                if axis.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                    axis.leftAnchor.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                    axis.rightAnchor.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    errors.append("[Rule 7] Axis '\(axis.id)' missing title or anchors.")
                }
                if axis.stops.count < 2 {
                    errors.append("[Rule 7] Axis '\(axis.id)' must have >= 2 stops.")
                    continue
                }
                var seenStopIds = Set<String>()
                for stop in axis.stops {
                    if !seenStopIds.insert(stop.phraseId).inserted {
                        errors.append("[Rule 2] Axis '\(axis.id)' has duplicate stop phraseId '\(stop.phraseId)'.")
                    }
                    if combinedPhraseMap[stop.phraseId] == nil {
                        errors.append("[Rule 5] Axis '\(axis.id)' references missing phrase '\(stop.phraseId)'.")
                    }
                    if stop.shortTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                        stop.shortMeaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                        stop.boundaryNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        errors.append("[Rule 7] Axis '\(axis.id)' stop '\(stop.phraseId)' has empty required text fields.")
                    }
                }
            }
        }

        // Academic Pack integrity (optional extension field)
        if let academic = pack.academic {
            validateAcademicPack(academic, errors: &errors)
        }

        // Visual Atlas Pack integrity (optional extension field)
        if let visuals = pack.visuals {
            validateVisualAtlasPack(
                visuals,
                phraseMap: combinedPhraseMap,
                chainIds: seenChainIds,
                errors: &errors
            )
        }

        return DataValidationReport(errors: errors, warnings: warnings)
    }

    private static func validateVisualAtlasPack(
        _ visuals: VisualAtlasPack,
        phraseMap: [String: PhraseItem],
        chainIds: Set<String>,
        errors: inout [String]
    ) {
        var seenPhysicsVerbs = Set<VerbID>()
        for vp in visuals.verbPhysics {
            if !seenPhysicsVerbs.insert(vp.verb).inserted {
                errors.append("[Rule 2] Duplicate verbPhysics verb '\(vp.verb.rawValue)'.")
            }
            if vp.archetypeEn.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                vp.mentalRuleEn.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                errors.append("[Rule 7] verbPhysics '\(vp.verb.rawValue)' missing required English cue fields.")
            }
            for pid in vp.featuredPhraseIds where phraseMap[pid] == nil {
                errors.append("[Rule 5] verbPhysics '\(vp.verb.rawValue)' references missing phrase '\(pid)'.")
            }
        }

        var seenSceneIds = Set<String>()
        for scene in visuals.scenes {
            if !matches(kebabRegex, scene.id) {
                errors.append("[Rule 2] Invalid scene id '\(scene.id)'.")
            }
            if !seenSceneIds.insert(scene.id).inserted {
                errors.append("[Rule 2] Duplicate scene id '\(scene.id)'.")
            }
            if scene.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                scene.imageName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                errors.append("[Rule 7] Scene '\(scene.id)' missing title or imageName.")
            }
            if scene.hotspots.isEmpty {
                errors.append("[Rule 7] Scene '\(scene.id)' must have >= 1 hotspot.")
            }
            var seenHotspotIds = Set<String>()
            for hs in scene.hotspots {
                if !seenHotspotIds.insert(hs.id).inserted {
                    errors.append("[Rule 2] Scene '\(scene.id)' duplicate hotspot id '\(hs.id)'.")
                }
                if phraseMap[hs.phraseId] == nil {
                    errors.append("[Rule 5] Scene '\(scene.id)' hotspot '\(hs.id)' references missing phrase '\(hs.phraseId)'.")
                }
                if !(0.03...0.97).contains(hs.x) || !(0.03...0.97).contains(hs.y) {
                    errors.append("[Rule 7] Scene '\(scene.id)' hotspot '\(hs.id)' coordinates out of range [0.03, 0.97].")
                }
                if hs.enCue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    errors.append("[Rule 7] Scene '\(scene.id)' hotspot '\(hs.id)' missing enCue.")
                }
            }
        }

        var seenBoardIds = Set<String>()
        for board in visuals.forceBoards {
            if !matches(kebabRegex, board.id) {
                errors.append("[Rule 2] Invalid forceBoard id '\(board.id)'.")
            }
            if !seenBoardIds.insert(board.id).inserted {
                errors.append("[Rule 2] Duplicate forceBoard id '\(board.id)'.")
            }
            if board.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                board.items.count < 2 {
                errors.append("[Rule 7] ForceBoard '\(board.id)' missing title or has < 2 items.")
            }
            var seenItemIds = Set<String>()
            for item in board.items {
                if !seenItemIds.insert(item.phraseId).inserted {
                    errors.append("[Rule 2] ForceBoard '\(board.id)' duplicate phraseId '\(item.phraseId)'.")
                }
                if phraseMap[item.phraseId] == nil {
                    errors.append("[Rule 5] ForceBoard '\(board.id)' references missing phrase '\(item.phraseId)'.")
                }
                if item.shortLabelEn.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                    item.enCue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    errors.append("[Rule 7] ForceBoard '\(board.id)' item '\(item.phraseId)' missing English labels.")
                }
            }
        }

        var seenStoryIds = Set<String>()
        for story in visuals.storyboards {
            if !matches(kebabRegex, story.id) {
                errors.append("[Rule 2] Invalid storyboard id '\(story.id)'.")
            }
            if !seenStoryIds.insert(story.id).inserted {
                errors.append("[Rule 2] Duplicate storyboard id '\(story.id)'.")
            }
            if !chainIds.isEmpty && !chainIds.contains(story.chainId) {
                errors.append("[Rule 5] Storyboard '\(story.id)' references missing chain '\(story.chainId)'.")
            }
            if story.panels.count != 3 {
                errors.append("[Rule 6] Storyboard '\(story.id)' must have exactly 3 panels.")
            }
            for panel in story.panels {
                if panel.imageName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                    panel.enCue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    errors.append("[Rule 7] Storyboard '\(story.id)' panel \(panel.index) missing imageName or enCue.")
                }
            }
        }
    }

    private static func validateAcademicPack(_ academic: AcademicPack, errors: inout [String]) {
        var groupMap: [String: AcademicChunkGroup] = [:]
        for group in academic.groups {
            if !matches(kebabRegex, group.id) {
                errors.append("[Rule 2] Invalid academic group id '\(group.id)'.")
                continue
            }
            if groupMap[group.id] != nil {
                errors.append("[Rule 2] Duplicate academic group id '\(group.id)'.")
                continue
            }
            if !matches(sfSymbolRegex, group.icon) {
                errors.append("[Rule 7] Academic group '\(group.id)' has invalid SF Symbol '\(group.icon)'.")
            }
            if group.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                group.subtitleVi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                errors.append("[Rule 7] Academic group '\(group.id)' has empty required fields.")
            }
            groupMap[group.id] = group
        }

        var chunkMap: [String: AcademicChunk] = [:]
        for chunk in academic.chunks {
            if !matches(kebabRegex, chunk.id) {
                errors.append("[Rule 2] Invalid academic chunk id '\(chunk.id)'.")
                continue
            }
            if chunkMap[chunk.id] != nil {
                errors.append("[Rule 2] Duplicate academic chunk id '\(chunk.id)'.")
                continue
            }
            guard let group = groupMap[chunk.groupId] else {
                errors.append("[Rule 5] Academic chunk '\(chunk.id)' references missing group '\(chunk.groupId)'.")
                continue
            }
            if group.slot != chunk.slot {
                errors.append("[Rule 5] Academic chunk '\(chunk.id)' slot mismatches group '\(group.id)'.")
            }
            if chunk.template.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                chunk.spokenForm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                chunk.meaningVi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                errors.append("[Rule 7] Academic chunk '\(chunk.id)' has empty required fields.")
            }
            chunkMap[chunk.id] = chunk
        }

        func checkThreeSpans(label: String, text: String, opener: String, core: String, closer: String) {
            let entries: [(String, String)] = [
                ("openerSpan", opener),
                ("coreSpan", core),
                ("closerSpan", closer)
            ]
            var found: [(String, Range<String.Index>)] = []
            for (name, span) in entries {
                let ranges = exactRanges(of: span, in: text)
                if ranges.count != 1 {
                    errors.append("[Rule 4] \(label) \(name) matched \(ranges.count) times (must be 1).")
                } else {
                    found.append((name, ranges[0]))
                }
            }
            if found.count == 3 {
                for i in 0..<3 {
                    for j in (i + 1)..<3 {
                        if rangesOverlap(found[i].1, found[j].1) {
                            errors.append("[Rule 4] \(label) \(found[i].0) and \(found[j].0) overlap.")
                        }
                    }
                }
            }
        }

        var formulaMap: [String: AcademicFormula] = [:]
        var exampleIds = Set<String>()
        for formula in academic.formulas {
            if !matches(kebabRegex, formula.id) {
                errors.append("[Rule 2] Invalid academic formula id '\(formula.id)'.")
                continue
            }
            if formulaMap[formula.id] != nil {
                errors.append("[Rule 2] Duplicate academic formula id '\(formula.id)'.")
                continue
            }
            if !matches(sfSymbolRegex, formula.icon) {
                errors.append("[Rule 7] Academic formula '\(formula.id)' has invalid SF Symbol '\(formula.icon)'.")
            }
            for slot in AcademicSlot.allCases {
                let gids = formula.groupIds(for: slot)
                if gids.isEmpty {
                    errors.append("[Rule 5] Academic formula '\(formula.id)' missing groups for slot '\(slot.rawValue)'.")
                }
                for gid in gids {
                    if let g = groupMap[gid] {
                        if g.slot != slot {
                            errors.append("[Rule 5] Academic formula '\(formula.id)' group '\(gid)' mismatches slot '\(slot.rawValue)'.")
                        }
                    } else {
                        errors.append("[Rule 5] Academic formula '\(formula.id)' references missing group '\(gid)'.")
                    }
                }
            }
            if formula.examples.isEmpty {
                errors.append("[Rule 7] Academic formula '\(formula.id)' must have >= 1 example.")
            }
            for ex in formula.examples {
                if !matches(kebabRegex, ex.id) {
                    errors.append("[Rule 2] Invalid academic example id '\(ex.id)'.")
                }
                if !exampleIds.insert(ex.id).inserted {
                    errors.append("[Rule 2] Duplicate academic example id '\(ex.id)'.")
                }
                for slot in AcademicSlot.allCases {
                    let cid = ex.chunkId(for: slot)
                    if let ch = chunkMap[cid] {
                        if ch.slot != slot {
                            errors.append("[Rule 5] Academic example '\(ex.id)' chunk '\(cid)' has wrong slot.")
                        }
                    } else {
                        errors.append("[Rule 5] Academic example '\(ex.id)' references missing chunk '\(cid)'.")
                    }
                }
                checkThreeSpans(
                    label: "Academic example '\(ex.id)'",
                    text: ex.fullEn,
                    opener: ex.openerSpan,
                    core: ex.coreSpan,
                    closer: ex.closerSpan
                )
            }
            formulaMap[formula.id] = formula
        }

        var promptIds = Set<String>()
        for prompt in academic.qaPrompts {
            if !matches(kebabRegex, prompt.id) {
                errors.append("[Rule 2] Invalid academic qaPrompt id '\(prompt.id)'.")
            }
            if !promptIds.insert(prompt.id).inserted {
                errors.append("[Rule 2] Duplicate academic qaPrompt id '\(prompt.id)'.")
            }
            if formulaMap[prompt.formulaId] == nil {
                errors.append("[Rule 5] Academic qaPrompt '\(prompt.id)' references missing formula '\(prompt.formulaId)'.")
            }
            checkThreeSpans(
                label: "Academic qaPrompt '\(prompt.id)'",
                text: prompt.modelAnswerEn,
                opener: prompt.openerSpan,
                core: prompt.coreSpan,
                closer: prompt.closerSpan
            )
        }

        var sprintIds = Set<String>()
        for sprint in academic.flowSprints {
            if !matches(kebabRegex, sprint.id) {
                errors.append("[Rule 2] Invalid academic flowSprint id '\(sprint.id)'.")
            }
            if !sprintIds.insert(sprint.id).inserted {
                errors.append("[Rule 2] Duplicate academic flowSprint id '\(sprint.id)'.")
            }
            if sprint.steps.count != 3 {
                errors.append("[Rule 6] Academic flowSprint '\(sprint.id)' must have exactly 3 steps.")
            }
            for (idx, step) in sprint.steps.enumerated() {
                if formulaMap[step.formulaId] == nil {
                    errors.append("[Rule 5] Academic flowSprint '\(sprint.id)' step[\(idx)] references missing formula '\(step.formulaId)'.")
                }
                checkThreeSpans(
                    label: "Academic flowSprint '\(sprint.id)' step[\(idx)]",
                    text: step.lineEn,
                    opener: step.openerSpan,
                    core: step.coreSpan,
                    closer: step.closerSpan
                )
            }
        }
    }

    // MARK: - Span Helpers (Shared with Highlighting Engine)

    public static func exactRanges(of needle: String, in haystack: String) -> [Range<String.Index>] {
        guard !needle.isEmpty else { return [] }
        var results: [Range<String.Index>] = []
        var searchStart = haystack.startIndex
        while searchStart < haystack.endIndex,
              let range = haystack.range(of: needle, options: [], range: searchStart..<haystack.endIndex) {
            results.append(range)
            searchStart = haystack.index(after: range.lowerBound)
        }
        return results
    }

    public static func rangesOverlap(_ r1: Range<String.Index>, _ r2: Range<String.Index>) -> Bool {
        !(r1.upperBound <= r2.lowerBound || r2.upperBound <= r1.lowerBound)
    }

    private static func matches(_ regex: NSRegularExpression, _ value: String) -> Bool {
        let range = NSRange(value.startIndex..<value.endIndex, in: value)
        return regex.firstMatch(in: value, options: [], range: range) != nil
    }
}

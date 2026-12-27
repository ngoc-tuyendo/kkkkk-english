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

        return DataValidationReport(errors: errors, warnings: warnings)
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

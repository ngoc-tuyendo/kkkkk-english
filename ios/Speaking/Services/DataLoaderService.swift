import Foundation

// MARK: - Merged Dataset Snapshot

public struct MergedDataset: Sendable {
    public let verbs: [VerbDefinition]
    public let verbMap: [VerbID: VerbDefinition]
    public let phrases: [PhraseItem]
    public let phraseMap: [String: PhraseItem]
    public let lanes: [SpectrumLane]
    public let chains: [StoryChain]
    public let axes: [NuanceAxis]
    public let academic: AcademicPack
    public let academicGroupMap: [String: AcademicChunkGroup]
    public let academicChunkMap: [String: AcademicChunk]
    public let academicFormulaMap: [String: AcademicFormula]
    public let visuals: VisualAtlasPack
    public let chainMap: [String: StoryChain]
    public let enCueByPhraseId: [String: String]
    public let laneIdsByPhrase: [String: [String]]

    public init(
        verbs: [VerbDefinition],
        verbMap: [VerbID: VerbDefinition],
        phrases: [PhraseItem],
        phraseMap: [String: PhraseItem],
        lanes: [SpectrumLane],
        chains: [StoryChain],
        axes: [NuanceAxis] = [],
        academic: AcademicPack = .empty,
        visuals: VisualAtlasPack = .empty,
        laneIdsByPhrase: [String: [String]]
    ) {
        self.verbs = verbs
        self.verbMap = verbMap
        self.phrases = phrases
        self.phraseMap = phraseMap
        self.lanes = lanes
        self.chains = chains
        self.axes = axes
        self.academic = academic
        self.academicGroupMap = Dictionary(uniqueKeysWithValues: academic.groups.map { ($0.id, $0) })
        self.academicChunkMap = Dictionary(uniqueKeysWithValues: academic.chunks.map { ($0.id, $0) })
        self.academicFormulaMap = Dictionary(uniqueKeysWithValues: academic.formulas.map { ($0.id, $0) })
        self.visuals = visuals
        self.chainMap = Dictionary(uniqueKeysWithValues: chains.map { ($0.id, $0) })

        var cueMap: [String: String] = visuals.phraseCues ?? [:]
        for scene in visuals.scenes {
            for hs in scene.hotspots where cueMap[hs.phraseId] == nil {
                cueMap[hs.phraseId] = hs.enCue
            }
        }
        for board in visuals.forceBoards {
            for item in board.items where cueMap[item.phraseId] == nil {
                cueMap[item.phraseId] = item.enCue
            }
        }
        self.enCueByPhraseId = cueMap
        self.laneIdsByPhrase = laneIdsByPhrase
    }
}

public enum DataLoaderError: LocalizedError, Sendable {
    case seedFileNotFound
    case decodeFailed(String)
    case validationFailed([String])

    public var errorDescription: String? {
        switch self {
        case .seedFileNotFound:
            return "Could not locate seed_data.json in app bundle."
        case .decodeFailed(let detail):
            return "Failed to parse JSON: \(detail)"
        case .validationFailed(let errors):
            return DataValidationError.failed(errors: errors).localizedDescription
        }
    }
}

public enum DataLoaderService {
    public static func makeJSONDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            let f1 = ISO8601DateFormatter()
            f1.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = f1.date(from: string) { return date }
            let f2 = ISO8601DateFormatter()
            f2.formatOptions = [.withInternetDateTime]
            if let date = f2.date(from: string) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO-8601 date: \(string)")
        }
        return decoder
    }

    public static func makeJSONEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    public static func loadSeedPack(from bundle: Bundle = .speakingResources) throws -> ContentPackDocument {
        let url = bundle.url(forResource: "seed_data", withExtension: "json")
            ?? bundle.url(forResource: "seed_data", withExtension: "json", subdirectory: "Resources")
        guard let url else {
            throw DataLoaderError.seedFileNotFound
        }
        let data = try Data(contentsOf: url)
        let pack = try decodeContentPack(from: data)
        let report = DataValidator.validate(pack: pack, strictCoverage: true)
        guard report.isValid else {
            throw DataLoaderError.validationFailed(report.errors)
        }
        return pack
    }

    public static func decodeContentPack(from data: Data) throws -> ContentPackDocument {
        do {
            return try makeJSONDecoder().decode(ContentPackDocument.self, from: data)
        } catch {
            throw DataLoaderError.decodeFailed(error.localizedDescription)
        }
    }

    public static func decodeBackup(from data: Data) throws -> UserBackupDocument {
        do {
            return try makeJSONDecoder().decode(UserBackupDocument.self, from: data)
        } catch {
            throw DataLoaderError.decodeFailed(error.localizedDescription)
        }
    }

    public static func encodeBackup(_ backup: UserBackupDocument) throws -> Data {
        try makeJSONEncoder().encode(backup)
    }

    public static func merge(seed: ContentPackDocument, importedPacks: [ContentPackDocument]) -> MergedDataset {
        var verbOrder: [VerbID] = []
        var verbMap: [VerbID: VerbDefinition] = [:]

        func registerVerb(_ def: VerbDefinition) {
            if verbMap[def.id] == nil {
                verbOrder.append(def.id)
            }
            verbMap[def.id] = def
        }

        for def in VerbDefinition.coreDefaults {
            registerVerb(def)
        }

        let allPacks = [seed] + importedPacks

        var phraseOrder: [String] = []
        var phraseMap: [String: PhraseItem] = [:]
        var laneOrder: [String] = []
        var laneMap: [String: SpectrumLane] = [:]
        var chainOrder: [String] = []
        var chainMap: [String: StoryChain] = [:]
        var axisOrder: [String] = []
        var axisMap: [String: NuanceAxis] = [:]

        var acGroupOrder: [String] = []
        var acGroupMap: [String: AcademicChunkGroup] = [:]
        var acChunkOrder: [String] = []
        var acChunkMap: [String: AcademicChunk] = [:]
        var acFormulaOrder: [String] = []
        var acFormulaMap: [String: AcademicFormula] = [:]
        var acPromptOrder: [String] = []
        var acPromptMap: [String: AcademicQAPrompt] = [:]
        var acSprintOrder: [String] = []
        var acSprintMap: [String: AcademicFlowSprint] = [:]
        var acPresetOrder: [String] = []
        var acPresetMap: [String: AcademicDomainPreset] = [:]

        var visPhysicsOrder: [VerbID] = []
        var visPhysicsMap: [VerbID: VerbPhysicsCard] = [:]
        var visSceneOrder: [String] = []
        var visSceneMap: [String: IllustratedScene] = [:]
        var visBoardOrder: [String] = []
        var visBoardMap: [String: ForceDiagramBoard] = [:]
        var visStoryOrder: [String] = []
        var visStoryMap: [String: VisualStoryboard] = [:]
        var visPhraseCues: [String: String] = [:]

        for pack in allPacks {
            for v in pack.verbs ?? [] {
                registerVerb(v)
            }
            for p in pack.phrases {
                if phraseMap[p.id] == nil {
                    phraseOrder.append(p.id)
                }
                phraseMap[p.id] = p
                if verbMap[p.verb] == nil {
                    let paletteKey = PaletteColorKey.allCases[verbOrder.count % PaletteColorKey.allCases.count]
                    registerVerb(VerbDefinition(id: p.verb, label: p.verb.rawValue, palette: paletteKey))
                }
            }
            for l in pack.lanes {
                if laneMap[l.id] == nil {
                    laneOrder.append(l.id)
                }
                laneMap[l.id] = l
            }
            for c in pack.chains {
                if chainMap[c.id] == nil {
                    chainOrder.append(c.id)
                }
                chainMap[c.id] = c
            }
            for a in pack.axes ?? [] {
                if axisMap[a.id] == nil {
                    axisOrder.append(a.id)
                }
                axisMap[a.id] = a
            }
            if let ac = pack.academic {
                for g in ac.groups {
                    if acGroupMap[g.id] == nil { acGroupOrder.append(g.id) }
                    acGroupMap[g.id] = g
                }
                for ch in ac.chunks {
                    if acChunkMap[ch.id] == nil { acChunkOrder.append(ch.id) }
                    acChunkMap[ch.id] = ch
                }
                for fm in ac.formulas {
                    if acFormulaMap[fm.id] == nil { acFormulaOrder.append(fm.id) }
                    acFormulaMap[fm.id] = fm
                }
                for pr in ac.qaPrompts {
                    if acPromptMap[pr.id] == nil { acPromptOrder.append(pr.id) }
                    acPromptMap[pr.id] = pr
                }
                for sp in ac.flowSprints {
                    if acSprintMap[sp.id] == nil { acSprintOrder.append(sp.id) }
                    acSprintMap[sp.id] = sp
                }
                for pre in ac.domainPresets {
                    if acPresetMap[pre.id] == nil { acPresetOrder.append(pre.id) }
                    acPresetMap[pre.id] = pre
                }
            }
            if let vis = pack.visuals {
                for vp in vis.verbPhysics {
                    if visPhysicsMap[vp.verb] == nil { visPhysicsOrder.append(vp.verb) }
                    visPhysicsMap[vp.verb] = vp
                }
                for sc in vis.scenes {
                    if visSceneMap[sc.id] == nil { visSceneOrder.append(sc.id) }
                    visSceneMap[sc.id] = sc
                }
                for bd in vis.forceBoards {
                    if visBoardMap[bd.id] == nil { visBoardOrder.append(bd.id) }
                    visBoardMap[bd.id] = bd
                }
                for sb in vis.storyboards {
                    if visStoryMap[sb.id] == nil { visStoryOrder.append(sb.id) }
                    visStoryMap[sb.id] = sb
                }
                if let cues = vis.phraseCues {
                    for (k, v) in cues {
                        visPhraseCues[k] = v
                    }
                }
            }
        }

        let verbs = verbOrder.compactMap { verbMap[$0] }
        let phrases = phraseOrder.compactMap { phraseMap[$0] }
        let lanes = laneOrder.compactMap { laneMap[$0] }
        let chains = chainOrder.compactMap { chainMap[$0] }
        let axes = axisOrder.compactMap { axisMap[$0] }
        let academic = AcademicPack(
            groups: acGroupOrder.compactMap { acGroupMap[$0] },
            chunks: acChunkOrder.compactMap { acChunkMap[$0] },
            formulas: acFormulaOrder.compactMap { acFormulaMap[$0] }.sorted { $0.order < $1.order },
            qaPrompts: acPromptOrder.compactMap { acPromptMap[$0] },
            flowSprints: acSprintOrder.compactMap { acSprintMap[$0] },
            domainPresets: acPresetOrder.compactMap { acPresetMap[$0] }
        )

        let visuals = VisualAtlasPack(
            verbPhysics: visPhysicsOrder.compactMap { visPhysicsMap[$0] },
            scenes: visSceneOrder.compactMap { visSceneMap[$0] },
            forceBoards: visBoardOrder.compactMap { visBoardMap[$0] },
            storyboards: visStoryOrder.compactMap { visStoryMap[$0] },
            phraseCues: visPhraseCues.isEmpty ? nil : visPhraseCues
        )

        var laneIdsByPhrase: [String: [String]] = [:]
        for lane in lanes {
            for pid in lane.allReferencedPhraseIds {
                laneIdsByPhrase[pid, default: []].append(lane.id)
            }
        }

        return MergedDataset(
            verbs: verbs,
            verbMap: verbMap,
            phrases: phrases,
            phraseMap: phraseMap,
            lanes: lanes,
            chains: chains,
            axes: axes,
            academic: academic,
            visuals: visuals,
            laneIdsByPhrase: laneIdsByPhrase
        )
    }
}

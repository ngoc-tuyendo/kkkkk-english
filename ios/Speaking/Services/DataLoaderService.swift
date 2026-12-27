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
    public let laneIdsByPhrase: [String: [String]]

    public init(
        verbs: [VerbDefinition],
        verbMap: [VerbID: VerbDefinition],
        phrases: [PhraseItem],
        phraseMap: [String: PhraseItem],
        lanes: [SpectrumLane],
        chains: [StoryChain],
        axes: [NuanceAxis] = [],
        laneIdsByPhrase: [String: [String]]
    ) {
        self.verbs = verbs
        self.verbMap = verbMap
        self.phrases = phrases
        self.phraseMap = phraseMap
        self.lanes = lanes
        self.chains = chains
        self.axes = axes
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
        }

        let verbs = verbOrder.compactMap { verbMap[$0] }
        let phrases = phraseOrder.compactMap { phraseMap[$0] }
        let lanes = laneOrder.compactMap { laneMap[$0] }
        let chains = chainOrder.compactMap { chainMap[$0] }
        let axes = axisOrder.compactMap { axisMap[$0] }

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
            laneIdsByPhrase: laneIdsByPhrase
        )
    }
}

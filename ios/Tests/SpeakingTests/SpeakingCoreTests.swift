import Foundation
import Testing
@testable import SpeakingCore

@Suite("Speaking Core Engine & Data Integrity Tests")
struct SpeakingCoreTests {

    @Test("Load and validate bundled seed_data.json (163 phrases, 18 lanes, 24 chains)")
    func testLoadBundledSeedData() throws {
        let seed = try DataLoaderService.loadSeedPack(from: .speakingResources)
        #expect(seed.schemaVersion == 1)
        #expect(seed.packId == "core-6-verbs-v1")
        #expect(seed.phrases.count == 163)
        #expect(seed.lanes.count == 18)
        #expect(seed.chains.count == 24)

        let report = DataValidator.validate(pack: seed, strictCoverage: true)
        #expect(report.isValid, "Seed validation errors: \(report.errors)")
        #expect(report.warnings.isEmpty)

        let dataset = DataLoaderService.merge(seed: seed, importedPacks: [])
        #expect(dataset.verbs.count == 6)
        #expect(dataset.phraseMap.count == 163)
        #expect(dataset.phrases.filter { $0.tier == 1 }.count == 65)
        #expect(dataset.phrases.filter { $0.vIngTrap }.count == 9)
    }

    @Test("DataValidator catches same-verb cross example and overlapping spans")
    func testValidatorRejectsInvalidPack() throws {
        let badPhrase = PhraseItem(
            id: "put-down",
            verb: VerbID(rawValue: "PUT"),
            phrase: "put down",
            chunkClass: .core,
            tier: 1,
            icon: "arrow.down.circle",
            nuanceTag: "Đặt xuống",
            meaning: "đặt vật gì xuống",
            trapNote: "",
            vIngTrap: false,
            example: CrossExample(
                logicType: .causeResult,
                targetId: "put-away",
                clause1En: "put down the box",
                clause2En: "the box away", // overlaps with "the box"
                fullSentenceEn: "Please put down the box away right now.",
                fullSentenceVi: "Làm ơn đặt cái hộp xuống ngay bây giờ."
            )
        )
        let sameVerbTarget = PhraseItem(
            id: "put-away",
            verb: VerbID(rawValue: "PUT"), // same verb -> Rule 3 error!
            phrase: "put away",
            chunkClass: .core,
            tier: 1,
            icon: "archivebox",
            nuanceTag: "Cất đi",
            meaning: "cất gọn đồ đạc",
            trapNote: "",
            vIngTrap: false,
            example: CrossExample(
                logicType: .causeResult,
                targetId: "put-down",
                clause1En: "put away your phone",
                clause2En: "put down the notes",
                fullSentenceEn: "Put away your phone and put down the notes.",
                fullSentenceVi: "Cất điện thoại và đặt ghi chú xuống."
            )
        )
        let badPack = ContentPackDocument(
            schemaVersion: 2, // Rule 1 error
            packId: "Bad_Pack", // Rule 2 error
            title: "Bad Pack",
            verbs: [VerbDefinition(id: VerbID(rawValue: "PUT"), label: "PUT", palette: .indigo)],
            phrases: [badPhrase, sameVerbTarget],
            lanes: [],
            chains: []
        )

        let report = DataValidator.validate(pack: badPack, strictCoverage: true)
        #expect(!report.isValid)
        #expect(report.errors.contains { $0.contains("[Rule 1]") })
        #expect(report.errors.contains { $0.contains("[Rule 2]") })
        #expect(report.errors.contains { $0.contains("[Rule 3]") })
        #expect(report.errors.contains { $0.contains("[Rule 4]") })
        #expect(report.errors.contains { $0.contains("[Rule 8]") })
    }

    @MainActor
    @Test("SpectrumStore diacritic-insensitive search, Spotlight highlight, and jumpToPartner")
    func testSpectrumStoreBehavior() throws {
        let seed = try DataLoaderService.loadSeedPack(from: .speakingResources)
        let dataset = DataLoaderService.merge(seed: seed, importedPacks: [])
        let store = SpectrumStore()

        // Diacritic-insensitive search with Vietnamese đ -> d
        store.filter.query = "chuan bi"
        let matched = store.matchingPhraseIds(in: dataset, masteredIds: [])
        #expect(matched.contains("get-ready"))

        store.clearAllFilters()
        store.filter.verb = .get
        store.selectPhrase("get-ready")
        let selected = try #require(store.selectedPhrase(in: dataset))
        let targetId = selected.example.targetId
        let target = try #require(dataset.phraseMap[targetId])
        #expect(target.verb != selected.verb)

        let allIds = Set(dataset.phrases.map(\.id))
        #expect(store.highlightState(for: selected.id, in: dataset, matchedIds: allIds) == .selected)
        #expect(store.highlightState(for: targetId, in: dataset, matchedIds: allIds) == .linkedTarget)
        #expect(store.highlightState(for: "take-notes", in: dataset, matchedIds: allIds) == .dimmed)

        // Jump to partner relaxes incompatible verb filter and scrolls to target
        store.jumpToPartner(in: dataset, masteredIds: [])
        #expect(store.selectedId == targetId)
        #expect(store.scrollToPhraseId == targetId)
        #expect(store.filter.verb == nil)
        #expect(store.isClause2Revealed == false)
    }

    @MainActor
    @Test("StudioEngine 2-Stop & 3-Stop filtering, Active Recall masking, and Shuffle")
    func testStudioEngineBehavior() throws {
        let seed = try DataLoaderService.loadSeedPack(from: .speakingResources)
        let dataset = DataLoaderService.merge(seed: seed, importedPacks: [])
        let engine = StudioEngine()

        // 2-Stop mode
        let twoStopPool = engine.pool(from: dataset)
        #expect(twoStopPool.count == 163)

        // 3-Stop mode
        engine.mode = .threeStop
        let threeStopPool = engine.pool(from: dataset)
        #expect(threeStopPool.count == 24)

        let first = try #require(engine.currentItem(from: dataset))
        #expect(first.nodes.count == 3)
        #expect(Set(first.nodes.map(\.verb)).count == 3)

        // Active Recall hides stops 1 & 2 with [ ??? · VERB ] and speaking://reveal/<idx>
        let masked = StudioEngine.buildAttributedSentence(
            fullSentence: first.fullEn,
            spans: first.spans,
            verbs: first.nodes.map(\.verb),
            isHideMode: true,
            revealedIndices: [],
            paletteResolver: { _ in .blue }
        )
        let maskedString = String(masked.characters)
        #expect(maskedString.contains(first.spans[0]))
        #expect(!maskedString.contains(first.spans[1]))
        #expect(!maskedString.contains(first.spans[2]))
        #expect(maskedString.contains("[ ??? · \(first.nodes[1].verb.rawValue) ]"))
        #expect(maskedString.contains("[ ??? · \(first.nodes[2].verb.rawValue) ]"))

        // Reveal stop 1
        engine.toggleReveal(index: 1)
        let partial = StudioEngine.buildAttributedSentence(
            fullSentence: first.fullEn,
            spans: first.spans,
            verbs: first.nodes.map(\.verb),
            isHideMode: true,
            revealedIndices: engine.revealedIndices,
            paletteResolver: { _ in .blue }
        )
        let partialString = String(partial.characters)
        #expect(partialString.contains(first.spans[1]))
        #expect(!partialString.contains(first.spans[2]))

        // Shuffle (reduced motion) picks a different index and resets reveals
        let oldIndex = engine.currentIndex
        engine.shuffle(in: dataset, reduceMotion: true)
        #expect(engine.currentIndex != oldIndex)
        #expect(engine.revealedIndices.isEmpty)
    }

    @MainActor
    @Test("QuizEngine generates 12 dynamic questions with base-form options and scores accurately")
    func testQuizEngineBehavior() throws {
        let seed = try DataLoaderService.loadSeedPack(from: .speakingResources)
        let dataset = DataLoaderService.merge(seed: seed, importedPacks: [])
        let engine = QuizEngine()

        engine.startNewSession(dataset: dataset, masteredIds: [], quizStats: QuizStats())
        #expect(engine.questions.count == 12)

        let crossCount = engine.questions.filter { $0.kind == .crossVerbCompletion }.count
        let trapCount = engine.questions.filter { $0.kind == .nuanceTrap }.count
        #expect(crossCount == 6)
        #expect(trapCount == 6)

        for q in engine.questions {
            #expect(q.promptSentence.contains("________"))
            #expect(q.options.count == 4)
            #expect(q.options.contains { $0.id == q.correctPhrase.id && $0.phrase == q.correctPhrase.phrase })
            #expect(Set(q.options.map { $0.phrase.lowercased() }).count == 4)
        }

        // Answer all 12 correctly
        var finalResult: QuizSessionResult? = nil
        for _ in 0..<12 {
            let q = try #require(engine.currentQuestion)
            let isCorrect = engine.submitAnswer(phraseId: q.correctPhrase.id)
            #expect(isCorrect)
            finalResult = engine.advance()
        }

        let result = try #require(finalResult)
        #expect(result.correctCount == 12)
        #expect(result.bestStreak == 12)
        #expect(result.percent == 100.0)
        #expect(result.missedRecords.isEmpty)
    }

    @MainActor
    @Test("AppRepository persistence, extensible PUT pack import, backup restore, and Undo")
    func testRepositoryPersistenceAndExtensiblePack() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("speaking-test-\(UUID().uuidString)", isDirectory: true)
        let suiteName = "speaking-test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer {
            try? FileManager.default.removeItem(at: tempDir)
            defaults.removePersistentDomain(forName: suiteName)
        }

        let persistence = PersistenceService(baseDirectory: tempDir, userDefaults: defaults)
        let repo = AppRepository(persistence: persistence, bundle: .speakingResources)
        #expect(repo.loadError == nil)
        #expect(repo.dataset.phrases.count == 163)

        // Toggle mastery & update settings
        repo.toggleMastered("get-ready")
        repo.updateSettings {
            $0.ttsRate = 1.15
            $0.themeMode = .dark
        }
        #expect(repo.isMastered("get-ready"))

        // Import extensible Content Pack with new verb PUT referencing existing GET chunk
        let putPhrase = PhraseItem(
            id: "put-off",
            verb: VerbID(rawValue: "PUT"),
            phrase: "put off [a meeting / V-ing]",
            chunkClass: .core,
            tier: 1,
            icon: "calendar.badge.clock",
            nuanceTag: "Trì hoãn",
            meaning: "dời lại, trì hoãn việc gì sang lúc khác",
            trapNote: "Sau 'put off' dùng V-ing (put off calling), không dùng to-V.",
            vIngTrap: true,
            example: CrossExample(
                logicType: .problemSolution,
                targetId: "get-sth-done",
                clause1En: "putting off the report",
                clause2En: "get it done today",
                fullSentenceEn: "Stop putting off the report and just get it done today.",
                fullSentenceVi: "Đừng trì hoãn bản báo cáo nữa mà cứ làm xong hôm nay đi."
            )
        )
        let putPack = ContentPackDocument(
            schemaVersion: 1,
            packId: "put-extension-v1",
            title: "PUT Verb Extension",
            verbs: [VerbDefinition(id: VerbID(rawValue: "PUT"), label: "PUT", palette: .indigo)],
            phrases: [putPhrase],
            lanes: [],
            chains: []
        )
        let packData = try DataLoaderService.makeJSONEncoder().encode(putPack)
        let imported = try repo.importContentPack(from: packData)
        #expect(imported.packId == "put-extension-v1")
        #expect(repo.dataset.phrases.count == 164)
        #expect(repo.dataset.verbMap[VerbID(rawValue: "PUT")]?.palette == .indigo)

        // Export backup, reset progress, then restore via Undo & Backup
        let backupData = try repo.makeBackupData()
        let resetUndo = repo.resetProgress()
        #expect(!repo.isMastered("get-ready"))

        repo.restoreUndoSnapshot(resetUndo)
        #expect(repo.isMastered("get-ready"))

        // Reload in a brand-new AppRepository instance -> verifies disk persistence!
        let reloaded = AppRepository(persistence: persistence, bundle: .speakingResources)
        #expect(reloaded.isMastered("get-ready"))
        #expect(reloaded.settings.ttsRate == 1.15)
        #expect(reloaded.settings.themeMode == .dark)
        #expect(reloaded.dataset.phrases.count == 164)

        // Restore backup on a fresh repository
        let freshDir = FileManager.default.temporaryDirectory.appendingPathComponent("speaking-test-fresh-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: freshDir) }
        let freshRepo = AppRepository(
            persistence: PersistenceService(baseDirectory: freshDir, userDefaults: defaults),
            bundle: .speakingResources
        )
        _ = try freshRepo.restoreBackup(from: backupData)
        #expect(freshRepo.isMastered("get-ready"))
        #expect(freshRepo.dataset.phrases.count == 164)
    }

    @MainActor
    @Test("NuanceAxesStore loads 12 curated axes, filters by verb & Vietnamese search, and steps neighbors")
    func testNuanceAxesBehavior() throws {
        let seed = try DataLoaderService.loadSeedPack(from: .speakingResources)
        #expect(seed.axes?.count == 12)
        let dataset = DataLoaderService.merge(seed: seed, importedPacks: [])
        #expect(dataset.axes.count == 12)

        let store = NuanceAxesStore()
        #expect(store.filteredAxes(in: dataset).count == 12)

        // Filter by verb MAKE
        store.verbFilter = .make
        let makeAxes = store.filteredAxes(in: dataset)
        #expect(!makeAxes.isEmpty)
        for axis in makeAxes {
            #expect(axis.stops.contains { dataset.phraseMap[$0.phraseId]?.verb == .make })
        }

        // Diacritic-insensitive search across anchors / stops
        store.clearFilters()
        store.query = "luot nhanh"
        let lookAxes = store.filteredAxes(in: dataset)
        #expect(lookAxes.count == 1)
        #expect(lookAxes[0].id == "axis-look-review")

        // Select stop and step forward/backward along axis
        store.clearFilters()
        store.select(axisId: "axis-look-review", phraseId: "have-a-look")
        let first = try #require(store.resolvedSelection(in: dataset))
        #expect(first.stopIndex == 0)
        #expect(first.phrase.verb == .have)

        store.stepOnAxis(delta: 1, in: dataset)
        let second = try #require(store.resolvedSelection(in: dataset))
        #expect(second.stopIndex == 1)
        #expect(second.phrase.id == "take-a-look")
    }
}

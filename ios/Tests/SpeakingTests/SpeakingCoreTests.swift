import Foundation
import AVFoundation
import Testing
@testable import SpeakingCore

@Suite("Speaking Core Engine & Data Integrity Tests")
struct SpeakingCoreTests {

    @Test("Load and validate bundled seed_data.json (163 phrases, 22 lanes, 56 chains)")
    func testLoadBundledSeedData() throws {
        let seed = try DataLoaderService.loadSeedPack(from: .speakingResources)
        #expect(seed.schemaVersion == 1)
        #expect(seed.packId == "core-6-verbs-v1")
        #expect(seed.phrases.count == 163)
        #expect(seed.lanes.count == 22)
        #expect(seed.chains.count == 56)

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

        // Jump to partner relaxes incompatible verb filter, expands target lane, and scrolls to target
        store.jumpToPartner(in: dataset, masteredIds: [])
        #expect(store.selectedId == targetId)
        #expect(store.scrollToPhraseId == targetId)
        #expect(store.filter.verb == nil)
        #expect(store.isClause2Revealed == false)
        let targetLanes = dataset.laneIdsByPhrase[targetId] ?? []
        if let expanded = store.expandedLaneId {
            #expect(targetLanes.contains(expanded))
        }

        // Single-focus accordion behavior: collapsed by default, pressing one collapses others
        let freshStore = SpectrumStore()
        #expect(freshStore.expandedLaneId == nil)
        let firstLaneId = try #require(dataset.lanes.first?.id)
        let secondLaneId = try #require(dataset.lanes.dropFirst().first?.id)
        freshStore.toggleLane(firstLaneId)
        #expect(freshStore.isLaneExpanded(firstLaneId))
        #expect(!freshStore.isLaneExpanded(secondLaneId))
        freshStore.toggleLane(secondLaneId)
        #expect(!freshStore.isLaneExpanded(firstLaneId))
        #expect(freshStore.isLaneExpanded(secondLaneId))
        freshStore.toggleLane(secondLaneId)
        #expect(freshStore.expandedLaneId == nil)

        // Mastery filter: Mastered vs Unmastered are mutually exclusive and filter accurately
        let masteredSet: Set<String> = ["get-ready", "take-notes"]
        freshStore.filter.onlyMastered = true
        #expect(freshStore.filter.mastery == .mastered)
        #expect(!freshStore.filter.onlyUnmastered)
        let masteredMatches = freshStore.matchingPhraseIds(in: dataset, masteredIds: masteredSet)
        #expect(masteredMatches == masteredSet)

        freshStore.filter.onlyUnmastered = true
        #expect(freshStore.filter.mastery == .unmastered)
        #expect(!freshStore.filter.onlyMastered)
        let unmasteredMatches = freshStore.matchingPhraseIds(in: dataset, masteredIds: masteredSet)
        #expect(!unmasteredMatches.contains("get-ready"))
        #expect(unmasteredMatches.count == dataset.phrases.count - 2)

        // focusPhrase relaxes incompatible mastery filter and expands lane
        freshStore.focusPhrase("get-ready", in: dataset, masteredIds: masteredSet)
        #expect(freshStore.selectedId == "get-ready")
        #expect(freshStore.filter.mastery == nil)
        #expect(freshStore.expandedLaneId != nil)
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
        #expect(threeStopPool.count == 56)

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

        // Studio mastery progress across 2-Stop & 3-Stop modes
        let firstTwoStop = try #require(twoStopPool.first)
        let studioSample: Set<String> = [firstTwoStop.id, first.id]
        let twoStopProgress = engine.masteryProgress(for: .twoStop, in: dataset, studioMasteredIds: studioSample)
        #expect(twoStopProgress.total == 163)
        #expect(twoStopProgress.mastered == 1)
        let threeStopProgress = engine.masteryProgress(for: .threeStop, in: dataset, studioMasteredIds: studioSample)
        #expect(threeStopProgress.total == 56)
        #expect(threeStopProgress.mastered == 1)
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

        // Toggle mastery (phrases & Studio flows) & update settings
        repo.toggleMastered("get-ready")
        repo.toggleStudioMastered("2stop-get-ready")
        repo.updateSettings {
            $0.ttsRate = 1.15
            $0.themeMode = .dark
        }
        #expect(repo.isMastered("get-ready"))
        #expect(repo.isStudioMastered("2stop-get-ready"))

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
        #expect(!repo.isStudioMastered("2stop-get-ready"))

        repo.restoreUndoSnapshot(resetUndo)
        #expect(repo.isMastered("get-ready"))
        #expect(repo.isStudioMastered("2stop-get-ready"))

        // Reload in a brand-new AppRepository instance -> verifies disk persistence!
        let reloaded = AppRepository(persistence: persistence, bundle: .speakingResources)
        #expect(reloaded.isMastered("get-ready"))
        #expect(reloaded.isStudioMastered("2stop-get-ready"))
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
        #expect(freshRepo.isStudioMastered("2stop-get-ready"))
        #expect(freshRepo.dataset.phrases.count == 164)
    }

    @MainActor
    @Test("NuanceAxesStore loads 14 curated axes, filters by verb & Vietnamese search, and steps neighbors")
    func testNuanceAxesBehavior() throws {
        let seed = try DataLoaderService.loadSeedPack(from: .speakingResources)
        #expect(seed.axes?.count == 14)
        let dataset = DataLoaderService.merge(seed: seed, importedPacks: [])
        #expect(dataset.axes.count == 14)

        let store = NuanceAxesStore()
        #expect(store.filteredAxes(in: dataset).count == 14)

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

        // Single-focus accordion behavior: collapsed by default, pressing one collapses others
        let accordionStore = NuanceAxesStore()
        #expect(accordionStore.expandedAxisId == nil)
        let firstAxisId = try #require(dataset.axes.first?.id)
        let secondAxisId = try #require(dataset.axes.dropFirst().first?.id)
        accordionStore.toggleAxis(firstAxisId)
        #expect(accordionStore.isAxisExpanded(firstAxisId))
        #expect(!accordionStore.isAxisExpanded(secondAxisId))
        accordionStore.toggleAxis(secondAxisId)
        #expect(!accordionStore.isAxisExpanded(firstAxisId))
        #expect(accordionStore.isAxisExpanded(secondAxisId))
        accordionStore.toggleAxis(secondAxisId)
        #expect(accordionStore.expandedAxisId == nil)

        // Nuance Axes mastery progress counts unique stops mastered across all axes
        let axesProgress = store.masteryProgress(in: dataset, masteredIds: ["have-a-look", "take-a-look"])
        #expect(axesProgress.total > 0)
        #expect(axesProgress.mastered == 2)
    }

    @MainActor
    @Test("UserProfile initials, avatar upload compression, remove with Undo, and persistence")
    func testProfileAvatarUploadRemoveAndPersistence() throws {
        #expect(UserProfile(displayName: "  Do Tuyen  ").initials == "DT")
        #expect(UserProfile(displayName: "Tuyen").initials == "TU")
        #expect(UserProfile(displayName: "   ").initials == "")

        let iconURL = try #require(
            Bundle.speakingResources.url(forResource: "app_icon", withExtension: "png")
            ?? Bundle.speakingResources.url(forResource: "app_icon", withExtension: "png", subdirectory: "Resources")
        )
        let rawIconData = try Data(contentsOf: iconURL)

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("speaking-profile-\(UUID().uuidString)", isDirectory: true)
        let suiteName = "speaking-profile-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer {
            try? FileManager.default.removeItem(at: tempDir)
            defaults.removePersistentDomain(forName: suiteName)
        }

        let persistence = PersistenceService(baseDirectory: tempDir, userDefaults: defaults)
        let repo = AppRepository(persistence: persistence, bundle: .speakingResources)

        repo.updateProfileName("Do Tuyen")
        try repo.updateProfileAvatar(from: rawIconData)
        #expect(repo.userProfile.displayName == "Do Tuyen")
        #expect(repo.profileAvatarData != nil)

        // Verify persistence across reload
        let reloaded = AppRepository(persistence: persistence, bundle: .speakingResources)
        #expect(reloaded.userProfile.displayName == "Do Tuyen")
        #expect(reloaded.profileAvatarData == repo.profileAvatarData)

        // Export backup with profile & avatar
        let backupData = try repo.makeBackupData()

        // Remove avatar and undo
        let undoSnapshot = try #require(repo.removeProfileAvatar())
        #expect(repo.profileAvatarData == nil)
        #expect(persistence.loadProfileAvatarData() == nil)

        repo.restoreUndoSnapshot(undoSnapshot)
        #expect(repo.profileAvatarData != nil)

        // Restore backup on a fresh repository
        let freshDir = FileManager.default.temporaryDirectory.appendingPathComponent("speaking-profile-fresh-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: freshDir) }
        let freshRepo = AppRepository(
            persistence: PersistenceService(baseDirectory: freshDir, userDefaults: defaults),
            bundle: .speakingResources
        )
        _ = try freshRepo.restoreBackup(from: backupData)
        #expect(freshRepo.userProfile.displayName == "Do Tuyen")
        #expect(freshRepo.profileAvatarData == repo.profileAvatarData)
    }

    @MainActor
    @Test("Academic pack loads 68 chunks, 12 formulas, 12 Q&A prompts, 6 slide sprints, supports Playbook swap, Drill priority, Composer & Talk Sheet persistence")
    func testAcademicModuleEndToEnd() throws {
        let seed = try DataLoaderService.loadSeedPack(from: .speakingResources)
        let academic = try #require(seed.academic)
        #expect(academic.groups.count == 19)
        #expect(academic.chunks.count == 68)
        #expect(academic.formulas.count == 12)
        #expect(academic.qaPrompts.count == 12)
        #expect(academic.flowSprints.count == 6)
        #expect(academic.domainPresets.count == 5)

        let dataset = DataLoaderService.merge(seed: seed, importedPacks: [])
        let store = AcademicStore()

        // Context filtering (Presentation vs Q&A)
        #expect(store.filteredFormulas(in: dataset).count == 12)
        store.contextFilter = .presentation
        #expect(store.filteredFormulas(in: dataset).count == 7)
        store.contextFilter = .qa
        #expect(store.filteredFormulas(in: dataset).count == 5)
        store.contextFilter = nil

        // Playbook Active Recall masking + Tap-to-Swap
        let highlightFormula = try #require(dataset.academicFormulaMap["fm-highlight-finding"])
        let ex = try #require(highlightFormula.examples.first)
        let masked = AcademicStore.buildAttributedSentence(
            fullSentence: ex.fullEn,
            openerSpan: ex.openerSpan,
            coreSpan: ex.coreSpan,
            closerSpan: ex.closerSpan,
            isHideMode: true,
            revealedSlots: []
        )
        let maskedStr = String(masked.characters)
        #expect(maskedStr.contains("[ ??? · OPENER ]"))
        #expect(maskedStr.contains("[ ??? · CORE ]"))
        #expect(maskedStr.contains("[ ??? · CLOSER ]"))

        store.cycleSwap(slot: .opener, for: ex, in: dataset)
        let swapped = store.resolvedExample(ex, in: dataset)
        #expect(swapped.isSwapped)
        #expect(swapped.openerSpan != ex.openerSpan)
        #expect(swapped.fullEn.contains(swapped.openerSpan))

        // Composer live assembly with Smart Auto per-chunk defaults (zero cross-slot [X] collision!)
        store.ensureDefaultComposerSelection(in: dataset)
        store.selectedOpenerId = "op-when-it-comes-to"
        store.selectedCoreId = "co-stem-from"
        store.selectedCloserId = "cl-under-conditions"
        store.clearToSmartAuto()
        let req = store.slotRequirements(in: dataset)
        #expect(req.needsSubject)
        #expect(req.needsOpenerTopic)
        #expect(req.needsCoreX)
        #expect(!req.needsCoreY)
        #expect(req.needsCloserCondition)

        let composed = try #require(store.composedSentence(in: dataset))
        #expect(composed.openerSpan.contains("long-context inference"))
        #expect(composed.coreSpan.contains("label noise"))
        #expect(composed.closerSpan.contains("low-resource"))
        #expect(composed.fullEn.contains(composed.openerSpan))
        #expect(composed.fullEn.contains(composed.coreSpan))
        #expect(composed.fullEn.contains(composed.closerSpan))

        // Randomize topic slots fills fresh custom terms
        store.randomizeTopicSlots()
        #expect(!store.isUsingSmartAuto)
        #expect(!store.openerTopicText.isEmpty)
        #expect(!store.coreXText.isEmpty)
        #expect(!store.closerConditionText.isEmpty)

        // Smart pairing & shuffle
        store.applyIntentFormulaToComposer(highlightFormula, in: dataset)
        store.shuffleComposer(in: dataset)
        let afterShuffle = try #require(store.composedSentence(in: dataset))
        #expect(!afterShuffle.fullEn.isEmpty)

        // Persistence & Backup round-trip for Academic mastery, Q&A needs-practice, and Pinned Talk Sheet
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("speaking-ac-\(UUID().uuidString)", isDirectory: true)
        let suiteName = "speaking-ac-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer {
            try? FileManager.default.removeItem(at: tempDir)
            defaults.removePersistentDomain(forName: suiteName)
        }

        let persistence = PersistenceService(baseDirectory: tempDir, userDefaults: defaults)
        let repo = AppRepository(persistence: persistence, bundle: .speakingResources)

        repo.toggleAcademicMastered("fm-highlight-finding")
        repo.markAcademicPrompt("qa-latency-overhead", needsPractice: true)
        let pinned = repo.pinAcademicCombo(sentenceEn: composed.fullEn, note: "Main Result")
        let savedPreset = repo.saveCustomAcademicPreset(
            label: "My Paper",
            subject: "our decoder",
            topic: "speculative decoding",
            slotX: "draft latency",
            slotY: "target accuracy",
            condition: "long-sequence"
        )
        #expect(repo.isAcademicMastered("fm-highlight-finding"))
        #expect(repo.academicNeedsPracticeIds.contains("qa-latency-overhead"))
        #expect(repo.pinnedAcademicCombos.count == 1)
        #expect(repo.customAcademicPresets.count == 1)
        #expect(repo.customAcademicPresets.first?.id == savedPreset.id)

        // Priority ordering brings needsPractice prompt to index 0
        let ordered = store.orderedQAPrompts(in: dataset, needsPracticeIds: repo.academicNeedsPracticeIds)
        #expect(ordered.first?.id == "qa-latency-overhead")

        // Disk reload verifies persistence
        let reloaded = AppRepository(persistence: persistence, bundle: .speakingResources)
        #expect(reloaded.isAcademicMastered("fm-highlight-finding"))
        #expect(reloaded.academicNeedsPracticeIds.contains("qa-latency-overhead"))
        #expect(reloaded.pinnedAcademicCombos.first?.id == pinned.id)
        #expect(reloaded.customAcademicPresets.first?.label == "My Paper")

        // Backup & restore round-trip
        let backupData = try repo.makeBackupData()
        let freshDir = FileManager.default.temporaryDirectory.appendingPathComponent("speaking-ac-fresh-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: freshDir) }
        let freshRepo = AppRepository(
            persistence: PersistenceService(baseDirectory: freshDir, userDefaults: defaults),
            bundle: .speakingResources
        )
        _ = try freshRepo.restoreBackup(from: backupData)
        #expect(freshRepo.isAcademicMastered("fm-highlight-finding"))
        #expect(freshRepo.academicNeedsPracticeIds.contains("qa-latency-overhead"))
        #expect(freshRepo.pinnedAcademicCombos.count == 1)
        #expect(freshRepo.customAcademicPresets.count == 1)

        // Remove pinned combo & custom preset with Undo
        let undoSnap = try #require(freshRepo.removePinnedAcademicCombo(id: pinned.id))
        #expect(freshRepo.pinnedAcademicCombos.isEmpty)
        freshRepo.restoreUndoSnapshot(undoSnap)
        #expect(freshRepo.pinnedAcademicCombos.count == 1)

        let presetUndo = try #require(freshRepo.removeCustomAcademicPreset(id: savedPreset.id))
        #expect(freshRepo.customAcademicPresets.isEmpty)
        freshRepo.restoreUndoSnapshot(presetUndo)
        #expect(freshRepo.customAcademicPresets.count == 1)
    }

    @Test("PersistenceService resolves custom macOS data directory via env or Info.plist")
    func testPersistenceDirectoryResolution() {
        #if os(macOS)
        let envResolved = PersistenceService.resolveDefaultBaseDirectory(
            environment: [PersistenceService.dataDirectoryEnvKey: "/tmp/custom-speaking-env"],
            infoDictionary: [PersistenceService.dataDirectoryInfoKey: "/tmp/custom-speaking-plist"]
        )
        #expect(envResolved.path == "/tmp/custom-speaking-env")

        let plistResolved = PersistenceService.resolveDefaultBaseDirectory(
            environment: [:],
            infoDictionary: [PersistenceService.dataDirectoryInfoKey: "/tmp/custom-speaking-plist"]
        )
        #expect(plistResolved.path == "/tmp/custom-speaking-plist")
        #endif

        let fallbackResolved = PersistenceService.resolveDefaultBaseDirectory(
            environment: [:],
            infoDictionary: [:]
        )
        #expect(fallbackResolved.lastPathComponent == "SpeakingData")
    }

    @MainActor
    @Test("TTSService resets speaking state when active utterance finishes and ignores stale callbacks")
    func testTTSServiceUtteranceCompletionState() {
        let tts = TTSService()
        #expect(!tts.isSpeaking)
        #expect(tts.activeUtteranceId == nil)

        tts.speak(text: "Hello world.", utteranceId: "btn-1")
        #expect(tts.isSpeaking)
        #expect(tts.activeUtteranceId == "btn-1")

        // Stale utterance callback should NOT clear the currently active utterance
        let staleUtterance = AVSpeechUtterance(string: "Old")
        tts.handleUtteranceEnded(objectId: ObjectIdentifier(staleUtterance))
        #expect(tts.isSpeaking)
        #expect(tts.activeUtteranceId == "btn-1")

        // Stopping clears speaking state
        tts.stop()
        #expect(!tts.isSpeaking)
        #expect(tts.activeUtteranceId == nil)
    }

    @MainActor
    @Test("Daily 80/20 expansion pack imports cleanly into AppRepository with zero conflicts")
    func testDailyExpansionPackImport() throws {
        let packURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // SpeakingTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // ios
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("packs/daily-80-20-expansion-v1.json")
        let packData = try Data(contentsOf: packURL)

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("speaking-exp-\(UUID().uuidString)", isDirectory: true)
        let suiteName = "speaking-exp-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer {
            try? FileManager.default.removeItem(at: tempDir)
            defaults.removePersistentDomain(forName: suiteName)
        }

        let persistence = PersistenceService(baseDirectory: tempDir, userDefaults: defaults)
        let repo = AppRepository(persistence: persistence, bundle: .speakingResources)
        let imported = try repo.importContentPack(from: packData)

        #expect(imported.packId == "daily-80-20-expansion-v1")
        #expect(repo.dataset.verbs.count == 12)
        #expect(repo.dataset.phrases.count == 195)
        #expect(repo.dataset.lanes.count == 28)
        #expect(repo.dataset.chains.count == 69)
        #expect(repo.dataset.axes.count == 18)

        // Verify 100% (195/195) coverage for Forces & StoryChains across seed + expansion pack!
        #expect(repo.dataset.visuals.verbPhysics.count == 12)
        #expect(repo.dataset.visuals.forceBoards.count == 36)
        let coveredForceIds = Set(repo.dataset.visuals.forceBoards.flatMap { $0.items.map(\.phraseId) })
        let allPhraseIds = Set(repo.dataset.phrases.map(\.id))
        #expect(coveredForceIds == allPhraseIds)
        let coveredChainIds = Set(repo.dataset.chains.flatMap(\.nodeIds))
        #expect(coveredChainIds == allPhraseIds)
    }

    @MainActor
    @Test("VisualAtlasPack loads 6 seed verb physics, 6 scenes, 30 seed force boards, 12 storyboards, search, and drives 3 pure sprints")
    func testVisualAtlasEndToEnd() throws {
        let seed = try DataLoaderService.loadSeedPack(from: .speakingResources)
        let visuals = try #require(seed.visuals)
        #expect(visuals.verbPhysics.count == 6)
        #expect(visuals.scenes.count == 6)
        #expect(visuals.forceBoards.count == 30)
        #expect(visuals.storyboards.count == 12)
        let seedForceIds = Set(visuals.forceBoards.flatMap { $0.items.map(\.phraseId) })
        #expect(seedForceIds.count == 163)

        // Verify every scene and storyboard image asset is bundled and loadable
        for scene in visuals.scenes {
            #expect(VisualAssetLoader.assetExists(named: scene.imageName), "Missing scene asset: \(scene.imageName)")
        }
        for sb in visuals.storyboards {
            #expect(sb.panels.count == 3)
            for panel in sb.panels {
                #expect(VisualAssetLoader.assetExists(named: panel.imageName), "Missing panel asset: \(panel.imageName)")
            }
        }

        let dataset = DataLoaderService.merge(seed: seed, importedPacks: [])
        #expect(dataset.visuals.scenes.count == 6)
        #expect(!dataset.enCueByPhraseId.isEmpty)

        // Verify backward-compatible AppSettings decoding when atlasThinkInEnglish is absent
        let legacyJSON = Data(#"{"ttsRate": 1.0, "preferredVoiceId": null, "themeMode": "dark"}"#.utf8)
        let decodedLegacy = try DataLoaderService.makeJSONDecoder().decode(AppSettings.self, from: legacyJSON)
        #expect(decodedLegacy.atlasThinkInEnglish == true)
        #expect(decodedLegacy.themeMode == .dark)

        // Style 1: Scenes navigation & hotspot stepping
        let store = VisualAtlasStore()
        store.openScene("scene-commute-rush", in: dataset)
        let activeScene = try #require(store.selectedScene(in: dataset))
        #expect(activeScene.id == "scene-commute-rush")
        let firstHotspotId = store.selectedHotspotId
        store.stepHotspot(delta: 1, in: activeScene)
        #expect(store.selectedHotspotId != firstHotspotId)

        // Style 2: Forces verb physics filtering & stepping
        store.togglePhysicsVerb(.make)
        let makeBoards = store.filteredForceBoards(in: dataset)
        #expect(!makeBoards.isEmpty)
        let firstBoard = try #require(makeBoards.first)
        let firstItem = try #require(firstBoard.items.first)
        store.selectForceItem(boardId: firstBoard.id, phraseId: firstItem.phraseId)
        let resolvedForce = try #require(store.resolvedForceSelection(in: dataset))
        #expect(resolvedForce.phrase.id == firstItem.phraseId)
        store.stepForceItem(delta: 1, in: dataset)
        #expect(store.selectedForcePhraseId != firstItem.phraseId)
        store.selectedPhysicsVerb = nil

        // Style 3: Storyboards filtering, panel reveal, and shuffle
        store.storyboardVerbFilter = .get
        #expect(store.filteredStoryboards(in: dataset).count == 2)
        store.storyboardVerbFilter = nil
        #expect(store.filteredStoryboards(in: dataset).count == 12)
        store.togglePanelReveal(0)
        #expect(store.revealedPanelIndices.contains(0))

        // Verify header masteryProgress across all 3 sub-tabs
        let sampleMastered: Set<String> = Set(activeScene.hotspots.prefix(2).map(\.phraseId))
        let scenesProgress = store.masteryProgress(for: .scenes, in: dataset, masteredIds: sampleMastered)
        #expect(scenesProgress.total == 42)
        #expect(scenesProgress.mastered == 2)
        let forcesProgress = store.masteryProgress(for: .forces, in: dataset, masteredIds: sampleMastered)
        #expect(forcesProgress.total == 163)
        #expect(forcesProgress.mastered == 2)
        let storyboardsProgress = store.masteryProgress(for: .storyboards, in: dataset, masteredIds: sampleMastered)
        #expect(storyboardsProgress.total == 36)

        // Verify 80/20 (Tier 1) filtering across Scenes, Forces, Storyboards, masteryProgress, and Sprints
        store.tierFilter = 1
        let t1SceneHotspots = store.visibleHotspots(in: activeScene, dataset: dataset)
        #expect(!t1SceneHotspots.isEmpty)
        #expect(t1SceneHotspots.allSatisfy { dataset.phraseMap[$0.phraseId]?.tier == 1 })
        let t1ForceBoards = store.filteredForceBoards(in: dataset)
        #expect(t1ForceBoards.count < visuals.forceBoards.count)
        #expect(t1ForceBoards.allSatisfy { board in
            board.items.contains { dataset.phraseMap[$0.phraseId]?.tier == 1 }
        })
        let t1Storyboards = store.filteredStoryboards(in: dataset)
        #expect(t1Storyboards.count == 11)
        let t1ForcesProgress = store.masteryProgress(for: .forces, in: dataset, masteredIds: [])
        let expectedSeedTier1Count = dataset.phrases.filter { $0.tier == 1 }.count
        #expect(t1ForcesProgress.total == expectedSeedTier1Count)
        store.startSprint(for: .forces, in: dataset)
        let t1ForceSprint = try #require(store.activeSprint)
        #expect(t1ForceSprint.cards.allSatisfy { dataset.phraseMap[$0.primaryPhraseId]?.tier == 1 })
        store.closeSprint()
        store.tierFilter = nil

        // Verify all 3 style-pure Visual Reflex Sprints generate matching card kinds
        for tab in AtlasSubTab.allCases {
            store.startSprint(for: tab, in: dataset)
            let session = try #require(store.activeSprint)
            #expect(session.subTab == tab)
            #expect(!session.cards.isEmpty)
            store.revealCurrentSprintCard()
            #expect(store.activeSprint?.isRevealed == true)
            store.gradeCurrentSprintCard(gotIt: true)
            #expect(store.activeSprint?.gotItCount == 1)
            store.closeSprint()
        }
    }
}

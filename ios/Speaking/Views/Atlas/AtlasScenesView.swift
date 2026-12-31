import SwiftUI

// MARK: - Visual Style 1: Illustrated Life Scenes with Spatial Hotspots

public struct AtlasScenesView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Bindable public var store: VisualAtlasStore
    public let thinkInEnglish: Bool

    public init(store: VisualAtlasStore, thinkInEnglish: Bool) {
        self.store = store
        self.thinkInEnglish = thinkInEnglish
    }

    public var body: some View {
        let dataset = repository.dataset
        if let activeScene = store.selectedScene(in: dataset) {
            sceneInteractiveStage(scene: activeScene, dataset: dataset)
                .edgeSwipeBack(enabled: true) {
                    withAnimation(AppTheme.Motion.spring) {
                        store.closeScene(tts: tts)
                    }
                }
        } else {
            scenesOverviewGallery(dataset: dataset)
        }
    }

    // MARK: - Bird's-Eye Gallery of Everyday Life Scenes

    private func scenesOverviewGallery(dataset: MergedDataset) -> some View {
        let scenes = store.filteredScenes(in: dataset)

        return GeometryReader { geo in
            let isWide = geo.size.width >= 680
            let columns = isWide
                ? [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
                : [GridItem(.flexible(), spacing: 14)]

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if scenes.isEmpty {
                        EmptyDashedState(
                            icon: "magnifyingglass",
                            title: "No matching scenes",
                            subtitle: "Try clearing the filter or search query to see all illustrated worlds.",
                            ctaTitle: "Reset",
                            onCTA: {
                                store.query = ""
                                store.tierFilter = nil
                            }
                        )
                        .padding(.top, 16)
                    } else {
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(scenes) { scene in
                                sceneGalleryCard(scene: scene, dataset: dataset)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
                .frame(maxWidth: 1020)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func sceneGalleryCard(scene: IllustratedScene, dataset: MergedDataset) -> some View {
        let accent = scene.palette.domainPalette
        let hotspots = store.visibleHotspots(in: scene, dataset: dataset)
        let progress = store.sceneMasteryProgress(for: scene, dataset: dataset, masteredIds: repository.masteredIds)
        let masteredCount = hotspots.filter { repository.isMastered($0.phraseId) }.count
        let uniqueVerbs = Array(NSOrderedSet(array: hotspots.compactMap { dataset.phraseMap[$0.phraseId]?.verb })) as? [VerbID] ?? []

        return Button {
            withAnimation(AppTheme.Motion.spring) {
                store.openScene(scene.id, in: dataset, tts: tts)
            }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                // Full-bleed 16:9 illustrated diorama with subtle hotspot preview dots
                FramedArtworkView(imageName: scene.imageName, accent: accent, aspectRatio: 16 / 9)
                    .overlay {
                        GeometryReader { artGeo in
                            ForEach(hotspots) { hs in
                                let verbPalette = dataset.phraseMap[hs.phraseId].map { repository.palette(for: $0.verb) } ?? accent
                                Circle()
                                    .fill(verbPalette.solid)
                                    .frame(width: 9, height: 9)
                                    .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                                    .shadow(color: .black.opacity(0.32), radius: 3, y: 1)
                                    .position(x: artGeo.size.width * hs.x, y: artGeo.size.height * hs.y)
                            }
                        }
                        .allowsHitTesting(false)
                    }
                    .overlay(alignment: .bottomLeading) {
                        LinearGradient(
                            colors: [.clear, Color.black.opacity(0.68)],
                            startPoint: .center,
                            endPoint: .bottom
                        )
                        .allowsHitTesting(false)
                    }
                    .overlay(alignment: .bottomLeading) {
                        HStack(alignment: .bottom, spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(scene.title)
                                    .font(.system(size: 16, weight: .heavy))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text(thinkInEnglish ? scene.subtitleEn : scene.subtitleVi)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(Color.white.opacity(0.88))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            Text("\(hotspots.count) pins")
                                .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color.black.opacity(0.45)))
                        }
                        .padding(12)
                    }

                // Footer: Verb color dots + Mastery bar
                HStack(spacing: 8) {
                    HStack(spacing: 4) {
                        ForEach(uniqueVerbs) { verb in
                            let p = repository.palette(for: verb)
                            Circle()
                                .fill(p.solid)
                                .frame(width: 8, height: 8)
                        }
                    }

                    FlatProgressBar(value: progress, color: accent.solid, height: 5)

                    Text("\(masteredCount)/\(hotspots.count)")
                        .font(.system(size: 11, weight: .bold).monospacedDigit())
                        .foregroundStyle(AppTheme.textMuted)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(AppTheme.textSubtle)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(AppTheme.cardBg)
            }
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                    .stroke(AppTheme.border, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Interactive Hotspot Scene Stage

    private func sceneInteractiveStage(scene: IllustratedScene, dataset: MergedDataset) -> some View {
        let hotspots = store.visibleHotspots(in: scene, dataset: dataset)
        let selectedHotspot = hotspots.first { $0.id == store.selectedHotspotId } ?? hotspots.first

        return GeometryReader { geo in
            let isWide = geo.size.width >= 900

            VStack(spacing: 0) {
                // Scene Sub-Toolbar
                HStack(spacing: 8) {
                    Button {
                        withAnimation(AppTheme.Motion.spring) {
                            store.closeScene(tts: tts)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 12, weight: .bold))
                            Text("All Scenes")
                                .font(AppTheme.FontStyle.control)
                        }
                        .foregroundStyle(AppTheme.textBody)
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .fill(AppTheme.cardBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .stroke(AppTheme.border, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)

                    Text(scene.title)
                        .font(AppTheme.FontStyle.cardTitle)
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    Spacer()

                    // Recall toggle (hide chunks on pins until tapped)
                    Button {
                        withAnimation(AppTheme.Motion.quick) {
                            store.toggleSceneRecallMode()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: store.isSceneRecallMode ? "eye.slash.fill" : "eye")
                                .font(.system(size: 11, weight: .bold))
                            Text(store.isSceneRecallMode ? "Recall" : "Explore")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundStyle(store.isSceneRecallMode ? DomainPalette.violet.text : AppTheme.textMuted)
                        .padding(.horizontal, 9)
                        .frame(height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .fill(store.isSceneRecallMode ? DomainPalette.violet.softBg : AppTheme.cardBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .stroke(store.isSceneRecallMode ? DomainPalette.violet.border : AppTheme.border, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.startSprint(for: .scenes, in: dataset, sceneIdFilter: scene.id, tts: tts)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "scope")
                                .font(.system(size: 11, weight: .bold))
                            Text("Quiz Scene")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundStyle(AppTheme.accent)
                        .padding(.horizontal, 9)
                        .frame(height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .fill(AppTheme.selectedBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .stroke(AppTheme.selectedBorder.opacity(0.6), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                if hotspots.isEmpty {
                    ScrollView {
                        VStack(spacing: 14) {
                            interactiveHotspotCanvas(scene: scene, dataset: dataset)
                            EmptyDashedState(
                                icon: "line.3.horizontal.decrease.circle",
                                title: "No 80/20 pins in this scene",
                                subtitle: "All chunks in this scene are Tier 2. Switch to All Chunks to explore them.",
                                ctaTitle: "Show All Chunks",
                                onCTA: {
                                    withAnimation(AppTheme.Motion.quick) {
                                        store.tierFilter = nil
                                    }
                                }
                            )
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 28)
                    }
                } else if isWide {
                    HStack(alignment: .top, spacing: 16) {
                        ScrollView {
                            VStack(spacing: 12) {
                                interactiveHotspotCanvas(scene: scene, dataset: dataset)
                                pinSelectorStrip(scene: scene, dataset: dataset)
                            }
                            .padding(.leading, 16)
                            .padding(.bottom, 24)
                        }
                        .frame(maxWidth: .infinity)

                        if let hs = selectedHotspot, let phrase = dataset.phraseMap[hs.phraseId] {
                            ScrollView {
                                hotspotSpotlightCard(scene: scene, hotspot: hs, phrase: phrase, dataset: dataset)
                                    .padding(.trailing, 16)
                                    .padding(.bottom, 24)
                            }
                            .frame(width: 390)
                        }
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 12) {
                            interactiveHotspotCanvas(scene: scene, dataset: dataset)
                            pinSelectorStrip(scene: scene, dataset: dataset)
                            if let hs = selectedHotspot, let phrase = dataset.phraseMap[hs.phraseId] {
                                hotspotSpotlightCard(scene: scene, hotspot: hs, phrase: phrase, dataset: dataset)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 28)
                    }
                }
            }
        }
    }

    private func interactiveHotspotCanvas(scene: IllustratedScene, dataset: MergedDataset) -> some View {
        let accent = scene.palette.domainPalette
        let hotspots = store.visibleHotspots(in: scene, dataset: dataset)

        return FramedArtworkView(imageName: scene.imageName, accent: accent, aspectRatio: 16 / 9)
            .overlay {
                GeometryReader { artGeo in
                    ForEach(Array(hotspots.enumerated()), id: \.element.id) { index, hs in
                        let phrase = dataset.phraseMap[hs.phraseId]
                        let palette = phrase.map { repository.palette(for: $0.verb) } ?? accent
                        let isSelected = (store.selectedHotspotId ?? hotspots.first?.id) == hs.id
                            || (!hotspots.contains(where: { $0.id == store.selectedHotspotId }) && index == 0)
                        let isMastered = repository.isMastered(hs.phraseId)
                        let showPhrasePill = isSelected && (!store.isSceneRecallMode || store.isSceneHotspotRevealed)

                        HotspotPinView(
                            number: index + 1,
                            palette: palette,
                            isSelected: isSelected,
                            isMastered: isMastered,
                            pillLabel: isSelected
                                ? (showPhrasePill ? (phrase?.phrase ?? "") : "\(phrase?.verb.rawValue ?? "?") · Tap to reveal")
                                : nil,
                            preferPillBelow: hs.y < 0.24,
                            pillHorizontalAlignment: hs.x < 0.26 ? .leading : (hs.x > 0.74 ? .trailing : .center),
                            maxPillWidth: min(artGeo.size.width * 0.62, 200),
                            animatePulse: !reduceMotion
                        ) {
                            withAnimation(AppTheme.Motion.spring) {
                                if isSelected && store.isSceneRecallMode && !store.isSceneHotspotRevealed {
                                    store.isSceneHotspotRevealed = true
                                } else {
                                    store.selectHotspot(hs.id, tts: tts)
                                }
                            }
                        }
                        .position(
                            x: artGeo.size.width * hs.x,
                            y: artGeo.size.height * hs.y
                        )
                        .zIndex(isSelected ? 10 : 1)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                    .stroke(AppTheme.border, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.08), radius: 10, y: 3)
    }

    private func pinSelectorStrip(scene: IllustratedScene, dataset: MergedDataset) -> some View {
        let hotspots = store.visibleHotspots(in: scene, dataset: dataset)
        let activeId = hotspots.contains(where: { $0.id == store.selectedHotspotId })
            ? store.selectedHotspotId
            : hotspots.first?.id

        return HStack(spacing: 8) {
            IconActionButton(systemName: "chevron.left", label: "Previous pin", size: 32) {
                withAnimation(AppTheme.Motion.spring) {
                    store.stepHotspot(delta: -1, in: scene, dataset: dataset, tts: tts)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(hotspots.enumerated()), id: \.element.id) { idx, hs in
                        let phrase = dataset.phraseMap[hs.phraseId]
                        let palette = phrase.map { repository.palette(for: $0.verb) } ?? .blue
                        let isSelected = activeId == hs.id
                        let isMastered = repository.isMastered(hs.phraseId)

                        Button {
                            withAnimation(AppTheme.Motion.spring) {
                                store.selectHotspot(hs.id, tts: tts)
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Text("\(idx + 1)")
                                    .font(.system(size: 11, weight: .heavy).monospacedDigit())
                                    .foregroundStyle(.white)
                                    .frame(width: 20, height: 20)
                                    .background(Circle().fill(palette.solid))

                                if let verb = phrase?.verb {
                                    Text(verb.rawValue)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(isSelected ? palette.text : AppTheme.textMuted)
                                }

                                if isMastered {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(AppTheme.success)
                                }
                            }
                            .padding(.horizontal, 8)
                            .frame(height: 30)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .fill(isSelected ? palette.softBg : AppTheme.cardBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .stroke(isSelected ? palette.solid : AppTheme.border, lineWidth: isSelected ? 1.5 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            IconActionButton(systemName: "chevron.right", label: "Next pin", size: 32) {
                withAnimation(AppTheme.Motion.spring) {
                    store.stepHotspot(delta: 1, in: scene, dataset: dataset, tts: tts)
                }
            }
        }
    }

    private func hotspotSpotlightCard(
        scene: IllustratedScene,
        hotspot: SceneHotspot,
        phrase: PhraseItem,
        dataset: MergedDataset
    ) -> some View {
        let palette = repository.palette(for: phrase.verb)
        let targetPhrase = dataset.phraseMap[phrase.example.targetId]
        let isMastered = repository.isMastered(phrase.id)
        let isHidden = store.isSceneRecallMode && !store.isSceneHotspotRevealed
        let utteranceId = "atlas-scene-\(phrase.id)"
        let speaking = tts.isSpeaking && tts.activeUtteranceId == utteranceId

        return VStack(alignment: .leading, spacing: 12) {
            // Visual Mental Cue (English-first)
            HStack(alignment: .top, spacing: 10) {
                VerbPillBadge(verb: phrase.verb, palette: palette)
                VStack(alignment: .leading, spacing: 2) {
                    Text("VISUAL CUE")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(palette.text)
                    Text(hotspot.enCue)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                IconActionButton(
                    systemName: isMastered ? "checkmark.circle.fill" : "checkmark.circle",
                    label: isMastered ? "Unmark mastered" : "Mark mastered",
                    isActive: isMastered,
                    size: 32
                ) {
                    repository.toggleMastered(phrase.id)
                }
            }

            if isHidden {
                Button {
                    withAnimation(AppTheme.Motion.flip) {
                        store.isSceneHotspotRevealed = true
                    }
                    tts.speak(
                        text: phrase.example.fullSentenceEn,
                        rateMultiplier: repository.settings.ttsRate,
                        preferredVoiceId: repository.settings.preferredVoiceId,
                        utteranceId: utteranceId
                    )
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 13, weight: .bold))
                        Text("Say it aloud, then tap to reveal")
                            .font(AppTheme.FontStyle.control)
                    }
                    .foregroundStyle(palette.text)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                            .fill(palette.softBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                            .stroke(palette.border, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    )
                }
                .buttonStyle(.plain)
            } else {
                // Chunk Hero Box
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(phrase.phrase)
                            .font(.system(size: 19, weight: .heavy))
                            .foregroundStyle(AppTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        IconActionButton(
                            systemName: speaking ? "stop.fill" : "speaker.wave.2.fill",
                            label: speaking ? "Stop audio" : "Listen",
                            isActive: speaking,
                            size: 32
                        ) {
                            tts.speak(
                                text: phrase.example.fullSentenceEn,
                                rateMultiplier: repository.settings.ttsRate,
                                preferredVoiceId: repository.settings.preferredVoiceId,
                                utteranceId: utteranceId
                            )
                        }
                    }

                    if !thinkInEnglish || store.peekSceneVietnamese {
                        Text("\(phrase.nuanceTag) — \(phrase.meaning)")
                            .font(AppTheme.FontStyle.caption)
                            .foregroundStyle(AppTheme.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                        .fill(palette.softBg.opacity(0.65))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )

                // Spoken Cross-Verb Example
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Text("IN ACTION")
                            .font(AppTheme.FontStyle.microHeader)
                            .foregroundStyle(AppTheme.textMuted)
                        LogicChipBadge(logic: phrase.example.logicType)
                        Spacer()
                        if thinkInEnglish {
                            Button {
                                withAnimation(AppTheme.Motion.quick) {
                                    store.peekSceneVietnamese.toggle()
                                }
                            } label: {
                                Text(store.peekSceneVietnamese ? "Hide Vi" : "Vi")
                                    .font(.system(size: 11, weight: .semibold))
                            }
                            .buttonStyle(SubtlePressPillButtonStyle())
                        }
                    }

                    Text(
                        StudioEngine.buildAttributedSentence(
                            fullSentence: phrase.example.fullSentenceEn,
                            spans: [phrase.example.clause1En, phrase.example.clause2En],
                            verbs: [phrase.verb, targetPhrase?.verb ?? .get],
                            isHideMode: false,
                            revealedIndices: [0, 1],
                            paletteResolver: repository.palette(for:)
                        )
                    )
                    .font(.system(size: 14.5, weight: .regular))
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)

                    if !thinkInEnglish || store.peekSceneVietnamese {
                        Text(phrase.example.fullSentenceVi)
                            .font(AppTheme.FontStyle.caption)
                            .foregroundStyle(AppTheme.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                        .fill(AppTheme.nestedBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                        .stroke(AppTheme.border, lineWidth: 1)
                )
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .fill(AppTheme.cardBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .stroke(palette.border.opacity(0.85), lineWidth: 1)
        )
    }
}

// MARK: - Reusable Scene Artwork, Rigid Aspect-Framed Container & Pulsing Hotspot Pin

public struct FramedArtworkView: View {
    public let imageName: String
    public let accent: DomainPalette
    public let aspectRatio: CGFloat
    public var alignment: Alignment = .center

    public init(
        imageName: String,
        accent: DomainPalette,
        aspectRatio: CGFloat,
        alignment: Alignment = .center
    ) {
        self.imageName = imageName
        self.accent = accent
        self.aspectRatio = aspectRatio
        self.alignment = alignment
    }

    public var body: some View {
        Color.clear
            .aspectRatio(aspectRatio, contentMode: .fit)
            .overlay(alignment: alignment) {
                SceneArtworkView(imageName: imageName, accent: accent)
            }
            .clipped()
    }
}

public struct SceneArtworkView: View {
    public let imageName: String
    public let accent: DomainPalette

    public init(imageName: String, accent: DomainPalette) {
        self.imageName = imageName
        self.accent = accent
    }

    public var body: some View {
        if let image = VisualAssetLoader.image(named: imageName) {
            image
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                accent.softBg
                VStack(spacing: 6) {
                    Image(systemName: "photo.artframe")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(accent.solid)
                    Text(imageName)
                        .font(AppTheme.FontStyle.micro)
                        .foregroundStyle(accent.text)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

public struct HotspotPinView: View {
    public let number: Int
    public let palette: DomainPalette
    public let isSelected: Bool
    public let isMastered: Bool
    public let pillLabel: String?
    public let preferPillBelow: Bool
    public var pillHorizontalAlignment: HorizontalAlignment = .center
    public var maxPillWidth: CGFloat = 190
    public let animatePulse: Bool
    public let onTap: () -> Void

    @State private var pulseExpanded: Bool = false

    private var overlayAlignment: Alignment {
        switch pillHorizontalAlignment {
        case .leading: return preferPillBelow ? .bottomLeading : .topLeading
        case .trailing: return preferPillBelow ? .bottomTrailing : .topTrailing
        default: return preferPillBelow ? .bottom : .top
        }
    }

    public var body: some View {
        ZStack {
            // Soft breathing radar halo
            Circle()
                .fill(palette.solid.opacity(isSelected ? 0.34 : 0.22))
                .frame(width: isSelected ? 40 : 28, height: isSelected ? 40 : 28)
                .scaleEffect(animatePulse ? (pulseExpanded ? 1.24 : 0.90) : 1.0)
                .opacity(animatePulse ? (pulseExpanded ? 0.35 : 0.85) : 0.65)
                .animation(
                    animatePulse
                        ? .easeInOut(duration: 1.5).repeatForever(autoreverses: true)
                        : nil,
                    value: pulseExpanded
                )

            Button(action: onTap) {
                ZStack {
                    Circle()
                        .fill(palette.solid)
                        .frame(width: isSelected ? 28 : 22, height: isSelected ? 28 : 22)
                        .overlay(
                            Circle()
                                .stroke(Color.white, lineWidth: isSelected ? 2.5 : 2)
                        )
                        .shadow(color: .black.opacity(0.32), radius: isSelected ? 6 : 3, y: 2)

                    if isMastered && !isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(.white)
                    } else {
                        Text("\(number)")
                            .font(.system(size: isSelected ? 12 : 10, weight: .heavy).monospacedDigit())
                            .foregroundStyle(.white)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hotspot \(number)")
        }
        .frame(width: 40, height: 40)
        .overlay(alignment: overlayAlignment) {
            if let pillLabel, !pillLabel.isEmpty {
                ZStack(alignment: overlayAlignment) {
                    Text(pillLabel)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(Color.hex(0x0F172A, alpha: 0.92))
                        )
                        .overlay(
                            Capsule()
                                .stroke(palette.solid, lineWidth: 1.2)
                        )
                        .shadow(color: .black.opacity(0.28), radius: 5, y: 2)
                }
                .frame(width: maxPillWidth, alignment: overlayAlignment)
                .offset(y: preferPillBelow ? 24 : -24)
                .allowsHitTesting(false)
            }
        }
        .onAppear {
            if animatePulse {
                pulseExpanded = true
            }
        }
    }
}

import SwiftUI

private struct SprintHeaderHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}

private struct SprintContentHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}

// MARK: - Distraction-Free Pure Visual Reflex Sprint Modal (Adapts Purely to Scenes / Forces / Storyboards)

public struct VisualReflexSprintModal: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Bindable public var store: VisualAtlasStore
    public let thinkInEnglish: Bool
    public var onIdealHeightChange: ((CGFloat) -> Void)?

    @State private var headerHeight: CGFloat = 76
    @State private var contentHeight: CGFloat = 400

    public init(
        store: VisualAtlasStore,
        thinkInEnglish: Bool,
        onIdealHeightChange: ((CGFloat) -> Void)? = nil
    ) {
        self.store = store
        self.thinkInEnglish = thinkInEnglish
        self.onIdealHeightChange = onIdealHeightChange
    }

    public var body: some View {
        let dataset = repository.dataset

        VStack(spacing: 0) {
            if let session = store.activeSprint {
                sprintHeader(session: session)

                if session.isComplete {
                    completionStage(session: session, dataset: dataset)
                        .onAppear {
                            onIdealHeightChange?(420)
                        }
                } else if let card = session.currentCard {
                    GeometryReader { modalGeo in
                        let isCompact = modalGeo.size.width < 460
                        ScrollView {
                            VStack(spacing: isCompact ? 12 : 16) {
                                cardVisualStage(
                                    card: card,
                                    session: session,
                                    dataset: dataset,
                                    isCompact: isCompact
                                )
                                actionControls(card: card, session: session, dataset: dataset)
                            }
                            .padding(isCompact ? 12 : 16)
                            .frame(maxWidth: 660)
                            .frame(maxWidth: .infinity)
                            .background(
                                GeometryReader { contentGeo in
                                    Color.clear.preference(key: SprintContentHeightKey.self, value: contentGeo.size.height)
                                }
                            )
                        }
                    }
                }
            }
        }
        .background(AppTheme.pageBg)
        .onPreferenceChange(SprintHeaderHeightKey.self) { newHeight in
            guard newHeight > 0 else { return }
            headerHeight = newHeight
            onIdealHeightChange?(headerHeight + contentHeight + 1)
        }
        .onPreferenceChange(SprintContentHeightKey.self) { newHeight in
            guard newHeight > 0 else { return }
            contentHeight = newHeight
            onIdealHeightChange?(headerHeight + contentHeight + 1)
        }
        .edgeSwipeBack(enabled: true) {
            store.closeSprint(tts: tts)
        }
        .onDisappear {
            tts.stop()
        }
    }

    // MARK: - Header & Progress Bar

    private func sprintHeader(session: VisualSprintSession) -> some View {
        FrostedHeaderBar {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    IconActionButton(systemName: "xmark", label: "Close", size: 32) {
                        store.closeSprint(tts: tts)
                    }

                    VStack(alignment: .leading, spacing: 1) {
                        Text(session.subTab.sprintTitle)
                            .font(AppTheme.FontStyle.cardTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text(thinkInEnglish ? "Think in English — visual straight to speech" : "Nhìn hình bật miệng tiếng Anh trực tiếp")
                            .font(AppTheme.FontStyle.micro)
                            .foregroundStyle(AppTheme.textMuted)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if !session.isComplete {
                        Text("\(session.currentIndex + 1) / \(session.cards.count)")
                            .font(.system(size: 12, weight: .bold).monospacedDigit())
                            .foregroundStyle(AppTheme.textBody)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(AppTheme.subtleBg))
                    }
                }

                FlatProgressBar(value: session.progress, color: AppTheme.accent, height: 5)
            }
        }
        .background(
            GeometryReader { geo in
                Color.clear.preference(key: SprintHeaderHeightKey.self, value: geo.size.height)
            }
        )
    }

    // MARK: - Style-Pure Visual Stage

    @ViewBuilder
    private func cardVisualStage(
        card: VisualSprintCard,
        session: VisualSprintSession,
        dataset: MergedDataset,
        isCompact: Bool
    ) -> some View {
        let palette = repository.palette(for: card.verb)
        let phrase = dataset.phraseMap[card.primaryPhraseId]
        let cardPadding: CGFloat = isCompact ? 12 : 16

        switch card.kind {
        case .sceneHotspot(let scene, let hotspot):
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(scene.title.uppercased())
                        .font(AppTheme.FontStyle.microHeader)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                    Spacer()
                    VerbPillBadge(verb: card.verb, palette: palette, compact: isCompact)
                }

                // Pure 16:9 Scene Canvas with ONLY the single target glowing pin aligned 1:1 via .overlay
                FramedArtworkView(
                    imageName: scene.imageName,
                    accent: scene.palette.domainPalette,
                    aspectRatio: 16 / 9
                )
                .overlay {
                    GeometryReader { artGeo in
                        HotspotPinView(
                            number: 1,
                            palette: palette,
                            isSelected: true,
                            isMastered: session.isRevealed,
                            pillLabel: session.isRevealed ? nil : "?",
                            preferPillBelow: hotspot.y < 0.24,
                            pillHorizontalAlignment: hotspot.x < 0.26 ? .leading : (hotspot.x > 0.74 ? .trailing : .center),
                            maxPillWidth: min(artGeo.size.width * 0.55, 160),
                            animatePulse: !reduceMotion,
                            onTap: {
                                if !session.isRevealed {
                                    revealAndSpeak(card: card, dataset: dataset)
                                }
                            }
                        )
                        .position(x: artGeo.size.width * hotspot.x, y: artGeo.size.height * hotspot.y)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                        .stroke(palette.border, lineWidth: 1.5)
                )

                Text(hotspot.enCue)
                    .font(.system(size: isCompact ? 13.5 : 14.5, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)

                if session.isRevealed, let phrase {
                    revealedPhraseAnswerBox(phrase: phrase, palette: palette, dataset: dataset)
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                }
            }
            .padding(cardPadding)
            .background(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous).fill(AppTheme.cardBg))
            .overlay(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous).stroke(AppTheme.border, lineWidth: 1))

        case .forceDiagram(let boardTitle, let item):
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(boardTitle.uppercased())
                        .font(AppTheme.FontStyle.microHeader)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                    Spacer()
                    VerbPillBadge(verb: card.verb, palette: palette, compact: isCompact)
                }

                // Pure Animated Vector Force Diagram Stage
                ForceDiagramCanvasView(
                    kind: item.diagramKind,
                    palette: palette,
                    animated: true
                )
                .frame(height: isCompact ? 156 : 190)
                .background(palette.softBg.opacity(0.75))
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                        .stroke(palette.solid.opacity(0.7), lineWidth: 1.5)
                )

                Text(item.enCue)
                    .font(.system(size: isCompact ? 14 : 15, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                if session.isRevealed, let phrase {
                    revealedPhraseAnswerBox(
                        phrase: phrase,
                        palette: palette,
                        dataset: dataset,
                        extraNote: item.microContrastEn
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                }
            }
            .padding(cardPadding)
            .background(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous).fill(AppTheme.cardBg))
            .overlay(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous).stroke(AppTheme.border, lineWidth: 1))

        case .storyboard(let storyboard, let chain):
            let nodes = chain.nodeIds.compactMap { dataset.phraseMap[$0] }
            let panels = storyboard.panels.sorted { $0.index < $1.index }
            let panelAspect = AtlasStoryboardsView.resolvedPanelAspect(for: panels)

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(storyboard.moodTagEn.uppercased())
                        .font(AppTheme.FontStyle.microHeader)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                    Spacer()
                    HStack(spacing: 4) {
                        ForEach(nodes) { n in
                            VerbPillBadge(verb: n.verb, palette: repository.palette(for: n.verb), compact: true)
                        }
                    }
                }

                // 3 Silent Comic Panels Side-by-Side (Rigid Equal-Height Framing)
                HStack(alignment: .top, spacing: isCompact ? 6 : 8) {
                    ForEach(Array(panels.enumerated()), id: \.element.id) { idx, panel in
                        let verbPalette = idx < nodes.count ? repository.palette(for: nodes[idx].verb) : palette
                        VStack(spacing: 4) {
                            ZStack(alignment: .topLeading) {
                                FramedArtworkView(
                                    imageName: panel.imageName,
                                    accent: verbPalette,
                                    aspectRatio: panelAspect
                                )

                                Text("\(idx + 1)")
                                    .font(.system(size: isCompact ? 9.5 : 10.5, weight: .heavy).monospacedDigit())
                                    .foregroundStyle(.white)
                                    .frame(width: isCompact ? 18 : 20, height: isCompact ? 18 : 20)
                                    .background(Circle().fill(verbPalette.solid))
                                    .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                                    .padding(isCompact ? 4 : 6)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .stroke(verbPalette.border, lineWidth: 1.2)
                            )

                            if session.isRevealed && idx < nodes.count {
                                Text(nodes[idx].phrase)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(verbPalette.text)
                                    .lineLimit(1)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }

                if !session.isRevealed {
                    Text("Narrate all 3 beats aloud in English!")
                        .font(.system(size: isCompact ? 13 : 14, weight: .semibold))
                        .foregroundStyle(AppTheme.textMuted)
                        .frame(maxWidth: .infinity, alignment: .center)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(
                            StudioEngine.buildAttributedSentence(
                                fullSentence: chain.fullEn,
                                spans: chain.spans,
                                verbs: nodes.map(\.verb),
                                isHideMode: false,
                                revealedIndices: [0, 1, 2],
                                paletteResolver: repository.palette(for:)
                            )
                        )
                        .font(.system(size: isCompact ? 14 : 15.5, weight: .medium))
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)

                        if !thinkInEnglish {
                            Text(chain.fullVi)
                                .font(AppTheme.FontStyle.caption)
                                .foregroundStyle(AppTheme.textMuted)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: AppTheme.Radius.md).fill(AppTheme.nestedBg))
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                }
            }
            .padding(cardPadding)
            .background(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous).fill(AppTheme.cardBg))
            .overlay(RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous).stroke(AppTheme.border, lineWidth: 1))
        }
    }

    private func revealedPhraseAnswerBox(
        phrase: PhraseItem,
        palette: DomainPalette,
        dataset: MergedDataset,
        extraNote: String? = nil
    ) -> some View {
        let targetVerb = dataset.phraseMap[phrase.example.targetId]?.verb ?? .get
        return VStack(alignment: .leading, spacing: 8) {
            Text(phrase.phrase)
                .font(.system(size: 20, weight: .heavy))
                .foregroundStyle(palette.text)

            if let extraNote {
                Text(extraNote)
                    .font(AppTheme.FontStyle.caption)
                    .foregroundStyle(AppTheme.textBody)
            }

            Text(
                StudioEngine.buildAttributedSentence(
                    fullSentence: phrase.example.fullSentenceEn,
                    spans: [phrase.example.clause1En, phrase.example.clause2En],
                    verbs: [phrase.verb, targetVerb],
                    isHideMode: false,
                    revealedIndices: [0, 1],
                    paletteResolver: repository.palette(for:)
                )
            )
            .font(.system(size: 14.5))
            .lineSpacing(5)
            .fixedSize(horizontal: false, vertical: true)

            if !thinkInEnglish {
                Text(phrase.example.fullSentenceVi)
                    .font(AppTheme.FontStyle.caption)
                    .foregroundStyle(AppTheme.textMuted)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: AppTheme.Radius.md).fill(palette.softBg.opacity(0.65)))
        .overlay(RoundedRectangle(cornerRadius: AppTheme.Radius.md).stroke(palette.border, lineWidth: 1))
    }

    // MARK: - Bottom Action Controls

    @ViewBuilder
    private func actionControls(
        card: VisualSprintCard,
        session: VisualSprintSession,
        dataset: MergedDataset
    ) -> some View {
        if !session.isRevealed {
            PrimaryCTAButton(
                title: "Reveal & Listen",
                icon: "speaker.wave.2.fill"
            ) {
                revealAndSpeak(card: card, dataset: dataset)
            }
        } else {
            HStack(spacing: 10) {
                IconActionButton(
                    systemName: tts.isSpeaking ? "stop.fill" : "speaker.wave.2.fill",
                    label: "Replay audio",
                    isActive: tts.isSpeaking,
                    size: 40
                ) {
                    speakCard(card: card, dataset: dataset)
                }

                Button {
                    withAnimation(AppTheme.Motion.spring) {
                        store.gradeCurrentSprintCard(gotIt: false, tts: tts)
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 12, weight: .bold))
                        Text("Practice Again")
                            .font(.system(size: 12.5, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundStyle(DomainPalette.amber.text)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(RoundedRectangle(cornerRadius: AppTheme.Radius.sm).fill(DomainPalette.amber.softBg))
                    .overlay(RoundedRectangle(cornerRadius: AppTheme.Radius.sm).stroke(DomainPalette.amber.border, lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation(AppTheme.Motion.spring) {
                        store.gradeCurrentSprintCard(gotIt: true, tts: tts)
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .heavy))
                        Text("Got It!")
                            .font(.system(size: 12.5, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(RoundedRectangle(cornerRadius: AppTheme.Radius.sm).fill(AppTheme.success))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Sprint Completion Summary

    private func completionStage(session: VisualSprintSession, dataset: MergedDataset) -> some View {
        VStack(spacing: 18) {
            Spacer()

            CircularScoreGauge(
                percent: session.scorePercent,
                size: 112,
                lineWidth: 9,
                subtitle: "Reflex"
            )

            VStack(spacing: 4) {
                Text("\(session.subTab.sprintTitle) Complete!")
                    .font(AppTheme.FontStyle.hero)
                    .foregroundStyle(AppTheme.textPrimary)
                Text("\(session.gotItCount) instant · \(session.retryCount) to practice again")
                    .font(AppTheme.FontStyle.body)
                    .foregroundStyle(AppTheme.textMuted)
            }

            HStack(spacing: 10) {
                OutlineButton(title: "Done", fullWidth: true) {
                    store.closeSprint(tts: tts)
                }
                PrimaryCTAButton(title: "Sprint Again", icon: "bolt.fill") {
                    store.startSprint(for: session.subTab, in: dataset, tts: tts)
                }
            }
            .frame(maxWidth: 360)

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Helpers

    private func revealAndSpeak(card: VisualSprintCard, dataset: MergedDataset) {
        withAnimation(AppTheme.Motion.flip) {
            store.revealCurrentSprintCard()
        }
        speakCard(card: card, dataset: dataset)
    }

    private func speakCard(card: VisualSprintCard, dataset: MergedDataset) {
        let text: String
        switch card.kind {
        case .sceneHotspot, .forceDiagram:
            text = dataset.phraseMap[card.primaryPhraseId]?.example.fullSentenceEn ?? ""
        case .storyboard(_, let chain):
            text = chain.fullEn
        }
        guard !text.isEmpty else { return }
        tts.speak(
            text: text,
            rateMultiplier: repository.settings.ttsRate,
            preferredVoiceId: repository.settings.preferredVoiceId,
            utteranceId: "sprint-\(card.id)"
        )
    }
}

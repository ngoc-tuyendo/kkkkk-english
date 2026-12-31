import SwiftUI

// MARK: - Visual Style 2: Animated Geometric Force Diagrams (Core Verb Physics + 12 Force Boards)

public struct AtlasForcesView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts

    @Bindable public var store: VisualAtlasStore
    public let thinkInEnglish: Bool
    @State private var inspectorIdealHeight: CGFloat = 490

    public init(store: VisualAtlasStore, thinkInEnglish: Bool) {
        self.store = store
        self.thinkInEnglish = thinkInEnglish
    }

    public var body: some View {
        let dataset = repository.dataset
        let boards = store.filteredForceBoards(in: dataset)

        GeometryReader { geo in
            let isWide = geo.size.width >= 860

            HStack(spacing: 0) {
                forcesMainScroll(boards: boards, dataset: dataset, width: geo.size.width)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if isWide, let resolved = store.resolvedForceSelection(in: dataset) {
                    Rectangle()
                        .fill(AppTheme.border)
                        .frame(width: 1)

                    ForceDiagramInspectorView(
                        resolved: resolved,
                        dataset: dataset,
                        thinkInEnglish: thinkInEnglish,
                        peekVi: $store.peekForceVietnamese,
                        onStep: { delta in
                            withAnimation(AppTheme.Motion.spring) {
                                store.stepForceItem(delta: delta, in: dataset, tts: tts)
                            }
                        },
                        onClose: {
                            withAnimation(AppTheme.Motion.spring) {
                                store.closeForceInspector(tts: tts)
                            }
                        }
                    )
                    .frame(width: 420)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .sheet(
                isPresented: Binding<Bool>(
                    get: { geo.size.width < 860 && store.resolvedForceSelection(in: dataset) != nil },
                    set: { if !$0 { store.closeForceInspector(tts: tts) } }
                )
            ) {
                if let resolved = store.resolvedForceSelection(in: dataset) {
                    let maxSheetHeight = min(max(480, geo.size.height + 44), 680)
                    let fittedHeight = min(max(inspectorIdealHeight, 360), maxSheetHeight)

                    ForceDiagramInspectorView(
                        resolved: resolved,
                        dataset: dataset,
                        thinkInEnglish: thinkInEnglish,
                        peekVi: $store.peekForceVietnamese,
                        onStep: { delta in
                            withAnimation(AppTheme.Motion.quick) {
                                store.stepForceItem(delta: delta, in: dataset, tts: tts)
                            }
                        },
                        onClose: {
                            store.closeForceInspector(tts: tts)
                        },
                        onIdealHeightChange: { measured in
                            if abs(inspectorIdealHeight - measured) > 2 {
                                withAnimation(AppTheme.Motion.quick) {
                                    inspectorIdealHeight = measured
                                }
                            }
                        }
                    )
                    .environment(repository)
                    .environment(tts)
                    #if os(macOS)
                    .responsiveInspectorSheet(
                        width: min(max(geo.size.width - 32, 340), 480),
                        height: fittedHeight
                    )
                    #else
                    .responsiveInspectorSheet(
                        width: geo.size.width,
                        height: fittedHeight
                    )
                    #endif
                }
            }
        }
    }

    // MARK: - Main Scroll Content (6 Verb Physics + 12 Visual Force Boards)

    private func forcesMainScroll(boards: [ForceDiagramBoard], dataset: MergedDataset, width: CGFloat) -> some View {
        let physics = dataset.visuals.verbPhysics
        let useHorizontalPhysicsStrip = physics.count > 6 && width < 720
        let physicsCols = width >= 900
            ? [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
            : (width >= 680
                ? [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
                : [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)])

        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Section 1: Core Verb Physics Deck (6 Core or 12 Extended Verbs)
                VStack(alignment: .leading, spacing: 10) {
                    if useHorizontalPhysicsStrip {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(physics) { card in
                                    verbPhysicsTile(card: card)
                                        .frame(width: 144)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    } else {
                        LazyVGrid(columns: physicsCols, spacing: 10) {
                            ForEach(physics) { card in
                                verbPhysicsTile(card: card)
                            }
                        }
                    }

                    if let activeVerb = store.selectedPhysicsVerb,
                       let activeCard = physics.first(where: { $0.verb == activeVerb }) {
                        activeVerbMentalRuleBanner(card: activeCard, totalVerbs: physics.count)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }

                // Section 2: Visual Force Boards (Always Open for Bird's-Eye Scanning)
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("FORCE DIAGRAM BOARDS")
                            .font(AppTheme.FontStyle.microHeader)
                            .foregroundStyle(AppTheme.textMuted)
                        Text("\(boards.count) tracks")
                            .font(.system(size: 11, weight: .bold).monospacedDigit())
                            .foregroundStyle(AppTheme.textSubtle)
                        Spacer()
                        Text("Tap any diagram to animate")
                            .font(AppTheme.FontStyle.micro)
                            .foregroundStyle(AppTheme.textSubtle)
                    }

                    if boards.isEmpty {
                        EmptyDashedState(
                            icon: "magnifyingglass",
                            title: "No matching force diagrams",
                            subtitle: "Try clearing the active filter or search term.",
                            ctaTitle: "Reset",
                            onCTA: {
                                store.selectedPhysicsVerb = nil
                                store.tierFilter = nil
                                store.query = ""
                            }
                        )
                    } else {
                        ForEach(boards) { board in
                            forceBoardSection(board: board, dataset: dataset)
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

    private func verbPhysicsTile(card: VerbPhysicsCard) -> some View {
        let palette = repository.palette(for: card.verb)
        let isSelected = store.selectedPhysicsVerb == card.verb
        let isDimmed = store.selectedPhysicsVerb != nil && !isSelected

        return Button {
            withAnimation(AppTheme.Motion.spring) {
                store.togglePhysicsVerb(card.verb)
            }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                VerbPhysicsCanvasView(
                    motionKind: card.motionKind,
                    palette: palette,
                    animated: true
                )
                .frame(height: 68)
                .background(palette.softBg.opacity(0.65))

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        VerbPillBadge(verb: card.verb, palette: palette, compact: true)
                        Spacer()
                        if isSelected {
                            Image(systemName: "line.3.horizontal.decrease.circle.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(palette.solid)
                        }
                    }

                    Text(card.archetypeEn)
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    if !thinkInEnglish {
                        Text(card.archetypeVi)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(AppTheme.textMuted)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(AppTheme.cardBg)
            }
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .stroke(isSelected ? palette.solid : palette.border.opacity(0.85), lineWidth: isSelected ? 2 : 1)
            )
            .shadow(color: isSelected ? palette.solid.opacity(0.20) : .black.opacity(0.03), radius: 7, y: 2)
            .opacity(isDimmed ? 0.50 : 1.0)
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func activeVerbMentalRuleBanner(card: VerbPhysicsCard, totalVerbs: Int) -> some View {
        let palette = repository.palette(for: card.verb)

        return HStack(alignment: .top, spacing: 12) {
            VerbPillBadge(verb: card.verb, palette: palette)
            VStack(alignment: .leading, spacing: 4) {
                Text(card.mentalRuleEn)
                    .font(AppTheme.FontStyle.bodyMedium)
                    .foregroundStyle(AppTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if !thinkInEnglish {
                    Text(card.mentalRuleVi)
                        .font(AppTheme.FontStyle.caption)
                        .foregroundStyle(AppTheme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                withAnimation(AppTheme.Motion.quick) {
                    store.selectedPhysicsVerb = nil
                }
            } label: {
                Text("All \(totalVerbs)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(palette.text)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(AppTheme.cardBg.opacity(0.85)))
                    .overlay(Capsule().stroke(palette.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .fill(palette.softBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
    }

    // MARK: - Single Horizontal Force Diagram Board

    private func forceBoardSection(board: ForceDiagramBoard, dataset: MergedDataset) -> some View {
        let isFiltered = store.tierFilter != nil || store.selectedPhysicsVerb != nil || !store.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let matchedCount = isFiltered ? store.matchingForceItemCount(in: board, dataset: dataset) : board.items.count

        return VStack(alignment: .leading, spacing: 10) {
            // Board Header + Left -> Right Anchor Bar
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(board.title)
                        .font(AppTheme.FontStyle.cardTitle)
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    Spacer()

                    Text(isFiltered ? "\(matchedCount)/\(board.items.count)" : "\(board.items.count) forces")
                        .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                        .foregroundStyle(isFiltered ? DomainPalette.blue.text : AppTheme.textMuted)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(isFiltered ? DomainPalette.blue.softBg : AppTheme.subtleBg))
                }

                Text(thinkInEnglish ? board.subtitleEn : board.subtitleVi)
                    .font(AppTheme.FontStyle.caption)
                    .foregroundStyle(AppTheme.textMuted)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    Text(board.leftAnchorEn)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(AppTheme.textBody)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: AppTheme.Radius.xs).fill(AppTheme.subtleBg))

                    HStack(spacing: 0) {
                        Rectangle()
                            .fill(LinearGradient(colors: [AppTheme.border, AppTheme.accent.opacity(0.65)], startPoint: .leading, endPoint: .trailing))
                            .frame(height: 1.5)
                        Image(systemName: "arrowtriangle.right.fill")
                            .font(.system(size: 7.5))
                            .foregroundStyle(AppTheme.accent)
                    }
                    .frame(maxWidth: .infinity)

                    Text(board.rightAnchorEn)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(AppTheme.accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: AppTheme.Radius.xs).fill(AppTheme.selectedBg))
                }
            }

            // Horizontal Visual Diagram Strip
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(board.items.enumerated()), id: \.element.id) { idx, item in
                        if let phrase = dataset.phraseMap[item.phraseId] {
                            forceDiagramCard(board: board, item: item, phrase: phrase, dataset: dataset)
                            if idx < board.items.count - 1 {
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(AppTheme.textSubtle)
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .fill(AppTheme.cardBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
    }

    private func forceDiagramCard(
        board: ForceDiagramBoard,
        item: ForceDiagramItem,
        phrase: PhraseItem,
        dataset: MergedDataset
    ) -> some View {
        let palette = repository.palette(for: phrase.verb)
        let isSelected = store.selectedForceBoardId == board.id && store.selectedForcePhraseId == item.phraseId
        let isHighlighted = store.isForceItemHighlighted(item, in: dataset)
        let isMastered = repository.isMastered(phrase.id)

        return Button {
            withAnimation(AppTheme.Motion.spring) {
                store.selectForceItem(boardId: board.id, phraseId: item.phraseId, tts: tts)
            }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                // Vector Force Diagram Canvas Stage
                ZStack(alignment: .topLeading) {
                    ForceDiagramCanvasView(
                        kind: item.diagramKind,
                        palette: palette,
                        animated: isSelected
                    )
                    .frame(height: 82)
                    .background(palette.softBg.opacity(0.60))

                    HStack {
                        VerbPillBadge(verb: phrase.verb, palette: palette, compact: true)
                        Spacer()
                        if isMastered {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(AppTheme.success)
                        }
                    }
                    .padding(7)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(phrase.phrase)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    Text(item.shortLabelEn)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(palette.text)
                        .lineLimit(1)

                    if !thinkInEnglish {
                        Text(phrase.nuanceTag)
                            .font(.system(size: 10.5, weight: .regular))
                            .foregroundStyle(AppTheme.textMuted)
                            .lineLimit(1)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.nestedBg)
            }
            .frame(width: 172, alignment: .topLeading)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .stroke(isSelected ? palette.solid : palette.border.opacity(0.80), lineWidth: isSelected ? 2 : 1)
            )
            .shadow(color: isSelected ? palette.solid.opacity(0.22) : .clear, radius: 7, y: 2)
            .opacity(isHighlighted ? 1.0 : 0.36)
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Height Preference Keys for Dynamic Sheet Sizing

private struct ForceInspectorHeaderHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}

private struct ForceInspectorContentHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}

// MARK: - Enlarged Live-Animated Force Diagram Inspector

private struct ForceDiagramInspectorView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts

    let resolved: ResolvedForceSelection
    let dataset: MergedDataset
    let thinkInEnglish: Bool
    @Binding var peekVi: Bool
    let onStep: (Int) -> Void
    let onClose: () -> Void
    var onIdealHeightChange: ((CGFloat) -> Void)? = nil

    @State private var headerHeight: CGFloat = 58
    @State private var contentHeight: CGFloat = 430

    var body: some View {
        let phrase = resolved.phrase
        let item = resolved.item
        let palette = repository.palette(for: phrase.verb)
        let targetPhrase = dataset.phraseMap[phrase.example.targetId]
        let isMastered = repository.isMastered(phrase.id)
        let utteranceId = "atlas-force-\(phrase.id)"
        let speaking = tts.isSpeaking && tts.activeUtteranceId == utteranceId

        VStack(spacing: 0) {
            // Fixed Header
            HStack(spacing: 6) {
                VerbPillBadge(verb: phrase.verb, palette: palette, compact: true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(resolved.board.title)
                        .font(AppTheme.FontStyle.micro)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                    Text("\(resolved.itemIndex + 1) / \(resolved.board.items.count)")
                        .font(.system(size: 11, weight: .bold).monospacedDigit())
                        .foregroundStyle(palette.text)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                IconActionButton(systemName: "chevron.left", label: "Previous force", size: 28) {
                    onStep(-1)
                }
                IconActionButton(systemName: "chevron.right", label: "Next force", size: 28) {
                    onStep(1)
                }
                IconActionButton(
                    systemName: isMastered ? "checkmark.circle.fill" : "checkmark.circle",
                    label: isMastered ? "Unmark mastered" : "Mark mastered",
                    isActive: isMastered,
                    size: 28
                ) {
                    repository.toggleMastered(phrase.id)
                }
                IconActionButton(systemName: "xmark", label: "Close", size: 28, action: onClose)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                AppTheme.cardBg
                    .background(
                        GeometryReader { geo in
                            Color.clear.preference(key: ForceInspectorHeaderHeightKey.self, value: geo.size.height)
                        }
                    )
            )

            Rectangle().fill(AppTheme.border).frame(height: 1)

            ScrollViewReader { scrollProxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        // Live-Animated Vector Force Stage
                        VStack(spacing: 0) {
                            ForceDiagramCanvasView(
                                kind: item.diagramKind,
                                palette: palette,
                                animated: true
                            )
                            .frame(height: 132)
                            .background(palette.softBg.opacity(0.75))

                            HStack {
                                Text(item.shortLabelEn.uppercased())
                                    .font(.system(size: 11, weight: .heavy))
                                    .foregroundStyle(palette.text)
                                Spacer()
                                if phrase.vIngTrap {
                                    VIngTrapBadge()
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(palette.softBg)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                                .stroke(palette.solid.opacity(0.7), lineWidth: 1.5)
                        )
                        .id("force-inspector-top")

                        // Phrase Title & English Intuition
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Text(phrase.phrase)
                                    .font(.system(size: 18, weight: .heavy))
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

                            Text(item.enCue)
                                .font(AppTheme.FontStyle.bodyMedium)
                                .foregroundStyle(AppTheme.textBody)
                                .fixedSize(horizontal: false, vertical: true)

                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "bolt.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.solid)
                                    .padding(.top, 1)
                                Text(item.microContrastEn)
                                    .font(AppTheme.FontStyle.caption)
                                    .foregroundStyle(palette.text)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(9)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .fill(palette.softBg.opacity(0.65))
                            )
                        }

                        // Spoken Example
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("SPOKEN FLOW")
                                    .font(AppTheme.FontStyle.microHeader)
                                    .foregroundStyle(AppTheme.textMuted)
                                LogicChipBadge(logic: phrase.example.logicType)
                                Spacer()
                                if thinkInEnglish {
                                    Button {
                                        withAnimation(AppTheme.Motion.quick) {
                                            peekVi.toggle()
                                        }
                                    } label: {
                                        Text(peekVi ? "Hide Vi" : "Vi")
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

                            if !thinkInEnglish || peekVi {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("\(phrase.nuanceTag) · \(phrase.meaning)")
                                        .font(AppTheme.FontStyle.caption)
                                        .foregroundStyle(AppTheme.textBody)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text(phrase.example.fullSentenceVi)
                                        .font(AppTheme.FontStyle.caption)
                                        .foregroundStyle(AppTheme.textMuted)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .padding(.top, 4)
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
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        GeometryReader { geo in
                            Color.clear.preference(key: ForceInspectorContentHeightKey.self, value: geo.size.height)
                        }
                    )
                }
                .background(AppTheme.pageBg)
                .onChange(of: phrase.id) { _, _ in
                    withAnimation(AppTheme.Motion.quick) {
                        scrollProxy.scrollTo("force-inspector-top", anchor: .top)
                    }
                }
            }
        }
        .onPreferenceChange(ForceInspectorHeaderHeightKey.self) { newHeight in
            guard newHeight > 0 else { return }
            headerHeight = newHeight
            onIdealHeightChange?(headerHeight + contentHeight + 1)
        }
        .onPreferenceChange(ForceInspectorContentHeightKey.self) { newHeight in
            guard newHeight > 0 else { return }
            contentHeight = newHeight
            onIdealHeightChange?(headerHeight + contentHeight + 1)
        }
        .onDisappear {
            tts.stop()
        }
    }
}

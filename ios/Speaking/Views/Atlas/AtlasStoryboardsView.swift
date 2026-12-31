import SwiftUI

// MARK: - Visual Style 3: Silent 3-Panel Comic Storyboards

public struct AtlasStoryboardsView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts

    @Bindable public var store: VisualAtlasStore
    public let thinkInEnglish: Bool

    public init(store: VisualAtlasStore, thinkInEnglish: Bool) {
        self.store = store
        self.thinkInEnglish = thinkInEnglish
    }

    private enum VerbChoice: Hashable {
        case all
        case verb(VerbID)
    }

    public var body: some View {
        let dataset = repository.dataset
        let list = store.filteredStoryboards(in: dataset)
        let current = store.currentStoryboard(in: dataset)

        VStack(spacing: 0) {
            verbFilterBar(dataset: dataset)

            GeometryReader { geo in
                let isWide = geo.size.width >= 720

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if list.isEmpty {
                            EmptyDashedState(
                                icon: "rectangle.split.3x1",
                                title: "No matching storyboards",
                                subtitle: "Try clearing the active filter or search query.",
                                ctaTitle: "Reset",
                                onCTA: {
                                    store.storyboardVerbFilter = nil
                                    store.tierFilter = nil
                                    store.query = ""
                                }
                            )
                            .padding(.top, 24)
                        } else {
                            // Visual Comic Thumbnail Strip
                            comicGalleryStrip(list: list, current: current, dataset: dataset)

                            // Interactive 3-Panel Comic Stage
                            if let sb = current, let chain = dataset.chainMap[sb.chainId] {
                                comicStage(
                                    storyboard: sb,
                                    chain: chain,
                                    poolCount: list.count,
                                    currentIndex: list.firstIndex(where: { $0.id == sb.id }) ?? 0,
                                    dataset: dataset,
                                    isWide: isWide
                                )
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 1020)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    // MARK: - Starting Verb Filter Strip + Silent Mode Toggle

    private func verbFilterBar(dataset: MergedDataset) -> some View {
        let baseStoryboards = store.tierFilteredStoryboards(in: dataset)
        var items: [FilterPillItem<VerbChoice>] = [
            FilterPillItem(value: .all, label: "All", count: baseStoryboards.count)
        ]
        for def in dataset.verbs {
            let count = baseStoryboards.filter { sb in
                guard let chain = dataset.chainMap[sb.chainId],
                      let firstId = chain.nodeIds.first else { return false }
                return dataset.phraseMap[firstId]?.verb == def.id
            }.count
            if count > 0 {
                items.append(
                    FilterPillItem(
                        value: .verb(def.id),
                        label: def.label,
                        count: count,
                        dotColor: def.palette.domainPalette.dot
                    )
                )
            }
        }

        let binding = Binding<VerbChoice>(
            get: { store.storyboardVerbFilter.map { .verb($0) } ?? .all },
            set: {
                switch $0 {
                case .all: store.storyboardVerbFilter = nil
                case .verb(let v): store.storyboardVerbFilter = v
                }
            }
        )

        return HStack(spacing: 8) {
            FilterPillStrip(selection: binding, items: items)

            Button {
                withAnimation(AppTheme.Motion.quick) {
                    store.toggleSilentNarrateMode()
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: store.isSilentNarrateMode ? "eye.slash.fill" : "eye")
                        .font(.system(size: 11, weight: .bold))
                    Text(store.isSilentNarrateMode ? "Silent" : "Open")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(store.isSilentNarrateMode ? DomainPalette.orange.text : AppTheme.textMuted)
                .padding(.horizontal, 9)
                .frame(height: 30)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .fill(store.isSilentNarrateMode ? DomainPalette.orange.softBg : AppTheme.cardBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .stroke(store.isSilentNarrateMode ? DomainPalette.orange.border : AppTheme.border, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .help("Toggle Silent Comic recall mode")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    // MARK: - Horizontal Visual Comic Strip Selector

    private func comicGalleryStrip(
        list: [VisualStoryboard],
        current: VisualStoryboard?,
        dataset: MergedDataset
    ) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(list) { sb in
                        let isSelected = current?.id == sb.id
                        let chain = dataset.chainMap[sb.chainId]
                        let nodes = (chain?.nodeIds ?? []).compactMap { dataset.phraseMap[$0] }
                        let leadPalette = nodes.first.map { repository.palette(for: $0.verb) } ?? .blue

                        Button {
                            withAnimation(AppTheme.Motion.spring) {
                                store.selectStoryboard(sb.id, tts: tts)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if let firstPanel = sb.panels.first {
                                    Color.clear
                                        .frame(width: 48, height: 48)
                                        .overlay(alignment: .center) {
                                            SceneArtworkView(imageName: firstPanel.imageName, accent: leadPalette)
                                        }
                                        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous))
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(sb.moodTagEn)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(isSelected ? leadPalette.text : AppTheme.textPrimary)
                                        .lineLimit(1)

                                    HStack(spacing: 4) {
                                        ForEach(nodes) { node in
                                            let p = repository.palette(for: node.verb)
                                            Text(node.verb.rawValue)
                                                .font(.system(size: 9, weight: .heavy))
                                                .foregroundStyle(p.text)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1.5)
                                                .background(Capsule().fill(p.softBg))
                                        }
                                    }
                                }
                            }
                            .padding(7)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                                    .fill(isSelected ? leadPalette.softBg.opacity(0.75) : AppTheme.cardBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                                    .stroke(isSelected ? leadPalette.solid : AppTheme.border, lineWidth: isSelected ? 1.8 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .id(sb.id)
                    }
                }
                .padding(.vertical, 2)
            }
            .onChange(of: current?.id) { _, newId in
                guard let newId else { return }
                withAnimation(AppTheme.Motion.spring) {
                    proxy.scrollTo(newId, anchor: .center)
                }
            }
        }
    }

    // MARK: - Main Interactive 3-Panel Comic Strip Stage

    private func comicStage(
        storyboard: VisualStoryboard,
        chain: StoryChain,
        poolCount: Int,
        currentIndex: Int,
        dataset: MergedDataset,
        isWide: Bool
    ) -> some View {
        let nodes = chain.nodeIds.compactMap { dataset.phraseMap[$0] }
        let sortedPanels = storyboard.panels.sorted { $0.index < $1.index }
        let panelAspect = Self.resolvedPanelAspect(for: sortedPanels)
        let allRevealed = store.revealedPanelIndices.count >= 3
        let utteranceId = "atlas-sb-\(storyboard.id)"
        let speaking = tts.isSpeaking && tts.activeUtteranceId == utteranceId

        return VStack(alignment: .leading, spacing: 14) {
            // Story Header + Step / Shuffle Controls
            HStack(spacing: 8) {
                Text(thinkInEnglish ? storyboard.moodTagEn : "\(storyboard.moodTagEn) · \(chain.title)")
                    .font(AppTheme.FontStyle.cardTitle)
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text("\(currentIndex + 1) / \(poolCount)")
                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                    .foregroundStyle(AppTheme.textMuted)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(AppTheme.subtleBg))

                IconActionButton(systemName: "chevron.left", label: "Previous story", size: 32) {
                    withAnimation(AppTheme.Motion.spring) {
                        store.stepStoryboard(delta: -1, in: dataset, tts: tts)
                    }
                }
                .disabled(poolCount <= 1)

                IconActionButton(systemName: "shuffle", label: "Shuffle story", size: 32) {
                    withAnimation(AppTheme.Motion.spring) {
                        store.shuffleStoryboard(in: dataset, tts: tts)
                    }
                }
                .disabled(poolCount <= 1)

                IconActionButton(systemName: "chevron.right", label: "Next story", size: 32) {
                    withAnimation(AppTheme.Motion.spring) {
                        store.stepStoryboard(delta: 1, in: dataset, tts: tts)
                    }
                }
                .disabled(poolCount <= 1)
            }

            // 3-Panel Visual Comic Layout (Compact Balanced 3 Columns on Desktop, Horizontal Comic Strip on Phone)
            if isWide {
                HStack(alignment: .center, spacing: 8) {
                    ForEach(Array(sortedPanels.enumerated()), id: \.element.id) { idx, panel in
                        if idx < nodes.count {
                            comicPanelCard(
                                panel: panel,
                                node: nodes[idx],
                                beatNumber: idx + 1,
                                aspectRatio: panelAspect,
                                compact: false
                            )
                            .frame(maxWidth: 224)
                        }
                        if idx < chain.links.count {
                            VStack(spacing: 4) {
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 12, weight: .heavy))
                                    .foregroundStyle(AppTheme.accent)
                                Text(chain.links[idx].compactLabel)
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(AppTheme.textMuted)
                                    .lineLimit(1)
                            }
                            .frame(width: 40)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .center, spacing: 8) {
                        ForEach(Array(sortedPanels.enumerated()), id: \.element.id) { idx, panel in
                            if idx < nodes.count {
                                comicPanelCard(
                                    panel: panel,
                                    node: nodes[idx],
                                    beatNumber: idx + 1,
                                    aspectRatio: max(panelAspect, 0.72),
                                    compact: true
                                )
                                .frame(width: 172)
                            }
                            if idx < chain.links.count {
                                VStack(spacing: 3) {
                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 11, weight: .heavy))
                                        .foregroundStyle(AppTheme.accent)
                                    Text(chain.links[idx].compactLabel)
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(AppTheme.textMuted)
                                        .lineLimit(1)
                                }
                                .frame(width: 34)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            // Full 3-Verb Spoken Story Card
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text("TELL THE FULL STORY")
                        .font(AppTheme.FontStyle.microHeader)
                        .foregroundStyle(AppTheme.textMuted)
                    Spacer()
                    Button {
                        withAnimation(AppTheme.Motion.flip) {
                            if allRevealed {
                                store.hideAllPanels()
                            } else {
                                store.revealAllPanels()
                            }
                        }
                    } label: {
                        Text(allRevealed ? "Hide All" : "Reveal All")
                            .font(AppTheme.FontStyle.control)
                    }
                    .buttonStyle(SubtlePressPillButtonStyle())
                }

                Text(
                    buildStoryboardAttributedSentence(
                        chain: chain,
                        nodes: nodes
                    )
                )
                .font(.system(size: 15.5, weight: .regular))
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
                .environment(\.openURL, OpenURLAction { url in
                    if url.scheme == "speaking",
                       url.host == "reveal",
                       let indexStr = url.pathComponents.last,
                       let idx = Int(indexStr) {
                        withAnimation(AppTheme.Motion.flip) {
                            store.togglePanelReveal(idx)
                        }
                        return .handled
                    }
                    return .systemAction
                })

                if !thinkInEnglish || store.peekStoryboardVietnamese {
                    Text(chain.fullVi)
                        .font(AppTheme.FontStyle.caption)
                        .foregroundStyle(AppTheme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .fill(AppTheme.nestedBg)
                        )
                }

                Rectangle().fill(AppTheme.divider).frame(height: 1)

                HStack(spacing: 8) {
                    Button {
                        tts.speak(
                            text: chain.fullEn,
                            rateMultiplier: repository.settings.ttsRate,
                            preferredVoiceId: repository.settings.preferredVoiceId,
                            utteranceId: utteranceId
                        )
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: speaking ? "stop.fill" : "speaker.wave.2.fill")
                                .font(.system(size: 12, weight: .bold))
                            Text(speaking ? "Stop Story" : "Listen Story")
                                .font(AppTheme.FontStyle.control)
                        }
                        .foregroundStyle(speaking ? AppTheme.primaryCtaText : AppTheme.accent)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .fill(speaking ? AppTheme.accent : AppTheme.selectedBg)
                        )
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    if thinkInEnglish {
                        Button {
                            withAnimation(AppTheme.Motion.quick) {
                                store.peekStoryboardVietnamese.toggle()
                            }
                        } label: {
                            Text(store.peekStoryboardVietnamese ? "Hide Vi" : "Vi")
                                .font(AppTheme.FontStyle.control)
                        }
                        .buttonStyle(SubtlePressPillButtonStyle())
                    }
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
    }

    private func comicPanelCard(
        panel: StoryboardPanel,
        node: PhraseItem,
        beatNumber: Int,
        aspectRatio: CGFloat,
        compact: Bool
    ) -> some View {
        let palette = repository.palette(for: node.verb)
        let isRevealed = !store.isSilentNarrateMode || store.revealedPanelIndices.contains(panel.index)

        return Button {
            withAnimation(AppTheme.Motion.flip) {
                store.togglePanelReveal(panel.index)
            }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                // Rigid Aspect-Locked Comic Panel Artwork (Compact & Crisp on Phone & Desktop)
                ZStack(alignment: .topLeading) {
                    FramedArtworkView(
                        imageName: panel.imageName,
                        accent: palette,
                        aspectRatio: aspectRatio
                    )

                    // Floating Beat Number + Core Verb Color Pill
                    HStack(spacing: 4) {
                        Text("\(beatNumber)")
                            .font(.system(size: compact ? 10 : 11, weight: .heavy).monospacedDigit())
                            .foregroundStyle(.white)
                            .frame(width: compact ? 20 : 22, height: compact ? 20 : 22)
                            .background(Circle().fill(palette.solid))
                            .overlay(Circle().stroke(Color.white, lineWidth: 1.5))

                        Text(node.verb.rawValue)
                            .font(.system(size: compact ? 9.5 : 10.5, weight: .heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, compact ? 6 : 7)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(Color.hex(0x0F172A, alpha: 0.78)))
                            .overlay(Capsule().stroke(palette.solid, lineWidth: 1))

                        Spacer()

                        if !isRevealed {
                            Image(systemName: "hand.tap.fill")
                                .font(.system(size: compact ? 10 : 11, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(compact ? 5 : 6)
                                .background(Circle().fill(Color.black.opacity(0.45)))
                        }
                    }
                    .padding(compact ? 6 : 8)
                }

                // Uniform-Height Caption / Active Recall Strip Below Artwork
                VStack(alignment: .leading, spacing: 3) {
                    if isRevealed {
                        Text(node.phrase)
                            .font(.system(size: compact ? 12.5 : 13.5, weight: .heavy))
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        Text(panel.enCue)
                            .font(.system(size: compact ? 10.5 : 11, weight: .medium))
                            .foregroundStyle(palette.text)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        if !thinkInEnglish {
                            Text(node.nuanceTag)
                                .font(.system(size: 10))
                                .foregroundStyle(AppTheme.textMuted)
                                .lineLimit(1)
                        }
                    } else {
                        Text(panel.enCue)
                            .font(.system(size: compact ? 11 : 12, weight: .semibold))
                            .foregroundStyle(AppTheme.textBody)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        Spacer(minLength: 2)

                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 9.5, weight: .bold))
                            Text(compact ? "Tap to flip" : "Speak \(node.verb.rawValue) · Tap to flip")
                                .font(.system(size: 10, weight: .bold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(palette.text)
                    }
                }
                .padding(compact ? 9 : 11)
                .frame(maxWidth: .infinity, minHeight: compact ? 74 : 84, maxHeight: compact ? 74 : 84, alignment: .topLeading)
                .background(isRevealed ? palette.softBg.opacity(0.55) : AppTheme.cardBg)
            }
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .stroke(isRevealed ? palette.solid : AppTheme.border, lineWidth: isRevealed ? 1.8 : 1)
            )
            .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    public static func resolvedPanelAspect(for panels: [StoryboardPanel]) -> CGFloat {
        let ratios = panels.compactMap { VisualAssetLoader.naturalAspectRatio(named: $0.imageName) }
        guard !ratios.isEmpty else { return 0.68 }
        let avg = ratios.reduce(0, +) / CGFloat(ratios.count)
        // Keep comic panels balanced (~0.68 portrait) and vignette panels square (~1.08) so they never tower vertically
        return min(max(avg, 0.68), 1.10)
    }

    private func buildStoryboardAttributedSentence(chain: StoryChain, nodes: [PhraseItem]) -> AttributedString {
        // Mask ALL unrevealed panels (including Beat 0 in Silent Comic mode so you speak from pictures alone!)
        let verbs = nodes.map(\.verb)
        let fullSentence = chain.fullEn
        let spans = chain.spans

        struct MatchItem {
            let index: Int
            let range: Range<String.Index>
        }

        var matches: [MatchItem] = []
        for (idx, span) in spans.enumerated() {
            if let r = fullSentence.range(of: span) {
                matches.append(MatchItem(index: idx, range: r))
            }
        }
        matches.sort { $0.range.lowerBound < $1.range.lowerBound }

        var result = AttributedString()
        var cursor = fullSentence.startIndex

        for m in matches {
            if cursor < m.range.lowerBound {
                var plain = AttributedString(String(fullSentence[cursor..<m.range.lowerBound]))
                plain.foregroundColor = AppTheme.textPrimary
                result.append(plain)
            }

            let verb = m.index < verbs.count ? verbs[m.index] : .get
            let palette = repository.palette(for: verb)
            let isHidden = store.isSilentNarrateMode && !store.revealedPanelIndices.contains(m.index)

            if isHidden {
                var token = AttributedString(" [ \(m.index + 1) · \(verb.rawValue) ? ] ")
                token.foregroundColor = palette.text
                token.backgroundColor = palette.softBg
                token.font = .system(size: 14, weight: .bold)
                token.link = URL(string: "speaking://reveal/\(m.index)")
                result.append(token)
            } else {
                var highlighted = AttributedString(String(fullSentence[m.range]))
                highlighted.foregroundColor = palette.text
                highlighted.backgroundColor = palette.softBg
                highlighted.font = .system(size: 15.5, weight: .bold)
                result.append(highlighted)
            }
            cursor = m.range.upperBound
        }

        if cursor < fullSentence.endIndex {
            var tail = AttributedString(String(fullSentence[cursor..<fullSentence.endIndex]))
            tail.foregroundColor = AppTheme.textPrimary
            result.append(tail)
        }
        return result
    }
}

import SwiftUI

private struct NuanceInspectorHeaderHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}

private struct NuanceInspectorContentHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}

// MARK: - Nuance Axis Stop Detail Inspector (extension.md §3)

public struct NuanceStopInspectorView: View {
    public let axis: NuanceAxis
    public let stopIndex: Int
    public let stop: NuanceAxisStop
    public let phrase: PhraseItem
    public let dataset: MergedDataset
    public let isMastered: Bool
    public let ttsRate: Double
    public let preferredVoiceId: String?
    public let paletteResolver: (VerbID) -> DomainPalette
    public let onToggleMastered: () -> Void
    public let onSelectNeighbor: (String) -> Void
    public let onClose: () -> Void
    public let onIdealHeightChange: ((CGFloat) -> Void)?

    @Environment(TTSService.self) private var tts
    @State private var headerHeight: CGFloat = 64
    @State private var contentHeight: CGFloat = 440

    public init(
        axis: NuanceAxis,
        stopIndex: Int,
        stop: NuanceAxisStop,
        phrase: PhraseItem,
        dataset: MergedDataset,
        isMastered: Bool = false,
        ttsRate: Double,
        preferredVoiceId: String?,
        paletteResolver: @escaping (VerbID) -> DomainPalette,
        onToggleMastered: @escaping () -> Void = {},
        onSelectNeighbor: @escaping (String) -> Void,
        onClose: @escaping () -> Void,
        onIdealHeightChange: ((CGFloat) -> Void)? = nil
    ) {
        self.axis = axis
        self.stopIndex = stopIndex
        self.stop = stop
        self.phrase = phrase
        self.dataset = dataset
        self.isMastered = isMastered
        self.ttsRate = ttsRate
        self.preferredVoiceId = preferredVoiceId
        self.paletteResolver = paletteResolver
        self.onToggleMastered = onToggleMastered
        self.onSelectNeighbor = onSelectNeighbor
        self.onClose = onClose
        self.onIdealHeightChange = onIdealHeightChange
    }

    private var sourcePalette: DomainPalette { paletteResolver(phrase.verb) }
    private var targetPhrase: PhraseItem? { dataset.phraseMap[phrase.example.targetId] }

    private var prevStop: (NuanceAxisStop, PhraseItem)? {
        guard stopIndex > 0 else { return nil }
        let s = axis.stops[stopIndex - 1]
        guard let p = dataset.phraseMap[s.phraseId] else { return nil }
        return (s, p)
    }

    private var nextStop: (NuanceAxisStop, PhraseItem)? {
        guard stopIndex + 1 < axis.stops.count else { return nil }
        let s = axis.stops[stopIndex + 1]
        guard let p = dataset.phraseMap[s.phraseId] else { return nil }
        return (s, p)
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Fixed Header with Axis Position & Prev/Next
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(axis.leftAnchor) ➔ \(axis.rightAnchor)")
                        .font(AppTheme.FontStyle.micro)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        Text(axis.title)
                            .font(AppTheme.FontStyle.sectionTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)

                        Text("\(stopIndex + 1)/\(axis.stops.count)")
                            .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                            .foregroundStyle(AppTheme.textMuted)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(AppTheme.subtleBg))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                IconActionButton(
                    systemName: "chevron.left",
                    label: "Previous stop",
                    size: 32
                ) {
                    if let prev = prevStop {
                        onSelectNeighbor(prev.0.phraseId)
                    }
                }
                .disabled(prevStop == nil)
                .opacity(prevStop == nil ? 0.4 : 1.0)

                IconActionButton(
                    systemName: "chevron.right",
                    label: "Next stop",
                    size: 32
                ) {
                    if let next = nextStop {
                        onSelectNeighbor(next.0.phraseId)
                    }
                }
                .disabled(nextStop == nil)
                .opacity(nextStop == nil ? 0.4 : 1.0)

                MasteredToggleButton(
                    isMastered: isMastered,
                    size: 32,
                    action: onToggleMastered
                )

                IconActionButton(
                    systemName: "xmark",
                    label: "Close",
                    size: 32,
                    action: onClose
                )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                AppTheme.cardBg
                    .background(
                        GeometryReader { geo in
                            Color.clear.preference(key: NuanceInspectorHeaderHeightKey.self, value: geo.size.height)
                        }
                    )
            )

            Rectangle()
                .fill(AppTheme.border)
                .frame(height: 1)

            ScrollViewReader { scrollProxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        // Hero Identity Card
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: SafeSFSymbol.resolvedName(phrase.icon))
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(sourcePalette.solid)
                                .frame(width: 40, height: 40)
                                .background(
                                    RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                                        .fill(sourcePalette.softBg)
                                )

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    VerbPillBadge(verb: phrase.verb, palette: sourcePalette, compact: true)
                                    Text(stop.shortTag)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(sourcePalette.text)
                                        .lineLimit(1)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(sourcePalette.softBg))
                                    if phrase.vIngTrap {
                                        VIngTrapBadge()
                                    }
                                }

                                Text(phrase.phrase)
                                    .font(AppTheme.FontStyle.cardTitle)
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)

                                Text(stop.shortMeaning)
                                    .font(AppTheme.FontStyle.body)
                                    .foregroundStyle(AppTheme.textMuted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                                .fill(AppTheme.cardBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                                .stroke(sourcePalette.border, lineWidth: 1)
                        )
                        .id("nuance-inspector-top")

                    // Part 1: Ranh giới & Bẫy hay nhầm
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(DomainPalette.amber.solid)
                            Text("RANH GIỚI & BẪY HAY NHẦM")
                                .font(AppTheme.FontStyle.microHeader)
                                .foregroundStyle(DomainPalette.amber.text)
                        }

                        Text(stop.boundaryNote)
                            .font(AppTheme.FontStyle.body)
                            .foregroundStyle(DomainPalette.amber.text)
                            .fixedSize(horizontal: false, vertical: true)

                        if !phrase.trapNote.isEmpty {
                            Text(phrase.trapNote)
                                .font(AppTheme.FontStyle.caption)
                                .foregroundStyle(DomainPalette.amber.text.opacity(0.88))
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 2)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                            .fill(DomainPalette.amber.softBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                            .stroke(DomainPalette.amber.border, lineWidth: 1)
                    )

                    // Part 2 & 3: Ví dụ đời thường 2 vế (Ôn chéo) + Nút loa phát âm (en-US)
                    VStack(alignment: .leading, spacing: 12) {
                        let utteranceId = "axis-\(axis.id)-\(phrase.id)"
                        let speaking = tts.isSpeaking && tts.activeUtteranceId == utteranceId

                        HStack(spacing: 8) {
                            Text("VÍ DỤ 2 VẾ (ÔN CHÉO)")
                                .font(AppTheme.FontStyle.microHeader)
                                .foregroundStyle(AppTheme.textMuted)
                            LogicChipBadge(logic: phrase.example.logicType)
                            Spacer()
                            IconActionButton(
                                systemName: speaking ? "stop.fill" : "speaker.wave.2.fill",
                                label: speaking ? "Stop" : "Listen",
                                isActive: speaking,
                                size: 32
                            ) {
                                tts.speak(
                                    text: phrase.example.fullSentenceEn,
                                    rateMultiplier: ttsRate,
                                    preferredVoiceId: preferredVoiceId,
                                    utteranceId: utteranceId
                                )
                            }
                        }

                        Text(highlightedCrossSentence)
                            .font(.system(size: 15.5, weight: .regular))
                            .lineSpacing(6)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(phrase.example.fullSentenceVi)
                            .font(AppTheme.FontStyle.caption)
                            .foregroundStyle(AppTheme.textMuted)
                            .fixedSize(horizontal: false, vertical: true)

                        // Cross-verb color legend
                        if let target = targetPhrase {
                            let targetPalette = paletteResolver(target.verb)
                            HStack(spacing: 6) {
                                VerbPillBadge(verb: phrase.verb, palette: sourcePalette, compact: true)
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(AppTheme.textSubtle)
                                VerbPillBadge(verb: target.verb, palette: targetPalette, compact: true)
                                Text(target.phrase)
                                    .font(AppTheme.FontStyle.micro)
                                    .foregroundStyle(AppTheme.textMuted)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                            .fill(AppTheme.cardBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                            .stroke(AppTheme.border, lineWidth: 1)
                    )

                    // Quick Neighbor Compare Bar on Same Axis
                    if prevStop != nil || nextStop != nil {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("SO SÁNH CỤM KẾ BÊN TRÊN TRỤC")
                                .font(AppTheme.FontStyle.microHeader)
                                .foregroundStyle(AppTheme.textMuted)

                            HStack(spacing: 8) {
                                if let (pStop, pPhrase) = prevStop {
                                    neighborChip(
                                        prefix: "←",
                                        stop: pStop,
                                        phrase: pPhrase
                                    )
                                }
                                if let (nStop, nPhrase) = nextStop {
                                    neighborChip(
                                        prefix: "→",
                                        stop: nStop,
                                        phrase: nPhrase
                                    )
                                }
                            }
                        }
                    }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        GeometryReader { geo in
                            Color.clear.preference(key: NuanceInspectorContentHeightKey.self, value: geo.size.height)
                        }
                    )
                }
                .background(AppTheme.pageBg)
                .onChange(of: phrase.id) { _, _ in
                    withAnimation(AppTheme.Motion.quick) {
                        scrollProxy.scrollTo("nuance-inspector-top", anchor: .top)
                    }
                }
            }
        }
        .onPreferenceChange(NuanceInspectorHeaderHeightKey.self) { newHeight in
            guard newHeight > 0 else { return }
            headerHeight = newHeight
            onIdealHeightChange?(headerHeight + contentHeight + 1)
        }
        .onPreferenceChange(NuanceInspectorContentHeightKey.self) { newHeight in
            guard newHeight > 0 else { return }
            contentHeight = newHeight
            onIdealHeightChange?(headerHeight + contentHeight + 1)
        }
        .onDisappear {
            tts.stop()
        }
    }

    private func neighborChip(prefix: String, stop: NuanceAxisStop, phrase: PhraseItem) -> some View {
        let palette = paletteResolver(phrase.verb)
        return Button {
            onSelectNeighbor(stop.phraseId)
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Text(prefix)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(palette.solid)
                    VerbPillBadge(verb: phrase.verb, palette: palette, compact: true)
                }
                Text(phrase.phrase)
                    .font(AppTheme.FontStyle.control)
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                Text(stop.shortTag)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AppTheme.textMuted)
                    .lineLimit(1)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                    .fill(AppTheme.cardBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                    .stroke(palette.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var highlightedCrossSentence: AttributedString {
        let targetVerb = targetPhrase?.verb ?? .get
        return StudioEngine.buildAttributedSentence(
            fullSentence: phrase.example.fullSentenceEn,
            spans: [phrase.example.clause1En, phrase.example.clause2En],
            verbs: [phrase.verb, targetVerb],
            isHideMode: false,
            revealedIndices: [0, 1],
            paletteResolver: paletteResolver
        )
    }
}

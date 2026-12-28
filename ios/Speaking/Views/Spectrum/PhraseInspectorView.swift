import SwiftUI

// MARK: - Height Preference Key for Dynamic Sheet Sizing

private struct InspectorHeaderHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}

private struct InspectorContentHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}

// MARK: - Spotlight Phrase Inspector (Bottom Sheet on Mobile, Side Drawer on Tablet/Desktop)

public struct PhraseInspectorView: View {
    public let phrase: PhraseItem
    public let targetPhrase: PhraseItem?
    public let isMastered: Bool
    public let ttsRate: Double
    public let preferredVoiceId: String?
    public let paletteResolver: (VerbID) -> DomainPalette
    public let onToggleMastered: () -> Void
    public let onClose: () -> Void
    public let onIdealHeightChange: ((CGFloat) -> Void)?

    @Environment(TTSService.self) private var tts
    @State private var headerHeight: CGFloat = 64
    @State private var contentHeight: CGFloat = 340

    public init(
        phrase: PhraseItem,
        targetPhrase: PhraseItem?,
        isMastered: Bool,
        ttsRate: Double,
        preferredVoiceId: String?,
        paletteResolver: @escaping (VerbID) -> DomainPalette,
        onToggleMastered: @escaping () -> Void,
        onClose: @escaping () -> Void,
        onIdealHeightChange: ((CGFloat) -> Void)? = nil
    ) {
        self.phrase = phrase
        self.targetPhrase = targetPhrase
        self.isMastered = isMastered
        self.ttsRate = ttsRate
        self.preferredVoiceId = preferredVoiceId
        self.paletteResolver = paletteResolver
        self.onToggleMastered = onToggleMastered
        self.onClose = onClose
        self.onIdealHeightChange = onIdealHeightChange
    }

    private var sourcePalette: DomainPalette { paletteResolver(phrase.verb) }

    public var body: some View {
        VStack(spacing: 0) {
            // Fixed Header
            HStack(spacing: 10) {
                Image(systemName: SafeSFSymbol.resolvedName(phrase.icon))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(sourcePalette.solid)
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                            .fill(sourcePalette.softBg)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        VerbPillBadge(verb: phrase.verb, palette: sourcePalette, compact: true)
                        TierPillBadge(tier: phrase.tier)
                        Text(phrase.chunkClass.shortLabel)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(AppTheme.textMuted)
                    }
                    Text(phrase.phrase)
                        .font(AppTheme.FontStyle.cardTitle)
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                IconActionButton(
                    systemName: isMastered ? "checkmark.circle.fill" : "checkmark.circle",
                    label: isMastered ? "Unmark mastered" : "Mark mastered",
                    isActive: isMastered,
                    action: onToggleMastered
                )

                IconActionButton(
                    systemName: "xmark",
                    label: "Close",
                    action: onClose
                )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                AppTheme.cardBg
                    .background(
                        GeometryReader { geo in
                            Color.clear.preference(key: InspectorHeaderHeightKey.self, value: geo.size.height)
                        }
                    )
            )

            Rectangle()
                .fill(AppTheme.border)
                .frame(height: 1)

            // Scrollable Content
            ScrollViewReader { scrollProxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        // Nuance & Meaning
                        VStack(alignment: .leading, spacing: 6) {
                            Text(phrase.nuanceTag)
                                .font(AppTheme.FontStyle.sectionTitle)
                                .foregroundStyle(sourcePalette.text)

                            Text(phrase.meaning)
                                .font(AppTheme.FontStyle.body)
                                .foregroundStyle(AppTheme.textBody)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                                .fill(AppTheme.nestedBg)
                        )
                        .id("inspector-top")

                    // Trap Note (Amber Alert)
                    if !phrase.trapNote.isEmpty || phrase.vIngTrap {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(DomainPalette.amber.solid)
                                .padding(.top, 1)

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text("Trap Note")
                                        .font(AppTheme.FontStyle.microHeader)
                                        .foregroundStyle(DomainPalette.amber.text)
                                        .textCase(.uppercase)
                                    if phrase.vIngTrap {
                                        VIngTrapBadge()
                                    }
                                }
                                if !phrase.trapNote.isEmpty {
                                    Text(phrase.trapNote)
                                        .font(AppTheme.FontStyle.caption)
                                        .foregroundStyle(DomainPalette.amber.text)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                                .fill(DomainPalette.amber.softBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                                .stroke(DomainPalette.amber.border, lineWidth: 1)
                        )
                    }

                    // Cross-Verb Story Flow & Active Recall Card
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Text("CROSS-VERB FLOW")
                                .font(AppTheme.FontStyle.microHeader)
                                .foregroundStyle(AppTheme.textMuted)
                            LogicChipBadge(logic: phrase.example.logicType)
                            Spacer()
                            IconActionButton(
                                systemName: isSpeakingThis ? "stop.fill" : "speaker.wave.2.fill",
                                label: isSpeakingThis ? "Stop audio" : "Listen",
                                isActive: isSpeakingThis,
                                size: 32
                            ) {
                                tts.speak(
                                    text: phrase.example.fullSentenceEn,
                                    rateMultiplier: ttsRate,
                                    preferredVoiceId: preferredVoiceId,
                                    utteranceId: "inspector-\(phrase.id)"
                                )
                            }
                        }

                        // Full Cross-Verb Example Sentence (Always Revealed)
                        Text(attributedExample)
                            .font(.system(size: 15, weight: .regular))
                            .lineSpacing(5)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(phrase.example.fullSentenceVi)
                            .font(AppTheme.FontStyle.caption)
                            .foregroundStyle(AppTheme.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                            .fill(AppTheme.nestedBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                            .stroke(AppTheme.border, lineWidth: 1)
                    )
                    }
                    .padding(16)
                    .background(
                        GeometryReader { geo in
                            Color.clear.preference(key: InspectorContentHeightKey.self, value: geo.size.height)
                        }
                    )
                }
                .background(AppTheme.pageBg)
                .onChange(of: phrase.id) { _, _ in
                    withAnimation(AppTheme.Motion.quick) {
                        scrollProxy.scrollTo("inspector-top", anchor: .top)
                    }
                }
            }
        }
        .onPreferenceChange(InspectorHeaderHeightKey.self) { newHeight in
            guard newHeight > 0 else { return }
            headerHeight = newHeight
            onIdealHeightChange?(headerHeight + contentHeight + 1)
        }
        .onPreferenceChange(InspectorContentHeightKey.self) { newHeight in
            guard newHeight > 0 else { return }
            contentHeight = newHeight
            onIdealHeightChange?(headerHeight + contentHeight + 1)
        }
        .onDisappear {
            tts.stop()
        }
    }

    private var isSpeakingThis: Bool {
        tts.isSpeaking && tts.activeUtteranceId == "inspector-\(phrase.id)"
    }

    private var attributedExample: AttributedString {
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

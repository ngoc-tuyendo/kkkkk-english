import SwiftUI

// MARK: - Spotlight Phrase Inspector (Bottom Sheet on Mobile, Side Drawer on Tablet/Desktop)

public struct PhraseInspectorView: View {
    public let phrase: PhraseItem
    public let targetPhrase: PhraseItem?
    public let isMastered: Bool
    public let isClause2Revealed: Bool
    public let ttsRate: Double
    public let preferredVoiceId: String?
    public let paletteResolver: (VerbID) -> DomainPalette
    public let onRevealClause2: () -> Void
    public let onToggleMastered: () -> Void
    public let onJumpToPartner: () -> Void
    public let onClose: () -> Void

    @Environment(TTSService.self) private var tts
    @State private var showVietnamese: Bool = false

    public init(
        phrase: PhraseItem,
        targetPhrase: PhraseItem?,
        isMastered: Bool,
        isClause2Revealed: Bool,
        ttsRate: Double,
        preferredVoiceId: String?,
        paletteResolver: @escaping (VerbID) -> DomainPalette,
        onRevealClause2: @escaping () -> Void,
        onToggleMastered: @escaping () -> Void,
        onJumpToPartner: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.phrase = phrase
        self.targetPhrase = targetPhrase
        self.isMastered = isMastered
        self.isClause2Revealed = isClause2Revealed
        self.ttsRate = ttsRate
        self.preferredVoiceId = preferredVoiceId
        self.paletteResolver = paletteResolver
        self.onRevealClause2 = onRevealClause2
        self.onToggleMastered = onToggleMastered
        self.onJumpToPartner = onJumpToPartner
        self.onClose = onClose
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
            .background(AppTheme.cardBg)

            Rectangle()
                .fill(AppTheme.border)
                .frame(height: 1)

            // Scrollable Content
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

                        // Active Recall Sentence
                        Text(attributedExample)
                            .font(.system(size: 15, weight: .regular))
                            .lineSpacing(5)
                            .fixedSize(horizontal: false, vertical: true)
                            .environment(\.openURL, OpenURLAction { url in
                                if url.scheme == "speaking", url.host == "reveal" {
                                    withAnimation(AppTheme.Motion.flip) {
                                        onRevealClause2()
                                    }
                                    return .handled
                                }
                                return .systemAction
                            })

                        if isClause2Revealed || showVietnamese {
                            Text(phrase.example.fullSentenceVi)
                                .font(AppTheme.FontStyle.caption)
                                .foregroundStyle(AppTheme.textMuted)
                                .fixedSize(horizontal: false, vertical: true)
                                .transition(.opacity)
                        }

                        HStack(spacing: 8) {
                            if !isClause2Revealed {
                                Button {
                                    withAnimation(AppTheme.Motion.flip) {
                                        onRevealClause2()
                                    }
                                } label: {
                                    Label("Reveal", systemImage: "eye")
                                        .font(AppTheme.FontStyle.control)
                                }
                                .buttonStyle(SubtlePressPillButtonStyle())
                            }

                            Button {
                                withAnimation(AppTheme.Motion.quick) {
                                    showVietnamese.toggle()
                                }
                            } label: {
                                Label(showVietnamese ? "Hide Vi" : "Meaning", systemImage: "character.book.closed")
                                    .font(AppTheme.FontStyle.control)
                            }
                            .buttonStyle(SubtlePressPillButtonStyle())
                        }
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

                    // Jump to Cross-Verb Partner Chip
                    if let target = targetPhrase {
                        let targetPalette = paletteResolver(target.verb)
                        Button(action: onJumpToPartner) {
                            HStack(spacing: 10) {
                                VerbPillBadge(verb: target.verb, palette: targetPalette, compact: true)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Jump to partner")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(targetPalette.text.opacity(0.8))
                                    Text(target.phrase)
                                        .font(AppTheme.FontStyle.sectionTitle)
                                        .foregroundStyle(targetPalette.text)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(targetPalette.solid)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                                    .fill(targetPalette.softBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                                    .stroke(targetPalette.border, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .background(AppTheme.pageBg)
        }
        .onChange(of: phrase.id) { _, _ in
            showVietnamese = false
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
            isHideMode: true,
            revealedIndices: isClause2Revealed ? [1] : [],
            paletteResolver: paletteResolver
        )
    }
}

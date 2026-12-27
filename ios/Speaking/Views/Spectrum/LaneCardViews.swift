import SwiftUI

// MARK: - Interactive Phrase Node Card (Used across all 3 Lane Shapes)

public struct PhraseNodeCard: View {
    public let phrase: PhraseItem
    public let palette: DomainPalette
    public let highlightState: CardHighlightState
    public let isMastered: Bool
    public var isUTurn: Bool = false
    public var compact: Bool = false
    public let onTap: () -> Void

    public var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: compact ? 5 : 6) {
                HStack(spacing: 6) {
                    Image(systemName: SafeSFSymbol.resolvedName(phrase.icon))
                        .font(.system(size: compact ? 11 : 12, weight: .semibold))
                        .foregroundStyle(palette.solid)
                        .frame(width: compact ? 22 : 24, height: compact ? 22 : 24)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                .fill(palette.softBg)
                        )

                    VerbPillBadge(verb: phrase.verb, palette: palette, compact: true)

                    Spacer(minLength: 2)

                    if highlightState == .linkedTarget {
                        Text("Target")
                            .font(.system(size: 9.5, weight: .heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(palette.solid))
                    } else if isUTurn {
                        Label("U-Turn", systemImage: "arrow.uturn.backward")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(DomainPalette.amber.text)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill(DomainPalette.amber.softBg)
                            )
                    } else if phrase.vIngTrap {
                        VIngTrapBadge()
                    }

                    if isMastered {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppTheme.success)
                            .accessibilityLabel("Mastered")
                    }
                }

                Text(phrase.phrase)
                    .font(.system(size: compact ? 13 : 13.5, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(phrase.nuanceTag)
                    .font(AppTheme.FontStyle.micro)
                    .foregroundStyle(AppTheme.textMuted)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(compact ? 10 : 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .fill(cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .stroke(cardBorderColor, lineWidth: cardBorderWidth)
            )
            .shadow(
                color: highlightState == .selected ? palette.solid.opacity(0.18) : .clear,
                radius: 8,
                y: 2
            )
            .opacity(highlightState == .dimmed ? 0.34 : 1.0)
            .scaleEffect(highlightState == .selected ? 1.01 : 1.0)
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(phrase.verb.rawValue) \(phrase.phrase), \(phrase.nuanceTag)")
    }

    private var cardBackground: Color {
        switch highlightState {
        case .selected: return palette.softBg
        case .linkedTarget: return AppTheme.selectedBg
        case .normal, .dimmed: return AppTheme.cardBg
        }
    }

    private var cardBorderColor: Color {
        switch highlightState {
        case .selected: return palette.solid
        case .linkedTarget: return palette.solid.opacity(0.85)
        case .normal, .dimmed: return AppTheme.border
        }
    }

    private var cardBorderWidth: CGFloat {
        switch highlightState {
        case .selected: return 2
        case .linkedTarget: return 1.5
        case .normal, .dimmed: return 1
        }
    }
}

// MARK: - Spectrum Lane Container (Renders Scale, Contrast, or Perspective)

public struct SpectrumLaneSectionView: View {
    public let lane: SpectrumLane
    public let dataset: MergedDataset
    public let matchedIds: Set<String>
    public let masteredIds: Set<String>
    public let store: SpectrumStore
    public let isExpanded: Bool
    public let paletteResolver: (VerbID) -> DomainPalette
    public let onToggleExpand: () -> Void
    public let onSelectPhrase: (String) -> Void

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onToggleExpand) {
                laneHeader
                    .padding(14)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(lane.title), \(lane.allReferencedPhraseIds.count) chunks")
            .accessibilityHint(isExpanded ? "Collapse section" : "Expand section")
            .accessibilityAddTraits(isExpanded ? [.isSelected] : [])

            if isExpanded {
                Rectangle()
                    .fill(AppTheme.divider)
                    .frame(height: 1)
                    .padding(.horizontal, 14)

                Group {
                    switch lane.shape {
                    case .scale:
                        scaleBody
                    case .contrast:
                        contrastBody
                    case .perspective:
                        perspectiveBody
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 14)
                .transition(.opacity)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .fill(AppTheme.cardBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .stroke(isExpanded ? AppTheme.activeBorder : AppTheme.border, lineWidth: 1)
        )
        .shadow(
            color: .black.opacity(isExpanded ? 0.06 : 0),
            radius: 8,
            y: 2
        )
    }

    private var laneHeader: some View {
        let totalCount = lane.allReferencedPhraseIds.count
        let matchedCount = lane.allReferencedPhraseIds.reduce(0) { $0 + (matchedIds.contains($1) ? 1 : 0) }
        let countLabel = store.filter.hasActivePhraseFilter ? "\(matchedCount)/\(totalCount)" : "\(totalCount)"

        return HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Label(lane.shape.shortLabel, systemImage: lane.shape.symbolName)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(shapePalette.text)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill(shapePalette.softBg)
                        )

                    Text(countLabel)
                        .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                        .foregroundStyle(AppTheme.textMuted)
                }

                Text(lane.title)
                    .font(AppTheme.FontStyle.cardTitle)
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text(lane.subtitle)
                    .font(AppTheme.FontStyle.caption)
                    .foregroundStyle(AppTheme.textMuted)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "chevron.down")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(isExpanded ? AppTheme.textPrimary : AppTheme.textSubtle)
                .rotationEffect(.degrees(isExpanded ? 0 : -90))
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .fill(isExpanded ? AppTheme.subtleBg : Color.clear)
                )
        }
    }

    private var shapePalette: DomainPalette {
        switch lane.shape {
        case .scale: return .blue
        case .contrast: return .orange
        case .perspective: return .teal
        }
    }

    // MARK: - 1. Scale Shape (Progression Track + Optional U-Turn)

    @ViewBuilder
    private var scaleBody: some View {
        let ids = lane.items ?? []
        let phrases = ids.compactMap { dataset.phraseMap[$0] }

        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(phrases.enumerated()), id: \.element.id) { idx, phrase in
                    PhraseNodeCard(
                        phrase: phrase,
                        palette: paletteResolver(phrase.verb),
                        highlightState: store.highlightState(for: phrase.id, in: dataset, matchedIds: matchedIds),
                        isMastered: masteredIds.contains(phrase.id),
                        isUTurn: lane.uturnId == phrase.id,
                        compact: true,
                        onTap: { onSelectPhrase(phrase.id) }
                    )
                    .frame(width: 196)
                    .id(phrase.id)

                    if idx < phrases.count - 1 {
                        let nextIsUTurn = lane.uturnId == phrases[idx + 1].id
                        Image(systemName: nextIsUTurn ? "arrow.uturn.backward" : "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(nextIsUTurn ? DomainPalette.amber.solid : AppTheme.textSubtle)
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - 2. Contrast Shape (Two Opposing Columns separated by ≠)

    @ViewBuilder
    private var contrastBody: some View {
        let leftPhrases = (lane.leftIds ?? []).compactMap { dataset.phraseMap[$0] }
        let rightPhrases = (lane.rightIds ?? []).compactMap { dataset.phraseMap[$0] }

        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                Text(lane.leftTitle ?? "Passive")
                    .font(AppTheme.FontStyle.microHeader)
                    .foregroundStyle(AppTheme.textMuted)
                    .textCase(.uppercase)
                    .lineLimit(2)

                ForEach(leftPhrases) { phrase in
                    PhraseNodeCard(
                        phrase: phrase,
                        palette: paletteResolver(phrase.verb),
                        highlightState: store.highlightState(for: phrase.id, in: dataset, matchedIds: matchedIds),
                        isMastered: masteredIds.contains(phrase.id),
                        compact: true,
                        onTap: { onSelectPhrase(phrase.id) }
                    )
                    .id(phrase.id)
                }
            }
            .frame(maxWidth: .infinity, alignment: .top)

            VStack(spacing: 4) {
                Text("≠")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(DomainPalette.orange.text)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(DomainPalette.orange.softBg))
                Rectangle()
                    .fill(AppTheme.divider)
                    .frame(width: 1)
                    .frame(maxHeight: .infinity)
            }
            .padding(.top, 18)

            VStack(alignment: .leading, spacing: 8) {
                Text(lane.rightTitle ?? "Active")
                    .font(AppTheme.FontStyle.microHeader)
                    .foregroundStyle(AppTheme.textMuted)
                    .textCase(.uppercase)
                    .lineLimit(2)

                ForEach(rightPhrases) { phrase in
                    PhraseNodeCard(
                        phrase: phrase,
                        palette: paletteResolver(phrase.verb),
                        highlightState: store.highlightState(for: phrase.id, in: dataset, matchedIds: matchedIds),
                        isMastered: masteredIds.contains(phrase.id),
                        compact: true,
                        onTap: { onSelectPhrase(phrase.id) }
                    )
                    .id(phrase.id)
                }
            }
            .frame(maxWidth: .infinity, alignment: .top)
        }
    }

    // MARK: - 3. Perspective Shape (Bidirectional ⇄ Pairs)

    @ViewBuilder
    private var perspectiveBody: some View {
        let pairs = lane.pairs ?? []
        VStack(spacing: 10) {
            ForEach(pairs) { pair in
                if let phraseA = dataset.phraseMap[pair.a],
                   let phraseB = dataset.phraseMap[pair.b] {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(pair.label)
                            .font(AppTheme.FontStyle.micro)
                            .foregroundStyle(DomainPalette.teal.text)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill(DomainPalette.teal.softBg)
                            )

                        HStack(spacing: 6) {
                            PhraseNodeCard(
                                phrase: phraseA,
                                palette: paletteResolver(phraseA.verb),
                                highlightState: store.highlightState(for: phraseA.id, in: dataset, matchedIds: matchedIds),
                                isMastered: masteredIds.contains(phraseA.id),
                                compact: true,
                                onTap: { onSelectPhrase(phraseA.id) }
                            )
                            .id(phraseA.id)

                            Text("⇄")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(DomainPalette.teal.solid)

                            PhraseNodeCard(
                                phrase: phraseB,
                                palette: paletteResolver(phraseB.verb),
                                highlightState: store.highlightState(for: phraseB.id, in: dataset, matchedIds: matchedIds),
                                isMastered: masteredIds.contains(phraseB.id),
                                compact: true,
                                onTap: { onSelectPhrase(phraseB.id) }
                            )
                            .id(phraseB.id)
                        }
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                            .fill(AppTheme.nestedBg)
                    )
                }
            }
        }
    }
}

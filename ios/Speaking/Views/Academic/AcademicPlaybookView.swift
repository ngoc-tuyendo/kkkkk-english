import SwiftUI

// MARK: - Academic Sub-Tab 1: Presentation & Q&A Playbook

public struct AcademicPlaybookView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts
    @Environment(ToastCenter.self) private var toast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Bindable public var store: AcademicStore

    public init(store: AcademicStore) {
        self.store = store
    }

    private enum ContextChoice: Hashable {
        case all
        case context(AcademicContext)
    }

    public var body: some View {
        let dataset = repository.dataset
        let formulas = store.filteredFormulas(in: dataset)

        VStack(spacing: 0) {
            filterRow(dataset: dataset)

            ResettableScrollView(trigger: "\(store.contextFilter?.rawValue ?? "all")-\(store.query)") {
                VStack(spacing: 12) {
                    if formulas.isEmpty {
                        EmptyDashedState(
                            icon: "book.closed",
                            title: "No matching scenarios",
                            subtitle: "Try clearing the filter or search query.",
                            ctaTitle: "Reset",
                            onCTA: {
                                store.contextFilter = nil
                                store.query = ""
                            }
                        )
                        .padding(.top, 24)
                    } else {
                        ForEach(formulas) { formula in
                            formulaCard(formula: formula, dataset: dataset)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 28)
                .frame(maxWidth: 960)
                .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - Context Filter + Recall & Vi Controls

    private func filterRow(dataset: MergedDataset) -> some View {
        let allFormulas = dataset.academic.formulas
        let presCount = allFormulas.filter { $0.context == .presentation }.count
        let qaCount = allFormulas.filter { $0.context == .qa }.count

        let items: [FilterPillItem<ContextChoice>] = [
            FilterPillItem(value: .all, label: "All", count: allFormulas.count),
            FilterPillItem(
                value: .context(.presentation),
                label: "Presentation",
                count: presCount,
                dotColor: AcademicContext.presentation.palette.dot
            ),
            FilterPillItem(
                value: .context(.qa),
                label: "Q&A",
                count: qaCount,
                dotColor: AcademicContext.qa.palette.dot
            )
        ]

        let binding = Binding<ContextChoice>(
            get: { store.contextFilter.map { .context($0) } ?? .all },
            set: { choice in
                switch choice {
                case .all: store.contextFilter = nil
                case .context(let ctx): store.contextFilter = ctx
                }
            }
        )

        return HStack(spacing: 8) {
            FilterPillStrip(selection: binding, items: items)

            Button {
                withAnimation(AppTheme.Motion.quick) {
                    store.playbookHideMode.toggle()
                    if !store.playbookHideMode {
                        store.revealedSlotsByExample = [:]
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: store.playbookHideMode ? "eye.slash" : "eye")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Recall")
                        .font(.system(size: 11.5, weight: .bold))
                }
                .foregroundStyle(store.playbookHideMode ? DomainPalette.violet.text : AppTheme.textMuted)
                .padding(.horizontal, 9)
                .frame(height: 30)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .fill(store.playbookHideMode ? DomainPalette.violet.softBg : AppTheme.cardBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .stroke(store.playbookHideMode ? DomainPalette.violet.border : AppTheme.border, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(AppTheme.Motion.quick) {
                    store.playbookShowVietnamese.toggle()
                }
            } label: {
                Text("Vi")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(store.playbookShowVietnamese ? AppTheme.accent : AppTheme.textMuted)
                    .padding(.horizontal, 9)
                    .frame(height: 30)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                            .fill(store.playbookShowVietnamese ? AppTheme.selectedBg : AppTheme.cardBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                            .stroke(store.playbookShowVietnamese ? AppTheme.selectedBorder.opacity(0.6) : AppTheme.border, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - Single-Focus Formula Accordion Card

    private func formulaCard(formula: AcademicFormula, dataset: MergedDataset) -> some View {
        let isExpanded = store.isFormulaExpanded(formula.id)
        let isMastered = repository.isAcademicMastered(formula.id)
        let ctxPalette = formula.context.palette

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                if reduceMotion {
                    store.toggleFormula(formula.id)
                } else {
                    withAnimation(AppTheme.Motion.spring) {
                        store.toggleFormula(formula.id)
                    }
                }
            } label: {
                HStack(spacing: 11) {
                    Image(systemName: SafeSFSymbol.resolvedName(formula.icon))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(ctxPalette.solid)
                        .frame(width: 34, height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .fill(ctxPalette.softBg)
                        )

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text("#\(formula.order)")
                                .font(.system(size: 10.5, weight: .heavy).monospacedDigit())
                                .foregroundStyle(ctxPalette.text)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(ctxPalette.softBg))

                            Text(formula.title)
                                .font(AppTheme.FontStyle.cardTitle)
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)

                            if isMastered {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(AppTheme.success)
                            }
                        }

                        Text(formula.subtitleVi)
                            .font(AppTheme.FontStyle.caption)
                            .foregroundStyle(AppTheme.textMuted)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text(formula.context.label)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(ctxPalette.text)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(ctxPalette.softBg))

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
                .padding(14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                Rectangle()
                    .fill(AppTheme.divider)
                    .frame(height: 1)
                    .padding(.horizontal, 14)

                VStack(alignment: .leading, spacing: 12) {
                    // Trigger & Formula Chips
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "sparkle")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(ctxPalette.solid)
                                .padding(.top, 2)
                            Text(formula.triggerVi)
                                .font(AppTheme.FontStyle.body)
                                .foregroundStyle(AppTheme.textBody)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        formulaGroupBadges(formula: formula, dataset: dataset)
                    }

                    // Examples with Active Recall + Tap-to-Swap
                    ForEach(formula.examples) { example in
                        exampleBlock(formula: formula, example: example, dataset: dataset)
                    }

                    // Bottom Formula Actions
                    HStack(spacing: 8) {
                        Button {
                            repository.toggleAcademicMastered(formula.id)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: isMastered ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 12, weight: .semibold))
                                Text(isMastered ? "Mastered" : "Mark Done")
                                    .font(AppTheme.FontStyle.control)
                            }
                            .foregroundStyle(isMastered ? DomainPalette.emerald.text : AppTheme.textBody)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .fill(isMastered ? DomainPalette.emerald.softBg : AppTheme.subtleBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .stroke(isMastered ? DomainPalette.emerald.border : AppTheme.border, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Button {
                            store.applyIntentFormulaToComposer(formula, in: dataset)
                            withAnimation(AppTheme.Motion.quick) {
                                store.subTab = .chunks
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "slider.horizontal.3")
                                    .font(.system(size: 11, weight: .semibold))
                                Text("Mix in Chunks")
                                    .font(AppTheme.FontStyle.control)
                            }
                        }
                        .buttonStyle(SubtlePressPillButtonStyle())
                    }
                }
                .padding(14)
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
        .shadow(color: .black.opacity(isExpanded ? 0.06 : 0), radius: 8, y: 2)
    }

    private func formulaGroupBadges(formula: AcademicFormula, dataset: MergedDataset) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(AcademicSlot.allCases) { slot in
                    let titles = formula.groupIds(for: slot)
                        .compactMap { dataset.academicGroupMap[$0]?.title }
                        .joined(separator: " / ")
                    HStack(spacing: 4) {
                        Text(slot.stepNumber)
                            .font(.system(size: 9.5, weight: .heavy).monospacedDigit())
                            .foregroundStyle(.white)
                            .frame(width: 15, height: 15)
                            .background(Circle().fill(slot.palette.solid))
                        Text(titles)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(slot.palette.text)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                            .fill(slot.palette.softBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                            .stroke(slot.palette.border, lineWidth: 1)
                    )

                    if slot != .closer {
                        Text("+")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(AppTheme.textSubtle)
                    }
                }
            }
        }
    }

    private func exampleBlock(
        formula: AcademicFormula,
        example: AcademicExample,
        dataset: MergedDataset
    ) -> some View {
        let resolved = store.resolvedExample(example, in: dataset)
        let revealed = store.revealedSlots(for: example.id)
        let utteranceId = "playbook-\(example.id)"
        let speaking = tts.isSpeaking && tts.activeUtteranceId == utteranceId

        return VStack(alignment: .leading, spacing: 10) {
            Text(
                AcademicStore.buildAttributedSentence(
                    fullSentence: resolved.fullEn,
                    openerSpan: resolved.openerSpan,
                    coreSpan: resolved.coreSpan,
                    closerSpan: resolved.closerSpan,
                    isHideMode: store.playbookHideMode,
                    revealedSlots: revealed,
                    revealBaseURL: "academic://reveal/\(example.id)"
                )
            )
            .font(.system(size: 15.5, weight: .regular))
            .lineSpacing(5)
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.openURL, OpenURLAction { url in
                if url.scheme == "academic",
                   url.host == "reveal",
                   url.pathComponents.count >= 3,
                   let slot = AcademicSlot(rawValue: url.pathComponents[2]) {
                    withAnimation(AppTheme.Motion.flip) {
                        store.toggleRevealSlot(slot, for: example.id)
                    }
                    return .handled
                }
                return .systemAction
            })

            if store.playbookShowVietnamese && !resolved.isSwapped {
                Text(example.fullVi)
                    .font(AppTheme.FontStyle.caption)
                    .foregroundStyle(AppTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Interactive Tap-to-Swap Slot Chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(AcademicSlot.allCases) { slot in
                        let activeId = store.activeChunkId(for: slot, example: example)
                        let chunk = dataset.academicChunkMap[activeId]
                        Button {
                            withAnimation(AppTheme.Motion.flip) {
                                store.cycleSwap(slot: slot, for: example, in: dataset)
                                store.revealAllSlots(for: example.id)
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 10, weight: .bold))
                                Text("\(slot.label): \(chunk?.template ?? "")")
                                    .font(.system(size: 11, weight: .semibold))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(slot.palette.text)
                            .padding(.horizontal, 8)
                            .frame(height: 26)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                    .fill(slot.palette.softBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                    .stroke(slot.palette.border, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .help("Tap to swap another \(slot.label.lowercased()) in the same group")
                    }

                    if resolved.isSwapped {
                        Button {
                            withAnimation(AppTheme.Motion.quick) {
                                store.resetSwaps(for: example.id)
                            }
                        } label: {
                            Text("Reset")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(AppTheme.danger)
                                .padding(.horizontal, 8)
                                .frame(height: 26)
                                .background(
                                    RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                        .fill(DomainPalette.rose.softBg)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Action Row: Speak, Pin, Copy, Recall Toggle
            HStack(spacing: 8) {
                IconActionButton(
                    systemName: speaking ? "stop.fill" : "speaker.wave.2.fill",
                    label: speaking ? "Stop" : "Listen",
                    isActive: speaking,
                    size: 30
                ) {
                    tts.speak(
                        text: resolved.fullEn,
                        rateMultiplier: repository.settings.ttsRate,
                        preferredVoiceId: repository.settings.preferredVoiceId,
                        utteranceId: utteranceId
                    )
                }

                IconActionButton(
                    systemName: "pin",
                    label: "Pin to Talk Sheet",
                    size: 30
                ) {
                    repository.pinAcademicCombo(
                        sentenceEn: resolved.fullEn,
                        note: formula.title,
                        openerId: resolved.openerId,
                        coreId: resolved.coreId,
                        closerId: resolved.closerId
                    )
                    toast.show("Pinned to Talk Sheet")
                }

                IconActionButton(
                    systemName: "doc.on.doc",
                    label: "Copy",
                    size: 30
                ) {
                    AcademicClipboard.copy(resolved.fullEn)
                    toast.show("Copied line")
                }

                Spacer()

                if store.playbookHideMode {
                    let allShown = revealed.count == AcademicSlot.allCases.count
                    Button {
                        withAnimation(AppTheme.Motion.flip) {
                            if allShown {
                                store.hideAllSlots(for: example.id)
                            } else {
                                store.revealAllSlots(for: example.id)
                            }
                        }
                    } label: {
                        Text(allShown ? "Hide" : "Reveal")
                            .font(AppTheme.FontStyle.control)
                    }
                    .buttonStyle(SubtlePressPillButtonStyle())
                }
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

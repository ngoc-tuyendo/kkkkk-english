import SwiftUI

// MARK: - Tab 2: Cross-Verb Flow Studio (spec.md §6.2)

public struct StudioTabView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Bindable public var engine: StudioEngine

    public init(engine: StudioEngine) {
        self.engine = engine
    }

    private enum StartVerbChoice: Hashable {
        case all
        case verb(VerbID)
    }

    private enum LogicChoice: Hashable {
        case all
        case logic(LogicType)
    }

    public var body: some View {
        let dataset = repository.dataset
        let pool = engine.pool(from: dataset)
        let current = engine.currentItem(from: dataset)

        VStack(spacing: 0) {
            headerBar(dataset: dataset)
            filterStrips(dataset: dataset)

            ResettableScrollView(trigger: "\(engine.mode.rawValue)-\(engine.startVerb?.rawValue ?? "all")-\(engine.logicFilter?.rawValue ?? "all")-\(engine.tierFilter ?? 0)") {
                VStack(spacing: 16) {
                    if let item = current {
                        focusStage(item: item, poolCount: pool.count, dataset: dataset)
                    } else {
                        EmptyDashedState(
                            icon: "shuffle.circle",
                            title: "No flows match filters",
                            subtitle: "Try clearing the start verb or logic filter.",
                            ctaTitle: "Reset",
                            onCTA: { engine.clearFilters() }
                        )
                        .padding(.top, 24)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
        }
        .onDisappear {
            tts.stop()
        }
    }

    // MARK: - Header & Mode Switcher

    private func headerBar(dataset: MergedDataset) -> some View {
        let progress = engine.masteryProgress(
            for: engine.mode,
            in: dataset,
            studioMasteredIds: repository.studioMasteredIds
        )

        return FrostedHeaderBar {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Text("Studio")
                        .font(AppTheme.FontStyle.pageTitle)
                        .foregroundStyle(AppTheme.textPrimary)

                    HeaderProgressBadge(
                        mastered: progress.mastered,
                        total: progress.total
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Studio \(engine.mode == .twoStop ? "2-Stop" : "3-Stop") progress")
                    .accessibilityValue("\(progress.mastered) of \(progress.total) mastered")
                    .help("\(progress.mastered) of \(progress.total) flows mastered")

                    Spacer()

                    Button {
                        withAnimation(AppTheme.Motion.quick) {
                            engine.tierFilter = (engine.tierFilter == 1) ? nil : 1
                        }
                    } label: {
                        Text("80/20")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(engine.tierFilter == 1 ? DomainPalette.blue.text : AppTheme.textMuted)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .fill(engine.tierFilter == 1 ? DomainPalette.blue.softBg : AppTheme.subtleBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .stroke(engine.tierFilter == 1 ? DomainPalette.blue.border : AppTheme.border, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }

                SegmentedPillControl(
                    selection: $engine.mode,
                    options: [
                        SegmentedPillOption(value: .twoStop, title: "2-Stop"),
                        SegmentedPillOption(value: .threeStop, title: "3-Stop")
                    ]
                )
            }
        }
    }

    // MARK: - Start Verb & Logic Filter Strips

    private func filterStrips(dataset: MergedDataset) -> some View {
        let verbItems: [FilterPillItem<StartVerbChoice>] = [
            FilterPillItem(value: .all, label: "All Verbs")
        ] + dataset.verbs.map { def in
            FilterPillItem(
                value: .verb(def.id),
                label: def.label,
                dotColor: def.palette.domainPalette.dot
            )
        }

        let verbBinding = Binding<StartVerbChoice>(
            get: { engine.startVerb.map { .verb($0) } ?? .all },
            set: {
                switch $0 {
                case .all: engine.startVerb = nil
                case .verb(let v): engine.startVerb = v
                }
            }
        )

        let logicItems: [FilterPillItem<LogicChoice>] = [
            FilterPillItem(value: .all, label: "All Logic")
        ] + LogicType.allCases.map { lt in
            FilterPillItem(value: .logic(lt), label: lt.shortLabel)
        }

        let logicBinding = Binding<LogicChoice>(
            get: { engine.logicFilter.map { .logic($0) } ?? .all },
            set: {
                switch $0 {
                case .all: engine.logicFilter = nil
                case .logic(let l): engine.logicFilter = l
                }
            }
        )

        return VStack(spacing: 6) {
            FilterPillStrip(selection: verbBinding, items: verbItems)
            FilterPillStrip(selection: logicBinding, items: logicItems)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.clear)
    }

    // MARK: - Focus Stage (Pipeline + Active Recall Sentence + Controls)

    private func focusStage(item: StudioCardItem, poolCount: Int, dataset: MergedDataset) -> some View {
        let isFlowMastered = repository.isStudioMastered(item.id)

        return VStack(spacing: 14) {
            // 1. Story Pipeline Nodes
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(item.title)
                        .font(AppTheme.FontStyle.cardTitle)
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if poolCount > 0 {
                        Text("\(min(engine.currentIndex + 1, poolCount))/\(poolCount)")
                            .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                            .foregroundStyle(AppTheme.textMuted)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(AppTheme.subtleBg))
                    }

                    MasteredToggleButton(
                        isMastered: isFlowMastered,
                        label: isFlowMastered ? "Unmark flow mastered" : "Mark flow mastered",
                        size: 32
                    ) {
                        withAnimation(AppTheme.Motion.quick) {
                            repository.toggleStudioMastered(item.id)
                        }
                    }

                    IconActionButton(
                        systemName: engine.isHideMode ? "eye.slash" : "eye",
                        label: engine.isHideMode ? "Recall" : "Open",
                        isActive: engine.isHideMode,
                        size: 32
                    ) {
                        withAnimation(AppTheme.Motion.quick) {
                            engine.isHideMode.toggle()
                        }
                    }
                }

                VStack(spacing: 8) {
                    ForEach(Array(item.nodes.enumerated()), id: \.offset) { idx, node in
                        pipelineStopRow(node: node, index: idx)

                        if idx < item.links.count {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.down")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(AppTheme.textSubtle)
                                LogicChipBadge(logic: item.links[idx])
                                Spacer()
                            }
                            .padding(.leading, 14)
                        }
                    }
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                    .fill(AppTheme.cardBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                    .stroke(isFlowMastered ? DomainPalette.emerald.border : AppTheme.border, lineWidth: 1)
            )

            // 2. Active Recall Sentence Card
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("ACTIVE RECALL")
                        .font(AppTheme.FontStyle.microHeader)
                        .foregroundStyle(AppTheme.textMuted)
                    Spacer()
                    if engine.isHideMode {
                        let allRevealed = engine.allHiddenStopsRevealed(nodeCount: item.nodes.count)
                        Button {
                            withAnimation(AppTheme.Motion.flip) {
                                if allRevealed {
                                    engine.hideAll()
                                } else {
                                    engine.revealAll(nodeCount: item.nodes.count)
                                }
                            }
                        } label: {
                            Text(allRevealed ? "Hide" : "Reveal")
                                .font(AppTheme.FontStyle.control)
                        }
                        .buttonStyle(SubtlePressPillButtonStyle())
                    }
                }

                Text(
                    StudioEngine.buildAttributedSentence(
                        fullSentence: item.fullEn,
                        spans: item.spans,
                        verbs: item.nodes.map(\.verb),
                        isHideMode: engine.isHideMode,
                        revealedIndices: engine.revealedIndices,
                        paletteResolver: repository.palette(for:)
                    )
                )
                .font(.system(size: 16, weight: .regular))
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
                .environment(\.openURL, OpenURLAction { url in
                    if url.scheme == "speaking",
                       url.host == "reveal",
                       let indexStr = url.pathComponents.last,
                       let idx = Int(indexStr) {
                        withAnimation(AppTheme.Motion.flip) {
                            engine.toggleReveal(index: idx)
                        }
                        return .handled
                    }
                    return .systemAction
                })

                if engine.showVietnamese {
                    Text(item.fullVi)
                        .font(AppTheme.FontStyle.body)
                        .foregroundStyle(AppTheme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .fill(AppTheme.nestedBg)
                        )
                        .transition(.opacity)
                }

                Rectangle()
                    .fill(AppTheme.divider)
                    .frame(height: 1)

                // Audio + Vietnamese Toggle
                HStack(spacing: 8) {
                    let utteranceId = "studio-\(item.id)"
                    let speaking = tts.isSpeaking && tts.activeUtteranceId == utteranceId

                    IconActionButton(
                        systemName: speaking ? "stop.fill" : "speaker.wave.2.fill",
                        label: speaking ? "Stop" : "Listen",
                        isActive: speaking,
                        size: 32
                    ) {
                        tts.speak(
                            text: item.fullEn,
                            rateMultiplier: repository.settings.ttsRate,
                            preferredVoiceId: repository.settings.preferredVoiceId,
                            utteranceId: utteranceId
                        )
                    }

                    Spacer()

                    Button {
                        withAnimation(AppTheme.Motion.quick) {
                            engine.showVietnamese.toggle()
                        }
                    } label: {
                        Text(engine.showVietnamese ? "Hide Vi" : "Vi")
                            .font(AppTheme.FontStyle.control)
                    }
                    .buttonStyle(SubtlePressPillButtonStyle())
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                    .fill(AppTheme.cardBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                    .stroke(AppTheme.border, lineWidth: 1)
            )

            // 3. Navigation & Shuffle Controls
            HStack(spacing: 10) {
                IconActionButton(
                    systemName: "chevron.left",
                    label: "Previous",
                    size: 40
                ) {
                    engine.step(by: -1, in: dataset, tts: tts)
                }
                .disabled(poolCount <= 1)

                PrimaryCTAButton(
                    title: engine.isShuffling ? "Shuffling..." : "Shuffle",
                    icon: "shuffle",
                    isDisabled: poolCount <= 1 || engine.isShuffling
                ) {
                    engine.shuffle(in: dataset, tts: tts, reduceMotion: reduceMotion)
                }

                IconActionButton(
                    systemName: "chevron.right",
                    label: "Next",
                    size: 40
                ) {
                    engine.step(by: 1, in: dataset, tts: tts)
                }
                .disabled(poolCount <= 1)
            }
        }
    }

    private func pipelineStopRow(node: PhraseItem, index: Int) -> some View {
        let palette = repository.palette(for: node.verb)
        let isHidden = index >= 1 && engine.isHideMode && !engine.revealedIndices.contains(index)

        return Button {
            guard index >= 1, engine.isHideMode else { return }
            withAnimation(AppTheme.Motion.flip) {
                engine.toggleReveal(index: index)
            }
        } label: {
            HStack(spacing: 10) {
                Text("\(index + 1)")
                    .font(.system(size: 11, weight: .heavy).monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(palette.solid))

                VerbPillBadge(verb: node.verb, palette: palette, compact: true)

                VStack(alignment: .leading, spacing: 2) {
                    if isHidden {
                        Text("Tap to reveal chunk...")
                            .font(AppTheme.FontStyle.sectionTitle)
                            .foregroundStyle(palette.text.opacity(0.85))
                        Text(node.nuanceTag)
                            .font(AppTheme.FontStyle.micro)
                            .foregroundStyle(AppTheme.textMuted)
                            .lineLimit(1)
                    } else {
                        Text(node.phrase)
                            .font(AppTheme.FontStyle.sectionTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)
                        Text(node.meaning)
                            .font(AppTheme.FontStyle.micro)
                            .foregroundStyle(AppTheme.textMuted)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if index >= 1 && engine.isHideMode {
                    Image(systemName: isHidden ? "eye" : "eye.slash")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.textMuted)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .fill(isHidden ? palette.softBg.opacity(0.6) : AppTheme.nestedBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .stroke(isHidden ? palette.border : AppTheme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

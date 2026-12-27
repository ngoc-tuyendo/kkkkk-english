import SwiftUI

// MARK: - Academic Sub-Tab 2: Live Drill (Q&A Simulator & 3-Step Slide Flow Sprint)

public struct AcademicDrillView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts
    @Environment(ToastCenter.self) private var toast

    @Bindable public var store: AcademicStore

    public init(store: AcademicStore) {
        self.store = store
    }

    public var body: some View {
        let dataset = repository.dataset

        VStack(spacing: 0) {
            HStack(spacing: 10) {
                SegmentedPillControl(
                    selection: $store.drillMode,
                    options: AcademicDrillMode.allCases.map {
                        SegmentedPillOption(value: $0, title: $0.title)
                    }
                )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            ResettableScrollView(trigger: "\(store.drillMode.rawValue)-\(store.qaIndex)-\(store.sprintIndex)") {
                VStack(spacing: 14) {
                    switch store.drillMode {
                    case .qaSim:
                        qaSimulatorStage(dataset: dataset)
                    case .slideSprint:
                        slideSprintStage(dataset: dataset)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 28)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
        }
        .onChange(of: store.drillMode) { _, _ in
            tts.stop()
            store.stopTimer()
        }
    }

    // MARK: - Mode 1: Q&A Simulator

    @ViewBuilder
    private func qaSimulatorStage(dataset: MergedDataset) -> some View {
        let needsPractice = repository.academicNeedsPracticeIds
        let pool = store.orderedQAPrompts(in: dataset, needsPracticeIds: needsPractice)

        if let prompt = store.currentQAPrompt(in: dataset, needsPracticeIds: needsPractice) {
            let formula = dataset.academicFormulaMap[prompt.formulaId]
            let isPriority = needsPractice.contains(prompt.id)
            let isSmooth = repository.isAcademicMastered(prompt.id)

            // Controls Strip: Difficulty + Beat Timer + Counter
            HStack(spacing: 8) {
                HStack(spacing: 3) {
                    ForEach(AcademicDrillDifficulty.allCases) { diff in
                        let active = store.drillDifficulty == diff
                        Button {
                            withAnimation(AppTheme.Motion.quick) {
                                store.drillDifficulty = diff
                            }
                        } label: {
                            Text(diff.title)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(active ? AppTheme.activePillText : AppTheme.textMuted)
                                .padding(.horizontal, 9)
                                .frame(height: 28)
                                .background(
                                    RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                        .fill(active ? AppTheme.activePillBg : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .fill(AppTheme.subtleBg)
                )

                Spacer()

                // Beat Timer Duration (Off / 5s / 8s)
                HStack(spacing: 3) {
                    ForEach([0, 5, 8], id: \.self) { sec in
                        let active = store.timerDuration == sec
                        Button {
                            store.setTimerDuration(sec)
                        } label: {
                            Text(sec == 0 ? "Off" : "\(sec)s")
                                .font(.system(size: 11, weight: .bold).monospacedDigit())
                                .foregroundStyle(active ? AppTheme.accent : AppTheme.textMuted)
                                .padding(.horizontal, 7)
                                .frame(height: 26)
                                .background(
                                    RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                        .fill(active ? AppTheme.selectedBg : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .fill(AppTheme.cardBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .stroke(AppTheme.border, lineWidth: 1)
                )

                Text("\(min(store.qaIndex + 1, pool.count))/\(pool.count)")
                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                    .foregroundStyle(AppTheme.textMuted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(AppTheme.subtleBg))
            }

            // Question Card (Reviewer / Audience asks aloud)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text(prompt.roleLabel.uppercased())
                        .font(.system(size: 10.5, weight: .heavy))
                        .foregroundStyle(DomainPalette.orange.text)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(DomainPalette.orange.softBg))

                    if isPriority {
                        Text("Needs Practice")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(DomainPalette.rose.text)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(DomainPalette.rose.softBg))
                    } else if isSmooth {
                        HStack(spacing: 3) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 10.5))
                            Text("Smooth")
                                .font(.system(size: 10.5, weight: .bold))
                        }
                        .foregroundStyle(DomainPalette.emerald.text)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(DomainPalette.emerald.softBg))
                    }

                    Spacer()

                    let qUtterance = "qa-q-\(prompt.id)"
                    let qSpeaking = tts.isSpeaking && tts.activeUtteranceId == qUtterance
                    IconActionButton(
                        systemName: qSpeaking ? "stop.fill" : "speaker.wave.2.fill",
                        label: qSpeaking ? "Stop" : "Hear Question",
                        isActive: qSpeaking,
                        size: 32
                    ) {
                        tts.speak(
                            text: prompt.questionEn,
                            rateMultiplier: repository.settings.ttsRate,
                            preferredVoiceId: repository.settings.preferredVoiceId,
                            utteranceId: qUtterance
                        )
                    }
                }

                Text("“\(prompt.questionEn)”")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)

                if store.showQAVietnamese {
                    Text(prompt.questionVi)
                        .font(AppTheme.FontStyle.caption)
                        .foregroundStyle(AppTheme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // Beat Countdown Strip (Train 2s Opener reflex!)
                if store.timerDuration > 0 {
                    VStack(spacing: 6) {
                        HStack {
                            HStack(spacing: 5) {
                                Image(systemName: "timer")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundStyle(store.remainingSeconds == 0 ? AppTheme.danger : AppTheme.accent)
                                Text(store.remainingSeconds == 0
                                     ? "Time's up — speak or reveal!"
                                     : "Think & fire your Opener in \(store.remainingSeconds)s")
                                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(store.remainingSeconds == 0 ? AppTheme.danger : AppTheme.textBody)
                            }

                            Spacer()

                            Button {
                                store.toggleTimer()
                            } label: {
                                Text(store.isTimerRunning ? "Pause" : "Start")
                                    .font(AppTheme.FontStyle.control)
                            }
                            .buttonStyle(SubtlePressPillButtonStyle())
                        }

                        FlatProgressBar(
                            value: Double(store.remainingSeconds) / Double(max(1, store.timerDuration)),
                            color: store.remainingSeconds <= 2 ? AppTheme.danger : AppTheme.accent,
                            height: 5
                        )
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                            .fill(AppTheme.nestedBg)
                    )
                }

                // Strategy Hint (Guided mode or Revealed)
                if let formula, (store.drillDifficulty == .guided || store.isQARevealed) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Text("STRATEGY")
                                .font(AppTheme.FontStyle.microHeader)
                                .foregroundStyle(AppTheme.textMuted)
                            Text("·")
                                .foregroundStyle(AppTheme.textSubtle)
                            Text(formula.title)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(AppTheme.textPrimary)
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(AcademicSlot.allCases) { slot in
                                    let label = formula.groupIds(for: slot)
                                        .compactMap { dataset.academicGroupMap[$0]?.title }
                                        .joined(separator: " / ")
                                    Text("\(slot.stepNumber). \(label)")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(slot.palette.text)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(
                                            RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                                .fill(slot.palette.softBg)
                                        )
                                }
                            }
                        }

                        Text(prompt.tipVi)
                            .font(AppTheme.FontStyle.caption)
                            .foregroundStyle(AppTheme.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(11)
                    .frame(maxWidth: .infinity, alignment: .leading)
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
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                    .fill(AppTheme.cardBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                    .stroke(AppTheme.border, lineWidth: 1)
            )

            // Model Answer Card (Reveal + Self-Rate)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("MODEL RESPONSE")
                        .font(AppTheme.FontStyle.microHeader)
                        .foregroundStyle(AppTheme.textMuted)
                    Spacer()
                    Button {
                        withAnimation(AppTheme.Motion.quick) {
                            store.showQAVietnamese.toggle()
                        }
                    } label: {
                        Text(store.showQAVietnamese ? "Hide Vi" : "Vi")
                            .font(AppTheme.FontStyle.control)
                    }
                    .buttonStyle(SubtlePressPillButtonStyle())
                }

                if store.isQARevealed {
                    Text(
                        AcademicStore.buildAttributedSentence(
                            fullSentence: prompt.modelAnswerEn,
                            openerSpan: prompt.openerSpan,
                            coreSpan: prompt.coreSpan,
                            closerSpan: prompt.closerSpan,
                            isHideMode: false,
                            revealedSlots: Set(AcademicSlot.allCases)
                        )
                    )
                    .font(.system(size: 16, weight: .regular))
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)

                    if store.showQAVietnamese {
                        Text(prompt.modelAnswerVi)
                            .font(AppTheme.FontStyle.body)
                            .foregroundStyle(AppTheme.textMuted)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .fill(AppTheme.nestedBg)
                            )
                    }

                    // Audio + Pin + Self-Rating
                    HStack(spacing: 8) {
                        let aUtterance = "qa-a-\(prompt.id)"
                        let aSpeaking = tts.isSpeaking && tts.activeUtteranceId == aUtterance
                        IconActionButton(
                            systemName: aSpeaking ? "stop.fill" : "speaker.wave.2.fill",
                            label: aSpeaking ? "Stop" : "Listen Answer",
                            isActive: aSpeaking,
                            size: 32
                        ) {
                            tts.speak(
                                text: prompt.modelAnswerEn,
                                rateMultiplier: repository.settings.ttsRate,
                                preferredVoiceId: repository.settings.preferredVoiceId,
                                utteranceId: aUtterance
                            )
                        }

                        IconActionButton(
                            systemName: "pin",
                            label: "Pin Answer",
                            size: 32
                        ) {
                            repository.pinAcademicCombo(
                                sentenceEn: prompt.modelAnswerEn,
                                note: "Q&A · \(formula?.title ?? prompt.roleLabel)"
                            )
                            toast.show("Pinned to Talk Sheet")
                        }

                        Spacer()

                        Button {
                            repository.markAcademicPrompt(prompt.id, needsPractice: true)
                            toast.show("Saved to practice again")
                            store.stepQA(by: 1, in: dataset, needsPracticeIds: repository.academicNeedsPracticeIds, tts: tts)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.counterclockwise")
                                    .font(.system(size: 11, weight: .bold))
                                Text("Again")
                                    .font(AppTheme.FontStyle.control)
                            }
                            .foregroundStyle(DomainPalette.amber.text)
                            .padding(.horizontal, 12)
                            .frame(height: 34)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .fill(DomainPalette.amber.softBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .stroke(DomainPalette.amber.border, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)

                        Button {
                            repository.markAcademicPrompt(prompt.id, needsPractice: false)
                            toast.show("Marked smooth")
                            store.stepQA(by: 1, in: dataset, needsPracticeIds: repository.academicNeedsPracticeIds, tts: tts)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                Text("Smooth")
                                    .font(AppTheme.FontStyle.control)
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .frame(height: 34)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .fill(AppTheme.success)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    Text("Speak your 3-part answer out loud first, then compare with the model phrasing.")
                        .font(AppTheme.FontStyle.body)
                        .foregroundStyle(AppTheme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)

                    PrimaryCTAButton(title: "Reveal Answer", icon: "eye.fill") {
                        store.stopTimer()
                        withAnimation(AppTheme.Motion.flip) {
                            store.isQARevealed = true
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
                    .stroke(AppTheme.border, lineWidth: 1)
            )

            // Bottom Navigation
            HStack(spacing: 10) {
                IconActionButton(systemName: "chevron.left", label: "Previous", size: 40) {
                    store.stepQA(by: -1, in: dataset, needsPracticeIds: needsPractice, tts: tts)
                }
                .disabled(pool.count <= 1)

                PrimaryCTAButton(title: "Shuffle Q&A", icon: "shuffle", isDisabled: pool.count <= 1) {
                    store.shuffleQA(in: dataset, needsPracticeIds: needsPractice, tts: tts)
                }

                IconActionButton(systemName: "chevron.right", label: "Next", size: 40) {
                    store.stepQA(by: 1, in: dataset, needsPracticeIds: needsPractice, tts: tts)
                }
                .disabled(pool.count <= 1)
            }
        } else {
            EmptyDashedState(
                icon: "bubble.left.and.exclamationmark.bubble.right",
                title: "No Q&A prompts",
                subtitle: "Add Q&A prompts to start practicing."
            )
        }
    }

    // MARK: - Mode 2: 3-Step Slide Flow Sprint

    @ViewBuilder
    private func slideSprintStage(dataset: MergedDataset) -> some View {
        let pool = store.filteredSprints(in: dataset)

        if let sprint = store.currentSprint(in: dataset) {
            let fullPitch = sprint.steps.map(\.lineEn).joined(separator: " ")
            let pitchUtterance = "sprint-all-\(sprint.id)"
            let speakingAll = tts.isSpeaking && tts.activeUtteranceId == pitchUtterance

            // Sprint Header Card
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(sprint.context.label.uppercased())
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(sprint.context.palette.text)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(sprint.context.palette.softBg))

                    Text("\(min(store.sprintIndex + 1, pool.count))/\(pool.count)")
                        .font(.system(size: 11, weight: .bold).monospacedDigit())
                        .foregroundStyle(AppTheme.textMuted)

                    Spacer()

                    IconActionButton(
                        systemName: store.sprintHideMode ? "eye.slash" : "eye",
                        label: store.sprintHideMode ? "Recall On" : "Open",
                        isActive: store.sprintHideMode,
                        size: 30
                    ) {
                        withAnimation(AppTheme.Motion.quick) {
                            store.sprintHideMode.toggle()
                        }
                    }

                    Button {
                        withAnimation(AppTheme.Motion.quick) {
                            store.showSprintVietnamese.toggle()
                        }
                    } label: {
                        Text(store.showSprintVietnamese ? "Hide Vi" : "Vi")
                            .font(AppTheme.FontStyle.control)
                    }
                    .buttonStyle(SubtlePressPillButtonStyle())
                }

                Text(sprint.title)
                    .font(AppTheme.FontStyle.cardTitle)
                    .foregroundStyle(AppTheme.textPrimary)

                Text(sprint.subtitleVi)
                    .font(AppTheme.FontStyle.caption)
                    .foregroundStyle(AppTheme.textMuted)

                HStack(spacing: 8) {
                    OutlineButton(
                        title: speakingAll ? "Stop Pitch" : "Listen Full Flow",
                        icon: speakingAll ? "stop.fill" : "speaker.wave.2.fill",
                        compact: true,
                        fullWidth: true
                    ) {
                        tts.speak(
                            text: fullPitch,
                            rateMultiplier: repository.settings.ttsRate,
                            preferredVoiceId: repository.settings.preferredVoiceId,
                            utteranceId: pitchUtterance
                        )
                    }

                    if store.sprintHideMode {
                        let allRevealed = store.revealedSprintSteps.count == sprint.steps.count
                        OutlineButton(
                            title: allRevealed ? "Hide All" : "Reveal All",
                            icon: allRevealed ? "eye.slash" : "eye",
                            compact: true
                        ) {
                            withAnimation(AppTheme.Motion.flip) {
                                if allRevealed {
                                    store.revealedSprintSteps = []
                                } else {
                                    store.revealedSprintSteps = Set(0..<sprint.steps.count)
                                }
                            }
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
                    .stroke(AppTheme.border, lineWidth: 1)
            )

            // 3 Connected Slide Steps
            VStack(spacing: 8) {
                ForEach(Array(sprint.steps.enumerated()), id: \.offset) { idx, step in
                    sprintStepCard(sprint: sprint, step: step, index: idx, dataset: dataset)

                    if idx < sprint.steps.count - 1 {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.down")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(AppTheme.textSubtle)
                            Text("Transition")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(AppTheme.textMuted)
                            Spacer()
                        }
                        .padding(.leading, 18)
                    }
                }
            }

            // Bottom Navigation
            HStack(spacing: 10) {
                IconActionButton(systemName: "chevron.left", label: "Previous", size: 40) {
                    store.stepSprint(by: -1, in: dataset, tts: tts)
                }
                .disabled(pool.count <= 1)

                PrimaryCTAButton(title: "Shuffle Sprint", icon: "shuffle", isDisabled: pool.count <= 1) {
                    store.shuffleSprint(in: dataset, tts: tts)
                }

                IconActionButton(systemName: "chevron.right", label: "Next", size: 40) {
                    store.stepSprint(by: 1, in: dataset, tts: tts)
                }
                .disabled(pool.count <= 1)
            }
        } else {
            EmptyDashedState(
                icon: "rectangle.on.rectangle.angled",
                title: "No slide sprints",
                subtitle: "Try clearing the filter."
            )
        }
    }

    private func sprintStepCard(
        sprint: AcademicFlowSprint,
        step: AcademicFlowStep,
        index: Int,
        dataset: MergedDataset
    ) -> some View {
        let formula = dataset.academicFormulaMap[step.formulaId]
        let isHidden = store.sprintHideMode && !store.revealedSprintSteps.contains(index)
        let utteranceId = "sprint-\(sprint.id)-\(index)"
        let speaking = tts.isSpeaking && tts.activeUtteranceId == utteranceId

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("\(index + 1)")
                    .font(.system(size: 11, weight: .heavy).monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(DomainPalette.forIndex(index).solid))

                Text(step.stageLabel)
                    .font(AppTheme.FontStyle.sectionTitle)
                    .foregroundStyle(AppTheme.textPrimary)

                if let formula {
                    Text(formula.title)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(formula.context.palette.text)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(formula.context.palette.softBg))
                        .lineLimit(1)
                }

                Spacer()

                IconActionButton(
                    systemName: speaking ? "stop.fill" : "speaker.wave.2.fill",
                    label: speaking ? "Stop" : "Listen",
                    isActive: speaking,
                    size: 28
                ) {
                    tts.speak(
                        text: step.lineEn,
                        rateMultiplier: repository.settings.ttsRate,
                        preferredVoiceId: repository.settings.preferredVoiceId,
                        utteranceId: utteranceId
                    )
                }
            }

            Button {
                guard store.sprintHideMode else { return }
                withAnimation(AppTheme.Motion.flip) {
                    store.toggleSprintStepReveal(index)
                }
            } label: {
                Text(
                    AcademicStore.buildAttributedSentence(
                        fullSentence: step.lineEn,
                        openerSpan: step.openerSpan,
                        coreSpan: step.coreSpan,
                        closerSpan: step.closerSpan,
                        isHideMode: isHidden,
                        revealedSlots: [],
                        hiddenSlots: [.core, .closer]
                    )
                )
                .font(.system(size: 15, weight: .regular))
                .lineSpacing(5)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(.plain)

            if store.showSprintVietnamese {
                Text(step.lineVi)
                    .font(AppTheme.FontStyle.caption)
                    .foregroundStyle(AppTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .fill(AppTheme.cardBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .stroke(isHidden ? AppTheme.selectedBorder.opacity(0.6) : AppTheme.border, lineWidth: 1)
        )
    }
}

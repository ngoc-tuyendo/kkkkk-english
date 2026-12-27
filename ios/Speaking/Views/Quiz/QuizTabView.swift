import SwiftUI

// MARK: - Tab 3: Reflex Quiz (12 Dynamic Questions/Session) (spec.md §6.2)

public struct QuizTabView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts

    @Bindable public var engine: QuizEngine

    public init(engine: QuizEngine) {
        self.engine = engine
    }

    public var body: some View {
        VStack(spacing: 0) {
            headerBar

            ResettableScrollView(trigger: "\(engine.currentIndex)-\(engine.completedResult != nil)") {
                VStack(spacing: 16) {
                    if let result = engine.completedResult {
                        summaryStage(result: result)
                    } else if let question = engine.currentQuestion {
                        questionStage(question: question)
                    } else {
                        EmptyDashedState(
                            icon: "bolt.circle",
                            title: "Ready for Reflex Quiz",
                            subtitle: "12 dynamic questions testing cross-verb flows and nuance traps.",
                            ctaTitle: "Start",
                            onCTA: { startSession() }
                        )
                        .padding(.top, 32)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 28)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear {
            if engine.questions.isEmpty && engine.completedResult == nil && !repository.dataset.phrases.isEmpty {
                startSession()
            }
        }
        .onDisappear {
            tts.stop()
        }
    }

    // MARK: - Header & Progress Bar

    private var headerBar: some View {
        FrostedHeaderBar {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Text("Quiz")
                        .font(AppTheme.FontStyle.pageTitle)
                        .foregroundStyle(AppTheme.textPrimary)

                    if !engine.questions.isEmpty && engine.completedResult == nil {
                        Text("\(engine.currentIndex + 1) / \(engine.questions.count)")
                            .font(.system(size: 12, weight: .bold).monospacedDigit())
                            .foregroundStyle(AppTheme.textBody)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(AppTheme.subtleBg))
                    }

                    if engine.currentStreak >= 1 && engine.completedResult == nil {
                        HStack(spacing: 3) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 11, weight: .bold))
                            Text("\(engine.currentStreak)")
                                .font(.system(size: 11.5, weight: .heavy).monospacedDigit())
                        }
                        .foregroundStyle(DomainPalette.orange.text)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(DomainPalette.orange.softBg))
                        .overlay(Capsule().stroke(DomainPalette.orange.border, lineWidth: 1))
                    }

                    Spacer()

                    Button {
                        engine.tierFilter = (engine.tierFilter == 1) ? nil : 1
                        startSession()
                    } label: {
                        Text(engine.tierFilter == 1 ? "80/20" : "All")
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

                    IconActionButton(
                        systemName: "arrow.clockwise",
                        label: "New Quiz",
                        size: 32
                    ) {
                        startSession()
                    }
                }

                FlatProgressBar(
                    value: engine.completedResult != nil ? 1.0 : engine.progressFraction,
                    color: AppTheme.accent,
                    height: 6
                )
            }
        }
    }

    // MARK: - Question Stage

    private func questionStage(question: QuizQuestion) -> some View {
        VStack(spacing: 14) {
            // Question Prompt Card
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    let kindPalette: DomainPalette = question.kind == .crossVerbCompletion ? .blue : .amber
                    Text(question.kind.badgeLabel)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(kindPalette.text)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(kindPalette.softBg))

                    LogicChipBadge(logic: question.logicType)

                    Spacer()

                    Button {
                        withAnimation(AppTheme.Motion.quick) {
                            engine.toggleHint()
                        }
                    } label: {
                        Label("Hint", systemImage: engine.showHintVi ? "lightbulb.fill" : "lightbulb")
                            .font(AppTheme.FontStyle.control)
                    }
                    .buttonStyle(SubtlePressPillButtonStyle())
                }

                Text(styledPrompt(question: question))
                    .font(.system(size: 17, weight: .medium))
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)

                if engine.showHintVi || engine.hasAnsweredCurrent {
                    Text(question.fullSentenceVi)
                        .font(AppTheme.FontStyle.caption)
                        .foregroundStyle(AppTheme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                    .fill(AppTheme.cardBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                    .stroke(AppTheme.border, lineWidth: 1)
            )

            // 4 Base-Form Options (>= 44pt touch target)
            VStack(spacing: 8) {
                ForEach(question.options) { option in
                    optionRow(option: option, question: question)
                }
            }

            // Instant Feedback Banner & Next CTA
            if engine.hasAnsweredCurrent {
                feedbackCard(question: question)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))

                PrimaryCTAButton(
                    title: engine.isLastQuestion ? "Finish" : "Next",
                    icon: engine.isLastQuestion ? "checkmark" : "arrow.right"
                ) {
                    if let result = engine.advance(tts: tts) {
                        repository.recordQuizResult(result)
                    }
                }
            }
        }
    }

    private func optionRow(option: QuizOption, question: QuizQuestion) -> some View {
        let answered = engine.hasAnsweredCurrent
        let isCorrect = option.id == question.correctPhrase.id
        let isSelected = option.id == engine.selectedOptionId
        let verbPalette = repository.palette(for: option.verb)

        let bg: Color = {
            guard answered else { return AppTheme.cardBg }
            if isCorrect { return DomainPalette.emerald.softBg }
            if isSelected { return DomainPalette.rose.softBg }
            return AppTheme.cardBg
        }()

        let border: Color = {
            guard answered else { return AppTheme.border }
            if isCorrect { return DomainPalette.emerald.solid }
            if isSelected { return DomainPalette.rose.solid }
            return AppTheme.border
        }()

        let opacity: Double = (answered && !isCorrect && !isSelected) ? 0.45 : 1.0

        return Button {
            withAnimation(AppTheme.Motion.quick) {
                _ = engine.submitAnswer(phraseId: option.id)
            }
        } label: {
            HStack(spacing: 10) {
                Circle()
                    .fill(verbPalette.dot)
                    .frame(width: 8, height: 8)

                Text(option.phrase)
                    .font(AppTheme.FontStyle.sectionTitle)
                    .foregroundStyle(AppTheme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if answered && isCorrect {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppTheme.success)
                } else if answered && isSelected {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppTheme.danger)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 46)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .fill(bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .stroke(border, lineWidth: (answered && (isCorrect || isSelected)) ? 1.5 : 1)
            )
            .opacity(opacity)
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(answered)
    }

    private func feedbackCard(question: QuizQuestion) -> some View {
        let isRight = engine.selectedOptionId == question.correctPhrase.id
        let tone: DomainPalette = isRight ? .emerald : .rose
        let utteranceId = "quiz-\(question.id)"
        let speaking = tts.isSpeaking && tts.activeUtteranceId == utteranceId

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: isRight ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(tone.solid)

                Text(isRight ? "Correct" : "Answer: \(question.correctPhrase.phrase)")
                    .font(AppTheme.FontStyle.sectionTitle)
                    .foregroundStyle(tone.text)

                Spacer()

                IconActionButton(
                    systemName: speaking ? "stop.fill" : "speaker.wave.2.fill",
                    label: speaking ? "Stop audio" : "Listen",
                    isActive: speaking,
                    size: 32
                ) {
                    tts.speak(
                        text: question.fullSentenceEn,
                        rateMultiplier: repository.settings.ttsRate,
                        preferredVoiceId: repository.settings.preferredVoiceId,
                        utteranceId: utteranceId
                    )
                }
            }

            Text(question.fullSentenceEn)
                .font(AppTheme.FontStyle.bodyMedium)
                .foregroundStyle(AppTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            if !question.trapNote.isEmpty {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(DomainPalette.amber.solid)
                        .padding(.top, 2)
                    Text(question.trapNote)
                        .font(AppTheme.FontStyle.caption)
                        .foregroundStyle(DomainPalette.amber.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .fill(DomainPalette.amber.softBg)
                )
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .fill(tone.softBg.opacity(0.65))
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .stroke(tone.border, lineWidth: 1)
        )
    }

    // MARK: - Summary Stage (CircularScoreGauge + Missed Review)

    private func summaryStage(result: QuizSessionResult) -> some View {
        VStack(spacing: 16) {
            VStack(spacing: 14) {
                CircularScoreGauge(
                    percent: result.percent,
                    size: 96,
                    lineWidth: 8,
                    subtitle: "Score"
                )

                HStack(spacing: 12) {
                    statTile(label: "Correct", value: "\(result.correctCount)/\(result.totalQuestions)")
                    statTile(label: "Best Streak", value: "\(result.bestStreak)")
                    statTile(label: "Missed", value: "\(result.missedRecords.count)")
                }

                PrimaryCTAButton(title: "New Quiz", icon: "arrow.clockwise") {
                    startSession()
                }
            }
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                    .fill(AppTheme.cardBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                    .stroke(AppTheme.border, lineWidth: 1)
            )

            if !result.missedRecords.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("MISSED REVIEW")
                        .font(AppTheme.FontStyle.microHeader)
                        .foregroundStyle(AppTheme.textMuted)

                    ForEach(result.missedRecords) { rec in
                        missedRow(record: rec)
                    }
                }
            }
        }
    }

    private func statTile(label: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 16, weight: .heavy).monospacedDigit())
                .foregroundStyle(AppTheme.textPrimary)
            Text(label)
                .font(AppTheme.FontStyle.micro)
                .foregroundStyle(AppTheme.textMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .fill(AppTheme.nestedBg)
        )
    }

    private func missedRow(record: QuizAnswerRecord) -> some View {
        let q = record.question
        let utteranceId = "missed-\(q.id)"
        let speaking = tts.isSpeaking && tts.activeUtteranceId == utteranceId
        let palette = repository.palette(for: q.correctPhrase.verb)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                VerbPillBadge(verb: q.correctPhrase.verb, palette: palette, compact: true)
                Text(q.correctPhrase.phrase)
                    .font(AppTheme.FontStyle.sectionTitle)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                IconActionButton(
                    systemName: speaking ? "stop.fill" : "speaker.wave.2.fill",
                    label: "Listen",
                    isActive: speaking,
                    size: 30
                ) {
                    tts.speak(
                        text: q.fullSentenceEn,
                        rateMultiplier: repository.settings.ttsRate,
                        preferredVoiceId: repository.settings.preferredVoiceId,
                        utteranceId: utteranceId
                    )
                }
            }

            Text(q.fullSentenceEn)
                .font(AppTheme.FontStyle.body)
                .foregroundStyle(AppTheme.textBody)
                .fixedSize(horizontal: false, vertical: true)

            Text(q.fullSentenceVi)
                .font(AppTheme.FontStyle.caption)
                .foregroundStyle(AppTheme.textMuted)
                .fixedSize(horizontal: false, vertical: true)

            if !q.trapNote.isEmpty {
                Text(q.trapNote)
                    .font(AppTheme.FontStyle.micro)
                    .foregroundStyle(DomainPalette.amber.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .fill(AppTheme.cardBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .stroke(DomainPalette.rose.border, lineWidth: 1)
        )
    }

    // MARK: - Helpers

    private func startSession() {
        tts.stop()
        engine.startNewSession(
            dataset: repository.dataset,
            masteredIds: repository.masteredIds,
            quizStats: repository.quizStats
        )
    }

    private func styledPrompt(question: QuizQuestion) -> AttributedString {
        let prompt = question.promptSentence
        var attributed = AttributedString(prompt)
        attributed.foregroundColor = AppTheme.textPrimary

        if let blankRange = attributed.range(of: "________") {
            attributed[blankRange].foregroundColor = AppTheme.accent
            attributed[blankRange].font = .system(size: 17, weight: .heavy)
        }

        if let anchor = question.highlightedAnchorSpan,
           let anchorVerb = question.anchorVerb,
           let anchorRange = attributed.range(of: anchor) {
            let palette = repository.palette(for: anchorVerb)
            attributed[anchorRange].foregroundColor = palette.text
            attributed[anchorRange].backgroundColor = palette.softBg
            attributed[anchorRange].font = .system(size: 16, weight: .bold)
        }

        return attributed
    }
}

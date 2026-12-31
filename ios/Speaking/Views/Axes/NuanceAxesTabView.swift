import SwiftUI

// MARK: - Tab: Nuance Axes (Horizontal Journey Tracks — extension.md)

public struct NuanceAxesTabView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Bindable public var store: NuanceAxesStore
    @State private var inspectorIdealHeight: CGFloat = 520

    public init(store: NuanceAxesStore) {
        self.store = store
    }

    private enum VerbSelection: Hashable {
        case all
        case verb(VerbID)
    }

    public var body: some View {
        let dataset = repository.dataset
        let axes = store.filteredAxes(in: dataset)

        VStack(spacing: 0) {
            headerBar(dataset: dataset)
            verbFilterBar(dataset: dataset)

            GeometryReader { geo in
                let isWide = geo.size.width >= 820

                HStack(spacing: 0) {
                    axesScrollList(axes: axes, dataset: dataset)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if isWide, let resolved = store.resolvedSelection(in: dataset) {
                        Rectangle()
                            .fill(AppTheme.border)
                            .frame(width: 1)

                        NuanceStopInspectorView(
                            axis: resolved.axis,
                            stopIndex: resolved.stopIndex,
                            stop: resolved.stop,
                            phrase: resolved.phrase,
                            dataset: dataset,
                            isMastered: repository.isMastered(resolved.phrase.id),
                            ttsRate: repository.settings.ttsRate,
                            preferredVoiceId: repository.settings.preferredVoiceId,
                            paletteResolver: repository.palette(for:),
                            onToggleMastered: {
                                withAnimation(AppTheme.Motion.quick) {
                                    repository.toggleMastered(resolved.phrase.id)
                                }
                            },
                            onSelectNeighbor: { neighborId in
                                withAnimation(AppTheme.Motion.spring) {
                                    store.selectStop(axisId: resolved.axis.id, phraseId: neighborId, tts: tts)
                                }
                            },
                            onClose: {
                                withAnimation(AppTheme.Motion.spring) {
                                    store.closeInspector(tts: tts)
                                }
                            }
                        )
                        .frame(width: 456)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                .sheet(
                    isPresented: Binding<Bool>(
                        get: { geo.size.width < 820 && store.selected != nil },
                        set: { isPresented in
                            if !isPresented {
                                store.closeInspector(tts: tts)
                            }
                        }
                    )
                ) {
                    if let resolved = store.resolvedSelection(in: dataset) {
                        let maxSheetHeight = max(440, geo.size.height - 48)
                        let fittedHeight = min(max(inspectorIdealHeight, 360), maxSheetHeight)

                        NuanceStopInspectorView(
                            axis: resolved.axis,
                            stopIndex: resolved.stopIndex,
                            stop: resolved.stop,
                            phrase: resolved.phrase,
                            dataset: dataset,
                            isMastered: repository.isMastered(resolved.phrase.id),
                            ttsRate: repository.settings.ttsRate,
                            preferredVoiceId: repository.settings.preferredVoiceId,
                            paletteResolver: repository.palette(for:),
                            onToggleMastered: {
                                withAnimation(AppTheme.Motion.quick) {
                                    repository.toggleMastered(resolved.phrase.id)
                                }
                            },
                            onSelectNeighbor: { neighborId in
                                withAnimation(AppTheme.Motion.quick) {
                                    store.selectStop(axisId: resolved.axis.id, phraseId: neighborId, tts: tts)
                                }
                            },
                            onClose: {
                                store.closeInspector(tts: tts)
                            },
                            onIdealHeightChange: { measured in
                                if abs(inspectorIdealHeight - measured) > 2 {
                                    withAnimation(AppTheme.Motion.quick) {
                                        inspectorIdealHeight = measured
                                    }
                                }
                            }
                        )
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
        .onDisappear {
            tts.stop()
        }
    }

    // MARK: - Header & Filter Strip

    private func headerBar(dataset: MergedDataset) -> some View {
        let progress = store.masteryProgress(in: dataset, masteredIds: repository.masteredIds)

        return FrostedHeaderBar {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Text("Nuance Axes")
                        .font(AppTheme.FontStyle.pageTitle)
                        .foregroundStyle(AppTheme.textPrimary)

                    HeaderProgressBadge(
                        mastered: progress.mastered,
                        total: progress.total
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Nuance Axes progress")
                    .accessibilityValue("\(progress.mastered) of \(progress.total) mastered")
                    .help("\(progress.mastered) of \(progress.total) mastered across Nuance Axes")

                    Spacer()

                    IconActionButton(
                        systemName: "magnifyingglass",
                        label: "Search",
                        isActive: store.isSearchVisible || !store.query.isEmpty
                    ) {
                        withAnimation(AppTheme.Motion.spring) {
                            store.isSearchVisible.toggle()
                            if !store.isSearchVisible {
                                store.query = ""
                            }
                        }
                    }
                }

                if store.isSearchVisible {
                    ExpandableSearchBar(
                        text: $store.query,
                        placeholder: "Search axis, phrase, nuance..."
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }

    private func verbFilterBar(dataset: MergedDataset) -> some View {
        var items: [FilterPillItem<VerbSelection>] = [
            FilterPillItem(value: .all, label: "All", count: dataset.axes.count)
        ]
        for def in dataset.verbs {
            let count = store.axisCount(for: def.id, in: dataset)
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

        let binding = Binding<VerbSelection>(
            get: { store.verbFilter.map { .verb($0) } ?? .all },
            set: { newValue in
                switch newValue {
                case .all: store.verbFilter = nil
                case .verb(let v): store.verbFilter = v
                }
            }
        )

        return HStack(spacing: 8) {
            FilterPillStrip(selection: binding, items: items)

            if store.hasActiveFilter {
                Button {
                    withAnimation(AppTheme.Motion.quick) {
                        store.clearFilters()
                    }
                } label: {
                    Text("Reset")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(AppTheme.danger)
                        .padding(.horizontal, 9)
                        .frame(height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .fill(DomainPalette.rose.softBg)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.clear)
    }

    // MARK: - Axes List

    private func axesScrollList(axes: [NuanceAxis], dataset: MergedDataset) -> some View {
        ResettableScrollView(trigger: "\(store.verbFilter?.rawValue ?? "all")-\(store.query)") {
            VStack(spacing: 14) {
                if axes.isEmpty {
                    EmptyDashedState(
                        icon: "arrow.left.and.right.circle",
                        title: "No matching axes",
                        subtitle: "Try clearing the verb filter or search term.",
                        ctaTitle: "Reset",
                        onCTA: { store.clearFilters() }
                    )
                    .padding(.top, 24)
                } else {
                    ForEach(axes) { axis in
                        axisCard(axis: axis, dataset: dataset)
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

    // MARK: - Single Horizontal Journey Axis Card

    private func axisCard(axis: NuanceAxis, dataset: MergedDataset) -> some View {
        let isExpanded = store.isAxisExpanded(axis.id)
        let masteredInAxis = axis.stops.filter { repository.isMastered($0.phraseId) }.count

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                if reduceMotion {
                    store.toggleAxis(axis.id)
                } else {
                    withAnimation(AppTheme.Motion.spring) {
                        store.toggleAxis(axis.id)
                    }
                }
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    // Title Row
                    HStack(spacing: 8) {
                        Text(axis.title)
                            .font(AppTheme.FontStyle.cardTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        Spacer()

                        if masteredInAxis > 0 {
                            HStack(spacing: 3) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(AppTheme.success)
                                Text("\(masteredInAxis)/\(axis.stops.count)")
                                    .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                                    .foregroundStyle(DomainPalette.emerald.text)
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(DomainPalette.emerald.softBg))
                        } else {
                            Text("\(axis.stops.count) stops")
                                .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                                .foregroundStyle(AppTheme.textMuted)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(AppTheme.subtleBg))
                        }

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

                    // Left Anchor ━━━━━━━━➔ Right Anchor Bar
                    HStack(spacing: 8) {
                        Text(axis.leftAnchor)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(AppTheme.textBody)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                    .fill(AppTheme.subtleBg)
                            )

                        HStack(spacing: 0) {
                            Rectangle()
                                .fill(
                                    LinearGradient(
                                        colors: [AppTheme.border, AppTheme.accent.opacity(0.6)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(height: 1.5)
                            Image(systemName: "arrowtriangle.right.fill")
                                .font(.system(size: 8))
                                .foregroundStyle(AppTheme.accent)
                        }
                        .frame(maxWidth: .infinity)

                        Text(axis.rightAnchor)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(AppTheme.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                    .fill(AppTheme.selectedBg)
                            )
                    }
                }
                .padding(14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(axis.title), \(axis.stops.count) stops")
            .accessibilityHint(isExpanded ? "Collapse axis" : "Expand axis")
            .accessibilityAddTraits(isExpanded ? [.isSelected] : [])

            if isExpanded {
                Rectangle()
                    .fill(AppTheme.divider)
                    .frame(height: 1)
                    .padding(.horizontal, 14)

                // Horizontal Journey of Minimalist Stop Cards connected by ➔
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(axis.stops.enumerated()), id: \.element.id) { idx, stop in
                            if let phrase = dataset.phraseMap[stop.phraseId] {
                                stopCard(axis: axis, stop: stop, phrase: phrase, dataset: dataset)

                                if idx < axis.stops.count - 1 {
                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(AppTheme.textSubtle)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 2)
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

    // Minimalist Stop Card: Icon + Verb Color + English Chunk + Short Vi + 2–3 Word Nuance Tag + Quick ✓
    private func stopCard(
        axis: NuanceAxis,
        stop: NuanceAxisStop,
        phrase: PhraseItem,
        dataset: MergedDataset
    ) -> some View {
        let palette = repository.palette(for: phrase.verb)
        let isSelected = store.selected == SelectedAxisStop(axisId: axis.id, phraseId: stop.phraseId)
        let matchesFilter = store.isStopHighlighted(stop, in: dataset)
        let isMastered = repository.isMastered(phrase.id)

        return Button {
            withAnimation(AppTheme.Motion.spring) {
                store.select(axisId: axis.id, phraseId: stop.phraseId, tts: tts)
            }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                // Fixed Verb Color Top Accent Bar
                Rectangle()
                    .fill(palette.solid)
                    .frame(height: 3)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: SafeSFSymbol.resolvedName(phrase.icon))
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(palette.solid)
                            .frame(width: 24, height: 24)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                    .fill(palette.softBg)
                            )

                        VerbPillBadge(verb: phrase.verb, palette: palette, compact: true)
                        Spacer(minLength: 26)
                    }

                    Text(phrase.phrase)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Text(stop.shortMeaning)
                        .font(AppTheme.FontStyle.caption)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)

                    Spacer(minLength: 2)

                    Text(stop.shortTag)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(palette.text)
                        .lineLimit(1)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill(palette.softBg)
                        )
                }
                .padding(11)
            }
            .frame(width: 178, height: 126, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .fill(isSelected ? palette.softBg.opacity(0.65) : AppTheme.nestedBg)
            )
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .stroke(isSelected ? palette.solid : palette.border.opacity(0.75), lineWidth: isSelected ? 2 : 1)
            )
            .shadow(color: isSelected ? palette.solid.opacity(0.18) : .clear, radius: 7, y: 2)
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            Button {
                withAnimation(AppTheme.Motion.quick) {
                    repository.toggleMastered(phrase.id)
                }
            } label: {
                Image(systemName: isMastered ? "checkmark.circle.fill" : "checkmark.circle")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isMastered ? AppTheme.success : AppTheme.textSubtle.opacity(0.75))
                    .frame(width: 26, height: 26)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(.top, 12)
            .padding(.trailing, 8)
            .accessibilityLabel(isMastered ? "Unmark \(phrase.phrase) mastered" : "Mark \(phrase.phrase) mastered")
            .help(isMastered ? "Unmark mastered" : "Mark mastered")
        }
        .opacity(matchesFilter ? 1.0 : 0.42)
        .accessibilityLabel("\(phrase.verb.rawValue) \(phrase.phrase), \(stop.shortMeaning), \(stop.shortTag)")
    }
}

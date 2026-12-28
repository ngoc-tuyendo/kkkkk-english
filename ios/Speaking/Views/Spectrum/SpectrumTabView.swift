import SwiftUI

// MARK: - Tab 1: Spectrum Board & Spotlight Inspector (spec.md §6.2)

public struct SpectrumTabView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts
    @Environment(ToastCenter.self) private var toast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Bindable public var store: SpectrumStore
    @State private var showMasteredSheet: Bool = false
    @State private var inspectorIdealHeight: CGFloat = 480

    public init(store: SpectrumStore) {
        self.store = store
    }

    private enum VerbFilterSelection: Hashable {
        case all
        case verb(VerbID)
    }

    public var body: some View {
        let dataset = repository.dataset
        let masteredIds = repository.masteredIds
        let matchedIds = store.matchingPhraseIds(in: dataset, masteredIds: masteredIds)
        let lanes = store.visibleLanes(in: dataset, masteredIds: masteredIds)

        VStack(spacing: 0) {
            headerBar(dataset: dataset)
            filterBar(dataset: dataset)

            GeometryReader { geo in
                let isWide = geo.size.width >= 820

                HStack(spacing: 0) {
                    lanesList(
                        lanes: lanes,
                        dataset: dataset,
                        matchedIds: matchedIds,
                        masteredIds: masteredIds
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if isWide, let selected = store.selectedPhrase(in: dataset) {
                        Rectangle()
                            .fill(AppTheme.border)
                            .frame(width: 1)

                        PhraseInspectorView(
                            phrase: selected,
                            targetPhrase: store.linkedTargetPhrase(in: dataset),
                            isMastered: repository.isMastered(selected.id),
                            ttsRate: repository.settings.ttsRate,
                            preferredVoiceId: repository.settings.preferredVoiceId,
                            paletteResolver: repository.palette(for:),
                            onToggleMastered: { repository.toggleMastered(selected.id) },
                            onClose: { store.closeInspector(tts: tts) }
                        )
                        .frame(width: 456)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                .sheet(
                    isPresented: Binding<Bool>(
                        get: {
                            geo.size.width < 820 && store.selectedPhrase(in: dataset) != nil
                        },
                        set: { isPresented in
                            if !isPresented {
                                store.closeInspector(tts: tts)
                            }
                        }
                    )
                ) {
                    if let selected = store.selectedPhrase(in: dataset) {
                        let maxSheetHeight = max(440, geo.size.height - 48)
                        let fittedHeight = min(max(inspectorIdealHeight, 340), maxSheetHeight)

                        PhraseInspectorView(
                            phrase: selected,
                            targetPhrase: store.linkedTargetPhrase(in: dataset),
                            isMastered: repository.isMastered(selected.id),
                            ttsRate: repository.settings.ttsRate,
                            preferredVoiceId: repository.settings.preferredVoiceId,
                            paletteResolver: repository.palette(for:),
                            onToggleMastered: { repository.toggleMastered(selected.id) },
                            onClose: { store.closeInspector(tts: tts) },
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
        .sheet(isPresented: $showMasteredSheet) {
            MasteredChunksSheetView(
                onSelectPhrase: { phraseId in
                    showMasteredSheet = false
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(220))
                        withAnimation(AppTheme.Motion.spring) {
                            store.focusPhrase(
                                phraseId,
                                in: repository.dataset,
                                masteredIds: repository.masteredIds,
                                tts: tts
                            )
                        }
                    }
                }
            )
            .environment(repository)
            .environment(tts)
            .environment(toast)
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .dismissOnOutsideClick()
        }
    }

    // MARK: - Header & Filters

    private func headerBar(dataset: MergedDataset) -> some View {
        FrostedHeaderBar {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Text("Spectrum")
                        .font(AppTheme.FontStyle.pageTitle)
                        .foregroundStyle(AppTheme.textPrimary)

                    Button {
                        showMasteredSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(AppTheme.success)
                            Text("\(repository.masteredCountInDataset)/\(dataset.phrases.count)")
                                .font(.system(size: 11.5, weight: .bold).monospacedDigit())
                                .foregroundStyle(
                                    repository.masteredCountInDataset > 0
                                        ? DomainPalette.emerald.text
                                        : AppTheme.textBody
                                )
                            Image(systemName: "chevron.right")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(
                                    repository.masteredCountInDataset > 0
                                        ? DomainPalette.emerald.text.opacity(0.75)
                                        : AppTheme.textSubtle
                                )
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(
                                repository.masteredCountInDataset > 0
                                    ? DomainPalette.emerald.softBg
                                    : AppTheme.subtleBg
                            )
                        )
                        .overlay(
                            Capsule().stroke(
                                repository.masteredCountInDataset > 0
                                    ? DomainPalette.emerald.border
                                    : Color.clear,
                                lineWidth: 1
                            )
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("View mastered chunks, \(repository.masteredCountInDataset) of \(dataset.phrases.count)")
                    .help("View mastered chunks")

                    Spacer()

                    IconActionButton(
                        systemName: "magnifyingglass",
                        label: "Search",
                        isActive: store.isSearchVisible || !store.filter.query.isEmpty
                    ) {
                        withAnimation(AppTheme.Motion.spring) {
                            store.isSearchVisible.toggle()
                            if !store.isSearchVisible {
                                store.filter.query = ""
                            }
                        }
                    }
                }

                if store.isSearchVisible {
                    ExpandableSearchBar(
                        text: $store.filter.query,
                        placeholder: "Search chunk, meaning, nuance..."
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }

    private func filterBar(dataset: MergedDataset) -> some View {
        let verbItems: [FilterPillItem<VerbFilterSelection>] = {
            var list: [FilterPillItem<VerbFilterSelection>] = [
                FilterPillItem(value: .all, label: "All", count: dataset.phrases.count)
            ]
            for def in dataset.verbs {
                let count = dataset.phrases.filter { $0.verb == def.id }.count
                if count > 0 {
                    list.append(
                        FilterPillItem(
                            value: .verb(def.id),
                            label: def.label,
                            count: count,
                            dotColor: def.palette.domainPalette.dot
                        )
                    )
                }
            }
            return list
        }()

        let verbSelectionBinding = Binding<VerbFilterSelection>(
            get: {
                if let v = store.filter.verb { return .verb(v) }
                return .all
            },
            set: { newValue in
                switch newValue {
                case .all: store.filter.verb = nil
                case .verb(let v): store.filter.verb = v
                }
            }
        )

        return VStack(spacing: 8) {
            FilterPillStrip(selection: verbSelectionBinding, items: verbItems)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    toggleChip(
                        label: "80/20",
                        isActive: store.filter.tier == 1,
                        tint: DomainPalette.blue
                    ) {
                        store.filter.tier = (store.filter.tier == 1) ? nil : 1
                    }

                    toggleChip(
                        label: "+V-ing",
                        isActive: store.filter.onlyVIngTrap,
                        tint: DomainPalette.amber
                    ) {
                        store.filter.onlyVIngTrap.toggle()
                    }

                    toggleChip(
                        label: "Mastered",
                        isActive: store.filter.onlyMastered,
                        tint: DomainPalette.emerald
                    ) {
                        store.filter.onlyMastered.toggle()
                    }

                    toggleChip(
                        label: "Unmastered",
                        isActive: store.filter.onlyUnmastered,
                        tint: DomainPalette.violet
                    ) {
                        store.filter.onlyUnmastered.toggle()
                    }

                    ForEach(LaneShape.allCases) { shape in
                        toggleChip(
                            label: shape.shortLabel,
                            isActive: store.filter.shape == shape,
                            tint: shapeTint(shape)
                        ) {
                            store.filter.shape = (store.filter.shape == shape) ? nil : shape
                        }
                    }

                    if store.filter.hasAnyFilter {
                        Button {
                            withAnimation(AppTheme.Motion.quick) {
                                store.clearAllFilters()
                            }
                        } label: {
                            Label("Reset", systemImage: "xmark")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppTheme.danger)
                                .padding(.horizontal, 9)
                                .frame(height: 28)
                                .background(
                                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                        .fill(DomainPalette.rose.softBg)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 2)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.clear)
    }

    private func toggleChip(
        label: String,
        isActive: Bool,
        tint: DomainPalette,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            withAnimation(AppTheme.Motion.quick) {
                action()
            }
        } label: {
            Text(label)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(isActive ? tint.text : AppTheme.textMuted)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .fill(isActive ? tint.softBg : AppTheme.cardBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .stroke(isActive ? tint.border : AppTheme.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private func shapeTint(_ shape: LaneShape) -> DomainPalette {
        switch shape {
        case .scale: return .blue
        case .contrast: return .orange
        case .perspective: return .teal
        }
    }

    // MARK: - Lanes List with Auto-Scroll-to-Top & Jump-to-Partner Scroll

    private func lanesList(
        lanes: [SpectrumLane],
        dataset: MergedDataset,
        matchedIds: Set<String>,
        masteredIds: Set<String>
    ) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 14) {
                    Color.clear
                        .frame(height: 1)
                        .id("spectrum_top_anchor")

                    if lanes.isEmpty {
                        EmptyDashedState(
                            icon: "line.3.horizontal.decrease.circle",
                            title: "No matching chunks",
                            subtitle: "Try clearing filters or broadening your search.",
                            ctaTitle: "Reset",
                            onCTA: { store.clearAllFilters() }
                        )
                        .padding(.top, 24)
                    } else {
                        ForEach(lanes) { lane in
                            SpectrumLaneSectionView(
                                lane: lane,
                                dataset: dataset,
                                matchedIds: matchedIds,
                                masteredIds: masteredIds,
                                store: store,
                                isExpanded: store.isLaneExpanded(lane.id),
                                paletteResolver: repository.palette(for:),
                                onToggleExpand: {
                                    if reduceMotion {
                                        store.toggleLane(lane.id)
                                    } else {
                                        withAnimation(AppTheme.Motion.spring) {
                                            store.toggleLane(lane.id)
                                        }
                                    }
                                },
                                onSelectPhrase: { pid in
                                    withAnimation(AppTheme.Motion.spring) {
                                        store.selectPhrase(pid, tts: tts)
                                    }
                                }
                            )
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 28)
                .frame(maxWidth: 960)
                .frame(maxWidth: .infinity)
            }
            .onChange(of: store.filter) { _, _ in
                withAnimation(AppTheme.Motion.quick) {
                    proxy.scrollTo("spectrum_top_anchor", anchor: .top)
                }
            }
            .onChange(of: store.scrollToPhraseId) { _, targetId in
                guard let targetId else { return }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(120))
                    withAnimation(AppTheme.Motion.spring) {
                        proxy.scrollTo(targetId, anchor: .center)
                    }
                    store.clearScrollTarget()
                }
            }
        }
    }
}

// MARK: - Mastered Chunks Review Sheet

private struct MasteredChunksSheetView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts
    @Environment(ToastCenter.self) private var toast
    @Environment(\.dismiss) private var dismiss

    let onSelectPhrase: (String) -> Void

    private enum VerbFilter: Hashable {
        case all
        case verb(VerbID)
    }

    @State private var selectedVerb: VerbFilter = .all

    private var allMasteredPhrases: [PhraseItem] {
        repository.dataset.phrases.filter { repository.isMastered($0.id) }
    }

    private var filteredMasteredPhrases: [PhraseItem] {
        switch selectedVerb {
        case .all:
            return allMasteredPhrases
        case .verb(let verb):
            return allMasteredPhrases.filter { $0.verb == verb }
        }
    }

    var body: some View {
        let totalCount = repository.dataset.phrases.count
        let masteredCount = allMasteredPhrases.count
        let progress = totalCount > 0 ? Double(masteredCount) / Double(totalCount) : 0

        VStack(spacing: 0) {
            FrostedHeaderBar {
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        Text("Mastered")
                            .font(AppTheme.FontStyle.pageTitle)
                            .foregroundStyle(AppTheme.textPrimary)

                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(AppTheme.success)
                            Text("\(masteredCount)/\(totalCount)")
                                .font(.system(size: 11.5, weight: .bold).monospacedDigit())
                                .foregroundStyle(DomainPalette.emerald.text)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(DomainPalette.emerald.softBg))

                        Spacer()

                        Button {
                            dismiss()
                        } label: {
                            Text("Done")
                                .font(AppTheme.FontStyle.control)
                                .foregroundStyle(AppTheme.accent)
                                .padding(.horizontal, 10)
                                .frame(height: 32)
                                .background(
                                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                        .fill(AppTheme.selectedBg)
                                )
                        }
                        .buttonStyle(.plain)
                    }

                    FlatProgressBar(value: progress, color: AppTheme.success, height: 5)
                }
            }

            if !allMasteredPhrases.isEmpty {
                verbFilterStrip
            }

            ScrollView {
                VStack(spacing: 10) {
                    if allMasteredPhrases.isEmpty {
                        EmptyDashedState(
                            icon: "checkmark.circle",
                            title: "No mastered chunks yet",
                            subtitle: "Open any chunk in Spectrum and tap the checkmark to track what you've mastered."
                        )
                        .padding(.top, 24)
                    } else if filteredMasteredPhrases.isEmpty {
                        EmptyDashedState(
                            icon: "line.3.horizontal.decrease.circle",
                            title: "No mastered chunks for this verb",
                            ctaTitle: "Show All",
                            onCTA: { selectedVerb = .all }
                        )
                        .padding(.top, 24)
                    } else {
                        ForEach(filteredMasteredPhrases) { phrase in
                            masteredRow(phrase: phrase)
                        }
                    }
                }
                .padding(16)
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, idealWidth: 480, minHeight: 520, idealHeight: 620)
        #endif
        .background(AppTheme.pageBg)
        .onDisappear {
            tts.stop()
        }
    }

    private var verbFilterStrip: some View {
        var items: [FilterPillItem<VerbFilter>] = [
            FilterPillItem(value: .all, label: "All", count: allMasteredPhrases.count)
        ]
        for def in repository.dataset.verbs {
            let count = allMasteredPhrases.filter { $0.verb == def.id }.count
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

        return FilterPillStrip(selection: $selectedVerb, items: items)
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 4)
    }

    private func masteredRow(phrase: PhraseItem) -> some View {
        let palette = repository.palette(for: phrase.verb)
        let utteranceId = "mastered-\(phrase.id)"
        let speaking = tts.isSpeaking && tts.activeUtteranceId == utteranceId

        return HStack(spacing: 10) {
            Button {
                onSelectPhrase(phrase.id)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: SafeSFSymbol.resolvedName(phrase.icon))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(palette.solid)
                        .frame(width: 30, height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .fill(palette.softBg)
                        )

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            VerbPillBadge(verb: phrase.verb, palette: palette, compact: true)
                            Text(phrase.phrase)
                                .font(AppTheme.FontStyle.sectionTitle)
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)
                        }

                        Text("\(phrase.nuanceTag) · \(phrase.meaning)")
                            .font(AppTheme.FontStyle.caption)
                            .foregroundStyle(AppTheme.textMuted)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            IconActionButton(
                systemName: speaking ? "stop.fill" : "speaker.wave.2.fill",
                label: speaking ? "Stop audio" : "Listen",
                isActive: speaking,
                size: 30
            ) {
                tts.speak(
                    text: phrase.example.fullSentenceEn,
                    rateMultiplier: repository.settings.ttsRate,
                    preferredVoiceId: repository.settings.preferredVoiceId,
                    utteranceId: utteranceId
                )
            }

            Button {
                withAnimation(AppTheme.Motion.quick) {
                    repository.toggleMastered(phrase.id)
                }
                toast.show(
                    "Unmarked '\(phrase.phrase)'",
                    undoLabel: "Undo",
                    onUndo: {
                        repository.toggleMastered(phrase.id)
                    }
                )
            } label: {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(AppTheme.success)
                    .frame(width: 30, height: 30)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                            .fill(DomainPalette.emerald.softBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                            .stroke(DomainPalette.emerald.border, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Unmark \(phrase.phrase)")
            .help("Unmark mastered")
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .fill(AppTheme.cardBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
    }
}

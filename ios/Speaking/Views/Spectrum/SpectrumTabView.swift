import SwiftUI

// MARK: - Tab 1: Spectrum Board & Spotlight Inspector (spec.md §6.2)

public struct SpectrumTabView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts

    @Bindable public var store: SpectrumStore
    public let onOpenSettings: () -> Void

    public init(store: SpectrumStore, onOpenSettings: @escaping () -> Void) {
        self.store = store
        self.onOpenSettings = onOpenSettings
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
                            isClause2Revealed: store.isClause2Revealed,
                            ttsRate: repository.settings.ttsRate,
                            preferredVoiceId: repository.settings.preferredVoiceId,
                            paletteResolver: repository.palette(for:),
                            onRevealClause2: { store.revealClause2() },
                            onToggleMastered: { repository.toggleMastered(selected.id) },
                            onJumpToPartner: {
                                store.jumpToPartner(in: dataset, masteredIds: masteredIds, tts: tts)
                            },
                            onClose: { store.closeInspector(tts: tts) }
                        )
                        .frame(width: 456)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                .sheet(
                    item: Binding<PhraseItem?>(
                        get: {
                            geo.size.width < 820 ? store.selectedPhrase(in: dataset) : nil
                        },
                        set: { newValue in
                            if newValue == nil {
                                store.closeInspector(tts: tts)
                            }
                        }
                    )
                ) { selected in
                    PhraseInspectorView(
                        phrase: selected,
                        targetPhrase: store.linkedTargetPhrase(in: dataset),
                        isMastered: repository.isMastered(selected.id),
                        isClause2Revealed: store.isClause2Revealed,
                        ttsRate: repository.settings.ttsRate,
                        preferredVoiceId: repository.settings.preferredVoiceId,
                        paletteResolver: repository.palette(for:),
                        onRevealClause2: { store.revealClause2() },
                        onToggleMastered: { repository.toggleMastered(selected.id) },
                        onJumpToPartner: {
                            store.jumpToPartner(in: dataset, masteredIds: masteredIds, tts: tts)
                        },
                        onClose: { store.closeInspector(tts: tts) }
                    )
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
                }
            }
        }
        .onDisappear {
            tts.stop()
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

                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(AppTheme.success)
                        Text("\(repository.masteredCountInDataset)/\(dataset.phrases.count)")
                            .font(.system(size: 11.5, weight: .bold).monospacedDigit())
                            .foregroundStyle(AppTheme.textBody)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(AppTheme.subtleBg))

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

                    IconActionButton(
                        systemName: "gearshape",
                        label: "Settings",
                        action: onOpenSettings
                    )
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
                        label: "Unmastered",
                        isActive: store.filter.onlyUnmastered,
                        tint: DomainPalette.emerald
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
        .background(AppTheme.pageBg)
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
                                paletteResolver: repository.palette(for:),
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

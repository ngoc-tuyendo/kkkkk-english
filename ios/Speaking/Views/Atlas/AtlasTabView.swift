import SwiftUI

// MARK: - Tab 1: Visual Atlas Hub (3 Separate Visual Styles: Scenes · Forces · Storyboards)

public struct AtlasTabView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts
    @Environment(ToastCenter.self) private var toast

    @Bindable public var store: VisualAtlasStore
    @State private var sprintIdealHeight: CGFloat = 480

    public init(store: VisualAtlasStore) {
        self.store = store
    }

    private var thinkInEnglish: Bool {
        repository.settings.atlasThinkInEnglish
    }

    public var body: some View {
        let dataset = repository.dataset
        let visuals = dataset.visuals

        GeometryReader { geo in
            VStack(spacing: 0) {
                headerBar(dataset: dataset)

                if visuals.isEmpty {
                    EmptyDashedState(
                        icon: "sparkles.rectangle.stack",
                        title: "No visual atlas loaded",
                        subtitle: "Reload seed data to explore Scenes, Forces, and Storyboards."
                    )
                    .padding(20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Group {
                        switch store.subTab {
                        case .scenes:
                            AtlasScenesView(store: store, thinkInEnglish: thinkInEnglish)
                        case .forces:
                            AtlasForcesView(store: store, thinkInEnglish: thinkInEnglish)
                        case .storyboards:
                            AtlasStoryboardsView(store: store, thinkInEnglish: thinkInEnglish)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .onChange(of: store.subTab) { _, _ in
                tts.stop()
            }
            .onDisappear {
                tts.stop()
            }
            #if os(iOS)
            .fullScreenCover(
                isPresented: Binding<Bool>(
                    get: { store.activeSprint != nil },
                    set: { if !$0 { store.closeSprint(tts: tts) } }
                )
            ) {
                VisualReflexSprintModal(store: store, thinkInEnglish: thinkInEnglish)
                    .environment(repository)
                    .environment(tts)
                    .environment(toast)
            }
            #else
            .sheet(
                isPresented: Binding<Bool>(
                    get: { store.activeSprint != nil },
                    set: { if !$0 { store.closeSprint(tts: tts) } }
                )
            ) {
                let sheetWidth = min(max(geo.size.width - 32, 340), 560)
                let maxSheetHeight = min(max(460, geo.size.height - 20), 680)
                let fittedHeight = min(max(sprintIdealHeight, 380), maxSheetHeight)

                VisualReflexSprintModal(
                    store: store,
                    thinkInEnglish: thinkInEnglish,
                    onIdealHeightChange: { measured in
                        if abs(sprintIdealHeight - measured) > 2 {
                            withAnimation(AppTheme.Motion.quick) {
                                sprintIdealHeight = measured
                            }
                        }
                    }
                )
                .environment(repository)
                .environment(tts)
                .environment(toast)
                .responsiveInspectorSheet(width: sheetWidth, height: fittedHeight)
            }
            #endif
        }
    }

    // MARK: - Sticky Frosted Header (Progress Gauge + Search + Sprint CTA + 3-Tab Segmented Control)

    private func headerBar(dataset: MergedDataset) -> some View {
        let scenesCount = store.tierFilteredScenes(in: dataset).count
        let forcesCount = store.tierFilteredForceBoards(in: dataset).count
        let storyboardsCount = store.tierFilteredStoryboards(in: dataset).count
        let progress = store.masteryProgress(for: store.subTab, in: dataset, masteredIds: repository.masteredIds)

        return FrostedHeaderBar {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Text("Atlas")
                        .font(AppTheme.FontStyle.pageTitle)
                        .foregroundStyle(AppTheme.textPrimary)

                    HeaderProgressBadge(
                        mastered: progress.mastered,
                        total: progress.total
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(store.subTab.title) progress")
                    .accessibilityValue("\(progress.mastered) of \(progress.total) mastered, \(Int(progress.percent.rounded())) percent")
                    .help("\(progress.mastered) of \(progress.total) mastered in \(store.subTab.title)")

                    Spacer()

                    // Inline 80/20 Tier 1 filter toggle (mirrors Studio & Spectrum)
                    Button {
                        withAnimation(AppTheme.Motion.quick) {
                            store.tierFilter = (store.tierFilter == 1) ? nil : 1
                        }
                    } label: {
                        Text("80/20")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(store.tierFilter == 1 ? DomainPalette.blue.text : AppTheme.textMuted)
                            .padding(.horizontal, 9)
                            .frame(height: 32)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .fill(store.tierFilter == 1 ? DomainPalette.blue.softBg : AppTheme.subtleBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .stroke(store.tierFilter == 1 ? DomainPalette.blue.border : AppTheme.border, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Filter 80/20 core chunks")
                    .accessibilityValue(store.tierFilter == 1 ? "On" : "Off")
                    .help(store.tierFilter == 1 ? "Showing 80/20 core chunks (Tier 1)" : "Filter to 80/20 core chunks (Tier 1)")

                    // Search toggle
                    IconActionButton(
                        systemName: "magnifyingglass",
                        label: "Search Atlas",
                        isActive: store.isSearchVisible || !store.query.isEmpty,
                        size: 32
                    ) {
                        withAnimation(AppTheme.Motion.spring) {
                            store.isSearchVisible.toggle()
                            if !store.isSearchVisible {
                                store.query = ""
                            }
                        }
                    }

                    // Pure Style-Matched Visual Reflex Sprint CTA
                    Button {
                        store.startSprint(for: store.subTab, in: dataset, tts: tts)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 11, weight: .bold))
                            Text("Sprint")
                                .font(.system(size: 11.5, weight: .bold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(AppTheme.primaryCtaText)
                        .padding(.horizontal, 11)
                        .frame(height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .fill(AppTheme.primaryCtaBg)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Start \(store.subTab.sprintTitle)")
                    .help(store.subTab.sprintTitle)
                }

                SegmentedPillControl(
                    selection: $store.subTab,
                    options: [
                        SegmentedPillOption(
                            value: .scenes,
                            title: "Scenes",
                            badge: scenesCount > 0 ? "\(scenesCount)" : nil
                        ),
                        SegmentedPillOption(
                            value: .forces,
                            title: "Forces",
                            badge: forcesCount > 0 ? "\(forcesCount)" : nil
                        ),
                        SegmentedPillOption(
                            value: .storyboards,
                            title: "Storyboards",
                            badge: storyboardsCount > 0 ? "\(storyboardsCount)" : nil
                        )
                    ]
                )

                if store.isSearchVisible {
                    ExpandableSearchBar(
                        text: $store.query,
                        placeholder: "Search chunk, verb, scene, story..."
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }
}

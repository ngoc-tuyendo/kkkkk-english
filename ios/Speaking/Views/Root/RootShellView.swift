import SwiftUI

// MARK: - Root App Shell (UnifiedBottomBar + Preserved Tabs + Double-Tap-to-Root + Global Toast)

public enum AppTab: String, CaseIterable, Hashable, Sendable {
    case atlas
    case spectrum
    case axes
    case studio
    case academic
}

public struct RootShellView: View {
    @State private var repository: AppRepository
    @State private var tts: TTSService
    @State private var toast: ToastCenter

    @State private var atlasStore: VisualAtlasStore
    @State private var spectrumStore: SpectrumStore
    @State private var axesStore: NuanceAxesStore
    @State private var studioEngine: StudioEngine
    @State private var academicStore: AcademicStore

    @State private var selectedTab: AppTab = .atlas
    @State private var lastTabTapTime: Date = .distantPast
    @State private var showSettingsSheet: Bool = false

    public init(
        repository: AppRepository = AppRepository(),
        tts: TTSService = TTSService(),
        toast: ToastCenter = ToastCenter()
    ) {
        let defaultTier = repository.settings.defaultTierFilter
        self._repository = State(initialValue: repository)
        self._tts = State(initialValue: tts)
        self._toast = State(initialValue: toast)
        self._atlasStore = State(initialValue: VisualAtlasStore(defaultTierFilter: defaultTier))
        self._spectrumStore = State(initialValue: SpectrumStore(defaultTierFilter: defaultTier))
        self._axesStore = State(initialValue: NuanceAxesStore())
        self._studioEngine = State(initialValue: StudioEngine(defaultTierFilter: defaultTier))
        self._academicStore = State(initialValue: AcademicStore())
    }

    public var body: some View {
        ZStack(alignment: .bottom) {
            AppBackgroundView()

            if repository.isLoading {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Loading...")
                        .font(AppTheme.FontStyle.caption)
                        .foregroundStyle(AppTheme.textMuted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = repository.loadError {
                VStack {
                    ErrorRetryCard(
                        title: "Failed to Load Data",
                        message: error,
                        onRetry: { repository.loadAll() }
                    )
                    .padding(20)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 0) {
                    // Preserved Tab State Container
                    ZStack {
                        AtlasTabView(store: atlasStore)
                        .opacity(selectedTab == .atlas ? 1 : 0)
                        .allowsHitTesting(selectedTab == .atlas)
                        .accessibilityHidden(selectedTab != .atlas)

                        SpectrumTabView(store: spectrumStore)
                        .opacity(selectedTab == .spectrum ? 1 : 0)
                        .allowsHitTesting(selectedTab == .spectrum)
                        .accessibilityHidden(selectedTab != .spectrum)

                        NuanceAxesTabView(store: axesStore)
                        .opacity(selectedTab == .axes ? 1 : 0)
                        .allowsHitTesting(selectedTab == .axes)
                        .accessibilityHidden(selectedTab != .axes)

                        StudioTabView(engine: studioEngine)
                            .opacity(selectedTab == .studio ? 1 : 0)
                            .allowsHitTesting(selectedTab == .studio)
                            .accessibilityHidden(selectedTab != .studio)

                        AcademicTabView(store: academicStore)
                            .opacity(selectedTab == .academic ? 1 : 0)
                            .allowsHitTesting(selectedTab == .academic)
                            .accessibilityHidden(selectedTab != .academic)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    UnifiedBottomBar(
                        selectedTab: selectedTab,
                        tabs: [
                            BottomBarTabItem(
                                tab: .atlas,
                                label: "Atlas",
                                icon: "sparkles.rectangle.stack",
                                activeIcon: "sparkles.rectangle.stack.fill"
                            ),
                            BottomBarTabItem(
                                tab: .spectrum,
                                label: "Spectrum",
                                icon: "square.grid.2x2",
                                activeIcon: "square.grid.2x2.fill"
                            ),
                            BottomBarTabItem(
                                tab: .axes,
                                label: "Nuance Axes",
                                icon: "arrow.left.and.right.circle",
                                activeIcon: "arrow.left.and.right.circle.fill"
                            ),
                            BottomBarTabItem(
                                tab: .studio,
                                label: "Studio",
                                icon: "shuffle.circle",
                                activeIcon: "shuffle.circle.fill"
                            ),
                            BottomBarTabItem(
                                tab: .academic,
                                label: "Academic",
                                icon: "graduationcap",
                                activeIcon: "graduationcap.fill",
                                badgeCount: repository.academicNeedsPracticeIds.count
                            )
                        ],
                        onSelectTab: handleTabSelect,
                        onOpenSettings: { showSettingsSheet = true }
                    )
                }
            }

            // Global Toast Layer (z-50, sits cleanly above UnifiedBottomBar)
            ToastOverlay()
                .padding(.bottom, 66)
                .zIndex(50)
        }
        .environment(repository)
        .environment(tts)
        .environment(toast)
        .preferredColorScheme(repository.settings.themeMode.colorScheme)
        .onChange(of: repository.settings.defaultTierFilter) { _, newTier in
            withAnimation(AppTheme.Motion.quick) {
                atlasStore.tierFilter = newTier
                spectrumStore.filter.tier = newTier
                studioEngine.tierFilter = newTier
            }
        }
        .sheet(isPresented: $showSettingsSheet) {
            SettingsModalView()
                .environment(repository)
                .environment(tts)
                .environment(toast)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .dismissOnOutsideClick()
        }
    }

    // MARK: - Preserved Tab State + Double-Tap-to-Root (<= 0.45s)

    private func handleTabSelect(_ tab: AppTab) {
        let now = Date()
        if selectedTab == tab {
            if now.timeIntervalSince(lastTabTapTime) <= 0.45 {
                resetTabToRoot(tab)
            }
            lastTabTapTime = now
            return
        }
        tts.stop()
        withAnimation(AppTheme.Motion.quick) {
            selectedTab = tab
        }
        lastTabTapTime = now
    }

    private func resetTabToRoot(_ tab: AppTab) {
        switch tab {
        case .atlas:
            atlasStore.resetToRoot(tts: tts, defaultTierFilter: repository.settings.defaultTierFilter)
        case .spectrum:
            spectrumStore.resetToRoot(tts: tts)
        case .axes:
            axesStore.resetToRoot(tts: tts)
        case .studio:
            studioEngine.clearFilters()
        case .academic:
            academicStore.resetToRoot(tts: tts)
        }
    }
}

import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// MARK: - Tab 5: Academic Speaking & Q&A Hub

public struct AcademicTabView: View {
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
            headerBar(dataset: dataset)

            if dataset.academic.isEmpty {
                EmptyDashedState(
                    icon: "graduationcap",
                    title: "No academic pack loaded",
                    subtitle: "Import an academic pack or reload seed data to start practicing."
                )
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Group {
                    switch store.subTab {
                    case .playbook:
                        AcademicPlaybookView(store: store)
                    case .drill:
                        AcademicDrillView(store: store)
                    case .chunks:
                        AcademicComposerView(store: store)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear {
            store.ensureDefaultComposerSelection(in: dataset)
        }
        .onDisappear {
            tts.stop()
            store.stopTimer()
        }
        .sheet(isPresented: $store.showPinnedSheet) {
            PinnedTalkSheetView()
                .environment(repository)
                .environment(tts)
                .environment(toast)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .dismissOnOutsideClick()
        }
    }

    // MARK: - Sticky Frosted Header

    private func headerBar(dataset: MergedDataset) -> some View {
        let pinnedCount = repository.pinnedAcademicCombos.count
        let showSearchButton = store.subTab != .drill

        return FrostedHeaderBar {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Text("Academic")
                        .font(AppTheme.FontStyle.pageTitle)
                        .foregroundStyle(AppTheme.textPrimary)

                    Text("\(dataset.academic.formulas.count) plays · \(dataset.academic.chunks.count) chunks")
                        .font(.system(size: 11, weight: .bold).monospacedDigit())
                        .foregroundStyle(AppTheme.textMuted)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(AppTheme.subtleBg))
                        .lineLimit(1)

                    Spacer()

                    // Talk Cheat Sheet (Pinned Combos) trigger
                    Button {
                        store.showPinnedSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: pinnedCount > 0 ? "pin.fill" : "pin")
                                .font(.system(size: 12, weight: .semibold))
                            if pinnedCount > 0 {
                                Text("\(pinnedCount)")
                                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                            }
                        }
                        .foregroundStyle(pinnedCount > 0 ? AppTheme.accent : AppTheme.textMuted)
                        .padding(.horizontal, pinnedCount > 0 ? 9 : 0)
                        .frame(minWidth: 34, minHeight: 34)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .fill(pinnedCount > 0 ? AppTheme.selectedBg : AppTheme.subtleBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .stroke(pinnedCount > 0 ? AppTheme.selectedBorder.opacity(0.6) : AppTheme.border.opacity(0.7), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Talk Sheet (\(pinnedCount) pinned)")
                    .help("Talk Cheat Sheet")

                    if showSearchButton {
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
                }

                SegmentedPillControl(
                    selection: $store.subTab,
                    options: [
                        SegmentedPillOption(
                            value: .playbook,
                            title: "Playbook",
                            badge: "\(dataset.academic.formulas.count)"
                        ),
                        SegmentedPillOption(
                            value: .drill,
                            title: "Live Drill",
                            badge: repository.academicNeedsPracticeIds.isEmpty
                                ? nil
                                : "\(repository.academicNeedsPracticeIds.count)"
                        ),
                        SegmentedPillOption(
                            value: .chunks,
                            title: "Chunks",
                            badge: "\(dataset.academic.chunks.count)"
                        )
                    ]
                )

                if store.isSearchVisible && showSearchButton {
                    ExpandableSearchBar(
                        text: $store.query,
                        placeholder: store.subTab == .playbook
                            ? "Search scenario, trigger, phrase..."
                            : "Search opener, core, closer..."
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }
}

// MARK: - Pinned Talk Cheat Sheet Modal

public struct PinnedTalkSheetView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts
    @Environment(ToastCenter.self) private var toast
    @Environment(\.dismiss) private var dismiss

    public init() {}

    public var body: some View {
        let items = repository.pinnedAcademicCombos

        VStack(spacing: 0) {
            FrostedHeaderBar {
                HStack(spacing: 10) {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(AppTheme.accent)
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .fill(AppTheme.selectedBg)
                        )

                    VStack(alignment: .leading, spacing: 1) {
                        Text("Talk Cheat Sheet")
                            .font(AppTheme.FontStyle.cardTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("\(items.count) pinned lines for presentations & Q&A")
                            .font(AppTheme.FontStyle.micro)
                            .foregroundStyle(AppTheme.textMuted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    IconActionButton(systemName: "xmark", label: "Close") {
                        dismiss()
                    }
                }
            }

            if items.isEmpty {
                EmptyDashedState(
                    icon: "pin",
                    title: "No pinned lines yet",
                    subtitle: "Pin sentences from Playbook, Live Drill, or Chunks to build a quick cheat sheet before your talk."
                )
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(items) { item in
                            pinnedRow(item: item)
                        }
                    }
                    .padding(16)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, idealWidth: 480, minHeight: 420, idealHeight: 540)
        #endif
        .background(AppTheme.pageBg)
        .onDisappear {
            tts.stop()
        }
    }

    private func pinnedRow(item: PinnedAcademicCombo) -> some View {
        let utteranceId = "pinned-\(item.id)"
        let speaking = tts.isSpeaking && tts.activeUtteranceId == utteranceId

        return VStack(alignment: .leading, spacing: 8) {
            if !item.note.isEmpty {
                Text(item.note)
                    .font(AppTheme.FontStyle.micro)
                    .foregroundStyle(AppTheme.accent)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(AppTheme.selectedBg))
            }

            Text(item.sentenceEn)
                .font(.system(size: 14.5, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                IconActionButton(
                    systemName: speaking ? "stop.fill" : "speaker.wave.2.fill",
                    label: speaking ? "Stop" : "Listen",
                    isActive: speaking,
                    size: 30
                ) {
                    tts.speak(
                        text: item.sentenceEn,
                        rateMultiplier: repository.settings.ttsRate,
                        preferredVoiceId: repository.settings.preferredVoiceId,
                        utteranceId: utteranceId
                    )
                }

                IconActionButton(
                    systemName: "doc.on.doc",
                    label: "Copy",
                    size: 30
                ) {
                    AcademicClipboard.copy(item.sentenceEn)
                    toast.show("Copied line")
                }

                Spacer()

                IconActionButton(
                    systemName: "trash",
                    label: "Remove",
                    isDestructive: true,
                    size: 30
                ) {
                    let snapshot = repository.removePinnedAcademicCombo(id: item.id)
                    toast.show(
                        "Removed from Talk Sheet",
                        undoLabel: snapshot != nil ? "Undo" : nil,
                        onUndo: {
                            if let snapshot {
                                repository.restoreUndoSnapshot(snapshot)
                            }
                        }
                    )
                }
            }
        }
        .padding(14)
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

// MARK: - Cross-Platform Clipboard Utility

public enum AcademicClipboard {
    public static func copy(_ text: String) {
        #if os(iOS)
        UIPasteboard.general.string = text
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }
}

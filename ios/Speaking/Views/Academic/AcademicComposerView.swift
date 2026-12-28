import SwiftUI

// MARK: - Academic Sub-Tab 3: Chunks & 3-Column Composer (ui_ux.md Blueprint 4)

public struct AcademicComposerView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts
    @Environment(ToastCenter.self) private var toast

    @Bindable public var store: AcademicStore
    @State private var showTopicSlots: Bool = true
    @State private var isSavingPreset: Bool = false
    @State private var newPresetLabel: String = ""

    public init(store: AcademicStore) {
        self.store = store
    }

    private enum IntentChoice: Hashable {
        case all
        case formula(String)
    }

    public var body: some View {
        let dataset = repository.dataset

        GeometryReader { geo in
            let isWide = geo.size.width >= 760

            VStack(spacing: 0) {
                // Live Output Card pinned at top (Blueprint 4)
                liveSentencePanel(dataset: dataset)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 8)

                // Smart Pairing Intent Strip
                intentPairingStrip(dataset: dataset)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)

                if isWide {
                    // Desktop / iPad: 3 parallel columns (Opener | Core | Closer)
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(AcademicSlot.allCases) { slot in
                            slotColumn(slot: slot, dataset: dataset)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                } else {
                    // Mobile: Segmented 3-tab picker for Opener / Core / Closer
                    VStack(spacing: 8) {
                        SegmentedPillControl(
                            selection: $store.activeComposerSlot,
                            options: AcademicSlot.allCases.map { slot in
                                SegmentedPillOption(
                                    value: slot,
                                    title: "\(slot.stepNumber). \(slot.label)"
                                )
                            }
                        )
                        .padding(.horizontal, 16)

                        slotColumn(slot: store.activeComposerSlot, dataset: dataset)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 16)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .sheet(
            item: Binding<AcademicChunk?>(
                get: { store.inspectedChunkId.flatMap { dataset.academicChunkMap[$0] } },
                set: { newVal in store.inspectedChunkId = newVal?.id }
            )
        ) { chunk in
            AcademicChunkDetailSheet(
                chunk: chunk,
                group: dataset.academicGroupMap[chunk.groupId]
            )
            .environment(repository)
            .environment(tts)
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
            .dismissOnOutsideClick()
        }
    }

    // MARK: - Live Output Sentence Card

    private func liveSentencePanel(dataset: MergedDataset) -> some View {
        let composed = store.composedSentence(in: dataset)
        let utteranceId = "composer-live"
        let speaking = tts.isSpeaking && tts.activeUtteranceId == utteranceId

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    ForEach(AcademicSlot.allCases) { slot in
                        Circle()
                            .fill(slot.palette.solid)
                            .frame(width: 6, height: 6)
                    }
                    Text("LIVE SENTENCE")
                        .font(AppTheme.FontStyle.microHeader)
                        .foregroundStyle(AppTheme.textMuted)
                }

                Spacer()

                Button {
                    withAnimation(AppTheme.Motion.spring) {
                        showTopicSlots.toggle()
                        if !showTopicSlots {
                            isSavingPreset = false
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "slider.horizontal.2.rectangle.and.arrow.trianglehead.2.clockwise.rotate.90")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(showTopicSlots ? "Hide Slots" : "Edit [X]/[Y]")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(showTopicSlots ? AppTheme.accent : AppTheme.textMuted)
                    .padding(.horizontal, 8)
                    .frame(height: 26)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                            .fill(showTopicSlots ? AppTheme.selectedBg : AppTheme.subtleBg)
                    )
                }
                .buttonStyle(.plain)
            }

            if let composed {
                Text(
                    AcademicStore.buildAttributedSentence(
                        fullSentence: composed.fullEn,
                        openerSpan: composed.openerSpan,
                        coreSpan: composed.coreSpan,
                        closerSpan: composed.closerSpan,
                        isHideMode: false,
                        revealedSlots: Set(AcademicSlot.allCases)
                    )
                )
                .font(.system(size: 15.5, weight: .regular))
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Select an Opener, Core, and Closer below to build a sentence.")
                    .font(AppTheme.FontStyle.body)
                    .foregroundStyle(AppTheme.textMuted)
            }

            // Dynamic Contextual Topic Slots + Smart Auto + Custom Saved Presets
            if showTopicSlots {
                let req = store.slotRequirements(in: dataset)

                VStack(alignment: .leading, spacing: 8) {
                    // Row 1: Smart Auto + Custom Presets + Built-in Presets + Random + Save
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            presetPill(
                                label: "Smart Auto",
                                icon: "sparkles",
                                isActive: store.isUsingSmartAuto,
                                isCustom: false
                            ) {
                                withAnimation(AppTheme.Motion.quick) {
                                    store.clearToSmartAuto()
                                }
                            }

                            ForEach(repository.customAcademicPresets) { preset in
                                let active = store.activePresetId == preset.id
                                HStack(spacing: 3) {
                                    presetPill(
                                        label: preset.label,
                                        icon: "bookmark.fill",
                                        isActive: active,
                                        isCustom: true
                                    ) {
                                        withAnimation(AppTheme.Motion.quick) {
                                            store.applyPreset(preset)
                                        }
                                    }

                                    if active {
                                        Button {
                                            let snapshot = repository.removeCustomAcademicPreset(id: preset.id)
                                            store.clearToSmartAuto()
                                            toast.show(
                                                "Removed '\(preset.label)'",
                                                undoLabel: snapshot != nil ? "Undo" : nil,
                                                onUndo: {
                                                    if let snapshot {
                                                        repository.restoreUndoSnapshot(snapshot)
                                                    }
                                                }
                                            )
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .font(.system(size: 13))
                                                .foregroundStyle(AppTheme.danger)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("Delete \(preset.label)")
                                    }
                                }
                            }

                            ForEach(dataset.academic.domainPresets) { preset in
                                presetPill(
                                    label: preset.label,
                                    icon: nil,
                                    isActive: store.activePresetId == preset.id,
                                    isCustom: false
                                ) {
                                    withAnimation(AppTheme.Motion.quick) {
                                        store.applyPreset(preset)
                                    }
                                }
                            }

                            Button {
                                withAnimation(AppTheme.Motion.quick) {
                                    store.randomizeTopicSlots()
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "die.face.5")
                                        .font(.system(size: 10.5, weight: .bold))
                                    Text("Random")
                                        .font(.system(size: 11, weight: .bold))
                                }
                                .foregroundStyle(DomainPalette.violet.text)
                                .padding(.horizontal, 8)
                                .frame(height: 26)
                                .background(
                                    RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                        .fill(DomainPalette.violet.softBg)
                                )
                            }
                            .buttonStyle(.plain)

                            Button {
                                withAnimation(AppTheme.Motion.flip) {
                                    isSavingPreset.toggle()
                                    if isSavingPreset {
                                        newPresetLabel = ""
                                    }
                                }
                            } label: {
                                HStack(spacing: 3) {
                                    Image(systemName: "plus")
                                        .font(.system(size: 10.5, weight: .bold))
                                    Text("Save")
                                        .font(.system(size: 11, weight: .bold))
                                }
                                .foregroundStyle(AppTheme.accent)
                                .padding(.horizontal, 8)
                                .frame(height: 26)
                                .background(
                                    RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                        .fill(AppTheme.selectedBg)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Optional Inline Save-Preset Bar (No nested modal per ui_ux.md)
                    if isSavingPreset {
                        HStack(spacing: 6) {
                            TextField("Preset name (e.g. My Paper)", text: $newPresetLabel)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(AppTheme.textPrimary)
                                .textFieldStyle(.plain)
                                .padding(.horizontal, 9)
                                .frame(height: 30)
                                .background(
                                    RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                        .fill(AppTheme.inputBg)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                        .stroke(AppTheme.selectedBorder, lineWidth: 1)
                                )

                            Button {
                                let saved = repository.saveCustomAcademicPreset(
                                    label: newPresetLabel,
                                    subject: store.subjectText.isEmpty ? req.subjectPlaceholder : store.subjectText,
                                    topic: store.openerTopicText.isEmpty ? req.openerTopicPlaceholder : store.openerTopicText,
                                    slotX: store.coreXText.isEmpty ? req.coreXPlaceholder : store.coreXText,
                                    slotY: store.coreYText.isEmpty ? req.coreYPlaceholder : store.coreYText,
                                    condition: store.closerConditionText.isEmpty ? req.closerConditionPlaceholder : store.closerConditionText
                                )
                                store.applyPreset(saved)
                                isSavingPreset = false
                                newPresetLabel = ""
                                toast.show("Saved '\(saved.label)'")
                            } label: {
                                Text("Save")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundStyle(AppTheme.primaryCtaText)
                                    .padding(.horizontal, 11)
                                    .frame(height: 30)
                                    .background(
                                        RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                            .fill(AppTheme.primaryCtaBg)
                                    )
                            }
                            .buttonStyle(.plain)

                            Button {
                                withAnimation(AppTheme.Motion.quick) {
                                    isSavingPreset = false
                                }
                            } label: {
                                Text("Cancel")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(AppTheme.textMuted)
                                    .padding(.horizontal, 8)
                                    .frame(height: 30)
                            }
                            .buttonStyle(.plain)
                        }
                        .transition(.opacity)
                    }

                    // Row 2: Contextual Inline Slot Fields (ONLY fields used by current 3 chunks!)
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 130), spacing: 6)],
                        spacing: 6
                    ) {
                        if req.needsSubject {
                            slotField(
                                label: "Subject",
                                placeholder: req.subjectPlaceholder,
                                dotColor: nil,
                                text: customSlotBinding(\.subjectText)
                            )
                        }
                        if req.needsOpenerTopic {
                            slotField(
                                label: "Opener [Topic]",
                                placeholder: req.openerTopicPlaceholder,
                                dotColor: AcademicSlot.opener.palette.dot,
                                text: customSlotBinding(\.openerTopicText)
                            )
                        }
                        if req.needsCoreX {
                            slotField(
                                label: "Core [X]",
                                placeholder: req.coreXPlaceholder,
                                dotColor: AcademicSlot.core.palette.dot,
                                text: customSlotBinding(\.coreXText)
                            )
                        }
                        if req.needsCoreY {
                            slotField(
                                label: "Core [Y]",
                                placeholder: req.coreYPlaceholder,
                                dotColor: AcademicSlot.core.palette.dot,
                                text: customSlotBinding(\.coreYText)
                            )
                        }
                        if req.needsCloserCondition {
                            slotField(
                                label: "Closer [Cond]",
                                placeholder: req.closerConditionPlaceholder,
                                dotColor: AcademicSlot.closer.palette.dot,
                                text: customSlotBinding(\.closerConditionText)
                            )
                        }
                    }
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .fill(AppTheme.nestedBg)
                )
                .transition(.opacity)
            }

            // Compact Action Bar: Speak, Shuffle, Copy, Pin
            HStack(spacing: 8) {
                Button {
                    guard let composed else { return }
                    tts.speak(
                        text: composed.fullEn,
                        rateMultiplier: repository.settings.ttsRate,
                        preferredVoiceId: repository.settings.preferredVoiceId,
                        utteranceId: utteranceId
                    )
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: speaking ? "stop.fill" : "speaker.wave.2.fill")
                            .font(.system(size: 12, weight: .semibold))
                        Text(speaking ? "Stop" : "Speak")
                            .font(AppTheme.FontStyle.control)
                    }
                    .foregroundStyle(AppTheme.primaryCtaText)
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                            .fill(AppTheme.primaryCtaBg)
                    )
                }
                .buttonStyle(.plain)
                .disabled(composed == nil)

                OutlineButton(title: "Shuffle", icon: "shuffle", compact: true) {
                    withAnimation(AppTheme.Motion.spring) {
                        store.shuffleComposer(in: dataset)
                    }
                }

                Spacer()

                IconActionButton(systemName: "doc.on.doc", label: "Copy", size: 32) {
                    guard let composed else { return }
                    AcademicClipboard.copy(composed.fullEn)
                    toast.show("Copied sentence")
                }

                IconActionButton(systemName: "pin.fill", label: "Pin to Talk Sheet", isActive: true, size: 32) {
                    guard let composed else { return }
                    let intentNote = store.composerIntentFormulaId
                        .flatMap { dataset.academicFormulaMap[$0]?.title } ?? "Custom Combo"
                    repository.pinAcademicCombo(
                        sentenceEn: composed.fullEn,
                        note: intentNote,
                        openerId: composed.openerId,
                        coreId: composed.coreId,
                        closerId: composed.closerId
                    )
                    toast.show("Pinned to Talk Sheet")
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .fill(AppTheme.cardBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
    }

    private func customSlotBinding(_ keyPath: ReferenceWritableKeyPath<AcademicStore, String>) -> Binding<String> {
        Binding(
            get: { store[keyPath: keyPath] },
            set: { newValue in
                store.activePresetId = nil
                store[keyPath: keyPath] = newValue
            }
        )
    }

    private func presetPill(
        label: String,
        icon: String?,
        isActive: Bool,
        isCustom: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 9.5, weight: .bold))
                }
                Text(label)
                    .font(.system(size: 11, weight: .bold))
                    .lineLimit(1)
            }
            .foregroundStyle(
                isActive ? AppTheme.activePillText :
                isCustom ? DomainPalette.emerald.text : AppTheme.textMuted
            )
            .padding(.horizontal, 9)
            .frame(height: 26)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                    .fill(
                        isActive ? AppTheme.activePillBg :
                        isCustom ? DomainPalette.emerald.softBg : AppTheme.cardBg
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                    .stroke(
                        isActive ? Color.clear :
                        isCustom ? DomainPalette.emerald.border : AppTheme.border,
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func slotField(
        label: String,
        placeholder: String,
        dotColor: Color?,
        text: Binding<String>
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                if let dotColor {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 5, height: 5)
                }
                Text(label)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(AppTheme.textMuted)
                    .lineLimit(1)
            }

            HStack(spacing: 4) {
                TextField(placeholder, text: text)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary)
                    .textFieldStyle(.plain)
                    .disableAutocapitalization()

                if !text.wrappedValue.isEmpty {
                    Button {
                        text.wrappedValue = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.textSubtle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear \(label)")
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 30)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                    .fill(AppTheme.inputBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                    .stroke(text.wrappedValue.isEmpty ? AppTheme.inputBorder : AppTheme.selectedBorder.opacity(0.75), lineWidth: 1)
            )
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Smart Pairing Intent Strip

    private func intentPairingStrip(dataset: MergedDataset) -> some View {
        let items: [FilterPillItem<IntentChoice>] = [
            FilterPillItem(value: .all, label: "All Intents")
        ] + dataset.academic.formulas.map { fm in
            FilterPillItem(
                value: .formula(fm.id),
                label: fm.title,
                dotColor: fm.context.palette.dot
            )
        }

        let binding = Binding<IntentChoice>(
            get: { store.composerIntentFormulaId.map { .formula($0) } ?? .all },
            set: { choice in
                switch choice {
                case .all:
                    store.composerIntentFormulaId = nil
                case .formula(let fid):
                    if let fm = dataset.academicFormulaMap[fid] {
                        store.applyIntentFormulaToComposer(fm, in: dataset)
                    }
                }
            }
        )

        return FilterPillStrip(selection: binding, items: items)
    }

    // MARK: - Slot Column

    private func slotColumn(slot: AcademicSlot, dataset: MergedDataset) -> some View {
        let groups = store.groups(for: slot, in: dataset)
        let chunks = store.filteredChunks(for: slot, in: dataset)
        let selectedId = store.selectedChunkId(for: slot)
        let activeGroup = store.composerGroupFilter[slot]

        return VStack(alignment: .leading, spacing: 8) {
            // Column Header
            HStack(spacing: 6) {
                Text(slot.stepNumber)
                    .font(.system(size: 10.5, weight: .heavy).monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(slot.palette.solid))

                Text(slot.label)
                    .font(AppTheme.FontStyle.sectionTitle)
                    .foregroundStyle(AppTheme.textPrimary)

                Text(slot.subtitle)
                    .font(AppTheme.FontStyle.micro)
                    .foregroundStyle(AppTheme.textMuted)
                    .lineLimit(1)

                Spacer()
            }

            // Group Filter Pills for this slot
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    groupPill(
                        title: "All",
                        isSelected: activeGroup == nil,
                        isRecommended: true,
                        palette: slot.palette
                    ) {
                        store.composerGroupFilter.removeValue(forKey: slot)
                    }

                    ForEach(groups) { grp in
                        let rec = store.isGroupRecommended(grp.id, for: slot, in: dataset)
                        groupPill(
                            title: grp.title,
                            isSelected: activeGroup == grp.id,
                            isRecommended: rec,
                            palette: slot.palette
                        ) {
                            if activeGroup == grp.id {
                                store.composerGroupFilter.removeValue(forKey: slot)
                            } else {
                                store.composerGroupFilter[slot] = grp.id
                            }
                        }
                    }
                }
            }

            // Scrollable Chunk List
            ScrollView {
                LazyVStack(spacing: 7) {
                    if chunks.isEmpty {
                        EmptyDashedState(
                            icon: slot.symbolName,
                            title: "No \(slot.label.lowercased())s",
                            subtitle: "Clear search or group filter."
                        )
                    } else {
                        ForEach(chunks) { chunk in
                            let isSelected = selectedId == chunk.id
                            let isRecommended = store.isGroupRecommended(chunk.groupId, for: slot, in: dataset)
                            let groupTitle = dataset.academicGroupMap[chunk.groupId]?.title ?? ""
                            chunkRow(
                                chunk: chunk,
                                groupTitle: groupTitle,
                                isSelected: isSelected,
                                isRecommended: isRecommended
                            )
                        }
                    }
                }
                .padding(.bottom, 10)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .fill(AppTheme.cardBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
    }

    private func groupPill(
        title: String,
        isSelected: Bool,
        isRecommended: Bool,
        palette: DomainPalette,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(isSelected ? .white : (isRecommended ? palette.text : AppTheme.textMuted))
                .lineLimit(1)
                .padding(.horizontal, 8)
                .frame(height: 26)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                        .fill(isSelected ? palette.solid : (isRecommended ? palette.softBg : AppTheme.subtleBg))
                )
        }
        .buttonStyle(.plain)
        .opacity(isRecommended || isSelected ? 1.0 : 0.55)
    }

    private func chunkRow(
        chunk: AcademicChunk,
        groupTitle: String,
        isSelected: Bool,
        isRecommended: Bool
    ) -> some View {
        let palette = chunk.slot.palette

        return HStack(spacing: 8) {
            Button {
                withAnimation(AppTheme.Motion.quick) {
                    store.selectChunk(chunk)
                }
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(chunk.template)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(isSelected ? palette.text : AppTheme.textPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 2)
                        Text(chunk.grammarTag)
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(AppTheme.textMuted)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(AppTheme.subtleBg))
                    }

                    HStack(spacing: 6) {
                        Text(chunk.meaningVi)
                            .font(AppTheme.FontStyle.micro)
                            .foregroundStyle(AppTheme.textMuted)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if store.composerIntentFormulaId != nil && isRecommended {
                            Text(groupTitle)
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(palette.text)
                                .lineLimit(1)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                store.inspectedChunkId = chunk.id
            } label: {
                Image(systemName: "info.circle")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textSubtle)
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Details for \(chunk.template)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                .fill(isSelected ? palette.softBg : AppTheme.nestedBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                .stroke(isSelected ? palette.solid : AppTheme.border, lineWidth: isSelected ? 1.5 : 1)
        )
        .opacity(store.composerIntentFormulaId == nil || isRecommended || isSelected ? 1.0 : 0.48)
    }
}

// MARK: - Chunk Detail Sheet

public struct AcademicChunkDetailSheet: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts
    @Environment(\.dismiss) private var dismiss

    public let chunk: AcademicChunk
    public let group: AcademicChunkGroup?

    public init(
        chunk: AcademicChunk,
        group: AcademicChunkGroup?
    ) {
        self.chunk = chunk
        self.group = group
    }

    public var body: some View {
        let palette = chunk.slot.palette
        let spokenPreview = AcademicStore.instantiateChunk(chunk)
        let utteranceId = "chunk-detail-\(chunk.id)"
        let speaking = tts.isSpeaking && tts.activeUtteranceId == utteranceId

        VStack(spacing: 0) {
            FrostedHeaderBar {
                HStack(spacing: 10) {
                    Text(chunk.slot.label.uppercased())
                        .font(.system(size: 10.5, weight: .heavy))
                        .foregroundStyle(palette.text)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(palette.softBg))

                    if let group {
                        Text(group.title)
                            .font(AppTheme.FontStyle.sectionTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)
                    }

                    Spacer()

                    IconActionButton(systemName: "xmark", label: "Close") {
                        dismiss()
                    }
                }
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(chunk.template)
                            .font(.system(size: 18, weight: .heavy))
                            .foregroundStyle(AppTheme.textPrimary)

                        HStack(spacing: 8) {
                            Text(chunk.grammarTag)
                                .font(AppTheme.FontStyle.micro)
                                .foregroundStyle(palette.text)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(palette.softBg))

                            Text(chunk.meaningVi)
                                .font(AppTheme.FontStyle.bodyMedium)
                                .foregroundStyle(AppTheme.textBody)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("SPEAKING NUANCE")
                            .font(AppTheme.FontStyle.microHeader)
                            .foregroundStyle(AppTheme.textMuted)
                        Text(chunk.nuanceNote)
                            .font(AppTheme.FontStyle.body)
                            .foregroundStyle(AppTheme.textBody)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                            .fill(AppTheme.nestedBg)
                    )

                    OutlineButton(
                        title: speaking ? "Stop" : "Hear Pronunciation",
                        icon: speaking ? "stop.fill" : "speaker.wave.2.fill",
                        compact: false,
                        fullWidth: true
                    ) {
                        tts.speak(
                            text: spokenPreview,
                            rateMultiplier: repository.settings.ttsRate,
                            preferredVoiceId: repository.settings.preferredVoiceId,
                            utteranceId: utteranceId
                        )
                    }
                }
                .padding(16)
            }
        }
        #if os(macOS)
        .frame(minWidth: 380, idealWidth: 420, minHeight: 300, idealHeight: 340)
        #endif
        .background(AppTheme.pageBg)
        .onDisappear {
            tts.stop()
        }
    }
}

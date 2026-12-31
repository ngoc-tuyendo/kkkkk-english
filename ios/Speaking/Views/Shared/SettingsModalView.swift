import SwiftUI
import UniformTypeIdentifiers
#if os(iOS)
import PhotosUI
#endif

// MARK: - Settings & Data Modal (In-Modal Sub-View + Inline Confirmations) (spec.md §6.2)

public struct SettingsModalView: View {
    @Environment(AppRepository.self) private var repository
    @Environment(TTSService.self) private var tts
    @Environment(ToastCenter.self) private var toast
    @Environment(\.dismiss) private var dismiss

    private enum SettingsPage {
        case main
        case dataBackup
    }

    private enum ImportIntent {
        case contentPack
        case backup
    }

    @State private var page: SettingsPage = .main
    @State private var voices: [VoiceOption] = []

    @State private var showResetConfirm: Bool = false
    @State private var pendingRemovePackId: String? = nil

    @State private var showFileImporter: Bool = false
    @State private var importIntent: ImportIntent = .contentPack
    @State private var showFileExporter: Bool = false
    @State private var exportDocument = BackupJSONDocument()

    #if os(iOS)
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    #else
    @State private var showAvatarFileImporter: Bool = false
    #endif

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            if page == .main {
                mainHeader
                mainBody
            } else {
                SubPageHeaderBar(
                    title: "Data & Backup",
                    subtitle: "\(repository.dataset.phrases.count) chunks",
                    onBack: {
                        withAnimation(AppTheme.Motion.flip) {
                            page = .main
                            showResetConfirm = false
                            pendingRemovePackId = nil
                        }
                    },
                    trailing: {
                        IconActionButton(systemName: "xmark", label: "Done") {
                            dismiss()
                        }
                    }
                )
                dataBackupBody
                    .transition(.opacity)
                    .fileImporter(
                        isPresented: $showFileImporter,
                        allowedContentTypes: [.json],
                        allowsMultipleSelection: false
                    ) { result in
                        handleFileImport(result)
                    }
                    .fileExporter(
                        isPresented: $showFileExporter,
                        document: exportDocument,
                        contentType: .json,
                        defaultFilename: "speaking-backup.json"
                    ) { result in
                        switch result {
                        case .success:
                            toast.show("Backup exported")
                        case .failure(let error):
                            toast.show("Export failed: \(error.localizedDescription)", isError: true)
                        }
                    }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, idealWidth: 460, minHeight: 560, idealHeight: 640)
        #endif
        .background(AppTheme.pageBg)
        .onAppear {
            voices = tts.availableEnglishVoices()
        }
        .onDisappear {
            tts.stop()
        }
    }

    // MARK: - Main Settings Page

    private var mainHeader: some View {
        FrostedHeaderBar {
            HStack(spacing: 11) {
                AppIconBadgeView(size: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Speaking")
                        .font(AppTheme.FontStyle.pageTitle)
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    Text("luyện cho kkkkk bon mồm")
                        .font(AppTheme.FontStyle.micro)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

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
        }
    }

    private var mainBody: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Profile Identity Block (ui_ux.md §5.5)
                profileSection

                // Appearance
                sectionCard(title: "APPEARANCE") {
                    SegmentedPillControl(
                        selection: Binding(
                            get: { repository.settings.themeMode },
                            set: { mode in repository.updateSettings { $0.themeMode = mode } }
                        ),
                        options: ThemeMode.allCases.map {
                            SegmentedPillOption(value: $0, title: $0.label)
                        }
                    )
                }

                // Speech / TTS
                sectionCard(title: "SPEECH (OFFLINE TTS)") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Speed")
                                .font(AppTheme.FontStyle.bodyMedium)
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            TTSRateSelector(selectedRate: repository.settings.ttsRate) { rate in
                                repository.updateSettings { $0.ttsRate = rate }
                            }
                        }

                        if !voices.isEmpty {
                            HStack {
                                Text("Voice")
                                    .font(AppTheme.FontStyle.bodyMedium)
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                                Picker(
                                    "Voice",
                                    selection: Binding<String>(
                                        get: { repository.settings.preferredVoiceId ?? "" },
                                        set: { newId in
                                            repository.updateSettings {
                                                $0.preferredVoiceId = newId.isEmpty ? nil : newId
                                            }
                                        }
                                    )
                                ) {
                                    Text("Auto (en-US)").tag("")
                                    ForEach(voices.prefix(25)) { voice in
                                        Text("\(voice.name) (\(voice.language) · \(voice.qualityLabel))")
                                            .tag(voice.id)
                                    }
                                }
                                .labelsHidden()
                            }
                        }

                        let isTestingVoice = tts.isSpeaking && tts.activeUtteranceId == "settings-test"
                        OutlineButton(
                            title: isTestingVoice ? "Stop" : "Test Voice",
                            icon: isTestingVoice ? "stop.fill" : "speaker.wave.2.fill",
                            compact: true,
                            fullWidth: true
                        ) {
                            tts.speak(
                                text: "Something came up last minute, so let's catch up over coffee tomorrow.",
                                rateMultiplier: repository.settings.ttsRate,
                                preferredVoiceId: repository.settings.preferredVoiceId,
                                utteranceId: "settings-test"
                            )
                        }
                    }
                }

                // Atlas Mode (Think in English)
                sectionCard(title: "ATLAS") {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                Image(systemName: repository.settings.atlasThinkInEnglish ? "brain.head.profile.fill" : "globe")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(
                                        repository.settings.atlasThinkInEnglish
                                            ? DomainPalette.emerald.solid
                                            : AppTheme.textMuted
                                    )
                                Text("Think EN")
                                    .font(AppTheme.FontStyle.bodyMedium)
                                    .foregroundStyle(AppTheme.textPrimary)
                            }
                            Text(repository.settings.atlasThinkInEnglish
                                ? "Visuals & English cues only (hide Vietnamese by default)"
                                : "Show Vietnamese hints alongside visuals")
                                .font(AppTheme.FontStyle.caption)
                                .foregroundStyle(AppTheme.textMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Toggle(
                            "Think EN",
                            isOn: Binding(
                                get: { repository.settings.atlasThinkInEnglish },
                                set: { newValue in
                                    withAnimation(AppTheme.Motion.quick) {
                                        repository.updateSettings {
                                            $0.atlasThinkInEnglish = newValue
                                        }
                                    }
                                    toast.show(
                                        newValue
                                            ? "Think EN ON — visuals & English cues only"
                                            : "Bilingual hints ON"
                                    )
                                }
                            )
                        )
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(DomainPalette.emerald.solid)
                    }
                }

                // Study Defaults
                sectionCard(title: "DEFAULT FILTER") {
                    VStack(alignment: .leading, spacing: 8) {
                        SegmentedPillControl(
                            selection: Binding<Int>(
                                get: { repository.settings.defaultTierFilter ?? 0 },
                                set: { val in
                                    let newTier = val == 0 ? nil : val
                                    repository.updateSettings { $0.defaultTierFilter = newTier }
                                    toast.show(
                                        newTier == 1
                                            ? "80/20 Only ON — Atlas, Spectrum & Studio"
                                            : "All Chunks ON — showing Tier 1 & Tier 2"
                                    )
                                }
                            ),
                            options: [
                                SegmentedPillOption(value: 0, title: "All Chunks"),
                                SegmentedPillOption(value: 1, title: "80/20 Only")
                            ]
                        )

                        Text(
                            repository.settings.defaultTierFilter == 1
                                ? "Focusing on high-frequency 80/20 Tier 1 chunks across Atlas, Spectrum & Studio."
                                : "Showing all Tier 1 & Tier 2 chunks across Atlas, Spectrum & Studio."
                        )
                        .font(AppTheme.FontStyle.caption)
                        .foregroundStyle(AppTheme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }

                // In-Modal Sub-View Navigation Row -> Data & Backup
                Button {
                    withAnimation(AppTheme.Motion.flip) {
                        page = .dataBackup
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "externaldrive.badge.timemachine")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AppTheme.accent)
                            .frame(width: 34, height: 34)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .fill(AppTheme.selectedBg)
                            )

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Data & Backup")
                                .font(AppTheme.FontStyle.sectionTitle)
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("Import packs, export JSON backup, reset progress")
                                .font(AppTheme.FontStyle.caption)
                                .foregroundStyle(AppTheme.textMuted)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppTheme.textSubtle)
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
                .buttonStyle(.plain)
            }
            .padding(16)
        }
        #if os(iOS)
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                defer { selectedPhotoItem = nil }
                do {
                    guard let rawData = try await newItem.loadTransferable(type: Data.self) else {
                        toast.show("Could not load selected photo", isError: true)
                        return
                    }
                    try repository.updateProfileAvatar(from: rawData)
                    toast.show("Profile photo updated")
                } catch {
                    toast.show(error.localizedDescription, isError: true)
                }
            }
        }
        #else
        .fileImporter(
            isPresented: $showAvatarFileImporter,
            allowedContentTypes: [.image],
            allowsMultipleSelection: false
        ) { result in
            handleAvatarFileImport(result)
        }
        #endif
    }

    private var profileSection: some View {
        let hasAvatar = repository.profileAvatarData != nil

        return sectionCard(title: "PROFILE") {
            HStack(spacing: 14) {
                profileAvatarPickerTrigger

                VStack(alignment: .leading, spacing: 8) {
                    TextField(
                        "Your name",
                        text: Binding(
                            get: { repository.userProfile.displayName },
                            set: { repository.updateProfileName($0) }
                        )
                    )
                    .font(AppTheme.FontStyle.bodyMedium)
                    .foregroundStyle(AppTheme.textPrimary)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 10)
                    .frame(height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                            .fill(AppTheme.inputBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                            .stroke(AppTheme.inputBorder, lineWidth: 1)
                    )

                    HStack(spacing: 8) {
                        uploadPhotoButton(hasAvatar: hasAvatar)

                        if hasAvatar {
                            Button {
                                removeAvatar()
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "trash")
                                        .font(.system(size: 11, weight: .semibold))
                                    Text("Remove")
                                        .font(AppTheme.FontStyle.control)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(SubtlePressPillButtonStyle(tone: .danger))
                            .accessibilityLabel("Remove profile photo")
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private var profileAvatarPickerTrigger: some View {
        let avatar = ZStack(alignment: .bottomTrailing) {
            ProfileAvatarView(
                imageData: repository.profileAvatarData,
                initials: repository.userProfile.initials,
                size: 64
            )

            Image(systemName: "camera.fill")
                .font(.system(size: 9.5, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Circle().fill(AppTheme.accent))
                .overlay(Circle().stroke(AppTheme.cardBg, lineWidth: 2))
                .offset(x: 2, y: 2)
        }

        #if os(iOS)
        PhotosPicker(selection: $selectedPhotoItem, matching: .images, photoLibrary: .shared()) {
            avatar
        }
        .buttonStyle(.plain)
        .accessibilityLabel(repository.profileAvatarData != nil ? "Change profile photo" : "Upload profile photo")
        #else
        Button {
            showAvatarFileImporter = true
        } label: {
            avatar
        }
        .buttonStyle(.plain)
        .accessibilityLabel(repository.profileAvatarData != nil ? "Change profile photo" : "Upload profile photo")
        .help(repository.profileAvatarData != nil ? "Change profile photo" : "Upload profile photo")
        #endif
    }

    @ViewBuilder
    private func uploadPhotoButton(hasAvatar: Bool) -> some View {
        let labelView = HStack(spacing: 5) {
            Image(systemName: hasAvatar ? "photo" : "arrow.up.circle")
                .font(.system(size: 11.5, weight: .semibold))
            Text(hasAvatar ? "Change Photo" : "Upload Photo")
                .font(AppTheme.FontStyle.control)
                .lineLimit(1)
        }
        .foregroundStyle(AppTheme.textBody)
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                .fill(AppTheme.cardBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                .stroke(AppTheme.inputBorder, lineWidth: 1)
        )

        #if os(iOS)
        PhotosPicker(selection: $selectedPhotoItem, matching: .images, photoLibrary: .shared()) {
            labelView
        }
        .buttonStyle(.plain)
        #else
        Button {
            showAvatarFileImporter = true
        } label: {
            labelView
        }
        .buttonStyle(.plain)
        #endif
    }

    private func removeAvatar() {
        let snapshot = repository.removeProfileAvatar()
        toast.show(
            "Profile photo removed",
            undoLabel: snapshot != nil ? "Undo" : nil,
            onUndo: {
                if let snapshot {
                    repository.restoreUndoSnapshot(snapshot)
                }
            }
        )
    }

    #if !os(iOS)
    private func handleAvatarFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            toast.show("Upload failed: \(error.localizedDescription)", isError: true)
        case .success(let urls):
            guard let url = urls.first else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer {
                if access { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                try repository.updateProfileAvatar(from: data)
                toast.show("Profile photo updated")
            } catch {
                toast.show(error.localizedDescription, isError: true)
            }
        }
    }
    #endif

    // MARK: - In-Modal Sub-View: Data & Backup

    private var dataBackupBody: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Stats Grid
                HStack(spacing: 8) {
                    miniStat(label: "Chunks", value: "\(repository.dataset.phrases.count)")
                    miniStat(label: "Mastered", value: "\(repository.masteredCountInDataset)")
                }

                // Content Packs Section
                sectionCard(title: "CONTENT PACKS") {
                    VStack(alignment: .leading, spacing: 10) {
                        if let seed = repository.seedPack {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(seed.title)
                                        .font(AppTheme.FontStyle.bodyMedium)
                                        .foregroundStyle(AppTheme.textPrimary)
                                        .lineLimit(1)
                                    Text("\(seed.phrases.count) chunks · \(seed.lanes.count) lanes · \(seed.axes?.count ?? 0) axes · \(seed.academic?.chunks.count ?? 0) academic")
                                        .font(AppTheme.FontStyle.micro)
                                        .foregroundStyle(AppTheme.textMuted)
                                }
                                Spacer()
                                Text("Core")
                                    .font(AppTheme.FontStyle.micro)
                                    .foregroundStyle(DomainPalette.emerald.text)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(DomainPalette.emerald.softBg))
                            }
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .fill(AppTheme.nestedBg)
                            )
                        }

                        ForEach(repository.importedPacks) { pack in
                            VStack(spacing: 8) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(pack.title)
                                            .font(AppTheme.FontStyle.bodyMedium)
                                            .foregroundStyle(AppTheme.textPrimary)
                                            .lineLimit(1)
                                        Text("\(pack.phrases.count) chunks · \(pack.lanes.count) lanes")
                                            .font(AppTheme.FontStyle.micro)
                                            .foregroundStyle(AppTheme.textMuted)
                                    }
                                    Spacer()
                                    Button {
                                        withAnimation(AppTheme.Motion.flip) {
                                            pendingRemovePackId = (pendingRemovePackId == pack.packId) ? nil : pack.packId
                                        }
                                    } label: {
                                        Text("Remove")
                                            .font(AppTheme.FontStyle.micro)
                                    }
                                    .buttonStyle(SubtlePressPillButtonStyle(tone: .danger))
                                }

                                if pendingRemovePackId == pack.packId {
                                    InlineConfirmationCard(
                                        message: "Remove pack '\(pack.title)'?",
                                        confirmTitle: "Remove",
                                        onCancel: {
                                            withAnimation(AppTheme.Motion.quick) {
                                                pendingRemovePackId = nil
                                            }
                                        },
                                        onConfirm: {
                                            let snapshot = repository.removeImportedPack(packId: pack.packId)
                                            pendingRemovePackId = nil
                                            toast.show(
                                                "Removed '\(pack.title)'",
                                                undoLabel: snapshot != nil ? "Undo" : nil,
                                                onUndo: {
                                                    if let snapshot {
                                                        repository.restoreUndoSnapshot(snapshot)
                                                    }
                                                }
                                            )
                                        }
                                    )
                                }
                            }
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .fill(AppTheme.nestedBg)
                            )
                        }

                        OutlineButton(
                            title: "Import Pack",
                            icon: "plus.circle",
                            compact: true,
                            fullWidth: true
                        ) {
                            importIntent = .contentPack
                            showFileImporter = true
                        }
                    }
                }

                // Backup & Restore Section
                sectionCard(title: "BACKUP & RESTORE") {
                    VStack(spacing: 10) {
                        HStack(spacing: 8) {
                            OutlineButton(
                                title: "Export",
                                icon: "square.and.arrow.up",
                                compact: true,
                                fullWidth: true
                            ) {
                                do {
                                    let data = try repository.makeBackupData()
                                    exportDocument = BackupJSONDocument(data: data)
                                    showFileExporter = true
                                } catch {
                                    toast.show("Export failed", isError: true)
                                }
                            }

                            OutlineButton(
                                title: "Restore",
                                icon: "square.and.arrow.down",
                                compact: true,
                                fullWidth: true
                            ) {
                                importIntent = .backup
                                showFileImporter = true
                            }
                        }

                        if showResetConfirm {
                            InlineConfirmationCard(
                                message: "Reset all mastered chunks and learning progress?",
                                confirmTitle: "Reset",
                                onCancel: {
                                    withAnimation(AppTheme.Motion.quick) {
                                        showResetConfirm = false
                                    }
                                },
                                onConfirm: {
                                    let snapshot = repository.resetProgress()
                                    showResetConfirm = false
                                    toast.show(
                                        "Progress reset",
                                        undoLabel: "Undo",
                                        onUndo: {
                                            repository.restoreUndoSnapshot(snapshot)
                                        }
                                    )
                                }
                            )
                            .transition(.opacity)
                        } else {
                            Button {
                                withAnimation(AppTheme.Motion.flip) {
                                    showResetConfirm = true
                                }
                            } label: {
                                Text("Reset Progress")
                                    .font(AppTheme.FontStyle.control)
                                    .foregroundStyle(AppTheme.danger)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 36)
                                    .background(
                                        RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                            .fill(DomainPalette.rose.softBg)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                            .stroke(DomainPalette.rose.border, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    // MARK: - Helpers

    private func sectionCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(AppTheme.FontStyle.microHeader)
                .foregroundStyle(AppTheme.textMuted)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .fill(AppTheme.cardBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
    }

    private func miniStat(label: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 16, weight: .heavy).monospacedDigit())
                .foregroundStyle(AppTheme.textPrimary)
            Text(label)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(AppTheme.textMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .fill(AppTheme.cardBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            toast.show("Import failed: \(error.localizedDescription)", isError: true)
        case .success(let urls):
            guard let url = urls.first else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer {
                if access { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                switch importIntent {
                case .contentPack:
                    let pack = try repository.importContentPack(from: data)
                    toast.show("Imported \(pack.phrases.count) chunks (\(pack.lanes.count) lanes)")
                case .backup:
                    let snapshot = try repository.restoreBackup(from: data)
                    toast.show(
                        "Backup restored",
                        undoLabel: "Undo",
                        onUndo: {
                            repository.restoreUndoSnapshot(snapshot)
                        }
                    )
                }
            } catch {
                toast.show(error.localizedDescription, isError: true)
            }
        }
    }
}

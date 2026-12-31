import SwiftUI
import UniformTypeIdentifiers
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// MARK: - Generic JSON Backup FileDocument (for iOS/macOS fileExporter & fileImporter)

public struct BackupJSONDocument: FileDocument {
    public static var readableContentTypes: [UTType] { [.json] }
    public var data: Data

    public init(data: Data = Data()) {
        self.data = data
    }

    public init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    public func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// MARK: - App Background View (Ambient Wallpaper + Adaptive Veil per ui_ux.md §1 & §2.1)

public struct AppBackgroundView: View {
    public var resourceName: String
    public var resourceExtension: String
    @Environment(\.colorScheme) private var colorScheme

    public init(resourceName: String = "background", resourceExtension: String = "jpg") {
        self.resourceName = resourceName
        self.resourceExtension = resourceExtension
    }

    public var body: some View {
        Group {
            if let wallpaper = Self.loadWallpaper(named: resourceName, ext: resourceExtension) {
                GeometryReader { geo in
                    ZStack {
                        wallpaper
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()

                        (colorScheme == .dark
                            ? Color.hex(0x020617, alpha: 0.56)
                            : Color.hex(0xF8FAFC, alpha: 0.36))
                    }
                }
            } else {
                AppTheme.pageBg
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private static let cachedDefaultWallpaper: Image? = decodeWallpaper(named: "background", ext: "jpg")

    private static func loadWallpaper(named name: String, ext: String) -> Image? {
        if name == "background" && ext == "jpg" {
            return cachedDefaultWallpaper
        }
        return decodeWallpaper(named: name, ext: ext)
    }

    private static func decodeWallpaper(named name: String, ext: String) -> Image? {
        let bundle = Bundle.speakingResources
        guard let url = bundle.url(forResource: name, withExtension: ext)
            ?? bundle.url(forResource: name, withExtension: ext, subdirectory: "Resources") else {
            return nil
        }
        #if os(iOS)
        if let uiImage = UIImage(contentsOfFile: url.path) {
            return Image(uiImage: uiImage)
        }
        #elseif os(macOS)
        if let nsImage = NSImage(contentsOf: url) {
            return Image(nsImage: nsImage)
        }
        #endif
        return nil
    }
}

// MARK: - App Icon Badge & Profile Avatar Views (ui_ux.md §2.5 & §5.5)

public struct AppIconBadgeView: View {
    public var size: CGFloat

    public init(size: CGFloat = 38) {
        self.size = size
    }

    private var cornerRadius: CGFloat {
        size * 0.225
    }

    public var body: some View {
        Group {
            if let icon = Self.cachedAppIcon {
                icon
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    DomainPalette.blue.softBg
                    Image(systemName: "bubble.left.and.text.bubble.right.fill")
                        .font(.system(size: size * 0.44, weight: .bold))
                        .foregroundStyle(DomainPalette.blue.solid)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
    }

    private static let cachedAppIcon: Image? = loadAppIcon()

    private static func loadAppIcon() -> Image? {
        let bundle = Bundle.speakingResources
        if let url = bundle.url(forResource: "app_icon", withExtension: "png")
            ?? bundle.url(forResource: "app_icon", withExtension: "png", subdirectory: "Resources") {
            #if os(iOS)
            if let uiImage = UIImage(contentsOfFile: url.path) {
                return Image(uiImage: uiImage)
            }
            #elseif os(macOS)
            if let nsImage = NSImage(contentsOf: url) {
                return Image(nsImage: nsImage)
            }
            #endif
        }
        #if os(macOS)
        if let appIcon = NSApplication.shared.applicationIconImage {
            return Image(nsImage: appIcon)
        }
        #endif
        return nil
    }
}

public struct ProfileAvatarView: View {
    public let imageData: Data?
    public let initials: String
    public var size: CGFloat

    public init(imageData: Data?, initials: String = "", size: CGFloat = 64) {
        self.imageData = imageData
        self.initials = initials
        self.size = size
    }

    public var body: some View {
        Group {
            if let image = decodedImage {
                image
                    .resizable()
                    .scaledToFill()
            } else if !initials.isEmpty {
                ZStack {
                    DomainPalette.blue.softBg
                    Text(initials)
                        .font(.system(size: size * 0.34, weight: .heavy))
                        .foregroundStyle(DomainPalette.blue.text)
                }
            } else {
                ZStack {
                    DomainPalette.blue.softBg
                    Image(systemName: "person.fill")
                        .font(.system(size: size * 0.40, weight: .semibold))
                        .foregroundStyle(DomainPalette.blue.solid)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(
            Circle()
                .stroke(imageData != nil ? AppTheme.border : DomainPalette.blue.border, lineWidth: 1)
        )
    }

    private var decodedImage: Image? {
        guard let imageData else { return nil }
        #if os(iOS)
        if let uiImage = UIImage(data: imageData) {
            return Image(uiImage: uiImage)
        }
        #elseif os(macOS)
        if let nsImage = NSImage(data: imageData) {
            return Image(nsImage: nsImage)
        }
        #endif
        return nil
    }
}

// MARK: - Buttons (ui_ux.md §2.2 & §5.1)

public struct SubtlePressPillButtonStyle: ButtonStyle {
    public enum PressTone { case neutral, danger }
    public var tone: PressTone

    public init(tone: PressTone = .neutral) {
        self.tone = tone
    }

    public func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let bg: Color = pressed
            ? (tone == .danger ? DomainPalette.rose.softBg : AppTheme.subtleBg)
            : AppTheme.cardBg
        let border: Color = pressed
            ? (tone == .danger ? DomainPalette.rose.border : AppTheme.activeBorder)
            : AppTheme.border
        let fg: Color = pressed
            ? (tone == .danger ? AppTheme.danger : AppTheme.textPrimary)
            : (tone == .danger ? AppTheme.textMuted : AppTheme.textBody)

        configuration.label
            .foregroundStyle(fg)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                    .fill(bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                    .stroke(border, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous))
            .animation(.easeOut(duration: 0.12), value: pressed)
    }
}

public struct PrimaryCTAButton: View {
    public let title: String
    public var icon: String?
    public var tint: Color
    public var isDisabled: Bool
    public var compact: Bool
    public let action: () -> Void

    public init(
        title: String,
        icon: String? = nil,
        tint: Color = AppTheme.primaryCtaBg,
        isDisabled: Bool = false,
        compact: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.tint = tint
        self.isDisabled = isDisabled
        self.compact = compact
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: compact ? 12 : 13, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: compact ? 12 : 13, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isDisabled ? AppTheme.disabledText : AppTheme.primaryCtaText)
            .frame(maxWidth: .infinity)
            .frame(height: compact ? 36 : 40)
            .padding(.horizontal, 14)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                    .fill(isDisabled ? AppTheme.disabledBg : tint)
            )
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
    }
}

public struct OutlineButton: View {
    public let title: String
    public var icon: String?
    public var compact: Bool
    public var fullWidth: Bool
    public let action: () -> Void

    public init(
        title: String,
        icon: String? = nil,
        compact: Bool = false,
        fullWidth: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.compact = compact
        self.fullWidth = fullWidth
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(AppTheme.textBody)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .frame(height: compact ? 34 : 40)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                    .fill(AppTheme.cardBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                    .stroke(AppTheme.inputBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

public struct IconActionButton: View {
    public let systemName: String
    public let label: String
    public var isActive: Bool
    public var isDestructive: Bool
    public var size: CGFloat
    public let action: () -> Void

    public init(
        systemName: String,
        label: String,
        isActive: Bool = false,
        isDestructive: Bool = false,
        size: CGFloat = 34,
        action: @escaping () -> Void
    ) {
        self.systemName = systemName
        self.label = label
        self.isActive = isActive
        self.isDestructive = isDestructive
        self.size = size
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(
                    isDestructive ? AppTheme.danger :
                    isActive ? AppTheme.accent : AppTheme.textMuted
                )
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .fill(
                            isDestructive ? DomainPalette.rose.softBg :
                            isActive ? AppTheme.selectedBg : AppTheme.subtleBg
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .stroke(
                            isActive ? AppTheme.selectedBorder.opacity(0.6) : AppTheme.border.opacity(0.7),
                            lineWidth: 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .help(label)
    }
}

// MARK: - Progress Bars & Circular Score Gauge (ui_ux.md §2.3 & §5.6)

public struct FlatProgressBar: View {
    public let value: Double
    public var color: Color
    public var height: CGFloat

    public init(value: Double, color: Color = AppTheme.success, height: CGFloat = 6) {
        self.value = value
        self.color = color
        self.height = height
    }

    private var clamped: Double { min(1, max(0, value)) }

    public var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AppTheme.border)
                Capsule()
                    .fill(color)
                    .frame(width: max(clamped > 0 ? height : 0, geo.size.width * clamped))
                    .animation(AppTheme.Motion.spring, value: clamped)
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((clamped * 100).rounded()))%")
    }
}

public struct CircularScoreGauge: View {
    public let percent: Double
    public var size: CGFloat
    public var lineWidth: CGFloat
    public var subtitle: String?

    public init(percent: Double, size: CGFloat = 84, lineWidth: CGFloat = 7, subtitle: String? = nil) {
        self.percent = percent
        self.size = size
        self.lineWidth = lineWidth
        self.subtitle = subtitle
    }

    private var clamped: Double { min(100, max(0, percent)) }
    private var palette: DomainPalette { DomainPalette.forScore(clamped) }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(AppTheme.border, lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: clamped / 100.0)
                .stroke(
                    palette.solid,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(AppTheme.Motion.spring, value: clamped)

            VStack(spacing: 1) {
                Text("\(Int(clamped.rounded()))%")
                    .font(.system(size: max(9, size * 0.24), weight: .heavy).monospacedDigit())
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, lineWidth)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AppTheme.textMuted)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(subtitle ?? "Score")
        .accessibilityValue("\(Int(clamped.rounded()))%")
    }
}

public struct HeaderProgressBadge: View {
    public let mastered: Int
    public let total: Int
    public var showChevron: Bool

    public init(mastered: Int, total: Int, showChevron: Bool = false) {
        self.mastered = mastered
        self.total = total
        self.showChevron = showChevron
    }

    private var percent: Double {
        guard total > 0 else { return 0 }
        return (Double(mastered) / Double(total)) * 100.0
    }

    public var body: some View {
        HStack(spacing: 6) {
            CircularScoreGauge(
                percent: percent,
                size: 34,
                lineWidth: 3.5
            )
            HStack(spacing: 3) {
                Text("\(mastered)/\(total)")
                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                    .foregroundStyle(mastered > 0 ? AppTheme.textBody : AppTheme.textMuted)
                    .lineLimit(1)
                if showChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(AppTheme.textSubtle)
                }
            }
        }
    }
}

public struct MasteredToggleButton: View {
    public let isMastered: Bool
    public let label: String
    public var size: CGFloat
    public let action: () -> Void

    public init(
        isMastered: Bool,
        label: String? = nil,
        size: CGFloat = 32,
        action: @escaping () -> Void
    ) {
        self.isMastered = isMastered
        self.label = label ?? (isMastered ? "Unmark mastered" : "Mark mastered")
        self.size = size
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: isMastered ? "checkmark.circle.fill" : "checkmark.circle")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(isMastered ? AppTheme.success : AppTheme.textMuted)
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .fill(isMastered ? DomainPalette.emerald.softBg : AppTheme.subtleBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                        .stroke(
                            isMastered ? DomainPalette.emerald.border : AppTheme.border.opacity(0.7),
                            lineWidth: 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .help(label)
    }
}

// MARK: - Segmented Control & Auto-Centering Filter Strip (ui_ux.md §5.2)

public struct SegmentedPillOption<Value: Hashable>: Identifiable {
    public let value: Value
    public let title: String
    public var badge: String?
    public var id: Value { value }

    public init(value: Value, title: String, badge: String? = nil) {
        self.value = value
        self.title = title
        self.badge = badge
    }
}

public struct SegmentedPillControl<Value: Hashable>: View {
    @Binding public var selection: Value
    public let options: [SegmentedPillOption<Value>]
    @Namespace private var pillNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(selection: Binding<Value>, options: [SegmentedPillOption<Value>]) {
        self._selection = selection
        self.options = options
    }

    public var body: some View {
        HStack(spacing: 4) {
            ForEach(options) { option in
                let isSelected = selection == option.value
                Button {
                    if reduceMotion {
                        selection = option.value
                    } else {
                        withAnimation(AppTheme.Motion.spring) {
                            selection = option.value
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(option.title)
                            .font(AppTheme.FontStyle.control)
                            .lineLimit(1)
                        if let badge = option.badge {
                            Text(badge)
                                .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? AppTheme.subtleBg : AppTheme.cardBg.opacity(0.6))
                                )
                                .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textMuted)
                        }
                    }
                    .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textMuted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background {
                        if isSelected {
                            if reduceMotion {
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .fill(AppTheme.cardBg)
                                    .shadow(color: .black.opacity(0.06), radius: 2, y: 1)
                            } else {
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .fill(AppTheme.cardBg)
                                    .shadow(color: .black.opacity(0.06), radius: 2, y: 1)
                                    .matchedGeometryEffect(id: "active_segment_pill", in: pillNamespace)
                            }
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .fill(AppTheme.subtleBg)
        )
    }
}

public struct FilterPillItem<Value: Hashable>: Identifiable {
    public let value: Value
    public let label: String
    public var count: Int?
    public var dotColor: Color?
    public var id: Value { value }

    public init(value: Value, label: String, count: Int? = nil, dotColor: Color? = nil) {
        self.value = value
        self.label = label
        self.count = count
        self.dotColor = dotColor
    }
}

public struct FilterPillStrip<Value: Hashable>: View {
    @Binding public var selection: Value
    public let items: [FilterPillItem<Value>]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(selection: Binding<Value>, items: [FilterPillItem<Value>]) {
        self._selection = selection
        self.items = items
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(items) { item in
                        let isSelected = selection == item.value
                        Button {
                            if reduceMotion {
                                selection = item.value
                            } else {
                                withAnimation(AppTheme.Motion.spring) {
                                    selection = item.value
                                }
                            }
                            scrollToCenter(proxy: proxy, target: item.value, animated: !reduceMotion)
                        } label: {
                            HStack(spacing: 5) {
                                if let dotColor = item.dotColor {
                                    Circle()
                                        .fill(isSelected ? AppTheme.activePillText.opacity(0.85) : dotColor)
                                        .frame(width: 6, height: 6)
                                }
                                Text(item.label)
                                    .font(AppTheme.FontStyle.control)
                                    .lineLimit(1)
                                if let count = item.count {
                                    Text("\(count)")
                                        .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                                        .opacity(isSelected ? 0.85 : 0.7)
                                }
                            }
                            .padding(.horizontal, 11)
                            .frame(height: 30)
                            .background(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .fill(isSelected ? AppTheme.activePillBg : AppTheme.cardBg)
                            )
                            .foregroundStyle(isSelected ? AppTheme.activePillText : AppTheme.textMuted)
                            .overlay(
                                RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                    .stroke(isSelected ? Color.clear : AppTheme.border, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .id(item.value)
                    }
                }
                .padding(.horizontal, 2)
            }
            .onChange(of: selection) { _, newValue in
                scrollToCenter(proxy: proxy, target: newValue, animated: !reduceMotion)
            }
            .onAppear {
                scrollToCenter(proxy: proxy, target: selection, animated: false)
            }
        }
    }

    private func scrollToCenter(proxy: ScrollViewProxy, target: Value, animated: Bool = true) {
        Task { @MainActor in
            if animated {
                withAnimation(AppTheme.Motion.spring) {
                    proxy.scrollTo(target, anchor: .center)
                }
            } else {
                proxy.scrollTo(target, anchor: .center)
            }
        }
    }
}

// MARK: - Expandable Search Bar (ui_ux.md §5.3)

public struct ExpandableSearchBar: View {
    @Binding public var text: String
    public let placeholder: String

    public init(text: Binding<String>, placeholder: String) {
        self._text = text
        self.placeholder = placeholder
    }

    public var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(AppTheme.textSubtle)

            TextField(placeholder, text: $text)
                .font(AppTheme.FontStyle.body)
                .foregroundStyle(AppTheme.textPrimary)
                .disableAutocapitalization()
                .autocorrectionDisabled()
                .textFieldStyle(.plain)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(AppTheme.textSubtle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 38)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .fill(AppTheme.inputBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .stroke(AppTheme.inputBorder, lineWidth: 1)
        )
    }
}

// MARK: - Sticky Frosted Header & Sub-Page Header (ui_ux.md §3.2)

public struct FrostedHeaderBar<Content: View>: View {
    @ViewBuilder public let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some View {
        VStack(spacing: 0) {
            content()
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            Rectangle()
                .fill(AppTheme.border)
                .frame(height: 1)
        }
        .background(AppTheme.barBg.ignoresSafeArea(edges: .top))
    }
}

public struct SubPageHeaderBar<Trailing: View>: View {
    public let title: String
    public var subtitle: String?
    public let onBack: () -> Void
    @ViewBuilder public let trailing: () -> Trailing

    public init(
        title: String,
        subtitle: String? = nil,
        onBack: @escaping () -> Void,
        @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }
    ) {
        self.title = title
        self.subtitle = subtitle
        self.onBack = onBack
        self.trailing = trailing
    }

    public var body: some View {
        FrostedHeaderBar {
            HStack(spacing: 10) {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(AppTheme.textBody)
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .fill(AppTheme.subtleBg)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
                .help("Back")

                Rectangle()
                    .fill(AppTheme.border)
                    .frame(width: 1, height: 18)

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(AppTheme.FontStyle.cardTitle)
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(AppTheme.FontStyle.micro)
                            .foregroundStyle(AppTheme.textMuted)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                trailing()
            }
        }
    }
}

// MARK: - Unified Responsive Bottom Bar (ui_ux.md §3.1)

public struct BottomBarTabItem<Tab: Hashable>: Identifiable {
    public let tab: Tab
    public let label: String
    public let icon: String
    public let activeIcon: String
    public var badgeCount: Int
    public var id: Tab { tab }

    public init(
        tab: Tab,
        label: String,
        icon: String,
        activeIcon: String? = nil,
        badgeCount: Int = 0
    ) {
        self.tab = tab
        self.label = label
        self.icon = icon
        self.activeIcon = activeIcon ?? "\(icon).fill"
        self.badgeCount = badgeCount
    }
}

public struct UnifiedBottomBar<Tab: Hashable>: View {
    public let selectedTab: Tab
    public let tabs: [BottomBarTabItem<Tab>]
    public let onSelectTab: (Tab) -> Void
    public let onOpenSettings: (() -> Void)?

    public init(
        selectedTab: Tab,
        tabs: [BottomBarTabItem<Tab>],
        onSelectTab: @escaping (Tab) -> Void,
        onOpenSettings: (() -> Void)? = nil
    ) {
        self.selectedTab = selectedTab
        self.tabs = tabs
        self.onSelectTab = onSelectTab
        self.onOpenSettings = onOpenSettings
    }

    public var body: some View {
        GeometryReader { geo in
            let isDesktop = geo.size.width >= 580
            VStack(spacing: 0) {
                Rectangle()
                    .fill(AppTheme.border)
                    .frame(height: 1)

                Group {
                    if isDesktop {
                        desktopDock
                    } else {
                        mobileBar
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 54)
        .background(AppTheme.barBg.ignoresSafeArea(edges: .bottom))
    }

    private var mobileBar: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { item in
                let isActive = selectedTab == item.tab
                Button {
                    onSelectTab(item.tab)
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: isActive ? item.activeIcon : item.icon)
                            .font(.system(size: 22, weight: isActive ? .semibold : .regular))
                            .scaleEffect(isActive ? 1.06 : 1.0)
                            .foregroundStyle(isActive ? AppTheme.accent : AppTheme.textMuted)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .contentShape(Rectangle())

                        if item.badgeCount > 0 {
                            Text(item.badgeCount > 99 ? "99+" : "\(item.badgeCount)")
                                .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(AppTheme.danger))
                                .offset(x: -14, y: 6)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.label)
                .help(item.label)
            }

            if let onOpenSettings {
                Button(action: onOpenSettings) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 22, weight: .regular))
                        .foregroundStyle(AppTheme.textMuted)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
                .help("Settings")
            }
        }
        .padding(.horizontal, 6)
    }

    private var desktopDock: some View {
        HStack(spacing: 8) {
            ForEach(tabs) { item in
                let isActive = selectedTab == item.tab
                Button {
                    onSelectTab(item.tab)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isActive ? item.activeIcon : item.icon)
                            .font(.system(size: 15.5, weight: .semibold))
                        Text(item.label)
                            .font(.system(size: 13, weight: .semibold))
                        if item.badgeCount > 0 {
                            Text("\(item.badgeCount)")
                                .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(AppTheme.danger))
                                .foregroundStyle(.white)
                        }
                    }
                    .foregroundStyle(isActive ? AppTheme.activePillText : AppTheme.textMuted)
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                            .fill(isActive ? AppTheme.activePillBg : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }

            Spacer()

            if let onOpenSettings {
                Button(action: onOpenSettings) {
                    HStack(spacing: 6) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 15.5, weight: .semibold))
                        Text("Settings")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(AppTheme.textBody)
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                            .fill(AppTheme.subtleBg)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: 1120)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Auto-Scroll-to-Top ScrollView (ui_ux.md §3.2)

public struct ResettableScrollView<Trigger: Equatable, Content: View>: View {
    public let trigger: Trigger
    public var showsIndicators: Bool
    @ViewBuilder public let content: () -> Content

    private let topAnchorId = "resettable_scroll_top_anchor"

    public init(trigger: Trigger, showsIndicators: Bool = true, @ViewBuilder content: @escaping () -> Content) {
        self.trigger = trigger
        self.showsIndicators = showsIndicators
        self.content = content
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: showsIndicators) {
                VStack(spacing: 0) {
                    Color.clear
                        .frame(maxWidth: .infinity)
                        .frame(height: 1)
                        .id(topAnchorId)
                    content()
                }
                .padding(.top, -1)
            }
            .onChange(of: trigger) { _, _ in
                withAnimation(AppTheme.Motion.quick) {
                    proxy.scrollTo(topAnchorId, anchor: .top)
                }
            }
        }
    }
}

// MARK: - Feedback States: Empty, Error, Inline Confirmation & Toast (ui_ux.md §5.4 & §5.7)

public struct EmptyDashedState: View {
    public let icon: String
    public let title: String
    public var subtitle: String?
    public var ctaTitle: String?
    public var onCTA: (() -> Void)?

    public init(
        icon: String,
        title: String,
        subtitle: String? = nil,
        ctaTitle: String? = nil,
        onCTA: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.ctaTitle = ctaTitle
        self.onCTA = onCTA
    }

    public var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(AppTheme.textSubtle)
                .frame(width: 42, height: 42)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                        .fill(AppTheme.subtleBg)
                )

            Text(title)
                .font(AppTheme.FontStyle.sectionTitle)
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.center)

            if let subtitle {
                Text(subtitle)
                    .font(AppTheme.FontStyle.caption)
                    .foregroundStyle(AppTheme.textMuted)
                    .multilineTextAlignment(.center)
            }

            if let ctaTitle, let onCTA {
                Button(action: onCTA) {
                    Text(ctaTitle)
                        .font(AppTheme.FontStyle.control)
                        .foregroundStyle(AppTheme.primaryCtaText)
                        .padding(.horizontal, 16)
                        .frame(height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .fill(AppTheme.primaryCtaBg)
                        )
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .fill(AppTheme.cardBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                .foregroundStyle(AppTheme.inputBorder)
        )
    }
}

public struct ErrorRetryCard: View {
    public let title: String
    public let message: String
    public let onRetry: () -> Void

    public init(title: String, message: String, onRetry: @escaping () -> Void) {
        self.title = title
        self.message = message
        self.onRetry = onRetry
    }

    public var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 24))
                .foregroundStyle(DomainPalette.rose.solid)
                .frame(width: 44, height: 44)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                        .fill(DomainPalette.rose.softBg)
                )

            VStack(spacing: 4) {
                Text(title)
                    .font(AppTheme.FontStyle.cardTitle)
                    .foregroundStyle(AppTheme.textPrimary)
                Text(message)
                    .font(AppTheme.FontStyle.caption)
                    .foregroundStyle(AppTheme.textMuted)
                    .multilineTextAlignment(.center)
            }

            Button(action: onRetry) {
                Text("Retry")
                    .font(AppTheme.FontStyle.control)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                            .fill(AppTheme.primaryCtaBg)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .frame(maxWidth: 380)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .fill(AppTheme.cardBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                .stroke(DomainPalette.rose.border, lineWidth: 1)
        )
    }
}

public struct InlineConfirmationCard: View {
    public let message: String
    public var confirmTitle: String
    public let onCancel: () -> Void
    public let onConfirm: () -> Void

    public init(
        message: String,
        confirmTitle: String = "Confirm",
        onCancel: @escaping () -> Void,
        onConfirm: @escaping () -> Void
    ) {
        self.message = message
        self.confirmTitle = confirmTitle
        self.onCancel = onCancel
        self.onConfirm = onConfirm
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(message)
                .font(AppTheme.FontStyle.bodyMedium)
                .foregroundStyle(AppTheme.textPrimary)

            HStack(spacing: 8) {
                OutlineButton(title: "Cancel", compact: true, fullWidth: true, action: onCancel)

                Button(action: onConfirm) {
                    Text(confirmTitle)
                        .font(AppTheme.FontStyle.control)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous)
                                .fill(AppTheme.danger)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .fill(DomainPalette.rose.softBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                .stroke(DomainPalette.rose.border, lineWidth: 1)
        )
    }
}

public struct ToastOverlay: View {
    @Environment(ToastCenter.self) private var toast

    public init() {}

    public var body: some View {
        if let current = toast.current {
            HStack(spacing: 10) {
                Image(systemName: current.isError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(current.isError ? Color.white : DomainPalette.emerald.dot)

                Text(current.text)
                    .font(AppTheme.FontStyle.control)
                    .foregroundStyle(.white)
                    .lineLimit(2)

                if let undoLabel = current.undoLabel {
                    Button {
                        toast.triggerUndo()
                    } label: {
                        Text(undoLabel)
                            .font(.system(size: 12, weight: .bold))
                            .underline()
                            .foregroundStyle(AppTheme.toastUndo)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .fill(current.isError ? AppTheme.toastErrorBg : AppTheme.toastBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .stroke(AppTheme.toastBorder, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
            .padding(.horizontal, 16)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .onTapGesture {
                toast.dismiss()
            }
        }
    }
}

// MARK: - Responsive Inspector Sheet Sizing (Auto-Resize on macOS & iOS)

#if os(macOS)
import AppKit

private struct MacSheetSizeSynchronizer: NSViewRepresentable {
    let width: CGFloat
    let height: CGFloat

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            resizeWindow(for: view, animated: false)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            resizeWindow(for: nsView, animated: true)
        }
    }

    private func resizeWindow(for view: NSView, animated: Bool) {
        guard let window = view.window else { return }
        let targetContentSize = NSSize(width: round(width), height: round(height))
        let currentContentSize = window.contentRect(forFrameRect: window.frame).size
        guard abs(currentContentSize.width - targetContentSize.width) > 1 ||
              abs(currentContentSize.height - targetContentSize.height) > 1 else {
            return
        }

        let newFrameSize = window.frameRect(forContentRect: NSRect(origin: .zero, size: targetContentSize)).size
        var newFrame = window.frame
        let deltaY = newFrameSize.height - newFrame.size.height
        let deltaX = newFrameSize.width - newFrame.size.width
        newFrame.origin.y -= deltaY
        newFrame.origin.x -= deltaX / 2
        newFrame.size = newFrameSize
        window.setFrame(newFrame, display: true, animate: animated)
    }
}

private struct MacSheetOutsideClickMonitor: NSViewRepresentable {
    let onDismiss: @MainActor () -> Void

    @MainActor
    final class Coordinator {
        var monitor: Any?
        weak var hostView: NSView?
        var onDismiss: @MainActor () -> Void

        init(onDismiss: @escaping @MainActor () -> Void) {
            self.onDismiss = onDismiss
        }

        func installIfNeeded(on view: NSView) {
            hostView = view
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
                let clickedWindowNumber = event.windowNumber
                let shouldConsume: Bool = MainActor.assumeIsolated {
                    guard let self,
                          let sheetWindow = self.hostView?.window,
                          let parentWindow = sheetWindow.sheetParent,
                          sheetWindow.attachedSheet == nil,
                          clickedWindowNumber == parentWindow.windowNumber else {
                        return false
                    }
                    let dismissAction = self.onDismiss
                    DispatchQueue.main.async {
                        dismissAction()
                    }
                    return true
                }
                return shouldConsume ? nil : event
            }
        }

        func teardown() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onDismiss: onDismiss)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        context.coordinator.installIfNeeded(on: view)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.onDismiss = onDismiss
        context.coordinator.installIfNeeded(on: nsView)
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.teardown()
    }
}
#endif

public struct DismissOnOutsideClickModifier: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    public let onDismiss: (() -> Void)?

    public init(onDismiss: (() -> Void)? = nil) {
        self.onDismiss = onDismiss
    }

    public func body(content: Content) -> some View {
        #if os(macOS)
        content
            .background(
                MacSheetOutsideClickMonitor {
                    if let onDismiss {
                        onDismiss()
                    } else {
                        dismiss()
                    }
                }
            )
        #else
        content
        #endif
    }
}

public struct ResponsiveInspectorSheetModifier: ViewModifier {
    public let width: CGFloat
    public let height: CGFloat

    #if !os(macOS)
    @State private var selectedDetent: PresentationDetent
    #endif

    public init(width: CGFloat, height: CGFloat) {
        self.width = width
        self.height = height
        #if !os(macOS)
        self._selectedDetent = State(initialValue: .height(height))
        #endif
    }

    public func body(content: Content) -> some View {
        #if os(macOS)
        content
            .frame(width: width, height: height)
            .background(MacSheetSizeSynchronizer(width: width, height: height))
            .dismissOnOutsideClick()
        #else
        content
            .presentationDetents([.height(height), .large], selection: $selectedDetent)
            .presentationDragIndicator(.visible)
            .onChange(of: height) { _, newHeight in
                if selectedDetent != .large {
                    selectedDetent = .height(newHeight)
                }
            }
        #endif
    }
}

public extension View {
    func responsiveInspectorSheet(width: CGFloat, height: CGFloat) -> some View {
        modifier(ResponsiveInspectorSheetModifier(width: width, height: height))
    }

    func dismissOnOutsideClick(onDismiss: (() -> Void)? = nil) -> some View {
        modifier(DismissOnOutsideClickModifier(onDismiss: onDismiss))
    }
}

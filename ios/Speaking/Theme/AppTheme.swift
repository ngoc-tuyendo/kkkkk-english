import SwiftUI
import Observation
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// MARK: - Bundle Resource Locator (Supports both Xcode App Target & SwiftPM)

public extension Bundle {
    static var speakingResources: Bundle {
        #if SWIFT_PACKAGE
        return Bundle.module
        #else
        return Bundle.main
        #endif
    }
}

// MARK: - Adaptive Color Helper (100% Light + Dark Parity across iOS & macOS)

public extension Color {
    static func hex(_ hex: UInt32, alpha: Double = 1.0) -> Color {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        return Color(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    static func adaptive(
        light: UInt32,
        lightAlpha: Double = 1.0,
        dark: UInt32,
        darkAlpha: Double = 1.0
    ) -> Color {
        #if os(iOS)
        return Color(UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let hex = isDark ? dark : light
            let alpha = isDark ? darkAlpha : lightAlpha
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: CGFloat(alpha)
            )
        })
        #elseif os(macOS)
        return Color(NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [.darkAqua, .aqua])
            let isDark = match == .darkAqua
            let hex = isDark ? dark : light
            let alpha = isDark ? darkAlpha : lightAlpha
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: CGFloat(alpha)
            )
        })
        #else
        return Color.hex(light, alpha: lightAlpha)
        #endif
    }
}

// MARK: - Centralized Semantic Domain Palette (ui_ux.md §2.4 & spec.md §6.1)

public struct DomainPalette: Sendable {
    public let softBg: Color
    public let text: Color
    public let border: Color
    public let solid: Color
    public let dot: Color

    public init(softBg: Color, text: Color, border: Color, solid: Color, dot: Color) {
        self.softBg = softBg
        self.text = text
        self.border = border
        self.solid = solid
        self.dot = dot
    }

    public static let blue = DomainPalette(
        softBg: .adaptive(light: 0xEFF6FF, dark: 0x172554, darkAlpha: 0.55),
        text: .adaptive(light: 0x1E40AF, dark: 0xBFDBFE),
        border: .adaptive(light: 0xBFDBFE, lightAlpha: 0.85, dark: 0x1E40AF, darkAlpha: 0.75),
        solid: .adaptive(light: 0x2563EB, dark: 0x60A5FA),
        dot: .adaptive(light: 0x3B82F6, dark: 0x60A5FA)
    )

    public static let violet = DomainPalette(
        softBg: .adaptive(light: 0xF5F3FF, dark: 0x2E1065, darkAlpha: 0.55),
        text: .adaptive(light: 0x5B21B6, dark: 0xDDD6FE),
        border: .adaptive(light: 0xDDD6FE, lightAlpha: 0.85, dark: 0x5B21B6, darkAlpha: 0.75),
        solid: .adaptive(light: 0x7C3AED, dark: 0xA78BFA),
        dot: .adaptive(light: 0x8B5CF6, dark: 0xA78BFA)
    )

    public static let orange = DomainPalette(
        softBg: .adaptive(light: 0xFFF7ED, dark: 0x431407, darkAlpha: 0.55),
        text: .adaptive(light: 0x9A3412, dark: 0xFED7AA),
        border: .adaptive(light: 0xFED7AA, lightAlpha: 0.85, dark: 0x9A3412, darkAlpha: 0.75),
        solid: .adaptive(light: 0xEA580C, dark: 0xFB923C),
        dot: .adaptive(light: 0xF97316, dark: 0xFB923C)
    )

    public static let teal = DomainPalette(
        softBg: .adaptive(light: 0xF0FDFA, dark: 0x042F2E, darkAlpha: 0.55),
        text: .adaptive(light: 0x115E59, dark: 0x99F6E4),
        border: .adaptive(light: 0x99F6E4, lightAlpha: 0.85, dark: 0x115E59, darkAlpha: 0.75),
        solid: .adaptive(light: 0x0D9488, dark: 0x2DD4BF),
        dot: .adaptive(light: 0x14B8A6, dark: 0x2DD4BF)
    )

    public static let indigo = DomainPalette(
        softBg: .adaptive(light: 0xEEF2FF, dark: 0x1E1B4B, darkAlpha: 0.55),
        text: .adaptive(light: 0x3730A3, dark: 0xC7D2FE),
        border: .adaptive(light: 0xC7D2FE, lightAlpha: 0.85, dark: 0x3730A3, darkAlpha: 0.75),
        solid: .adaptive(light: 0x4F46E5, dark: 0x818CF8),
        dot: .adaptive(light: 0x6366F1, dark: 0x818CF8)
    )

    public static let emerald = DomainPalette(
        softBg: .adaptive(light: 0xECFDF5, dark: 0x022C22, darkAlpha: 0.60),
        text: .adaptive(light: 0x047857, dark: 0x6EE7B7),
        border: .adaptive(light: 0xA7F3D0, dark: 0x065F46),
        solid: .adaptive(light: 0x059669, dark: 0x34D399),
        dot: .adaptive(light: 0x10B981, dark: 0x34D399)
    )

    public static let amber = DomainPalette(
        softBg: .adaptive(light: 0xFFFBEB, dark: 0x451A03, darkAlpha: 0.45),
        text: .adaptive(light: 0x92400E, dark: 0xFDE68A),
        border: .adaptive(light: 0xFDE68A, dark: 0x92400E),
        solid: .adaptive(light: 0xD97706, dark: 0xFBBF24),
        dot: .adaptive(light: 0xF59E0B, dark: 0xFBBF24)
    )

    public static let rose = DomainPalette(
        softBg: .adaptive(light: 0xFFF1F2, dark: 0x4C0519, darkAlpha: 0.50),
        text: .adaptive(light: 0x9F1239, dark: 0xFECDD3),
        border: .adaptive(light: 0xFECDD3, dark: 0x9F1239, darkAlpha: 0.80),
        solid: .adaptive(light: 0xE11D48, dark: 0xFB7185),
        dot: .adaptive(light: 0xF43F5E, dark: 0xFB7185)
    )

    public static let allEight: [DomainPalette] = [
        .blue, .violet, .orange, .teal, .emerald, .rose, .indigo, .amber
    ]

    /// Deterministic rotating palette for fallback / dynamic verbs.
    public static func forIndex(_ index: Int) -> DomainPalette {
        allEight[abs(index) % allEight.count]
    }

    /// Unified score threshold palette (ui_ux.md §2.3).
    public static func forScore(_ percent: Double) -> DomainPalette {
        switch percent {
        case 80...: return .emerald
        case 65..<80: return .blue
        case 45..<65: return .amber
        default: return .rose
        }
    }
}

// MARK: - Universal Design System Tokens (ui_ux.md §2)

public enum AppTheme {
    // §2.1 Neutral Surfaces (translucent glass for ambient wallpaper per ui_ux.md)
    public static let pageBg = Color.adaptive(light: 0xF8FAFC, dark: 0x020617)
    public static let cardBg = Color.adaptive(light: 0xFFFFFF, lightAlpha: 0.84, dark: 0x0F172A, darkAlpha: 0.80)
    public static let barBg = Color.adaptive(light: 0xFFFFFF, lightAlpha: 0.86, dark: 0x0F172A, darkAlpha: 0.84)
    public static let subtleBg = Color.adaptive(light: 0xF1F5F9, lightAlpha: 0.84, dark: 0x1E293B, darkAlpha: 0.78)
    public static let nestedBg = Color.adaptive(light: 0xF8FAFC, lightAlpha: 0.76, dark: 0x1E293B, darkAlpha: 0.52)
    public static let inputBg = Color.adaptive(light: 0xFFFFFF, lightAlpha: 0.90, dark: 0x020617, darkAlpha: 0.84)
    public static let backdrop = Color.hex(0x020617, alpha: 0.50)

    // §2.1 Borders & Dividers
    public static let border = Color.adaptive(light: 0xE2E8F0, dark: 0x1E293B)
    public static let inputBorder = Color.adaptive(light: 0xE2E8F0, dark: 0x334155)
    public static let divider = Color.adaptive(light: 0xF1F5F9, dark: 0x1E293B)
    public static let activeBorder = Color.adaptive(light: 0xCBD5E1, dark: 0x334155)

    // §2.1 Text Hierarchy (Levels 1–4)
    public static let textPrimary = Color.adaptive(light: 0x0F172A, dark: 0xF8FAFC)
    public static let textBody = Color.adaptive(light: 0x334155, dark: 0xE2E8F0)
    public static let textMuted = Color.adaptive(light: 0x64748B, dark: 0x94A3B8)
    public static let textSubtle = Color.adaptive(light: 0x94A3B8, dark: 0x64748B)

    // §2.2 Action & Status Tokens
    public static let primaryCtaBg = Color.adaptive(light: 0x0F172A, dark: 0x2563EB)
    public static let primaryCtaText = Color.white
    public static let disabledBg = Color.adaptive(light: 0xE2E8F0, dark: 0x334155)
    public static let disabledText = Color.adaptive(light: 0x94A3B8, dark: 0x64748B)

    public static let activePillBg = Color.adaptive(light: 0x0F172A, dark: 0xF1F5F9)
    public static let activePillText = Color.adaptive(light: 0xFFFFFF, dark: 0x0F172A)

    public static let accent = Color.adaptive(light: 0x2563EB, dark: 0x60A5FA)
    public static let selectedBg = Color.adaptive(light: 0xEFF6FF, lightAlpha: 0.70, dark: 0x172554, darkAlpha: 0.45)
    public static let selectedBorder = Color.adaptive(light: 0x60A5FA, dark: 0x3B82F6)

    public static let success = Color.adaptive(light: 0x059669, dark: 0x10B981)
    public static let warning = Color.adaptive(light: 0xD97706, dark: 0xF59E0B)
    public static let danger = Color.adaptive(light: 0xE11D48, dark: 0xF43F5E)

    public static let toastBg = Color.adaptive(light: 0x0F172A, dark: 0x1E293B)
    public static let toastErrorBg = Color.hex(0xBE123C)
    public static let toastBorder = Color.hex(0x334155, alpha: 0.65)
    public static let toastUndo = Color.hex(0xFCD34D)

    // §2.5 Radius Scale (use style: .continuous)
    public enum Radius {
        public static let xs: CGFloat = 6
        public static let sm: CGFloat = 8
        public static let md: CGFloat = 12
        public static let lg: CGFloat = 16
        public static let sheet: CGFloat = 24
    }

    // §2.5 Motion Curves
    public enum Motion {
        public static let spring = Animation.spring(response: 0.30, dampingFraction: 0.86)
        public static let sheet = Animation.spring(response: 0.34, dampingFraction: 0.88)
        public static let quick = Animation.easeOut(duration: 0.20)
        public static let flip = Animation.spring(response: 0.26, dampingFraction: 0.84)
    }

    // §2.5 Type Scale
    public enum FontStyle {
        public static let hero = Font.system(size: 22, weight: .heavy, design: .default)
        public static let pageTitle = Font.system(size: 18, weight: .heavy, design: .default)
        public static let cardTitle = Font.system(size: 15, weight: .bold, design: .default)
        public static let sectionTitle = Font.system(size: 14, weight: .bold, design: .default)
        public static let body = Font.system(size: 13.5, weight: .regular, design: .default)
        public static let bodyMedium = Font.system(size: 13.5, weight: .medium, design: .default)
        public static let control = Font.system(size: 12, weight: .semibold, design: .default)
        public static let caption = Font.system(size: 12, weight: .regular, design: .default)
        public static let micro = Font.system(size: 11, weight: .semibold, design: .default)
        public static let microHeader = Font.system(size: 11, weight: .bold, design: .default)
    }
}

// MARK: - Theme Mode (Unified with spec.md §3 AppSettings.themeMode)

public enum ThemeMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .system: return "Auto"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    public var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

// MARK: - Global Toast Center (ui_ux.md §5.7)

public struct ToastMessage: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let text: String
    public let isError: Bool
    public let undoLabel: String?

    public static func == (lhs: ToastMessage, rhs: ToastMessage) -> Bool {
        lhs.id == rhs.id
    }
}

@MainActor
@Observable
public final class ToastCenter {
    public var current: ToastMessage?
    private var undoAction: (() -> Void)?
    private var dismissTask: Task<Void, Never>?

    public init() {}

    public func show(
        _ text: String,
        isError: Bool = false,
        undoLabel: String? = nil,
        onUndo: (() -> Void)? = nil
    ) {
        dismissTask?.cancel()
        undoAction = onUndo
        withAnimation(AppTheme.Motion.spring) {
            current = ToastMessage(text: text, isError: isError, undoLabel: undoLabel)
        }
        dismissTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                self?.dismiss()
            }
        }
    }

    public func triggerUndo() {
        let action = undoAction
        dismiss()
        action?()
    }

    public func dismiss() {
        dismissTask?.cancel()
        undoAction = nil
        withAnimation(AppTheme.Motion.quick) {
            current = nil
        }
    }
}

// MARK: - Diacritic-Insensitive Search Helper (ui_ux.md §7 & spec.md §5.1)

public extension String {
    func normalizedForSearch() -> String {
        self
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "D")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
    }

    func matchesQuery(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return true }
        return self.normalizedForSearch().contains(q.normalizedForSearch())
    }
}

// MARK: - Cross-Platform View Helpers & Native Edge-Swipe-Back

public extension View {
    @ViewBuilder
    func disableAutocapitalization() -> some View {
        #if os(iOS)
        self.textInputAutocapitalization(.never)
        #else
        self
        #endif
    }

    @ViewBuilder
    func hideNavigationChrome() -> some View {
        #if os(iOS)
        self
            .toolbar(.hidden, for: .navigationBar)
            .navigationBarBackButtonHidden(true)
        #else
        self
            .navigationBarBackButtonHidden(true)
        #endif
    }

    /// Smooth left-edge swipe-right gesture for fullScreenCover/sheet views and macOS.
    func edgeSwipeBack(enabled: Bool = true, onBack: @escaping () -> Void) -> some View {
        self.modifier(InteractiveEdgeSwipeBackModifier(enabled: enabled, onBack: onBack))
    }
}

private struct InteractiveEdgeSwipeBackModifier: ViewModifier {
    let enabled: Bool
    let onBack: () -> Void

    @State private var dragOffset: CGFloat = 0
    @State private var isEdgeTracking: Bool = false

    private let edgeWidth: CGFloat = 32
    private let dismissThreshold: CGFloat = 90
    private let predictedThreshold: CGFloat = 160

    func body(content: Content) -> some View {
        content
            .offset(x: dragOffset)
            .shadow(
                color: Color.black.opacity(dragOffset > 0 ? 0.14 : 0),
                radius: 12,
                x: -4,
                y: 0
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: 12, coordinateSpace: .local)
                    .onChanged { value in
                        guard enabled else { return }
                        if !isEdgeTracking {
                            let startedAtLeftEdge = value.startLocation.x <= edgeWidth
                            let isHorizontalRight = value.translation.width > 0 &&
                                value.translation.width > abs(value.translation.height) * 1.2
                            if startedAtLeftEdge && isHorizontalRight {
                                isEdgeTracking = true
                            } else {
                                return
                            }
                        }
                        dragOffset = max(0, value.translation.width)
                    }
                    .onEnded { value in
                        guard isEdgeTracking else { return }
                        isEdgeTracking = false
                        let shouldDismiss = value.translation.width > dismissThreshold ||
                            value.predictedEndTranslation.width > predictedThreshold
                        if shouldDismiss {
                            withAnimation(AppTheme.Motion.quick) {
                                dragOffset = 420
                            }
                            Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(140))
                                dragOffset = 0
                                onBack()
                            }
                        } else {
                            withAnimation(AppTheme.Motion.spring) {
                                dragOffset = 0
                            }
                        }
                    }
            )
    }
}

import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// MARK: - Safe SF Symbol Helper (spec.md §4 Rule 7 fallback)

public enum SafeSFSymbol {
    public static func resolvedName(_ name: String) -> String {
        guard !name.isEmpty else { return "text.quote" }
        #if os(iOS)
        if UIImage(systemName: name) != nil {
            return name
        }
        return "text.quote"
        #elseif os(macOS)
        if NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil {
            return name
        }
        return "text.quote"
        #else
        return name
        #endif
    }
}

// MARK: - Domain Badges & Micro Chips

public struct VerbPillBadge: View {
    public let verb: VerbID
    public let palette: DomainPalette
    public var compact: Bool

    public init(verb: VerbID, palette: DomainPalette, compact: Bool = false) {
        self.verb = verb
        self.palette = palette
        self.compact = compact
    }

    public var body: some View {
        Text(verb.rawValue)
            .font(.system(size: compact ? 10 : 11, weight: .heavy))
            .tracking(0.3)
            .foregroundStyle(palette.text)
            .padding(.horizontal, compact ? 6 : 8)
            .padding(.vertical, compact ? 2 : 3)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                    .fill(palette.softBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                    .stroke(palette.border, lineWidth: 1)
            )
    }
}

public struct LogicChipBadge: View {
    public let logic: LogicType

    public init(logic: LogicType) {
        self.logic = logic
    }

    public var body: some View {
        Text(logic.shortLabel)
            .font(AppTheme.FontStyle.micro)
            .foregroundStyle(AppTheme.textBody)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                Capsule()
                    .fill(AppTheme.subtleBg)
            )
            .overlay(
                Capsule()
                    .stroke(AppTheme.border, lineWidth: 1)
            )
    }
}

public struct VIngTrapBadge: View {
    public init() {}

    public var body: some View {
        Text("+V-ing")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(DomainPalette.amber.text)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                    .fill(DomainPalette.amber.softBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                    .stroke(DomainPalette.amber.border, lineWidth: 1)
            )
    }
}

public struct TierPillBadge: View {
    public let tier: Int

    public init(tier: Int) {
        self.tier = tier
    }

    public var body: some View {
        Text(tier == 1 ? "80/20" : "Tier 2")
            .font(.system(size: 10, weight: .bold).monospacedDigit())
            .foregroundStyle(tier == 1 ? DomainPalette.blue.text : AppTheme.textMuted)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                    .fill(tier == 1 ? DomainPalette.blue.softBg : AppTheme.subtleBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                    .stroke(tier == 1 ? DomainPalette.blue.border : AppTheme.border, lineWidth: 1)
            )
    }
}

public struct TTSRateSelector: View {
    public let selectedRate: Double
    public let onSelect: (Double) -> Void

    public init(selectedRate: Double, onSelect: @escaping (Double) -> Void) {
        self.selectedRate = selectedRate
        self.onSelect = onSelect
    }

    public var body: some View {
        HStack(spacing: 4) {
            ForEach(AppSettings.supportedRates, id: \.self) { rate in
                let isSelected = abs(selectedRate - rate) < 0.01
                Button {
                    onSelect(rate)
                } label: {
                    Text(rateLabel(rate))
                        .font(.system(size: 11, weight: .bold).monospacedDigit())
                        .foregroundStyle(isSelected ? AppTheme.activePillText : AppTheme.textMuted)
                        .padding(.horizontal, 8)
                        .frame(height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.Radius.xs, style: .continuous)
                                .fill(isSelected ? AppTheme.activePillBg : AppTheme.subtleBg)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Speech speed \(rateLabel(rate))")
            }
        }
    }

    private func rateLabel(_ rate: Double) -> String {
        if abs(rate - 1.15) < 0.01 { return "1.15x" }
        return String(format: "%.1fx", rate)
    }
}

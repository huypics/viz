import SwiftUI

enum VizTheme {
    static let colorScheme: ColorScheme = .dark
    static let screenMargin = VizSpacing.s16
}

enum VizColors {
    static let backgroundPrimary = Color.black
    static let backgroundSecondary = Color(red: 0.075, green: 0.080, blue: 0.092)
    static let surfaceElevated = Color(red: 0.105, green: 0.112, blue: 0.130)
    static let surfaceSelected = Color(red: 0.060, green: 0.23, blue: 0.22)
    static let textPrimary = Color.white
    static let textSecondary = Color(red: 0.72, green: 0.75, blue: 0.78)
    static let textTertiary = Color(red: 0.58, green: 0.62, blue: 0.66)
    static let disabled = Color(red: 0.52, green: 0.55, blue: 0.59)
    static let accent = Color.mint
    static let accentForeground = Color.black
    static let border = Color.white.opacity(0.20)
    static let separator = Color.white.opacity(0.13)
    static let error = Color.red
    static let warning = Color.orange
    static let trackText = Color(red: 0.25, green: 0.78, blue: 0.68)
    static let trackSticker = Color(red: 0.91, green: 0.48, blue: 0.65)
    static let trackImage = Color(red: 0.39, green: 0.64, blue: 0.91)
    static let trackMusic = Color(red: 0.64, green: 0.51, blue: 0.88)
    static let trackSound = Color(red: 0.93, green: 0.67, blue: 0.32)
    static let trackVoice = Color(red: 0.91, green: 0.48, blue: 0.40)
}

enum VizTimelineLayout {
    static let mainHeight: CGFloat = 58
    static let layerHeight: CGFloat = 40
    static let rowGap: CGFloat = 5
    static let maxLayerHeight: CGFloat = 184
    static let pointsPerSecond: CGFloat = 60
    static func movedStart(origin: Double, translation: CGFloat, width: CGFloat, range: ClosedRange<Double>, length: Double) -> Double {
        let proposed = origin + Double(translation / max(1, width)) * (range.upperBound - range.lowerBound)
        return min(max(range.lowerBound, proposed), max(range.lowerBound, range.upperBound - length))
    }
    static func snappedStart(_ proposed: Double, length: Double, boundaries: [Double], tolerance: Double, range: ClosedRange<Double>) -> Double {
        let maximum = max(range.lowerBound, range.upperBound - length)
        let candidates = boundaries.flatMap { [$0, $0 - length] }.filter { $0 >= range.lowerBound && $0 <= maximum }
        guard let closest = candidates.min(by: { abs($0 - proposed) < abs($1 - proposed) }), abs(closest - proposed) <= tolerance else { return proposed }
        return closest
    }
}

enum VizSpacing {
    static let s4: CGFloat = 4
    static let s8: CGFloat = 8
    static let s12: CGFloat = 12
    static let s16: CGFloat = 16
    static let s20: CGFloat = 20
    static let s24: CGFloat = 24
    static let s32: CGFloat = 32
}

enum VizCorners {
    static let extraSmall: CGFloat = 5
    static let small: CGFloat = 8
    static let medium: CGFloat = 12
    static let large: CGFloat = 16
    static let extraLarge: CGFloat = 24
    static let button = large
    static let card = large
    static let sheet = extraLarge
    static let thumbnail = small
}

enum VizTypography {
    // Five native text styles keep Dynamic Type behavior while limiting visual sizes.
    static let screenHeading: Font = .system(.title, weight: .semibold)
    static let sectionHeading: Font = .system(.title3, weight: .semibold)
    static let body: Font = .system(.body)
    static let label: Font = .system(.subheadline, weight: .medium)
    static let caption: Font = .system(.caption)
    static let timecode: Font = .system(.caption, design: .monospaced, weight: .medium)
}

enum VizButtonStyles {
    struct Primary: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.font(VizTypography.label)
                .foregroundStyle(VizColors.accentForeground)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(VizColors.accent, in: RoundedRectangle(cornerRadius: VizCorners.button))
                .opacity(configuration.isPressed ? 0.76 : 1)
                .scaleEffect(configuration.isPressed ? 0.98 : 1)
        }
    }
    struct Secondary: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.font(VizTypography.label)
                .foregroundStyle(VizColors.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(VizColors.surfaceElevated, in: RoundedRectangle(cornerRadius: VizCorners.button))
                .overlay(RoundedRectangle(cornerRadius: VizCorners.button).stroke(VizColors.border, lineWidth: 1))
                .opacity(configuration.isPressed ? 0.7 : 1)
        }
    }
    struct SelectionRow: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.font(VizTypography.label)
                .foregroundStyle(VizColors.textPrimary)
                .padding(.horizontal, VizSpacing.s16)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(VizColors.surfaceElevated, in: RoundedRectangle(cornerRadius: VizCorners.button))
                .overlay(RoundedRectangle(cornerRadius: VizCorners.button).stroke(VizColors.border, lineWidth: 1))
                .opacity(configuration.isPressed ? 0.7 : 1)
        }
    }
    struct Tertiary: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.font(VizTypography.label)
                .foregroundStyle(VizColors.textPrimary)
                .frame(minHeight: 44)
                .padding(.horizontal, VizSpacing.s12)
                .opacity(configuration.isPressed ? 0.6 : 1)
        }
    }
    struct Icon: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.font(.system(size: 18, weight: .semibold))
                .foregroundStyle(VizColors.textPrimary)
                .frame(width: 44, height: 44)
                .background(VizColors.surfaceElevated, in: Circle())
                .opacity(configuration.isPressed ? 0.65 : 1)
        }
    }
    struct Destructive: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.font(VizTypography.label)
                .foregroundStyle(VizColors.error)
                .frame(minHeight: 44)
                .padding(.horizontal, VizSpacing.s12)
                .opacity(configuration.isPressed ? 0.6 : 1)
        }
    }
    struct Toolbar: ButtonStyle {
        @Environment(\.isEnabled) private var isEnabled
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.foregroundStyle(isEnabled ? VizColors.textPrimary : VizColors.disabled)
                .frame(minWidth: 60, minHeight: 52)
                .opacity(configuration.isPressed ? 0.55 : 1)
        }
    }
}

enum VizComponents {
    struct PanelHeader: View {
        let title: LocalizedStringKey
        let done: () -> Void
        var body: some View {
            HStack {
                Text(title).font(VizTypography.sectionHeading)
                Spacer()
                Button("Done", action: done).buttonStyle(VizButtonStyles.Tertiary())
            }
            .foregroundStyle(VizColors.textPrimary)
            .padding(.horizontal, VizSpacing.s16)
            .frame(minHeight: 52)
        }
    }
    struct EmptyState: View {
        let symbol: String
        let title: LocalizedStringKey
        let message: LocalizedStringKey
        var body: some View {
            VStack(spacing: VizSpacing.s12) {
                Image(systemName: symbol).font(.system(size: 32)).foregroundStyle(VizColors.textSecondary)
                Text(title).font(VizTypography.sectionHeading)
                Text(message).font(VizTypography.body).foregroundStyle(VizColors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity).padding(VizSpacing.s32)
        }
    }
}

// Compatibility names keep existing feature views working while they migrate to semantic tokens.
enum VizDesign {
    static let canvas = VizColors.backgroundPrimary
    static let elevated = VizColors.backgroundSecondary
    static let panel = VizColors.surfaceElevated
    static let primaryText = VizColors.textPrimary
    static let secondaryText = VizColors.textSecondary
    static let disabledText = VizColors.disabled
    static let divider = VizColors.separator
    static let accent = VizColors.accent
    static let warning = VizColors.warning
    static let destructive = VizColors.error
    static let horizontalInset = VizSpacing.s20
    static let smallRadius = VizCorners.small
    static let cardRadius = VizCorners.card
    static let controlCornerRadius = VizCorners.button
    static let minimumTouch: CGFloat = 44
    static let spacing = VizSpacing.s8
}

extension View {
    @ViewBuilder func vizFloatingControl() -> some View {
        if #available(iOS 26.0, *) { glassEffect(.regular, in: Circle()) }
        else { background(VizColors.surfaceElevated, in: Circle()) }
    }
}

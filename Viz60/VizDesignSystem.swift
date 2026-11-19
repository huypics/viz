import SwiftUI

/// Shared visual language across the creative workspace and utility screens.
enum VizDesignMetrics {
    static let pageInset: CGFloat = 20
    static let sectionGap: CGFloat = 24
    static let stackGap: CGFloat = 12
    static let cardRadius: CGFloat = 18
    static let controlRadius: CGFloat = 14
    static let hitSize: CGFloat = 44
    static let accent = Color.cyan
    static let pageBackground = Color(uiColor: .systemBackground)
    static let controlSurface = Color(uiColor: .secondarySystemBackground)
    static let secondaryText = Color.secondary
    static let hairline = Color.primary.opacity(0.075)
    static let mediaWell = Color(red: 0.075, green: 0.088, blue: 0.10)
    static let quickMotion = Animation.easeOut(duration: 0.18)
    static let navigationMotion = Animation.spring(response: 0.34, dampingFraction: 0.88)
}

struct VizHeaderIconButton: View {
    let symbol: String
    let label: String
    let id: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: VizDesignMetrics.hitSize, height: VizDesignMetrics.hitSize)
                .background(VizDesignMetrics.controlSurface.opacity(0.8), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(VizPressStyle())
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}

struct VizPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(reduceMotion ? nil : VizDesignMetrics.quickMotion, value: configuration.isPressed)
    }
}

enum VizRootTab: String, CaseIterable, Identifiable {
    case projects, filters, settings
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var icon: VizIcon {
        switch self {
        case .projects: .film
        case .filters: .trim
        case .settings: .adjust
        }
    }
}

struct VizBottomNavigation: View {
    @Binding var selection: String
    var body: some View {
        HStack(spacing: 4) {
            ForEach(VizRootTab.allCases) { tab in
                let isSelected = selection == tab.rawValue
                Button {
                    withAnimation(VizDesignMetrics.quickMotion) { selection = tab.rawValue }
                } label: {
                    VStack(spacing: 3) {
                        tab.icon.image.resizable().scaledToFit().frame(width: 19, height: 19)
                        Text(tab.title).font(.system(size: 10, weight: isSelected ? .semibold : .medium, design: .rounded))
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? VizDesignMetrics.accent : Color.secondary)
                    .frame(maxWidth: .infinity).frame(height: 49)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(VizDesignMetrics.accent.opacity(0.11))
                        }
                    }
                    .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .buttonStyle(VizPressStyle())
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("tab.\(tab.rawValue)")
            }
        }
        .padding(4)
        .frame(width: 288, height: 57)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.7))
        .shadow(color: .black.opacity(0.08), radius: 15, x: 0, y: 5)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("viz.tabBar")
    }
}

struct VizSectionEyebrow: View {
    let title: String
    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .tracking(0.9)
            .foregroundStyle(VizDesignMetrics.secondaryText)
            .accessibilityAddTraits(.isHeader)
    }
}

struct VizSettingsRow: View {
    let icon: VizIcon
    let title: String
    var value: String? = nil
    var showsDisclosure = false
    var action: (() -> Void)? = nil

    var body: some View {
        Group {
            if let action {
                Button(action: action) { rowContent }
                    .buttonStyle(.plain)
                    .contentShape(Rectangle())
            } else { rowContent }
        }
        .frame(minHeight: 54)
    }

    private var rowContent: some View {
        HStack(spacing: 12) {
            icon.image.resizable().scaledToFit().frame(width: 19, height: 19)
                .foregroundStyle(VizDesignMetrics.secondaryText)
                .frame(width: 26, height: 28)
            Text(title).font(.system(size: 14, weight: .medium, design: .rounded)).foregroundStyle(.primary)
            Spacer(minLength: 8)
            if let value {
                Text(value).font(.system(size: 12, weight: .regular, design: .rounded))
                    .foregroundStyle(VizDesignMetrics.secondaryText).lineLimit(1)
            }
            if showsDisclosure {
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary).padding(.leading, 1)
            }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct VizSettingsGroup<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(spacing: 0, content: content)
            .background(VizDesignMetrics.controlSurface.opacity(0.72), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(VizDesignMetrics.hairline, lineWidth: 0.7))
    }
}

struct VizSettingsDivider: View {
    var body: some View {
        Rectangle().fill(VizDesignMetrics.hairline).frame(height: 0.7).padding(.leading, 52)
    }
}

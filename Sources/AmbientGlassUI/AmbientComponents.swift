import SwiftUI

// MARK: - Semantic Icon Roles

/// Semantic icon tint roles calibrated to stay recognizable and high-contrast
/// across both the standard appearance and all four dark ambient-gradient themes.
public enum AmbientIconRole: Sendable, CaseIterable {
    case accent
    case connectivity
    case security
    case routing
    case diagnostics
    case hint
    case schedule
    case privacy
    case media
    case system
    case destructive

    public var color: Color {
        color(for: .standard)
    }

    /// Theme-calibrated harmonized color for this icon role.
    public func color(for theme: AmbientTheme) -> Color {
        switch self {
        case .accent:       return theme.iconColor(for: AmbientIconTone.accent)
        case .connectivity: return theme.iconColor(for: .primary)
        case .security:     return theme.iconColor(for: .secondary)
        case .routing:      return theme.iconColor(for: .warm)
        case .diagnostics:  return theme.iconColor(for: .secondary)
        case .hint:         return theme.iconColor(for: .highlight)
        case .schedule:     return theme.iconColor(for: .warm)
        case .privacy:      return theme.iconColor(for: .muted)
        case .media:        return theme.iconColor(for: AmbientIconTone.accent)
        case .system:       return theme.iconColor(for: .muted)
        case .destructive:  return theme.isAmbientGlass
            ? Color(red: 1.0, green: 0.46, blue: 0.46)
            : Color(red: 0.84, green: 0.27, blue: 0.27)
        }
    }
}

// MARK: - Theme Picker

/// Native dropdown `Picker` displaying all five `AmbientTheme` options with
/// pre-rendered circular gradient swatches and native checkmark selection.
public struct AmbientThemePicker: View {
    @Environment(\.ambientTheme) private var theme
    @AppStorage private var themeRaw: String
    private let title: String
    private let icon: String
    private let iconRole: AmbientIconRole

    public init(
        title: String? = nil,
        icon: String = "paintbrush",
        iconRole: AmbientIconRole = .schedule,
        storageKey: String = AmbientTheme.defaultStorageKey
    ) {
        self.title = title ?? AmbientStrings.localized("Appearance")
        self.icon = icon
        self.iconRole = iconRole
        _themeRaw = AppStorage(wrappedValue: AmbientTheme.standard.rawValue, storageKey)
    }

    public var body: some View {
        Picker(selection: $themeRaw) {
            ForEach(AmbientTheme.allCases) { theme in
                Label {
                    Text(theme.title)
                } icon: {
                    theme.menuSwatch
                }
                .tag(theme.rawValue)
            }
        } label: {
            Label {
                Text(title)
            } icon: {
                Image(systemName: icon)
                    .foregroundStyle(iconRole.color(for: theme))
                    .symbolRenderingMode(.hierarchical)
            }
        }
    }
}

/// Native `Toggle` controlling whether ambient cards and floating panels use Liquid Glass
/// (`.glassEffect`) or flat smoked fills (`listRowFillColor`) matching list sections.
public struct AmbientLiquidGlassToggle: View {
    @Environment(\.ambientTheme) private var theme
    @AppStorage private var isLiquidGlassEnabled: Bool
    private let title: String
    private let icon: String
    private let iconRole: AmbientIconRole

    public init(
        title: String? = nil,
        icon: String = "sparkles",
        iconRole: AmbientIconRole = .connectivity,
        storageKey: String = AmbientTheme.defaultLiquidGlassStorageKey
    ) {
        self.title = title ?? AmbientStrings.localized("Liquid Glass")
        self.icon = icon
        self.iconRole = iconRole
        _isLiquidGlassEnabled = AppStorage(wrappedValue: true, storageKey)
    }

    public var body: some View {
        Toggle(isOn: $isLiquidGlassEnabled) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: icon)
                    .foregroundStyle(iconRole.color(for: theme))
                    .symbolRenderingMode(.hierarchical)
            }
        }
    }
}

/// Native `Toggle` controlling whether colored ambient themes render the animated
/// 3×3 aurora `MeshGradient` (`true`, default) or stay on the static ambient gradient (`false`).
public struct AmbientLiveBackgroundToggle: View {
    @Environment(\.ambientTheme) private var theme
    @AppStorage private var isLiveBackgroundEnabled: Bool
    private let title: String
    private let icon: String
    private let iconRole: AmbientIconRole

    public init(
        title: String? = nil,
        icon: String = "water.waves",
        iconRole: AmbientIconRole = .hint,
        storageKey: String = AmbientTheme.defaultLiveBackgroundStorageKey
    ) {
        self.title = title ?? AmbientStrings.localized("Live Background")
        self.icon = icon
        self.iconRole = iconRole
        _isLiveBackgroundEnabled = AppStorage(wrappedValue: true, storageKey)
    }

    public var body: some View {
        Toggle(isOn: $isLiveBackgroundEnabled) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: icon)
                    .foregroundStyle(iconRole.color(for: theme))
                    .symbolRenderingMode(.hierarchical)
            }
        }
    }
}

// MARK: - Card & Row

/// Reusable glass card container with an uppercase header and optional trailing caption.
public struct AmbientCard<Content: View>: View {
    @Environment(\.ambientTheme) private var theme
    private let title: String?
    private let trailing: String?
    private let cornerRadius: CGFloat
    private let content: Content

    public init(
        title: String? = nil,
        trailing: String? = nil,
        cornerRadius: CGFloat = 12,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.trailing = trailing
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title, !title.isEmpty {
                HStack(alignment: .firstTextBaseline) {
                    Text(title.uppercased())
                        #if os(iOS)
                        .font(theme.font(.footnote, weight: .semibold))
                        #else
                        .font(theme.font(.caption, weight: .semibold))
                        #endif
                        .tracking(0.5)
                        .foregroundStyle(theme.secondaryTextColor)
                    Spacer(minLength: 8)
                    if let trailing, !trailing.isEmpty {
                        Text(trailing)
                            .font(theme.numericFont(.caption, weight: .medium))
                            .foregroundStyle(theme.secondaryTextColor)
                    }
                }
            }
            content
        }
        #if os(iOS)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        #else
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        #endif
        .frame(maxWidth: .infinity, alignment: .leading)
        .ambientGlassCard(cornerRadius: cornerRadius)
    }
}

/// Settings / menu list row with a semantic hierarchical SF Symbol icon, title,
/// optional subtitle, and optional trailing value.
public struct AmbientRow: View {
    @Environment(\.ambientTheme) private var theme
    private let title: String
    private let subtitle: String?
    private let trailing: String?
    private let icon: String
    private let role: AmbientIconRole?
    private let customColor: Color?

    public init(
        _ title: String,
        subtitle: String? = nil,
        trailing: String? = nil,
        icon: String,
        role: AmbientIconRole = .accent
    ) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing
        self.icon = icon
        self.role = role
        self.customColor = nil
    }

    public init(
        _ title: String,
        subtitle: String? = nil,
        trailing: String? = nil,
        icon: String,
        iconColor: Color
    ) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing
        self.icon = icon
        self.role = nil
        self.customColor = iconColor
    }

    public var body: some View {
        HStack(spacing: 12) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(theme.primaryTextColor)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(theme.font(.footnote))
                            .foregroundStyle(theme.secondaryTextColor)
                    }
                }
            } icon: {
                if let color = resolvedIconColor {
                    Image(systemName: icon)
                        .foregroundStyle(color)
                        .symbolRenderingMode(.hierarchical)
                } else {
                    Image(systemName: icon)
                        .foregroundStyle(.tint)
                }
            }
            .environment(\.symbolVariants, .none)

            if let trailing, !trailing.isEmpty {
                Spacer(minLength: 8)
                Text(trailing)
                    .font(theme.numericFont(.subheadline))
                    .foregroundStyle(theme.secondaryTextColor)
            }
        }
        .padding(.vertical, 2)
    }

    private var resolvedIconColor: Color? {
        if let customColor { return customColor }
        guard let role else { return nil }
        return role.color(for: theme)
    }
}

// MARK: - Badges & Status Dots

/// Semantic status tone calibrated for dark ambient gradients and standard surfaces.
public enum AmbientStatusTone: Sendable {
    case positive
    case warning
    case negative
    case neutral
    case info

    public func color(for theme: AmbientTheme) -> Color {
        switch self {
        case .positive:
            return theme.isAmbientGlass ? Color(red: 0.22, green: 0.91, blue: 0.64) : .green
        case .warning:
            return theme.isAmbientGlass ? Color(red: 1.00, green: 0.78, blue: 0.26) : .orange
        case .negative:
            return theme.isAmbientGlass ? Color(red: 1.00, green: 0.46, blue: 0.46) : .red
        case .neutral:
            return theme.isAmbientGlass ? Color.white.opacity(0.84) : .secondary
        case .info:
            return theme.accentTint ?? .accentColor
        }
    }

    /// Solid semantic fill color calibrated so white badge text stays high-contrast across all themes.
    public func solidFillColor(for theme: AmbientTheme) -> Color {
        switch self {
        case .positive:
            return Color(red: 0.14, green: 0.68, blue: 0.36)
        case .warning:
            return Color(red: 0.90, green: 0.45, blue: 0.06)
        case .negative:
            return Color(red: 0.88, green: 0.22, blue: 0.24)
        case .neutral:
            return theme.isAmbientGlass ? Color(white: 0.28, opacity: 0.94) : Color(white: 0.42)
        case .info:
            return theme.actionFillColor
        }
    }
}

/// Compact pill badge with solid semantic fill and crisp white text.
public struct AmbientBadge: View {
    @Environment(\.ambientTheme) private var theme
    private let text: String
    private let tone: AmbientStatusTone

    public init(_ text: String, tone: AmbientStatusTone = .neutral) {
        self.text = text
        self.tone = tone
    }

    public var body: some View {
        Text(text)
            .font(theme.numericFont(.caption2, weight: .semibold))
            .ambientSolidBadge(color: tone.solidFillColor(for: theme))
    }
}

public extension View {
    /// Styles a compact pill badge with a solid semantic fill and crisp white foreground text
    /// (avoiding matching text/background colors).
    func ambientSolidBadge(color: Color) -> some View {
        modifier(AmbientSolidBadgeModifier(color: color))
    }
}

private struct AmbientSolidBadgeModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    let color: Color

    func body(content: Content) -> some View {
        content
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(AmbientCapsuleActionStyle.resolvedActionFill(for: color, theme: theme), in: Capsule())
    }
}

/// Solid semantic icon-only badge (white SF Symbol over calibrated solid circle or rounded square fill).
public struct AmbientIconBadge: View {
    @Environment(\.ambientTheme) private var theme
    private let systemImage: String
    private let color: Color
    private let size: CGFloat
    private let cornerRadius: CGFloat?

    public init(
        systemImage: String,
        color: Color,
        size: CGFloat = 30,
        cornerRadius: CGFloat? = nil
    ) {
        self.systemImage = systemImage
        self.color = color
        self.size = size
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        let fill = AmbientCapsuleActionStyle.resolvedActionFill(for: color, theme: theme)
        Group {
            if let cornerRadius {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fill)
            } else {
                Circle()
                    .fill(fill)
            }
        }
        .frame(width: size, height: size)
        .overlay {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.46, weight: .bold))
                .foregroundStyle(.white)
        }
        .accessibilityHidden(true)
    }
}

/// Small circular status dot.
public struct AmbientStatusDot: View {
    @Environment(\.ambientTheme) private var theme
    private let tone: AmbientStatusTone
    private let size: CGFloat

    public init(tone: AmbientStatusTone, size: CGFloat = 8) {
        self.tone = tone
        self.size = size
    }

    public var body: some View {
        Circle()
            .fill(tone.color(for: theme))
            .frame(width: size, height: size)
    }
}

/// Geometry helper producing evenly spaced, seamless round-capped dashed ring strokes
/// for task & subtask checkboxes across AmbientGlassUI apps.
public enum AmbientDashedCircleStyle {
    public static func dashPattern(
        diameter: CGFloat,
        segments: Int = 12,
        dashRatio: CGFloat = 0.34
    ) -> [CGFloat] {
        let count = max(4, segments)
        let circumference = CGFloat.pi * max(4, diameter)
        let pitch = circumference / CGFloat(count)
        let clampedRatio = min(max(dashRatio, 0.18), 0.55)
        let dash = pitch * clampedRatio
        let gap = pitch - dash
        return [dash, gap]
    }

    public static func strokeStyle(
        diameter: CGFloat,
        lineWidth: CGFloat = 2.0,
        segments: Int = 12,
        dashRatio: CGFloat = 0.34
    ) -> StrokeStyle {
        StrokeStyle(
            lineWidth: lineWidth,
            lineCap: .round,
            dash: dashPattern(diameter: diameter, segments: segments, dashRatio: dashRatio)
        )
    }
}

// MARK: - Input Field Chrome

public extension View {
    /// Applies a clean translucent input-field surface in ambient themes without wireframe borders,
    /// keeping platform-native bordered styling in `.standard`.
    func ambientInputField(cornerRadius: CGFloat = 12) -> some View {
        modifier(AmbientInputFieldModifier(cornerRadius: cornerRadius))
    }
}

private struct AmbientInputFieldModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        if theme.isAmbientGlass {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            content
                .textFieldStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.10), in: shape)
        } else {
            content
                .textFieldStyle(.roundedBorder)
        }
    }
}

// MARK: - Empty / Loading State

/// Clean placeholder view for empty or loading screens over ambient gradients.
public struct AmbientEmptyState<Actions: View>: View {
    @Environment(\.ambientTheme) private var theme
    private let title: String
    private let systemImage: String
    private let description: String?
    private let isLoading: Bool
    private let actions: Actions

    public init(
        _ title: String,
        systemImage: String,
        description: String? = nil,
        isLoading: Bool = false,
        @ViewBuilder actions: () -> Actions
    ) {
        self.title = title
        self.systemImage = systemImage
        self.description = description
        self.isLoading = isLoading
        self.actions = actions()
    }

    public var body: some View {
        VStack(spacing: 12) {
            if isLoading {
                ProgressView()
                    .controlSize(.large)
            } else {
                Image(systemName: systemImage)
                    .font(.system(size: 36, weight: .medium))
                    .foregroundStyle(theme.accentTint ?? Color.secondary)
                    .symbolRenderingMode(.hierarchical)
            }
            Text(title)
                .font(theme.font(.headline, weight: .semibold))
                .foregroundStyle(theme.primaryTextColor)
                .multilineTextAlignment(.center)
            if let description, !description.isEmpty {
                Text(description)
                    .font(theme.font(.subheadline))
                    .foregroundStyle(theme.secondaryTextColor)
                    .multilineTextAlignment(.center)
            }
            actions
                .padding(.top, 4)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}

public extension AmbientEmptyState where Actions == EmptyView {
    init(
        _ title: String,
        systemImage: String,
        description: String? = nil,
        isLoading: Bool = false
    ) {
        self.init(title, systemImage: systemImage, description: description, isLoading: isLoading) {
            EmptyView()
        }
    }
}

// MARK: - Wrapping Flow Layout

/// Pure row-wrapping geometry shared by `AmbientFlowRow` and unit tests.
public struct AmbientFlowRowLayoutMath {
    public struct Placement: Equatable, Sendable {
        public let index: Int
        public let origin: CGPoint
        public let size: CGSize

        public init(index: Int, origin: CGPoint, size: CGSize) {
            self.index = index
            self.origin = origin
            self.size = size
        }
    }

    public static func measure(
        sizes: [CGSize],
        maxWidth: CGFloat?,
        spacing: CGFloat
    ) -> CGSize {
        guard !sizes.isEmpty else { return .zero }
        let limit = maxWidth.map { max(0, $0) } ?? .infinity
        var rowW: CGFloat = 0
        var rowH: CGFloat = 0
        var maxRowW: CGFloat = 0
        var totalH: CGFloat = 0
        var hasRowItem = false

        for raw in sizes {
            let w = limit.isFinite ? min(raw.width, limit) : raw.width
            let h = raw.height
            let needed = hasRowItem ? (rowW + spacing + w) : w
            if hasRowItem && needed > limit {
                maxRowW = max(maxRowW, rowW)
                totalH += rowH + spacing
                rowW = w
                rowH = h
            } else {
                rowW = needed
                rowH = max(rowH, h)
                hasRowItem = true
            }
        }
        maxRowW = max(maxRowW, rowW)
        totalH += rowH
        let resolvedW = limit.isFinite ? min(maxRowW, limit) : maxRowW
        return CGSize(width: resolvedW, height: totalH)
    }

    public static func place(
        sizes: [CGSize],
        in bounds: CGRect,
        spacing: CGFloat,
        alignment: HorizontalAlignment
    ) -> [Placement] {
        guard !sizes.isEmpty else { return [] }
        let limit = max(0, bounds.width)
        var rows: [[(Int, CGSize)]] = []
        var current: [(Int, CGSize)] = []
        var rowW: CGFloat = 0

        for (index, raw) in sizes.enumerated() {
            let clamped = CGSize(width: min(raw.width, limit), height: raw.height)
            let needed = current.isEmpty ? clamped.width : (rowW + spacing + clamped.width)
            if needed > limit, !current.isEmpty {
                rows.append(current)
                current = [(index, clamped)]
                rowW = clamped.width
            } else {
                current.append((index, clamped))
                rowW = needed
            }
        }
        if !current.isEmpty { rows.append(current) }

        var result: [Placement] = []
        result.reserveCapacity(sizes.count)
        var y = bounds.minY
        for row in rows {
            let totalW = row.reduce(CGFloat(0)) { $0 + $1.1.width } + spacing * CGFloat(max(0, row.count - 1))
            let rowH = row.map(\.1.height).max() ?? 0
            var x: CGFloat
            switch alignment {
            case .trailing:
                x = max(bounds.minX, bounds.maxX - totalW)
            case .center:
                x = max(bounds.minX, bounds.minX + (bounds.width - totalW) / 2)
            default:
                x = bounds.minX
            }
            for (index, sz) in row {
                let origin = CGPoint(x: x, y: y + (rowH - sz.height) / 2)
                result.append(Placement(index: index, origin: origin, size: sz))
                x += sz.width + spacing
            }
            y += rowH + spacing
        }
        return result
    }
}

/// Horizontal wrapping layout for chips, tags, and action pills with configurable row alignment.
public struct AmbientFlowRow: Layout {
    public var spacing: CGFloat
    public var alignment: HorizontalAlignment

    public init(spacing: CGFloat = 8, alignment: HorizontalAlignment = .leading) {
        self.spacing = spacing
        self.alignment = alignment
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let limit = proposal.width.map { max(0, $0) }
        let childProposal = ProposedViewSize(width: limit, height: nil)
        let sizes = subviews.map { $0.sizeThatFits(childProposal) }
        return AmbientFlowRowLayoutMath.measure(sizes: sizes, maxWidth: limit, spacing: spacing)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let limit = max(0, bounds.width)
        let childProposal = ProposedViewSize(width: limit, height: nil)
        let sizes = subviews.map { $0.sizeThatFits(childProposal) }
        let placements = AmbientFlowRowLayoutMath.place(
            sizes: sizes,
            in: bounds,
            spacing: spacing,
            alignment: alignment
        )
        for placement in placements {
            subviews[placement.index].place(
                at: placement.origin,
                proposal: ProposedViewSize(width: placement.size.width, height: placement.size.height)
            )
        }
    }
}

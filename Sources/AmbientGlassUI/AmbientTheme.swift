import SwiftUI
import CoreText
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// Six built-in visual themes: `.standard` preserves the host platform's default
/// appearance and typography, while `.cobalt`, `.emerald`, `.indigo`, `.slate`, and
/// `.amberWood` provide deep-black-top ambient-gradient canvases paired with smoked dark
/// Liquid Glass surfaces and the bundled open-source Manrope font (SIL OFL 1.1).
public enum AmbientTheme: String, CaseIterable, Identifiable, Sendable {
    case standard
    case cobalt
    case emerald
    case indigo
    case slate
    case amberWood

    /// Default `UserDefaults` key used by `.ambientGlassRoot()` and `AmbientThemePicker`.
    public static let defaultStorageKey = "ambientGlassTheme"

    public var id: String { rawValue }

    /// Localized display name (`en` / `ru` bundled in `Bundle.module`).
    public var title: String {
        switch self {
        case .standard:  return AmbientStrings.localized("Standard")
        case .cobalt:    return AmbientStrings.localized("Cobalt")
        case .emerald:   return AmbientStrings.localized("Emerald")
        case .indigo:    return AmbientStrings.localized("Indigo")
        case .slate:     return AmbientStrings.localized("Slate")
        case .amberWood: return AmbientStrings.localized("Amber Wood")
        }
    }

    /// True for the five dark ambient-gradient glass themes.
    public var isAmbientGlass: Bool {
        self != .standard
    }

    /// Bundled Manrope typography is bound strictly to the ambient themes.
    public var usesCustomFont: Bool {
        isAmbientGlass
    }

    /// Enforces `.dark` color scheme for ambient-gradient themes so foreground text and
    /// semantic indicators maintain crisp contrast across the full canvas.
    public var preferredColorScheme: ColorScheme? {
        isAmbientGlass ? .dark : nil
    }

    /// Safely resolves a stored raw value, falling back to `.standard` for unknown or missing values.
    public static func resolve(_ raw: String?) -> AmbientTheme {
        guard let raw, let theme = AmbientTheme(rawValue: raw) else {
            return .standard
        }
        return theme
    }

    /// Top-to-bottom ambient gradient stops. Empty for `.standard`.
    /// Every ambient theme holds a deep near-black obsidian top down to `0.26` before blooming
    /// smoothly into its signature color toward the bottom edge.
    public var gradientStops: [Gradient.Stop] {
        switch self {
        case .standard:
            return []
        case .cobalt:
            return [
                .init(color: Color(red: 0.020, green: 0.027, blue: 0.055), location: 0.00), // #05070E
                .init(color: Color(red: 0.031, green: 0.055, blue: 0.118), location: 0.26), // #080E1E
                .init(color: Color(red: 0.047, green: 0.110, blue: 0.275), location: 0.56), // #0C1C46
                .init(color: Color(red: 0.106, green: 0.298, blue: 0.761), location: 0.82), // #1B4CC2
                .init(color: Color(red: 0.220, green: 0.514, blue: 0.957), location: 1.00), // #3883F4
            ]
        case .emerald:
            return [
                .init(color: Color(red: 0.020, green: 0.035, blue: 0.039), location: 0.00), // #05090A
                .init(color: Color(red: 0.027, green: 0.075, blue: 0.082), location: 0.26), // #071315
                .init(color: Color(red: 0.039, green: 0.165, blue: 0.192), location: 0.56), // #0A2A31
                .init(color: Color(red: 0.059, green: 0.376, blue: 0.416), location: 0.82), // #0F606A
                .init(color: Color(red: 0.102, green: 0.596, blue: 0.576), location: 1.00), // #1A9893
            ]
        case .indigo:
            return [
                .init(color: Color(red: 0.027, green: 0.020, blue: 0.055), location: 0.00), // #07050E
                .init(color: Color(red: 0.055, green: 0.043, blue: 0.125), location: 0.26), // #0E0B20
                .init(color: Color(red: 0.106, green: 0.078, blue: 0.275), location: 0.56), // #1B1446
                .init(color: Color(red: 0.255, green: 0.169, blue: 0.588), location: 0.82), // #412B96
                .init(color: Color(red: 0.435, green: 0.337, blue: 0.812), location: 1.00), // #6F56CF
            ]
        case .slate:
            return [
                .init(color: Color(red: 0.027, green: 0.031, blue: 0.047), location: 0.00), // #07080C
                .init(color: Color(red: 0.051, green: 0.067, blue: 0.098), location: 0.26), // #0D1119
                .init(color: Color(red: 0.094, green: 0.122, blue: 0.173), location: 0.56), // #181F2C
                .init(color: Color(red: 0.161, green: 0.204, blue: 0.275), location: 0.82), // #293446
                .init(color: Color(red: 0.251, green: 0.314, blue: 0.416), location: 1.00), // #40506A
            ]
        case .amberWood:
            return [
                .init(color: Color(red: 0.035, green: 0.024, blue: 0.016), location: 0.00), // #090604 soft ebony
                .init(color: Color(red: 0.086, green: 0.055, blue: 0.031), location: 0.26), // #160E08 warm espresso
                .init(color: Color(red: 0.184, green: 0.106, blue: 0.047), location: 0.56), // #2F1B0C rich walnut
                .init(color: Color(red: 0.400, green: 0.220, blue: 0.078), location: 0.82), // #663814 burnished cedar
                .init(color: Color(red: 0.690, green: 0.396, blue: 0.125), location: 1.00), // #B06520 amber honey
            ]
        }
    }

    /// Full-bleed vertical gradient for the ambient themes.
    public var backgroundGradient: LinearGradient {
        LinearGradient(stops: gradientStops, startPoint: .top, endPoint: .bottom)
    }

    /// Soft luminous accent used by `AmbientBackgroundView` for subtle lower-canvas breathing light.
    public var ambientGlowColor: Color {
        switch self {
        case .standard:  return .clear
        case .cobalt:    return Color(red: 0.24, green: 0.56, blue: 1.00)
        case .emerald:   return Color(red: 0.14, green: 0.72, blue: 0.68)
        case .indigo:    return Color(red: 0.52, green: 0.38, blue: 0.92)
        case .slate:     return Color(red: 0.34, green: 0.44, blue: 0.58)
        case .amberWood: return Color(red: 0.88, green: 0.50, blue: 0.16)
        }
    }

    /// High-contrast accent tint for interactive links, controls, and icons over each gradient.
    /// Returns `nil` for `.standard` to preserve the host app's default accent color.
    public var accentTint: Color? {
        switch self {
        case .standard:  return nil
        case .cobalt:    return Color(red: 0.56, green: 0.78, blue: 1.00) // #8EC7FF
        case .emerald:   return Color(red: 0.48, green: 0.91, blue: 0.87) // #7AE8DE
        case .indigo:    return Color(red: 0.77, green: 0.71, blue: 0.99) // #C4B5FD
        case .slate:     return Color(red: 0.80, green: 0.84, blue: 0.90) // #CCD6E6
        case .amberWood: return Color(red: 0.96, green: 0.72, blue: 0.42) // #F6B76B
        }
    }

    /// Luminous primary series color for charts and metrics (mint-emerald in ambient glass).
    public var chartPrimaryColor: Color {
        isAmbientGlass ? Color(red: 0.22, green: 0.91, blue: 0.64) : .green
    }

    /// Luminous secondary series color for charts and metrics (amber-gold in ambient glass).
    public var chartSecondaryColor: Color {
        isAmbientGlass ? Color(red: 1.00, green: 0.73, blue: 0.25) : .orange
    }

    /// Neutral total/aggregate indicator color for chart legends.
    public var chartTotalColor: Color {
        isAmbientGlass ? Color.white.opacity(0.85) : .secondary
    }

    /// Top-edge canvas color matching the upper gradient stop (used by progressive top blur).
    public var topEdgeColor: Color {
        gradientStops.first?.color ?? .clear
    }

    /// High-contrast primary foreground text token calibrated for smoked dark glass.
    public var primaryTextColor: Color {
        isAmbientGlass ? Color.white.opacity(0.96) : .primary
    }

    /// High-legibility secondary foreground text token (~0.80 white on dark glass instead of dim system `.secondary`).
    public var secondaryTextColor: Color {
        isAmbientGlass ? Color.white.opacity(0.80) : .secondary
    }

    /// Tertiary foreground text token (~0.58 white on dark glass) for muted timestamps and captions.
    public var tertiaryTextColor: Color {
        isAmbientGlass ? Color.white.opacity(0.58) : Color.secondary.opacity(0.72)
    }

    /// Crisp hairline divider color calibrated for dark smoked glass cards.
    public var dividerColor: Color {
        isAmbientGlass ? Color.white.opacity(0.16) : Color.secondary.opacity(0.22)
    }

    /// Visible outline stroke for checkboxes, rings, and unselected controls on dark glass.
    public var controlStrokeColor: Color {
        isAmbientGlass ? Color.white.opacity(0.46) : Color.secondary.opacity(0.45)
    }

    /// Smoked dark tint applied to `.clear` Liquid Glass cards — balanced so text and glow stay crisp.
    public var cardGlassTint: Color {
        Color.black.opacity(0.24)
    }

    /// Deeper smoked dark tint applied to `.regular` floating Liquid Glass chrome.
    public var floatingGlassTint: Color {
        Color.black.opacity(0.38)
    }

    /// Dark translucent card fill used for fallback glass surfaces.
    public var cardFillColor: Color {
        Color.black.opacity(0.28)
    }

    /// High-contrast obsidian opaque card fill when Reduce Transparency is enabled.
    public var reducedTransparencyCardFillColor: Color {
        Color(white: 0.10, opacity: 0.96)
    }

    /// Resolves the ambient card fill color accounting for Reduce Transparency.
    public func cardFillColor(reduceTransparency: Bool) -> Color {
        reduceTransparency ? reducedTransparencyCardFillColor : cardFillColor
    }

    /// Dark translucent row fill for inset-grouped lists over ambient gradients.
    public var listRowFillColor: Color {
        Color.black.opacity(0.30)
    }

    /// High-contrast opaque obsidian row fill when Reduce Transparency is enabled.
    public var reducedTransparencyListRowFillColor: Color {
        Color(white: 0.10, opacity: 0.96)
    }

    /// Resolves the ambient list row fill color accounting for Reduce Transparency.
    public func listRowFillColor(reduceTransparency: Bool) -> Color {
        reduceTransparency ? reducedTransparencyListRowFillColor : listRowFillColor
    }

    /// Delicate top-to-bottom specular hairline border for dark smoked glass surfaces.
    public var cardBorderGradient: LinearGradient {
        LinearGradient(
            colors: [Color.white.opacity(0.22), Color.white.opacity(0.07)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    /// Base environment font when this theme is active (`nil` preserves SF Pro in `.standard`).
    public var baseEnvironmentFont: Font? {
        guard usesCustomFont else { return nil }
        AmbientThemeFont.registerIfNeeded()
        #if os(iOS)
        return .custom(AmbientThemeFont.familyName, size: 17, relativeTo: .body)
        #else
        return .custom(AmbientThemeFont.familyName, size: 13.5, relativeTo: .body)
        #endif
    }

    /// Resolves a Dynamic Type font using Manrope in ambient themes and SF Pro in `.standard`.
    public func font(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        guard usesCustomFont else {
            return .system(style).weight(weight)
        }
        AmbientThemeFont.registerIfNeeded()
        return .custom(
            AmbientThemeFont.postScriptName(for: weight),
            size: Self.pointSize(for: style),
            relativeTo: style
        )
    }

    /// RGB stops (top -> bottom) rendered into the circular gradient swatch for native menus.
    public var swatchRGBStops: [(r: CGFloat, g: CGFloat, b: CGFloat)] {
        switch self {
        case .standard:
            return [(0.92, 0.93, 0.96), (0.22, 0.24, 0.28)]
        case .cobalt:
            return [(0.039, 0.086, 0.239), (0.106, 0.310, 0.820), (0.280, 0.580, 0.980)]
        case .emerald:
            return [(0.031, 0.141, 0.169), (0.047, 0.369, 0.408), (0.140, 0.680, 0.640)]
        case .indigo:
            return [(0.090, 0.067, 0.231), (0.247, 0.157, 0.588), (0.500, 0.400, 0.880)]
        case .slate:
            return [(0.027, 0.035, 0.051), (0.129, 0.165, 0.227), (0.280, 0.350, 0.460)]
        case .amberWood:
            return [(0.043, 0.027, 0.016), (0.361, 0.192, 0.063), (0.780, 0.480, 0.180)]
        }
    }

    /// Pre-rendered circular gradient swatch compatible with native `Picker` and `Menu` items.
    public var menuSwatch: Image {
        #if os(iOS)
        Image(uiImage: AmbientSwatchCache.image(for: self))
        #elseif os(macOS)
        Image(nsImage: AmbientSwatchCache.image(for: self))
        #else
        Image(systemName: "circle.fill")
        #endif
    }

    private static func pointSize(for style: Font.TextStyle) -> CGFloat {
        #if os(iOS)
        switch style {
        case .largeTitle: return 34
        case .title: return 28
        case .title2: return 22
        case .title3: return 20
        case .headline: return 17
        case .subheadline: return 15
        case .body: return 17
        case .callout: return 16
        case .footnote: return 13
        case .caption: return 12
        case .caption2: return 11
        @unknown default: return 17
        }
        #else
        switch style {
        case .largeTitle: return 26
        case .title: return 22
        case .title2: return 17
        case .title3: return 15
        case .headline: return 13.5
        case .subheadline: return 12
        case .body: return 13.5
        case .callout: return 12.5
        case .footnote: return 11.5
        case .caption: return 11
        case .caption2: return 10
        @unknown default: return 13.5
        }
        #endif
    }
}

/// Registers the bundled SIL OFL 1.1 Manrope variable font once per process via CoreText.
public enum AmbientThemeFont {
    public static let familyName = "Manrope"
    public static let resourceName = "Manrope"
    public static let resourceExtension = "ttf"

    private static let registered: Bool = {
        guard let url = bundledFontURL else { return false }
        var error: Unmanaged<CFError>?
        let ok = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
        if ok { return true }
        if let err = error?.takeRetainedValue(),
           CFErrorGetCode(err) == CTFontManagerError.alreadyRegistered.rawValue {
            return true
        }
        return false
    }()

    public static var bundledFontURL: URL? {
        Bundle.module.url(forResource: resourceName, withExtension: resourceExtension)
            ?? Bundle.module.url(forResource: resourceName, withExtension: resourceExtension, subdirectory: "Fonts")
    }

    @discardableResult
    public static func registerIfNeeded() -> Bool {
        registered
    }

    static func postScriptName(for weight: Font.Weight) -> String {
        switch weight {
        case .ultraLight, .thin: return "Manrope-ExtraLight"
        case .light: return "Manrope-Light"
        case .medium: return "Manrope-Medium"
        case .semibold: return "Manrope-SemiBold"
        case .bold: return "Manrope-Bold"
        case .heavy, .black: return "Manrope-ExtraBold"
        default: return "Manrope-Regular"
        }
    }
}

private enum AmbientSwatchCache {
    #if os(iOS)
    private static let cache: [AmbientTheme: UIImage] = {
        var map: [AmbientTheme: UIImage] = [:]
        for theme in AmbientTheme.allCases {
            map[theme] = renderIOS(theme)
        }
        return map
    }()

    static func image(for theme: AmbientTheme) -> UIImage {
        cache[theme] ?? renderIOS(theme)
    }

    private static func renderIOS(_ theme: AmbientTheme) -> UIImage {
        let size = CGSize(width: 18, height: 18)
        let renderer = UIGraphicsImageRenderer(size: size)
        let img = renderer.image { ctx in
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: 0.75, dy: 0.75)
            drawSwatch(in: ctx.cgContext, rect: rect, theme: theme, flipped: true)
        }
        return img.withRenderingMode(.alwaysOriginal)
    }
    #elseif os(macOS)
    private static let cache: [AmbientTheme: NSImage] = {
        var map: [AmbientTheme: NSImage] = [:]
        for theme in AmbientTheme.allCases {
            map[theme] = renderMacOS(theme)
        }
        return map
    }()

    static func image(for theme: AmbientTheme) -> NSImage {
        cache[theme] ?? renderMacOS(theme)
    }

    private static func renderMacOS(_ theme: AmbientTheme) -> NSImage {
        let size = NSSize(width: 16, height: 16)
        let img = NSImage(size: size, flipped: true) { bounds in
            guard let cg = NSGraphicsContext.current?.cgContext else { return false }
            let rect = bounds.insetBy(dx: 0.75, dy: 0.75)
            drawSwatch(in: cg, rect: rect, theme: theme, flipped: true)
            return true
        }
        img.isTemplate = false
        return img
    }
    #endif

    private static func drawSwatch(in cg: CGContext, rect: CGRect, theme: AmbientTheme, flipped: Bool) {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let stops = theme.swatchRGBStops
        let cgColors = stops.map {
            CGColor(colorSpace: colorSpace, components: [$0.r, $0.g, $0.b, 1.0])!
        } as CFArray

        cg.saveGState()
        cg.addEllipse(in: rect)
        cg.clip()

        if theme == .standard, stops.count == 2 {
            cg.setFillColor(red: stops[0].r, green: stops[0].g, blue: stops[0].b, alpha: 1.0)
            cg.fill(rect)
            cg.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            cg.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            cg.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            cg.closePath()
            cg.setFillColor(red: stops[1].r, green: stops[1].g, blue: stops[1].b, alpha: 1.0)
            cg.fillPath()
        } else if let gradient = CGGradient(colorsSpace: colorSpace, colors: cgColors, locations: nil) {
            let start = CGPoint(x: rect.midX, y: flipped ? rect.minY : rect.maxY)
            let end = CGPoint(x: rect.midX, y: flipped ? rect.maxY : rect.minY)
            cg.drawLinearGradient(gradient, start: start, end: end, options: [])
        }
        cg.restoreGState()

        cg.setStrokeColor(red: 1.0, green: 1.0, blue: 1.0, alpha: theme == .standard ? 0.35 : 0.45)
        cg.setLineWidth(0.75)
        cg.strokeEllipse(in: rect)
    }
}

private struct AmbientThemeKey: EnvironmentKey {
    static let defaultValue: AmbientTheme = .standard
}

public extension EnvironmentValues {
    var ambientTheme: AmbientTheme {
        get { self[AmbientThemeKey.self] }
        set { self[AmbientThemeKey.self] = newValue }
    }
}

private struct AmbientFontModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    let style: Font.TextStyle
    let weight: Font.Weight

    func body(content: Content) -> some View {
        content.font(theme.font(style, weight: weight))
    }
}

/// Semantic foreground contrast level calibrated for dark smoked Liquid Glass.
public enum AmbientTextRole: Sendable, CaseIterable {
    case primary
    case secondary
    case tertiary

    public func color(for theme: AmbientTheme) -> Color {
        switch self {
        case .primary:   return theme.primaryTextColor
        case .secondary: return theme.secondaryTextColor
        case .tertiary:  return theme.tertiaryTextColor
        }
    }
}

private struct AmbientForegroundModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    let role: AmbientTextRole

    func body(content: Content) -> some View {
        content.foregroundStyle(role.color(for: theme))
    }
}

public extension View {
    /// Applies Manrope with Dynamic Type scaling in ambient themes and native SF Pro in `.standard`.
    func ambientFont(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> some View {
        modifier(AmbientFontModifier(style: style, weight: weight))
    }

    /// Applies high-contrast semantic foreground color calibrated for dark smoked Liquid Glass.
    func ambientForeground(_ role: AmbientTextRole) -> some View {
        modifier(AmbientForegroundModifier(role: role))
    }
}

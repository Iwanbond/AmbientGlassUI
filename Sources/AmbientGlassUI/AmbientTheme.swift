import SwiftUI
import CoreText
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// Six built-in visual themes: `.standard` preserves the host platform's default
/// appearance, while `.cobalt`, `.emerald`, `.indigo`, `.slate`, and `.amberWood`
/// provide soft-obsidian-top ambient-gradient canvases paired with smoked dark
/// Liquid Glass surfaces and unified native SF Pro typography.
public enum AmbientTheme: String, CaseIterable, Identifiable, Sendable {
    case standard
    case cobalt
    case emerald
    case indigo
    case slate
    case amberWood

    /// Default `UserDefaults` key used by `.ambientGlassRoot()` and `AmbientThemePicker`.
    public static let defaultStorageKey = "ambientGlassTheme"

    /// Default `UserDefaults` key used by `.ambientGlassRoot()` and `AmbientLiquidGlassToggle`.
    public static let defaultLiquidGlassStorageKey = "ambientGlassLiquidGlassEnabled"

    /// Default `UserDefaults` key used by `.ambientGlassRoot()` and `AmbientLiveBackgroundToggle`.
    public static let defaultLiveBackgroundStorageKey = "ambientGlassLiveBackgroundEnabled"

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

    /// Unified native SF Pro typography is used across all themes by default (`false`).
    public var usesCustomFont: Bool {
        false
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
    /// Each ambient theme holds a deep near-black obsidian upper canopy and blooms smoothly
    /// across the lower half into a vivid, luminous signature hue without muddying the mid-tones.
    public var gradientStops: [Gradient.Stop] {
        switch self {
        case .standard:
            return []
        case .cobalt:
            return [
                .init(color: Color(red: 0.004, green: 0.008, blue: 0.031), location: 0.00), // #010208
                .init(color: Color(red: 0.024, green: 0.031, blue: 0.157), location: 0.34), // #060828
                .init(color: Color(red: 0.043, green: 0.110, blue: 0.439), location: 0.64), // #0B1C70
                .init(color: Color(red: 0.090, green: 0.337, blue: 0.863), location: 0.85), // #1756DC
                .init(color: Color(red: 0.204, green: 0.580, blue: 1.000), location: 1.00), // #3494FF
            ]
        case .emerald:
            return [
                .init(color: Color(red: 0.004, green: 0.020, blue: 0.024), location: 0.00), // #010506
                .init(color: Color(red: 0.008, green: 0.102, blue: 0.102), location: 0.34), // #021A1A
                .init(color: Color(red: 0.020, green: 0.290, blue: 0.243), location: 0.64), // #054A3E
                .init(color: Color(red: 0.047, green: 0.549, blue: 0.408), location: 0.85), // #0C8C68
                .init(color: Color(red: 0.118, green: 0.831, blue: 0.604), location: 1.00), // #1ED49A
            ]
        case .indigo:
            return [
                .init(color: Color(red: 0.008, green: 0.004, blue: 0.031), location: 0.00), // #020108
                .init(color: Color(red: 0.055, green: 0.020, blue: 0.169), location: 0.34), // #0E052B
                .init(color: Color(red: 0.161, green: 0.063, blue: 0.439), location: 0.64), // #291070
                .init(color: Color(red: 0.361, green: 0.157, blue: 0.839), location: 0.85), // #5C28D6
                .init(color: Color(red: 0.545, green: 0.361, blue: 0.965), location: 1.00), // #8B5CF6
            ]
        case .slate:
            return [
                .init(color: Color(red: 0.008, green: 0.012, blue: 0.020), location: 0.00), // #020305
                .init(color: Color(red: 0.035, green: 0.055, blue: 0.094), location: 0.34), // #090E18
                .init(color: Color(red: 0.102, green: 0.153, blue: 0.239), location: 0.64), // #1A273D
                .init(color: Color(red: 0.212, green: 0.314, blue: 0.459), location: 0.85), // #365075
                .init(color: Color(red: 0.369, green: 0.502, blue: 0.678), location: 1.00), // #5E80AD
            ]
        case .amberWood:
            return [
                .init(color: Color(red: 0.012, green: 0.004, blue: 0.004), location: 0.00), // #030101 deep obsidian
                .init(color: Color(red: 0.110, green: 0.024, blue: 0.012), location: 0.34), // #1C0603 ember mahogany
                .init(color: Color(red: 0.345, green: 0.114, blue: 0.031), location: 0.64), // #581D08 burnt sienna
                .init(color: Color(red: 0.710, green: 0.294, blue: 0.086), location: 0.85), // #B54B16 rich burnt orange
                .init(color: Color(red: 0.918, green: 0.478, blue: 0.180), location: 1.00), // #EA7A2E luminous amber orange
            ]
        }
    }

    /// Full-bleed vertical gradient for the ambient themes.
    public var backgroundGradient: LinearGradient {
        LinearGradient(stops: gradientStops, startPoint: .top, endPoint: .bottom)
    }

    /// Soft luminous accent used by `AmbientBackgroundView` for subtle mid-lower breathing light.
    public var ambientGlowColor: Color {
        switch self {
        case .standard:  return .clear
        case .cobalt:    return Color(red: 0.12, green: 0.52, blue: 1.00)
        case .emerald:   return Color(red: 0.06, green: 0.86, blue: 0.58)
        case .indigo:    return Color(red: 0.49, green: 0.23, blue: 0.96)
        case .slate:     return Color(red: 0.31, green: 0.46, blue: 0.66)
        case .amberWood: return Color(red: 1.00, green: 0.42, blue: 0.04)
        }
    }

    /// Delicate lower-edge specular sheen layered softly beneath Liquid Glass cards for depth and luster.
    public var ambientHighlightColor: Color {
        switch self {
        case .standard:  return .clear
        case .cobalt:    return Color(red: 0.40, green: 0.78, blue: 1.00)
        case .emerald:   return Color(red: 0.34, green: 0.96, blue: 0.76)
        case .indigo:    return Color(red: 0.72, green: 0.55, blue: 1.00)
        case .slate:     return Color(red: 0.56, green: 0.69, blue: 0.85)
        case .amberWood: return Color(red: 0.98, green: 0.60, blue: 0.22)
        }
    }

    /// 3×3 row-major color palette for the animated dark-wave aurora `MeshGradient` background.
    /// Row 0 preserves a uniformly deep obsidian canopy; Row 1 forms a rolling dark wave crest;
    /// Row 2 anchors the full lower edge with steady luminous signature glow under Liquid Glass.
    /// Empty for `.standard`.
    public var auroraMeshColors: [Color] {
        let stops = gradientStops
        guard stops.count == 5 else { return [] }
        return [
            stops[0].color,
            stops[0].color,
            stops[0].color,
            stops[1].color,
            stops[1].color,
            stops[1].color,
            stops[4].color,
            stops[4].color,
            stops[4].color,
        ]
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

    /// Chart axis grid line color: 20% white on colored ambient glass themes for crisp contrast
    /// over dark smoked glass, and 8% adaptive `Color.primary` in Standard (light & dark).
    public var chartGridLineColor: Color {
        isAmbientGlass ? Color.white.opacity(0.20) : Color.primary.opacity(0.08)
    }

    /// Harmonized, theme-calibrated icon color for settings and hub list rows.
    /// Avoids harsh neon primaries so rows integrate naturally on warm themes
    /// like `.amberWood` and cool dark glass canvases alike.
    public func iconColor(for tone: AmbientIconTone) -> Color {
        switch self {
        case .standard:
            switch tone {
            case .primary:   return Color(red: 0.16, green: 0.50, blue: 0.82)
            case .accent:    return Color(red: 0.36, green: 0.44, blue: 0.76)
            case .secondary: return Color(red: 0.18, green: 0.58, blue: 0.54)
            case .warm:      return Color(red: 0.80, green: 0.48, blue: 0.22)
            case .highlight: return Color(red: 0.64, green: 0.52, blue: 0.24)
            case .muted:     return .secondary
            }
        case .cobalt:
            switch tone {
            case .primary:   return Color(red: 0.56, green: 0.78, blue: 1.00)
            case .accent:    return Color(red: 0.62, green: 0.71, blue: 0.98)
            case .secondary: return Color(red: 0.45, green: 0.82, blue: 0.80)
            case .warm:      return Color(red: 0.91, green: 0.71, blue: 0.47)
            case .highlight: return Color(red: 0.55, green: 0.84, blue: 0.93)
            case .muted:     return Color(red: 0.72, green: 0.78, blue: 0.86)
            }
        case .emerald:
            switch tone {
            case .primary:   return Color(red: 0.48, green: 0.88, blue: 0.83)
            case .accent:    return Color(red: 0.52, green: 0.84, blue: 0.68)
            case .secondary: return Color(red: 0.54, green: 0.79, blue: 0.89)
            case .warm:      return Color(red: 0.89, green: 0.75, blue: 0.50)
            case .highlight: return Color(red: 0.68, green: 0.84, blue: 0.66)
            case .muted:     return Color(red: 0.71, green: 0.79, blue: 0.78)
            }
        case .indigo:
            switch tone {
            case .primary:   return Color(red: 0.76, green: 0.70, blue: 0.98)
            case .accent:    return Color(red: 0.64, green: 0.74, blue: 0.98)
            case .secondary: return Color(red: 0.52, green: 0.81, blue: 0.84)
            case .warm:      return Color(red: 0.90, green: 0.66, blue: 0.62)
            case .highlight: return Color(red: 0.84, green: 0.72, blue: 0.94)
            case .muted:     return Color(red: 0.75, green: 0.74, blue: 0.83)
            }
        case .slate:
            switch tone {
            case .primary:   return Color(red: 0.69, green: 0.79, blue: 0.90)
            case .accent:    return Color(red: 0.79, green: 0.84, blue: 0.90)
            case .secondary: return Color(red: 0.54, green: 0.78, blue: 0.79)
            case .warm:      return Color(red: 0.86, green: 0.72, blue: 0.52)
            case .highlight: return Color(red: 0.62, green: 0.80, blue: 0.72)
            case .muted:     return Color(red: 0.70, green: 0.74, blue: 0.80)
            }
        case .amberWood:
            switch tone {
            case .primary:   return Color(red: 0.94, green: 0.77, blue: 0.54)
            case .accent:    return Color(red: 0.92, green: 0.64, blue: 0.34)
            case .secondary: return Color(red: 0.58, green: 0.76, blue: 0.65)
            case .warm:      return Color(red: 0.87, green: 0.54, blue: 0.40)
            case .highlight: return Color(red: 0.86, green: 0.73, blue: 0.48)
            case .muted:     return Color(red: 0.76, green: 0.70, blue: 0.64)
            }
        }
    }

    /// Resolves a semantic `AmbientIconRole` against this theme's harmonized icon palette.
    public func iconColor(for role: AmbientIconRole) -> Color {
        role.color(for: self)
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

    /// Smoked dark tint applied to `.clear` Liquid Glass cards — balanced for translucency and crisp text contrast.
    public var cardGlassTint: Color {
        Color.black.opacity(0.28)
    }

    /// Solid high-contrast action fill color calibrated per theme so white text and icons
    /// remain legible on `.borderedProminent` buttons, selected chips, and solid badges.
    public var actionFillColor: Color {
        switch self {
        case .standard:  return .accentColor
        case .cobalt:    return Color(red: 0.15, green: 0.45, blue: 0.92)
        case .emerald:   return Color(red: 0.07, green: 0.56, blue: 0.44)
        case .indigo:    return Color(red: 0.42, green: 0.26, blue: 0.88)
        case .slate:     return Color(red: 0.27, green: 0.39, blue: 0.54)
        case .amberWood: return Color(red: 0.78, green: 0.35, blue: 0.08)
        }
    }

    /// Deeper smoked dark tint applied to `.regular` floating Liquid Glass chrome.
    public var floatingGlassTint: Color {
        Color.black.opacity(0.52)
    }

    /// Dark translucent card fill used for fallback glass surfaces.
    public var cardFillColor: Color {
        Color.black.opacity(0.38)
    }

    /// High-contrast obsidian opaque card fill when Reduce Transparency is enabled.
    public var reducedTransparencyCardFillColor: Color {
        Color(white: 0.10, opacity: 0.96)
    }

    /// Resolves the ambient card fill color accounting for Reduce Transparency.
    public func cardFillColor(reduceTransparency: Bool) -> Color {
        reduceTransparency ? reducedTransparencyCardFillColor : cardFillColor
    }

    /// Dark translucent row fill for inset-grouped lists over ambient gradients
    /// (also used for cards and floating panels when Liquid Glass is disabled).
    public var listRowFillColor: Color {
        Color.black.opacity(0.40)
    }

    /// High-contrast opaque obsidian row fill when Reduce Transparency is enabled.
    public var reducedTransparencyListRowFillColor: Color {
        Color(white: 0.10, opacity: 0.96)
    }

    /// Resolves the ambient list row fill color accounting for Reduce Transparency.
    public func listRowFillColor(reduceTransparency: Bool) -> Color {
        reduceTransparency ? reducedTransparencyListRowFillColor : listRowFillColor
    }

    /// Calm, opaque tab bar background color used when Reduce Transparency is active.
    public var opaqueTabBarBackgroundColor: Color {
        switch self {
        case .standard:
            #if os(iOS)
            return Color(uiColor: .systemBackground)
            #elseif os(macOS)
            return Color(nsColor: .windowBackgroundColor)
            #else
            return Color(.sRGB, white: 0.12, opacity: 1.0)
            #endif
        case .cobalt:    return Color(red: 0.047, green: 0.086, blue: 0.176) // #0C162D
        case .emerald:   return Color(red: 0.039, green: 0.106, blue: 0.118) // #0A1B1E
        case .indigo:    return Color(red: 0.075, green: 0.055, blue: 0.165) // #130E2A
        case .slate:     return Color(red: 0.067, green: 0.086, blue: 0.125) // #111620
        case .amberWood: return Color(red: 0.114, green: 0.071, blue: 0.039) // #1D120A
        }
    }

    /// Subtle smoked tint layered over `.regularMaterial` on floating panels/toasts
    /// when Liquid Glass is disabled.
    public var frostedSurfaceTint: Color {
        isAmbientGlass ? Color.black.opacity(0.22) : .clear
    }

    /// Delicate top-to-bottom specular hairline border for dark smoked glass surfaces.
    public var cardBorderGradient: LinearGradient {
        LinearGradient(
            colors: [Color.white.opacity(0.22), Color.white.opacity(0.07)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    /// Base environment font (`nil` preserves unified native SF Pro with Dynamic Type scaling).
    public var baseEnvironmentFont: Font? {
        nil
    }

    /// Resolves a unified native SF Pro Dynamic Type font with explicit weight.
    public func font(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        .system(style, design: .default).weight(weight)
    }

    /// Resolves a native SF Pro Dynamic Type font with tabular monospaced digits
    /// for numeric readouts, timestamps, traffic totals, and live speeds.
    public func numericFont(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        .system(style, design: .default).weight(weight).monospacedDigit()
    }

    /// RGB stops (top -> bottom) rendered into the circular gradient swatch for native menus.
    public var swatchRGBStops: [(r: CGFloat, g: CGFloat, b: CGFloat)] {
        switch self {
        case .standard:
            return [(0.92, 0.93, 0.96), (0.22, 0.24, 0.28)]
        case .cobalt:
            return [(0.004, 0.008, 0.031), (0.090, 0.337, 0.863), (0.204, 0.580, 1.000)]
        case .emerald:
            return [(0.004, 0.020, 0.024), (0.047, 0.549, 0.408), (0.118, 0.831, 0.604)]
        case .indigo:
            return [(0.008, 0.004, 0.031), (0.361, 0.157, 0.839), (0.545, 0.361, 0.965)]
        case .slate:
            return [(0.008, 0.012, 0.020), (0.212, 0.314, 0.459), (0.369, 0.502, 0.678)]
        case .amberWood:
            return [(0.012, 0.004, 0.004), (0.710, 0.294, 0.086), (0.918, 0.478, 0.180)]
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
}

/// Legacy optional registration hook for the bundled SIL OFL 1.1 Manrope variable font.
/// `AmbientTheme` defaults to unified native SF Pro typography; this namespace is kept for
/// source compatibility with existing consumers.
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

private struct AmbientLiquidGlassEnabledKey: EnvironmentKey {
    static let defaultValue: Bool = true
}

private struct AmbientLiveBackgroundEnabledKey: EnvironmentKey {
    static let defaultValue: Bool = true
}

public extension EnvironmentValues {
    var ambientTheme: AmbientTheme {
        get { self[AmbientThemeKey.self] }
        set { self[AmbientThemeKey.self] = newValue }
    }

    /// Controls whether ambient cards and floating panels render with native Liquid Glass
    /// (`true`, default) or with the flat smoked dark fill matching list sections (`false`).
    var isLiquidGlassEnabled: Bool {
        get { self[AmbientLiquidGlassEnabledKey.self] }
        set { self[AmbientLiquidGlassEnabledKey.self] = newValue }
    }

    /// Controls whether colored ambient themes animate their 3×3 aurora `MeshGradient` (`true`, default)
    /// or stay on the static ambient gradient (`false`).
    var isLiveBackgroundEnabled: Bool {
        get { self[AmbientLiveBackgroundEnabledKey.self] }
        set { self[AmbientLiveBackgroundEnabledKey.self] = newValue }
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

/// Harmonized icon palette tone calibrated per `AmbientTheme` for hub and settings lists.
public enum AmbientIconTone: String, Sendable, CaseIterable {
    case primary
    case accent
    case secondary
    case warm
    case highlight
    case muted

    public func color(for theme: AmbientTheme) -> Color {
        theme.iconColor(for: self)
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

private struct AmbientNumericFontModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    let style: Font.TextStyle
    let weight: Font.Weight

    func body(content: Content) -> some View {
        content.font(theme.numericFont(style, weight: weight))
    }
}

public extension View {
    /// Applies unified native SF Pro with Dynamic Type scaling and explicit weight.
    func ambientFont(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> some View {
        modifier(AmbientFontModifier(style: style, weight: weight))
    }

    /// Applies unified native SF Pro with tabular monospaced digits for numeric metrics.
    func ambientNumericFont(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> some View {
        modifier(AmbientNumericFontModifier(style: style, weight: weight))
    }

    /// Applies high-contrast semantic foreground color calibrated for dark smoked Liquid Glass.
    func ambientForeground(_ role: AmbientTextRole) -> some View {
        modifier(AmbientForegroundModifier(role: role))
    }
}

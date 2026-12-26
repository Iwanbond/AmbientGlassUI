import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

public extension View {
    /// Injects the persisted `AmbientTheme`, Liquid Glass, and Live Background toggle states
    /// (environment values, custom font, accent tint, and dark color scheme) at the root of an app or scene.
    func ambientGlassRoot(
        storageKey: String = AmbientTheme.defaultStorageKey,
        liquidGlassStorageKey: String = AmbientTheme.defaultLiquidGlassStorageKey,
        liveBackgroundStorageKey: String = AmbientTheme.defaultLiveBackgroundStorageKey
    ) -> some View {
        modifier(
            AmbientGlassRootModifier(
                storageKey: storageKey,
                liquidGlassStorageKey: liquidGlassStorageKey,
                liveBackgroundStorageKey: liveBackgroundStorageKey
            )
        )
    }

    /// Injects an explicit `AmbientTheme` value, Liquid Glass, and Live Background toggle states
    /// (useful for previews or custom state stores).
    func ambientGlassTheme(
        _ theme: AmbientTheme,
        isLiquidGlassEnabled: Bool = true,
        isLiveBackgroundEnabled: Bool = true
    ) -> some View {
        self
            .environment(\.ambientTheme, theme)
            .environment(\.isLiquidGlassEnabled, isLiquidGlassEnabled)
            .environment(\.isLiveBackgroundEnabled, isLiveBackgroundEnabled)
            .environment(\.font, theme.baseEnvironmentFont)
            .tint(theme.accentTint)
            .preferredColorScheme(theme.preferredColorScheme)
    }

    /// Full-bleed page background. Uses `containerBackground(..., for: .navigation)` on iOS
    /// so system Liquid Glass tab bars and navigation bars refract the ambient gradient.
    func ambientPageBackground() -> some View {
        modifier(AmbientPageBackgroundModifier())
    }

    /// Translucent card chrome: native Liquid Glass (`.glassEffect`) on iOS 26+ / macOS 26+,
    /// with graceful `.ultraThinMaterial` and Reduce Transparency fallbacks.
    /// Pass `isEnabled: false` to suppress card chrome while keeping structural view identity intact.
    func ambientGlassCard(cornerRadius: CGFloat = 12, isEnabled: Bool = true) -> some View {
        modifier(AmbientGlassCardModifier(cornerRadius: cornerRadius, isEnabled: isEnabled))
    }

    /// Floating banner / toast glass chrome using `.regular` Liquid Glass on iOS 26+ / macOS 26+.
    func ambientFloatingGlass<S: Shape>(in shape: S) -> some View {
        modifier(AmbientFloatingGlassModifier(shape: shape))
    }

    /// Prepares an inset-grouped `List` to float cleanly over the ambient gradient background.
    func ambientInsetGroupedList() -> some View {
        modifier(AmbientInsetGroupedListModifier())
    }

    /// Applies translucent row fill and optionally hides separator lines inside `List` sections
    /// when an ambient theme is active; preserves native system rows and separators in `.standard`.
    func ambientListRowBackground(hideSeparators: Bool = true) -> some View {
        modifier(AmbientListRowBackgroundModifier(hideSeparators: hideSeparators))
    }

    /// Solid semantic capsule action button style (`.borderedProminent` + `.buttonBorderShape(.capsule)`
    /// with calibrated fill color and crisp white label), safe for placement *inside* glass cards
    /// (avoids nested Liquid Glass sampling artifacts).
    func ambientCapsuleAction(tint: Color? = nil) -> some View {
        modifier(AmbientCapsuleActionModifier(tint: tint))
    }

    /// Native selectable choice chip (`.bordered` with colored text when unselected,
    /// `.borderedProminent` with solid semantic fill and white text when selected).
    func ambientChoiceChip(isSelected: Bool, tint: Color? = nil) -> some View {
        modifier(AmbientChoiceChipModifier(isSelected: isSelected, tint: tint))
    }

    /// Applies the active ambient theme gradient, color scheme, and font to modal sheet content.
    func ambientSheetChrome() -> some View {
        modifier(AmbientSheetChromeModifier())
    }

    /// Translucent Liquid Glass capsule style for backward/destructive navigation buttons
    /// (such as "Back" or "Cancel" inside modal sheets): clear glass tint with high-contrast red text
    /// and graceful Reduce Transparency / non-glass fallbacks.
    func ambientBackGlassButton() -> some View {
        modifier(AmbientBackGlassButtonModifier())
    }

    /// Circular translucent Liquid Glass button for top-bar sheet navigation (`xmark` ↔ `chevron.left`)
    /// with calibrated red symbol contrast and graceful Reduce Transparency / non-glass fallbacks.
    func ambientBackGlassCircleButton() -> some View {
        modifier(AmbientBackGlassCircleButtonModifier())
    }

    /// Crisp scale+opacity card transition for multi-step sheets inside `AmbientGlassContainer`,
    /// avoiding heavy double-vision while preserving smooth Liquid Glass card swaps.
    func ambientStepCardTransition() -> some View {
        self.transition(AmbientSheetMotion.stepCardTransition)
    }

    /// Standard screen chrome matching native iOS 26/27 Liquid Glass:
    /// full-bleed `containerBackground` for `.navigation` plus native progressive
    /// top-edge blur (`.scrollEdgeEffectStyle(.soft, for: .top)`) with zero material overlays.
    func ambientScreen() -> some View {
        modifier(AmbientScreenModifier())
    }

    /// Applies native SwiftUI iOS `TabView` chrome policy for the active Liquid Glass setting:
    /// leaves the system `TabView` completely untouched when Liquid Glass is enabled, and
    /// applies native frosted blur (`.regularMaterial`) or an opaque Reduce Transparency
    /// fallback via `.toolbarBackground(..., for: .tabBar)` when disabled.
    func ambientTabBarChrome() -> some View {
        modifier(AmbientTabBarChromeModifier())
    }
}

/// Native iOS `TabView` chrome policy driven by the Liquid Glass toggle and Reduce Transparency.
/// - `.liquidGlass`: untouched native iOS Liquid Glass `TabView`.
/// - `.frostedBlur`: native system `TabView` with frosted material blur (`.regularMaterial`).
/// - `.opaque`: native system `TabView` with an opaque theme-matched fallback for Reduce Transparency.
public enum AmbientTabBarAppearanceMode: Equatable, Sendable {
    case liquidGlass
    case frostedBlur
    case opaque

    public static func resolve(
        isLiquidGlassEnabled: Bool,
        reduceTransparency: Bool = false
    ) -> Self {
        if reduceTransparency {
            return .opaque
        }
        return isLiquidGlassEnabled ? .liquidGlass : .frostedBlur
    }
}

/// Surface rendering policy for ambient cards and floating panels.
public enum AmbientGlassSurfaceMode: Equatable, Sendable {
    case standard
    case flatSmoked
    case reducedTransparency
    case liquidGlass

    public static func resolve(
        isAmbientGlass: Bool,
        isLiquidGlassEnabled: Bool,
        reduceTransparency: Bool
    ) -> Self {
        guard isAmbientGlass else { return .standard }
        if !isLiquidGlassEnabled { return .flatSmoked }
        if reduceTransparency { return .reducedTransparency }
        return .liquidGlass
    }
}

/// Groups sibling Liquid Glass cards into a shared `GlassEffectContainer` sampling region
/// on iOS 26+ / macOS 26+ when an ambient theme is active, Liquid Glass is enabled, and
/// Reduce Transparency is off.
public struct AmbientGlassContainer<Content: View>: View {
    @Environment(\.ambientTheme) private var theme
    @Environment(\.isLiquidGlassEnabled) private var isLiquidGlassEnabled
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private let spacing: CGFloat
    private let content: Content

    public init(spacing: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public static func shouldUseGlassContainer(
        isAmbientGlass: Bool,
        isLiquidGlassEnabled: Bool,
        reduceTransparency: Bool
    ) -> Bool {
        AmbientGlassSurfaceMode.resolve(
            isAmbientGlass: isAmbientGlass,
            isLiquidGlassEnabled: isLiquidGlassEnabled,
            reduceTransparency: reduceTransparency
        ) == .liquidGlass
    }

    public var body: some View {
        if Self.shouldUseGlassContainer(
            isAmbientGlass: theme.isAmbientGlass,
            isLiquidGlassEnabled: isLiquidGlassEnabled,
            reduceTransparency: reduceTransparency
        ) {
            if #available(iOS 26.0, macOS 26.0, *) {
                GlassEffectContainer(spacing: spacing) {
                    content
                }
            } else {
                content
            }
        } else {
            content
        }
    }
}

private struct AmbientGlassRootModifier: ViewModifier {
    @AppStorage private var themeRaw: String
    @AppStorage private var isLiquidGlassEnabled: Bool
    @AppStorage private var isLiveBackgroundEnabled: Bool

    init(storageKey: String, liquidGlassStorageKey: String, liveBackgroundStorageKey: String) {
        _themeRaw = AppStorage(wrappedValue: AmbientTheme.standard.rawValue, storageKey)
        _isLiquidGlassEnabled = AppStorage(wrappedValue: true, liquidGlassStorageKey)
        _isLiveBackgroundEnabled = AppStorage(wrappedValue: true, liveBackgroundStorageKey)
    }

    func body(content: Content) -> some View {
        content.ambientGlassTheme(
            AmbientTheme.resolve(themeRaw),
            isLiquidGlassEnabled: isLiquidGlassEnabled,
            isLiveBackgroundEnabled: isLiveBackgroundEnabled
        )
    }
}

/// Detects whether the current display hardware supports Extended Dynamic Range (HDR/EDR),
/// falling back cleanly to SDR on non-XDR displays.
public enum AmbientHDRSupport {
    public static func supportsHDR(potentialEDRHeadroom: CGFloat) -> Bool {
        potentialEDRHeadroom > 1.01
    }

    @MainActor
    public static var isSupported: Bool {
        #if os(iOS)
        let headroom = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.screen.potentialEDRHeadroom }
            .max() ?? 1.0
        return supportsHDR(potentialEDRHeadroom: headroom)
        #elseif os(macOS)
        let headroom = NSScreen.screens
            .map(\.maximumPotentialExtendedDynamicRangeColorComponentValue)
            .max() ?? 1.0
        return supportsHDR(potentialEDRHeadroom: headroom)
        #else
        return false
        #endif
    }
}

private extension View {
    @MainActor
    @ViewBuilder
    func ambientHDRDynamicRange() -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.allowedDynamicRange(AmbientHDRSupport.isSupported ? .constrainedHigh : .standard)
        } else {
            self
        }
    }
}

private extension Color {
    @MainActor
    func ambientHDRBoost(_ stops: Double) -> Color {
        guard AmbientHDRSupport.isSupported, stops > 0 else { return self }
        if #available(iOS 26.0, macOS 26.0, *) {
            return self.exposureAdjust(stops)
        } else {
            return self
        }
    }
}

/// Motion and power-saving contract for the live ambient aurora background canvas.
public enum AmbientBackgroundMotion {
    public static let cycleDuration: Double = 15.0
    public static let secondaryCycleDuration: Double = 22.0
    /// Throttled to 20 Hz so the aurora stays silky smooth while leaving GPU headroom for 120 Hz Liquid Glass swipes.
    public static let frameInterval: TimeInterval = 1.0 / 20.0

    public static func shouldAnimate(isAmbientGlass: Bool, reduceMotion: Bool) -> Bool {
        isAmbientGlass && !reduceMotion
    }

    public static func shouldAnimateAurora(
        isAmbientGlass: Bool,
        isLiveBackgroundEnabled: Bool,
        reduceMotion: Bool,
        isLowPowerMode: Bool,
        isSceneActive: Bool,
        isScrollFrozen: Bool
    ) -> Bool {
        isAmbientGlass
            && isLiveBackgroundEnabled
            && !reduceMotion
            && !isLowPowerMode
            && isSceneActive
            && !isScrollFrozen
    }
}

/// Pure parametric coordinates for the 3×3 northern-lights `MeshGradient` and coupled HDR glow centers.
public enum AmbientAuroraMath {
    /// Returns 9 normalized 2D coordinates in `[0, 1]` for a 3×3 `MeshGradient`.
    /// Outer corners remain pinned so the full-bleed canvas never tears; interior and edge midpoints
    /// drift smoothly along harmonic sine/cosine paths to create a slow, continuous aurora ribbon.
    public static func meshPoints(at time: TimeInterval) -> [SIMD2<Float>] {
        let primary = (2.0 * .pi * time) / AmbientBackgroundMotion.cycleDuration
        let secondary = (2.0 * .pi * time) / AmbientBackgroundMotion.secondaryCycleDuration

        let topMidX = Float(0.50 + 0.12 * sin(secondary))
        // Traveling dark-wave curtain across the horizon (peaks occasionally reach ~0.29..0.34,
        // kissing the upper mid-screen rows, then smoothly ebb back toward ~0.61).
        let midLeftY = Float(0.46 + 0.15 * sin(primary))
        let centerX = Float(0.50 + 0.12 * cos(secondary + 0.5))
        let centerY = Float(0.45 + 0.14 * sin(primary - 1.55) + 0.04 * cos(secondary))
        let midRightY = Float(0.46 + 0.15 * sin(primary - 3.10))
        let bottomMidX = Float(0.50 + 0.10 * sin(secondary + 0.8))

        return [
            SIMD2<Float>(0.0, 0.0),       SIMD2<Float>(topMidX, 0.0),    SIMD2<Float>(1.0, 0.0),
            SIMD2<Float>(0.0, midLeftY),  SIMD2<Float>(centerX, centerY), SIMD2<Float>(1.0, midRightY),
            SIMD2<Float>(0.0, 1.0),       SIMD2<Float>(bottomMidX, 1.0), SIMD2<Float>(1.0, 1.0),
        ]
    }

    public static func specularCenter(at time: TimeInterval) -> UnitPoint {
        let primary = (2.0 * .pi * time) / AmbientBackgroundMotion.cycleDuration
        let secondary = (2.0 * .pi * time) / AmbientBackgroundMotion.secondaryCycleDuration
        return UnitPoint(
            x: 0.50 + 0.12 * sin(primary + 0.4),
            y: 0.84 + 0.10 * cos(secondary)
        )
    }

    public static func primaryGlowCenter(at time: TimeInterval) -> UnitPoint {
        let primary = (2.0 * .pi * time) / AmbientBackgroundMotion.cycleDuration
        let secondary = (2.0 * .pi * time) / AmbientBackgroundMotion.secondaryCycleDuration
        return UnitPoint(
            x: 0.50 + 0.14 * sin(primary + 1.1),
            y: 0.72 + 0.22 * cos(secondary + 0.5)
        )
    }

    public static func secondaryGlowCenter(at time: TimeInterval) -> UnitPoint {
        let primary = (2.0 * .pi * time) / AmbientBackgroundMotion.cycleDuration
        let secondary = (2.0 * .pi * time) / AmbientBackgroundMotion.secondaryCycleDuration
        return UnitPoint(
            x: 0.50 - 0.16 * cos(primary + 0.6),
            y: 0.68 + 0.22 * sin(secondary + 1.8)
        )
    }
}

/// Full-bleed dark-to-glow ambient canvas with an optional slow 3×3 `MeshGradient` northern-lights
/// flow, HDR white-core specular sheen, and additive color blooms. Throttled to 20 Hz via
/// `TimelineView` and automatically paused for Reduce Motion, Low Power Mode, inactive scenes,
/// active scroll/swipe gestures, or when Live Background is disabled.
public struct AmbientBackgroundView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isLiveBackgroundEnabled) private var envLiveBackgroundEnabled
    @Environment(\.isAmbientChartLiveUpdatesFrozen) private var isScrollFrozen
    private let theme: AmbientTheme
    private let liveBackgroundOverride: Bool?
    @State private var isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled

    public init(theme: AmbientTheme, isLiveBackgroundEnabled: Bool? = nil) {
        self.theme = theme
        self.liveBackgroundOverride = isLiveBackgroundEnabled
    }

    private var effectiveLiveBackgroundEnabled: Bool {
        liveBackgroundOverride ?? envLiveBackgroundEnabled
    }

    private var shouldAnimate: Bool {
        AmbientBackgroundMotion.shouldAnimateAurora(
            isAmbientGlass: theme.isAmbientGlass,
            isLiveBackgroundEnabled: effectiveLiveBackgroundEnabled,
            reduceMotion: reduceMotion,
            isLowPowerMode: isLowPowerMode,
            isSceneActive: scenePhase == .active,
            isScrollFrozen: isScrollFrozen
        )
    }

    public var body: some View {
        Group {
            if theme.isAmbientGlass, effectiveLiveBackgroundEnabled, !reduceMotion {
                TimelineView(.animation(minimumInterval: AmbientBackgroundMotion.frameInterval, paused: !shouldAnimate)) { context in
                    let elapsed = context.date.timeIntervalSinceReferenceDate
                    auroraCanvas(at: elapsed)
                }
            } else {
                staticCanvas
            }
        }
        .ambientHDRDynamicRange()
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            if lowPower != isLowPowerMode {
                isLowPowerMode = lowPower
            }
        }
    }

    private func auroraCanvas(at time: TimeInterval) -> some View {
        let meshColors = theme.auroraMeshColors
        return ZStack {
            if meshColors.count == 9 {
                MeshGradient(
                    width: 3,
                    height: 3,
                    points: AmbientAuroraMath.meshPoints(at: time),
                    colors: meshColors,
                    smoothsColors: true
                )
            } else {
                theme.backgroundGradient
            }

            hdrEdgeGlow
        }
    }

    private var staticCanvas: some View {
        ZStack {
            theme.backgroundGradient
            if theme.isAmbientGlass {
                hdrEdgeGlow
            }
        }
    }

    private var hdrEdgeGlow: some View {
        // Steady, full-width lower-edge HDR bloom (no moving circular spotlight/pulsar).
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0.44),
                .init(color: theme.ambientGlowColor.ambientHDRBoost(0.35).opacity(0.16), location: 0.80),
                .init(color: theme.ambientHighlightColor.ambientHDRBoost(0.42).opacity(0.24), location: 1.00),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .allowsHitTesting(false)
        .blendMode(.plusLighter)
    }
}

private struct AmbientPageBackgroundModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme

    func body(content: Content) -> some View {
        #if os(iOS)
        if theme.isAmbientGlass {
            content.containerBackground(for: .navigation) {
                AmbientBackgroundView(theme: theme)
            }
        } else {
            content.containerBackground(Color(uiColor: .systemGroupedBackground), for: .navigation)
        }
        #else
        if theme.isAmbientGlass {
            content.background(AmbientBackgroundView(theme: theme).ignoresSafeArea())
        } else {
            content
        }
        #endif
    }
}

private struct AmbientGlassCardModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    @Environment(\.isLiquidGlassEnabled) private var isLiquidGlassEnabled
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let cornerRadius: CGFloat
    var isEnabled: Bool = true

    func body(content: Content) -> some View {
        // Apply `.glassEffect(...)` directly to `content` (never inside `.background`),
        // otherwise iOS 26/27 Liquid Glass treats the background plate as a separate lens
        // behind `content` and refracts the card's own text along the edges.
        // Using `.identity` when `isEnabled == false` preserves structural view identity.
        if theme.isAmbientGlass {
            #if os(iOS)
            let shape = RoundedRectangle(cornerRadius: cornerRadius + 8, style: .continuous)
            #else
            let shape = RoundedRectangle(cornerRadius: cornerRadius + 4, style: .continuous)
            #endif
            switch AmbientGlassSurfaceMode.resolve(
                isAmbientGlass: true,
                isLiquidGlassEnabled: isLiquidGlassEnabled,
                reduceTransparency: reduceTransparency
            ) {
            case .flatSmoked:
                content
                    .background(
                        isEnabled ? theme.listRowFillColor(reduceTransparency: reduceTransparency) : Color.clear,
                        in: shape
                    )
            case .reducedTransparency:
                content
                    .background(isEnabled ? theme.reducedTransparencyCardFillColor : Color.clear, in: shape)
                    .overlay(shape.strokeBorder(theme.cardBorderGradient, lineWidth: isEnabled ? 0.75 : 0))
            case .liquidGlass, .standard:
                if #available(iOS 26.0, macOS 26.0, *) {
                    content
                        .glassEffect(isEnabled ? .clear.tint(theme.cardGlassTint) : .identity, in: shape)
                        .overlay(shape.strokeBorder(theme.cardBorderGradient, lineWidth: isEnabled ? 0.65 : 0))
                } else {
                    content
                        .background {
                            if isEnabled {
                                shape.fill(.ultraThinMaterial)
                                shape.fill(theme.cardFillColor)
                            }
                        }
                        .overlay(shape.strokeBorder(theme.cardBorderGradient, lineWidth: isEnabled ? 0.75 : 0))
                }
            }
        } else {
            #if os(iOS)
            content.background(
                isEnabled ? Color(uiColor: .secondarySystemGroupedBackground) : Color.clear,
                in: RoundedRectangle(cornerRadius: cornerRadius + 6, style: .continuous)
            )
            #else
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            content
                .background(
                    isEnabled ? Color(nsColor: .controlBackgroundColor).opacity(0.6) : Color.clear,
                    in: shape
                )
                .overlay(shape.strokeBorder(Color.primary.opacity(isEnabled ? 0.08 : 0), lineWidth: 0.5))
            #endif
        }
    }
}

private struct AmbientFloatingGlassModifier<S: Shape>: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    @Environment(\.isLiquidGlassEnabled) private var isLiquidGlassEnabled
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let shape: S

    func body(content: Content) -> some View {
        if theme.isAmbientGlass {
            switch AmbientGlassSurfaceMode.resolve(
                isAmbientGlass: true,
                isLiquidGlassEnabled: isLiquidGlassEnabled,
                reduceTransparency: reduceTransparency
            ) {
            case .flatSmoked:
                if reduceTransparency {
                    content
                        .background(theme.reducedTransparencyCardFillColor, in: shape)
                } else {
                    content
                        .background(.regularMaterial, in: shape)
                        .background(theme.frostedSurfaceTint, in: shape)
                }
            case .reducedTransparency:
                content
                    .background(theme.reducedTransparencyCardFillColor, in: shape)
                    .overlay(shape.stroke(theme.cardBorderGradient, lineWidth: 0.75))
            case .liquidGlass, .standard:
                if #available(iOS 26.0, macOS 26.0, *) {
                    content
                        .glassEffect(.regular.tint(theme.floatingGlassTint), in: shape)
                        .overlay(shape.stroke(theme.cardBorderGradient, lineWidth: 0.65))
                } else {
                    content
                        .background(.ultraThinMaterial, in: shape)
                        .background(theme.cardFillColor, in: shape)
                        .overlay(shape.stroke(theme.cardBorderGradient, lineWidth: 0.75))
                }
            }
        } else {
            #if os(iOS)
            content.background(Color(uiColor: .secondarySystemGroupedBackground), in: shape)
            #else
            content.background(.thinMaterial, in: shape)
            #endif
        }
    }
}

private struct AmbientInsetGroupedListModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme

    func body(content: Content) -> some View {
        if theme.isAmbientGlass {
            content.scrollContentBackground(.hidden)
        } else {
            content
        }
    }
}

private struct AmbientListRowBackgroundModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let hideSeparators: Bool

    func body(content: Content) -> some View {
        if theme.isAmbientGlass {
            content
                .listRowBackground(theme.listRowFillColor(reduceTransparency: reduceTransparency))
                .listRowSeparator(hideSeparators ? .hidden : .visible)
        } else {
            content
        }
    }
}

/// Semantic tint calibration for native capsule action buttons (`ambientCapsuleAction`),
/// selectable choice chips (`ambientChoiceChip`), and solid contrast badges (`AmbientBadge`).
public enum AmbientCapsuleActionStyle {
    /// Solid, high-contrast semantic fill color safe for white foreground text/icons across all themes.
    public static func resolvedActionFill(for tint: Color?, theme: AmbientTheme) -> Color {
        guard let tint else { return theme.actionFillColor }
        if theme.isAmbientGlass {
            if tint == theme.accentTint {
                return theme.actionFillColor
            }
            if tint == theme.chartPrimaryColor {
                return Color(red: 0.11, green: 0.64, blue: 0.38)
            }
            if tint == theme.chartSecondaryColor {
                return Color(red: 0.88, green: 0.44, blue: 0.06)
            }
        }
        switch tint {
        case .red:
            return theme.isAmbientGlass ? Color(red: 0.90, green: 0.22, blue: 0.24) : .red
        case .orange:
            return theme.isAmbientGlass ? Color(red: 0.92, green: 0.46, blue: 0.08) : .orange
        case .yellow:
            return Color(red: 0.85, green: 0.48, blue: 0.05)
        case .purple:
            return theme.isAmbientGlass ? Color(red: 0.56, green: 0.27, blue: 0.90) : .purple
        case .indigo:
            return theme.isAmbientGlass ? Color(red: 0.36, green: 0.32, blue: 0.88) : .indigo
        case .green:
            return theme.isAmbientGlass ? Color(red: 0.14, green: 0.68, blue: 0.36) : .green
        case .cyan:
            return theme.isAmbientGlass ? Color(red: 0.06, green: 0.56, blue: 0.72) : .cyan
        case .blue:
            return theme.isAmbientGlass ? Color(red: 0.14, green: 0.47, blue: 0.95) : .blue
        case .secondary:
            return theme.isAmbientGlass ? Color(white: 0.28, opacity: 0.94) : Color(white: 0.42)
        case .primary:
            return theme.actionFillColor
        default:
            return tint
        }
    }

    /// Readable semantic label/symbol color on a white/light unselected choice chip.
    /// Neutral tints (`.secondary`, `.primary`) use crisp black so they remain legible on white fills.
    public static func resolvedChoiceUnselectedTint(for tint: Color?, theme: AmbientTheme) -> Color {
        guard let tint else { return theme.actionFillColor }
        switch tint {
        case .red:
            return Color(red: 0.82, green: 0.16, blue: 0.18)
        case .orange:
            return Color(red: 0.86, green: 0.40, blue: 0.04)
        case .yellow:
            return Color(red: 0.76, green: 0.42, blue: 0.02)
        case .purple:
            return Color(red: 0.48, green: 0.20, blue: 0.84)
        case .indigo:
            return Color(red: 0.30, green: 0.26, blue: 0.82)
        case .green:
            return Color(red: 0.10, green: 0.58, blue: 0.30)
        case .cyan:
            return Color(red: 0.04, green: 0.50, blue: 0.66)
        case .blue:
            return Color(red: 0.10, green: 0.42, blue: 0.90)
        case .secondary, .primary:
            return Color(white: 0.12)
        default:
            return theme.isAmbientGlass ? resolvedActionFill(for: tint, theme: theme) : tint
        }
    }

    /// Solid white/light backing fill for unselected choice chips.
    public static func resolvedChoiceUnselectedFill(theme: AmbientTheme, colorScheme: ColorScheme) -> Color {
        if !theme.isAmbientGlass && colorScheme == .light {
            return Color(white: 0.94)
        }
        return .white
    }

    /// Legacy alias preserved for source compatibility; prefers `resolvedActionFill(for:theme:)`.
    public static func resolvedTint(for tint: Color?, theme: AmbientTheme) -> Color? {
        resolvedActionFill(for: tint, theme: theme)
    }
}

private struct AmbientCapsuleActionModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    let tint: Color?

    func body(content: Content) -> some View {
        content
            .foregroundStyle(.white)
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .buttonBorderShape(.capsule)
            .tint(AmbientCapsuleActionStyle.resolvedActionFill(for: tint, theme: theme))
    }
}

private struct AmbientChoiceChipModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    let isSelected: Bool
    let tint: Color?

    @ViewBuilder
    func body(content: Content) -> some View {
        if isSelected {
            content
                .foregroundStyle(.white)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .buttonBorderShape(.capsule)
                .tint(AmbientCapsuleActionStyle.resolvedActionFill(for: tint, theme: theme))
        } else {
            let labelColor = AmbientCapsuleActionStyle.resolvedChoiceUnselectedTint(for: tint, theme: theme)
            let fillColor = AmbientCapsuleActionStyle.resolvedChoiceUnselectedFill(theme: theme, colorScheme: colorScheme)
            content
                .foregroundStyle(labelColor)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .buttonBorderShape(.capsule)
                .tint(fillColor)
        }
    }
}

private struct AmbientSheetChromeModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    @Environment(\.isLiquidGlassEnabled) private var isLiquidGlassEnabled
    @Environment(\.isLiveBackgroundEnabled) private var isLiveBackgroundEnabled

    func body(content: Content) -> some View {
        content
            .ambientPageBackground()
            .ambientGlassTheme(
                theme,
                isLiquidGlassEnabled: isLiquidGlassEnabled,
                isLiveBackgroundEnabled: isLiveBackgroundEnabled
            )
    }
}

private struct AmbientScreenModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ambientPageBackground()
                .scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ambientPageBackground()
        }
    }
}

private struct AmbientTabBarChromeModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    @Environment(\.isLiquidGlassEnabled) private var isLiquidGlassEnabled
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var mode: AmbientTabBarAppearanceMode {
        AmbientTabBarAppearanceMode.resolve(
            isLiquidGlassEnabled: isLiquidGlassEnabled,
            reduceTransparency: reduceTransparency
        )
    }

    func body(content: Content) -> some View {
        #if os(iOS)
        let configured = content.background {
            switch mode {
            case .liquidGlass:
                Color.clear
            case .frostedBlur:
                Color.clear
                    .toolbarBackground(.regularMaterial, for: .tabBar)
                    .toolbarBackgroundVisibility(.visible, for: .tabBar)
                    .toolbarColorScheme(theme.preferredColorScheme, for: .tabBar)
            case .opaque:
                Color.clear
                    .toolbarBackground(theme.opaqueTabBarBackgroundColor, for: .tabBar)
                    .toolbarBackgroundVisibility(.visible, for: .tabBar)
                    .toolbarColorScheme(theme.preferredColorScheme, for: .tabBar)
            }
        }
        if #available(iOS 26.0, *) {
            configured.scrollEdgeEffectStyle(mode == .frostedBlur ? .soft : nil, for: .bottom)
        } else {
            configured
        }
        #else
        content
        #endif
    }
}

/// Shared modal sheet presentation tokens.
public enum AmbientSheetBackdrop {
    /// Standard backdrop blur radius applied behind presented modal sheets (`4.5 pt`).
    public static let blurRadius: CGFloat = 4.5
}

/// Shared motion and transition tokens for multi-step Liquid Glass sheets.
public enum AmbientSheetMotion {
    /// Default snappy spring used when advancing between steps or dismissing the keyboard.
    public static let stepAnimation: Animation = .snappy(duration: 0.34, extraBounce: 0.04)

    /// Asymmetric opacity + subtle scale transition for step cards inside `AmbientGlassContainer`.
    public static let stepCardTransition: AnyTransition = .asymmetric(
        insertion: .opacity.combined(with: .scale(scale: 0.96)),
        removal: .opacity.combined(with: .scale(scale: 0.98))
    )

    /// Standard top-bar circular sheet action diameter (`40 pt`).
    public static let topBarButtonDiameter: CGFloat = 40
}

/// Calibrated colors for backward/cancel Liquid Glass capsule buttons (`ambientBackGlassButton()`).
public enum AmbientBackGlassStyle {
    /// High-contrast red foreground color calibrated for light, dark, and bright ambient glows (such as Amber Wood).
    public static func textColor(for theme: AmbientTheme, colorScheme: ColorScheme) -> Color {
        if theme == .amberWood {
            return Color(red: 1.0, green: 0.42, blue: 0.38)
        }
        if theme.isAmbientGlass || colorScheme == .dark {
            return Color(red: 1.0, green: 0.34, blue: 0.34)
        }
        return .red
    }

    /// Translucent `.clear` Liquid Glass tint calibrated to keep red labels legible over ambient glows.
    public static func glassTint(for theme: AmbientTheme, colorScheme: ColorScheme) -> Color {
        if theme == .amberWood {
            return Color.black.opacity(0.54)
        }
        if theme.isAmbientGlass || colorScheme == .dark {
            return Color.black.opacity(0.36)
        }
        return Color.white.opacity(0.24)
    }
}

private struct AmbientBackGlassButtonModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isLiquidGlassEnabled) private var isLiquidGlassEnabled
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let tint = AmbientBackGlassStyle.glassTint(for: theme, colorScheme: colorScheme)
        let styled = content
            .foregroundStyle(AmbientBackGlassStyle.textColor(for: theme, colorScheme: colorScheme))
        #if os(iOS)
        if reduceTransparency {
            styled.background(
                theme.isAmbientGlass
                    ? theme.reducedTransparencyCardFillColor
                    : Color(uiColor: .secondarySystemGroupedBackground),
                in: Capsule()
            )
        } else if !isLiquidGlassEnabled {
            styled.background(
                theme.isAmbientGlass
                    ? theme.listRowFillColor(reduceTransparency: false)
                    : Color(uiColor: .secondarySystemGroupedBackground),
                in: Capsule()
            )
        } else if #available(iOS 26.0, *) {
            styled.glassEffect(.clear.tint(tint).interactive(), in: .capsule)
        } else {
            styled.background(.ultraThinMaterial, in: Capsule())
        }
        #else
        styled.background(
            theme.isAmbientGlass ? theme.listRowFillColor(reduceTransparency: reduceTransparency) : Color.secondary.opacity(0.14),
            in: Capsule()
        )
        #endif
    }
}

private struct AmbientBackGlassCircleButtonModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isLiquidGlassEnabled) private var isLiquidGlassEnabled
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let tint = AmbientBackGlassStyle.glassTint(for: theme, colorScheme: colorScheme)
        let styled = content
            .foregroundStyle(AmbientBackGlassStyle.textColor(for: theme, colorScheme: colorScheme))
        #if os(iOS)
        if reduceTransparency {
            styled.background(
                theme.isAmbientGlass
                    ? theme.reducedTransparencyCardFillColor
                    : Color(uiColor: .secondarySystemGroupedBackground),
                in: Circle()
            )
        } else if !isLiquidGlassEnabled {
            styled.background(
                theme.isAmbientGlass
                    ? theme.listRowFillColor(reduceTransparency: false)
                    : Color(uiColor: .secondarySystemGroupedBackground),
                in: Circle()
            )
        } else if #available(iOS 26.0, *) {
            styled.glassEffect(.clear.tint(tint).interactive(), in: .circle)
        } else {
            styled.background(.ultraThinMaterial, in: Circle())
        }
        #else
        styled.background(
            theme.isAmbientGlass ? theme.listRowFillColor(reduceTransparency: reduceTransparency) : Color.secondary.opacity(0.14),
            in: Circle()
        )
        #endif
    }
}

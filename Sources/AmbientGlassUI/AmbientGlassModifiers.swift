import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

public extension View {
    /// Injects the persisted `AmbientTheme` and Liquid Glass toggle state (environment values,
    /// custom font, accent tint, and dark color scheme) at the root of an app or scene.
    func ambientGlassRoot(
        storageKey: String = AmbientTheme.defaultStorageKey,
        liquidGlassStorageKey: String = AmbientTheme.defaultLiquidGlassStorageKey
    ) -> some View {
        modifier(
            AmbientGlassRootModifier(
                storageKey: storageKey,
                liquidGlassStorageKey: liquidGlassStorageKey
            )
        )
    }

    /// Injects an explicit `AmbientTheme` value and Liquid Glass toggle state
    /// (useful for previews or custom state stores).
    func ambientGlassTheme(_ theme: AmbientTheme, isLiquidGlassEnabled: Bool = true) -> some View {
        self
            .environment(\.ambientTheme, theme)
            .environment(\.isLiquidGlassEnabled, isLiquidGlassEnabled)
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

    /// Native capsule action button style (`.bordered` + `.buttonBorderShape(.capsule)`) with
    /// calibrated semantic tinting and no wireframe borders, safe for placement *inside* glass cards
    /// (avoids nested Liquid Glass sampling artifacts).
    func ambientCapsuleAction(tint: Color? = nil) -> some View {
        modifier(AmbientCapsuleActionModifier(tint: tint))
    }

    /// Applies the active ambient theme gradient, color scheme, and font to modal sheet content.
    func ambientSheetChrome() -> some View {
        modifier(AmbientSheetChromeModifier())
    }

    /// Standard screen chrome matching native iOS 26/27 Liquid Glass:
    /// full-bleed `containerBackground` for `.navigation` plus native progressive
    /// top-edge blur (`.scrollEdgeEffectStyle(.soft, for: .top)`) with zero material overlays.
    func ambientScreen() -> some View {
        modifier(AmbientScreenModifier())
    }

    /// Synchronizes an iOS `TabView` / `UITabBar` surface with the active `AmbientTheme`
    /// and Liquid Glass toggle: preserves native Liquid Glass when enabled, and switches
    /// to a calm opaque theme-matched background when Liquid Glass is disabled.
    func ambientTabBarChrome() -> some View {
        modifier(AmbientTabBarChromeModifier())
    }
}

/// Tab bar chrome policy driven by the Liquid Glass toggle and Reduce Transparency.
public enum AmbientTabBarAppearanceMode: Equatable, Sendable {
    case liquidGlass
    case opaque

    public static func resolve(
        isLiquidGlassEnabled: Bool,
        reduceTransparency: Bool = false
    ) -> Self {
        if !isLiquidGlassEnabled || reduceTransparency {
            return .opaque
        }
        return .liquidGlass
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

    init(storageKey: String, liquidGlassStorageKey: String) {
        _themeRaw = AppStorage(wrappedValue: AmbientTheme.standard.rawValue, storageKey)
        _isLiquidGlassEnabled = AppStorage(wrappedValue: true, liquidGlassStorageKey)
    }

    func body(content: Content) -> some View {
        content.ambientGlassTheme(
            AmbientTheme.resolve(themeRaw),
            isLiquidGlassEnabled: isLiquidGlassEnabled
        )
    }
}

/// Motion contract for the subtle live ambient background canvas.
public enum AmbientBackgroundMotion {
    public static let cycleDuration: Double = 11.0

    public static func shouldAnimate(isAmbientGlass: Bool, reduceMotion: Bool) -> Bool {
        isAmbientGlass && !reduceMotion
    }
}

/// Full-bleed dark-to-glow ambient canvas with a slow, low-power breathing light drift
/// anchored in the mid-lower canvas so the top stays calm and the bottom under cards and
/// tab bar never overexposes. Automatically falls back to a static gradient when Reduce Motion is enabled.
public struct AmbientBackgroundView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let theme: AmbientTheme
    @State private var phase = false

    public init(theme: AmbientTheme) {
        self.theme = theme
    }

    public var body: some View {
        ZStack {
            theme.backgroundGradient

            if AmbientBackgroundMotion.shouldAnimate(isAmbientGlass: theme.isAmbientGlass, reduceMotion: reduceMotion) {
                GeometryReader { proxy in
                    let span = max(proxy.size.width, proxy.size.height)
                    ZStack {
                        RadialGradient(
                            colors: [theme.ambientGlowColor.opacity(0.12), .clear],
                            center: UnitPoint(x: phase ? 0.24 : 0.76, y: phase ? 0.78 : 0.64),
                            startRadius: span * 0.04,
                            endRadius: span * 0.58
                        )
                        RadialGradient(
                            colors: [theme.ambientGlowColor.opacity(0.07), .clear],
                            center: UnitPoint(x: phase ? 0.78 : 0.28, y: phase ? 0.60 : 0.80),
                            startRadius: span * 0.02,
                            endRadius: span * 0.48
                        )
                    }
                    .allowsHitTesting(false)
                }
            }

            if theme.isAmbientGlass {
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.76),
                        .init(color: Color.black.opacity(0.18), location: 1.00),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)
            }
        }
        .onAppear {
            guard AmbientBackgroundMotion.shouldAnimate(isAmbientGlass: theme.isAmbientGlass, reduceMotion: reduceMotion) else {
                phase = false
                return
            }
            withAnimation(.easeInOut(duration: AmbientBackgroundMotion.cycleDuration).repeatForever(autoreverses: true)) {
                phase = true
            }
        }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced {
                withAnimation(nil) { phase = false }
            } else if theme.isAmbientGlass {
                withAnimation(.easeInOut(duration: AmbientBackgroundMotion.cycleDuration).repeatForever(autoreverses: true)) {
                    phase = true
                }
            }
        }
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
                content
                    .background(theme.listRowFillColor(reduceTransparency: reduceTransparency), in: shape)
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

/// Semantic tint calibration for native capsule action buttons (`ambientCapsuleAction`).
public enum AmbientCapsuleActionStyle {
    public static func resolvedTint(for tint: Color?, theme: AmbientTheme) -> Color? {
        guard theme.isAmbientGlass else { return tint }
        switch tint {
        case .red:
            return Color(red: 1.0, green: 0.46, blue: 0.46)
        case .yellow:
            return Color(red: 1.0, green: 0.86, blue: 0.30)
        case let custom?:
            return custom
        case nil:
            return Color.white.opacity(0.92)
        }
    }
}

private struct AmbientCapsuleActionModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    let tint: Color?

    func body(content: Content) -> some View {
        content
            .buttonStyle(.bordered)
            .controlSize(.small)
            .buttonBorderShape(.capsule)
            .tint(AmbientCapsuleActionStyle.resolvedTint(for: tint, theme: theme))
    }
}

private struct AmbientSheetChromeModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    @Environment(\.isLiquidGlassEnabled) private var isLiquidGlassEnabled

    func body(content: Content) -> some View {
        content
            .ambientPageBackground()
            .ambientGlassTheme(theme, isLiquidGlassEnabled: isLiquidGlassEnabled)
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

private struct AmbientTabBarSyncKey: Equatable {
    let theme: AmbientTheme
    let mode: AmbientTabBarAppearanceMode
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
        let syncKey = AmbientTabBarSyncKey(theme: theme, mode: mode)
        content
            .background {
                if mode == .opaque {
                    Color.clear
                        .toolbarBackground(theme.opaqueTabBarBackgroundColor, for: .tabBar)
                        .toolbarBackgroundVisibility(.visible, for: .tabBar)
                } else {
                    Color.clear
                        .toolbarBackgroundVisibility(.automatic, for: .tabBar)
                }
            }
            .onAppear { Self.applyUITabBarAppearance(theme: theme, mode: mode) }
            .onChange(of: syncKey) { _, next in
                Self.applyUITabBarAppearance(theme: next.theme, mode: next.mode)
            }
        #else
        content
        #endif
    }

    #if os(iOS)
    @MainActor
    private static func applyUITabBarAppearance(theme: AmbientTheme, mode: AmbientTabBarAppearanceMode) {
        let appearance = UITabBarAppearance()
        switch mode {
        case .opaque:
            appearance.configureWithOpaqueBackground()
            appearance.backgroundEffect = nil
            appearance.backgroundColor = UIColor(theme.opaqueTabBarBackgroundColor)
            appearance.shadowColor = theme.isAmbientGlass
                ? UIColor.white.withAlphaComponent(0.12)
                : UIColor.separator
            UITabBar.appearance().isTranslucent = false
            UITabBar.appearance().standardAppearance = appearance
            UITabBar.appearance().scrollEdgeAppearance = appearance
        case .liquidGlass:
            appearance.configureWithDefaultBackground()
            UITabBar.appearance().isTranslucent = true
            UITabBar.appearance().standardAppearance = appearance
            UITabBar.appearance().scrollEdgeAppearance = nil
        }

        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                updateTabBars(in: window, appearance: appearance, mode: mode)
            }
        }
    }

    @MainActor
    private static func updateTabBars(in view: UIView, appearance: UITabBarAppearance, mode: AmbientTabBarAppearanceMode) {
        if let tabBar = view as? UITabBar {
            tabBar.isTranslucent = (mode == .liquidGlass)
            tabBar.standardAppearance = appearance
            tabBar.scrollEdgeAppearance = (mode == .opaque) ? appearance : nil
            tabBar.setNeedsLayout()
        }
        for subview in view.subviews {
            updateTabBars(in: subview, appearance: appearance, mode: mode)
        }
    }
    #endif
}

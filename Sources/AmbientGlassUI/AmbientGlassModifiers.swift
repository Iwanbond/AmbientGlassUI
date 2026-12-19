import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

public extension View {
    /// Injects the persisted `AmbientTheme` (environment value, custom font, accent tint,
    /// and dark color scheme) at the root of an app or scene.
    func ambientGlassRoot(storageKey: String = AmbientTheme.defaultStorageKey) -> some View {
        modifier(AmbientGlassRootModifier(storageKey: storageKey))
    }

    /// Injects an explicit `AmbientTheme` value (useful for previews or custom state stores).
    func ambientGlassTheme(_ theme: AmbientTheme) -> some View {
        self
            .environment(\.ambientTheme, theme)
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

    /// High-contrast translucent capsule button style designed for placement *inside* glass cards
    /// (avoids nested Liquid Glass sampling artifacts).
    func ambientCapsuleAction(tint: Color? = nil) -> some View {
        modifier(AmbientCapsuleActionModifier(tint: tint))
    }

    /// Applies the active ambient theme gradient, color scheme, and font to modal sheet content.
    func ambientSheetChrome() -> some View {
        modifier(AmbientSheetChromeModifier())
    }

    /// Adds a feathered progressive blur under the status bar and top toolbar so scrolled content
    /// melts smoothly into the upper edge without a harsh clipping line.
    func ambientProgressiveTopBlur(height: CGFloat = AmbientProgressiveTopBlur.defaultHeight) -> some View {
        modifier(AmbientProgressiveTopBlurModifier(height: height))
    }
}

/// Groups sibling Liquid Glass cards into a shared `GlassEffectContainer` sampling region
/// on iOS 26+ / macOS 26+ when an ambient theme is active and Reduce Transparency is off.
public struct AmbientGlassContainer<Content: View>: View {
    @Environment(\.ambientTheme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private let spacing: CGFloat
    private let content: Content

    public init(spacing: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        if theme.isAmbientGlass && !reduceTransparency {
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

    init(storageKey: String) {
        _themeRaw = AppStorage(wrappedValue: AmbientTheme.standard.rawValue, storageKey)
    }

    func body(content: Content) -> some View {
        content.ambientGlassTheme(AmbientTheme.resolve(themeRaw))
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
/// anchored in the lower half so the deep black top stays crisp.
/// Automatically falls back to a static gradient when Reduce Motion is enabled.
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
                            colors: [theme.ambientGlowColor.opacity(0.22), .clear],
                            center: UnitPoint(x: phase ? 0.22 : 0.78, y: phase ? 0.88 : 0.74),
                            startRadius: span * 0.04,
                            endRadius: span * 0.62
                        )
                        RadialGradient(
                            colors: [theme.ambientGlowColor.opacity(0.14), .clear],
                            center: UnitPoint(x: phase ? 0.80 : 0.26, y: phase ? 0.68 : 0.94),
                            startRadius: span * 0.02,
                            endRadius: span * 0.52
                        )
                    }
                    .allowsHitTesting(false)
                }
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
            if reduceTransparency {
                content
                    .background(isEnabled ? theme.reducedTransparencyCardFillColor : Color.clear, in: shape)
                    .overlay(shape.strokeBorder(theme.cardBorderGradient, lineWidth: isEnabled ? 0.75 : 0))
            } else if #available(iOS 26.0, macOS 26.0, *) {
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
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let shape: S

    func body(content: Content) -> some View {
        if theme.isAmbientGlass {
            if reduceTransparency {
                content
                    .background(theme.reducedTransparencyCardFillColor, in: shape)
                    .overlay(shape.stroke(theme.cardBorderGradient, lineWidth: 0.75))
            } else if #available(iOS 26.0, macOS 26.0, *) {
                content
                    .glassEffect(.regular.tint(theme.floatingGlassTint), in: shape)
                    .overlay(shape.stroke(theme.cardBorderGradient, lineWidth: 0.65))
            } else {
                content
                    .background(.ultraThinMaterial, in: shape)
                    .background(theme.cardFillColor, in: shape)
                    .overlay(shape.stroke(theme.cardBorderGradient, lineWidth: 0.75))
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

private struct AmbientCapsuleActionModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme
    let tint: Color?

    func body(content: Content) -> some View {
        if theme.isAmbientGlass {
            content
                .buttonStyle(AmbientCapsuleActionButtonStyle(tint: tint))
                .controlSize(.small)
        } else {
            content
                .buttonStyle(.bordered)
                .controlSize(.small)
                .buttonBorderShape(.roundedRectangle(radius: 10))
                .tint(tint)
        }
    }
}

private struct AmbientCapsuleActionButtonStyle: ButtonStyle {
    let tint: Color?

    private var foreground: Color {
        switch tint {
        case .red:
            return Color(red: 1.0, green: 0.46, blue: 0.46)
        case .yellow:
            return Color(red: 1.0, green: 0.86, blue: 0.30)
        case let custom?:
            return custom
        case nil:
            return Color.white.opacity(0.95)
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(foreground)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background {
                ZStack {
                    Capsule().fill(Color.black.opacity(0.24))
                    Capsule().fill(tint != nil ? foreground.opacity(0.14) : Color.white.opacity(0.09))
                }
            }
            .overlay(
                Capsule()
                    .strokeBorder(
                        tint != nil ? foreground.opacity(0.32) : Color.white.opacity(0.26),
                        lineWidth: 0.65
                    )
            )
            .opacity(configuration.isPressed ? 0.65 : 1.0)
            .contentShape(Capsule())
    }
}

private struct AmbientSheetChromeModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme

    func body(content: Content) -> some View {
        content
            .ambientPageBackground()
            .ambientGlassTheme(theme)
    }
}

/// Feathered progressive top-edge blur overlay anchored under the status bar and navigation bar.
/// Uses multi-stage gradient-masked blur + subtle upper-canvas tint fade so scrolling content
/// softens progressively upward without a hard horizontal edge.
public struct AmbientProgressiveTopBlur: View {
    public static let defaultHeight: CGFloat = 112

    @Environment(\.ambientTheme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private let height: CGFloat

    public init(height: CGFloat = defaultHeight) {
        self.height = max(0, height)
    }

    public var body: some View {
        if theme.isAmbientGlass && height > 0 {
            ZStack(alignment: .top) {
                if !reduceTransparency {
                    // Stage 1: soft deep blur feather reaching furthest down
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .mask(
                            LinearGradient(
                                stops: [
                                    .init(color: .black.opacity(0.95), location: 0.00),
                                    .init(color: .black.opacity(0.62), location: 0.42),
                                    .init(color: .black.opacity(0.18), location: 0.74),
                                    .init(color: .clear, location: 1.00),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    // Stage 2: denser top-band blur under status bar & toolbar controls
                    Rectangle()
                        .fill(.thinMaterial)
                        .frame(height: height * 0.62)
                        .mask(
                            LinearGradient(
                                stops: [
                                    .init(color: .black, location: 0.00),
                                    .init(color: .black.opacity(0.55), location: 0.55),
                                    .init(color: .clear, location: 1.00),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }

                // Subtle upper-canvas tint scrim matching the theme's obsidian top
                LinearGradient(
                    stops: [
                        .init(color: theme.topEdgeColor.opacity(reduceTransparency ? 0.96 : 0.78), location: 0.00),
                        .init(color: theme.topEdgeColor.opacity(reduceTransparency ? 0.80 : 0.44), location: 0.45),
                        .init(color: theme.topEdgeColor.opacity(0.0), location: 1.00),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .ignoresSafeArea(edges: .top)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

private struct AmbientProgressiveTopBlurModifier: ViewModifier {
    let height: CGFloat

    func body(content: Content) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            content
                .scrollEdgeEffectStyle(.soft, for: .top)
                .overlay(alignment: .top) {
                    AmbientProgressiveTopBlur(height: height)
                }
        } else {
            content
                .overlay(alignment: .top) {
                    AmbientProgressiveTopBlur(height: height)
                }
        }
    }
}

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

private struct AmbientPageBackgroundModifier: ViewModifier {
    @Environment(\.ambientTheme) private var theme

    func body(content: Content) -> some View {
        #if os(iOS)
        if theme.isAmbientGlass {
            content.containerBackground(theme.backgroundGradient, for: .navigation)
        } else {
            content.containerBackground(Color(uiColor: .systemGroupedBackground), for: .navigation)
        }
        #else
        if theme.isAmbientGlass {
            content.background(theme.backgroundGradient.ignoresSafeArea())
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
        // Apply glass/fill chrome inside `.background` / `.overlay` keyed by `isEnabled`
        // so `content` itself never branches (preserving `@State` and `Chart` identity)
        // while `isEnabled == false` omits `.glassEffect` completely (preventing iOS 26/27
        // Liquid Glass ghost plates on hidden sizing proxies or offscreen pager slides).
        if theme.isAmbientGlass {
            #if os(iOS)
            let shape = RoundedRectangle(cornerRadius: cornerRadius + 8, style: .continuous)
            #else
            let shape = RoundedRectangle(cornerRadius: cornerRadius + 4, style: .continuous)
            #endif
            content
                .background {
                    if isEnabled {
                        if reduceTransparency {
                            shape.fill(theme.reducedTransparencyCardFillColor)
                        } else if #available(iOS 26.0, macOS 26.0, *) {
                            Color.clear
                                .glassEffect(.clear.tint(Color.white.opacity(0.06)), in: shape)
                        } else {
                            ZStack {
                                shape.fill(.ultraThinMaterial)
                                shape.fill(theme.cardFillColor)
                            }
                        }
                    }
                }
                .overlay {
                    if isEnabled {
                        if reduceTransparency {
                            shape.strokeBorder(theme.cardBorderGradient, lineWidth: 0.75)
                        } else if #available(iOS 26.0, macOS 26.0, *) {
                            EmptyView()
                        } else {
                            shape.strokeBorder(theme.cardBorderGradient, lineWidth: 0.75)
                        }
                    }
                }
        } else {
            #if os(iOS)
            let shape = RoundedRectangle(cornerRadius: cornerRadius + 6, style: .continuous)
            content.background {
                if isEnabled {
                    shape.fill(Color(uiColor: .secondarySystemGroupedBackground))
                }
            }
            #else
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            content
                .background {
                    if isEnabled {
                        shape.fill(Color(nsColor: .controlBackgroundColor).opacity(0.6))
                    }
                }
                .overlay {
                    if isEnabled {
                        shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                    }
                }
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
                    .glassEffect(.regular.tint(Color.white.opacity(0.05)), in: shape)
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

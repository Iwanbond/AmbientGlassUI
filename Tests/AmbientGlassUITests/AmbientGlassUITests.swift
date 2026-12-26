import Testing
import SwiftUI
@testable import AmbientGlassUI

@Suite("AmbientGlassUI")
struct AmbientGlassUITests {
    @Test("All six themes are exposed in canonical order")
    func allCasesOrder() {
        #expect(AmbientTheme.allCases == [.standard, .cobalt, .emerald, .indigo, .slate, .amberWood])
        #expect(AmbientTheme.allCases.count == 6)
    }

    @Test("Resolve falls back to standard for missing or unknown raw values")
    func resolveFallback() {
        #expect(AmbientTheme.resolve(nil) == .standard)
        #expect(AmbientTheme.resolve("") == .standard)
        #expect(AmbientTheme.resolve("unknown-theme") == .standard)
        for theme in AmbientTheme.allCases {
            #expect(AmbientTheme.resolve(theme.rawValue) == theme)
        }
    }

    @Test("Standard theme preserves system appearance, font, and chart colors")
    func standardThemeContract() {
        let theme = AmbientTheme.standard
        #expect(!theme.isAmbientGlass)
        #expect(!theme.usesCustomFont)
        #expect(theme.preferredColorScheme == nil)
        #expect(theme.accentTint == nil)
        #expect(theme.gradientStops.isEmpty)
        #expect(theme.auroraMeshColors.isEmpty)
        #expect(theme.ambientGlowColor == .clear)
        #expect(theme.ambientHighlightColor == .clear)
        #expect(theme.baseEnvironmentFont == nil)
        #expect(theme.chartPrimaryColor == .green)
        #expect(theme.chartSecondaryColor == .orange)
        #expect(theme.chartTotalColor == .secondary)
        #expect(theme.chartGridLineColor == Color.primary.opacity(0.08))
    }

    @Test("Ambient glass themes provide dark scheme, 5 balanced gradient stops, dark glass tints, and unified SF Pro typography")
    func ambientGlassThemesContract() {
        let customThemes: [AmbientTheme] = [.cobalt, .emerald, .indigo, .slate, .amberWood]
        for theme in customThemes {
            #expect(theme.isAmbientGlass)
            #expect(!theme.usesCustomFont)
            #expect(theme.preferredColorScheme == .dark)
            #expect(theme.accentTint != nil)
            #expect(theme.gradientStops.count == 5)
            #expect(theme.auroraMeshColors.count == 9)
            #expect(theme.gradientStops.first?.location == 0.0)
            #expect(theme.gradientStops[1].location >= 0.30)
            #expect(theme.gradientStops[2].location >= 0.60)
            #expect(theme.gradientStops.last?.location == 1.0)
            #expect(theme.auroraMeshColors[0] == theme.gradientStops[0].color)
            #expect(theme.auroraMeshColors[1] == theme.gradientStops[0].color)
            #expect(theme.auroraMeshColors[2] == theme.gradientStops[0].color)
            #expect(theme.auroraMeshColors[7] == theme.gradientStops[4].color)
            #expect(theme.ambientGlowColor != .clear)
            #expect(theme.ambientHighlightColor != .clear)
            #expect(theme.topEdgeColor != .clear)
            #expect(theme.primaryTextColor == Color.white.opacity(0.96))
            #expect(theme.secondaryTextColor == Color.white.opacity(0.80))
            #expect(theme.tertiaryTextColor == Color.white.opacity(0.58))
            #expect(theme.cardGlassTint == Color.black.opacity(0.28))
            #expect(theme.floatingGlassTint == Color.black.opacity(0.52))
            #expect(theme.cardFillColor == Color.black.opacity(0.38))
            #expect(theme.listRowFillColor == Color.black.opacity(0.40))
            #expect(theme.baseEnvironmentFont == nil)
            #expect(theme.font(.body) == Font.system(.body, design: .default).weight(.regular))
            #expect(theme.numericFont(.callout, weight: .semibold) == Font.system(.callout, design: .default).weight(.semibold).monospacedDigit())
            #expect(theme.chartPrimaryColor != .green)
            #expect(theme.chartSecondaryColor != .orange)
            #expect(theme.chartTotalColor != .secondary)
            #expect(theme.chartGridLineColor == Color.white.opacity(0.20))
        }
    }

    @Test("AmbientBackgroundMotion respects Reduce Motion, Low Power Mode, inactive scene, scroll freeze, and Live Background toggle")
    func ambientBackgroundMotionContract() {
        #expect(AmbientBackgroundMotion.shouldAnimate(isAmbientGlass: true, reduceMotion: false))
        #expect(!AmbientBackgroundMotion.shouldAnimate(isAmbientGlass: true, reduceMotion: true))
        #expect(!AmbientBackgroundMotion.shouldAnimate(isAmbientGlass: false, reduceMotion: false))
        #expect(!AmbientBackgroundMotion.shouldAnimate(isAmbientGlass: false, reduceMotion: true))
        #expect(AmbientBackgroundMotion.cycleDuration >= 14.0 && AmbientBackgroundMotion.cycleDuration <= 18.0)
        #expect(abs(AmbientBackgroundMotion.frameInterval - 1.0 / 20.0) < 0.0001)
        #expect(!AmbientHDRSupport.supportsHDR(potentialEDRHeadroom: 1.0))
        #expect(AmbientHDRSupport.supportsHDR(potentialEDRHeadroom: 2.0))

        #expect(AmbientBackgroundMotion.shouldAnimateAurora(
            isAmbientGlass: true, isLiveBackgroundEnabled: true, reduceMotion: false,
            isLowPowerMode: false, isSceneActive: true, isScrollFrozen: false
        ))
        #expect(!AmbientBackgroundMotion.shouldAnimateAurora(
            isAmbientGlass: false, isLiveBackgroundEnabled: true, reduceMotion: false,
            isLowPowerMode: false, isSceneActive: true, isScrollFrozen: false
        ))
        #expect(!AmbientBackgroundMotion.shouldAnimateAurora(
            isAmbientGlass: true, isLiveBackgroundEnabled: false, reduceMotion: false,
            isLowPowerMode: false, isSceneActive: true, isScrollFrozen: false
        ))
        #expect(!AmbientBackgroundMotion.shouldAnimateAurora(
            isAmbientGlass: true, isLiveBackgroundEnabled: true, reduceMotion: true,
            isLowPowerMode: false, isSceneActive: true, isScrollFrozen: false
        ))
        #expect(!AmbientBackgroundMotion.shouldAnimateAurora(
            isAmbientGlass: true, isLiveBackgroundEnabled: true, reduceMotion: false,
            isLowPowerMode: true, isSceneActive: true, isScrollFrozen: false
        ))
        #expect(!AmbientBackgroundMotion.shouldAnimateAurora(
            isAmbientGlass: true, isLiveBackgroundEnabled: true, reduceMotion: false,
            isLowPowerMode: false, isSceneActive: false, isScrollFrozen: false
        ))
        #expect(!AmbientBackgroundMotion.shouldAnimateAurora(
            isAmbientGlass: true, isLiveBackgroundEnabled: true, reduceMotion: false,
            isLowPowerMode: false, isSceneActive: true, isScrollFrozen: true
        ))

        #expect(!AmbientTheme.defaultLiveBackgroundStorageKey.isEmpty)
        #expect(AmbientTheme.defaultLiveBackgroundStorageKey != AmbientTheme.defaultLiquidGlassStorageKey)
        var env = EnvironmentValues()
        #expect(env.isLiveBackgroundEnabled)
        env.isLiveBackgroundEnabled = false
        #expect(!env.isLiveBackgroundEnabled)

        let p0 = AmbientAuroraMath.meshPoints(at: 0)
        let p4 = AmbientAuroraMath.meshPoints(at: 4)
        #expect(p0.count == 9)
        #expect(p4.count == 9)
        for pts in [p0, p4] {
            #expect(pts[0] == SIMD2<Float>(0, 0))
            #expect(pts[2] == SIMD2<Float>(1, 0))
            #expect(pts[6] == SIMD2<Float>(0, 1))
            #expect(pts[8] == SIMD2<Float>(1, 1))
            for pt in pts {
                #expect(pt.x >= 0 && pt.x <= 1)
                #expect(pt.y >= 0 && pt.y <= 1)
            }
        }
        #expect(p0[4] != p4[4])

        var primaryXs: [CGFloat] = []
        var primaryYs: [CGFloat] = []
        for t in stride(from: 0.0, through: 22.0, by: 1.0) {
            let spec = AmbientAuroraMath.specularCenter(at: t)
            let primary = AmbientAuroraMath.primaryGlowCenter(at: t)
            let secondary = AmbientAuroraMath.secondaryGlowCenter(at: t)
            #expect(spec.x >= 0 && spec.x <= 1)
            #expect(spec.y >= 0.70 && spec.y <= 1)
            #expect(primary.x >= 0 && primary.x <= 1)
            #expect(primary.y >= 0.45 && primary.y <= 1)
            #expect(secondary.x >= 0 && secondary.x <= 1)
            #expect(secondary.y >= 0.44 && secondary.y <= 1)
            primaryXs.append(primary.x)
            primaryYs.append(primary.y)
        }
        let xSpan = (primaryXs.max() ?? 0) - (primaryXs.min() ?? 0)
        let ySpan = (primaryYs.max() ?? 0) - (primaryYs.min() ?? 0)
        #expect(ySpan > xSpan)
    }

    @Test("Bundled Manrope font resource exists and registers with CoreText")
    func bundledFontRegisters() {
        #expect(AmbientThemeFont.bundledFontURL != nil)
        #expect(AmbientThemeFont.registerIfNeeded())
    }

    @Test("Circular menu swatches render cleanly for all six themes")
    func menuSwatchesRender() {
        for theme in AmbientTheme.allCases {
            #expect(theme.swatchRGBStops.count >= 2)
            _ = theme.menuSwatch
        }
    }

    @Test("All semantic icon roles resolve to colors")
    func iconRolesResolve() {
        #expect(AmbientIconRole.allCases.count == 11)
        for role in AmbientIconRole.allCases {
            _ = role.color
        }
    }

    @Test("Text roles and dashed checkbox geometry contract are well-formed")
    func textRolesAndDashedRing() {
        #expect(AmbientTextRole.allCases == [.primary, .secondary, .tertiary])
        for theme in AmbientTheme.allCases {
            for role in AmbientTextRole.allCases {
                _ = role.color(for: theme)
            }
        }
        #expect(AmbientTheme.standard.primaryTextColor == .primary)
        #expect(AmbientTheme.standard.secondaryTextColor == .secondary)

        let pattern = AmbientDashedCircleStyle.dashPattern(diameter: 26, segments: 12)
        #expect(pattern.count == 2)
        #expect(pattern[0] > 0)
        #expect(pattern[1] > pattern[0])
        let total = (pattern[0] + pattern[1]) * 12
        #expect(abs(total - (.pi * 26)) < 0.01)
    }

    @Test("Localized theme titles resolve in English and Russian")
    func localizedTitles() {
        AmbientStrings.$localeOverride.withValue(Locale(identifier: "en")) {
            #expect(AmbientTheme.standard.title == "Standard")
            #expect(AmbientTheme.cobalt.title == "Cobalt")
            #expect(AmbientTheme.emerald.title == "Emerald")
            #expect(AmbientTheme.indigo.title == "Indigo")
            #expect(AmbientTheme.slate.title == "Slate")
            #expect(AmbientTheme.amberWood.title == "Amber Wood")
            #expect(AmbientStrings.localized("Liquid Glass") == "Liquid Glass")
            #expect(AmbientStrings.localized("Live Background") == "Live Background")
        }
        AmbientStrings.$localeOverride.withValue(Locale(identifier: "ru")) {
            #expect(AmbientTheme.standard.title == "Стандартный")
            #expect(AmbientTheme.cobalt.title == "Кобальт")
            #expect(AmbientTheme.emerald.title == "Изумруд")
            #expect(AmbientTheme.indigo.title == "Индиго")
            #expect(AmbientTheme.slate.title == "Графит")
            #expect(AmbientTheme.amberWood.title == "Янтарное дерево")
            #expect(AmbientStrings.localized("Liquid Glass") == "Жидкое стекло")
            #expect(AmbientStrings.localized("Live Background") == "Живой фон")
        }
    }

    @Test("Liquid Glass toggle defaults to enabled and flat smoked mode disables glass surfaces and container")
    func liquidGlassToggleContract() {
        #expect(!AmbientTheme.defaultLiquidGlassStorageKey.isEmpty)
        #expect(AmbientTheme.defaultLiquidGlassStorageKey != AmbientTheme.defaultStorageKey)

        var env = EnvironmentValues()
        #expect(env.isLiquidGlassEnabled)
        env.isLiquidGlassEnabled = false
        #expect(!env.isLiquidGlassEnabled)

        #expect(
            AmbientGlassSurfaceMode.resolve(
                isAmbientGlass: false,
                isLiquidGlassEnabled: true,
                reduceTransparency: false
            ) == .standard
        )
        #expect(
            AmbientGlassSurfaceMode.resolve(
                isAmbientGlass: false,
                isLiquidGlassEnabled: false,
                reduceTransparency: false
            ) == .standard
        )
        #expect(
            AmbientGlassSurfaceMode.resolve(
                isAmbientGlass: true,
                isLiquidGlassEnabled: true,
                reduceTransparency: false
            ) == .liquidGlass
        )
        #expect(
            AmbientGlassSurfaceMode.resolve(
                isAmbientGlass: true,
                isLiquidGlassEnabled: true,
                reduceTransparency: true
            ) == .reducedTransparency
        )
        #expect(
            AmbientGlassSurfaceMode.resolve(
                isAmbientGlass: true,
                isLiquidGlassEnabled: false,
                reduceTransparency: false
            ) == .flatSmoked
        )
        #expect(
            AmbientGlassSurfaceMode.resolve(
                isAmbientGlass: true,
                isLiquidGlassEnabled: false,
                reduceTransparency: true
            ) == .flatSmoked
        )

        #expect(
            AmbientGlassContainer<EmptyView>.shouldUseGlassContainer(
                isAmbientGlass: true,
                isLiquidGlassEnabled: true,
                reduceTransparency: false
            )
        )
        #expect(
            !AmbientGlassContainer<EmptyView>.shouldUseGlassContainer(
                isAmbientGlass: true,
                isLiquidGlassEnabled: false,
                reduceTransparency: false
            )
        )
        #expect(
            !AmbientGlassContainer<EmptyView>.shouldUseGlassContainer(
                isAmbientGlass: true,
                isLiquidGlassEnabled: true,
                reduceTransparency: true
            )
        )
        #expect(
            !AmbientGlassContainer<EmptyView>.shouldUseGlassContainer(
                isAmbientGlass: false,
                isLiquidGlassEnabled: true,
                reduceTransparency: false
            )
        )
    }

    @Test("Reduce Transparency resolves opaque high-contrast fills distinct from translucent glass fills")
    func reduceTransparencyFills() {
        for theme in AmbientTheme.allCases where theme.isAmbientGlass {
            #expect(theme.cardFillColor(reduceTransparency: false) == theme.cardFillColor)
            #expect(theme.cardFillColor(reduceTransparency: true) == theme.reducedTransparencyCardFillColor)
            #expect(theme.cardFillColor(reduceTransparency: true) != theme.cardFillColor)
            #expect(theme.listRowFillColor(reduceTransparency: false) == theme.listRowFillColor)
            #expect(theme.listRowFillColor(reduceTransparency: true) == theme.reducedTransparencyListRowFillColor)
            #expect(theme.listRowFillColor(reduceTransparency: true) != theme.listRowFillColor)
        }
    }

    @Test("AmbientFlowRowLayoutMath avoids hardcoded 400 width and clamps oversized children under trailing and center alignment")
    func flowRowLayoutMath() {
        #expect(AmbientFlowRowLayoutMath.measure(sizes: [], maxWidth: nil, spacing: 8) == .zero)

        let natural = AmbientFlowRowLayoutMath.measure(
            sizes: [CGSize(width: 60, height: 24), CGSize(width: 50, height: 24)],
            maxWidth: nil,
            spacing: 8
        )
        #expect(natural == CGSize(width: 118, height: 24))

        let wrapped = AmbientFlowRowLayoutMath.measure(
            sizes: [CGSize(width: 80, height: 24), CGSize(width: 70, height: 24), CGSize(width: 90, height: 24)],
            maxWidth: 160,
            spacing: 8
        )
        #expect(wrapped == CGSize(width: 158, height: 56))

        let bounds = CGRect(x: 16, y: 12, width: 120, height: 100)
        let trailing = AmbientFlowRowLayoutMath.place(
            sizes: [CGSize(width: 240, height: 32), CGSize(width: 40, height: 24)],
            in: bounds,
            spacing: 8,
            alignment: .trailing
        )
        #expect(trailing.count == 2)
        #expect(trailing[0].size.width == 120)
        #expect(trailing[0].origin.x == bounds.minX)
        #expect(trailing[1].origin.x == bounds.maxX - 40)
        #expect(trailing.allSatisfy { $0.origin.x >= bounds.minX })

        let centered = AmbientFlowRowLayoutMath.place(
            sizes: [CGSize(width: 240, height: 32)],
            in: bounds,
            spacing: 8,
            alignment: .center
        )
        #expect(centered[0].size.width == 120)
        #expect(centered[0].origin.x == bounds.minX)
    }

    @Test("AmbientCapsuleActionStyle resolves solid action fills and unselected choice tints across themes")
    func capsuleActionTintResolution() {
        #expect(AmbientCapsuleActionStyle.resolvedActionFill(for: nil, theme: .standard) == .blue)
        #expect(AmbientCapsuleActionStyle.resolvedActionFill(for: .red, theme: .standard) == .red)
        #expect(AmbientCapsuleActionStyle.resolvedActionFill(for: .orange, theme: .standard) == .orange)
        #expect(AmbientCapsuleActionStyle.resolvedActionFill(for: .indigo, theme: .standard) == .indigo)
        #expect(AmbientCapsuleActionStyle.resolvedActionFill(for: .purple, theme: .standard) == .purple)

        for theme in AmbientTheme.allCases where theme.isAmbientGlass {
            #expect(AmbientCapsuleActionStyle.resolvedActionFill(for: nil, theme: theme) == theme.actionFillColor)
            #expect(AmbientCapsuleActionStyle.resolvedActionFill(for: theme.accentTint, theme: theme) == theme.actionFillColor)
            #expect(AmbientCapsuleActionStyle.resolvedActionFill(for: .red, theme: theme) == .red)
            #expect(AmbientCapsuleActionStyle.resolvedActionFill(for: .indigo, theme: theme) == .indigo)
            #expect(AmbientCapsuleActionStyle.resolvedActionFill(for: .purple, theme: theme) == .purple)
            #expect(AmbientCapsuleActionStyle.resolvedChoiceUnselectedTint(for: .purple, theme: theme) != .white)
            #expect(AmbientCapsuleActionStyle.resolvedChoiceUnselectedTint(for: .orange, theme: theme) != .white)
            #expect(AmbientCapsuleActionStyle.resolvedChoiceUnselectedTint(for: .secondary, theme: theme) == Color(white: 0.12))
            #expect(AmbientCapsuleActionStyle.resolvedChoiceUnselectedFill(theme: theme, colorScheme: .dark) == .white)
            for tone in [AmbientStatusTone.positive, .warning, .negative, .neutral, .info] {
                #expect(tone.solidFillColor(for: theme) != .white)
                #expect(tone.solidFillColor(for: theme) != .clear)
            }
        }
        #expect(AmbientCapsuleActionStyle.resolvedChoiceUnselectedFill(theme: .standard, colorScheme: .light) != .white)
    }

    @Test("Harmonized icon palette provides calm theme-calibrated tones and roles across all themes")
    func harmonizedIconPalette() {
        #expect(AmbientIconTone.allCases == [.primary, .accent, .secondary, .warm, .highlight, .muted])
        for theme in AmbientTheme.allCases {
            for tone in AmbientIconTone.allCases {
                let color = theme.iconColor(for: tone)
                #expect(color == tone.color(for: theme))
                #expect(color != .yellow)
                #expect(color != .purple)
                #expect(color != .pink)
            }
            for role in AmbientIconRole.allCases {
                let color = theme.iconColor(for: role)
                #expect(color == role.color(for: theme))
                #expect(color != .yellow)
                #expect(color != .purple)
                #expect(color != .pink)
            }
            #expect(theme.iconColor(for: .primary) != theme.iconColor(for: .muted))
        }
        #expect(AmbientTheme.amberWood.iconColor(for: AmbientIconTone.primary) != AmbientTheme.cobalt.iconColor(for: AmbientIconTone.primary))
        #expect(AmbientTheme.amberWood.iconColor(for: AmbientIconTone.accent) != AmbientTheme.cobalt.iconColor(for: AmbientIconTone.accent))
    }

    @Test("Native TabView switches to frosted blur when Liquid Glass is disabled and opaque when Reduce Transparency is on")
    func tabBarAppearanceModeContract() {
        #expect(AmbientTabBarAppearanceMode.resolve(isLiquidGlassEnabled: true, reduceTransparency: false) == .liquidGlass)
        #expect(AmbientTabBarAppearanceMode.resolve(isLiquidGlassEnabled: false, reduceTransparency: false) == .frostedBlur)
        #expect(AmbientTabBarAppearanceMode.resolve(isLiquidGlassEnabled: true, reduceTransparency: true) == .opaque)
        #expect(AmbientTabBarAppearanceMode.resolve(isLiquidGlassEnabled: false, reduceTransparency: true) == .opaque)

        for theme in AmbientTheme.allCases where theme.isAmbientGlass {
            #expect(theme.opaqueTabBarBackgroundColor != .clear)
            #expect(theme.frostedSurfaceTint != .clear)
        }
        #expect(AmbientTheme.standard.frostedSurfaceTint == .clear)
        #expect(AmbientTheme.amberWood.opaqueTabBarBackgroundColor != AmbientTheme.cobalt.opaqueTabBarBackgroundColor)
    }

    @Test("Sheet backdrop blur, motion tokens, and back glass button styles stay calibrated across themes")
    func sheetBackdropAndBackGlassContract() {
        #expect(AmbientSheetBackdrop.blurRadius == 4.5)
        #expect(AmbientSheetMotion.topBarButtonDiameter == 40)
        for theme in AmbientTheme.allCases {
            for scheme in [ColorScheme.light, .dark] {
                #expect(AmbientBackGlassStyle.textColor(for: theme, colorScheme: scheme) != .clear)
                #expect(AmbientBackGlassStyle.glassTint(for: theme, colorScheme: scheme) != .clear)
            }
        }
        #expect(AmbientBackGlassStyle.glassTint(for: .amberWood, colorScheme: .dark) != AmbientBackGlassStyle.glassTint(for: .cobalt, colorScheme: .dark))
    }
}

import Testing
import SwiftUI
@testable import AmbientGlassUI

@Suite("AmbientGlassUI")
struct AmbientGlassUITests {
    @Test("All five themes are exposed in canonical order")
    func allCasesOrder() {
        #expect(AmbientTheme.allCases == [.standard, .cobalt, .emerald, .indigo, .slate])
        #expect(AmbientTheme.allCases.count == 5)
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
        #expect(theme.baseEnvironmentFont == nil)
        #expect(theme.chartPrimaryColor == .green)
        #expect(theme.chartSecondaryColor == .orange)
        #expect(theme.chartTotalColor == .secondary)
    }

    @Test("Ambient glass themes provide dark scheme, 4 gradient stops, high-contrast tints, and custom font")
    func ambientGlassThemesContract() {
        let customThemes: [AmbientTheme] = [.cobalt, .emerald, .indigo, .slate]
        for theme in customThemes {
            #expect(theme.isAmbientGlass)
            #expect(theme.usesCustomFont)
            #expect(theme.preferredColorScheme == .dark)
            #expect(theme.accentTint != nil)
            #expect(theme.gradientStops.count == 4)
            #expect(theme.gradientStops.first?.location == 0.0)
            #expect(theme.gradientStops.last?.location == 1.0)
            #expect(theme.baseEnvironmentFont != nil)
            #expect(theme.chartPrimaryColor != .green)
            #expect(theme.chartSecondaryColor != .orange)
            #expect(theme.chartTotalColor != .secondary)
        }
    }

    @Test("Bundled Manrope font resource exists and registers with CoreText")
    func bundledFontRegisters() {
        #expect(AmbientThemeFont.bundledFontURL != nil)
        #expect(AmbientThemeFont.registerIfNeeded())
    }

    @Test("Circular menu swatches render cleanly for all five themes")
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

    @Test("Localized theme titles resolve in English and Russian")
    func localizedTitles() {
        AmbientStrings.$localeOverride.withValue(Locale(identifier: "en")) {
            #expect(AmbientTheme.standard.title == "Standard")
            #expect(AmbientTheme.cobalt.title == "Cobalt")
            #expect(AmbientTheme.emerald.title == "Emerald")
            #expect(AmbientTheme.indigo.title == "Indigo")
            #expect(AmbientTheme.slate.title == "Slate")
        }
        AmbientStrings.$localeOverride.withValue(Locale(identifier: "ru")) {
            #expect(AmbientTheme.standard.title == "Стандартный")
            #expect(AmbientTheme.cobalt.title == "Кобальт")
            #expect(AmbientTheme.emerald.title == "Изумруд")
            #expect(AmbientTheme.indigo.title == "Индиго")
            #expect(AmbientTheme.slate.title == "Графит")
        }
    }
}

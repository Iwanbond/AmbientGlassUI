import Foundation
import Testing
@testable import AmbientGlassUI

@Suite("AmbientGlassTabBar")
struct AmbientGlassTabBarTests {
    @Test("Style exposes Clear and Dimmed variants and resolves surface fallbacks")
    func surfaceStyleResolution() {
        #expect(AmbientGlassTabBarStyle.allCases == [.clear, .dimmed])
        #expect(
            AmbientGlassTabBarSurfaceStyle.resolve(
                style: .clear,
                isAmbientTheme: true,
                isLiquidGlassEnabled: true,
                reduceTransparency: false
            ) == .clearGlass
        )
        #expect(
            AmbientGlassTabBarSurfaceStyle.resolve(
                style: .dimmed,
                isAmbientTheme: true,
                isLiquidGlassEnabled: true,
                reduceTransparency: false
            ) == .dimmedGlass
        )
        #expect(
            AmbientGlassTabBarSurfaceStyle.resolve(
                style: .clear,
                isAmbientTheme: true,
                isLiquidGlassEnabled: false,
                reduceTransparency: false
            ) == .flatSmokedFallback
        )
        #expect(
            AmbientGlassTabBarSurfaceStyle.resolve(
                style: .dimmed,
                isAmbientTheme: false,
                isLiquidGlassEnabled: false,
                reduceTransparency: false
            ) == .standardFallback
        )
        #expect(
            AmbientGlassTabBarSurfaceStyle.resolve(
                style: .dimmed,
                isAmbientTheme: true,
                isLiquidGlassEnabled: true,
                reduceTransparency: true
            ) == .reducedTransparencyFallback
        )
    }

    @Test("Tab item descriptor defaults active icon and weight cleanly")
    func tabItemDefaults() {
        let singleIcon = AmbientGlassTabItem(
            id: "network",
            accessibilityLabel: "Network",
            inactiveSystemImage: "network"
        )
        #expect(singleIcon.activeSystemImage == "network")
        #expect(singleIcon.activeWeight == .semibold)

        let dualIcon = AmbientGlassTabItem(
            id: "settings",
            accessibilityLabel: "Settings",
            inactiveSystemImage: "gear.circle",
            activeSystemImage: "gear.circle.fill",
            activeWeight: .bold
        )
        #expect(dualIcon.activeSystemImage == "gear.circle.fill")
        #expect(dualIcon.activeWeight == .bold)
    }

    @Test("Scroll collapse tracker collapses downward, expands upward, and guards bottom bounce")
    func scrollCollapseTracker() {
        var tracker = AmbientTabBarScrollCollapseTracker()
        let maxOffset = 400.0

        #expect(tracker.handleScroll(offsetY: 0, maxOffsetY: maxOffset, isUserScrolling: true) == false)
        #expect(tracker.handleScroll(offsetY: 16, maxOffsetY: maxOffset, isUserScrolling: true) == false)
        #expect(tracker.handleScroll(offsetY: 46, maxOffsetY: maxOffset, isUserScrolling: true) == true)
        #expect(tracker.handleScroll(offsetY: 20, maxOffsetY: maxOffset, isUserScrolling: false) == true)

        // Rubber-band bounce at bottom should not re-expand
        #expect(tracker.handleScroll(offsetY: 425, maxOffsetY: maxOffset, isUserScrolling: true) == true)
        #expect(tracker.handleScroll(offsetY: 400, maxOffsetY: maxOffset, isUserScrolling: true) == true)

        // Intentional upward scroll expands
        #expect(tracker.handleScroll(offsetY: 390, maxOffsetY: maxOffset, isUserScrolling: true) == true)
        #expect(tracker.handleScroll(offsetY: 370, maxOffsetY: maxOffset, isUserScrolling: true) == false)

        // Short screen never collapses
        #expect(tracker.handleScroll(offsetY: 0, maxOffsetY: 20, isUserScrolling: true) == false)
        #expect(tracker.handleScroll(offsetY: 40, maxOffsetY: 20, isUserScrolling: true) == false)

        // Explicit expand & context reset
        #expect(tracker.handleScroll(offsetY: 0, maxOffsetY: 300, isUserScrolling: true) == false)
        #expect(tracker.handleScroll(offsetY: 50, maxOffsetY: 300, isUserScrolling: true) == true)
        tracker.expand()
        #expect(tracker.isCollapsed == false)

        #expect(tracker.handleScroll(offsetY: 100, maxOffsetY: 300, isUserScrolling: true) == true)
        tracker.resetForContextChange()
        #expect(tracker.isCollapsed == false)
    }

    @Test("Pill scrub, FAB alignment, layout metrics, and lens physics math match expectations")
    func geometryAndPhysicsMath() {
        let rowWidth = 352.0
        #expect(AmbientTabBarPillScrubMath.slotWidth(rowWidth: rowWidth, tabCount: 4) == 88.0)
        #expect(AmbientTabBarPillScrubMath.slotCenterX(tabIndex: 0, rowWidth: rowWidth, tabCount: 4) == 44.0)
        #expect(AmbientTabBarPillScrubMath.slotCenterX(tabIndex: 3, rowWidth: rowWidth, tabCount: 4) == 308.0)
        #expect(AmbientTabBarPillScrubMath.tabIndex(forX: 132, rowWidth: rowWidth, tabCount: 4) == 1)

        let leftOvershoot = AmbientTabBarPillScrubMath.clampedPillCenterX(rawX: -100, rowWidth: rowWidth, tabCount: 4, maxOvershoot: 6)
        #expect(leftOvershoot < 44.0 && leftOvershoot > 38.0)

        let drop = AmbientTabBarFABAlignmentMath.collapsedDropOffset(
            tabBarTotalHeight: 83,
            platterBottomInset: 21,
            platterHeight: 62,
            fabHeight: 66,
            expandedBottomPadding: 14
        )
        #expect(drop == 78.0)

        #expect(AmbientTabBarLensPhysicsMath.deformation(forHorizontalVelocity: 0) == .identity)
        let fast = AmbientTabBarLensPhysicsMath.deformation(forHorizontalVelocity: 1200)
        #expect(fast.scaleX > 1.05 && fast.scaleX <= 1.14)
        #expect(fast.scaleY < 1.0 && fast.scaleY > 0.90)

        let metrics = AmbientTabBarLayoutMetrics.fallback
        #expect(metrics.height == 62)
        #expect(metrics.isApproximatelyEqual(to: metrics))
    }

    @Test("Expand accessibility string resolves in English and Russian")
    func expandLocalization() {
        AmbientStrings.$localeOverride.withValue(Locale(identifier: "en")) {
            #expect(AmbientStrings.localized("Expand tab bar") == "Expand tab bar")
        }
        AmbientStrings.$localeOverride.withValue(Locale(identifier: "ru")) {
            #expect(AmbientStrings.localized("Expand tab bar") == "Развернуть таббар")
        }
    }
}

import Testing
import Foundation
import SwiftUI
@testable import AmbientGlassUI

@Suite("AmbientChartPager")
struct AmbientChartPagerTests {
    private var utcCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        utcCalendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    @Test("Rebase converts active drag into continuous visual page index")
    func rebaseMath() {
        let r = AmbientChartPagerMath.rebase(page: 1, drag: -100, travel: 400)
        #expect(abs(r.page - 1.25) < 0.0001)
        #expect(r.drag == 0)
    }

    @Test("Rubber band resists smoothly and stays within asymptotic limit")
    func rubberBandResistance() {
        let small = AmbientChartPagerMath.rubber(20, limit: 72)
        let huge = AmbientChartPagerMath.rubber(5000, limit: 72)
        #expect(small > 0 && small < 20)
        #expect(huge > 60 && huge < 72)
        #expect(AmbientChartPagerMath.rubber(-100, limit: 72) < 0)
    }

    @Test("Resisted applies rubber band at outer edges and clamps inner travel")
    func resistedBounds() {
        let leadingEdge = AmbientChartPagerMath.resisted(120, origin: 0, pageCount: 3, travel: 400)
        #expect(leadingEdge > 0 && leadingEdge < 72)

        let trailingEdge = AmbientChartPagerMath.resisted(-120, origin: 2, pageCount: 3, travel: 400)
        #expect(trailingEdge < 0 && trailingEdge > -72)

        let clampedInner = AmbientChartPagerMath.resisted(-900, origin: 1, pageCount: 3, travel: 400)
        #expect(clampedInner == -400)
    }

    @Test("Target page advances on distance or velocity prediction and stays within bounds")
    func targetPageSelection() {
        #expect(AmbientChartPagerMath.targetPage(origin: 0, dx: -100, predicted: -120, width: 360, pageCount: 3) == 1)
        #expect(AmbientChartPagerMath.targetPage(origin: 1, dx: 20, predicted: 200, width: 360, pageCount: 3) == 0)
        #expect(AmbientChartPagerMath.targetPage(origin: 1, dx: -30, predicted: -40, width: 360, pageCount: 3) == 1)
        #expect(AmbientChartPagerMath.targetPage(origin: 2, dx: -200, predicted: -500, width: 360, pageCount: 3) == 2)
    }

    @Test("Cancelled drag snaps cleanly to nearest valid page")
    func cancelledDragRecovery() {
        #expect(AmbientChartPagerMath.cancelledTargetPage(page: 0, drag: -260, travel: 400, pageCount: 3) == 1)
        #expect(AmbientChartPagerMath.cancelledTargetPage(page: 0, drag: -100, travel: 400, pageCount: 3) == 0)
        #expect(AmbientChartPagerMath.cancelledTargetPage(page: 2, drag: -250, travel: 400, pageCount: 3) == 2)
    }

    @Test("Adaptive X-axis label striding anchors on the latest bucket")
    func adaptiveAxisStriding() {
        let months = (1...12).map { date(2026, $0, 1) }
        let narrowLabels = AmbientChartPagerMath.axisLabelDates(from: months, compact: true, plotWidth: 220)
        #expect(narrowLabels.count < months.count)
        #expect(narrowLabels.last == months.last)

        let wideLabels = AmbientChartPagerMath.axisLabelDates(from: months, compact: false, plotWidth: 700)
        #expect(wideLabels.count == months.count)
    }

    @Test("Scroll edge detection arbitrates inner chart pan vs outer card swipe")
    func scrollEdgeArbitration() {
        let first = date(2026, 1, 1)
        let last = date(2026, 1, 30)

        // Monthly (no visibleDays) -> always hands drag to card pager
        let monthly = AmbientChartScrollEdge.compute(first: first, last: last, current: last, visibleDays: nil, calendar: utcCalendar)
        #expect(!monthly.canOlder && !monthly.canNewer)

        // Short series (5 days inside 7-day window) -> hands drag to card pager
        let shortLast = date(2026, 1, 5)
        let shortEdge = AmbientChartScrollEdge.compute(first: first, last: shortLast, current: first, visibleDays: 7, calendar: utcCalendar)
        #expect(!shortEdge.canOlder && !shortEdge.canNewer)

        // At newest edge of 30-day series (7-day window starts Jan 24)
        let atNewest = AmbientChartScrollEdge.compute(first: first, last: last, current: date(2026, 1, 24), visibleDays: 7, calendar: utcCalendar)
        #expect(atNewest.canOlder)
        #expect(!atNewest.canNewer)

        // At oldest edge (Jan 1)
        let atOldest = AmbientChartScrollEdge.compute(first: first, last: last, current: first, visibleDays: 7, calendar: utcCalendar)
        #expect(!atOldest.canOlder)
        #expect(atOldest.canNewer)

        // In the middle (Jan 12)
        let middle = AmbientChartScrollEdge.compute(first: first, last: last, current: date(2026, 1, 12), visibleDays: 7, calendar: utcCalendar)
        #expect(middle.canOlder && middle.canNewer)
    }

    @Test("Height interpolator blends smoothly across differently sized cards")
    func heightInterpolation() {
        let heights: [Int: CGFloat] = [0: 260, 1: 320, 2: 280]
        #expect(AmbientChartHeightInterpolator.interpolatedHeight(visualIndex: 0.0, pageCount: 3, heights: heights) == 260)
        #expect(AmbientChartHeightInterpolator.interpolatedHeight(visualIndex: 0.5, pageCount: 3, heights: heights) == 290)
        #expect(AmbientChartHeightInterpolator.interpolatedHeight(visualIndex: 1.5, pageCount: 3, heights: heights) == 300)
        #expect(AmbientChartHeightInterpolator.interpolatedHeight(visualIndex: 5.0, pageCount: 3, heights: heights) == 280)
    }

    @Test("Chart domain covers full start and end bucket intervals")
    func chartDomainBounds() {
        let d1 = date(2026, 3, 1)
        let d2 = date(2026, 3, 7)
        let domain = AmbientChartDomain.xDomain(first: d1, last: d2, granularity: .day, calendar: utcCalendar)
        #expect(domain != nil)
        #expect(domain!.lowerBound == d1)
        #expect(domain!.upperBound == date(2026, 3, 8))
    }

    @Test("Liquid Glass pager pre-warms neighbor cards, clips only folded heights, and exposes scroll freeze environment")
    func liquidGlassPagerPerformanceContract() {
        // Offscreen visibility threshold
        #expect(!AmbientChartPagerVisibility.isOffscreen(index: 0, visualIndex: 0.0))
        #expect(!AmbientChartPagerVisibility.isOffscreen(index: 1, visualIndex: 0.25))
        #expect(AmbientChartPagerVisibility.isOffscreen(index: 2, visualIndex: 0.25))

        // Neighbor Liquid Glass stays warm across swipe and settle (no frame-1 .identity -> .clear spike)
        #expect(AmbientChartPagerVisibility.shouldEnableGlassChrome(index: 0, settledIndex: 0, targetIndex: 0))
        #expect(AmbientChartPagerVisibility.shouldEnableGlassChrome(index: 1, settledIndex: 0, targetIndex: 0))
        #expect(!AmbientChartPagerVisibility.shouldEnableGlassChrome(index: 2, settledIndex: 0, targetIndex: 0))
        #expect(!AmbientChartPagerVisibility.shouldEnableGlassChrome(index: 2, settledIndex: 0, targetIndex: 1))
        #expect(AmbientChartPagerVisibility.shouldEnableGlassChrome(index: 3, settledIndex: 0, targetIndex: 3))
        #expect(AmbientChartPagerVisibility.shouldEnableGlassChrome(index: 0, settledIndex: 1, targetIndex: 1))
        #expect(AmbientChartPagerVisibility.shouldEnableGlassChrome(index: 2, settledIndex: 1, targetIndex: 1))

        // Outer height folding clips strictly when folded shorter than fullHeight OR during spring settle
        #expect(AmbientChartHeightInterpolator.displayedCardHeight(fullHeight: 320, slotHeight: 260) == 260)
        #expect(AmbientChartHeightInterpolator.displayedCardHeight(fullHeight: 260, slotHeight: 320) == 260)
        #expect(!AmbientChartCardClipping.shouldClip(fullHeight: 320, displayedHeight: nil))
        #expect(!AmbientChartCardClipping.shouldClip(fullHeight: 320, displayedHeight: 320))
        #expect(!AmbientChartCardClipping.shouldClip(fullHeight: 320, displayedHeight: 319.7))
        #expect(AmbientChartCardClipping.shouldClip(fullHeight: 320, displayedHeight: 320, isSettling: true))
        #expect(AmbientChartCardClipping.shouldClip(fullHeight: nil, displayedHeight: 320, isSettling: true))
        #expect(AmbientChartCardClipping.shouldClip(fullHeight: 320, displayedHeight: 260))

        // Scroll freeze environment defaults to false and toggles cleanly
        var env = EnvironmentValues()
        #expect(!env.isAmbientChartLiveUpdatesFrozen)
        env.isAmbientChartLiveUpdatesFrozen = true
        #expect(env.isAmbientChartLiveUpdatesFrozen)

        // Viewport edge fade keeps leading Y-axis opaque, reserves a transparent gutter before
        // `plotStart` so scrolled bars never reappear as a duplicated bright sliver, and keeps
        // the trailing edge transparent when there is no trailing axis.
        let floored = AmbientChartViewportEdgeFadeMask.Insets(
            plotRect: CGRect(x: 54.7, y: 0, width: 280.4, height: 180),
            totalWidth: 340
        )
        #expect(floored?.leading == 54)
        #expect(floored?.trailing == 4)

        let stops = AmbientChartViewportEdgeFadeMask.gradientStops(
            totalWidth: 340,
            leadingInset: 40,
            trailingInset: 0,
            fadeWidth: 10,
            leadingClearGutter: 3
        )
        #expect(stops.count == 7)
        #expect(stops[0].color == .black)
        #expect(abs(stops[1].location - 37.0 / 340.0) < 0.0001)
        #expect(stops[1].color == .black)
        #expect(abs(stops[2].location - (37.0 / 340.0 + 0.0001)) < 0.0001)
        #expect(stops[2].color == .clear)
        #expect(stops[3].color == .clear)
        #expect(abs(stops[3].location - 40.0 / 340.0) < 0.0001)
        #expect(stops[4].color == .black)
        #expect(abs(stops[4].location - 50.0 / 340.0) < 0.0001)
        #expect(stops[5].color == .black)
        #expect(abs(stops[5].location - 330.0 / 340.0) < 0.0001)
        #expect(stops[6].color == .clear)

        let trailingStops = AmbientChartViewportEdgeFadeMask.gradientStops(
            totalWidth: 340,
            leadingInset: 40,
            trailingInset: 4,
            fadeWidth: 10,
            leadingClearGutter: 3,
            keepTrailingAxisOpaque: false
        )
        #expect(abs((trailingStops.last?.location ?? -1) - 1.0) < 0.0001)
        #expect(trailingStops.last?.color == .clear)
        #expect(abs(trailingStops[trailingStops.count - 2].location - 336.0 / 340.0) < 0.0001)
        #expect(trailingStops[trailingStops.count - 2].color == .clear)
    }

    @Test("Time axis filters trailing labels so digits never overflow chart bounds across sliding windows")
    func timeAxisPreventsTrailingOverflow() {
        let base = utcCalendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 9, minute: 30, second: 0))!
        #expect(AmbientChartTimeAxisConfig.xDomain(for: [base]) == nil)

        let config60 = AmbientChartTimeAxisConfig.configuration(for: 60)
        let ruLocale = Locale(identifier: "ru_RU")
        for plotWidth in [CGFloat(240), CGFloat(290), CGFloat(560)] {
            for dynamicType in [DynamicTypeSize.large, .xxxLarge, .accessibility2] {
                let labelWidth = config60.estimatedLabelWidth(locale: ruLocale, dynamicTypeSize: dynamicType)
                for offset in 0..<60 {
                    let start = base.addingTimeInterval(TimeInterval(offset))
                    let end = start.addingTimeInterval(60)
                    let domain = start ... end
                    let grid = config60.strideDates(in: domain, calendar: utcCalendar)
                    let labels = config60.labelDates(
                        in: domain,
                        plotWidth: plotWidth,
                        calendar: utcCalendar,
                        locale: ruLocale,
                        dynamicTypeSize: dynamicType
                    )
                    #expect(!grid.isEmpty)
                    for labelDate in labels {
                        #expect(grid.contains(labelDate))
                        let x = CGFloat(labelDate.timeIntervalSince(start) / 60.0) * plotWidth
                        #expect(x >= 0)
                        #expect(x + labelWidth <= plotWidth + 0.001)
                    }
                }
            }
        }

        let boundaryStart = base.addingTimeInterval(20)
        let boundaryEnd = base.addingTimeInterval(80)
        let boundaryLabels = config60.labelDates(
            in: boundaryStart ... boundaryEnd,
            plotWidth: 290,
            calendar: utcCalendar,
            locale: ruLocale,
            dynamicTypeSize: .large
        )
        #expect(boundaryLabels.contains(boundaryStart))
        #expect(!boundaryLabels.contains(boundaryEnd))
    }
}

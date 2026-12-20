import SwiftUI

// MARK: - Pager Physics & Axis Math

/// Pure, testable math for the multi-page chart card pager:
/// gesture rebasing, edge rubber-banding, velocity-aware target selection,
/// cancelled-drag recovery, and adaptive X-axis label striding.
public enum AmbientChartPagerMath {
    public static func rebase(page: CGFloat, drag: CGFloat, travel: CGFloat) -> (page: CGFloat, drag: CGFloat) {
        let safeTravel = max(travel, 1)
        let visual = page - drag / safeTravel
        return (visual, 0)
    }

    public static func rubber(_ dx: CGFloat, limit: CGFloat = 72) -> CGFloat {
        let sign: CGFloat = dx < 0 ? -1 : 1
        let mag = abs(dx)
        return sign * (1 - 1 / (mag / limit + 1)) * limit
    }

    public static func resisted(_ dx: CGFloat, origin: Int, pageCount: Int, travel: CGFloat) -> CGFloat {
        let last = max(0, pageCount - 1)
        if origin == 0 && dx > 0 { return rubber(dx) }
        if origin == last && dx < 0 { return rubber(dx) }
        guard travel > 0 else { return dx }
        return min(max(dx, -travel), travel)
    }

    public static func targetPage(
        origin: Int,
        dx: CGFloat,
        predicted: CGFloat,
        width: CGFloat,
        pageCount: Int
    ) -> Int {
        let last = max(0, pageCount - 1)
        let safeWidth = max(width, 1)
        var next = min(last, max(0, origin))
        if dx < -safeWidth * 0.22 || predicted < -safeWidth * 0.5 {
            next = min(last, origin + 1)
        } else if dx > safeWidth * 0.22 || predicted > safeWidth * 0.5 {
            next = max(0, origin - 1)
        }
        return next
    }

    public static func settleTarget(page: CGFloat, next: Int, travel: CGFloat) -> CGFloat {
        (page - CGFloat(next)) * max(travel, 1)
    }

    public static func initialVelocity(velocity: CGFloat, delta: CGFloat) -> Double {
        guard abs(delta) > 1 else { return 0 }
        return min(6, max(0, Double(velocity / delta)))
    }

    public static func cancelledTargetPage(
        page: CGFloat,
        drag: CGFloat,
        travel: CGFloat,
        pageCount: Int
    ) -> Int {
        let last = max(0, pageCount - 1)
        let visual = rebase(page: page, drag: drag, travel: travel).page
        return min(last, max(0, Int(visual.rounded())))
    }

    /// Adaptive X-axis label stride for non-scrolling charts so adjacent date labels
    /// never collide on narrow screens while showing every label on wide layouts.
    public static func axisLabelStride(
        bucketCount: Int,
        compact: Bool,
        plotWidth: CGFloat? = nil,
        minLabelWidth: CGFloat = 50
    ) -> Int {
        guard bucketCount > 1 else { return 1 }
        if let plotWidth, plotWidth > 0 {
            let safeLabelWidth = max(24, minLabelWidth)
            let maxLabels = max(4, Int(plotWidth / safeLabelWidth))
            guard bucketCount > maxLabels else { return 1 }
            return max(2, Int(ceil(Double(bucketCount) / Double(maxLabels))))
        }
        if compact {
            if bucketCount <= 6 { return 1 }
            return bucketCount > 10 ? 3 : 2
        }
        return bucketCount > 12 ? 2 : 1
    }

    /// Strided axis dates anchored on the latest bucket so the most recent period is always labeled.
    public static func axisLabelDates(
        from dates: [Date],
        compact: Bool,
        plotWidth: CGFloat? = nil,
        minLabelWidth: CGFloat = 50
    ) -> [Date] {
        let stride = axisLabelStride(
            bucketCount: dates.count,
            compact: compact,
            plotWidth: plotWidth,
            minLabelWidth: minLabelWidth
        )
        guard stride > 1, !dates.isEmpty else { return dates }
        let lastIndex = dates.count - 1
        return dates.enumerated().compactMap { idx, date in
            (lastIndex - idx) % stride == 0 ? date : nil
        }
    }
}

// MARK: - Height Interpolation

/// Smoothly interpolates container height between adjacent pager cards during a live swipe.
public enum AmbientChartHeightInterpolator {
    public static func visualIndex(visualPage: CGFloat, drag: CGFloat, travel: CGFloat, count: Int) -> CGFloat {
        let safeTravel = max(travel, 1)
        let visual = visualPage - drag / safeTravel
        let last = CGFloat(max(0, count - 1))
        return min(max(0, visual), last)
    }

    public static func interpolatedHeight(
        visualIndex: CGFloat,
        pageCount: Int,
        heights: [Int: CGFloat]
    ) -> CGFloat? {
        guard pageCount > 0 else { return nil }
        let clamped = min(max(0, visualIndex), CGFloat(pageCount - 1))
        let lower = Int(clamped.rounded(.down))
        let upper = min(pageCount - 1, lower + 1)
        guard let start = heights[lower] else { return heights[upper] }
        let end = heights[upper] ?? start
        let fraction = clamped - CGFloat(lower)
        return start + (end - start) * fraction
    }

    /// Computes the outer revealed height for a pager card during a cross-height swipe.
    /// Applied strictly outside `.ambientGlassCard(...)` so the glass card itself keeps constant `CGSize`.
    public static func displayedCardHeight(fullHeight: CGFloat?, slotHeight: CGFloat?) -> CGFloat? {
        guard let fullHeight else { return slotHeight }
        guard let slotHeight else { return fullHeight }
        return min(fullHeight, slotHeight)
    }
}

/// Pure visibility and Liquid Glass warm-up policy for horizontal chart card pagers.
public enum AmbientChartPagerVisibility {
    /// Cards strictly beyond 1.05 pages from `visualIndex` are visually hidden.
    public static func isOffscreen(index: Int, visualIndex: CGFloat) -> Bool {
        abs(CGFloat(index) - visualIndex) >= 1.05
    }

    /// Keeps `.glassEffect(.clear)` warm on the settled card, its immediate left/right neighbors,
    /// and any explicit picker jump target so frame 1 of a swipe never triggers an
    /// `.identity` -> `.clear` Metal lens allocation spike.
    public static func shouldEnableGlassChrome(index: Int, settledIndex: Int, targetIndex: Int) -> Bool {
        abs(index - settledIndex) <= 1 || index == targetIndex
    }
}

/// Pure outer-clipping policy for cross-height pager cards: clips strictly while a taller card
/// is folded shorter than its natural full height during a swipe, leaving resting cards unclipped.
public enum AmbientChartCardClipping {
    public static func shouldClip(fullHeight: CGFloat?, displayedHeight: CGFloat?) -> Bool {
        guard let fullHeight, let displayedHeight else { return false }
        return displayedHeight < fullHeight - 0.5
    }
}

// MARK: - Scroll Edge & Domain Math

/// Reports whether a horizontally scrollable chart window can still pan toward older or newer dates.
public struct AmbientChartScrollEdge: Equatable, Sendable {
    public var canOlder: Bool
    public var canNewer: Bool

    public init(canOlder: Bool = false, canNewer: Bool = false) {
        self.canOlder = canOlder
        self.canNewer = canNewer
    }

    /// Computes whether the visible day window can still scroll toward older or newer dates.
    /// Short series (`totalDays <= visibleDays`) and non-scrolling charts (`visibleDays == nil`)
    /// return `(canOlder: false, canNewer: false)` so horizontal drags immediately turn the pager.
    public static func compute(
        first: Date?,
        last: Date?,
        current: Date,
        visibleDays: Int?,
        calendar: Calendar = .current
    ) -> AmbientChartScrollEdge {
        guard let days = visibleDays, days > 0, let first, let last else {
            return AmbientChartScrollEdge()
        }
        let newest = max(first, calendar.date(byAdding: .day, value: 1 - days, to: last) ?? last)
        guard newest > first else {
            return AmbientChartScrollEdge(canOlder: false, canNewer: false)
        }
        let slack: TimeInterval = 12 * 60 * 60
        return AmbientChartScrollEdge(
            canOlder: current.timeIntervalSince(first) > slack,
            canNewer: newest.timeIntervalSince(current) > slack
        )
    }
}

/// Computes an explicit `.chartXScale` closed domain covering the full first and last buckets.
public enum AmbientChartDomain {
    public static func xDomain(
        first: Date?,
        last: Date?,
        granularity: Calendar.Component,
        calendar: Calendar = .current
    ) -> ClosedRange<Date>? {
        guard let first, let last else { return nil }
        let lo = calendar.dateInterval(of: granularity, for: first)?.start ?? first
        let hiInterval = calendar.dateInterval(of: granularity, for: last)
        let hi = hiInterval?.end ?? last
        return lo <= hi ? lo ... hi : nil
    }
}

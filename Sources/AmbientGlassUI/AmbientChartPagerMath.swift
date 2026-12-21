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
/// is folded shorter than its natural full height during a drag OR while a spring settle animation
/// is in flight (preventing the expanding card from unclipping on frame 1 and overlapping sibling cards),
/// leaving resting cards unclipped so their native Liquid Glass rim renders untouched.
public enum AmbientChartCardClipping {
    public static func shouldClip(
        fullHeight: CGFloat?,
        displayedHeight: CGFloat?,
        isSettling: Bool = false
    ) -> Bool {
        if isSettling { return true }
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

/// Overflow-safe time-axis stride and label-filtering configuration for live sliding Swift Charts.
/// Keeps leading-anchored `AxisValueLabel`s strictly inside `[0, plotWidth]` while preserving
/// grid lines on every wall-clock stride tick.
public struct AmbientChartTimeAxisConfig: Equatable, Sendable {
    public let component: Calendar.Component
    public let count: Int
    public let showsSeconds: Bool

    public init(component: Calendar.Component, count: Int, showsSeconds: Bool) {
        self.component = component
        self.count = count
        self.showsSeconds = showsSeconds
    }

    public var stepSeconds: TimeInterval {
        switch component {
        case .second: return TimeInterval(count)
        case .minute: return TimeInterval(count * 60)
        case .hour: return TimeInterval(count * 3600)
        case .day: return TimeInterval(count * 86400)
        default: return TimeInterval(count)
        }
    }

    public var axisDateFormat: Date.FormatStyle {
        showsSeconds ? .dateTime.hour().minute().second() : .dateTime.hour().minute()
    }

    public static func configuration(for span: TimeInterval) -> AmbientChartTimeAxisConfig {
        let s = max(0, span)
        if s < 180 {
            if s <= 60 { return .init(component: .second, count: 10, showsSeconds: true) }
            if s <= 90 { return .init(component: .second, count: 15, showsSeconds: true) }
            return .init(component: .second, count: 30, showsSeconds: true)
        } else if s <= 15 * 60 {
            return .init(component: .minute, count: s <= 10 * 60 ? 2 : 3, showsSeconds: false)
        } else if s < 3600 {
            return .init(component: .minute, count: s <= 30 * 60 ? 5 : 10, showsSeconds: false)
        } else {
            if s <= 90 * 60 { return .init(component: .minute, count: 15, showsSeconds: false) }
            if s <= 3 * 3600 { return .init(component: .minute, count: 30, showsSeconds: false) }
            if s <= 6 * 3600 { return .init(component: .hour, count: 1, showsSeconds: false) }
            if s <= 12 * 3600 { return .init(component: .hour, count: 2, showsSeconds: false) }
            return .init(component: .hour, count: 4, showsSeconds: false)
        }
    }

    public static func xDomain(for timestamps: [Date]) -> ClosedRange<Date>? {
        guard timestamps.count >= 2,
              let earliest = timestamps.min(),
              let latest = timestamps.max(),
              latest > earliest else {
            return nil
        }
        return earliest ... latest
    }

    public func formatLabel(_ date: Date, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        var style = axisDateFormat
        style.locale = locale
        style.timeZone = timeZone
        return date.formatted(style)
    }

    public func strideDates(in range: ClosedRange<Date>, calendar: Calendar = .current) -> [Date] {
        guard count > 0, range.upperBound > range.lowerBound else { return [] }
        let anchorComponent: Calendar.Component = switch component {
        case .second: .minute
        case .minute: .hour
        case .hour: .day
        default: .day
        }
        var current = calendar.dateInterval(of: anchorComponent, for: range.lowerBound)?.start
            ?? calendar.startOfDay(for: range.lowerBound)
        var guardSteps = 0
        while current < range.lowerBound, guardSteps < 256 {
            guard let next = calendar.date(byAdding: component, value: count, to: current), next > current else {
                return []
            }
            current = next
            guardSteps += 1
        }
        var dates: [Date] = []
        let maxTicks = 64
        while current <= range.upperBound, dates.count < maxTicks {
            dates.append(current)
            guard let next = calendar.date(byAdding: component, value: count, to: current), next > current else {
                break
            }
            current = next
        }
        return dates
    }

    public func estimatedLabelWidth(
        locale: Locale = .current,
        dynamicTypeSize: DynamicTypeSize = .large
    ) -> CGFloat {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let sample = cal.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 23, minute: 59, second: 59))
            ?? Date(timeIntervalSinceReferenceDate: 0)
        let sampleText = formatLabel(sample, locale: locale, timeZone: cal.timeZone)
        let charCount = max(showsSeconds ? 8 : 5, sampleText.count)
        let scale: CGFloat = switch dynamicTypeSize {
        case .xSmall, .small, .medium, .large: 1.0
        case .xLarge: 1.12
        case .xxLarge: 1.24
        case .xxxLarge: 1.38
        case .accessibility1: 1.85
        case .accessibility2: 2.25
        case .accessibility3: 2.70
        case .accessibility4: 3.15
        case .accessibility5: 3.65
        @unknown default: 1.4
        }
        return (CGFloat(charCount) * 7.0 + 8.0) * scale
    }

    public func labelDates(
        in range: ClosedRange<Date>,
        plotWidth: CGFloat?,
        calendar: Calendar = .current,
        locale: Locale = .current,
        dynamicTypeSize: DynamicTypeSize = .large
    ) -> [Date] {
        let span = range.upperBound.timeIntervalSince(range.lowerBound)
        guard span > 0 else { return [] }
        let effectiveWidth = max(120, plotWidth ?? 240)
        let labelWidth = estimatedLabelWidth(locale: locale, dynamicTypeSize: dynamicTypeSize)
        let maxFraction = max(0, 1.0 - Double(labelWidth / effectiveWidth))
        guard maxFraction > 0 else { return [] }
        return strideDates(in: range, calendar: calendar).filter { date in
            let fraction = date.timeIntervalSince(range.lowerBound) / span
            return fraction >= 0 && fraction <= maxFraction
        }
    }
}

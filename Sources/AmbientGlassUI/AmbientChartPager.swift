import SwiftUI
import Charts
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// MARK: - Generic Chart Pager Data Models

public struct AmbientChartSeriesStyle: Equatable, Sendable {
    public let label: String
    public let color: Color

    public init(label: String, color: Color) {
        self.label = label
        self.color = color
    }
}

public struct AmbientChartBarEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let date: Date
    public let series: String
    public let value: Double

    public init(id: String, date: Date, series: String, value: Double) {
        self.id = id
        self.date = date
        self.series = series
        self.value = value
    }
}

public struct AmbientChartSummaryMetric: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let value: String
    public let secondaryValue: String?
    public let color: Color

    public init(
        id: String,
        title: String,
        value: String,
        secondaryValue: String? = nil,
        color: Color
    ) {
        self.id = id
        self.title = title
        self.value = value
        self.secondaryValue = secondaryValue
        self.color = color
    }
}

public struct AmbientChartBadgeComponent: Equatable, Sendable {
    public let text: String
    public let color: Color

    public init(text: String, color: Color) {
        self.text = text
        self.color = color
    }
}

public struct AmbientChartSelectionBadge: Equatable, Sendable {
    public let date: Date
    public let totalText: String
    public let peakY: Double
    public let breakdown: [AmbientChartBadgeComponent]

    public init(
        date: Date,
        totalText: String,
        peakY: Double,
        breakdown: [AmbientChartBadgeComponent] = []
    ) {
        self.date = date
        self.totalText = totalText
        self.peakY = peakY
        self.breakdown = breakdown
    }
}

public struct AmbientChartBucket: Equatable, Sendable {
    public let date: Date
    public let badge: AmbientChartSelectionBadge
    public let selectionSummary: [AmbientChartSummaryMetric]

    public init(
        date: Date,
        badge: AmbientChartSelectionBadge,
        selectionSummary: [AmbientChartSummaryMetric]
    ) {
        self.date = date
        self.badge = badge
        self.selectionSummary = selectionSummary
    }
}

public struct AmbientChartPage: Identifiable, Equatable, Sendable {
    public let id: Int
    public let segmentTitle: String
    public let cardTitle: String
    public let trailingSubtitle: String?
    /// Number of visible days in a horizontally scrollable day chart, or `nil` for non-scrolling charts (e.g. months).
    public let visibleDays: Int?
    public let granularity: Calendar.Component
    public let rows: [AmbientChartBarEntry]
    public let buckets: [AmbientChartBucket]
    public let seriesStyles: [AmbientChartSeriesStyle]
    public let periodSummary: [AmbientChartSummaryMetric]
    public let footnote: String?

    public init(
        id: Int,
        segmentTitle: String,
        cardTitle: String,
        trailingSubtitle: String? = nil,
        visibleDays: Int? = nil,
        granularity: Calendar.Component = .day,
        rows: [AmbientChartBarEntry],
        buckets: [AmbientChartBucket],
        seriesStyles: [AmbientChartSeriesStyle],
        periodSummary: [AmbientChartSummaryMetric],
        footnote: String? = nil
    ) {
        self.id = id
        self.segmentTitle = segmentTitle
        self.cardTitle = cardTitle
        self.trailingSubtitle = trailingSubtitle
        self.visibleDays = visibleDays
        self.granularity = granularity
        self.rows = rows
        self.buckets = buckets
        self.seriesStyles = seriesStyles
        self.periodSummary = periodSummary
        self.footnote = footnote
    }
}

// MARK: - Screen-Edge Slide & Gesture Coordination Helpers

private enum AmbientChartSlideMetrics {
    static let gap: CGFloat = 20
    static let space = "ambientChartPagerSpace"
}

/// Clips horizontally to the full screen edges (`bleed` outside the card's horizontal padding)
/// without clipping vertical card shadows, badges, or rounded corners.
public struct AmbientScreenEdgeSlide: ViewModifier {
    public var pageWidth: CGFloat
    public var bleed: CGFloat
    public var offset: CGFloat

    public init(pageWidth: CGFloat, bleed: CGFloat, offset: CGFloat) {
        self.pageWidth = pageWidth
        self.bleed = bleed
        self.offset = offset
    }

    public func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .frame(width: pageWidth, alignment: .topLeading)
            .padding(.horizontal, bleed)
            .clipShape(AmbientHorizontalClipShape())
            .padding(.horizontal, -bleed)
    }
}

public struct AmbientHorizontalClipShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        var path = Path()
        let verticalBleed: CGFloat = 2000
        path.addRect(CGRect(
            x: rect.minX,
            y: rect.minY - verticalBleed,
            width: rect.width,
            height: rect.height + verticalBleed * 2
        ))
        return path
    }
}

@MainActor
private final class AmbientChartBarHold {
    private var pages: Set<Int> = []

    func set(_ index: Int, held: Bool) {
        if held { pages.insert(index) } else { pages.remove(index) }
    }

    func contains(_ index: Int) -> Bool { pages.contains(index) }
}

private struct AmbientChartScrollEdgeKey: PreferenceKey {
    static let defaultValue: [Int: AmbientChartScrollEdge] = [:]
    static func reduce(value: inout [Int: AmbientChartScrollEdge], nextValue: () -> [Int: AmbientChartScrollEdge]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

private struct AmbientChartTopKey: PreferenceKey {
    static let defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

private struct AmbientChartHeightKey: PreferenceKey {
    static let defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

// MARK: - AmbientChartPager

/// Responsive multi-page bar chart pager with:
/// - Inner horizontal scrolling for day windows (`chartScrollableAxes`)
/// - Outer Photos-style screen-edge card swiping with rubber-band resistance & spring physics
/// - Automatic gesture conflict arbitration (inner chart scroll vs bar scrubbing vs card paging)
/// - Dynamic container width measurement and smooth cross-page height interpolation
/// - Adaptive X-axis label striding for compact vs wide screens
public struct AmbientChartPager<TrailingControl: View>: View {
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif
    private let pages: [AmbientChartPage]
    private let chartHeight: CGFloat
    private let horizontalBleed: CGFloat?
    private let formatYAxis: (Double) -> String
    private let onRefresh: (() -> Void)?
    private let isRefreshing: Bool
    private let trailingControl: () -> TrailingControl

    @State private var pickerPage = 0
    @State private var page: CGFloat = 0
    @State private var drag: CGFloat = 0
    @State private var pageWidth: CGFloat = 0
    @State private var dragDecided = false
    @State private var dragPages = false
    @State private var dragScrubbing = false
    @State private var dragOrigin = 0
    @State private var settleID = 0
    @State private var scrollEdges: [Int: AmbientChartScrollEdge] = [:]
    @State private var chartTops: [Int: CGFloat] = [:]
    @State private var cardHeights: [Int: CGFloat] = [:]
    @State private var barHold = AmbientChartBarHold()
    @GestureState private var isDragging = false

    public init(
        pages: [AmbientChartPage],
        chartHeight: CGFloat = 180,
        horizontalBleed: CGFloat? = nil,
        isRefreshing: Bool = false,
        onRefresh: (() -> Void)? = nil,
        formatYAxis: @escaping (Double) -> String = { value in
            value >= 1000 ? String(format: "%.1fk", value / 1000) : String(format: "%.0f", value)
        },
        @ViewBuilder trailingControl: @escaping () -> TrailingControl
    ) {
        self.pages = pages
        self.chartHeight = chartHeight
        self.horizontalBleed = horizontalBleed
        self.isRefreshing = isRefreshing
        self.onRefresh = onRefresh
        self.formatYAxis = formatYAxis
        self.trailingControl = trailingControl
    }

    private var isCompact: Bool {
        #if os(iOS)
        sizeClass == .compact
        #else
        false
        #endif
    }

    private var resolvedBleed: CGFloat {
        horizontalBleed ?? (isCompact ? 16 : 20)
    }

    private var estimatedPlotWidth: CGFloat? {
        guard pageWidth > 0 else { return nil }
        return max(120, pageWidth - 72)
    }

    private var rangeBinding: Binding<Int> {
        Binding(
            get: { min(max(0, pickerPage), max(0, pages.count - 1)) },
            set: { next in
                guard next != pickerPage, pages.indices.contains(next) else { return }
                rebaseToRest()
                settle(to: next, velocity: 0)
            }
        )
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if pages.count > 1 || TrailingControl.self != EmptyView.self {
                HStack(spacing: 8) {
                    if pages.count > 1 {
                        Picker("", selection: rangeBinding) {
                            ForEach(Array(pages.enumerated()), id: \.offset) { idx, item in
                                Text(item.segmentTitle).tag(idx)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(maxWidth: 300)
                    }
                    if TrailingControl.self != EmptyView.self {
                        Spacer(minLength: 4)
                        trailingControl()
                    }
                }
            }

            if !pages.isEmpty {
                cardPager
            }
        }
        .onChange(of: isDragging) { wasDragging, nowDragging in
            if wasDragging && !nowDragging && dragDecided {
                handleCancelledDrag()
            }
        }
    }

    private var cardPager: some View {
        let travel = max(pageWidth + AmbientChartSlideMetrics.gap, 1)
        let visualIdx = AmbientChartHeightInterpolator.visualIndex(
            visualPage: page,
            drag: drag,
            travel: travel,
            count: pages.count
        )
        let resolvedHeight = AmbientChartHeightInterpolator.interpolatedHeight(
            visualIndex: visualIdx,
            pageCount: pages.count,
            heights: cardHeights
        )
        let safeIdx = min(max(0, pickerPage), pages.count - 1)

        return AmbientChartPeriodCard(
            pageIndex: safeIdx,
            data: pages[safeIdx],
            scrolls: false,
            showsGlassChrome: false,
            compact: isCompact,
            plotWidth: estimatedPlotWidth,
            chartHeight: chartHeight,
            hold: barHold,
            isRefreshing: isRefreshing,
            onRefresh: onRefresh,
            formatYAxis: formatYAxis
        )
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .frame(height: resolvedHeight, alignment: .top)
        .overlay(alignment: .topLeading) {
            if pageWidth > 1 {
                // Do NOT wrap this HStack in `AmbientGlassContainer` (`GlassEffectContainer`):
                // `GlassEffectContainer` alters child sizing/alignment and composites sibling
                // Liquid Glass plates across `AmbientScreenEdgeSlide`'s offset and clip bounds.
                HStack(alignment: .top, spacing: AmbientChartSlideMetrics.gap) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { index, item in
                        let isOffscreen = drag == 0 && abs(CGFloat(index) - page) >= 0.99
                        AmbientChartPeriodCard(
                            pageIndex: index,
                            data: item,
                            scrolls: true,
                            showsGlassChrome: !isOffscreen,
                            compact: isCompact,
                            plotWidth: estimatedPlotWidth,
                            chartHeight: chartHeight,
                            hold: barHold,
                            isRefreshing: isRefreshing,
                            onRefresh: onRefresh,
                            formatYAxis: formatYAxis
                        )
                        .opacity(isOffscreen ? 0 : 1)
                        .frame(width: pageWidth, alignment: .topLeading)
                        .background {
                            GeometryReader { geo in
                                Color.clear.preference(
                                    key: AmbientChartHeightKey.self,
                                    value: [index: geo.size.height.rounded()]
                                )
                            }
                        }
                        .geometryGroup()
                    }
                }
                .modifier(AmbientScreenEdgeSlide(
                    pageWidth: pageWidth,
                    bleed: resolvedBleed,
                    offset: -page * travel + drag
                ))
            }
        }
        .contentShape(Rectangle())
        .coordinateSpace(name: AmbientChartSlideMetrics.space)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pageWidth = $0 }
        .onPreferenceChange(AmbientChartScrollEdgeKey.self) { scrollEdges = $0 }
        .onPreferenceChange(AmbientChartTopKey.self) { chartTops = $0 }
        .onPreferenceChange(AmbientChartHeightKey.self) { cardHeights = $0 }
        .simultaneousGesture(cardSwipe)
    }

    private var cardSwipe: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .updating($isDragging) { _, state, _ in
                state = true
            }
            .onChanged { value in
                guard pages.count > 1 else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                if !dragDecided {
                    guard hypot(dx, dy) > 8 else { return }
                    dragDecided = true
                    settleID += 1
                    rebaseToRest()
                    dragOrigin = min(pages.count - 1, max(0, Int(page.rounded())))
                    let horizontal = abs(dx) > abs(dy)
                    let onChart = value.startLocation.y >= (chartTops[dragOrigin] ?? .greatestFiniteMagnitude) - 4
                    let chartTakesIt = onChart && chartScrolls(along: dx)
                    dragPages = horizontal && !chartTakesIt
                }
                if barHold.contains(dragOrigin) {
                    dragScrubbing = true
                }
                if dragScrubbing {
                    dragPages = false
                    guard drag != 0 else { return }
                    var quiet = Transaction()
                    quiet.disablesAnimations = true
                    withTransaction(quiet) { drag = 0 }
                    return
                }
                guard dragPages else { return }
                var quiet = Transaction()
                quiet.disablesAnimations = true
                withTransaction(quiet) {
                    drag = AmbientChartPagerMath.resisted(
                        dx,
                        origin: dragOrigin,
                        pageCount: pages.count,
                        travel: pageWidth + AmbientChartSlideMetrics.gap
                    )
                }
            }
            .onEnded { value in
                let paging = dragPages && !dragScrubbing
                let origin = dragOrigin
                dragDecided = false
                dragPages = false
                dragScrubbing = false
                DispatchQueue.main.async {
                    barHold.set(origin, held: false)
                }
                guard paging else {
                    if drag != 0 { settle(to: origin, velocity: value.velocity.width) }
                    return
                }
                let next = AmbientChartPagerMath.targetPage(
                    origin: origin,
                    dx: value.translation.width,
                    predicted: value.predictedEndTranslation.width,
                    width: pageWidth,
                    pageCount: pages.count
                )
                settle(to: next, velocity: value.velocity.width)
            }
    }

    private func handleCancelledDrag() {
        let origin = dragOrigin
        dragDecided = false
        dragPages = false
        dragScrubbing = false
        DispatchQueue.main.async {
            barHold.set(origin, held: false)
        }
        let target = AmbientChartPagerMath.cancelledTargetPage(
            page: page,
            drag: drag,
            travel: pageWidth + AmbientChartSlideMetrics.gap,
            pageCount: pages.count
        )
        settle(to: target, velocity: 0)
    }

    private func rebaseToRest() {
        let travel = max(pageWidth + AmbientChartSlideMetrics.gap, 1)
        let rebased = AmbientChartPagerMath.rebase(page: page, drag: drag, travel: travel)
        guard drag != 0 || rebased.page != page else { return }
        var quiet = Transaction()
        quiet.disablesAnimations = true
        withTransaction(quiet) {
            page = rebased.page
            drag = rebased.drag
        }
    }

    private func settle(to next: Int, velocity: CGFloat) {
        let clamped = min(max(0, next), max(0, pages.count - 1))
        let travel = max(pageWidth + AmbientChartSlideMetrics.gap, 1)
        let target = AmbientChartPagerMath.settleTarget(page: page, next: clamped, travel: travel)
        pickerPage = clamped
        settleID += 1
        let token = settleID
        let initial = AmbientChartPagerMath.initialVelocity(velocity: velocity, delta: target - drag)
        withAnimation(.interpolatingSpring(duration: 0.38, bounce: 0, initialVelocity: initial)) {
            drag = target
        } completion: {
            guard token == settleID else { return }
            var quiet = Transaction()
            quiet.disablesAnimations = true
            withTransaction(quiet) {
                page = CGFloat(clamped)
                drag = 0
            }
        }
    }

    private func chartScrolls(along dx: CGFloat) -> Bool {
        let edge = scrollEdges[dragOrigin] ?? AmbientChartScrollEdge()
        if dx < 0 { return edge.canNewer }
        if dx > 0 { return edge.canOlder }
        return false
    }
}

public extension AmbientChartPager where TrailingControl == EmptyView {
    init(
        pages: [AmbientChartPage],
        chartHeight: CGFloat = 180,
        horizontalBleed: CGFloat? = nil,
        isRefreshing: Bool = false,
        onRefresh: (() -> Void)? = nil,
        formatYAxis: @escaping (Double) -> String = { value in
            value >= 1000 ? String(format: "%.1fk", value / 1000) : String(format: "%.0f", value)
        }
    ) {
        self.init(
            pages: pages,
            chartHeight: chartHeight,
            horizontalBleed: horizontalBleed,
            isRefreshing: isRefreshing,
            onRefresh: onRefresh,
            formatYAxis: formatYAxis,
            trailingControl: { EmptyView() }
        )
    }
}

// MARK: - Single Period Card

private struct AmbientChartPeriodCard: View {
    @Environment(\.ambientTheme) private var theme
    let pageIndex: Int
    let data: AmbientChartPage
    let scrolls: Bool
    var showsGlassChrome: Bool = true
    let compact: Bool
    let plotWidth: CGFloat?
    let chartHeight: CGFloat
    let hold: AmbientChartBarHold
    let isRefreshing: Bool
    let onRefresh: (() -> Void)?
    let formatYAxis: (Double) -> String

    @State private var selectedDate: Date?
    @State private var scrollDate: Date = .now

    private var selectionBinding: Binding<Date?> {
        Binding(
            get: { selectedDate },
            set: { newValue in
                selectedDate = newValue
                hold.set(pageIndex, held: newValue != nil)
            }
        )
    }

    private var activeBucket: AmbientChartBucket? {
        guard let selectedDate else { return nil }
        return data.buckets.first {
            Calendar.current.isDate($0.date, equalTo: selectedDate, toGranularity: data.granularity)
        }
    }

    var body: some View {
        let summary = activeBucket?.selectionSummary ?? data.periodSummary
        let firstDate = data.buckets.first?.date
        let lastDate = data.buckets.last?.date
        let scrollEdge = AmbientChartScrollEdge.compute(
            first: firstDate,
            last: lastDate,
            current: scrollDate,
            visibleDays: data.visibleDays
        )
        let xDomain = AmbientChartDomain.xDomain(
            first: firstDate,
            last: lastDate,
            granularity: data.granularity
        )

        VStack(alignment: .leading, spacing: 10) {
            header
            if !summary.isEmpty {
                summaryRow(summary)
            }
            chartView(xDomain: xDomain)
            if let footnote = data.footnote, !footnote.isEmpty {
                Text(footnote)
                    .font(theme.font(.caption))
                    .foregroundStyle(theme.secondaryTextColor)
            }
        }
        #if os(iOS)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        #else
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        #endif
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(AmbientPagerCardGlassChrome(isSizingProxy: !scrolls, isEnabled: showsGlassChrome))
        .preference(key: AmbientChartScrollEdgeKey.self, value: scrolls ? [pageIndex: scrollEdge] : [:])
        .onAppear { syncScrollPosition() }
        .onChange(of: data.buckets.last?.date) { _, _ in syncScrollPosition() }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(data.cardTitle.uppercased())
                #if os(iOS)
                .font(theme.font(.footnote, weight: .semibold))
                #else
                .font(theme.font(.caption, weight: .semibold))
                #endif
                .tracking(0.5)
                .foregroundStyle(theme.secondaryTextColor)
            Spacer(minLength: 8)
            if let subtitle = data.trailingSubtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(theme.numericFont(.caption))
                    .foregroundStyle(theme.tertiaryTextColor)
                    .lineLimit(1)
            }
            if let onRefresh {
                Button(action: onRefresh) {
                    if isRefreshing {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.subheadline.weight(.medium))
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(theme.accentTint ?? Color.accentColor)
                .disabled(isRefreshing)
            }
        }
    }

    private func summaryRow(_ columns: [AmbientChartSummaryMetric]) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(columns) { col in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Circle().fill(col.color).frame(width: 8, height: 8)
                        Text(col.title)
                            .font(theme.font(.callout))
                            .foregroundStyle(theme.primaryTextColor)
                            .lineLimit(1)
                    }
                    Text(col.value)
                        .font(theme.numericFont(.callout, weight: .medium))
                        .foregroundStyle(theme.primaryTextColor)
                        .contentTransition(.numericText())
                    if let secondary = col.secondaryValue, !secondary.isEmpty {
                        Text(secondary)
                            .font(theme.numericFont(.caption))
                            .foregroundStyle(theme.secondaryTextColor)
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private func chartView(xDomain: ClosedRange<Date>?) -> some View {
        let monthly = data.granularity == .month
        let bucketDates = data.buckets.map(\.date)
        let peak = data.rows.map(\.value).max() ?? 1
        let monthLabels = monthly
            ? AmbientChartPagerMath.axisLabelDates(from: bucketDates, compact: compact, plotWidth: plotWidth)
            : []
        let pick = activeBucket?.badge

        let base = Chart(data.rows, id: \.id) { row in
            let selected = pick.map {
                Calendar.current.isDate(row.date, equalTo: $0.date, toGranularity: data.granularity)
            } ?? false
            BarMark(
                x: .value("Period", row.date, unit: data.granularity),
                y: .value("Value", row.value)
            )
            .position(by: .value("Series", row.series))
            .foregroundStyle(by: .value("Series", row.series))
            .opacity(pick == nil || selected ? 1 : 0.35)
        }
        .chartYScale(domain: 0 ... max(1.0, peak * 1.25))
        .chartForegroundStyleScale(
            domain: data.seriesStyles.map(\.label),
            range: data.seriesStyles.map(\.color)
        )
        .chartXAxis {
            if monthly && monthLabels.count < bucketDates.count {
                AxisMarks(values: .stride(by: .month, count: 1)) { _ in
                    AxisGridLine().foregroundStyle(Color.primary.opacity(0.08))
                }
                AxisMarks(values: monthLabels) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated).year(.twoDigits), centered: true)
                }
            } else {
                AxisMarks(values: .stride(by: data.granularity, count: 1)) { _ in
                    AxisGridLine().foregroundStyle(Color.primary.opacity(0.08))
                    if monthly {
                        AxisValueLabel(format: .dateTime.month(.abbreviated).year(.twoDigits), centered: true)
                    } else {
                        AxisValueLabel(format: .dateTime.day().month(.twoDigits), centered: true)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { val in
                AxisGridLine().foregroundStyle(Color.primary.opacity(0.08))
                AxisValueLabel {
                    if let d = val.as(Double.self) {
                        Text(formatYAxis(d))
                            .font(theme.numericFont(.caption2))
                            .foregroundStyle(theme.tertiaryTextColor)
                    }
                }
            }
        }
        .chartLegend(.hidden)
        .chartPlotStyle { $0.background(.clear) }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                if let pick, let anchor = proxy.plotFrame {
                    let plot = geometry[anchor]
                    if let xInPlot = proxy.position(forX: pick.date) {
                        let yInPlot = proxy.position(forY: pick.peakY) ?? plot.height
                        let x = plot.origin.x + xInPlot
                        let y = max(18, plot.origin.y + yInPlot - 22)
                        if x >= plot.minX, x <= plot.maxX {
                            badgeView(pick)
                                .position(x: x, y: y)
                                .allowsHitTesting(false)
                        }
                    }
                }
            }
        }
        .frame(height: chartHeight)
        .animation(nil, value: pick?.date)

        let domainChart = base.modifier(AmbientChartXDomainModifier(domain: xDomain))
        if scrolls {
            domainChart
                .chartXSelection(value: selectionBinding)
                .background {
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: AmbientChartTopKey.self,
                            value: [pageIndex: geo.frame(in: .named(AmbientChartSlideMetrics.space)).minY.rounded()]
                        )
                    }
                }
                .modifier(AmbientChartScrollModifier(days: data.visibleDays, position: $scrollDate))
        } else {
            domainChart
        }
    }

    private func badgeView(_ badge: AmbientChartSelectionBadge) -> some View {
        VStack(spacing: 2) {
            Text(badge.totalText)
                .font(theme.numericFont(.caption, weight: .bold))
                .foregroundStyle(theme.primaryTextColor)
            if !badge.breakdown.isEmpty {
                HStack(spacing: 4) {
                    ForEach(Array(badge.breakdown.enumerated()), id: \.offset) { idx, part in
                        if idx > 0 {
                            Text("+").foregroundStyle(theme.secondaryTextColor)
                        }
                        Text(part.text).foregroundStyle(part.color)
                    }
                }
                .font(.system(size: 9, weight: .semibold).monospacedDigit())
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background {
            let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
            if theme.isAmbientGlass {
                shape
                    .fill(Color.black.opacity(0.65))
                    .overlay(shape.strokeBorder(Color.white.opacity(0.24), lineWidth: 0.6))
            } else {
                #if os(iOS)
                shape
                    .fill(Color(uiColor: .secondarySystemBackground))
                    .overlay(shape.strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.5))
                #else
                shape
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(shape.strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.5))
                #endif
            }
        }
        .fixedSize()
    }

    private func syncScrollPosition() {
        guard let visibleDays = data.visibleDays,
              let first = data.buckets.first?.date,
              let last = data.buckets.last?.date else { return }
        let target = Calendar.current.date(byAdding: .day, value: 1 - visibleDays, to: last) ?? last
        scrollDate = max(first, target)
    }
}

private struct AmbientPagerCardGlassChrome: ViewModifier {
    let isSizingProxy: Bool
    let isEnabled: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isSizingProxy {
            content
        } else {
            content.ambientGlassCard(isEnabled: isEnabled)
        }
    }
}

private struct AmbientChartXDomainModifier: ViewModifier {
    let domain: ClosedRange<Date>?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let domain {
            content.chartXScale(domain: domain)
        } else {
            content
        }
    }
}

private struct AmbientChartScrollModifier: ViewModifier {
    let days: Int?
    let position: Binding<Date>

    @ViewBuilder
    func body(content: Content) -> some View {
        if let days {
            content
                .chartScrollableAxes(.horizontal)
                .chartXVisibleDomain(length: days * 86_400)
                .chartScrollPosition(x: position)
        } else {
            content
        }
    }
}

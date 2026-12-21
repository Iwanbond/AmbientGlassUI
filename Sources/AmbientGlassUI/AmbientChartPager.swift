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

/// Environment flag set to `true` while an enclosing `ScrollView` is actively scrolling
/// (`.tracking`, `.interacting`, or `.decelerating`) so live chart updates defer Swift Charts
/// re-renders until scrolling settles back to `.idle`.
public extension EnvironmentValues {
    @Entry var isAmbientChartLiveUpdatesFrozen: Bool = false
}

public extension View {
    /// Freezes live chart re-renders inside this `ScrollView` while scrolling is in flight.
    func ambientFreezeLiveChartsWhileScrolling() -> some View {
        modifier(AmbientScrollChartFreezeModifier())
    }
}

private struct AmbientScrollChartFreezeModifier: ViewModifier {
    @State private var isScrolling = false

    func body(content: Content) -> some View {
        content
            .environment(\.isAmbientChartLiveUpdatesFrozen, isScrolling)
            .onScrollPhaseChange { _, newPhase in
                let active = newPhase.isScrolling
                if active != isScrolling {
                    isScrolling = active
                }
            }
    }
}

/// Clips to a continuous rounded rectangle only while `isClipping` is true; at rest expands
/// clip bounds outward so native Liquid Glass edges and specular highlights never clip.
private struct AmbientOptionalVerticalClipShape: Shape {
    var cornerRadius: CGFloat
    var isClipping: Bool

    func path(in rect: CGRect) -> Path {
        if isClipping {
            return Path(roundedRect: rect, cornerRadius: cornerRadius, style: .continuous)
        }
        return Path(rect.insetBy(dx: -32, dy: -32))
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
    @Environment(\.ambientTheme) private var theme
    @Environment(\.isAmbientChartLiveUpdatesFrozen) private var isScrollFrozen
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
    @State private var settledPage = 0
    @State private var page: CGFloat = 0
    @State private var drag: CGFloat = 0
    @State private var pageWidth: CGFloat = 0
    @State private var dragDecided = false
    @State private var dragPages = false
    @State private var dragScrubbing = false
    @State private var dragOrigin = 0
    @State private var settleID = 0
    @State private var isSettling = false
    @State private var scrollEdges: [Int: AmbientChartScrollEdge] = [:]
    @State private var chartTops: [Int: CGFloat] = [:]
    @State private var cardHeights: [Int: CGFloat] = [:]
    @State private var barHold = AmbientChartBarHold()
    @State private var frozenPages: [AmbientChartPage]?
    @GestureState private var isDragging = false

    private var isInteracting: Bool {
        !isRefreshing && (isScrollFrozen || dragDecided || drag != 0 || isSettling)
    }

    private var activePages: [AmbientChartPage] {
        if isInteracting, let latched = frozenPages, !latched.isEmpty {
            return latched
        }
        return pages
    }

    private var clipCornerRadius: CGFloat {
        #if os(iOS)
        theme.isAmbientGlass ? 20 : 18
        #else
        theme.isAmbientGlass ? 16 : 12
        #endif
    }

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

            if !activePages.isEmpty {
                cardPager
            }
        }
        .onChange(of: isInteracting) { _, interacting in
            if interacting {
                if frozenPages == nil {
                    frozenPages = pages
                }
            } else if frozenPages != nil {
                frozenPages = nil
            }
        }
        .onChange(of: isDragging) { wasDragging, nowDragging in
            if wasDragging && !nowDragging && dragDecided {
                handleCancelledDrag()
            }
        }
    }

    private var cardPager: some View {
        let shownPages = activePages
        let travel = max(pageWidth + AmbientChartSlideMetrics.gap, 1)
        let visualIdx = AmbientChartHeightInterpolator.visualIndex(
            visualPage: page,
            drag: drag,
            travel: travel,
            count: shownPages.count
        )
        let resolvedHeight = AmbientChartHeightInterpolator.interpolatedHeight(
            visualIndex: visualIdx,
            pageCount: shownPages.count,
            heights: cardHeights
        )
        let safeIdx = min(max(0, pickerPage), shownPages.count - 1)
        let safeSettled = min(max(0, settledPage), shownPages.count - 1)

        return AmbientChartPeriodCard(
            pageIndex: safeIdx,
            data: shownPages[safeIdx],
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
                    ForEach(Array(shownPages.enumerated()), id: \.offset) { index, item in
                        let isOffscreen = AmbientChartPagerVisibility.isOffscreen(
                            index: index,
                            visualIndex: visualIdx
                        )
                        let showsGlassChrome = AmbientChartPagerVisibility.shouldEnableGlassChrome(
                            index: index,
                            settledIndex: safeSettled,
                            targetIndex: safeIdx
                        )
                        let fullHeight = cardHeights[index]
                        let displayedHeight = AmbientChartHeightInterpolator.displayedCardHeight(
                            fullHeight: fullHeight,
                            slotHeight: resolvedHeight
                        )
                        let isClipped = AmbientChartCardClipping.shouldClip(
                            fullHeight: fullHeight,
                            displayedHeight: displayedHeight,
                            isSettling: isSettling
                        )
                        // Keep `.ambientGlassCard(...)` at its constant full natural height so Metal
                        // never rebuilds the Liquid Glass refraction lens during 120 Hz swipes.
                        // Apply cross-height folding and rounded clipping strictly OUTSIDE the glass layer.
                        AmbientChartPeriodCard(
                            pageIndex: index,
                            data: item,
                            scrolls: true,
                            showsGlassChrome: showsGlassChrome,
                            compact: isCompact,
                            plotWidth: estimatedPlotWidth,
                            chartHeight: chartHeight,
                            hold: barHold,
                            isRefreshing: isRefreshing,
                            onRefresh: onRefresh,
                            formatYAxis: formatYAxis
                        )
                        .fixedSize(horizontal: false, vertical: true)
                        .background {
                            GeometryReader { geo in
                                Color.clear.preference(
                                    key: AmbientChartHeightKey.self,
                                    value: [index: geo.size.height.rounded()]
                                )
                            }
                        }
                        .frame(height: displayedHeight, alignment: .top)
                        .clipShape(
                            AmbientOptionalVerticalClipShape(
                                cornerRadius: clipCornerRadius,
                                isClipping: isClipped
                            )
                        )
                        .opacity(isOffscreen ? 0 : 1)
                        .frame(width: pageWidth, alignment: .topLeading)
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
        .onPreferenceChange(AmbientChartHeightKey.self) { nextHeights in
            guard !isInteracting else { return }
            cardHeights = nextHeights
        }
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
                    if frozenPages == nil && !isRefreshing {
                        frozenPages = pages
                    }
                    dragDecided = true
                    settleID += 1
                    isSettling = false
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
        if frozenPages == nil && !isRefreshing {
            frozenPages = pages
        }
        settleID += 1
        isSettling = true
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
                settledPage = clamped
                drag = 0
                isSettling = false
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
    @State private var plotLeadingInset: CGFloat = 0
    @State private var plotTrailingInset: CGFloat = 0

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
        let gridColor = theme.chartGridLineColor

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
                    AxisGridLine().foregroundStyle(gridColor)
                }
                AxisMarks(values: monthLabels) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated).year(.twoDigits), centered: true)
                }
            } else {
                AxisMarks(values: .stride(by: data.granularity, count: 1)) { _ in
                    AxisGridLine().foregroundStyle(gridColor)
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
                AxisGridLine().foregroundStyle(gridColor)
                AxisValueLabel(horizontalSpacing: 6) {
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
                .mask {
                    if data.visibleDays != nil {
                        AmbientChartViewportEdgeFadeMask(
                            leadingInset: plotLeadingInset,
                            trailingInset: plotTrailingInset,
                            fadeWidth: 12,
                            leadingClearGutter: 3,
                            keepTrailingAxisOpaque: false
                        )
                    } else {
                        Rectangle()
                    }
                }
                .chartOverlay { proxy in
                    GeometryReader { geometry in
                        let plotRect = proxy.plotFrame.map { geometry[$0] }
                        let containerRect = (proxy.plotContainerFrame ?? proxy.plotFrame).map { geometry[$0] }
                        let measured = AmbientChartViewportEdgeFadeMask.Insets(plotRect: containerRect, totalWidth: geometry.size.width)
                        Color.clear
                            .onChange(of: measured, initial: true) { _, next in
                                guard let next else { return }
                                if abs(next.leading - plotLeadingInset) > 0.5 {
                                    plotLeadingInset = next.leading
                                }
                                if abs(next.trailing - plotTrailingInset) > 0.5 {
                                    plotTrailingInset = next.trailing
                                }
                            }
                        if let pick, let plot = plotRect {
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
            let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
            if theme.isAmbientGlass {
                shape.fill(Color.black.opacity(0.76))
            } else {
                #if os(iOS)
                shape.fill(Color(uiColor: .secondarySystemBackground))
                #else
                shape.fill(Color(nsColor: .controlBackgroundColor))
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

/// Viewport-aligned horizontal edge fade mask for `.chartScrollableAxes(.horizontal)` charts.
/// Keeps leading Y-axis labels 100% opaque while leaving a transparent safety gutter between
/// the Y-axis labels and `plotStart` so bars crossing the scroll clip boundary never bleed into
/// the opaque axis zone and reappear as a bright duplicated edge sliver.
public struct AmbientChartViewportEdgeFadeMask: View, Equatable {
    public struct Insets: Equatable, Sendable {
        public let leading: CGFloat
        public let trailing: CGFloat

        public init?(plotRect: CGRect?, totalWidth: CGFloat) {
            guard let plotRect, totalWidth > 1, plotRect.width > 1 else { return nil }
            // Floor insets so fractional coordinates never round inward past the scroll clip edge.
            self.leading = max(0, floor(plotRect.minX))
            self.trailing = max(0, floor(totalWidth - plotRect.maxX))
        }
    }

    public var leadingInset: CGFloat
    public var trailingInset: CGFloat
    public var fadeWidth: CGFloat
    public var leadingClearGutter: CGFloat
    public var keepTrailingAxisOpaque: Bool

    public init(
        leadingInset: CGFloat = 0,
        trailingInset: CGFloat = 0,
        fadeWidth: CGFloat = 10,
        leadingClearGutter: CGFloat = 3,
        keepTrailingAxisOpaque: Bool = false
    ) {
        self.leadingInset = leadingInset
        self.trailingInset = trailingInset
        self.fadeWidth = fadeWidth
        self.leadingClearGutter = leadingClearGutter
        self.keepTrailingAxisOpaque = keepTrailingAxisOpaque
    }

    public static func gradientStops(
        totalWidth: CGFloat,
        leadingInset: CGFloat,
        trailingInset: CGFloat,
        fadeWidth: CGFloat,
        leadingClearGutter: CGFloat = 3,
        keepTrailingAxisOpaque: Bool = false
    ) -> [Gradient.Stop] {
        guard totalWidth > 1 else {
            return [.init(color: .black, location: 0), .init(color: .black, location: 1)]
        }
        let plotStart = min(max(0, leadingInset), totalWidth)
        let plotEnd = max(plotStart, totalWidth - max(0, trailingInset))
        let plotWidth = plotEnd - plotStart
        guard plotWidth > 2 else {
            return [.init(color: .black, location: 0), .init(color: .black, location: 1)]
        }
        let clampedFade = min(max(0, fadeWidth), plotWidth * 0.25)
        guard clampedFade > 0 else {
            return [.init(color: .black, location: 0), .init(color: .black, location: 1)]
        }

        let startLoc = plotStart / totalWidth
        let fadeInEndLoc = (plotStart + clampedFade) / totalWidth
        let fadeOutStartLoc = (plotEnd - clampedFade) / totalWidth
        let endLoc = plotEnd / totalWidth
        let safeGutter = max(0, leadingClearGutter)

        var stops: [Gradient.Stop] = []
        let leadingOpaqueEnd = plotStart - safeGutter
        if leadingOpaqueEnd > 0.5 {
            let opaqueEndLoc = leadingOpaqueEnd / totalWidth
            stops.append(.init(color: .black, location: 0))
            stops.append(.init(color: .black, location: opaqueEndLoc))
            let gutterStartLoc = min(startLoc, opaqueEndLoc + 0.0001)
            if gutterStartLoc < startLoc - 0.00001 {
                stops.append(.init(color: .clear, location: gutterStartLoc))
            }
        } else if plotStart > 0.5 {
            stops.append(.init(color: .clear, location: 0))
        }
        stops.append(.init(color: .clear, location: startLoc))
        stops.append(.init(color: .black, location: fadeInEndLoc))
        stops.append(.init(color: .black, location: fadeOutStartLoc))
        stops.append(.init(color: .clear, location: endLoc))
        if totalWidth - plotEnd > 0.5 {
            if keepTrailingAxisOpaque {
                let trailingOpaqueStart = plotEnd + safeGutter
                if totalWidth - trailingOpaqueStart > 0.5 {
                    let opaqueStartLoc = trailingOpaqueStart / totalWidth
                    let gutterEndLoc = max(endLoc, opaqueStartLoc - 0.0001)
                    if gutterEndLoc > endLoc + 0.00001 {
                        stops.append(.init(color: .clear, location: gutterEndLoc))
                    }
                    stops.append(.init(color: .black, location: opaqueStartLoc))
                    stops.append(.init(color: .black, location: 1))
                } else {
                    stops.append(.init(color: .clear, location: 1))
                }
            } else {
                stops.append(.init(color: .clear, location: 1))
            }
        }
        return stops
    }

    public var body: some View {
        GeometryReader { geo in
            LinearGradient(
                stops: Self.gradientStops(
                    totalWidth: geo.size.width,
                    leadingInset: leadingInset,
                    trailingInset: trailingInset,
                    fadeWidth: fadeWidth,
                    leadingClearGutter: leadingClearGutter,
                    keepTrailingAxisOpaque: keepTrailingAxisOpaque
                ),
                startPoint: .leading,
                endPoint: .trailing
            )
        }
        .allowsHitTesting(false)
    }
}

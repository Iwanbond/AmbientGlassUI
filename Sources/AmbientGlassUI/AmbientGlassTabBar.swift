import SwiftUI
#if canImport(UIKit) && os(iOS)
import UIKit
#endif

// MARK: - Observable Tab Bar State Controller

/// Holds coarsened tab bar layout metrics and scroll-collapse state so per-frame scroll offsets
/// never invalidate content views.
@MainActor
@Observable
public final class AmbientGlassTabBarController<Selection: Hashable & Sendable> {
    public private(set) var isCollapsed: Bool = false
    public private(set) var metrics: AmbientTabBarLayoutMetrics = .fallback

    @ObservationIgnored private var tracker = AmbientTabBarScrollCollapseTracker()
    @ObservationIgnored private var activeTab: Selection?

    public init(initialSelection: Selection? = nil) {
        self.activeTab = initialSelection
    }

    public func configure(selectedTab: Selection) {
        let tabChanged = activeTab != selectedTab
        activeTab = selectedTab

        if tabChanged {
            tracker.resetForContextChange()
            if isCollapsed {
                withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
                    isCollapsed = false
                }
            }
        }
    }

    public func updateMetrics(_ newMetrics: AmbientTabBarLayoutMetrics) {
        guard !metrics.isApproximatelyEqual(to: newMetrics) else { return }
        metrics = newMetrics
    }

    public func handleScroll(
        for tab: Selection,
        offsetY: CGFloat,
        maxOffsetY: CGFloat,
        isUserScrolling: Bool
    ) {
        guard tab == activeTab else { return }
        let nextCollapsed = tracker.handleScroll(
            offsetY: Double(offsetY),
            maxOffsetY: Double(maxOffsetY),
            isUserScrolling: isUserScrolling
        )
        if nextCollapsed != isCollapsed {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                isCollapsed = nextCollapsed
            }
        }
    }

    public func expand() {
        tracker.expand()
        if isCollapsed {
            withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
                isCollapsed = false
            }
        }
    }

    /// Downward offset that moves a floating action button onto the exact vertical centerline
    /// of the collapsed circular tab bar button when collapsed, returning `0` when expanded.
    public func fabCollapsedDropOffset(fabHeight: CGFloat, expandedBottomPadding: CGFloat = 14) -> CGFloat {
        guard isCollapsed else { return 0 }
        return CGFloat(
            AmbientTabBarFABAlignmentMath.collapsedDropOffset(
                tabBarTotalHeight: Double(metrics.tabBarTotalHeight),
                platterBottomInset: Double(metrics.bottomInset),
                platterHeight: Double(metrics.height),
                fabHeight: Double(fabHeight),
                expandedBottomPadding: Double(expandedBottomPadding)
            )
        )
    }
}

// MARK: - Scroll Tracking Modifier

public extension View {
    /// Connects a tab's primary vertical `ScrollView` or `List` to an `AmbientGlassTabBarController`.
    func ambientTabBarScrollTracking<Selection: Hashable & Sendable>(
        tab: Selection,
        controller: AmbientGlassTabBarController<Selection>? = nil
    ) -> some View {
        modifier(AmbientTabBarScrollTrackingModifier(tab: tab, explicitController: controller))
    }
}

private struct AmbientTabBarScrollTrackingModifier<Selection: Hashable & Sendable>: ViewModifier {
    @Environment(AmbientGlassTabBarController<Selection>.self)
    private var environmentController: AmbientGlassTabBarController<Selection>?

    let tab: Selection
    let explicitController: AmbientGlassTabBarController<Selection>?
    @State private var isUserScrolling = false

    private var activeController: AmbientGlassTabBarController<Selection>? {
        explicitController ?? environmentController
    }

    func body(content: Content) -> some View {
        content
            .onScrollPhaseChange { _, newPhase in
                isUserScrolling = (newPhase == .tracking || newPhase == .interacting || newPhase == .decelerating)
            }
            .onScrollGeometryChange(for: ScrollSample.self) { geometry in
                let offsetY = geometry.contentOffset.y + geometry.contentInsets.top
                let totalContentHeight = geometry.contentSize.height
                    + geometry.contentInsets.top
                    + geometry.contentInsets.bottom
                let maxOffsetY = max(0, totalContentHeight - geometry.containerSize.height)
                return ScrollSample(
                    offsetY: offsetY.rounded(),
                    maxOffsetY: maxOffsetY.rounded()
                )
            } action: { _, sample in
                activeController?.handleScroll(
                    for: tab,
                    offsetY: sample.offsetY,
                    maxOffsetY: sample.maxOffsetY,
                    isUserScrolling: isUserScrolling
                )
            }
    }

    private struct ScrollSample: Equatable, Sendable {
        let offsetY: CGFloat
        let maxOffsetY: CGFloat
    }
}

// MARK: - Reusable Floating Liquid Glass Tab Bar

/// Floating capsule Liquid Glass tab bar supporting `.clear` and `.dimmed` (`0.36` black tint)
/// variants, system `UISegmentedControl` interactive liquid lens on iOS 26+, white SF Symbol icons
/// (semibold inactive weight), and scroll-driven collapse into a leading circular button.
public struct AmbientGlassTabBar<Selection: Hashable & Sendable>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.ambientTheme) private var theme
    @Environment(\.isLiquidGlassEnabled) private var isLiquidGlassEnabled
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let items: [AmbientGlassTabItem<Selection>]
    @Binding public var selection: Selection
    public let style: AmbientGlassTabBarStyle
    public let controller: AmbientGlassTabBarController<Selection>
    public let iconPointSize: CGFloat
    public let expandedExtraSideInset: CGFloat
    public let expandedMaxWidth: CGFloat
    public let expandAccessibilityLabel: String?
    public let onReselect: ((Selection) -> Void)?

    @State private var hapticCounter = 0
    @State private var rowWidth: CGFloat = 352
    @State private var isPressingBar = false
    @State private var isDraggingPill = false
    @State private var dragPillCenterX: CGFloat?
    @State private var dragAnchorOffsetX: CGFloat = 0
    @State private var scrubbedSelection: Selection?
    @State private var lastDragX: CGFloat?
    @State private var lastDragTime: Date?
    @State private var horizontalVelocity: Double = 0

    private static var innerPadding: CGFloat { 4 }

    public init(
        items: [AmbientGlassTabItem<Selection>],
        selection: Binding<Selection>,
        style: AmbientGlassTabBarStyle = .dimmed,
        controller: AmbientGlassTabBarController<Selection>,
        iconPointSize: CGFloat = 24,
        expandedExtraSideInset: CGFloat = 36,
        expandedMaxWidth: CGFloat = 300,
        expandAccessibilityLabel: String? = nil,
        onReselect: ((Selection) -> Void)? = nil
    ) {
        self.items = items
        self._selection = selection
        self.style = style
        self.controller = controller
        self.iconPointSize = iconPointSize
        self.expandedExtraSideInset = expandedExtraSideInset
        self.expandedMaxWidth = expandedMaxWidth
        self.expandAccessibilityLabel = expandAccessibilityLabel
        self.onReselect = onReselect
    }

    private var surfaceStyle: AmbientGlassTabBarSurfaceStyle {
        AmbientGlassTabBarSurfaceStyle.resolve(
            style: style,
            isAmbientTheme: theme.isAmbientGlass,
            isLiquidGlassEnabled: isLiquidGlassEnabled,
            reduceTransparency: reduceTransparency
        )
    }

    private var usesLiquidGlass: Bool {
        surfaceStyle == .clearGlass || surfaceStyle == .dimmedGlass
    }

    private var isLensActive: Bool {
        isPressingBar || isDraggingPill
    }

    /// Standard Light uses a light capsule, so its icons are dark; every other theme keeps white icons.
    private var usesDarkIcons: Bool {
        !theme.isAmbientGlass && colorScheme == .light
    }

    private var activeIconColor: Color {
        usesDarkIcons ? Color(white: 0.08) : .white
    }

    private var inactiveIconColor: Color {
        usesDarkIcons ? Color(white: 0.12).opacity(0.85) : Color.white.opacity(0.92)
    }

    private var displayedSelection: Selection {
        scrubbedSelection ?? selection
    }

    private var displayedTabIndex: Int {
        items.firstIndex(where: { $0.id == displayedSelection }) ?? 0
    }

    private var selectedItem: AmbientGlassTabItem<Selection>? {
        items.first(where: { $0.id == selection }) ?? items.first
    }

    private var slotWidth: CGFloat {
        CGFloat(AmbientTabBarPillScrubMath.slotWidth(rowWidth: Double(rowWidth), tabCount: items.count))
    }

    private var currentPillCenterX: CGFloat {
        if let dragPillCenterX, isDraggingPill {
            return dragPillCenterX
        }
        return CGFloat(
            AmbientTabBarPillScrubMath.slotCenterX(
                tabIndex: displayedTabIndex,
                rowWidth: Double(rowWidth),
                tabCount: items.count
            )
        )
    }

    private var restingPillFillColor: Color {
        if theme.isAmbientGlass {
            return Color(white: 0.05, opacity: 0.60)
        } else if colorScheme == .dark {
            return Color(white: 0.26, opacity: 0.60)
        } else {
            return Color(white: 0.0, opacity: 0.10)
        }
    }

    private var morphAnimation: Animation {
        reduceMotion
            ? .easeInOut(duration: 0.2)
            : .spring(response: 0.38, dampingFraction: 0.84)
    }

    private var pillSettleAnimation: Animation {
        reduceMotion
            ? .easeInOut(duration: 0.16)
            : .spring(response: 0.38, dampingFraction: 0.66)
    }

    private var lensInflationAnimation: Animation {
        reduceMotion
            ? .easeInOut(duration: 0.16)
            : .spring(response: 0.32, dampingFraction: 0.64)
    }

    public var body: some View {
        let metrics = controller.metrics
        let isCollapsed = controller.isCollapsed

        tabBarComposite(metrics: metrics, isCollapsed: isCollapsed)
            .frame(
                minWidth: metrics.height,
                maxWidth: isCollapsed ? metrics.height : expandedMaxWidth,
                minHeight: metrics.height,
                maxHeight: metrics.height
            )
            .padding(
                .leading,
                isCollapsed ? metrics.leadingInset : (metrics.leadingInset + expandedExtraSideInset)
            )
            .padding(
                .trailing,
                isCollapsed ? 0 : (metrics.trailingInset + expandedExtraSideInset)
            )
            .frame(maxWidth: .infinity, alignment: isCollapsed ? .leading : .center)
            .padding(.bottom, metrics.bottomInset)
            .animation(morphAnimation, value: isCollapsed)
            .sensoryFeedback(.selection, trigger: hapticCounter)
            .onChange(of: isCollapsed) { _, collapsed in
                if collapsed {
                    resetDragState()
                }
            }
    }

    @ViewBuilder
    private func tabBarComposite(metrics: AmbientTabBarLayoutMetrics, isCollapsed: Bool) -> some View {
        if isCollapsed {
            collapsedButton(diameter: metrics.height)
                .modifier(AmbientTabBarSurfaceModifier(surfaceStyle: surfaceStyle))
                .frame(width: metrics.height, height: metrics.height)
                .transition(
                    .asymmetric(
                        insertion: .scale(scale: 0.78).combined(with: .opacity)
                            .animation(.easeOut(duration: 0.18).delay(0.06)),
                        removal: .opacity.animation(.easeOut(duration: 0.10))
                    )
                )
        } else {
            expandedBarContent(metrics: metrics)
                .transition(
                    .asymmetric(
                        insertion: .opacity.animation(.easeIn(duration: 0.18).delay(0.08)),
                        removal: .opacity.animation(.easeOut(duration: 0.09))
                    )
                )
        }
    }

    @ViewBuilder
    private func expandedBarContent(metrics: AmbientTabBarLayoutMetrics) -> some View {
        #if canImport(UIKit) && os(iOS)
        if usesLiquidGlass {
            if #available(iOS 26.0, *) {
                AmbientSegmentedGlassTabBar(
                    items: items,
                    selection: $selection,
                    surfaceStyle: surfaceStyle,
                    iconPointSize: iconPointSize,
                    isAmbientTheme: theme.isAmbientGlass,
                    preferredColorScheme: theme.preferredColorScheme,
                    onReselect: onReselect
                )
                .frame(
                    minWidth: metrics.height,
                    maxWidth: .infinity,
                    minHeight: metrics.height,
                    maxHeight: metrics.height
                )
            } else {
                fallbackExpandedTabBar(metrics: metrics)
            }
        } else {
            fallbackExpandedTabBar(metrics: metrics)
        }
        #else
        fallbackExpandedTabBar(metrics: metrics)
        #endif
    }

    private func fallbackExpandedTabBar(metrics: AmbientTabBarLayoutMetrics) -> some View {
        ZStack(alignment: .center) {
            Color.clear
                .frame(maxWidth: .infinity, minHeight: metrics.height, maxHeight: metrics.height)
                .modifier(AmbientTabBarSurfaceModifier(surfaceStyle: surfaceStyle))
                .allowsHitTesting(false)

            if rowWidth > 0, !items.isEmpty {
                fallbackSelectionPill(capsuleHeight: metrics.height)
                    .allowsHitTesting(false)
            }

            expandedTabRow(capsuleHeight: metrics.height)
                .frame(maxWidth: .infinity, minHeight: metrics.height, maxHeight: metrics.height)
                .clipShape(Capsule())
                .contentShape(Capsule())
        }
        .frame(
            minWidth: metrics.height,
            maxWidth: .infinity,
            minHeight: metrics.height,
            maxHeight: metrics.height
        )
    }

    private func fallbackSelectionPill(capsuleHeight: CGFloat) -> some View {
        let restHeight = max(40, capsuleHeight - (Self.innerPadding * 2))
        let pillWidth = isLensActive ? (slotWidth * 1.06) : slotWidth
        let pillHeight = isLensActive ? (restHeight + 4) : restHeight
        let deformation = isDraggingPill
            ? AmbientTabBarLensPhysicsMath.deformation(forHorizontalVelocity: horizontalVelocity)
            : .identity

        return Capsule()
            .fill(restingPillFillColor)
            .frame(width: pillWidth, height: pillHeight)
            .scaleEffect(x: deformation.scaleX, y: deformation.scaleY)
            .position(
                x: Self.innerPadding + currentPillCenterX,
                y: capsuleHeight * 0.5
            )
            .animation(
                isDraggingPill
                    ? .interactiveSpring(response: 0.16, dampingFraction: 0.78)
                    : pillSettleAnimation,
                value: currentPillCenterX
            )
            .animation(lensInflationAnimation, value: isLensActive)
            .animation(.interactiveSpring(response: 0.18, dampingFraction: 0.72), value: deformation)
    }

    private func expandedTabRow(capsuleHeight: CGFloat) -> some View {
        let pillHeight = max(40, capsuleHeight - (Self.innerPadding * 2))

        return HStack(spacing: 0) {
            ForEach(items) { item in
                let isHighlighted = (displayedSelection == item.id)
                let iconName = isHighlighted ? item.activeSystemImage : item.inactiveSystemImage
                let iconWeight: Font.Weight = isHighlighted ? item.activeWeight.fontWeight : .semibold

                Image(systemName: iconName)
                    .symbolVariant(.none)
                    .font(.system(size: iconPointSize, weight: iconWeight))
                    .foregroundStyle(isHighlighted ? activeIconColor : inactiveIconColor)
                    .scaleEffect(isLensActive && isHighlighted ? 1.10 : 1.0)
                    .animation(lensInflationAnimation, value: isLensActive && isHighlighted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .accessibilityElement()
                    .accessibilityLabel(item.accessibilityLabel)
                    .accessibilityAddTraits(isHighlighted ? [.isButton, .isSelected] : [.isButton])
                    .accessibilityAction {
                        selectTab(item.id)
                    }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { newWidth in
            if newWidth > 0, abs(newWidth - rowWidth) > 0.25 {
                rowWidth = newWidth
            }
        }
        .contentShape(Rectangle())
        .gesture(tabScrubAndTapGesture(rowHeight: pillHeight))
        .padding(Self.innerPadding)
    }

    private func tabScrubAndTapGesture(rowHeight: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                guard rowWidth > 0, !items.isEmpty else { return }
                let startX = value.startLocation.x
                let currentX = value.location.x
                let horizontalTravel = abs(value.translation.width)
                let now = value.time

                if !isPressingBar {
                    isPressingBar = true
                    lastDragX = currentX
                    lastDragTime = now
                    horizontalVelocity = 0

                    let activeIndex = items.firstIndex(where: { $0.id == selection }) ?? 0
                    let activeCenter = CGFloat(
                        AmbientTabBarPillScrubMath.slotCenterX(
                            tabIndex: activeIndex,
                            rowWidth: Double(rowWidth),
                            tabCount: items.count
                        )
                    )
                    let startedOnActivePill = abs(startX - activeCenter) <= (slotWidth * 0.5)
                    dragAnchorOffsetX = startedOnActivePill ? (startX - activeCenter) : 0
                } else if let prevX = lastDragX, let prevTime = lastDragTime {
                    let dt = max(now.timeIntervalSince(prevTime), 0.008)
                    let instantV = Double(currentX - prevX) / dt
                    horizontalVelocity = horizontalVelocity * 0.45 + instantV * 0.55
                    lastDragX = currentX
                    lastDragTime = now
                }

                let dragThreshold: CGFloat = (dragAnchorOffsetX != 0 || abs(startX - currentPillCenterX) <= slotWidth * 0.5) ? 3 : 6
                if !isDraggingPill && horizontalTravel >= dragThreshold {
                    isDraggingPill = true
                }

                if isDraggingPill {
                    let rawCenter = currentX - dragAnchorOffsetX
                    let clampedCenter = CGFloat(
                        AmbientTabBarPillScrubMath.clampedPillCenterX(
                            rawX: Double(rawCenter),
                            rowWidth: Double(rowWidth),
                            tabCount: items.count
                        )
                    )
                    dragPillCenterX = clampedCenter

                    let hoveredIndex = AmbientTabBarPillScrubMath.tabIndex(
                        forX: Double(clampedCenter),
                        rowWidth: Double(rowWidth),
                        tabCount: items.count
                    )
                    let hovered = items[hoveredIndex].id
                    if hovered != (scrubbedSelection ?? selection) {
                        scrubbedSelection = hovered
                        hapticCounter += 1
                    }
                }
            }
            .onEnded { value in
                guard rowWidth > 0, !items.isEmpty else {
                    resetDragState()
                    return
                }

                if isDraggingPill {
                    let baseCenter = dragPillCenterX ?? value.location.x
                    let velocityNudge = (value.predictedEndLocation.x - value.location.x) * 0.14
                    let projected = min(max(baseCenter + velocityNudge, 0), rowWidth)
                    let targetIndex = AmbientTabBarPillScrubMath.tabIndex(
                        forX: Double(projected),
                        rowWidth: Double(rowWidth),
                        tabCount: items.count
                    )
                    let target = items[targetIndex].id
                    let didChangeFromScrubbed = target != (scrubbedSelection ?? selection)
                    if didChangeFromScrubbed {
                        hapticCounter += 1
                    }
                    withAnimation(pillSettleAnimation) {
                        selection = target
                        isDraggingPill = false
                        isPressingBar = false
                        dragPillCenterX = nil
                        dragAnchorOffsetX = 0
                        scrubbedSelection = nil
                        horizontalVelocity = 0
                        lastDragX = nil
                        lastDragTime = nil
                    }
                } else {
                    let withinVerticalBounds = value.location.y >= -40 && value.location.y <= (rowHeight + 40)
                    if withinVerticalBounds {
                        let tappedIndex = AmbientTabBarPillScrubMath.tabIndex(
                            forX: Double(value.location.x),
                            rowWidth: Double(rowWidth),
                            tabCount: items.count
                        )
                        selectTab(items[tappedIndex].id)
                    }
                    withAnimation(pillSettleAnimation) {
                        isPressingBar = false
                        dragAnchorOffsetX = 0
                        horizontalVelocity = 0
                        lastDragX = nil
                        lastDragTime = nil
                    }
                }
            }
    }

    private func selectTab(_ id: Selection) {
        if selection != id {
            hapticCounter += 1
            withAnimation(pillSettleAnimation) {
                selection = id
            }
        } else {
            onReselect?(id)
        }
    }

    private func resetDragState() {
        isPressingBar = false
        isDraggingPill = false
        dragPillCenterX = nil
        dragAnchorOffsetX = 0
        scrubbedSelection = nil
        horizontalVelocity = 0
        lastDragX = nil
        lastDragTime = nil
    }

    private func collapsedButton(diameter: CGFloat) -> some View {
        let activeItem = selectedItem
        let iconName = activeItem?.activeSystemImage ?? ""
        let weight = activeItem?.activeWeight.fontWeight ?? .semibold
        let expandLabel = expandAccessibilityLabel ?? AmbientStrings.localized("Expand tab bar")

        return Button {
            hapticCounter += 1
            controller.expand()
        } label: {
            Image(systemName: iconName)
                .symbolVariant(.none)
                .font(.system(size: iconPointSize, weight: weight))
                .foregroundStyle(activeIconColor)
                .frame(width: diameter, height: diameter)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(expandLabel)
        .accessibilityValue(activeItem?.accessibilityLabel ?? "")
    }
}

private struct AmbientTabBarSurfaceModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.ambientTheme) private var theme
    let surfaceStyle: AmbientGlassTabBarSurfaceStyle

    func body(content: Content) -> some View {
        switch surfaceStyle {
        case .clearGlass:
            if #available(iOS 26.0, macOS 26.0, *) {
                content
                    .glassEffect(.clear.interactive(), in: .capsule)
            } else {
                content
                    .background(.ultraThinMaterial, in: Capsule())
            }
        case .dimmedGlass:
            if #available(iOS 26.0, macOS 26.0, *) {
                if !theme.isAmbientGlass && colorScheme == .light {
                    content
                        .glassEffect(.clear.tint(Color.white.opacity(0.22)).interactive(), in: .capsule)
                } else {
                    content
                        .glassEffect(.clear.tint(Color.black.opacity(0.36)).interactive(), in: .capsule)
                }
            } else {
                content
                    .background(.ultraThinMaterial, in: Capsule())
                    .background(
                        (!theme.isAmbientGlass && colorScheme == .light)
                            ? Color.white.opacity(0.22)
                            : Color.black.opacity(0.36),
                        in: Capsule()
                    )
            }
        case .flatSmokedFallback:
            content
                .background(theme.listRowFillColor(reduceTransparency: false), in: Capsule())
        case .standardFallback:
            #if os(iOS)
            content
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
            #else
            content
                .background(Color(nsColor: .controlBackgroundColor), in: Capsule())
            #endif
        case .reducedTransparencyFallback:
            content
                .background(
                    theme.isAmbientGlass
                        ? theme.reducedTransparencyCardFillColor
                        : theme.opaqueTabBarBackgroundColor,
                    in: Capsule()
                )
        }
    }
}

// MARK: - Native UIKit UIGlassEffect + UISegmentedControl Tab Bar (iOS 26+)

#if canImport(UIKit) && os(iOS)

private struct AmbientResolvedTabItem: Equatable {
    let accessibilityLabel: String
    let inactiveSystemImage: String
    let activeSystemImage: String
    let activeWeight: AmbientTabSymbolWeight
}

@available(iOS 26.0, *)
private struct AmbientSegmentedGlassTabBar<Selection: Hashable & Sendable>: UIViewRepresentable {
    let items: [AmbientGlassTabItem<Selection>]
    @Binding var selection: Selection
    let surfaceStyle: AmbientGlassTabBarSurfaceStyle
    let iconPointSize: CGFloat
    let isAmbientTheme: Bool
    let preferredColorScheme: ColorScheme?
    let onReselect: ((Selection) -> Void)?

    private var resolvedItems: [AmbientResolvedTabItem] {
        items.map {
            AmbientResolvedTabItem(
                accessibilityLabel: $0.accessibilityLabel,
                inactiveSystemImage: $0.inactiveSystemImage,
                activeSystemImage: $0.activeSystemImage,
                activeWeight: $0.activeWeight
            )
        }
    }

    private var selectedIndex: Int {
        items.firstIndex(where: { $0.id == selection }) ?? 0
    }

    func makeUIView(context: Context) -> AmbientGlassTabBarHostView {
        let host = AmbientGlassTabBarHostView(items: resolvedItems, iconPointSize: iconPointSize)
        host.onSelectIndex = { index in
            guard items.indices.contains(index) else { return }
            let newSelection = items[index].id
            if selection != newSelection {
                selection = newSelection
            }
        }
        host.onReselectIndex = { index in
            guard items.indices.contains(index) else { return }
            onReselect?(items[index].id)
        }
        host.configure(
            items: resolvedItems,
            selectedIndex: selectedIndex,
            surfaceStyle: surfaceStyle,
            iconPointSize: iconPointSize,
            isAmbientTheme: isAmbientTheme,
            preferredColorScheme: preferredColorScheme
        )
        return host
    }

    func updateUIView(_ uiView: AmbientGlassTabBarHostView, context: Context) {
        uiView.onSelectIndex = { index in
            guard items.indices.contains(index) else { return }
            let newSelection = items[index].id
            if selection != newSelection {
                selection = newSelection
            }
        }
        uiView.onReselectIndex = { index in
            guard items.indices.contains(index) else { return }
            onReselect?(items[index].id)
        }
        uiView.configure(
            items: resolvedItems,
            selectedIndex: selectedIndex,
            surfaceStyle: surfaceStyle,
            iconPointSize: iconPointSize,
            isAmbientTheme: isAmbientTheme,
            preferredColorScheme: preferredColorScheme
        )
    }
}

@available(iOS 26.0, *)
private final class AmbientGlassTabBarHostView: UIView {
    var onSelectIndex: ((Int) -> Void)? {
        didSet { segmentedControl.onSelectIndex = onSelectIndex }
    }
    var onReselectIndex: ((Int) -> Void)? {
        didSet { segmentedControl.onReselectIndex = onReselectIndex }
    }

    private let glassView: UIVisualEffectView = {
        let effect = UIGlassEffect(style: .clear)
        effect.isInteractive = true
        let view = UIVisualEffectView(effect: effect)
        view.cornerConfiguration = .capsule()
        view.clipsToBounds = false
        view.contentView.clipsToBounds = false
        return view
    }()

    private let segmentedControl: AmbientTabSegmentedControl
    private var appliedSurfaceStyle: AmbientGlassTabBarSurfaceStyle?
    private var appliedInterfaceStyle: UIUserInterfaceStyle?
    private var appliedLightCapsule: Bool?
    private var configuredAmbientTheme = false

    /// Standard Light keeps a light, translucent `.clear` Liquid Glass capsule with subtle white lift
    /// and zero black dimming for `.dimmedGlass`; Standard Dark and ambient themes keep the dimmed `.clear` glass capsule.
    private var wantsLightCapsule: Bool {
        !configuredAmbientTheme && traitCollection.userInterfaceStyle == .light
    }

    private func applyCapsuleTintIfNeeded() {
        let light = wantsLightCapsule
        guard appliedLightCapsule != light else { return }
        appliedLightCapsule = light
        // Create a fresh effect instance because mutating `tintColor` on an already-assigned
        // effect does not reliably update the live glass surface.
        let effect = UIGlassEffect(style: .clear)
        effect.isInteractive = true
        if appliedSurfaceStyle == .dimmedGlass || appliedSurfaceStyle == nil {
            effect.tintColor = light
                ? UIColor.white.withAlphaComponent(0.22)
                : UIColor.black.withAlphaComponent(0.36)
        } else {
            effect.tintColor = nil
        }
        glassView.effect = effect
        glassView.cornerConfiguration = .capsule()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyCapsuleTintIfNeeded()
        segmentedControl.refreshIconColorsForAppearance()
    }

    /// `UISegmentedControl` insets its own selection lens by `2pt`; adding `2pt` here
    /// yields a uniform `4pt` concentric margin (`54pt` resting pill inside the `62pt` capsule).
    private static let innerPadding: CGFloat = 2

    init(items: [AmbientResolvedTabItem], iconPointSize: CGFloat) {
        self.segmentedControl = AmbientTabSegmentedControl(items: items, iconPointSize: iconPointSize)
        super.init(frame: .zero)
        backgroundColor = .clear
        clipsToBounds = false
        addSubview(glassView)
        glassView.contentView.addSubview(segmentedControl)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        glassView.frame = bounds
        let innerFrame = bounds.insetBy(dx: Self.innerPadding, dy: Self.innerPadding)
        if innerFrame.width > 0, innerFrame.height > 0 {
            segmentedControl.frame = innerFrame
        }
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        size
    }

    func configure(
        items: [AmbientResolvedTabItem],
        selectedIndex: Int,
        surfaceStyle: AmbientGlassTabBarSurfaceStyle,
        iconPointSize: CGFloat,
        isAmbientTheme: Bool,
        preferredColorScheme: ColorScheme?
    ) {
        let interfaceStyle: UIUserInterfaceStyle = switch preferredColorScheme {
        case .dark: .dark
        case .light: .light
        case nil: .unspecified
        @unknown default: .unspecified
        }

        if appliedInterfaceStyle != interfaceStyle {
            appliedInterfaceStyle = interfaceStyle
            overrideUserInterfaceStyle = interfaceStyle
        }
        configuredAmbientTheme = isAmbientTheme
        applyCapsuleTintIfNeeded()
        segmentedControl.setAmbientTheme(isAmbientTheme)

        if appliedSurfaceStyle != surfaceStyle {
            appliedSurfaceStyle = surfaceStyle
            appliedLightCapsule = nil
        }
        applyCapsuleTintIfNeeded()

        segmentedControl.configure(
            items: items,
            selectedIndex: selectedIndex,
            iconPointSize: iconPointSize
        )
    }
}

@available(iOS 26.0, *)
private final class AmbientTabSegmentedControl: UISegmentedControl {
    var onSelectIndex: ((Int) -> Void)?
    var onReselectIndex: ((Int) -> Void)?

    private static let baseIconTag = 7_777
    private static let accentIconTag = 7_778
    private static let fallbackContainerTag = 7_779
    private static let restingBackdropTag = 7_780
    private static let iconBoxSize: CGFloat = 44
    private static let stableFrameThreshold = 3

    private var items: [AmbientResolvedTabItem]
    private var iconPointSize: CGFloat
    private var originalIndexBeforeTouch: Int?
    private var reselectCandidateIndex: Int?
    private var baseIconViews: [UIImageView] = []
    private var accentIconViews: [UIImageView] = []

    /// Fallback non-interactive overlay used only if structural segment discovery cannot
    /// locate per-segment host views on a future OS layout.
    private lazy var fallbackIconContainer: UIView = {
        let view = UIView()
        view.tag = Self.fallbackContainerTag
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }()

    private weak var cachedSegmentsContainer: UIView?
    private weak var cachedLensView: UIView?
    private var touchCandidateBaselines: [(view: UIView, rect: CGRect)] = []

    /// Live GPU downsampled backdrop hosted inside the system selection lens at rest.
    private let restingBackdropView: AmbientLensBackdropView = {
        let view = AmbientLensBackdropView()
        view.tag = restingBackdropTag
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        return view
    }()

    private var displayLink: CADisplayLink?
    private var displayLinkProxy: AmbientTabDisplayLinkProxy?
    private var lastIndicatorRect: CGRect = .zero
    private var stableFrameCount: Int = 0

    init(items: [AmbientResolvedTabItem], iconPointSize: CGFloat) {
        self.items = items
        self.iconPointSize = iconPointSize
        // Seed segments with localized accessibility labels so VoiceOver announces each tab natively;
        // the default `UILabel`s are hidden and replaced by dual-layer white icon views.
        super.init(items: items.map(\.accessibilityLabel))
        apportionsSegmentWidthsByContent = false
        backgroundColor = .clear
        clipsToBounds = false
        accessibilityTraits = .tabBar
        if !items.isEmpty {
            selectedSegmentIndex = 0
        }
        buildIconViews()
        addTarget(self, action: #selector(handleValueChanged), for: .valueChanged)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            startDisplayLink()
            wakeDisplayLink()
        } else {
            stopDisplayLink()
        }
    }

    override func didAddSubview(_ subview: UIView) {
        super.didAddSubview(subview)
        hideLabelsRecursively(in: subview)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        wakeDisplayLink()
        hideLabelsRecursively(in: self)
        let segmentLayout = discoverSegmentLayout()
        cachedSegmentsContainer = segmentLayout?.container
        hideDefaultTrackAndDividers(preservingContainer: segmentLayout?.container)
        attachIconViews(using: segmentLayout?.segments)
        updateIconMasks()
    }

    func configure(
        items newItems: [AmbientResolvedTabItem],
        selectedIndex: Int,
        iconPointSize newIconPointSize: CGFloat
    ) {
        let countChanged = newItems.count != items.count
        let contentChanged = newItems != items || abs(newIconPointSize - iconPointSize) > 0.01

        if countChanged {
            items = newItems
            iconPointSize = newIconPointSize
            cachedSegmentsContainer = nil
            cachedLensView = nil
            removeAllSegments()
            for (index, item) in newItems.enumerated() {
                insertSegment(withTitle: item.accessibilityLabel, at: index, animated: false)
            }
            baseIconViews.forEach { $0.removeFromSuperview() }
            accentIconViews.forEach { $0.removeFromSuperview() }
            buildIconViews()
            setNeedsLayout()
        } else if contentChanged {
            items = newItems
            iconPointSize = newIconPointSize
            for (index, item) in newItems.enumerated() {
                if titleForSegment(at: index) != item.accessibilityLabel {
                    setTitle(item.accessibilityLabel, forSegmentAt: index)
                }
            }
            updateIconImages()
            wakeDisplayLink()
            updateIconMasks()
        }

        // Clear the default tinted pill so the resting selection relies solely on
        // the live GPU resolution-reduced backdrop inside the lens.
        if selectedSegmentTintColor != .clear {
            selectedSegmentTintColor = .clear
        }

        let clampedIndex = items.isEmpty ? UISegmentedControl.noSegment : min(max(selectedIndex, 0), items.count - 1)
        if originalIndexBeforeTouch == nil && selectedSegmentIndex != clampedIndex {
            selectedSegmentIndex = clampedIndex
            wakeDisplayLink()
            updateIconMasks()
        }
    }

    // MARK: - Dual-Layer White Icons (Zero Private Class Names)

    private func buildIconViews() {
        baseIconViews = items.map { _ in
            let iv = UIImageView()
            iv.tag = Self.baseIconTag
            iv.contentMode = .center
            iv.isUserInteractionEnabled = false
            return iv
        }
        accentIconViews = items.map { _ in
            let iv = UIImageView()
            iv.tag = Self.accentIconTag
            iv.contentMode = .center
            iv.isUserInteractionEnabled = false
            return iv
        }
        updateIconImages()
    }

    private var iconAmbientTheme = false
    private var appliedDarkIcons: Bool?

    fileprivate func setAmbientTheme(_ ambient: Bool) {
        restingBackdropView.updateAppearance(isAmbientTheme: ambient)
        guard iconAmbientTheme != ambient else { return }
        iconAmbientTheme = ambient
        refreshIconColorsForAppearance()
    }

    fileprivate func refreshIconColorsForAppearance() {
        let darkIcons = !iconAmbientTheme && traitCollection.userInterfaceStyle == .light
        guard appliedDarkIcons != darkIcons else { return }
        updateIconImages()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        refreshIconColorsForAppearance()
    }

    private func updateIconImages() {
        let darkIcons = !iconAmbientTheme && traitCollection.userInterfaceStyle == .light
        appliedDarkIcons = darkIcons
        let activeColor = darkIcons ? UIColor(white: 0.08, alpha: 1) : UIColor.white
        let inactiveColor = darkIcons
            ? UIColor(white: 0.12, alpha: 0.85)
            : UIColor.white.withAlphaComponent(0.92)

        for (index, item) in items.enumerated() where index < baseIconViews.count && index < accentIconViews.count {
            let inactiveConfig = UIImage.SymbolConfiguration(pointSize: iconPointSize, weight: .semibold)
            baseIconViews[index].image = UIImage(systemName: item.inactiveSystemImage, withConfiguration: inactiveConfig)?
                .withTintColor(inactiveColor, renderingMode: .alwaysOriginal)

            let activeWeight: UIImage.SymbolWeight = (item.activeWeight == .bold) ? .bold : .semibold
            let activeConfig = UIImage.SymbolConfiguration(pointSize: iconPointSize, weight: activeWeight)
            accentIconViews[index].image = UIImage(systemName: item.activeSystemImage, withConfiguration: activeConfig)?
                .withTintColor(activeColor, renderingMode: .alwaysOriginal)
        }
    }

    private func isOwnedView(_ view: UIView) -> Bool {
        let tag = view.tag
        return tag == Self.baseIconTag
            || tag == Self.accentIconTag
            || tag == Self.fallbackContainerTag
            || tag == Self.restingBackdropTag
    }

    private func containsLabel(in view: UIView) -> Bool {
        if view is UILabel { return true }
        for child in view.subviews where !isOwnedView(child) {
            if containsLabel(in: child) { return true }
        }
        return false
    }

    private func discoverSegmentLayout() -> (container: UIView, segments: [UIView])? {
        guard numberOfSegments > 0, bounds.width > 0, bounds.height > 0 else { return nil }
        let expectedWidth = bounds.width / CGFloat(numberOfSegments)
        let minWidth = expectedWidth * 0.55
        let maxWidth = expectedWidth * 1.45
        let minHeight = bounds.height * 0.55

        func search(in container: UIView) -> (container: UIView, segments: [UIView])? {
            let matchingChildren = container.subviews.filter { child in
                guard !isOwnedView(child) else { return false }
                let frame = child.frame
                guard frame.width >= minWidth,
                      frame.width <= maxWidth,
                      frame.height >= minHeight else { return false }
                return containsLabel(in: child)
            }

            if matchingChildren.count == numberOfSegments {
                let ordered = matchingChildren.sorted { $0.frame.minX < $1.frame.minX }
                return (container, ordered)
            }

            for child in container.subviews where !isOwnedView(child) {
                if let found = search(in: child) {
                    return found
                }
            }
            return nil
        }

        return search(in: self)
    }

    private func attachIconViews(using segments: [UIView]?) {
        if let segments,
           segments.count == baseIconViews.count,
           segments.count == accentIconViews.count {
            if fallbackIconContainer.superview != nil {
                fallbackIconContainer.removeFromSuperview()
            }

            for (index, segment) in segments.enumerated() {
                let baseView = baseIconViews[index]
                let accentView = accentIconViews[index]

                if baseView.superview !== segment {
                    baseView.removeFromSuperview()
                    baseView.translatesAutoresizingMaskIntoConstraints = false
                    segment.addSubview(baseView)
                    NSLayoutConstraint.activate([
                        baseView.centerXAnchor.constraint(equalTo: segment.centerXAnchor),
                        baseView.centerYAnchor.constraint(equalTo: segment.centerYAnchor),
                        baseView.widthAnchor.constraint(equalToConstant: Self.iconBoxSize),
                        baseView.heightAnchor.constraint(equalToConstant: Self.iconBoxSize),
                    ])
                }

                if accentView.superview !== segment {
                    accentView.removeFromSuperview()
                    accentView.translatesAutoresizingMaskIntoConstraints = false
                    segment.addSubview(accentView)
                    NSLayoutConstraint.activate([
                        accentView.centerXAnchor.constraint(equalTo: segment.centerXAnchor),
                        accentView.centerYAnchor.constraint(equalTo: segment.centerYAnchor),
                        accentView.widthAnchor.constraint(equalToConstant: Self.iconBoxSize),
                        accentView.heightAnchor.constraint(equalToConstant: Self.iconBoxSize),
                    ])
                }
            }
            return
        }

        guard numberOfSegments > 0, bounds.width > 0, bounds.height > 0 else { return }
        if fallbackIconContainer.superview !== self {
            addSubview(fallbackIconContainer)
        }
        fallbackIconContainer.frame = bounds
        bringSubviewToFront(fallbackIconContainer)

        let slotWidth = bounds.width / CGFloat(numberOfSegments)
        for index in 0..<baseIconViews.count {
            let center = CGPoint(x: slotWidth * (CGFloat(index) + 0.5), y: bounds.midY)
            let frame = CGRect(
                x: center.x - Self.iconBoxSize * 0.5,
                y: center.y - Self.iconBoxSize * 0.5,
                width: Self.iconBoxSize,
                height: Self.iconBoxSize
            )

            let baseView = baseIconViews[index]
            if baseView.superview !== fallbackIconContainer {
                baseView.removeFromSuperview()
                baseView.translatesAutoresizingMaskIntoConstraints = true
                fallbackIconContainer.addSubview(baseView)
            }
            baseView.frame = frame

            let accentView = accentIconViews[index]
            if accentView.superview !== fallbackIconContainer {
                accentView.removeFromSuperview()
                accentView.translatesAutoresizingMaskIntoConstraints = true
                fallbackIconContainer.addSubview(accentView)
            }
            accentView.frame = frame
        }
    }

    // MARK: - Hide Legacy Track, Dividers, and Labels

    private func hideDefaultTrackAndDividers(preservingContainer segmentsContainer: UIView?) {
        let protectedTopSubview: UIView? = {
            var current = segmentsContainer
            while let parent = current?.superview, parent !== self {
                current = parent
            }
            return current
        }()

        for subview in subviews {
            guard !isOwnedView(subview),
                  subview !== protectedTopSubview,
                  subview !== cachedLensView else { continue }

            let isLegacyTrackImage = (type(of: subview) == UIImageView.self && !containsLabel(in: subview))
            let isEmptyTrackFill = (type(of: subview) == UIView.self
                && subview.subviews.isEmpty
                && subview.bounds.width > bounds.width * 0.80)
            if isLegacyTrackImage || isEmptyTrackFill {
                if subview.alpha != 0 {
                    subview.alpha = 0
                }
            }
        }
    }

    private func hideLabelsRecursively(in view: UIView) {
        guard !isOwnedView(view) else { return }
        if let label = view as? UILabel {
            if !label.isHidden {
                label.isHidden = true
            }
            return
        }
        for subview in view.subviews {
            hideLabelsRecursively(in: subview)
        }
    }

    // MARK: - Structure & Behavior Lens Discovery + Presentation-Layer Masking

    private func startDisplayLink() {
        guard displayLink == nil else { return }
        let proxy = AmbientTabDisplayLinkProxy(control: self)
        displayLinkProxy = proxy
        let link = CADisplayLink(target: proxy, selector: #selector(AmbientTabDisplayLinkProxy.tick))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func stopDisplayLink() {
        displayLink?.invalidate()
        displayLink = nil
        displayLinkProxy = nil
    }

    private func wakeDisplayLink() {
        displayLink?.isPaused = false
        stableFrameCount = 0
        lastIndicatorRect = .zero
    }

    private func presentationRectInSelf(for view: UIView) -> CGRect {
        let viewPres = view.layer.presentation() ?? view.layer
        let selfPres = layer.presentation() ?? layer
        return selfPres.convert(viewPres.bounds, from: viewPres)
    }

    private func isPlausibleLensCandidate(_ view: UIView, expectedSegmentWidth: CGFloat) -> Bool {
        guard !isOwnedView(view),
              view !== self,
              view !== cachedSegmentsContainer,
              !view.isHidden,
              view.alpha > 0.01,
              !containsLabel(in: view) else { return false }

        if let segmentsContainer = cachedSegmentsContainer,
           view.isDescendant(of: segmentsContainer) || segmentsContainer.isDescendant(of: view) {
            return false
        }

        let rect = presentationRectInSelf(for: view)
        return rect.width >= expectedSegmentWidth * 0.50
            && rect.width <= bounds.width * 0.65
            && rect.height >= bounds.height * 0.50
    }

    private func resolveLensView() -> UIView? {
        guard numberOfSegments > 0, bounds.width > 0, bounds.height > 0 else { return nil }
        let expectedSegmentWidth = bounds.width / CGFloat(numberOfSegments)

        if let cached = cachedLensView,
           cached.window != nil,
           cached.isDescendant(of: self),
           !cached.isHidden,
           cached.alpha > 0.01 {
            return cached
        }
        cachedLensView = nil

        if let segmentsContainer = cachedSegmentsContainer,
           let wrapper = segmentsContainer.superview {
            let activeIndex = min(max(selectedSegmentIndex, 0), numberOfSegments - 1)
            let expectedCenterX = expectedSegmentWidth * (CGFloat(activeIndex) + 0.5)

            let structuralCandidates = wrapper.subviews.filter { sibling in
                sibling !== segmentsContainer
                    && !sibling.subviews.isEmpty
                    && isPlausibleLensCandidate(sibling, expectedSegmentWidth: expectedSegmentWidth)
            }

            if let match = structuralCandidates.min(by: { lhs, rhs in
                let lhsDist = abs(presentationRectInSelf(for: lhs).midX - expectedCenterX)
                let rhsDist = abs(presentationRectInSelf(for: rhs).midX - expectedCenterX)
                return lhsDist < rhsDist
            }) {
                cachedLensView = match
                return match
            }
        }

        if !touchCandidateBaselines.isEmpty {
            for entry in touchCandidateBaselines {
                let candidate = entry.view
                guard candidate.isDescendant(of: self),
                      isPlausibleLensCandidate(candidate, expectedSegmentWidth: expectedSegmentWidth) else {
                    continue
                }
                let current = presentationRectInSelf(for: candidate)
                let movedHorizontally = abs(current.midX - entry.rect.midX) > 1.5
                let resized = abs(current.width - entry.rect.width) > 1.5
                    || abs(current.height - entry.rect.height) > 1.5
                if movedHorizontally || resized {
                    cachedLensView = candidate
                    touchCandidateBaselines.removeAll()
                    return candidate
                }
            }
        }

        return nil
    }

    private func snapshotBehavioralLensCandidates() {
        touchCandidateBaselines.removeAll()
        guard cachedLensView == nil, numberOfSegments > 0, bounds.width > 0 else { return }
        let expectedSegmentWidth = bounds.width / CGFloat(numberOfSegments)

        func collect(in view: UIView) {
            for child in view.subviews {
                guard !isOwnedView(child) else { continue }
                if isPlausibleLensCandidate(child, expectedSegmentWidth: expectedSegmentWidth) {
                    touchCandidateBaselines.append((child, presentationRectInSelf(for: child)))
                }
                collect(in: child)
            }
        }
        collect(in: self)
    }

    private func applyNoLensFallback() {
        let activeIndex = selectedSegmentIndex
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for index in 0..<baseIconViews.count {
            let baseView = baseIconViews[index]
            let accentView = accentIconViews[index]
            baseView.layer.mask = nil
            accentView.layer.mask = nil
            let isSelected = (index == activeIndex)
            baseView.isHidden = isSelected
            accentView.isHidden = !isSelected
        }
        CATransaction.commit()
    }


    private func updateRestingBackdropVisibility() {
        let isLifted = originalIndexBeforeTouch != nil
        if restingBackdropView.isHidden != isLifted {
            restingBackdropView.isHidden = isLifted
        }
    }

    private func attachRestingBackdrop(in lensView: UIView) {
        if restingBackdropView.superview !== lensView {
            restingBackdropView.removeFromSuperview()
            lensView.insertSubview(restingBackdropView, at: 0)
        }
        if restingBackdropView.frame != lensView.bounds {
            restingBackdropView.frame = lensView.bounds
        }
        updateRestingBackdropVisibility()
        restingBackdropView.applyDownsampleConfiguration()
    }

    fileprivate func updateIconMasks() {
        guard let lensView = resolveLensView() else {
            applyNoLensFallback()
            if originalIndexBeforeTouch == nil {
                displayLink?.isPaused = true
            }
            return
        }

        let indicatorRect = presentationRectInSelf(for: lensView)
        guard indicatorRect.width > 0, indicatorRect.height > 0 else {
            applyNoLensFallback()
            restingBackdropView.isHidden = true
            return
        }
        attachRestingBackdrop(in: lensView)

        if indicatorRect == lastIndicatorRect {
            stableFrameCount += 1
            if stableFrameCount >= Self.stableFrameThreshold {
                displayLink?.isPaused = true
                return
            }
        } else {
            stableFrameCount = 0
            lastIndicatorRect = indicatorRect
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        let selfPres = layer.presentation() ?? layer
        let cornerRadius = indicatorRect.height * 0.5

        for index in 0..<baseIconViews.count {
            let baseView = baseIconViews[index]
            let accentView = accentIconViews[index]
            guard baseView.superview != nil, accentView.superview != nil else { continue }

            baseView.isHidden = false
            accentView.isHidden = false

            let accentPres = accentView.layer.presentation() ?? accentView.layer
            let viewRectInControl = selfPres.convert(accentPres.bounds, from: accentPres)

            let localIndicator = CGRect(
                x: indicatorRect.origin.x - viewRectInControl.origin.x,
                y: indicatorRect.origin.y - viewRectInControl.origin.y,
                width: indicatorRect.width,
                height: indicatorRect.height
            )
            let capsulePath = UIBezierPath(roundedRect: localIndicator, cornerRadius: cornerRadius)

            let accentMask = (accentView.layer.mask as? CAShapeLayer) ?? {
                let mask = CAShapeLayer()
                accentView.layer.mask = mask
                return mask
            }()
            accentMask.path = capsulePath.cgPath

            if indicatorRect.intersects(viewRectInControl) {
                let baseMask = (baseView.layer.mask as? CAShapeLayer) ?? {
                    let mask = CAShapeLayer()
                    baseView.layer.mask = mask
                    return mask
                }()
                let cutoutPath = UIBezierPath(rect: baseView.bounds)
                cutoutPath.append(capsulePath)
                baseMask.fillRule = .evenOdd
                baseMask.path = cutoutPath.cgPath
            } else {
                baseView.layer.mask = nil
            }
        }

        CATransaction.commit()
    }

    // MARK: - Immediate Liquid Lens Touch Handling

    private var shouldMoveIndicatorOnTouchDown: Bool {
        !traitCollection.preferredContentSizeCategory.isAccessibilityCategory
    }

    private func segmentIndex(forPoint point: CGPoint) -> Int {
        guard numberOfSegments > 0, bounds.width > 0 else { return 0 }
        let segmentWidth = bounds.width / CGFloat(numberOfSegments)
        let raw = Int(floor(point.x / segmentWidth))
        return min(max(raw, 0), numberOfSegments - 1)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else {
            super.touchesBegan(touches, with: event)
            return
        }

        let touchedIndex = segmentIndex(forPoint: touch.location(in: self))
        reselectCandidateIndex = (touchedIndex == selectedSegmentIndex) ? touchedIndex : nil
        snapshotBehavioralLensCandidates()
        wakeDisplayLink()

        if shouldMoveIndicatorOnTouchDown {
            originalIndexBeforeTouch = selectedSegmentIndex
            updateRestingBackdropVisibility()
            if selectedSegmentIndex != touchedIndex {
                selectedSegmentIndex = touchedIndex
            }
        }
        super.touchesBegan(touches, with: event)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else {
            super.touchesMoved(touches, with: event)
            return
        }

        let hoveredIndex = segmentIndex(forPoint: touch.location(in: self))
        if let candidate = reselectCandidateIndex, hoveredIndex != candidate {
            reselectCandidateIndex = nil
        }
        wakeDisplayLink()

        if shouldMoveIndicatorOnTouchDown && selectedSegmentIndex != hoveredIndex {
            selectedSegmentIndex = hoveredIndex
        }
        super.touchesMoved(touches, with: event)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        wakeDisplayLink()
        touchCandidateBaselines.removeAll()

        let endedOnCandidate: Int? = {
            guard let candidate = reselectCandidateIndex,
                  let touch = touches.first else { return nil }
            let point = touch.location(in: self)
            let withinBounds = bounds.insetBy(dx: -20, dy: -40).contains(point)
            guard withinBounds, segmentIndex(forPoint: point) == candidate else { return nil }
            return candidate
        }()
        reselectCandidateIndex = nil

        if shouldMoveIndicatorOnTouchDown, let originalIndex = originalIndexBeforeTouch {
            let finalIndex = selectedSegmentIndex
            originalIndexBeforeTouch = nil
            updateRestingBackdropVisibility()
            if finalIndex != originalIndex {
                sendActions(for: .valueChanged)
            } else if let candidate = endedOnCandidate,
                      candidate == originalIndex,
                      items.indices.contains(candidate) {
                onReselectIndex?(candidate)
            }
        } else {
            originalIndexBeforeTouch = nil
            updateRestingBackdropVisibility()
            if let candidate = endedOnCandidate,
               selectedSegmentIndex == candidate,
               items.indices.contains(candidate) {
                onReselectIndex?(candidate)
            }
        }

        super.touchesEnded(touches, with: event)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        wakeDisplayLink()
        touchCandidateBaselines.removeAll()
        reselectCandidateIndex = nil

        if shouldMoveIndicatorOnTouchDown, let originalIndex = originalIndexBeforeTouch {
            selectedSegmentIndex = originalIndex
        }
        originalIndexBeforeTouch = nil
        updateRestingBackdropVisibility()
        super.touchesCancelled(touches, with: event)
    }

    @objc private func handleValueChanged() {
        wakeDisplayLink()
        let idx = selectedSegmentIndex
        guard items.indices.contains(idx) else { return }
        onSelectIndex?(idx)
    }
}

/// Live GPU downsampled backdrop hosted directly inside the segmented control's resting lens.
/// Isolates its backdrop layer into a dedicated capture group, hides material tint overlays,
/// reduces the backdrop capture scale, and retains only a light edge-normalized blur filter
/// so background detail inside the lens drops in resolution without tinting or matte frosting.
@available(iOS 26.0, *)
@MainActor
private final class AmbientLensBackdropView: UIVisualEffectView {
    private static let defaultCaptureScale: CGFloat = 0.14
    private static let defaultBlurRadius: CGFloat = 1.5

    private let backdropGroupID = "AmbientLensBackdrop-\(UUID().uuidString)"
    private let captureScale: CGFloat
    private let blurRadius: CGFloat
    private var isAmbientTheme: Bool = false

    init(
        captureScale: CGFloat = AmbientLensBackdropView.defaultCaptureScale,
        blurRadius: CGFloat = AmbientLensBackdropView.defaultBlurRadius
    ) {
        self.captureScale = captureScale
        self.blurRadius = blurRadius
        super.init(effect: UIBlurEffect(style: .systemUltraThinMaterial))
        isUserInteractionEnabled = false
        clipsToBounds = true
        backgroundColor = .clear
        cornerConfiguration = .capsule()
        applyDownsampleConfiguration()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            applyDownsampleConfiguration()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        applyDownsampleConfiguration()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyDownsampleConfiguration()
    }

    func updateAppearance(isAmbientTheme: Bool) {
        self.isAmbientTheme = isAmbientTheme
        applyDownsampleConfiguration()
    }

    func applyDownsampleConfiguration() {
        let isLightStandard = !isAmbientTheme && traitCollection.userInterfaceStyle == .light
        var backdropLayer: CALayer?
        for subview in subviews {
            if subview === contentView {
                if isLightStandard {
                    subview.backgroundColor = UIColor.black.withAlphaComponent(0.08)
                    subview.layer.compositingFilter = nil
                } else {
                    subview.backgroundColor = UIColor.white.withAlphaComponent(0.14)
                    subview.layer.compositingFilter = "plusL"
                }
                continue
            }
            if subview.layer.filters != nil {
                backdropLayer = subview.layer
                if subview.isHidden {
                    subview.isHidden = false
                }
            } else if !subview.isHidden {
                subview.isHidden = true
            }
        }

        if backdropLayer == nil {
            backdropLayer = layer.sublayers?.first(where: { $0.filters != nil })
        }

        guard let backdrop = backdropLayer else { return }
        if backdrop.backgroundColor != nil {
            backdrop.backgroundColor = nil
        }
        if backdrop.isOpaque {
            backdrop.isOpaque = false
        }

        let currentScale = (backdrop.value(forKey: "scale") as? NSNumber)?.doubleValue
        if currentScale == nil || abs(currentScale! - Double(captureScale)) > 0.001 {
            backdrop.setValue(captureScale, forKey: "scale")
        }

        let currentGroup = backdrop.value(forKey: "groupName") as? String
        if currentGroup != backdropGroupID {
            backdrop.setValue(backdropGroupID, forKey: "groupName")
        }

        guard let existingFilters = backdrop.filters else { return }
        let keptFilters = existingFilters.filter { filter in
            let desc = String(describing: filter).lowercased()
            return desc.contains("blur") || desc.contains("saturate")
        }

        var needsFilterUpdate = keptFilters.count != existingFilters.count
        for filter in keptFilters {
            guard let filterObject = filter as? NSObject else { continue }
            let desc = String(describing: filter).lowercased()
            if desc.contains("blur") {
                let currentRadius = (filterObject.value(forKey: "inputRadius") as? NSNumber)?.doubleValue
                if currentRadius == nil || abs(currentRadius! - Double(blurRadius)) > 0.01 {
                    filterObject.setValue(NSNumber(value: Double(blurRadius)), forKey: "inputRadius")
                    needsFilterUpdate = true
                }
                let currentNormalize = (filterObject.value(forKey: "inputNormalizeEdges") as? NSNumber)?.boolValue
                if currentNormalize != true {
                    filterObject.setValue(NSNumber(value: true), forKey: "inputNormalizeEdges")
                    needsFilterUpdate = true
                }
            } else if desc.contains("saturate") {
                let targetSaturation = isLightStandard ? 1.25 : 1.75
                let currentAmount = (filterObject.value(forKey: "inputAmount") as? NSNumber)?.doubleValue
                if currentAmount == nil || abs(currentAmount! - targetSaturation) > 0.01 {
                    filterObject.setValue(NSNumber(value: targetSaturation), forKey: "inputAmount")
                    needsFilterUpdate = true
                }
            }
        }

        if needsFilterUpdate {
            backdrop.filters = keptFilters
        }
    }
}

@available(iOS 26.0, *)
@MainActor
private final class AmbientTabDisplayLinkProxy: NSObject {
    weak var control: AmbientTabSegmentedControl?

    init(control: AmbientTabSegmentedControl) {
        self.control = control
    }

    @objc func tick(_ link: CADisplayLink) {
        guard let control else {
            link.invalidate()
            return
        }
        control.updateIconMasks()
    }
}

// MARK: - Live System UITabBar Hiding & Geometry Bridge

/// Bridges the hosting `UITabBarController` so the underlying system `UITabBar` stays in layout
/// (preserving native bottom safe-area insets) while remaining visually hidden (`alpha = 0`,
/// non-interactive, hidden from VoiceOver), and reports live floating capsule platter metrics.
public struct AmbientSystemTabBarBridge<Selection: Hashable & Sendable>: UIViewControllerRepresentable {
    public let selectedTab: Selection
    public let controller: AmbientGlassTabBarController<Selection>

    public init(
        selectedTab: Selection,
        controller: AmbientGlassTabBarController<Selection>
    ) {
        self.selectedTab = selectedTab
        self.controller = controller
    }

    public func makeUIViewController(context: Context) -> BridgeViewController {
        let vc = BridgeViewController()
        vc.controller = controller
        return vc
    }

    public func updateUIViewController(_ uiViewController: BridgeViewController, context: Context) {
        uiViewController.controller = controller
        uiViewController.syncWithTabBarController()
    }

    public final class BridgeViewController: UIViewController {
        weak var controller: AmbientGlassTabBarController<Selection>?

        private weak var observedTabBarController: UITabBarController?
        private weak var observedTabBar: UITabBar?
        private weak var observedPlatter: UIView?
        private var observations: [NSKeyValueObservation] = []
        private var isApplyingVisibility = false

        public override func viewDidLoad() {
            super.viewDidLoad()
            view.isHidden = true
            view.isUserInteractionEnabled = false
        }

        public override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            syncWithTabBarController()
            DispatchQueue.main.async { [weak self] in
                self?.syncWithTabBarController()
            }
        }

        public override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            syncWithTabBarController()
        }

        deinit {
            observations.removeAll()
        }

        func syncWithTabBarController() {
            guard let tbc = resolveTabBarController() else { return }
            let tb = tbc.tabBar
            let platter = resolvePlatterView(in: tb)

            if observedTabBarController !== tbc || observedTabBar !== tb || observedPlatter !== platter {
                installObservers(tabBarController: tbc, tabBar: tb, platter: platter)
            }

            applyHiddenState(to: tb)
            measureAndReport(tabBarController: tbc, tabBar: tb, platter: platter)
        }

        private func resolveTabBarController() -> UITabBarController? {
            if let existing = observedTabBarController, existing.view.window != nil {
                return existing
            }
            if let direct = tabBarController {
                return direct
            }
            guard let root = view.window?.rootViewController else { return nil }
            return findTabBarController(from: root)
        }

        private func findTabBarController(from vc: UIViewController) -> UITabBarController? {
            if let tbc = vc as? UITabBarController {
                return tbc
            }
            for child in vc.children {
                if let found = findTabBarController(from: child) {
                    return found
                }
            }
            if let presented = vc.presentedViewController,
               let found = findTabBarController(from: presented) {
                return found
            }
            return nil
        }

        private func resolvePlatterView(in tabBar: UITabBar) -> UIView? {
            if let floatingCapsule = tabBar.subviews.first(where: {
                $0.bounds.width > tabBar.bounds.width * 0.5
                    && $0.bounds.width < tabBar.bounds.width - 4
                    && $0.bounds.height >= 44
                    && $0.bounds.height <= tabBar.bounds.height
            }) {
                return floatingCapsule
            }
            return tabBar.subviews.first(where: {
                $0.bounds.width > tabBar.bounds.width * 0.5
                    && $0.bounds.height >= 40
                    && $0.bounds.height <= tabBar.bounds.height
            })
        }

        private func installObservers(
            tabBarController: UITabBarController,
            tabBar: UITabBar,
            platter: UIView?
        ) {
            observations.removeAll()
            observedTabBarController = tabBarController
            observedTabBar = tabBar
            observedPlatter = platter

            let scheduleSync: @Sendable () -> Void = { [weak self] in
                Task { @MainActor [weak self] in
                    self?.syncWithTabBarController()
                }
            }

            observations.append(tabBar.observe(\.frame, options: [.new]) { _, _ in scheduleSync() })
            observations.append(tabBar.observe(\.bounds, options: [.new]) { _, _ in scheduleSync() })
            observations.append(tabBar.observe(\.center, options: [.new]) { _, _ in scheduleSync() })
            observations.append(tabBar.observe(\.alpha, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    guard let self, !self.isApplyingVisibility, let tb = self.observedTabBar else { return }
                    self.applyHiddenState(to: tb)
                }
            })

            if let platter {
                observations.append(platter.observe(\.frame, options: [.new]) { _, _ in scheduleSync() })
                observations.append(platter.observe(\.bounds, options: [.new]) { _, _ in scheduleSync() })
                observations.append(platter.observe(\.center, options: [.new]) { _, _ in scheduleSync() })
            }
        }

        private func applyHiddenState(to tabBar: UITabBar) {
            isApplyingVisibility = true
            defer { isApplyingVisibility = false }

            if tabBar.alpha != 0 {
                tabBar.alpha = 0
            }
            if tabBar.isUserInteractionEnabled {
                tabBar.isUserInteractionEnabled = false
            }
            if !tabBar.accessibilityElementsHidden {
                tabBar.accessibilityElementsHidden = true
            }
        }

        private func measureAndReport(
            tabBarController: UITabBarController,
            tabBar: UITabBar,
            platter: UIView?
        ) {
            guard let controller else { return }
            let hostView = tabBarController.view!
            let hostSize = hostView.bounds.size
            guard hostSize.width > 0, hostSize.height > 0, tabBar.bounds.width > 0, tabBar.bounds.height > 0 else {
                return
            }

            if let platter = platter ?? resolvePlatterView(in: tabBar) {
                let rect = platter.convert(platter.bounds, to: hostView)
                if rect.width > 100,
                   rect.height >= 44,
                   rect.height <= 90,
                   rect.maxY <= hostSize.height + 1 {
                    let measured = AmbientTabBarLayoutMetrics(
                        leadingInset: max(0, rect.minX),
                        trailingInset: max(0, hostSize.width - rect.maxX),
                        bottomInset: max(0, hostSize.height - rect.maxY),
                        height: rect.height,
                        tabBarTotalHeight: tabBar.bounds.height,
                        isMeasured: true
                    )
                    controller.updateMetrics(measured)
                    return
                }
            }

            let barRect = tabBar.convert(tabBar.bounds, to: hostView)
            let capsuleHeight: CGFloat = min(62, max(49, barRect.height))
            let bottomInset = max(8, hostSize.height - (barRect.minY + capsuleHeight))
            let measured = AmbientTabBarLayoutMetrics(
                leadingInset: 21,
                trailingInset: 21,
                bottomInset: bottomInset,
                height: capsuleHeight,
                tabBarTotalHeight: barRect.height,
                isMeasured: true
            )
            controller.updateMetrics(measured)
        }
    }
}
#endif

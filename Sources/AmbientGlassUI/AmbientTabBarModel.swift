import CoreGraphics
import Foundation
import SwiftUI

// MARK: - Tab Bar Style & Surface Policy

/// Floating Liquid Glass tab bar appearance variants provided by `AmbientGlassUI`.
public enum AmbientGlassTabBarStyle: String, CaseIterable, Identifiable, Sendable, Equatable {
    /// Floating capsule rendered with `UIGlassEffect(style: .clear)` and no tint.
    case clear
    /// Floating capsule rendered with `UIGlassEffect(style: .clear)` and a `0.36` black tint.
    case dimmed

    public var id: String { rawValue }
}

/// Resolved visual backing policy for `AmbientGlassTabBar`, respecting the Liquid Glass toggle
/// and the system Reduce Transparency accessibility setting.
public enum AmbientGlassTabBarSurfaceStyle: Equatable, Sendable {
    /// Native clear Liquid Glass capsule (`UIGlassEffect(style: .clear)`).
    case clearGlass
    /// Native dimmed Liquid Glass capsule (`UIGlassEffect(style: .clear)` with `Color.black.opacity(0.36)` tint).
    case dimmedGlass
    /// Flat smoked non-glass fill matching ambient cards and list rows when Liquid Glass is disabled.
    case flatSmokedFallback
    /// Native grouped surface fill when Liquid Glass is disabled on the standard theme.
    case standardFallback
    /// High-contrast opaque fill when Reduce Transparency is active.
    case reducedTransparencyFallback

    public static func resolve(
        style: AmbientGlassTabBarStyle,
        isAmbientTheme: Bool,
        isLiquidGlassEnabled: Bool,
        reduceTransparency: Bool
    ) -> Self {
        if reduceTransparency {
            return .reducedTransparencyFallback
        }
        guard isLiquidGlassEnabled else {
            return isAmbientTheme ? .flatSmokedFallback : .standardFallback
        }
        switch style {
        case .clear:
            return .clearGlass
        case .dimmed:
            return .dimmedGlass
        }
    }
}

// MARK: - Tab Item Descriptor

/// Platform-neutral symbol weight for active tab bar icons.
public enum AmbientTabSymbolWeight: Equatable, Sendable {
    case semibold
    case bold

    public var fontWeight: Font.Weight {
        switch self {
        case .semibold: return .semibold
        case .bold: return .bold
        }
    }
}

/// Declarative tab descriptor supplied by host applications to `AmbientGlassTabBar`.
public struct AmbientGlassTabItem<ID: Hashable & Sendable>: Identifiable, Equatable, Sendable {
    public let id: ID
    public let accessibilityLabel: String
    public let inactiveSystemImage: String
    public let activeSystemImage: String
    public let activeWeight: AmbientTabSymbolWeight

    public init(
        id: ID,
        accessibilityLabel: String,
        inactiveSystemImage: String,
        activeSystemImage: String? = nil,
        activeWeight: AmbientTabSymbolWeight = .semibold
    ) {
        self.id = id
        self.accessibilityLabel = accessibilityLabel
        self.inactiveSystemImage = inactiveSystemImage
        self.activeSystemImage = activeSystemImage ?? inactiveSystemImage
        self.activeWeight = activeWeight
    }
}

// MARK: - Layout Metrics

/// Live geometry of the native iOS `UITabBar` floating capsule platter measured in
/// `UITabBarController.view` coordinates so `AmbientGlassTabBar` aligns across devices,
/// safe-area insets, and orientations.
public struct AmbientTabBarLayoutMetrics: Equatable, Sendable {
    public var leadingInset: CGFloat
    public var trailingInset: CGFloat
    public var bottomInset: CGFloat
    public var height: CGFloat
    public var tabBarTotalHeight: CGFloat
    public var isMeasured: Bool

    public init(
        leadingInset: CGFloat,
        trailingInset: CGFloat,
        bottomInset: CGFloat,
        height: CGFloat,
        tabBarTotalHeight: CGFloat,
        isMeasured: Bool
    ) {
        self.leadingInset = leadingInset
        self.trailingInset = trailingInset
        self.bottomInset = bottomInset
        self.height = height
        self.tabBarTotalHeight = tabBarTotalHeight
        self.isMeasured = isMeasured
    }

    /// Verified native iOS floating capsule defaults (`21pt` leading/trailing/bottom, `62pt` capsule height,
    /// `83pt` total `UITabBar` height) used on the initial frame before UIKit reports live layout metrics.
    public static let fallback = AmbientTabBarLayoutMetrics(
        leadingInset: 21,
        trailingInset: 21,
        bottomInset: 21,
        height: 62,
        tabBarTotalHeight: 83,
        isMeasured: false
    )

    public func isApproximatelyEqual(to other: Self, tolerance: CGFloat = 0.25) -> Bool {
        abs(leadingInset - other.leadingInset) <= tolerance
            && abs(trailingInset - other.trailingInset) <= tolerance
            && abs(bottomInset - other.bottomInset) <= tolerance
            && abs(height - other.height) <= tolerance
            && abs(tabBarTotalHeight - other.tabBarTotalHeight) <= tolerance
            && isMeasured == other.isMeasured
    }
}

// MARK: - Scroll Collapse State Machine

/// Pure directional scroll-collapse state machine for `AmbientGlassTabBar`.
/// Collapses into a leading circular button on intentional downward scrolling and expands
/// on upward scrolling, near the top edge, or via explicit tap/context reset.
public struct AmbientTabBarScrollCollapseTracker: Equatable, Sendable {
    public var collapseScrollDistance: Double
    public var expandScrollDistance: Double
    public var topAlwaysExpandedOffset: Double
    public var minimumOffsetToCollapse: Double
    public var minimumScrollableRange: Double

    public private(set) var isCollapsed: Bool = false

    private var lastOffsetY: Double?
    private var downwardAccumulator: Double = 0
    private var upwardAccumulator: Double = 0

    public init(
        collapseScrollDistance: Double = 28,
        expandScrollDistance: Double = 18,
        topAlwaysExpandedOffset: Double = 12,
        minimumOffsetToCollapse: Double = 24,
        minimumScrollableRange: Double = 48
    ) {
        self.collapseScrollDistance = collapseScrollDistance
        self.expandScrollDistance = expandScrollDistance
        self.topAlwaysExpandedOffset = topAlwaysExpandedOffset
        self.minimumOffsetToCollapse = minimumOffsetToCollapse
        self.minimumScrollableRange = minimumScrollableRange
    }

    /// Processes a scroll geometry sample (`offsetY = contentOffset.y + contentInsets.top`,
    /// `maxOffsetY` = total scrollable vertical distance). Returns the resulting `isCollapsed` state.
    @discardableResult
    public mutating func handleScroll(
        offsetY: Double,
        maxOffsetY: Double,
        isUserScrolling: Bool
    ) -> Bool {
        if offsetY <= topAlwaysExpandedOffset {
            isCollapsed = false
            downwardAccumulator = 0
            upwardAccumulator = 0
            lastOffsetY = offsetY
            return false
        }

        if maxOffsetY < minimumScrollableRange {
            isCollapsed = false
            downwardAccumulator = 0
            upwardAccumulator = 0
            lastOffsetY = offsetY
            return false
        }

        guard let previousOffsetY = lastOffsetY else {
            lastOffsetY = offsetY
            return isCollapsed
        }

        let delta = offsetY - previousOffsetY
        lastOffsetY = offsetY

        guard isUserScrolling else {
            return isCollapsed
        }

        guard abs(delta) >= 0.5 else {
            return isCollapsed
        }

        if delta > 0 {
            downwardAccumulator += delta
            upwardAccumulator = 0
            if !isCollapsed,
               offsetY >= minimumOffsetToCollapse,
               downwardAccumulator >= collapseScrollDistance {
                isCollapsed = true
                downwardAccumulator = 0
            }
        } else {
            // Ignore bottom rubber-band bounce-back so reaching the end of a list does not
            // unexpectedly pop the collapsed tab bar back open.
            guard previousOffsetY <= maxOffsetY - 2 else {
                return isCollapsed
            }
            upwardAccumulator += -delta
            downwardAccumulator = 0
            if isCollapsed, upwardAccumulator >= expandScrollDistance {
                isCollapsed = false
                upwardAccumulator = 0
            }
        }

        return isCollapsed
    }

    /// Explicitly expands the tab bar (e.g. when tapping the collapsed circular button).
    public mutating func expand() {
        isCollapsed = false
        downwardAccumulator = 0
        upwardAccumulator = 0
    }

    /// Resets scroll tracking and expands the tab bar when switching tabs or contexts.
    public mutating func resetForContextChange() {
        isCollapsed = false
        lastOffsetY = nil
        downwardAccumulator = 0
        upwardAccumulator = 0
    }
}

// MARK: - Geometry & Physics Math

/// Pure horizontal geometry math for the fallback draggable selection pill across tabs.
public enum AmbientTabBarPillScrubMath {
    /// Width of one equal tab slot inside the inner padded tab row.
    public static func slotWidth(rowWidth: Double, tabCount: Int) -> Double {
        guard tabCount > 0, rowWidth > 0 else { return 0 }
        return rowWidth / Double(tabCount)
    }

    /// Resting horizontal center X of the pill for `tabIndex` inside the inner padded tab row.
    public static func slotCenterX(tabIndex: Int, rowWidth: Double, tabCount: Int) -> Double {
        guard tabCount > 0, rowWidth > 0 else { return 0 }
        let clampedIndex = min(max(tabIndex, 0), tabCount - 1)
        let width = slotWidth(rowWidth: rowWidth, tabCount: tabCount)
        return width * (Double(clampedIndex) + 0.5)
    }

    /// Clamps a raw finger/pill center X into `[halfSlot, rowWidth - halfSlot]` with gentle
    /// rubber-band resistance beyond the leading and trailing capsule edges.
    public static func clampedPillCenterX(
        rawX: Double,
        rowWidth: Double,
        tabCount: Int,
        maxOvershoot: Double = 6
    ) -> Double {
        guard tabCount > 0, rowWidth > 0 else { return 0 }
        let halfSlot = slotWidth(rowWidth: rowWidth, tabCount: tabCount) * 0.5
        let minCenter = halfSlot
        let maxCenter = max(minCenter, rowWidth - halfSlot)

        if rawX < minCenter {
            let excess = minCenter - rawX
            let damped = maxOvershoot * (1 - exp(-excess / max(1, maxOvershoot * 3)))
            return minCenter - damped
        }
        if rawX > maxCenter {
            let excess = rawX - maxCenter
            let damped = maxOvershoot * (1 - exp(-excess / max(1, maxOvershoot * 3)))
            return maxCenter + damped
        }
        return rawX
    }

    /// Resolves which tab index `[0 ..< tabCount]` corresponds to a horizontal position `x`.
    public static func tabIndex(forX x: Double, rowWidth: Double, tabCount: Int) -> Int {
        guard tabCount > 0, rowWidth > 0 else { return 0 }
        let width = slotWidth(rowWidth: rowWidth, tabCount: tabCount)
        let rawIndex = Int(floor(x / width))
        return min(max(rawIndex, 0), tabCount - 1)
    }
}

/// Pure vertical alignment math so a floating action button slides down onto the exact
/// vertical centerline of the collapsed circular tab bar button when scrolled down.
public enum AmbientTabBarFABAlignmentMath {
    public static func collapsedDropOffset(
        tabBarTotalHeight: Double,
        platterBottomInset: Double,
        platterHeight: Double,
        fabHeight: Double,
        expandedBottomPadding: Double = 14
    ) -> Double {
        let platterCenterFromTabBarTop = tabBarTotalHeight - platterBottomInset - (platterHeight * 0.5)
        let expandedFabCenterAboveTabBarTop = expandedBottomPadding + (fabHeight * 0.5)
        return max(0, platterCenterFromTabBarTop + expandedFabCenterAboveTabBarTop)
    }
}

/// Area-preserving liquid droplet deformation math driven by horizontal scrub velocity.
public enum AmbientTabBarLensPhysicsMath {
    public struct Deformation: Equatable, Sendable {
        public let scaleX: Double
        public let scaleY: Double

        public init(scaleX: Double, scaleY: Double) {
            self.scaleX = scaleX
            self.scaleY = scaleY
        }

        public static let identity = Deformation(scaleX: 1.0, scaleY: 1.0)
    }

    public static func deformation(forHorizontalVelocity velocityX: Double) -> Deformation {
        let speed = min(abs(velocityX), 1800)
        guard speed > 20 else { return .identity }
        let normalized = (speed - 20) / 1780.0
        let stretchX = 1.0 + 0.14 * normalized
        let squashY = 1.0 / sqrt(stretchX)
        return Deformation(scaleX: stretchX, scaleY: squashY)
    }
}

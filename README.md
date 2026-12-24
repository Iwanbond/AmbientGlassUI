# AmbientGlassUI

A lightweight SwiftUI design system package for iOS and macOS featuring balanced dark ambient-gradient canvases, native Liquid Glass surfaces (iOS 26+ / macOS 26+ with graceful fallbacks), calibrated high-contrast text and chart tokens, semantic multicolor list icons, and unified native **SF Pro** typography.

## Highlights

- **6 built-in themes** (`AmbientTheme`):
  - **Standard** — leaves the host app's native system appearance untouched.
  - **Cobalt** (`#060912 → #091124 → #0D204D → #163B94 → #2153B8`)
  - **Emerald** (`#060B0C → #081619 → #0B2C33 → #0F4D55 → #156E6B`)
  - **Indigo** (`#080610 → #100C24 → #1D154B → #332178 → #4B3899`)
  - **Slate** (`#080A0F → #0E131D → #18202E → #242F40 → #313F54`)
  - **Amber Wood** (`#0A0705 → #170F09 → #2D1A0C → #4E2B10 → #754218`)
- **Native Liquid Glass with performance in mind**:
  - Uses `.glassEffect(.clear / .regular, in:)` and `GlassEffectContainer` (`AmbientGlassContainer`) on iOS 26+ / macOS 26+.
  - Avoids offscreen `.shadow` passes over translucent glass and avoids nested glass inside cards.
  - **Native iOS/macOS controls without wireframe borders**: `ambientCapsuleAction(tint:)` uses native SwiftUI `.buttonStyle(.bordered)` + `.buttonBorderShape(.capsule)` with calibrated semantic tinting rather than custom `Capsule().fill(...)` + `strokeBorder(...)` wireframes. Pills, badges (`AmbientBadge`), chips, and input fields (`ambientInputField()`) likewise avoid decorative `strokeBorder` outlines — use native `.bordered`, `.borderedProminent`, or floating `.glass` styles across apps.
  - Includes an opt-out Liquid Glass toggle (`AmbientLiquidGlassToggle` / `@Environment(\.isLiquidGlassEnabled)`, enabled by default and persisted via `@AppStorage`). When turned off, `ambientGlassCard`, `ambientFloatingGlass`, and `AmbientGlassContainer` render clean flat smoked fills (`listRowFillColor`, matching list sections) without `.glassEffect`, `.ultraThinMaterial`, `GlassEffectContainer`, or white hairline borders.
  - Automatically falls back to lightweight frosted surfaces when `accessibilityReduceTransparency` is enabled or on iOS 18–25 / macOS 15.
- **Unified native SF Pro typography**:
  - Pure system SF Pro Dynamic Type scale (`theme.font(_:weight:)`) and tabular monospaced digits (`theme.numericFont(_:weight:)` / `.ambientNumericFont(_:weight:)`) across all themes, with zero font-family mismatch against system controls.
- **Native dropdown picker with gradient circle swatches**:
  - `AmbientThemePicker` renders cached circular gradient swatches directly inside native iOS/macOS `Picker` menus.
- **Ready-to-use UI primitives**:
  - `AmbientCard`, `AmbientRow` + `AmbientIconRole`, `AmbientBadge`, `AmbientStatusDot`, `ambientInputField()`, `AmbientEmptyState`, `AmbientFlowRow`, `ambientSheetChrome()`.
- **Responsive Multi-Page Chart Pager (`AmbientChartPager`)**:
  - Combines inner horizontal Swift Charts scrolling (`chartScrollableAxes`) with outer Photos-style screen-edge card swiping (`AmbientScreenEdgeSlide`).
  - Automatic gesture conflict arbitration (inner chart scroll vs bar scrubbing vs card swipe) with rubber-band edge resistance, spring velocity settling, and `@GestureState` cancel recovery.
  - Dynamic container width measurement, smooth cross-page height interpolation (`AmbientChartHeightInterpolator`), and adaptive X-axis label striding (`AmbientChartPagerMath.axisLabelDates`).
- **Built-in localization**: English (`en`) and Russian (`ru`) bundled in `Bundle.module`.

## Requirements

- iOS 18.0+ (native Liquid Glass activates automatically on iOS 26.0+)
- macOS 15.0+ (native Liquid Glass activates automatically on macOS 26.0+)
- Swift 6.0+ toolchain

## Installation

Add `AmbientGlassUI` via Swift Package Manager in Xcode (**File → Add Package Dependencies…**) or in `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/Jhonkob23/AmbientGlassUI.git", from: "1.0.0")
]
```

Then add `"AmbientGlassUI"` to your target's dependencies.

## Quick Start

### 1. Attach `.ambientGlassRoot()` at your app root

```swift
import SwiftUI
import AmbientGlassUI

@main
struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .ambientGlassRoot()
        }
    }
}
```

### 2. Add the native theme picker and Liquid Glass toggle to Settings

```swift
List {
    Section("Display") {
        AmbientThemePicker()
        AmbientLiquidGlassToggle()
    }
    .ambientListRowBackground()
}
.listStyle(.insetGrouped)
.ambientInsetGroupedList()
.ambientPageBackground()
```

### 3. Build glass card screens

```swift
struct OverviewScreen: View {
    @Environment(\.ambientTheme) private var theme
    @State private var query = ""

    var body: some View {
        ScrollView {
            AmbientGlassContainer(spacing: 16) {
                LazyVStack(alignment: .leading, spacing: 16) {
                    AmbientCard(title: "Overview", trailing: "Live") {
                        HStack {
                            AmbientStatusDot(tone: .positive)
                            Text("All systems operational")
                                .font(theme.font(.headline, weight: .semibold))
                            Spacer()
                            AmbientBadge("Active", tone: .positive)
                        }

                        TextField("Search…", text: $query)
                            .ambientInputField()

                        AmbientFlowRow(spacing: 8, alignment: .trailing) {
                            Button("Edit") {}
                                .ambientCapsuleAction()
                            Button("Restart") {}
                                .ambientCapsuleAction(tint: .yellow)
                            Button("Stop") {}
                                .ambientCapsuleAction(tint: .red)
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
                .padding(16)
            }
        }
        .ambientPageBackground()
    }
}
```

### 4. Semantic multicolor rows in `List`

```swift
List {
    Section("Controls") {
        AmbientRow("Connectivity", subtitle: "Wi-Fi & Ethernet", icon: "wifi", role: .connectivity)
        AmbientRow("Security", subtitle: "Keys & encryption", icon: "lock.shield", role: .security)
        AmbientRow("Routing", subtitle: "Traffic policies", icon: "arrow.triangle.branch", role: .routing)
        AmbientRow("Hints", subtitle: "Tips & guidance", icon: "lightbulb", role: .hint)
    }
    .ambientListRowBackground()
}
.listStyle(.insetGrouped)
.ambientInsetGroupedList()
.ambientPageBackground()
```

### 5. Modal sheets

```swift
.sheet(isPresented: $showEditor) {
    NavigationStack {
        EditorView()
            .ambientSheetChrome()
    }
}
```

## License

- **AmbientGlassUI** source code is released under the [MIT License](LICENSE).
- The bundled **Manrope** font (`Sources/AmbientGlassUI/Resources/Fonts/Manrope.ttf`) is licensed under the [SIL Open Font License 1.1](Sources/AmbientGlassUI/Resources/Fonts/OFL.txt).

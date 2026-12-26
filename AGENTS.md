# AGENTS.md — AmbientGlassUI

## Git & Security Rules
- Public repository: keep commit messages, code comments, and documentation in English.
- Before every push, review `git diff` to ensure zero secrets, tokens, personal data, or local filesystem paths are committed.
- Never use `--force` pushes or rewrite published history.
- Always run `swift test` and verify all tests pass before committing or pushing.

## UI & Controls Rules (Strict)
- **No custom wireframe buttons, FABs, chips, or pills**: Strictly forbidden to build custom buttons, floating action buttons (FABs), filter chips, pills, badges, or input fields with wireframe `strokeBorder` outlines over translucent or muddy multi-layer fills (e.g., `Capsule().fill(...)` + `strokeBorder(...)`, or custom `Circle().fill`/`strokeBorder` inside a button label on top of `.glass` / `.glassEffect`).
- **Native iOS/macOS button styles only**: Every interactive button, filter chip, pill, and FAB must use clean native SwiftUI styles:
  - Inside glass cards (`AmbientCard` / `.ambientGlassCard()`): use `.ambientCapsuleAction(tint:)` (solid semantic fill via native `.buttonStyle(.borderedProminent)` + `.buttonBorderShape(.capsule)` with crisp white text) for action buttons, `.ambientChoiceChip(isSelected:tint:)` for selectable filter/choice chips, and `.ambientSolidBadge(color:)` / `AmbientBadge` for high-contrast pill badges. Never nest `.buttonStyle(.glass)` / `.glassEffect` inside glass cards.
  - Floating controls outside cards (such as circular FABs): use native `.buttonStyle(.glass)` or `.buttonStyle(.glassProminent)` with `.buttonBorderShape(.circle)` / `.buttonBorderShape(.capsule)` (and native `.buttonStyle(.borderedProminent)` fallback when Liquid Glass is disabled or Reduce Transparency is active) with a plain SF Symbol or text label inside — never wrap an extra filled/stroked shape inside the label, so the entire control animates cohesively on press.
- **No decorative `strokeBorder` on small controls**: Keep specular glass borders strictly confined to glass card and floating panel containers (`AmbientGlassCardModifier` / `AmbientFloatingGlassModifier`) when Liquid Glass or Reduce Transparency is active; never add `strokeBorder` to buttons, badges (`AmbientBadge`), chips, pills, or input fields (`ambientInputField()`).
- **Preserve the card system & Liquid Glass toggle**: Keep `AmbientGlassSurfaceMode` (`standard`, `flatSmoked`, `reducedTransparency`, `liquidGlass`) and `AmbientLiquidGlassToggle` intact with unit test coverage.
- **120 Hz Liquid Glass pagers and expanding cards (strict)**:
  - Never animate or change `frame(height:)` / `CGSize` directly on a view carrying `.glassEffect(...)` during interactive swipes or scrolls (changing size forces Metal to rebuild the glass refraction lens every frame and drops ProMotion frame rate). Keep the glass card at its constant full height and perform any height reveal or rounded clipping strictly outside `.ambientGlassCard()`.
  - Never toggle `.glassEffect` between `.identity` and `.clear`/`.regular` on the first pixel of a drag; keep the settled card and its immediate neighbor pager pages warm without mid-gesture glass activation spikes.
  - Keep horizontal swipe pagers outside `AmbientGlassContainer` / `GlassEffectContainer`, and freeze live chart telemetry updates while scrolling or swiping (`.onScrollPhaseChange` / gesture state).
- **Modal sheets & multi-step sheets**:
  - Paint `AmbientBackgroundView(theme: theme).ignoresSafeArea()` (or `Color(uiColor: .systemGroupedBackground).ignoresSafeArea()` in `.standard`) as the first layer of the sheet's root `ZStack` — do not wrap dynamic multi-step sheets in `NavigationStack` or rely solely on `.presentationBackground`, which can lag behind detent height changes.
  - Let the system manage sheet corner radius (do not hardcode `.presentationCornerRadius(32)`), and blur the presenter backdrop behind sheets by `AmbientSheetBackdrop.blurRadius` (`4.5 pt`).
  - Drive compact sheet `.presentationDetents` synchronously from the active step/keyboard state rather than asynchronously from `onGeometryChange` (keep adjacent steps with similar heights on the same detent so top-bar symbol morphing stays 120 Hz).
  - Place multi-step sheet actions in the top header bar as circular controls (`AmbientSheetMotion.topBarButtonDiameter`, `40 pt`) using `.contentTransition(.symbolEffect(.replace))`: left translucent red glass button (`.ambientBackGlassCircleButton()`, `xmark` ↔ `chevron.left`), right solid semantic `.borderedProminent` `.circle` button (`checkmark` for keyboard dismiss / save ↔ `arrow.right` for next step).
  - Animate step cards inside `AmbientGlassContainer` with `.ambientStepCardTransition()` and `AmbientSheetMotion.stepAnimation`, while disabling animation on step header text (`.transaction { $0.animation = nil }`) to prevent title crossfade ghosting.

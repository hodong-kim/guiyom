# Label Presentation Roadmap

## Current Checkpoint

- Status: **LB-01 and LB-02 complete** as of 2026-09-21.
- LB-01 remains the bounded application-name typography/alignment slice. LB-02 adds
  only whole-text foreground and Boolean underline to the same plain, non-interactive
  Label.
- The current public presentation surface is `set_font_size`, `set_font_weight`,
  `set_text_color`, `set_underline`, `set_wrap_mode`,
  `Horizontal_Alignment (Leading, Center, Trailing)`, and
  `set_horizontal_alignment`. Label still has no markup, span/range, URI, callback,
  hover, pressed, focus, visited, or hyperlink semantics.
- Label construction and `set_wrap_mode` accept the existing `Text_Layout`
  wrap request. `Word` remains the default; `None` disables soft wrapping but
  preserves explicit line breaks. It is not single-line normalization or an
  ellipsis API. Ordinary and Prepared paths use the same retained request;
  a changed request invalidates measured presentation, while an equal request
  is a no-op. The bounded C3e correction's runtime qualification is owned by
  the [default UI density checkpoint](default-ui-density.md#current-checkpoint),
  not the historical LB-01/LB-02 test results below.
- Foreground/underline mutation is O(1), equal values are no-ops, and only paint is
  scheduled. Text resource regeneration stays lazy. Underline is lowered through
  `Guiyom.Text_Layout` into the provider-native paragraph; Label emits no independent
  underline render command.
- DCTR remains unchanged. LCBS owns only bounded Label presentation state. EBRA still
  receives the retained immutable paragraph resource plus existing draw coordinates.
- The focused Linux debug harness executes `Tests.Label_Presentation` and
  `Tests.Text_Layout_Skia_Provider`: **2/2 suites, 13 cases, 94/94 assertions PASS**.
  Coverage includes explicit/default Theme foreground, Boolean underline, unchanged
  intrinsic geometry, injected paragraph recompute failure/retry, Skia native
  decoration lowering, and 100,000 bounded presentation mutations.
- Changed production and focused-test units compile warning-as-error in both debug and
  release profiles. The Skia C++ bridge also compiles in both profiles; only the
  repository's already-allowed Skia header `clang::reinitializes` compatibility
  warnings are emitted.
- `rake verify-ada-sdk-interface`, `rake verify-theme-boundaries`, and
  `git diff --check` pass.
- Canonical `rake test-build` still stops before Guiyom compilation at the protected
  `third-party/skia/out/.../args.gn` write boundary; no ownership/permission workaround
  was taken. The historical `Text_Field` and `Text_Editor` Clair String
  compatibility gaps are both closed by the shared implementation-only validated
  UTF-8 storage adapter; the direct full debug test graph now links successfully.
- Label presentation work is complete for the current consumer. Generic
  [Hyperlink](hyperlink.md) HL-01 and [Dialog / About Dialog](about-dialog.md) AD-03
  implementation are complete; the consumer resume is AD-03 native visual acceptance.
  Do not reopen Label interaction or add markup/rich-text machinery for that work.

## LB-01. Minimal Label Typography And Horizontal Alignment

### Goal

Expose only the Label presentation controls demonstrated by the Nimf consumer while
preserving Theme inheritance, text scaling, bounded work, and existing DCTR/LCBS/EBRA
authority:

```ada
procedure set_font_size
  (self : in out Object;
   size : Guiyom.Coord);

procedure set_font_weight
  (self   : in out Object;
   weight : Guiyom.Fonts.Weight);

type Horizontal_Alignment is (Leading, Center, Trailing);

procedure set_horizontal_alignment
  (self      : in out Object;
   alignment : Horizontal_Alignment);
```

The default Label remains behaviorally unchanged: it inherits the complete Theme
`default_font` and uses `Leading` horizontal alignment.

### Typography Contract

A Label does not own a complete replacement `Fonts.Description`. It owns only two
optional LCBS override values: logical font size and font weight. The effective font is
derived in this exact order:

```text
Theme typography.default_font
-> apply present Label size/weight overrides
-> apply the current Surface text scale
-> configure the existing Text_Layout
```

Consequences:

- family, style, stretch, and every non-overridden field continue to follow Theme
  changes;
- a size override is a positive logical typography size before text scaling;
- a weight override uses the existing backend-neutral `Guiyom.Fonts.Weight` values;
- Theme revision or text-scale changes rebuild/reconfigure through the existing exact
  Text Layout factory ownership path;
- no physical-pixel font size is stored in Label state.

`set_font_size` rejects non-positive input before authoritative state changes.
Changed size or weight commits one bounded value under the exact Widget LCBS boundary,
invalidates the Label Theme/layout cache, releases LCBS, and then schedules ordinary
layout invalidation. Repeating the same explicit override is a strict no-op.

LB-01 intentionally did not add a whole-font setter, family/style/stretch override,
foreground override, rich-text spans, underline, hyperlink behavior, or a typography
style object. The later concrete Nimf hyperlink consumer activates only whole-text
foreground and underline in LB-02 below; interaction and URI semantics remain outside
Label.

### Horizontal Alignment Contract

`Horizontal_Alignment` is allocation alignment, not Unicode paragraph direction.
It positions the already-shaped paragraph inside the Label's committed logical width.

Only positive unused width is distributed:

```text
surplus = max(0, Label width - paragraph width)

Leading  -> x = 0
Center   -> x = surplus / 2
Trailing -> x = surplus
```

When a parent forces the Label narrower than the paragraph, all three modes keep
`x = 0`; alignment never manufactures a negative origin that unexpectedly clips the
text start. Vertical placement remains the existing centered behavior.

Alignment does not affect intrinsic measurement or Text Layout construction. A changed
alignment commits one enum value under Label LCBS and schedules repaint only. Repeating
the same value schedules no work.

### DCTR / LCBS / EBRA And Resource Bounds

- DCTR is unchanged; Label presentation state never enters a transport queue.
- LCBS owns the two optional typography overrides and horizontal alignment with the
  existing Widget lifetime/lock protocol.
- EBRA remains unchanged. Rendering receives only the existing retained immutable
  paragraph resource plus logical draw coordinates; Renderer never reads live Label
  state.
- Storage overhead is O(1) per Label. Mutation is O(1). No operation is proportional
  to Session Window count or unrelated Widget count.
- Text Layout replacement continues to use the existing exact factory ownership and
  transactional staging/cleanup path. LB-01 adds no second layout/resource owner.

### Failure Model

- Invalid size fails synchronously before mutation or invalidation.
- Enum/type validation remains Ada type-safe at the public boundary.
- A typography override commit remains durable LCBS state even if a later Text Layout
  rebuild fails. Existing Label staging keeps the previously published layout owned,
  leaves the cache invalid, and permits a later normal measure/draw opportunity to
  retry; failure must not leak or publish a partially configured layout.
- If post-commit layout invalidation propagation itself raises, the exception is
  propagated and the already committed override remains authoritative, matching the
  existing Widget post-commit invalidation model. Do not attempt an unsafe rollback
  after releasing LCBS because a concurrent newer mutation may already exist.
- Alignment mutation performs no allocation or backend call and cannot partially
  publish a paragraph resource.
- Existing destruction rules remain authoritative for active and pending layouts.

### Validation Plan

Focused deterministic coverage shall prove:

1. defaults still use Theme font + Leading alignment;
2. positive size and weight overrides reach the effective Text Layout;
3. non-positive size is rejected without state or Window-work mutation;
4. Theme changes continue to update non-overridden font fields while preserving
   size/weight overrides;
5. text-scale changes apply after the logical override exactly once;
6. changed typography schedules layout invalidation and repeated equal values are no-ops;
7. changed alignment schedules paint without layout and repeated equal values are
   no-ops;
8. Leading/Center/Trailing emit exact paragraph x coordinates for positive surplus;
9. forced width below paragraph width keeps x at zero for every alignment; and
10. repeated bounded mutation does not introduce additional owner, layout, task, queue,
    registry, or retained-resource growth.

Repository gates are warning-as-error focused test/core builds, applicable regression,
Ada SDK and Theme-boundary verification, and `git diff --check`. Canonical Rake tasks
that stop before Guiyom compilation at the protected Skia generation boundary are
reported as environment boundaries rather than bypassed by permission changes.

## LB-02. Whole-Text Foreground And Underline

Status: **complete** as of 2026-09-21.

### Goal And Surface

Label remains one plain `String` and one presentation run. LB-02 adds only whole-text
foreground and underline:

```ada
procedure set_text_color
  (self  : in out Object;
   color : Guiyom.Color_RGBA);

procedure set_underline
  (self  : in out Object;
   state : Boolean);
```

Implementation may normalize names to repository conventions without changing the
contract. Default Label behavior remains Theme `palette.text` with no underline.
There is no markup, span/range styling, URI, callback, hover, pressed, focus, visited,
or keyboard-activation state.

The effective presentation remains:

```text
Theme font -> size/weight overrides -> text scale -> Text Layout
Theme palette.text -> optional whole-text color override -> Text Layout
underline Boolean -> Text Layout underline intent
```

An explicit color override is caller-selected RGBA and therefore remains stable across
Theme text-color changes; a Label without the override continues to follow Theme
revisions.

Underline belongs to `Guiyom.Text_Layout` and its provider lowering. Label must not
approximate it with a separate line positioned from Widget geometry. The first
text-decoration contract is Boolean underline only; strike-through, overline,
decoration style/color/thickness, and partial ranges remain deferred.

Foreground and underline do not alter intrinsic text measurement. Changed values are
O(1) LCBS mutations and schedule only the presentation/resource refresh required by the
existing lazy Text Layout path. Equal values are strict no-ops.

### DCTR / LCBS / EBRA And Failure Model

- **DCTR:** unchanged.
- **LCBS:** owns one optional RGBA override and one underline Boolean in addition to the
  existing bounded Label state.
- **EBRA:** receives the same immutable paragraph resource, already containing resolved
  foreground/underline. Renderer never reads live Label state.

No parser, style tree, second paragraph owner, mutable global cache, registry, task,
queue, or retry mechanism is added.

A committed override remains authoritative if later paragraph reconstruction fails.
The existing transactional Label/Text Layout ownership must preserve the previously
published resource, exact factory ownership, and first causative failure. A backend
implementing the Text Layout contract must lower underline through that provider path
rather than silently substitute Widget-local drawing.

### Validation Evidence

Focused tests prove:

1. default Label geometry/presentation remains unchanged;
2. explicit color reaches Text Layout, equal updates are no-ops, and Theme changes
   still update non-overridden Labels;
3. underline reaches the provider without changing measured extents or adding a
   Label-local line command;
4. failed paragraph replacement preserves the prior owned resource;
5. 100,000 alternating color/underline mutations retain O(1) state and cause no eager
   resource growth; and
6. DCTR stays unchanged while EBRA continues to carry only immutable paragraph ownership
   plus existing draw coordinates.

Repository gates are focused warning-as-error debug/release builds, Label/Text Layout
tests, applicable regression, Ada SDK/Theme-boundary verification, and
`git diff --check`. The focused Linux debug harness passes 2/2 suites, 13 cases,
and 94/94 assertions across Tests.Label_Presentation and
Tests.Text_Layout_Skia_Provider. Changed production and focused-test units compile
warning-as-error in both debug and release. Canonical `rake test-build` remains blocked
before Guiyom compilation by the existing protected Skia generation write boundary;
a direct full debug graph later stops in unrelated Text_Field code against the current
Clair String contract. No dependency or permission workaround is applied.

## Deferred

The Nimf About consumer also demonstrates image/logo, description, website activation,
and License action/content. About composition owns those application-facing slices.
Website interaction is specifically owned by [Hyperlink](hyperlink.md), not Label.

Label still defers whole-font replacement, family/style/stretch overrides,
partial-string spans, rich text, markup languages, decoration variants beyond
underline, background spans, click handling, URI state, and hyperlink semantics until a
concrete independent consumer requires them.

# Guiyom UI Design Guide

Status: proposed normative baseline, version 0.1.

Date: 2026-07-21.

This document defines the target visual, interaction, ergonomic, and
accessibility design language for Guiyom standard Widgets and Guiyom Theme
presets. It does not claim that the current implementation already satisfies
this guide.

---

## 1. Purpose And Scope

Guiyom needs a recognizable visual identity without sacrificing long-session
comfort, task efficiency, accessibility, determinism, or performance at large
scale.

This guide applies to:

- standard Guiyom Widgets;
- the canonical Guiyom Light and Dark Theme Definitions;
- reference applications and design-validation screens;
- visual and interaction behavior exposed by public Widget APIs;
- future platform-style Theme presets when they intentionally adopt Guiyom
  design rules.

Application-specific custom Widgets should follow this guide when they claim
visual compatibility with the Guiyom design language.

This guide complements, and does not replace, the architecture contracts under
`docs/architecture/`. In particular, it must preserve the ownership,
publication, invalidation, and backend-neutrality rules in
`docs/architecture/theme-model.md` and the logical size rules in
`docs/architecture/layout-model.md`.

Completion of the Theme architecture establishes storage, ownership,
publication, invalidation, and backend-neutrality behavior.  It does not by
itself establish conformance to this guide.  This guide owns visual,
interaction, ergonomic, and accessibility requirements; the Theme architecture
owns the mechanism that publishes and consumes backend-neutral values.  An
architecturally valid Theme Definition may therefore remain subject to separate
design and usability validation.

## 2. Rule Language And Precedence

The following terms describe rule strength:

- **must** and **do not** state requirements;
- **should** and **avoid** state defaults that require a documented reason to
  override;
- **may** states an optional form;
- **candidate** identifies a provisional value that requires implementation and
  usability validation before it becomes normative.

When documents overlap, apply them in this order:

1. architecture, lifecycle, safety, and concurrency contracts;
2. this UI design guide;
3. component-specific design specifications;
4. Theme preset values and implementation details.

A suspected conflict must be reported and resolved in the documentation. It
must not be hidden in an implementation exception.

## 3. Standards Basis

Guiyom uses the following standards and guidance as design inputs:

- ISO 9241-11:2018 for usability concepts and evaluation in a context of use;
- ISO 9241-110:2020 for general interaction principles;
- ISO 9241-112:2025 for presentation of information;
- ISO 9241-125:2017 for visual presentation of information;
- ISO 9241-161:2025 for visual user-interface elements;
- ISO 9241-171:2025 for software accessibility;
- ISO 9241-210:2019 for human-centred design activities;
- WCAG 2.2 as a source of testable accessibility criteria;
- WCAG2ICT as guidance for applying WCAG 2.2 to native software.

WCAG was written primarily for Web content. Guiyom applies it to native
software through WCAG2ICT interpretation and explicit Guiyom rules. WCAG2ICT
is informative guidance, not a normative requirement or a universal legal mandate.

This document summarizes design intent. It does not reproduce the complete
standards, replace the official publications, or establish ISO or WCAG
conformance by itself. A conformance claim requires requirement traceability,
test evidence, supported-platform scope, and documented exceptions.

## 4. Human-Centred Design Process

A new Widget, interaction model, or major visual change must identify:

- intended users and relevant abilities;
- primary tasks and task frequency;
- input methods and display environments;
- failure cost and recovery requirements;
- measurable usability and accessibility requirements.

Design must be iterative. A visually complete implementation is not considered
finished until representative tasks have been evaluated for effectiveness,
efficiency, error recovery, and user comfort.

Design review must include users or realistic user representatives when a
change materially affects navigation, repeated input, accessibility, or a
high-cost workflow.

## 5. Core Design Principles

### 5.1 Task First

The interface must prioritize completion of the user's task over decoration.
Frequently used actions should be easier to find and activate than uncommon or
destructive actions.

### 5.2 Self-Describing Interaction

A control should communicate what it does, whether it is available, its current
state, and the result of activation without requiring experimentation.

### 5.3 Predictability

Controls with the same role must behave consistently. Platform conventions
should be preserved when changing them would create surprise, accessibility
loss, or safety risk.

### 5.4 User Control

The user must be able to cancel, dismiss, reverse, or safely recover from an
operation when the application can reasonably support it. Background activity
must not unexpectedly steal keyboard focus or change the active task.

### 5.5 Error Robustness

The interface should prevent invalid operations before reporting them. Error
messages must explain the affected item and the available recovery action.

### 5.6 Learnability

Common operations should use familiar placement, language, and interaction.
Novel visual styling must not require novel control semantics.

### 5.7 Calm Efficiency

Guiyom may be visually distinctive, but repeated work must remain calm. Dense
work areas should avoid unnecessary shadows, animation, oversized controls, and
competing accents.

## 6. Guiyom Visual Identity

The Guiyom design language is an original interpretation of bold geometric and
retro desktop interface ideas. It must not be a pixel-for-pixel copy of another
product.

The visual identity uses:

- clear silhouettes and strong alignment;
- restrained but visible outlines;
- warm neutral surfaces in the default light palette;
- dark neutral surfaces rather than absolute black in the default dark palette;
- one dominant accent family plus semantic status colors;
- simple geometric icons with consistent stroke weight;
- short, non-blurred offset shadows for selected elevated surfaces;
- direct pressed feedback that resembles physical displacement;
- rounded geometry used consistently rather than decoratively.

Strong outlines and offset shadows are accents, not mandatory decoration for
every element. Lists, editors, data views, and other dense surfaces should use a
quieter treatment than primary actions, dialogs, and floating surfaces.

A visual effect must not obscure content, reduce target size, alter reading
order, or become the only indication of state.

## 7. Information Architecture And Layout

Layout must follow task order and reading order. Related controls should be
visually grouped, and unrelated groups should not be joined merely to fill
space.

Guiyom uses logical dimensions. Theme Metrics must not encode physical-pixel
assumptions. Display scaling resolves logical dimensions to physical geometry
without changing semantic hierarchy.

Hover, focus, pressed, checked, selected, and validation changes must not cause
ordinary layout reflow. Their visual layers should fit within reserved geometry
or draw outside layout bounds without changing the Widget's measured size.

Decorative shadows must not participate in measurement or hit testing.

Repeated visual spacing should use a small, coherent scale rather than arbitrary
values.  For application composition, `gap` means space between participating
children and `padding` means a container inset; their ownership and arithmetic
are defined by `architecture/layout-model.md`.  Generic child margin is not part
of the current minimum layout contract.

The candidate visual scale is:

```text
spacing quantum: 4 logical units
common spacing:  4, 8, 12, 16, 24, 32 logical units
```

A component specification may use a different internal micro-spacing when its
content geometry requires it; that exception does not create a second application
layout scale. Repeated layouts must not accumulate unbounded rounding error
across display scales.

## 8. Interaction Targets And Input Methods

Every interactive target must have a stable activation region.

- Standard Theme targets should provide at least 24 by 24 logical units as
  the baseline accessibility target. This is not a toolkit-wide size clamp.
- Desktop controls should provide at least a 32 by 32 logical-unit target.
- Controls intended for touch or imprecise pointing should provide at least a
  44 by 44 logical-unit target.
- Adjacent small targets should have sufficient separation to prevent accidental
  activation.
- An icon-only control may use invisible internal padding, but its focus
  indicator must represent the complete target.

An explicitly selected compact Theme may use smaller targets through existing
component metrics. That choice preserves measurement and input contracts but
does not establish WCAG 2.2 AA conformance. Application authors remain responsible
for target size, surrounding spacing and the actual interaction context.

[WCAG 2.2 SC 2.5.8](https://www.w3.org/TR/WCAG22/#target-size-minimum) requires
24 by 24 CSS-pixel pointer targets or an applicable exception. Its spacing
exception tests 24-pixel circles centered on undersized targets against other
targets and such circles. Aligned adjacent 21-pixel-high rows with zero gap fail
that spacing test. Keyboard support, desktop use and 2x raster density do not
waive it. Native evaluation follows the CSS-pixel interpretation in
[WCAG2ICT](https://www.w3.org/TR/wcag2ict-22/#applying-sc-2-5-8-target-size-minimum-to-non-web-documents-and-software),
not raw physical-pixel counting. Neither valid Theme values nor canonical
metrics alone prove whole-application conformance.

The visual glyph may be smaller than the activation region. The activation
region must not unexpectedly overlap an unrelated control.

Essential behavior must not depend only on hover, drag, multi-touch, precise
pointer movement, or a double click. When an operation uses dragging, an
accessible non-drag alternative must be provided unless dragging is essential
to the task.

Pointer capture, cancellation, and release behavior must be deterministic. A
press that begins on a control and ends outside it must not activate the control
unless the component contract explicitly defines and communicates that
behavior.

## 9. Keyboard And Focus

All standard Widget functionality must be operable by keyboard unless the
underlying task cannot be expressed through discrete input.

Keyboard focus must:

- be visible whenever keyboard navigation is active;
- never be indicated by color alone;
- remain visible against both the control and adjacent surface;
- not be completely obscured by overlays or sticky content;
- follow a logical task and reading order;
- return to an appropriate origin after a transient surface closes;
- never become trapped without an explicit, documented modal boundary.

Focus, selection, hover, and pressed state are independent concepts. A selected
or invalid control must still expose keyboard focus clearly.

The current indication policy separates keyboard ownership from its visible cue.
Primary pointer focus suppresses the keyboard ring while preserving focus.
Ordinary explicit programmatic focus and Tab/Shift+Tab request visible indication;
callers may explicitly request suppression. Re-requesting the same target changes
only presentation, without another focus-in/out or text-input activation cycle.
Native deactivation hides active indication and reactivation restores its retained
intent. A composite control may explicitly inherit the current Window-owned
indicator intent when moving focus as part of an accepted action. Inheritance
must not read the effective focused Widget's painted indication: it may be
temporarily hidden by native deactivation. Without a remembered target it
inherits hidden indication; ordinary programmatic focus still defaults to
visible. Automatic popup return and structural page-focus repair preserve the
current intent rather than acting as new explicit focus requests. Structural
repair also preserves native-inactive presentation. Menu cancellation retains
the last accepted focus intent; navigation and keyboard activation explicitly
reveal it, while pointer focus suppresses it.
[Widget lifecycle](widget-lifecycle.md#focus-transition-preparation-and-settlement)
owns the state, admission and retirement mechanism.

About_Dialog.create is a control-specific initial-focus exception. It places
logical focus on Close but initially hides the keyboard ring by default.
Callers with known keyboard-origin input may request its initial display
through show_initial_focus_indicator; no opener modality is inferred from
Window activation or a separate input loop. Later Tab or accepted keyboard
activation reveals the ring under the ordinary focus policy.

Accepted control navigation/activation also reveals an already focused target:
Button_Base and Expander Space/Enter press; List_View Up/Down/Home/End;
Combo_Box Up/Down; orientation-matching Split_Pane arrows; and Tab_View
Left/Right/Home/End. A valid clamped endpoint may reveal without changing value.
Empty, stale, wrong-axis, unhandled and IME-consumed input does not promote
indication. Key release is not a new promotion boundary. This is local accepted
control behavior, not a generic all-keyboard or text-input modality heuristic.
The focus roadmap records remaining control-presentation and policy decisions.

The candidate focus treatment is an external 2 logical-unit ring. Its line
style and outward offset remain provisional during native visual review; the
current concrete candidate values are recorded with the Guiyom preset work.
Exact values remain provisional until tested at supported scales and on
high-density displays.

## 10. State Model And Feedback

Every interactive control must define at least these visual states:

```text
Normal
Hovered
Pressed
Disabled
```

This matches `Guiyom.Theme.Visual_State`. Focused, checked, selected, invalid,
expanded, indeterminate, and similar conditions remain Widget logical state and
must be composed as additional semantic layers. They must not be added to
`Visual_State` solely for styling convenience.

State composition must be deterministic:

- Disabled suppresses interactive hover and pressed feedback.
- Focus remains visible when combined with selection or validation.
- Validation feedback must not hide the current value or keyboard focus.
- Pressed feedback must be immediate and must not change measured geometry.
- Disabled content should remain understandable even when it is visually
  de-emphasized. In the canonical Guiyom Button treatment, Disabled lowers
  foreground and border contrast toward the Disabled control background and
  removes raised relief; it does not add a hatch or other pattern layer.

Every accepted action must produce timely feedback. A long-running action must
indicate ongoing work and must prevent accidental duplicate activation when
repetition is unsafe.

The canonical Expander disclosure header deliberately uses a compact 24-unit
minimum height with 2-unit vertical padding, rather than the general 32-unit
desktop recommendation. Its full header width remains the activation target;
measured text and indicator requirements may make it taller. Applications that
need touch or imprecise-pointing targets should publish larger header metrics
through their Window Theme. This density choice does not change keyboard
activation, focus indication, or application-owned spacing. An explicitly
selected denser Expander may instead set the existing header minimum to 0 and
vertical padding to 1; the measured title/indicator still determines its height.
The smaller-target accessibility qualification in section 8 applies.

Expandable headers use a filled triangle without an outline rather than a text
glyph. In the current left-to-right Widget layout, the collapsed triangle points
toward the disclosed content and the expanded triangle points downward. The visible
mark is centered in its indicator slot and vertically centered across the complete
header allocation, including a multi-line title; it is not baseline-aligned to the
first title line. Expansion state must not change measured header geometry. Pointer
hover is expressed by the header surface; the disclosure triangle keeps its resting
foreground across Normal and Hovered states. Pressed and Disabled may use their
existing state foreground roles. When a Widget-level layout-direction contract is
introduced, the collapsed horizontal direction must follow that contract rather than
adding an Expander-local direction state.

## 11. Color And Contrast

Color roles must be semantic. Palette fields should describe purpose rather
than a specific hue.

Canonical Guiyom Hyperlinks use distinct hues for interaction feedback:
Normal blue (Light `#0000EE`, Dark `#77B2FF`), Hovered cyan
(Light `#007080`, Dark `#00FFFF`), and Pressed red
(Light `#C00000`, Dark `#FF6666`). Light cyan and red are darkened
relative to their vivid forms to preserve ordinary text contrast; Dark
uses brighter values on its neutral canvas. Disabled retains a separate
muted foreground. Whole-text underline and keyboard focus indication remain
independent non-color cues. Hyperlink does not track Visited history.
These values are Guiyom preset policy, not a requirement for custom Themes.

The canonical window/content canvas separation uses familiar neutral colors:
Light Window `#F3F3F3` and View `#FFFFFF`; Dark Window `#242424` and View
`#1B1B1B`. List_View, Text_Editor and enabled Text_Field use View independently
of Window; focus is shown by its existing focus cue, not by switching the
Text_Field canvas. Disabled input uses its own control state color.
Ordinary containers may remain transparent. Selection, hover, and pressed
item surfaces remain independent overlays. These are Guiyom preset choices,
not claims of an OS-native exact match.

The default Guiyom presets must meet these minimum contrast targets in supported
states:

- ordinary text: 4.5:1 against its background;
- large text: 3:1 against its background;
- essential control boundaries, icons, and state indicators: 3:1 against
  adjacent colors;
- keyboard focus indication: 3:1 against adjacent colors.

A status, selection, validation result, or required field must not be conveyed
by color alone. Shape, icon, text, pattern, or another non-color cue must also
communicate the meaning.

Disabled-state contrast may be reduced where accessibility criteria permit an
exception, but disabled content should remain readable whenever practical.

Light and Dark are independent, validated palettes. Dark mode must not be
implemented as a mechanical color inversion.

## 12. Typography And Text

Typography must prioritize legibility and stable layout over branding.

- Text roles must be semantic, such as body, label, title, code, and caption.
- A Widget must not depend on one exact font file or glyph metric.
- Line height must prevent clipping at supported display and text scales.
- Critical instructions and errors must not be truncated without an accessible
  way to obtain the complete text.
- Placeholder text must not be the only label for a persistent input.
- Long text, localization expansion, combining marks, bidirectional text, and
  fallback fonts must be included in validation.
- All-capital text should be limited to short conventional labels.

At 200 percent UI or text scaling, essential content and operations must remain
available under supported window constraints. When space is insufficient, the
interface should reflow, scroll, wrap, or expose a deliberate compact
alternative rather than silently removing essential controls.

## 13. Icons And Labels

Icons must use a consistent visual grammar and remain recognizable at their
smallest supported size.

An unfamiliar icon must have a visible label, tooltip, or equivalent
explanation. An icon-only interactive control must have an accessible name.

Icons must not use detail that disappears under scaling or low-contrast
conditions. Stroke alignment and rasterization differences must not change the
semantic state of an icon.

## 14. Motion And Temporal Behavior

Motion is feedback, not decoration.

- Interaction must remain understandable when animation is disabled.
- Reduced-motion preferences must be respected when available.
- Repeated blinking and hazardous flashing must not be used.
- Animation must not delay input acceptance or error recovery.
- Motion must not trigger layout instability or unbounded per-frame allocation.

Candidate durations are:

```text
state transition: 120 to 180 milliseconds
small surface transition: 150 to 220 milliseconds
```

Immediate pressed feedback may occur without a transition. Durations above
300 milliseconds should require a concrete interaction reason.

## 15. Component Baselines

### 15.1 Buttons

A button must have a clear action label or an established icon with an
accessible name. Default, ordinary, and destructive actions must be visually
distinguishable without making every button compete for attention.

Pressed feedback may translate rendered content toward an offset shadow by a
small amount or remove the shadow. This is a paint effect and must not alter
layout or the activation region.

### 15.2 Text Inputs

A persistent input should have a persistent label. Focus, selection, read-only,
disabled, and invalid states must remain distinguishable. Validation must state
how to recover, not merely that a value is invalid.

### 15.3 Check Boxes, Radio Buttons, And Switches

The control and its associated label should form one activation target. State
must remain visible without relying only on fill color.

Canonical Check_Box and Radio_Button use 4 logical units of vertical row
padding, independent of generic control padding. With the canonical 16-unit
indicator this gives a 24-unit content floor; measured text may require more
(for example a 19-unit label gives 27). This is a deliberate desktop density
choice below the general 32-unit recommendation. Custom fonts and indicator
metrics still use actual content measurement. Explicit compact padding 2, 1
or 0 remains subject to section 8; no density value alone certifies conformity.

A switch should be used for an immediately applied binary setting. A check box
should be preferred when a value is committed with a larger form or when the
binary metaphor is clearer than an on/off device.

### 15.4 Menus And Popovers

Menus and popovers must support keyboard navigation, dismissal, and focus
return. Essential commands must not exist only in a hover-revealed surface.

A transient surface must remain within the usable screen area and must not hide
the focused item without a way to scroll or reposition it.

### 15.5 Dialogs

A dialog must have a clear purpose, title or equivalent context, predictable
initial focus, and a safe dismissal path. Closing a dialog must restore focus to
an appropriate control when that control still exists.

Irreversible destructive actions should require explicit confirmation when the
consequence cannot be inferred or easily undone.

### 15.6 Scrollable Content

Scrollable content must be operable with keyboard and common pointing devices.
The scroll position and available direction should be discoverable. A scroll
thumb must not become too small to operate when content is extremely large;
implementation may use a minimum visual and activation extent while preserving
proportional semantics.

For Guiyom's traditional visible Scroll_Bar, let `W` be the themed endpoint
button minor extent. The outward semicircle has radius `R = W / 2` and continues
into a rectangle of the same width. Total button major extent is
`H = W = 2R`; the rectangular extension is `H - R = R`.
The button's outer bounds are square; its two track-facing corners are square.
Tiny allocations bound the cap by available height. Per-corner renderer radii
preserve an exact half-width cap for odd logical widths; the renderer scales
the complete geometry once.

Buttons and track share the same centered minor-axis bounds, resolved once
from Theme `scroll_bar_extent` and bounded by the available allocation. The
canonical width is 16 logical units (R8); no separate track-width constant applies.
Each endpoint direction mark is one filled triangle without an outline, centered
in the button. Its square bounds span at most half the shorter button dimension,
giving an 8-unit mark in the canonical 16-unit button. Buttons smaller than
4 logical units omit the mark.

The enabled track tone should remain close to, but not identical to, the
endpoint button's Normal tone. This keeps the traditional bar visually unified
without making the button extension disappear into the track. The track's
flat-ended fill reaches both endpoint buttons without a gap. The track draws
only its two side borders; each button owns the shared straight boundary once.
That boundary uses Theme `border` and `control_border_width` (one logical unit
in the canonical presets). A framed composition may explicitly omit the
track's trailing minor-axis rail so the composition supplies that outline.
Omission alone does not align allocations or remove a Frame inset gap; shared
geometry requires the explicit opt-in below. This does not change either endpoint button or
the thumb's independent clearance. The exact policy belongs to
[Theme](architecture/theme-model.md#38-widget-border-intent). When a tiny
allocation leaves no room for buttons, the original two rail policies retain
the complete rectangular track border.

An explicitly shared Frame composition uses `Frame_Shared_Trailing_Contour`
and an immutable `Frame.create(full_bounds_child => True)` container. The child
occupies the Frame bounds and the Frame paints its contour after the child.
With the canonical width 16 and Frame radius 8, the right edge and right endpoint
curves align. The bar keeps its cap fill, arrows, leading outline and
track-facing separators; the Frame owns the shared trailing outer contour.
This is distinct from omitting only a track rail. The composition must arrange
matching geometry and border intent; no automatic ancestor/color matching or
generalized border-collapse rule is implied.

The thumb is rectangular with square corners, independent of the Theme control
corner radius. Ordinary borders paint inside their outer bounds; the button owns
its track-facing separator internally, and the thumb meets the unchanged track
endpoint without a half-stroke gap or overlap. Side clearance is at least one
logical unit and the resolved geometric border width. The canonical 16-unit
track with a one-unit border retains a 14-unit thumb. An exhausted inner area
emits no thumb; hit and scroll geometry remain unchanged. The precise inside
border, Hidden/None and no-button rules are owned by
[Theme](architecture/theme-model.md#38-widget-border-intent).
Normal, Hovered, and Pressed thumb colors must remain clearly stepped without a
large luminance jump; each canonical interactive thumb state must retain at
least 3:1 contrast against the adjacent enabled track.

Wheel input over the visible Scroll_Bar strip moves its bound Scroll Context.
A vertical bar uses the vertical delta. A horizontal bar uses the horizontal
delta when nonzero, otherwise the vertical delta, so ordinary mouse wheels work
over either orientation without double-applying diagonal input. Line counts use
the Context's line step; logical-distance input remains distance. Disabled bars,
cross-axis surplus, and active thumb drags do not admit wheel movement.

Guiyom's traditional visible Scroll_Bar endpoint arrows use immediate line-step
activation followed by press-and-hold repeat after 400 milliseconds at a nominal
50 millisecond cadence. Pressing the track outside the thumb uses the same
timing with page steps and stops when the moving thumb reaches the held pointer.
Thumb dragging never auto-repeats. Pointer departure pauses held repeat, re-entry
may resume it, and release, input reset, disablement, detach, or endpoint arrival
must leave no continuing repeat work. Repeat timing uses a monotonic clock and
coalesces missed periods rather than replaying an unbounded backlog.

### 15.7 Window Decoration

Window controls must remain stable, identifiable, and reachable. A custom
visual treatment must not discard expected close, move, resize, maximize, or
system-menu behavior on platforms where those operations are applicable.

## 16. Theme Model Mapping

This guide maps to the existing Theme architecture as follows:

```text
Palette    -> semantic color roles and state colors
Typography -> logical text roles and font intent
Metrics    -> component spacing/padding, target extents, borders, radii,
              and focus geometry
```

The guide does not introduce Widget-local Theme overrides, selector systems,
replaceable skins, Theme registries, or Theme-specific Display commands.

Theme preset packages describe visual design languages and remain
backend-neutral. A Windows, Cocoa, GTK, or Guiyom preset must not depend on the
matching Display backend.

Theme-sensitive behavior must preserve these performance properties:

- Theme mutation cost is independent of Widget count.
- Palette-only state changes do not force measurement.
- Hover, pressed, focus, and selection paint must not require tree traversal.
- Large or inactive subtrees perform no eager style refresh.
- Renderer and Display consume resolved values, not live Theme state.

A visual rule that cannot be represented without violating these properties
must be redesigned rather than implemented as an architectural exception.

## 17. Guiyom Preset Visual Direction

The canonical Guiyom preset uses a rounded, soft 2D desktop visual language.
Controls use neutral low-saturation surfaces, crisp dark outlines, and bounded
2D light/shade relief rather than native widget effects or photorealistic
materials. Pink is intentionally excluded from the canonical Guiyom palette.
Accent colors favor restrained blue, sage, cream, sand, warm gray, and charcoal
relationships while preserving the contrast requirements in this guide.

The relief is part of the backend-neutral Theme definition. It must remain
deterministic, scale with logical metrics, use a constant bounded command cost,
and reverse its light/shade relation for a pressed control when that control
implements relief. A preset that wants flat controls sets the relief extent to
zero.

Top-level native window-frame corner rounding is not required by the Guiyom
Theme. Client-area Widgets and panels may be rounded independently of native
frame/compositor capabilities.

## 18. Candidate Guiyom Preset Metrics

The following values establish a concrete direction for prototypes. They are
candidates, not yet normative Theme values.

```text
spacing quantum                 4 logical units
standard desktop target        32 logical units minimum
standard touch target          44 logical units minimum
primary control border          1 logical unit
control relief extent           2 logical units
dense control border            1 logical unit
primary corner radius           8 logical units
dense corner radius             4 logical units
focus ring width                2 logical units
focus ring offset               2 logical units
disclosure triangle extent       8 logical units within indicator slot
disclosure triangle outline      none
offset shadow                   3 by 3 logical units
shadow blur                     0 logical units
```

Candidate values must be tested at fractional display scales, very small
allocations, large text scales, and both Light and Dark palettes before
promotion to normative preset values.

## 19. Performance, Safety, And Reliability

`architecture/architecture-principles.md` owns the repository-wide bounded-work,
allocation, failure, and maintainability requirements.  Visual effects have
bounded command/resource cost, and interaction feedback introduces no hidden
synchronous I/O, provider lookup, or global Widget-tree work on a hot path.  A
standard Widget remains usable without blur, a GPU-only feature, or a native
theme handle, and unsupported decoration must not remove content, state, focus,
or activation behavior.

## 20. Validation Requirements

A Guiyom component is not design-complete based only on a preferred screenshot.
Validation must cover behavior, scaling, state combinations, and context of use.

At minimum, applicable components must be checked for:

- Normal, Hovered, Pressed, Disabled, Focused, Selected, and Invalid states;
- keyboard-only operation and logical focus order;
- pointer, touch, and cancellation behavior where supported;
- Light and Dark palette contrast;
- 100, 125, 150, 175, and 200 percent display scaling;
- long strings, localization expansion, bidirectional text, and fallback fonts;
- narrow, zero, minimum, preferred, and unusually large allocations;
- reduced motion and animation-disabled behavior;
- large Widget trees and repeated Theme changes;
- assistive-technology semantics when a platform accessibility bridge exists.

Automated tests should verify invariant geometry, target extents, token contrast,
state composition, overflow handling, and absence of unintended measurement
changes. Manual evaluation must verify task flow, legibility, discoverability,
comfort, and recovery from errors.

Design decisions that intentionally depart from this guide must record the user
need, affected contexts, risk, and validation evidence.

## 21. Non-Goals

This guide does not require:

- pixel-identical reproduction of any existing operating system or product;
- one density or input mode for every application;
- decoration at the expense of information density;
- a CSS selector or cascading style system;
- Widget-local Theme ownership;
- a platform backend to use its namesake Theme preset;
- immediate implementation of every target rule in version 0.1.

## 22. Staged Adoption

Adoption should proceed as separately reviewable work:

1. establish and approve this guide;
2. map current Palette, Typography, and Metrics fields to semantic roles;
3. build one reference screen containing all standard Widget states;
4. validate and publish Guiyom Light and Dark candidate presets;
5. add component-specific specifications and regression tests;
6. validate scaling, keyboard use, accessibility semantics, and extreme cases;
7. revise candidate numeric values from evidence and mark stable rules normative.

This sequence defines design intent early without forcing unrelated source
changes into the current Theme refactoring work.

## 23. References

- ISO 9241-11:2018:
  <https://www.iso.org/standard/63500.html>
- ISO 9241-110:2020:
  <https://www.iso.org/standard/75258.html>
- ISO 9241-112:2025:
  <https://www.iso.org/standard/87518.html>
- ISO 9241-125:2017:
  <https://www.iso.org/standard/64839.html>
- ISO 9241-161:2025:
  <https://www.iso.org/standard/85790.html>
- ISO 9241-171:2025:
  <https://www.iso.org/standard/86308.html>
- ISO 9241-210:2019:
  <https://www.iso.org/standard/77520.html>
- WCAG 2.2:
  <https://www.w3.org/TR/WCAG22/>
- WCAG2ICT:
  <https://www.w3.org/TR/wcag2ict-22/>

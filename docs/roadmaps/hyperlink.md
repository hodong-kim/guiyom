# Hyperlink Roadmap

## Current Checkpoint

- **2026-10-19 DD-08 preparation integration:** exact Hyperlink/owned-Label
  composition now uses bounded preparation in the existing direct/Box/Form
  topology, including immutable resolved-color preparation and setter-free
  prepared drawing. Canonical FreeBSD Debug/Release pass all 12 gates on unchanged
  final source. [DD-08](default-ui-density.md#current-checkpoint) owns validation
  evidence, limitations and the exact Image_Button resume point. HL-01's URI-free
  activation, underline, colors and focus contract is unchanged.

- **2026-10-11 AD-11 follow-up:** Installed Nimf About's external
  Desktop handoff and completion diagnostic issue is owned by
  [About Dialog](about-dialog.md#ad-11-website-handoff-and-result-lifetime)
  and Clair/Nimf. The generic URI-free Hyperlink is not reopened.

- **2026-10-11 consumer investigation:** A new deterministic
  Window-routed pointer press/release regression confirms that Hyperlink's
  passive Label does not intercept the click and that the inherited Button_Base
  activates the registered handler exactly once. The generic HL-01 contract
  remains intact: Hyperlink itself neither owns URI data nor opens a browser.
  Guiyom Demo's Basics handler previously only changed a remote status Label;
  [Demo Application](demo-application.md#current-checkpoint) owns the missing
  URL handoff and local feedback repair. The Window-routed regression is part
  of the maintained Debug/Release suite; no Hyperlink source change was needed.

- Status: **HL-01 complete** as of 2026-09-21.
- The generic Hyperlink is a separate `Button_Base`-derived interactive Widget with one
  passive Label child. Label remains non-interactive.
- Public Hyperlink state is intentionally small: one plain text string plus one borrowed
  activation callback/data pair. It owns no URI, browser, launcher, Clair Desktop
  policy, visited history, markup, or inline ranges.
- Presentation uses Theme `link_fg : State_Colors`, whole-text underline from LB-02,
  no Button background/border/relief, and the existing semantic focus-ring
  color/metrics around the complete activation target.
- The activation region preserves the repository 24-by-24 logical minimum. Pointer,
  cancellation, disabled, Space/Enter, and focus behavior are inherited from
  `Button_Base`; callback/data are snapshotted under LCBS and application code runs only
  after LCBS release.
- Construction is transactional and the passive Label never owns hit testing or focus.
  DCTR is unchanged; EBRA receives only resolved immutable paragraph/focus commands.
- Focused Linux execution passes **3/3 suites, 19 cases, 72/72 assertions** across
  `Tests.Theme_Model`, `Tests.Label_Presentation`, and `Tests.Hyperlink`. Coverage
  includes all four link visual states, underline, Theme replacement, focus,
  cancellation/disabled/keyboard activation, reentrant post-LCBS callback work,
  100,001 state transitions, and 2,048 detached create/destroy cycles.
- Changed production and focused-test units compile warning-as-error in debug and
  release. `rake verify-ada-sdk-interface`, `rake verify-theme-boundaries`, and
  `git diff --check` pass. Numeric WCAG contrast review of all four `link_fg` states
  against the canonical Light/Dark background and surface colors has a minimum ratio
  of **4.868:1**, above the ordinary-text 4.5:1 target.
- Canonical `rake test-build` still stops before Guiyom compilation at the protected
  `third-party/skia/out/.../args.gn` write boundary. A later focused relink attempt also
  encountered the unrelated current Clair `clair-process-posix-reexecution.adb` syntax
  error; neither dependency nor permission boundary was modified or bypassed.
- [Dialog / About Dialog](about-dialog.md) AD-03 now consumes Hyperlink while keeping
  URI ownership/Desktop handoff entirely in About. Its implementation-only derived
  construction seam forwards to the same parent-private initializer as public
  `Hyperlink.create`, so there is no second composition invariant to maintain. The
  combined About/Hyperlink runner passes 2/2 suites, 13 cases, and 64/64 assertions.
  No Hyperlink implementation work remains; the consumer resume is AD-03 native visual
  acceptance.

## HL-01. Minimal Semantic Hyperlink

### Public Contract

The first public surface represents exactly one plain string and one activation target:

```ada
type Object is new Guiyom.Widget.Button_Base.Object with private;
type Hyperlink_Access is access all Object;

type Activation_Handler is access procedure
  (sender    : access Object'class;
   user_data : System.Address);

function create (text : String) return Hyperlink_Access;

procedure set_activation_handler
  (self      : in out Object;
   handler   : Activation_Handler;
   user_data : System.Address := System.NULL_ADDRESS);

procedure set_text
  (self : in out Object;
   text : String);
```

Implementation may normalize names to existing repository conventions without changing
these semantics.

HL-01 deliberately has no URI parameter, automatic open operation, arbitrary child
content, visited state, markup, or inline-range API.

### Composition And Presentation

Hyperlink derives hover, press, cancellation, keyboard activation, enabled/disabled,
and focus behavior from `Button_Base`. It shall not introduce a second input state
machine.

Text uses the existing Label/Text Layout path. The first implementation uses one
passive Label child following the existing Button composition pattern unless source
inspection finds a smaller existing reuse path with the same ownership contract. The
child does not own hit testing or focus.

The visual contract is:

- no Button background, border, relief, or pressed displacement;
- whole-text underline is always the non-color link cue;
- one semantic Theme state-color group, conceptually `link_fg : State_Colors`,
  resolves Normal/Hovered/Pressed/Disabled foreground;
- keyboard focus uses the existing semantic focus color/metrics and is not conveyed by
  link color alone; and
- state feedback does not change measured text geometry.

The Theme role describes link purpose, not a literal blue hue. Light and Dark preset
values are independently validated. Hyperlink must observe Theme revision changes
without retaining stale foreground state.

The activation region is one stable Widget geometry. Intrinsic text width determines
horizontal content size; the control still satisfies the repository minimum
interactive-target contract. A generic cursor subsystem is not added solely to provide
a hand cursor for HL-01.

### DCTR / LCBS / EBRA And Failure Model

- **DCTR:** no new command, queue, Display operation, snapshot, or recovery state.
- **LCBS:** the existing Widget boundary owns Button_Base transient state, text-related
  bounded state, activation callback/data, and any required Theme cache/revision.
  Callback/data are snapshotted under LCBS and application code is invoked only after
  LCBS release.
- **EBRA:** only resolved immutable paragraph ownership plus bounded existing visual/focus
  commands cross the handoff. Renderer never receives callbacks, URI data, or live
  Hyperlink/Theme state.

Construction is transactional: failure destroys every detached component whose
ownership is known. Callback lifetime follows the existing borrowed Button-style rule;
a null handler is a valid no-action state. Callback exceptions are not converted into
success. Text/Theme resource failures follow the Label/Text Layout ownership and cleanup
rules.

A Hyperlink callback may call the current `Clair.Desktop.open_web_uri` service, but
Hyperlink itself never does so and never owns/retries an external URI handoff.

### Performance And Validation

Per-Hyperlink retained state and state transitions are O(1). HL-01 adds no markup
parser, span tree, URI parser, visited table, mutable global registry/cache, background
task, retry queue, Session/Window scan, or second text-resource owner.

Focused deterministic coverage proves:

1. the passive text child never steals pointer/focus ownership;
2. pointer, cancellation, disabled, Enter/Space, and focus behavior remain the
   `Button_Base` contract;
3. all four `Visual_State` values resolve `link_fg` while underline remains present;
4. Theme replacement cannot leave stale link foreground;
5. activation callback executes after LCBS release, including reentrant activation work;
6. repeated create/destroy and at least 100,000 bounded state transitions retain no
   historical growth or unexpected layout/resource churn; and
7. DCTR remains unchanged and EBRA contains only committed immutable presentation.

Repository gates are focused debug/release warning-as-error builds, Label/Hyperlink
tests, applicable regression, Theme-boundary and Ada SDK verification, relative-roadmap
link checks, and `git diff --check`. HL-01 closes semantic Light/Dark contrast,
underline, focus-command, and bounded-state behavior here; the first actual
application-composed native visual review across maintained display scales belongs to
AD-03 when About consumes Hyperlink.

## Deferred

HL-01 does not add inline links, rich/styled text, markup languages, visited history,
URI parsing/opening, navigation stacks, link context menus, drag targets, cursor
management, animation, or a C API. Activate one only from a concrete consumer.

# Theme Model

This document defines the current minimal Theme model for Guiyom and is
normative for the implemented Theme architecture.

## 1. Purpose and scope

Theme is Window-owned logical state that supplies backend-neutral visual and
measurement values to Widgets.  Widgets interpret those values while producing
layout results and committed render batches.  Renderer and Display execution
never inspect a live Theme object.

The current required package structure is:

```text
Guiyom.Theme
|- Definition
|  |- Palette
|  |- Typography
|  `- Metrics
|- Visual_State
`- Revision

Guiyom.Theme.Guiyom
```

The model intentionally excludes Widget-local Theme overrides, selector
systems, replaceable skins, Theme registries, Theme builders, and Theme-specific
Display commands.

## 2. Architectural role

Theme participates in the logical Widget domain:

```text
Window / effective LCBS boundary
|- Theme Definition
|- Theme Revision
`- Widget tree
       |
       | Measure / Arrange / Draw observe Theme
       v
resolved values recorded in Render_Batch
       |
       v
Renderer
```

The Runtime-selected Text Layout Factory is a separate provider binding.
A Window may bind that factory to its Widget tree and overlays, but the factory
is not part of Theme Definition or Theme Revision.  Theme replacement never
selects, acquires, releases, or recursively rebinds a provider factory.

The following rules are mandatory:

- one effective Theme is owned by each Window;
- an attached Widget observes the Theme of its valid Window boundary;
- Widget Theme lookup does not walk the parent chain;
- a Widget does not own a local Theme override;
- changing a Theme does not recursively visit the Widget subtree;
- Definition and Revision are observed coherently under one LCBS boundary;
- Renderer and Display do not depend on `Guiyom.Theme`;
- only resolved colors, extents, text resources, and other render values cross
  into a `Render_Batch`.

## 3. Terms

### 3.1 Definition

`Definition` is the complete backend-neutral Theme value.  It contains one
`Palette`, one `Typography` value, and one `Metrics` value.

### 3.2 Palette

`Palette` contains logical RGBA colors and semantic color groups.  A color may
be indexed by `Visual_State`, or it may be a named semantic value such as a
focus ring, selection background, or validation indicator.

`background` is the Window client-area clear color; `view_background` is
the independent content canvas for List_View, Text_Editor and enabled
Text_Field. The List_View fills one valid arranged viewport before item-state
surfaces and children, without painting individual normal rows. Failed
arrangement still suppresses that draw. Text_Editor fills one positive-size
viewport before any paragraph or selection commands, including when the
document's current publication is absent or stale; it must not draw stale
paragraphs in place of an unavailable document. Enabled Text_Field keeps the
same view color across unfocused and focused states; its disabled face retains
`control_bg (Disabled)`. Default Light/Dark view canvases are opaque, and
user-supplied Palette values retain their existing RGBA value semantics.

These roles use the existing Window Theme/Revision, paint-only Palette
invalidation, and immutable Render_Batch color values. One constant-size
viewport command per drawn List_View/Text_Editor is independent of model and
document extent. No per-Widget Theme owner, cached palette, renderer-side
Theme read, DCTR protocol extension, or EBRA work authority is introduced.
The [UI guide](../UI-DESIGN-GUIDE.md#11-color-and-contrast) owns the current
canonical visual palette choice.

The state-color groups are paired semantic roles.  `control_fg (state)` is the
foreground for content or an essential indicator drawn over
`control_bg (state)`, and `primary_fg (state)` is the corresponding foreground
for `primary_bg (state)`.  `link_fg (state)` is the semantic foreground for an
interactive Hyperlink across Normal, Hovered, Pressed, and Disabled states; the
Hyperlink's underline remains its separate non-color cue. Foreground roles are
not limited to text.  A Switch thumb drawn over a control or primary track uses
the matching foreground role rather than a fixed literal color.
`scroll_bar_track (state)` is the semantic Scroll_Bar track color. The track
does not acquire Hovered or Pressed interaction state, but the shared
`State_Colors` representation keeps its Normal/Disabled Theme contract aligned
with the rest of the palette and leaves the unused interactive entries
deterministic. The enabled track tone may stay deliberately close to the
endpoint button's `control_bg (Normal)` while remaining distinct enough that
the button's short inner extension is visible.

`scroll_bar_thumb (state)` is the semantic Scroll_Bar thumb color across the
same four `Visual_State` values. It is intentionally separate from
`scroll_bar_track`, `border`, `text_muted`, and generic `control_fg` so
changing Scroll_Bar track or interaction contrast does not alter unrelated
control boundaries, secondary text, or foreground content.

### 3.3 Typography

`Typography` contains backend-neutral font descriptions and logical text
intent selected by the Theme.  It does not contain a Text Layout Factory,
Text Layout Provider, provider identity, paragraph handle, font manager pointer,
Skia type, Pango type, DirectWrite type, or other provider-owned or
renderer-owned resource.

The currently bound Text Layout Factory interprets this logical intent.
Changing Theme Typography may rebuild frontend layouts through that already
bound factory, but it does not change the factory binding or Rendering Profile.

### 3.3.1 Semantic font sizes

`Fonts.Semantic_Size` contains exactly `XX_Small`, `X_Small`, `Small`,
`Medium`, `Large`, `X_Large` and `XX_Large`. Theme resolves these names using
the immutable ratios `3/5, 3/4, 7/8, 1, 5/4, 3/2, 2` relative to
`Typography.default_font.size`. Medium has no independently writable baseline,
and no custom mapping record or registry exists. Canonical Light and Dark share
the same policy.

A valid Theme baseline is in `1 .. Guiyom.Coord'Last / 2`, ensuring every named
result is positive and representable. Definition validation rejects an invalid
candidate before Window state, Revision or dirty state changes. The checked
`Fonts.scale_size` transform rounds to the nearest logical integer with ties
upward, without overflowing intermediates or clamping. Rounded results are
nondecreasing; adjacent names may coincide, including at baseline 1. These
ratios are Guiyom policy and do not establish CSS compatibility.

`Theme.resolve_font_size (Typography, Fonts.Size_Request)` validates both
values and returns logical size before Surface text scaling:

- `Theme_Default` uses the sole Theme baseline
- `Named` resolves the retained name from the supplied Typography
- `Numeric` preserves the retained positive logical Coord value

Default and explicit Medium resolve equally but remain different requests.
Numeric requests and standalone Font descriptions retain the full positive
Coord range; a later unrepresentable text-scale transform fails rather than
rewriting intent. Invalid request modes/names and non-positive numbers are
rejected. Resolution has fixed bounded work, no allocation, mutable state,
provider lookup or display-scale dependency. Consumer mutation, lifecycle,
cache publication and resource ownership remain with their existing owners.

Label retains one `Size_Request`. Its class-wide numeric and named
`set_font_size` operations replace that request; `reset_font_size` restores
Theme default without changing weight, color, underline or alignment. Equal
requests schedule nothing; changing mode is a change even when the resolved
number is equal. `get_font_size_request` returns intent;
`get_resolved_font_size` observes Theme and request under one exact LCBS
boundary and returns logical size before text scale, without shaping. These
operations require a live Label. Mutation retains its lifetime through layout
invalidation after boundary release; failure there does not roll back intent.
Resolution precedes independent font overrides and applies text scale once.

### 3.4 Metrics

`Metrics` contains non-negative logical dimensions such as component padding,
component-internal spacing, border widths, optional control relief extent,
radii, control extents, and similar values. Theme dimensions use
`Guiyom.Extent`. Signed `Coord` remains reserved for positions, translations,
and origins. `focus_ring_offset` is an outward centerline offset from the
control boundary; Widgets must not reinterpret it as an inset into control
content. Theme metrics do not implicitly define application container gap,
container padding, or child margin; those semantics are owned by
`layout-model.md`.

`Drag_Surface` has nine semantic logical metrics. Canonical Light and Dark use
`drag_surface_minimum_width` / `height` 80 / 32,
`drag_surface_preferred_width` / `height` 160 / 48,
`drag_surface_padding_horizontal` / `vertical` 12 / 8,
`drag_surface_corner_radius` 6, `drag_surface_border_width` 1 and
`drag_surface_drag_over_border_width` 3. Every record default is zero. Validation
checks every extent and requires preferred width/height to be at least the
corresponding minimum; all-zero metrics are valid. Padding uses saturating
arithmetic, removes clearance rather than measured content when zero, and does
not multiply display scale. Border widths and radius do not reserve layout space.
These fields retain ordinary whole-Metrics equality, validation and conservative
Window measurement invalidation; the separate drag-over intent is paint-only.

`image_button_padding` is the axis clearance around Image_Button's square
content viewport, independent of generic horizontal/vertical control padding.
`image_button_minimum_diameter` is its intrinsic minimum circular front
diameter, excluding relief and focus paint overflow. Canonical Light and Dark
use 8 and 32 logical units. Like other Metrics fields, their record defaults are
zero; a custom zero minimum disables that policy bound and zero padding removes
only axis clearance, never opaque-corner containment. Intrinsic size satisfies
padding, minimum front and containment independently, with integer-centering
correction. Ordinary parent constraints remain final layout authority. These
values add no invisible hit area and do not enlarge a parent-forced allocation.

`expander_header_minimum_height` and `expander_header_padding_vertical`
control only Expander's disclosure header. Canonical Light and Dark use 24 and
2 logical units. Intrinsic header height is the maximum of that minimum and
the measured title/indicator height plus twice the header padding, using the
layout model's saturating aggregate arithmetic. Zero minimum removes only the
policy floor; zero padding removes only clearance, never measured content.
Large or multiline titles can increase the header. Display scale does not
multiply logical metrics; text scale still affects measured text. The same
resolved header boundary owns title/indicator centering, feedback and input.
Ordinary parent constraints remain final layout authority. A host may explicitly
select a compact policy through these same fields, for example minimum 0 and
vertical padding 1. This removes the canonical policy floor without removing
measured content requirements; it adds no separate preset, mode or override API.
Theme validity does not certify accessibility. Target-size and spacing evaluation
remain governed by the [UI design guide](../UI-DESIGN-GUIDE.md#8-interaction-targets-and-input-methods).

Header padding is independent of the existing expanded-content bottom padding
(`control_padding_vertical`). Horizontal padding, indicator slot and title gap
retain their existing metrics. No application container gap is added or changed.
These fields use the ordinary Window Theme validation, equality, revision and
measurement invalidation contract; no Widget-local override or density mode is
introduced.

`check_radio_padding_vertical` supplies only Check_Box and Radio_Button row
clearance. Canonical Light and Dark use 4 logical units. Intrinsic row height
is max(measured label height, indicator extent) plus twice that padding,
using saturating aggregate arithmetic. Zero removes clearance, never content.
Label, indicator and existing focus geometry remain centered in the allocated
row; the complete allocation is the activation region. Parent constraints
remain final authority. Generic control padding, Switch and other controls,
including Expander header and expanded-body padding, are independent.
Hosts may explicitly choose compact values such as 2, 1 or 0 through the Window
Theme; the UI guide section 8 target/spacing qualifications still apply.
This field uses ordinary Metrics validation, equality, revision and invalidation.

`control_relief_extent` is a backend-neutral opt-in visual depth for bounded
control relief. Zero means flat rendering. A positive value may reserve a
constant-size offset depth inside the control allocation; a Widget may realize
that depth with one resolved underlay and may collapse or consume that offset
when pressed. It does not authorize multi-edge bevel shading, native theme
handles, gradients, unbounded effects, or backend selection.

Button and Image_Button resolve their focus ring from the normal, unpressed
front rectangle, expanded uniformly on all four sides by the resolved relief
depth plus `focus_ring_offset`. The ring therefore stays centered on the front
and stationary during press feedback; a circular Image_Button has a circular
ring, including half-unit radii for odd diameters. The rectangular Button uses
the same expansion and its bounded normal-front corner radius.

Stroke is resolved once against the requested ring's half-minor extent. The
outset is then increased only as needed to keep the ring's centered stroke
outside the reserved relief envelope and the front. Its conservative border
clearance remains stable when ordinary outlines paint inward: at least
relief
plus ceil(half ring stroke), and the maximum bounded press travel plus
ceil(half front border) plus ceil(half ring stroke). This latter allowance is
reserved even before a press. Odd circular fronts retain integer-radius rounded
corners, whose contour extends less than half a unit beyond the ideal circle.
Clearance reserves one additional unit only when integral stroke halves leave
that fractional excess uncovered; existing upward half rounding otherwise covers
it. These are contour guarantees; antialiasing sample precision remains governed
by [HiDPI](hidpi-model.md).
The canonical 48-unit circular front, relief 2, offset 2 and stroke 2
therefore produces a 56-unit ring centerline square. A zero effective stroke,
empty front, disabled state or hidden focus emits no ring. Unrepresentable
focus origins, extents or endpoints raise before any chrome is appended;
independent axis saturation must not distort symmetry. Intrinsic measurement
saturation remains governed by `layout-model.md`.

The ring is paint overflow, not additional layout or hit-test area. Ordinary
Widget parents do not clip it to the allocation; explicit ancestor viewports
and the Window surface still clip painting. Current Window repaint rebuilds
the full frame, including overflow removed by a focus/state change. The ring
does not change image/resource ownership. Button and Image_Button omit their
relief underlay only when a positive-stroke focus ring has actually been appended
after checked geometry validation. This is a draw-local presentation rule, not
a new Visual_State, Theme field or persistent shadow mode. The reserved relief
extent, normal/pressed front and content origins, allocation, hit testing and
ring center/size remain unchanged; the now-empty shadow gap is not closed.
Hiding the ring restores the existing underlay. Semantic focus with hidden
indication, zero requested/effective stroke or empty focus geometry does not
suppress an otherwise admitted underlay. Disabled chrome keeps its existing
no-ring/no-underlay behavior. Invalid ring geometry still raises before any
chrome is appended, without a fallback or retained suppression state.

Other external outlines (Hyperlink, Text_Field, Combo_Box, Expander,
Check_Box, Radio_Button, Switch, Tab_View and List_View) expand the captured
target rectangle by the exact outward centerline offset on every side.
Rounded target radii expand by that offset; List_View retains square corners.
A shared private stateless value helper checks origin, extent and endpoint
representability before a focus command is appended. It rejects impossible
geometry rather than independently saturating axes and displacing the ring.
The existing failed-candidate cleanup owns any preceding body commands; this
is not whole-draw batch rollback. Empty targets, disabled/hidden indication
and zero effective stroke emit no focus command. Stroke is bounded by half
the expanded rectangle's minor extent. These rules do not change target
choice, allocation, hit testing, ancestor clipping or logical focus ownership.

Menu_Item_View uses a contained focus outline on its existing rounded state
surface, independent of hover, press and open-state fills. It uses the semantic
focus color and a stroke bounded by half the surface's minor extent. The
centerline is inset by the upward-rounded half stroke, with extents and radius
reduced symmetrically, so the complete outline remains inside the row/header.
Zero stroke or exhausted geometry emits no cue. This stroke clearance does not
reinterpret `focus_ring_offset`: menus do not use external focus overflow or
change allocation, hit testing, selection, or focus ownership.

### Progress bar presentation

Progress_Bar uses logical indicator_extent for intrinsic height and saturating
multiples 2 and 8 for minimum/preferred width. The painted track is vertically
centered with height bounded by its allocation; zero area emits no geometry.
control_bg(Normal) paints the track and primary_bg(Normal) the completed fill.
control_corner_radius is bounded by the painted minor extent; the fill radius
is additionally bounded by half its width. The existing Widget border intent
resolves the optional track outline from control_border_width and border.
No display-scale multiplication, local palette or new Visual_State is involved.
The [value/ownership contract](package-boundaries.md#progress-bar) remains separate.

### Item surfaces

Menu_Item_View and List_View share neutral item_bg/item_fg roles.
Normal and Disabled unselected rows do not paint a state fill; their
item_bg entries are inert. Hovered and Pressed use the matching pair.
Selection uses selection_bg/selection_fg and takes precedence over
transient hover/press, including disabled selection. Disabled rows suppress
transient interaction feedback. Menu-open maps to Pressed presentation without
becoming model selection. Focus remains the independent cue described above.

The shared Widget value helper derives a paint-only inset rectangle from
item_inset_horizontal, item_inset_vertical and control_corner_radius.
Each inset is capped at half the respective extent; the remaining width/height
and radius never become negative or exceed the row. Zero remaining area emits
no state fill. Tiny even extents may collapse while odd extents retain one unit.
Logical allocation, full-row hit testing, content padding and scrolling do not
change. List keeps its square whole-viewport focus outline; Menu keeps its
contained outline.

Automatic List_View row sizing uses the Window's effective default-font line
box plus `list_row_padding_vertical` on each side (Guiyom default: 2 logical
units). This metric is content clearance, separate from the state-surface
`item_inset_vertical`; changing the painted inset does not change row height.
Explicit positive row height remains independent of this automatic typography
policy. See [Layout Model](layout-model.md) for readiness and viewport intent.

List_View owns the row background. Its internal Presentation query resolves the
paired colors for a row under the actual containing List boundary. Built-in
Combo and File_Dialog content opt in; arbitrary Adapter content remains owned
by the Adapter. Their privately owned Labels receive color intent through
Label.Presentation without scheduling from draw. The ordinary Label draw NVI
performs existing lazy paint-resource synchronization; a failed replacement
does not publish cache success and a same-color retry still completes it.
File_Dialog uses a bounded row shell whose owned Label is measured and arranged
inside the larger of control horizontal padding and item horizontal inset, capped
by half the allocation. This reduces its effective text width while preserving
the full row target and existing uniform height. It does not promise that
arbitrary oversized text fits that fixed-height directory row. Its Label is
initialized only after List adopts the shell. Failed first binding retains the
exact pending child and permanently closes row reuse until destruction; it does
not allocate again on arrange retry. The shell adds one Widget per existing pooled visible directory row, not per
model entry. Base finalization owns attached children,
while the row drains a detached pending Label once and retains ambiguous cleanup.
No extra resource cache, renderer command or logical selection authority is
introduced. These Presentation children are toolkit implementation units,
outside the supported Ada SDK.

### 3.5 Visual_State

`Visual_State` contains only:

```text
Normal
Hovered
Pressed
Disabled
```

Focus, checked, selected, invalid, expanded, and similar conditions remain
Widget logical state.  A Widget may use those logical states to select named
Palette values or to add a visual layer, but they do not extend
`Visual_State`.  A disabled interactive Widget resolves its ordinary control
presentation through `Disabled`; this is independent of pointer transparency and
does not make the Widget disappear from layout or hit testing.

### 3.6 Revision

`Revision` is the monotonic logical version of one Window's Definition.  It is
cache-coherency metadata, not a renderer resource identity and not a Display
control revision.

### 3.7 Theme boundary

The Theme boundary is the effective Window LCBS concurrency-control boundary that
owns the authoritative Definition and Revision.

### 3.8 Widget border intent

A participating Widget owns one fixed-size `Widget.Border_Policy` value.
It is a local semantic property, not a local Theme Definition, inherited style,
selector, renderer resource or cache. It contains visibility and independent
Theme/default or explicit uniform width and RGBA color. No per-edge settings,
state-color table, shape override or automatic parent inspection is implied.

`Border_Visible` paints the declared surface. `Border_Hidden` suppresses only
its paint, retaining exactly the same resolved geometric width as Visible.
`Border_None` resolves geometric and paint width to zero. Explicit zero width
is valid; explicit transparent color retains width. Reset restores the entire
default request. Equal stored intent is a strict no-op; Theme-default and an
explicit value that currently resolves equally remain distinct intent.

Each concrete Widget declares one existing border surface:

- Frame: its inside rounded contour, using `control_corner_radius` clamped to
  half the shorter outer extent; radius zero is rectangular.
- Button and Image_Button: rounded/circular front outline, excluding relief.
- Check_Box and Radio_Button: indicator outline, excluding label and checked mark.
- Switch: track outline, excluding thumb/fills.
- Text_Field and Combo_Box: control face, excluding independent popup chrome.
- Progress_Bar: rounded track outline, excluding progress fill.
- Scroll_Bar: the existing endpoint/track chrome group, including capped endpoint
  outlines, their track-facing separator edges and the two side rails. Arrow
  marks, track/thumb fills and the independent minor-axis margin are not borders.
- Drag_Surface: its inside rounded surface outline, independent of fill and child
  layout; normal/drag-over Theme stroke defaults share generic border intent.
- Menu_Bar and Menu_View: their enclosing rectangular/rounded outline.

`border_surface` distinguishes `No_Border_Surface`, `Painted_Border_Surface`
and `Inset_Border_Surface`. It is an immutable type capability, including for
application-defined overrides, and reads no mutable logical state. Frame and
Menu_Bar are inset surfaces: their border contribution participates in
measure/arrange by default. Frame's explicit immutable `full_bounds_child`
construction mode suppresses that layout contribution while retaining its
declared inside border paint capability; default Frames remain inset. Painted surfaces retain
their independent content padding and intrinsic minimums. Width may still affect
draw-time geometry: Switch thumb inset, Scroll_Bar thumb side clearance and
Button/Image_Button focus clearance remain unchanged for Hidden and lose only
their border-dependent term for None. Focus, selection, relief, filled state
feedback, children, clipping and input/scroll geometry are independent.

Ordinary outlines paint wholly inside their declared outer rectangle or rounded
shape. This applies to the surfaces above and the built-in tab, Tooltip and Combo
popup outlines; it does not add a border policy to those private/functional parts.
A parent viewport can cut content outside its allocation, but must not remove
half of a child's ordinary stroke solely because that stroke is centered on
the allocation edge. Layout rectangles and explicit viewport clips do not grow.
Focus outlines keep their separately defined centered/overflow geometry, and
fill-only relief, selection surfaces and separators retain their own contracts.

Frame reuses the inside rounded contour with transparent fill; Menu_Bar retains
the inside rectangular contour. Rounded/corner outlines
carry explicit inside rendering values; generic centered primitives retain their
meaning. The outer silhouette is preserved, width zero is empty, and an exhausted
inner axis paints the outer shape once. Inner radii contract with the inset and
normalize to the remaining inner extents. The renderer validates geometry before
native drawing and uses one border coverage operation, avoiding overlapping
edge fills and translucent seams. HiDPI coverage precision remains governed by
[HiDPI](hidpi-model.md); containment concerns geometric support, not integer pixel snapping.

Scroll_Bar end buttons own their track-facing separators inside the button.
Track rails lie inside the unchanged track and meet the separators without a
duplicate stroke. Exhausted rail width is painted once. Thumb side clearance is
at least the resolved geometric border width; an exhausted inner minor axis has
no thumb. With end buttons the thumb reaches the track endpoints directly.
Without end buttons it remains inside the enclosing track border. An explicit
construction-time `Scroll_Bar.Track_Side_Rail_Policy` may select
`Leading_Side_Rail` instead of the default `Both_Side_Rails`. Leading denotes
the low minor-axis edge (left for vertical, top for horizontal), not an endpoint
button. The selected track rail is bounded by the minor extent and painted once;
the surrounding composition owns the omitted trailing outline. This choice is
paint-only: endpoint outlines/separators, resolved geometric border width, thumb
clearance, measurement and input do not change. A nonempty no-button allocation
has major extent one; its endpoint borders exhaust the track and the existing
single rectangular outline remains unchanged. Scroll_Area forwards independently
selected horizontal/vertical choices when constructing its bars; it stores no
second policy and performs no ancestor inspection. Hidden keeps
the same clearance; None removes only the border-derived contribution. Hit
regions, scroll range, proportional travel and input mapping do not change.

`Frame_Shared_Trailing_Contour` is a separate explicit construction choice. It
retains one full endpoint fill and the arrows, leading outline and track-facing
separators, while delegating the trailing endpoint outer half and track rail to
a containing Frame painted afterward. Disjoint stroke clips retain the leading
cap and separator without duplicating their common coverage. In the no-button
case it retains only the bounded leading half rail; the Frame owns the outer
contour. The original `Both_Side_Rails` and `Leading_Side_Rail` behavior above
is unchanged. Full-bounds child allocation aligns the composition; the choice
itself changes neither allocation nor thumb/hit/scroll geometry. The caller
must supply matching contour geometry and border intent, not rely on automatic
parent inspection or a general color/alpha equivalence guarantee.

Canonical `scroll_bar_extent` is 16 logical units, giving an R8 endpoint cap,
an 8-unit direction mark and a 14-unit thumb with the canonical one-unit border
and clearance. Tiny allocations still bound these derived dimensions. The
canonical Frame radius is also 8; display scaling is applied by the renderer.

List_View, Text_Editor, ordinary layouts, Image, Label, Hyperlink, Expander,
Split_Pane and Tab_View have no declared border surface. Tab outlines are
functional subparts, not an enclosing border. The default base implementation
adds no rectangle. Any nondefault policy on a nonparticipating Widget is rejected,
including dormant width/color under None; resetting its default is valid.
Private Tooltip and Combo_Box popup chrome and native Window decoration are not
controlled by an anchor Widget's policy.

Theme-default preserves each owner's existing width bounds and state-dependent
color. In particular, Menu defaults cap logical width at one; explicit width
bypasses that default cap. Shape/allocation bounds still belong to the concrete
Widget. Button disabled blending applies only to the Theme-default color;
an explicit RGBA value is used exactly. Rounded/circular shapes are preserved.

Mutation validates tags/extents and live admission under the exact Widget LCBS
boundary, commits the complete value, releases that exact token, and then
invalidates while retaining liveness. Equal intent schedules nothing. Width
intent or transitions into/out of None schedule measurement only for inset
surfaces. Other changes schedule paint. Failure during later scheduling does
not undo committed intent. Getters require a live Widget. Resolution has O(1)
work and no allocation; one inline policy is the only new per-Widget state.
No subtree update, Theme revision, DCTR operation or new EBRA authority exists.
Draw records resolved values, so old batches survive policy/Theme changes and
Widget destruction without consulting live state.

## 4. Definition value contract

Definition has value semantics.  A Window owns its committed Definition; it
does not borrow storage from the caller and does not use access-value identity
as Theme identity.

Two Definitions are equal when every logical Palette, Typography, and Metrics
component is equal.  Equality is component-wise and deterministic.  It does
not depend on object addresses, provider addresses, native handles, cache
objects, or platform-specific normalization performed after publication.

Setting a Definition equal to the current Definition is a strict no-op:

- Revision does not change;
- paint dirty state does not change;
- layout dirty state does not change;
- no subtree traversal occurs;
- no render or display work is scheduled.

The storage representation may be private.  An implementation may internally
share immutable storage only when ownership, lifetime, equality, and bounded
publication remain equivalent to ordinary value semantics.  Caller-owned
mutable references are not permitted.

Candidate construction and validation should occur before acquiring the Window
boundary when those operations may allocate or perform expensive validation.
Publication under the boundary must provide strong exception safety: either the
old Definition and Revision both remain committed, or the new Definition and
new Revision both become committed.

## 5. Canonical preset

`Guiyom.Theme.Guiyom` provides the canonical backend-neutral Light and Dark
Definitions.  Additional presets are separate features and shall not select a
Display backend or contain native handles, provider objects, or callbacks.

External appearance integration remains outside Theme value packages.  A host may
observe external settings and publish a valid backend-neutral Definition.

## 6. Window ownership and authority

Every live Window owns exactly one valid Definition and one Revision.  A newly
created Window starts with the canonical Guiyom Light Definition.

The public `set_theme` operation receives a non-owning generational Window
Handle.  Call admission validates identity and lifetime before private Window
state is reached.  That admission lease pins storage but is distinct from the
effective Window LCBS boundary that protects Definition and Revision.

A Theme mutation is accepted only while the Window is `Alive`.  Null, stale,
retiring, or otherwise non-live Handles are rejected before publication.  An
already admitted call may finish, but retirement admits no new call.

Hosted overlays and popups observe the hosting Window boundary.  No Widget owns
a local Theme source, and Theme lookup never falls back to parent traversal.

Text Layout Factory binding is separate state.  It is not part of
Definition equality and is not changed by `set_theme`.

## 7. Revision contract

The initial Revision for a newly initialized Window is zero.  Each successful
semantic Definition change increments the Revision exactly once.

Revision ordering is monotonic within one Window lifetime.  Revision wrap is
not permitted because wrap could make a stale cache key equal to a later Theme
state.  If no greater Revision can be represented, a new Theme change fails
before Definition, Revision, or dirty state is modified.

Revision is local to one Window Theme boundary.  Equal numeric Revisions from
different Windows do not identify equal Theme state.

Revision is not recorded as a Theme command, Display command, recovery-snapshot
field, or renderer-visible resource identifier.

## 8. Theme mutation protocol

Theme mutation follows this order:

1. validate and retain the addressed live Window;
2. construct and validate an owned candidate before LCBS acquisition;
3. acquire the exact effective Window LCBS boundary and require `Alive`;
4. compare the candidate and classify the change;
5. treat an equal Definition as a strict no-op;
6. verify Revision capacity and publish Definition plus Revision atomically;
7. release the exact LCBS boundary;
8. release replaced storage and schedule invalidation outside that boundary;
9. release all lifetime pins on normal and exceptional paths.

Concurrent setters serialize at the Window boundary and each accepted mutation
observes its predecessor.  Scheduling must not restart a non-live Window, and
dirty-state coalescing must not downgrade pending measurement work to paint only.

## 9. Invalidation classification

The minimal classification is:

```text
Palette-only change            -> Paint_Only
Typography change              -> Measure_Changed
Metrics change                 -> Measure_Changed
Typography or Metrics plus any -> Measure_Changed
Equal Definition               -> no change
```

`Paint_Only` schedules repaint without invalidating measurement.

`Measure_Changed` schedules layout invalidation and repaint.  Typography and
Metrics are deliberately classified as a whole in the minimal design; no
field-level attempt is made to prove that a particular change cannot affect
measurement.

Theme invalidation is Window-level.  It does not call a Theme-changed hook on
every descendant and does not build a temporary retained snapshot of the
subtree.

## 10. Observation and lazy synchronization

An attached Widget observes Definition and Revision together under its exact
cached effective LCBS boundary.  Observation does not traverse parents.  A
detached Widget may use the canonical Definition only as an explicitly unbound
fallback.

A Theme-dependent cache key contains at least:

```text
valid observation flag
exact Theme boundary identity
observed Theme Revision
```

Revision alone is insufficient because equal numeric Revisions from different
Windows do not identify the same Definition.

A measurement-only result may use a separate resolved dependency signature.
Reuse across Theme revisions requires a current coherent Definition/Revision
observation under the exact boundary and equality of every geometry-affecting
value, together with unchanged owner, factory and boundary provenance. This
allows palette-only changes to reuse geometry. It does not make an older Theme
observation current or authorize reuse of stale paint resources.

A Theme-sensitive operation acquires the exact boundary, observes the coherent
state, recomputes only stale derived state, publishes the derived state and cache
key together, and releases the same boundary.  A new key shall not be published
before its owned derived state is valid.

Failed replacement preparation preserves the previous usable state and
ownership.
Theme mutation performs no subtree traversal; refresh cost is paid lazily by
Widgets that are subsequently measured, arranged, or drawn.

## 11. Detached, attached, and moved Widgets

A detached Widget has no authoritative Window Theme boundary.  Operations that
are valid while detached may use the canonical Guiyom Definition as a fallback,
but the resulting cache is marked unbound and is not keyed as an observation of
a Window.

Theme availability and Text Layout Factory availability are independent.
A standalone Widget may have an explicitly supplied factory while still using
the unbound Theme fallback, or it may have no factory and therefore defer
factory-dependent layout creation until attachment.  Theme observation must not
perform provider lookup or invent a factory binding.

Attachment changes the cache boundary identity from unbound to the Window
boundary, forcing lazy refresh even when the numeric Revision happens to be the
same.

Movement between Windows likewise forces refresh because the boundary identity
changes.  Theme correctness must not depend on assigning globally unique
Revision numbers or recursively clearing every descendant cache during a Theme
change.

An attached Widget must always have a valid cached tree concurrency boundary.
If that invariant is not satisfied, Theme observation fails rather than falling
back to parent traversal.

## 12. Measure, Arrange, and Draw

Theme values are interpreted in the Widget domain:

- Measure may use Typography and Metrics to compute intrinsic extents.
- Arrange may use Metrics to place internal content and children.
- Draw may use Palette, Metrics, Typography-derived resources, and Widget
  logical state to append resolved render commands.

Hooks do not pass a live Theme object to Renderer.  Render commands contain the
resolved color, extent, geometry, and retained renderer-resource references
required for execution.

Renderer does not need the Theme Revision.  A batch remains a valid immutable
snapshot of the values that were resolved when the batch was built, even if the
Window Theme changes before Renderer consumes it.

## 13. Typography and render-resource lifetime

Theme Typography describes logical font intent.  The Runtime-selected Text
Layout Provider exposes a backend-neutral Text Layout Factory, and Widget
code may use the already bound factory to turn that intent into a frontend layout
and renderer-visible paragraph or glyph resource.

Theme replacement does not rebind the factory.  Layout construction and
destruction continue through the exact factory that owns the layout.  A Theme
refresh may transactionally create replacement layouts through that same
factory; creation or shaping failure leaves the previous Theme-dependent cache
key and usable layout state intact.

Label's initial Layout creation may defer shaping. Its first measure or draw
must compute that Layout before publishing a valid Theme cache key. A
replacement for an existing Layout is shaped in the pending slot at the current
or requested measure width and wrapping mode before retiring the active Layout
and publishing the replacement. Failure preserves committed size intent and
does not publish a fresh key for failed derived state. Ambiguous destructive
cleanup follows the closed-admission rules in
[Widget lifecycle](../widget-lifecycle.md#3-logical-finalization).

Theme lifetime does not protect a layout or renderer-visible resource.  When
Theme synchronization creates replacement state:

- the Widget or layout helper owns the current frontend layout reference;
- the exact creating factory owns layout destruction;
- every committed `Render_Batch` retains the renderer-visible resource it
  references;
- replacing frontend state does not invalidate resources retained by older
  batches;
- physical resource release occurs only after the explicit render-resource
  ownership contract allows it.

Palette-only changes may update text paint state without invalidating measured
geometry.  Typography changes are `Measure_Changed` and may replace both
measurement caches and renderer-visible text resources without changing provider
identity or factory ownership.

## 14. DCTR-EBRA and protocol relationship

Theme is synchronous logical state under LCBS.  It is not a DCTR Display command,
native recovery record, Runtime Provider, or Rendering Profile component.
Renderer and Display consume only committed resolved values and explicit
renderer resources.

The Theme transition preserves these invariants:

1. Definition and Revision are coherent under one live Window boundary.
2. Equal assignment changes neither Revision nor dirty state.
3. Invalidation is scheduled after the mutation boundary is released.
4. Attached Widgets observe a valid boundary without parent lookup.
5. Mutation performs no recursive descendant update.
6. Renderer-visible resource lifetime is independent of Theme lifetime.
7. Theme mutation does not change Text Layout Factory binding.

## 15. Failure rules

The following are internal contract violations or rejected operations:

- setting Theme on a `Destroying` or `Destroyed` Window;
- publishing a Definition containing an invalid logical extent or invalid
  backend-neutral descriptor;
- publishing Definition and Revision partially;
- allowing Revision wrap;
- observing an attached Widget without a valid Theme boundary;
- publishing a Theme-dependent cache key before its derived state;
- carrying a Theme object, Theme access value, or Theme Revision into Renderer
  or Display execution as a live dependency;
- treating Theme Typography as a provider or factory selector;
- destroying a Theme-refreshed layout through a factory other than the exact
  factory that created it.

An external appearance-service failure does not partially mutate Window Theme
state.  The host may retain the current Definition or choose another valid
backend-neutral Definition.

## 16. Explicit non-goals

The current contract does not introduce Widget-local Theme Definition overrides, selectors,
skins, builders, registries, Theme-specific Display commands, or native
appearance-service ownership.

## 17. Validation requirements

The architecture requires tests covering at least:

- equal Definition assignment preserves Revision and all dirty state;
- Palette-only change schedules paint but not measurement;
- Typography and Metrics changes schedule measurement and paint;
- mixed changes use `Measure_Changed`;
- concurrent setters publish no mixed Definition/Revision observation;
- Revisions are distinct and monotonic for accepted concurrent changes;
- Revision exhaustion fails without mutation;
- a very deep or very large Widget tree is not traversed by Theme mutation;
- an inactive subtree performs no Theme cache work until visited;
- a moved Widget refreshes when two Windows have equal numeric Revisions but
  different Definitions;
- detached fallback caches refresh after attachment;
- Theme mutation is rejected after the Window leaves `Alive`;
- `Render_Batch` contains resolved values and no live Theme reference;
- old render batches retain typography resources across a Theme replacement;
- Theme replacement preserves the bound Text Layout Factory;
- Theme refresh creates and destroys layouts through the exact owning factory;
- Theme-sensitive hot paths perform no Rendering Profile or provider lookup;
- overlay content observes the hosting Window Theme boundary.

## 18. Maintenance contract

Future Theme changes must preserve the mandatory rules in this contract and
must extend the focused tests when they add behavior.  Applicable Theme tests,
the dependency guards, and the complete project test suite must pass before a
change is accepted as a new baseline.

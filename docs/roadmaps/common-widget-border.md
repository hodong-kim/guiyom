# Common Widget Border Policy

## Current Checkpoint

**2026-11-03 shared R8 Frame/Scroll_Bar contour — implemented; FreeBSD and Linux automated qualification complete.**
The maintainer selected the same eight-logical-unit radius for Frame and
scrollbar ends. The canonical scrollbar extent changes from 12 to 16, so its
semicircular cap radius is eight; Frame's canonical radius remains eight.
The maintainer will judge the appearance. No automatic R6 fallback is selected.

About's License composition explicitly constructs a full-bounds-child Frame.
Its child measurement/allocation reserves no border inset, so the actual bar
and Frame share their top/right outer geometry. Default Frames keep their
existing inset layout and drawing order; Legacy and Prepared use the same
pointer-free arithmetic. The opt-in captures its contour before child drawing
and paints it afterward without another receiver read. It adds no clipping,
ancestor inspection, viewport owner or expanded hit area.

The new explicit Frame_Shared_Trailing_Contour choice delegates the trailing
cap half and track rail to Frame. The bar retains its normal cap fill, arrows,
leading outline, thumb clearance and track-facing separators. Separator clips
extend inward only within the square cap extension, avoiding a second AA cut
at the separator edge. Existing Both_Side_Rails and Leading_Side_Rail behavior
is preserved. The earlier rail-only omission did not align allocations or
remove the Frame inset gap; that historical evidence is not whole-contour
acceptance. This is the current matching-geometry/border-intent composition,
not a general unequal-color or border-collapse system.

FreeBSD Debug and Release focused verification passes all seven cases and 3,599
assertions per profile. Evidence: `build/tmp/frame-overlap-v1/focused-v4/receipt.json`,
SHA `b0645945e7defad2529a104309dead546fe654f7548f9e41fac437a797b41a56`.
FreeBSD full Debug and Release qualification also passes: each reports 128
suites, 1,524 cases and 981,884 assertions, with zero failures/errors/diagnostics.
All six driver steps exit zero, including SDK/Theme boundaries, ABI, C/Ada
consumers and Demo builds. Evidence: `build/tmp/frame-overlap-v1/full-v3/receipt.json`,
SHA `c0d2cc4804b82483009f4040b25aa3d38a86a9c5b95829076dab91263d857917`.
Source, four dependency pins, logs, binaries, driver, index and identity fences
are unchanged; owned Xvfb exits zero. Both Demo profiles build successfully for the real-window visual gate. The
Debug Help → About → License capture shows the continuous shared top-right/right
contour without the former bright gap or doubled line, independently inspected
by two reviewers. Ten wheel events change the text and thumb. Back returns to
the main About page; reopening License preserves the exact scrolled screenshot;
Close removes About while the Gallery remains, checked through XQueryTree.
Evidence: `build/tmp/frame-overlap-v1/visual-v1/receipt.json`, SHA
`ffb3304b92922c2653da695ffc73135512d0581fb9cd0db11d73f6ee033d412d`;
`visual-v1/license.png`, SHA
`f7534dd9f855c7d1b6def633c8a9126f7c3e8a09c767f5a627681bc4f55eea55`.
Source/dependency/index/binary/log fences remain unchanged and rehashed. Demo
ends through expected cleanup SIGTERM (-15), Xvfb exits zero, and owned processes
are gone. The actual visual evidence is FreeBSD-only; no Linux visual or
physical-desktop/user aesthetic acceptance is inferred.

Implementation commit `3aee34581034214e266231f0e27c23c4330ef54b` also passes
Linux Debug and Release: each reports 128 suites, 1,524 cases and 983,554
assertions, with zero failures/errors/diagnostics. All six steps exit zero,
including SDK/Theme boundaries, ABI, C/Ada consumers and Demo builds. Evidence:
`build/tmp/frame-overlap-linux-v1/full-v1/receipt.json`, SHA
`42bc9cd4031d54c212fd438a665f004f7dbdc3309198d612c21caefc9dc61afa`.
The same 1,197-input implementation source map is
`0bdf82fd6e009b118ce6d1b49f274dc61fa46277d0b6951921b4f48726e258c1`.
Source, binaries, driver, index, identity and 421 dependency hashes were freshly
rehashed unchanged; Xvfb exits zero and the owned supervisor is gone. FreeBSD
and Linux assertion totals remain distinct, without inferring their cause or
cross-platform pixel parity. This closes the bounded implementation and automated
qualification; the maintainer's aesthetic choice remains pending, with no
automatic R6 change.
The native reference compares shared arcs/straight edge with one normal fill
plus one Frame outline, separators with uncut normal endpoints, and leading
arcs with independently specified half-clipped normal endpoints. Every accepted
comparison is exact; no numerical pixel tolerance is introduced. Normal cap
geometry, two real endpoints, positive retained stroke and the half-alpha
double-outline negative control prevent vacuous equality. Tests cover scales
1, 1.25, 1.5, 1.75 and 2, plus 49 tiny forced width/height pairs at scale one.
Tiny cases establish bounded native commands and no paint outside allocation,
not an impossible unclamped R8 semicircle at exhausted dimensions.

Preserved diagnostic runs distinguish obsolete canonical-12 test expectations,
a separator AA-clipping defect, a diagnostic-only Ada reserved-word compile
error, and the invalid assumption that clipped/unclipped raster paths must be
bit-identical. A/B/C controls isolated the last issue to half-clipping; the
final reference states the intended clipped primitive instead of relaxing an
error budget. No Renderer, Nimf, Clair or Cim source change, installation,
system-setting change or push is included.

### Previous qualified checkpoint: track-side rail omission

**2026-11-02 implemented bounded follow-up: framed Scroll_Bar track side boundary.**
The maintainer selected no extra Frame-to-bar gap and one outer Frame outline.
Only the long track-side junction is in scope; endpoint button contours,
Frame radius, child clipping, layout and scrolling behavior remain unchanged.
The baseline paints the Frame inside its allocation and places the bar
inside that inset. Its trailing side rail is adjacent to, not coincident
with, the Frame border, making a double-width straight boundary.

The existing Scroll_Bar now has an explicit construction-time track-side
paint choice, defaulting to both rails. A framed composition may retain only
the leading minor-axis rail (left for vertical, top for horizontal), while
keeping geometric border width, thumb clearance and endpoint chrome. Scroll_Area
forwards independently selected axis choices; About opts in only for its
vertical bar. No ancestor inspection, new renderer operation, cache, owner,
layout inset or global Theme change is required. Ada is the existing logical
owner and is sufficient for this fixed-size O(1) paint choice; no C shim is needed.

Independent source, documentation and test review found no blocking issue.
Command tests preserve default behavior, endpoint commands, geometry and thumb
commands across both orientations, tiny/exhausted dimensions and all border
display modes. Native half-alpha tests cover scales 1, 1.25, 1.5, 1.75 and 2.
An actual Frame + Scroll_Area pixel comparison verifies that the central
straight segment of the trailing edge matches Frame alone; the default
two-rail control detects the extra stripe.
This automated boundary oracle is not a claim of physical-desktop aesthetic
acceptance, and endpoint appearance remains deliberately deferred.

FreeBSD Debug and Release each pass canonical `rake test`: 127 suites,
1,503 cases and 771,773 assertions, with zero failures/errors/diagnostics.
Both profiles pass SDK/Theme boundaries, ABI, C static/shared smoke, Ada shared
smoke and demo-build. All 1,187 tracked inputs and four dependency pins remain
unchanged; owned processes and Xvfb are settled. Evidence:
`build/tmp/frame-scroll-boundary-v1/full-v1/receipt.json`.
Implementation commit `05b5175f` also passes Linux Debug and Release: each
canonical suite reports 127 suites, 1,503 cases and 771,766 assertions with zero
failures/errors/diagnostics, and the same SDK/Theme/ABI/C/Ada/demo gates pass.
All 1,187 tracked inputs and 421 dependency pins remain unchanged during Linux
qualification. The 1,185 non-checkpoint inputs exactly match the FreeBSD run;
only this roadmap and the portfolio checkpoint changed to record FreeBSD
completion before Linux validation. Linux evidence is
`build/tmp/frame-scroll-boundary-linux-v1/full-v1/receipt.json`.

This bounded implementation and automated qualification are complete. The
remaining reconciliation changes documentation only. No Nimf/Clair/Cim change,
installation, deployment or push was performed. DD remains paused at C2g; no
following DD or endpoint-button work is started. Stop after final checkpoint
commit and clean same-SHA synchronization.

**2026-11-02 Frame four-corner rounding:** the maintainer requested the
Frame border to use Button's rounding degree, leaving scrollbar appearance and
child-corner interactions for later. Frame now records the existing
`Inset_Round_Rect` with transparent fill and the Window Theme's
`control_corner_radius`, clamped to half the shorter outer extent (rounded
down). The default remains eight logical units; zero restores square corners.
The resolved border width is not capped to the radius, preserving exhausted
inner-area behavior. Measurement, allocation, padding, child drawing, clipping,
scrollbar geometry and input remain unchanged. No Renderer, public API,
Nimf/Clair/Cim source, or DD implementation is changed.

Independent source/document/test review found no blocking issue. New Frame
command tests cover radius zero/custom/default/maximum, retained values and
reparenting without duplicate display scaling. Native Skia pixel tests cover all
four corner cutouts, transparent/exhausted interiors, tiny/thick/half-alpha
borders and scales 1, 1.25, 1.5 and 2; the earlier square-edge matrix remains
explicitly exercised at radius zero. Existing child overflow, focus, layout and
scroll composition coverage remains in place.

FreeBSD Debug and Release canonical `rake test` each pass 127 suites,
1,502 cases and 583,356 assertions, with zero failures/errors/diagnostics.
Both profiles pass ABI, static/shared C smoke, shared Ada smoke and demo-build,
including the normal SDK/Theme/renderer boundary checks. The 1,060 tracked
source/build inputs match before/after all gates, and the four installed
Clair/Cim archives remain hash-pinned. Implementation commit `c893eb40` also
passes Linux Debug/Release: each canonical suite has 127 suites, 1,502 cases
and 583,349 assertions, with zero failures/errors/diagnostics, and the same
ABI/C/Ada/demo gates pass. All 1,060 tracked source/build inputs match FreeBSD
and both Linux profiles; all 421 pinned Linux dependency inputs/artifacts remain
unchanged. Evidence is `build/tmp/frame-rounding-v1/verification.json` on
FreeBSD and `build/tmp/frame-rounding-linux-v1/verification.json` on Linux.
The first compile rejected one test-only
equality-parentheses warning; it was corrected without changing the assertion.
The first harness then rejected a missing legacy success banner despite a
successful canonical test exit and zero-failure summary. The original receipt
is retained; qualification uses the current reporter's terminal success and
explicit zero failure/error/diagnostic counts. No product failure was hidden.

This bounded implementation and automated qualification are complete.
Next: wait for the maintainer's next request; no further widget or DD work is
automatically activated.
Scrollbar aesthetics and child-corner clipping remain explicitly deferred;
physical desktop appearance is not established by native raster/Xvfb tests.
DD remains paused and is not the next automatic task.

**2026-10-12 macOS native raster regression resolved:** the clipped Button
right-border failure came from hardcoding FreeBSD's raw opaque-red N32 pixel
value in a test. On CoreText/macOS Skia, native pixel channel order differs;
the rendered border itself was correctly inside the clip. The fixture now
samples an opaque-red reference swatch from the same native Skia surface,
then checks the original right/top border coordinates against that sample.
The geometry, inside-paint policy, and raster implementation are unchanged.
macOS Debug/Release `rake test` each pass 103/103 suites and FreeBSD
Xvfb Debug/Release each pass 120/120. No Skia/vendor patch was added.

The 2026-10-09 ordinary inside-border repair is implemented and independently
reviewed from baseline c1e9dad. Button and other ordinary rounded/circular
surfaces now use explicit inside geometry; Frame/Menu_Bar use the existing
inside rectangle. Scroll_Bar separators/rails and thumb clearance are coherent
with the same contract. No demo padding workaround, generic centered-primitive
change, new Widget state, lifetime owner, DCTR control operation or EBRA authority
was added. Theme remains the single normative border owner.

Actual Expander first-row and Scroll_Viewport edge Button fixtures fail with the
previous centered geometry and pass with the repair. Matching-source FreeBSD
debug and release each pass **120 suites, 1,242 cases, 93,079 assertions** and
all twelve required tasks: dependencies, unit tests, demo, IME probe, Ada SDK,
Theme boundary, C ABI, C static/shared smoke, Ada shared smoke, tray tests,
tray acceptance build and cleanup-failure probes. No warnings, errors or
diagnostic failures remain. The focused set passes **12 suites / 122 cases /
80,929 assertions**. Source 824-file aggregate:
63e679070033631fce4c6a6b1907ac50ee1acf8f3ee3bb88411c3e9e014b46b9.
Guiyom and Clair/Cim source manifests match before/after both profiles.
Evidence and final receipt: build/tmp/inside-border/final/validation-receipt.json;
RED and focused logs are in its parent directory.

Coverage includes zero/tiny/odd/thick/half-alpha outlines at 1/1.25/1.5/2 scales,
outer-silhouette equivalence, asymmetric inner radii, malformed preflight before
pixel mutation, both Scroll_Bar endpoints, retained batches and existing focus
overflow. Scroll_Bar alpha checks reject double painting; command geometry
checks establish seam adjacency, not exhaustive physical-device appearance.
The first exploratory broad invocation lacked DISPLAY and used an unsupported
suite argument; those unrelated native errors are not final-gate results.

On 2026-10-09 at 20:23:41 UTC, the maintainer confirmed that the reported
demo border clipping is resolved after visually checking the actual demo
("Wow. It works well. Haha."). This records acceptance of that reported demo symptom only;
the tested theme, scale and platform matrix were not specified.

The broader desktop Light/Dark and integer/fractional visual acceptance remains open.
Windows/Cocoa native compilation/runtime and physical DPI/driver acceptance
were not run. No commit or push is included in this implementation receipt.

## Original policy checkpoint (historical evidence)

The maintainer activated this work on 2026-10-05 from clean baseline `3eeb98d`;
inventory and contract review preceded source changes. The paused Scroll_Bar-only
proposal is superseded by the common declared-surface policy.

The current contract is owned by
[Theme](../architecture/theme-model.md#38-widget-border-intent), with Frame layout
owned by [Layout](../architecture/layout-model.md#87-non-scrolling-frame).
Twelve concrete Widget types consume one local policy for visibility, independent
Theme/default or explicit uniform width/color, and border-derived geometry.
No generic rectangle, ancestor coupling, per-part registry, cache, resource owner
or DCTR/EBRA mechanism was added. Mutation captures and releases the exact LCBS
boundary, retaining Widget lifetime through off-lock invalidation. The inline Ada
value occupies 32 bytes on the validated FreeBSD target; this is bounded storage evidence, not a throughput
or latency claim. The C value has an explicit 24-byte in-process representation.

Participating border-surface defaults remain unchanged. The demo explicitly
selects Hidden for the Scroll_Bar inside its List View Frame, retaining thumb
clearance. One existing renderer bug
was corrected: Rect now consumes its requested width instead of hardcoding one.
Menu_Bar's default one-unit outline is unchanged; Split_Pane focus now honors its
already-requested Theme width without changing focus state or geometry.

## Original policy verified evidence

Matching frozen-source FreeBSD canonical debug and release each pass **119/119
suites, 1,155 cases and 85,725/85,725 assertions**, with zero failures, errors,
diagnostics or compiler warnings. Both profiles pass demo-build, Ada SDK/Theme
boundaries, C ABI, static/shared C smoke, shared Ada smoke, detached tray tests,
tray acceptance-build and all 40 cleanup-failure probes. The eleven-launcher
fixture passes default, absolute and space-containing output roots.

Evidence, gate audits and unchanged Guiyom/Clair/Cim before/after source manifests
are under `build/tmp/common-border/final4/`. The frozen Guiyom source hash is
`7d85380b9ed684afaa6a4ab952ff4e777b3d8eb5122f3a2216b7a4f1c30704a9`.

The focused suite contributes 7 scenarios / 1,203 assertions: every participant's
default/override/reset, disabled feedback, Hidden geometry, None versus zero
width, malformed intent, finite/unbounded/tiny/extreme geometry, Theme reparent,
concurrent setters/readers/moves, exact C conversion/status, and immutable batches
after policy/Theme changes and destruction. Native coverage compares four scales
on transparent/opaque targets and checks rectangle edge/join width, stroke
restoration and preflight rejection before native pixel mutation. Existing Frame
fractional-alpha seam/clip and interaction/virtualization regressions remain green.

Retained red/green evidence covers a deliberate Hidden-paints mutation, the
previously ignored Rect width, and internal C Constraint_Error misclassification.
The shared Ada gate also caught a public composite default constant being embedded
in the consumer; the library-owned `default_border_policy` value function fixes
that ownership boundary without weakening the gate. Independent review verified
the corrected C failure classification and SDK remedy.

## Inside-paint repair — completed automatically

The reported demo Button edges are ordinary centered strokes cut by the existing
Expander content and Scroll_Viewport viewport clips. Those clips are intentional;
demo padding is not the repair. Inventory also identifies centered ordinary
outlines in Text_Field, Combo_Box/popup, Menu_View, Menu_Bar, Progress_Bar,
Check_Box, Radio_Button, Switch, Image_Button and Tooltip chrome. Tab headers
clip their own centered outlines. Indicator padding can conceal the issue;
centered geometry alone is not evidence that every composition currently clips.

The selected contract paints ordinary borders inside their declared outer shape.
Reuse Frame's `Inset_Rect_Border` and extend the existing immutable rendering
value/Renderer owner only as needed for rounded/circular and joined corners.
Generic centered Rect/Round_Rect, external focus, fill-only shadow/relief,
separators, layout allocation and explicit viewport clipping keep their distinct
meanings. Scroll_Bar rail/end-button joins require dedicated verification.
Theme/policy resolution remains under Widget LCBS; immutable geometry crosses
the existing render handoff. No DCTR control command, EBRA authority, lifetime
owner, cache or manager is needed. Bounded arithmetic, one coverage operation,
paint-state restoration and failure preflight remain mandatory.

Completed implementation and verification sequence:
1. Reproduce Button in an Expander first row and at Scroll_Viewport edges with native
   raster RED coverage, including outside sentinels and inside edge coverage.
2. Implement the smallest shared inside geometry and migrate ordinary surfaces;
   preserve focus overflow and scrollbar joins rather than clipping all paint.
3. Cover zero/tiny/odd/extreme extents, thick/transparent borders, rounded/circular
   geometry, Hidden/None intent and scales 1, 1.25 and 2 with existing fixtures.
4. Run focused then complete debug/release gates, independent diff review and
   synchronize normative owners. Actual desktop visual acceptance remains open.

Comparative references support inside geometry, not adoption of another toolkit's
ownership model: [GTK Snapshot.append_border](https://docs.gtk.org/gtk4/method.Snapshot.append_border.html),
[Qt Fusion style geometry](https://raw.githubusercontent.com/qt/qtbase/6.8/src/widgets/styles/qfusionstyle.cpp),
and [WPF Border](https://raw.githubusercontent.com/dotnet/wpf/main/src/Microsoft.DotNet.Wpf/src/PresentationFramework/System/Windows/Controls/Border.cs).

## Exact next resume

The automated repair and matching-source gates above are complete. The remaining
physical acceptance is
the maintainer's deferred physical-device Light/Dark and integer/fractional visual
batch, including the List View Frame/Scroll_Bar composition, rounded/circular
surfaces, indicator/track boundaries, focus and the corrected Split_Pane focus
stroke. Native pixels and Xvfb do not claim manual acceptance. The
[Demo Application](demo-application.md#current-checkpoint) owns that batch context.
After acceptance, retain the current normative contracts and retire this completed
work roadmap according to the portfolio policy.

# Menu Interaction Roadmap

## Current Checkpoint

2026-10-25: the separate flat externally navigated standalone Window capability
now reuses Menu_View and Window Focus.Context. It does not change the hosted
MI-01..05 cascade contract below. See the [normative standalone contract](../architecture/package-boundaries.md#standalone-menu-window)
and [qualified popup profiles](../architecture/window-size-control.md#supported-popup-profiles).

2026-10-18 focus-return follow-up: whole-chain dismissal now settles semantic
focus before Action callbacks even during Window-routed pointer traversal.
Storage and Snapshot release remain deferred until traversal unwinds; callback
reference counts therefore differ from the older keyboard-only evidence below.
The common contract is owned by
[Widget lifecycle](../widget-lifecycle.md).
[Focus indication](focus-indication.md#current-checkpoint) owns this repair's
matching-source validation and remaining native acceptance.


- Status: **MI-01 through MI-05 are complete as of 2026-09-19.** MI-03 closes
  semantic activation convergence,
  Window-owned direct-row keyboard navigation, top-level Menu_Bar keyboard entry/root
  switching, nested Submenu Right/Left/Escape traversal, active-menu Tab
  containment/final focus return, and the canonical entry-gesture audit. MI-04 closes
  deterministic extreme-scale, bounded-resource, reentry, cleanup, and semantic
  failure validation. The closure audit admitted no new production mechanism.
- **2026-10-01 post-completion popup-hover repair:** a demo report was reproduced
  deterministically through real Window overlay routing. `route_to_overlay` consumed
  popup `Mouse_Motion` before the ordinary Window hover transition ran, so popup
  descendants received motion but no synthesized `Mouse_Enter`/`Mouse_Leave`; as a
  result `Button_Base.hovered` never changed for `Menu_Item_View` rows. The repair
  keeps one Window-owned hover authority for both base-tree and overlay routing,
  publishes authority changes under the existing LCBS boundary, transfers exactly one
  liveness retain to the authoritative target, re-snapshots after `Mouse_Leave`
  callbacks, and retires hover authority before an overlay subtree is destroyed. No
  menu-specific manager, second hover cache, backend special case, DCTR change, or
  EBRA change was introduced. The focused Menu lifetime suite passes, the
  debug/release opt-in Menu stress gate passes **5/5 cases / 18/18 assertions**,
  including 100,000 Window-routed popup hover transitions, in
  **75.098s / 56.589s**; the demo rebuilds successfully.
- MI-02 extends the existing Window Presentation authority from one root popup to one
  bounded root-to-leaf popup chain. The Window LCBS boundary remains the single logical
  authority; DCTR transport is unchanged and EBRA remains unaware of Menu semantics. No
  menu manager, registry, task, timer, nested event loop, native-menu dependency,
  second focus subsystem, or mutable global state was added.
- The active chain has the explicit transient bound
  `MAX_POPUP_CHAIN_DEPTH = 16`. A fixed-size Window-owned id array stores the chain;
  index 1 is the sole authoritative root id, so there is no parallel root-id mirror.
  This bound limits only simultaneously published popup nodes and does **not** limit
  Menu model or immutable Snapshot topology.
- Child publication reuses the existing popup prepare/measure/arrange/clamp path.
  Publishing one child preserves all ancestors through its parent, replaces only the
  previous descendant suffix, and permits at most one active child per depth. Root
  replacement retires the complete older chain. Outside press and Action activation
  retire the complete chain; pointer movement onto an Action row retires only deeper
  descendants.
- Menu_View remains the nested popup object rather than introducing another popup
  wrapper hierarchy. A nested Menu_View owns one independent live retain on the submenu
  row that opened it plus its retained Snapshot. Retirement clears that row's persistent
  open presentation before final ownership release. Repeated entry on the already-active
  submenu is a semantic no-op and preserves the popup id.
- Action availability and pointer navigation are intentionally distinct. An
  activation-disabled Action row remains an enabled/hit-testable Menu_Item_View so
  pointer navigation can close a stale descendant cascade, but it receives no Action
  release listener and draws with the disabled presentation role. Generic Widget
  disabled semantics remain unchanged.
- Publication failure remains transactional. Overlay-id exhaustion, stale-parent
  publication, and one-past depth rejection fail before candidate ownership or ancestor
  authority changes. A failure after publication raises `Popup_Published_Failure`;
  the newly published chain remains authoritative while older cleanup/reclaim follows
  the existing deferred Widget/Session path.
- Deterministic MI-02 coverage proves root/ancestor retention, sibling suffix
  replacement, root replacement, Action/outside dismissal, disabled-Action descendant
  close, placement through the existing popup clamp path, exact depth-16 admission and
  depth-17 rejection, overlay-id exhaustion rollback, post-publication old-child cleanup
  failure, and exact-once three-node Window/Session teardown. A retained stale root is
  also rejected **1,000 consecutive times** without changing newer chain authority, and
  an equivalent active submenu is entered **1,000 times** without reconstruction.
- Menu_Bar integration is exercised through real Window routing while a child cascade is
  active: sibling header hover replaces the complete prior cascade, sibling click
  switches roots in one gesture, and final dismissal clears top-level open-state
  presentation. Existing Combo_Box popup and Theme Menu tests remain green.
- Current-head focused Xvfb validation is identical in debug and release:
  Tests.Menu_Presentation_Lifetime, Tests.Window_Overlay_Activation,
  Tests.Combo_Box_Popup, and Tests.Theme_Menu_Metrics pass **4/4 suites,
  41/41 cases, and 246/246 assertions**.
- **2026-09-23 focus-admission regression closure:** the maintainer-run Debian native
  full regression passes **112/112 suites, 924 cases, 4,780/4,780 assertions**.
  `Tests.Window_Overlay_Activation` now controls `active_focus_request` explicitly in
  the reference runtime and inspects Session `Request_Focus` admission directly. This
  keeps overlay/plain-window policy testing at the Window-owned boundary and avoids
  treating reference-backend command consumption as part of a fixture that deliberately
  has no native control consumer.
- MI-05 pins committed Clair revision
  `ffe611280ba947f4ece27ff43fbf437fa54da311` in a clean
  `build/tmp/` export and validates through a temporary project mirror, leaving
  the live dirty `../clair` worktree untouched. That committed Clair revision
  already removed the former `Clair.File` descriptor alias; Guiyom Display
  backends now converge on the existing cross-platform `Clair.IO.Descriptor`
  contract already owned by abstract `Guiyom.Display.get_fd`. No DCTR/LCBS/EBRA state,
  descriptor ABI, filesystem dependency, or native lifetime rule changes.
- Pinned-Clair full restricted debug/release runs are identical:
  **109 suites / 749 cases / 3,747 assertions**, with all **3,747/3,747 assertions
  passing** and the unchanged 21 errors limited to the no-display XCB/peer environment
  boundary.
- Pinned-Clair full Xvfb `-noreset` debug/release runs are also identical:
  **109 suites / 855 cases / 4,349 assertions**, with **107 suites and
  4,348/4,349 assertions passing**. The only failures are the pre-existing
  Tests.Theme_Control_Metrics `Round_Rect` expectation and Tests.Thread_Stress
  native-size prerequisite. Menu_Presentation_Lifetime, Menu_Snapshots,
  Window_Overlay_Activation, Display_Xcb, Xcb_Clipboard, and Xcb_Key_Input_Contract
  all pass on the pinned dependency.
- The pinned-Clair opt-in Menu stress gate passes **4/4 cases / 15/15 assertions** in
  debug and release at about **57.1s / 44.4s** on this host. The existing demo also
  builds and links successfully against the same clean committed Clair tree.
- Existing unrelated `third-party/skia` worktree state remains untouched.
- MI-04 now has a dedicated opt-in `menu-interaction-stress` executable rather
  than adding extreme workloads to the ordinary generated test registry. The registry
  explicitly excludes `tests/stress` and remains at 109 suites. This keeps normal
  regression latency stable while retaining a deterministic maintained extreme-scale
  gate.
- The first MI-04 stress slice executes 100,000 equivalent active-header hover events,
  100,000 real Window-routed Menu_Bar Right transitions between two roots, and 100,000
  real Window-routed Menu_View Down transitions between two selectable rows. Ten
  periodic root-switch checkpoints require exactly one overlay and chain depth one.
  Final observations require exact focus parity, stable popup identity on no-op/row
  traversal paths, stable Menu_Bar/header/row active-reference counts, and zero overlay
  storage after dismissal.
- The dedicated MI-04 stress gate passes **4/4 cases and 15/15 assertions** in debug
  and release after topology scaling, Snapshot projection, 10,000 complete
  Action-cycle, and 100,000-transition coverage. Current-host runtime is about
  **58.9 seconds debug / 44.9 seconds release**. The runtime cost remains sufficient
  reason to keep this gate opt-in; no retain/overlay growth or authority drift is
  observed. No alternate current-item authority or mutable interaction cache was added.
- MI-03 focus/key audit confirms that the existing Ada LCBS path is the correct owner:
  Window owns one `Focus.Context`, `dispatch_root_event` routes
  `Key_Press`, `Key_Release`, and `Key_Cancel` to the focused Widget,
  and ordinary Tab traversal already uses the same Focus authority. No second menu
  dispatcher or focus graph is required.
- The final MI-03 entry-gesture audit closes without another implementation slice.
  Standard V1 provides `Standard_Alt`, but a closed Menu_Bar is normally a sibling of
  the focused Widget and current Window key routing has no unhandled-key propagation or
  portable unfocused-command target discovery. Automatically entering Menu_Bar mode on
  bare Alt would therefore require either a Window-to-Menu special-case tree scan or a
  registration/routing authority that does not yet exist. Both are rejected here.
- F10 and a keyboard Context-Menu key have no Standard V1 identity. Printable
  letters/digits/punctuation are intentionally not Standard keys, and the key/modifier
  contract explicitly assigns accelerator normalization above the model-qualified
  logical observation rather than to low-level key projection. Menu code therefore does
  not reinterpret XKB keysyms, Win32 VK values, or other model-specific identities to
  synthesize F10, mnemonics, accelerators, Shift+F10, or context-menu entry.
- Alt/F10 menu-mode entry, label mnemonics, application accelerators, and keyboard
  context-menu invocation remain one explicit future integration dependency on a
  generic portable shortcut-normalization/routing contract. That future contract must
  serve non-Menu consumers too; it must not be introduced as a Menu registry or second
  key system merely to claim keyboard completeness.
- The first MI-03 implementation slice converges Menu Action/Submenu activation on
  `Menu_Item_View`'s existing `Button_Base.on_clicked` transition.
  `Menu_View` no longer installs raw mouse press/release listeners for semantic
  Action/Submenu activation. A matched pointer press/release and a matched Enter/Space
  press/release now reach the same borrowed semantic callback only after
  `Button_Base` has validated the activation. An unmatched release executes
  nothing, and 1,000 repeated key presses before one release still execute/publish
  exactly once. Activation-disabled Action rows remain enabled/hit-testable for pointer
  cascade navigation but are not focusable and have no activation callback.
- These MI-03 slices remain entirely Ada because Menu interaction, Widget lifetime,
  `Button_Base`, Window focus, and popup-chain authority are already Ada-owned LCBS
  state. Adding a C boundary here would add lifetime/error surface without adding a
  required capability.
- DCTR/LCBS/EBRA placement is explicit: **DCTR remains unchanged** and carries no menu-current
  or focus state; **LCBS Window `Focus.Context` is the sole keyboard-current
  authority** for ordinary and popup descendants; **EBRA remains unaware of menu
  topology/current-item semantics** and continues to project native input into the
  canonical event model only.
- The second MI-03 slice structurally closes the focusability invariant before adding
  Menu navigation. `Focus.Context.request_focus` now rejects both disabled and
  non-focusable targets, and `Widget.set_focusable(False)` retires existing focus
  through the same LCBS authority. No Menu-specific admission exception is needed.
- Popup Menu rows require no overlay focus graph: popup publication already attaches the
  retained Menu_View subtree beneath its Window LCBS boundary. Internal
  `Window.Presentation.advance_focus_within` verifies that the supplied scope
  resolves to that exact Window boundary and rejects a foreign scope before delegation.
- Menu_View Up/Down/Home/End now map only to
  `Focus.Direction` = Previous/Next/First/Last. The existing generic scoped
  traversal performs eligibility, wraparound, and focus publication. Separators and
  activation-disabled Actions are skipped because they are non-focusable. No Menu
  current-index cache, sibling scan, second traversal engine, dispatcher, registry, or
  mutable global state was added.
- Generic Focus First/Last behavior, enabled-but-non-focusable programmatic rejection,
  focused-to-non-focusable demotion, popup-descendant focus, foreign-scope rejection,
  Up/Down wraparound, Home/End, disabled/separator skipping, no accidental Action
  execution, and exact teardown are deterministic tests.
- Per-key movement intentionally reuses the existing scoped hierarchy traversal instead
  of adding a speculative selectable-row index. MI-04 owns measurement of the admitted
  extreme menu size and 100,000-transition workload; if that evidence shows the shared
  traversal is materially unbounded, add the smallest owner-local immutable/indexed
  aid there rather than a second current-item authority.
- The third MI-03 slice adds top-level keyboard entry without another Menu mode state.
  Enter/Space open a root on Button_Base's existing matched key release; Down opens the
  root and transfers focus to its first selectable row; active Left/Right switch among
  enabled/visible/focusable root headers with wraparound. When pointer hot tracking has
  already changed the root while keyboard focus still names an older header, the
  authoritative Window root popup wins: Enter/Space preserve it, Down enters it, and
  Left/Right advance from it.
- Root switching selects the candidate from the existing structural header row and
  immutable Snapshot only; there is no cached header index/current-header authority.
  Publication happens before keyboard-focus commit so a pre-publication failure
  preserves both the old root and old focus. If publication committed but subsequent
  focus publication fails, the path reports `Popup_Published_Failure`, preserving the
  committed-state distinction. Injected Focus_In failure and overlay-id exhaustion
  cover both sides deterministically. The root-header scan is bounded by direct header
  count and remains intentionally unindexed until MI-04 measures the 100,000-switch
  workload.
- The fourth MI-03 slice adds nested keyboard traversal without adding a stack.
  Right on a focused Submenu row reuses the existing semantic submenu activation, then
  focuses the first selectable row of the authoritative child popup. Left and Escape
  first retire an already-visible child suffix of the focused level; otherwise the
  nested Menu_View's retained `popup_anchor` is the reverse provenance used to
  close that level and focus its parent Submenu row. Root Escape retires the complete
  chain through the same Window cleanup authority used by other dismissal paths.
- Pointer-open and keyboard-open cascades therefore share one Window popup chain and one
  Focus.Context. Deterministic coverage descends File -> Recent -> Projects to depth 3,
  closes one level with Left, closes levels/root with Escape, and proves that Left on a
  parent row with a pointer-open child trims only that child suffix.
- This slice also closes a generic Focus lifetime invariant exposed by retained popup
  rows: when Focus.Context replaces a logically-destroyed old target, event dispatch
  may be rejected by the target's lifetime guard before its Focus_Out hook runs.
  Focus.Context now always normalizes the old Widget's `is_focused` presentation
  mirror to False after authority replacement. The authority itself remains
  Focus.Context; no second lifetime/focus state is introduced.
- The fifth MI-03 slice keeps ordinary Tab/Shift+Tab inside an active menu chain
  without a menu-specific traversal engine. One root-popup policy bit tells Window
  routing to use the **deepest authoritative popup node** as the existing
  `Focus.Context.advance_focus` scope; disabled Actions and separators remain
  skipped through ordinary focusability, including the one-selectable-row wrap-to-self
  case. Popups that do not request containment, including existing Combo_Box
  presentation, retain ordinary Window-wide Tab behavior.
- Final focus return is likewise Window-owned bounded popup lifetime metadata, not a
  registry. A root popup may retain exactly one invocation target before publication;
  an explicit target must resolve to the same Window LCBS boundary, while Context_Menu
  may capture the Window's current focus. Menu_Bar roots retain their exact header and
  standalone Menu_View roots retain their invoking row. Child popups create no
  independent return target.
- Overlay cleanup carries one exactly-once focus-redirection obligation alongside its
  existing Widget/owner cleanup obligations. Focus is first expelled from a retiring
  popup subtree, then restored only when the retained return target remains a valid
  focus target. A logically retired target cannot be revived: focus remains null after
  failed restoration. Root replacement suppresses the old root's restoration while
  still expelling stale old-popup focus, so late cleanup cannot overwrite a newer root;
  Window teardown suppresses restoration entirely. The return retain is released
  exactly once on every cleanup path.
- Deterministic coverage proves root and deepest-popup Tab/Shift+Tab containment,
  disabled-row skipping, foreign return-target rejection before publication,
  still-live return, dead-target non-revival, keyboard Escape return, and pointer
  outside-press return to the same Menu_Bar invocation header. No DCTR/EBRA command,
  C boundary, global menu-mode owner, focus-return registry, second focus graph, or
  additional task/timer was added.
- The second MI-04 slice provides deterministic topology-scaling evidence without
  production instrumentation. Test-only Menu_Bar/Menu_View child packages read the
  exact immutable Snapshots owned by real Widgets and mirror production lookup work.
  Before indexing, the last-root lookup visited **4 -> 256** entries as top-level roots
  grew **4 -> 256**, while direct-child discovery visited **6 -> 258** entries despite
  holding the target submenu's direct-child count at **2**. This established the
  full-Snapshot unrelated-topology dependency that justified a structural change.
- The third MI-04 slice now places one shared safety/admission contract at the immutable
  Snapshot owner: **16,384 total items, 4,096 direct children per Menu, 64 semantic
  submenu edges, and 4,096 label bytes per item**. These are hard safety ceilings, not
  usability recommendations. Exact-bound inputs are admitted; one-past inputs raise
  Constraint_Error transactionally and leave the Snapshot empty. At the worst label
  ceiling, label payload is bounded to about 64 MiB before allocator/container
  overhead.
- Snapshot capture records one immutable contiguous child range
  (`first_position + count`) for the root and every captured item. This reuses the
  existing BFS layout; no hash table, mutable cache, interaction registry, task, or
  second synchronization domain is introduced. `clear`, `copy`, and
  `exchange` move/copy the topology metadata with item ownership, and failure
  publishes empty item/topology state before external Action release callbacks.
- `copy_subtree` projects only the descendants of a selected parent into a new
  independently-owning immutable Snapshot and remaps that parent to target root
  position 0. `copy` is the root form of the same implementation. Menu_View
  therefore no longer clones unrelated roots/subtrees when opening a Menu_Bar root or
  nested submenu; Action holds and label/topology storage are proportional to the
  selected semantic subtree rather than the whole source Snapshot.
- Menu_Bar now scans only the admitted root direct-child range (at most 4,096), and
  Menu_View scans only the requested parent's admitted direct-child range. Re-running
  the same structural probe keeps root-local work at **4 -> 256** for **4 -> 256**
  roots, while fixed-two-child discovery improves from pre-index **6 -> 258** to
  **2 -> 2** regardless of unrelated roots. Projecting the same first submenu from
  small/large source topology yields owned Menu_View Snapshot lengths **2 -> 2**.
  The 100,000-event workloads remain stable in the same **3 cases / 11 assertions**
  gate.
- The semantic nesting ceiling **64** and transient presentation cascade ceiling
  `MAX_POPUP_CHAIN_DEPTH = 16` are deliberately distinct: Snapshot is shared by
  backend-neutral consumers and may represent a deeper semantic tree, while Window
  Presentation independently bounds how many popup nodes may be simultaneously live.
- DCTR and EBRA remain unchanged. This is Ada semantic Snapshot/LCBS-consumer state only;
  no C boundary, Display command, native backend state, or Menu-specific global owner
  was added.
- The next MI-04 lifetime slice adds **10,000 complete
  open -> Action execute -> semantic dismiss -> reopen cycles** through actual Window
  key routing. Every completed cycle must return popup storage/depth to zero, restore
  the invoking Menu_Bar header focus, preserve exact Menu_Bar/header Widget active-ref
  baselines, and return the Action strong reference count to exactly
  observer + Menu_Bar Snapshot. Final Menu_Bar teardown changes the Action count
  **2 -> 1** and releasing the observer destroys it exactly once. No cycle may borrow
  cleanup from a later reopen to hide a leak.
- The following keyboard-routed semantic reentry slice proves Action callback
  ordering against the same Window authority. In that route the old menu chain
  is already physically retired before the callback begins; during the callback
  the Action strong-ref count is exactly
  **baseline + 1** for the executing hold. The callback publishes a new Menu popup,
  and after the old activation frame returns that exact popup id remains the
  authoritative depth-1 chain. Only the activation hold is then released, returning
  Action ownership to baseline; no stale old-chain cleanup, focus return, or
  post-callback code retires the callback-published authority.
- The final keyboard-routed callback-boundary slice injects both remaining
  semantic failures. If the Action callback raises, the old chain is retired,
  the callback
  exception propagates unchanged, header focus remains authoritative, and the
  activation exception path releases the executing Action hold exactly once back to
  baseline. If the callback destroys the owning Window during the active dispatch,
  `Window.destroy` consumes the public Handle immediately but Session/Window teardown
  may defer child-resource finalization until the dispatch lease unwinds. The callback
  therefore observes exactly **3** strong Action refs (observer + Menu_Bar Snapshot +
  executing hold), then the activation frame returns successfully without any late
  Window/popup access and both the deferred Menu_Bar hold and executing hold are gone,
  leaving the observer-only refcount **1**. Final observer release destroys the Action
  exactly once in both modes. This preserves the existing bounded deferred-teardown
  contract rather than forcing unsafe synchronous child reclamation from callback
  reentry.
- The dedicated stress gate now passes **4 cases / 15 assertions** in debug and release;
  current-host runtime is about **58.9s debug / 44.9s release**. The new Action
  reference-count observation is implemented only in a test child package; production
  Action/Menu state is unchanged.
- The MI-04 closure audit found one documentation/test expectation error, not a
  production interaction defect: callback-time Window destruction runs inside an
  active dispatch lease, so deferred Menu_Bar child finalization keeps its Snapshot
  Action hold until dispatch unwinds. The corrected invariant is **3 refs in callback,
  1 ref after activation return**, and current-head focused debug/release validation
  passes 246/246 assertions.
- **Exact resume:** MI-01 through MI-05 are complete; the 2026-10-01 popup-hover
  repair is also closed at its recorded automated-validation scope. Native visual
  confirmation and the non-blocking keyboard/focus recheck remain with
  `demo-application.md`; automated evidence does not claim those observations.
  Global work selection belongs to the portfolio
  [Active Execution Order](README.md#active-execution-order).

## Goal

Make Guiyom menu interaction behave like a conventional desktop menu while preserving
Guiyom's ownership, failure, DCTR/LCBS/EBRA, embedding, and backend-neutral contracts.

The target is not to clone GTK, Qt, Win32, Cocoa, or any one toolkit. The target is the
small shared desktop interaction contract expected by users:

- a top-level menu opens from its header;
- once a menu-bar root is active, sibling headers switch the active root immediately by
  click and by pointer hot tracking;
- nested submenus form a visible parent/child cascade rather than replacing ancestors;
- pointer and keyboard navigation operate on the same semantic menu state;
- actions execute exactly once only after valid activation;
- Escape/outside dismissal closes the appropriate menu scope;
- keyboard focus is restored predictably; and
- transient menu state is bounded, owner-local, race-safe, and fully retired on
  teardown.

## Normative Inputs

This work must preserve and, where needed, update the existing owners rather than create
parallel rules:

- docs/architecture/architecture-principles.md
- docs/architecture/failure-model.md
- docs/architecture/package-boundaries.md
- docs/architecture/theme-model.md
- docs/UI-DESIGN-GUIDE.md
- existing Window/Widget lifecycle and focus contracts
- existing Guiyom.Menus.Snapshots retained immutable semantic boundary
- existing Guiyom.Widget.Window.Presentation overlay authority

docs/UI-DESIGN-GUIDE.md already requires menus and popovers to support keyboard
navigation, dismissal, and focus return. This roadmap implements that existing
requirement; it does not invent a second UI policy.

## Minimum Design

Use the existing owners and add only the state required to express a real menu
interaction session.

The minimum design shall:

- keep semantic menu data in retained immutable Menus.Snapshots.Snapshot values;
- keep transient popup publication and retirement under the owning Window;
- keep menu interaction state local to the Menu Bar / Menu View / owning Window scope;
- reuse the existing Window input, focus, Widget lifetime, repaint, and overlay
  mechanisms;
- keep pointer and keyboard paths converged on the same semantic activation routines;
- represent only the currently active menu path, not a registry of all menu items;
- perform bounded work per input event;
- execute application Actions only after all internal state/lifetime obligations needed
  for safe retirement have been captured; and
- preserve existing popup publication linearization and reentrant teardown rules.

Do not add:

- a process-global or Session-global menu manager;
- a menu registry;
- a menu-specific thread, task, polling loop, scheduler, or nested event loop;
- a timer merely to mimic another toolkit's submenu delay;
- a native menubar/menu dependency in the backend-neutral Widget contract;
- duplicate menu-model ownership beside Menus.Snapshots;
- a second focus subsystem;
- a second generic popup/overlay framework;
- a C API expansion without a concrete maintained C consumer;
- an accelerator/mnemonic registry as part of this work; or
- animation, delayed hover-open policy, touch-specific gesture policy, tear-off menus,
  multi-column menus, radial menus, or other unrelated menu features.

Immediate hover switching is acceptable for the first complete desktop contract. A
future delay may be considered only after native use demonstrates a concrete need and
must reuse an existing bounded timing mechanism.

## Interaction Authority

### Menu Bar root

A Menu Bar needs one semantic concept: whether one of its top-level submenu headers is
the root of the currently active menu interaction in its owning Window.

Do not introduce a second authoritative active-menu truth that can diverge from Window
popup authority. Prefer deriving or validating the active root against existing Window
presentation ownership/publication state. If a tiny Menu-Bar-local cache is required for
paint or O(1) hot tracking, it must be revision/provenance checked against Window
authority and cleared on every retirement path.

Required top-level behavior:

1. With no active menu root, ordinary hover changes only visual hover state.
2. Pressing/clicking an enabled top-level header opens that header's root menu.
3. Pressing the currently active header dismisses the active menu scope.
4. Pressing a sibling header while a root menu is active replaces the root menu in the
   same gesture; it must not require a second click.
5. Moving the pointer onto a sibling header while a root menu is active switches the
   root menu immediately.
6. Moving from the active header into its popup must not clear the active/open
   presentation of the header.
7. Leaving the menu interaction without entering another header does not open arbitrary
   siblings.
8. Repeated equivalent hover/motion on the already-active header is an O(1) no-op and
   must not reconstruct the popup or churn retains.

Root switching must publish the new popup before or atomically with retiring the prior
root according to existing Window presentation failure semantics. A failed new-root
preparation must not leave a false active-header state or destroy a still-valid old root
unless the failure contract explicitly commits retirement first.

### Menu View item activation

Action, separator, and submenu rows remain distinct semantic kinds.

- Separators are never selectable, focusable, or activatable.
- Disabled/null Actions remain non-activatable and cannot become keyboard-current items.
- Action activation requires one valid menu activation, not a raw unmatched release
  event.
- Pointer and keyboard activation must call one shared internal semantic routine so
  Action lifetime capture, popup retirement, exception propagation, and exactly-once
  execution cannot drift between input methods.
- Opening a submenu must use one shared semantic path for pointer and keyboard
  activation.
- Repeated motion over the same selected item is an O(1) no-op.

The implementation shall not depend on listener ordering to distinguish a real Button
activation from an arbitrary release. If the existing Button_Base.on_clicked hook is the
smallest correct convergence point, refactor Menu_Item_View accordingly rather than
retaining parallel mouse-only listeners.

## Bounded Cascading Popup Chain

Desktop nested menus require more than the current single authoritative popup, but they
do not require a general popup manager.

Extend the existing internal Window presentation owner only as far as required to
represent one active popup chain:

    root menu -> child submenu -> grandchild submenu -> ...

Required properties:

- one owning Window has at most one active menu chain;
- each chain node has exactly one parent except the root;
- opening a sibling submenu at one depth truncates only deeper descendants and preserves
  the ancestors;
- opening a new top-level root retires the complete previous chain;
- an Action terminal activation retires the complete chain before invoking application
  code when required by the existing lifetime contract;
- outside press retires the complete chain;
- Escape retires one level when inside a child submenu and retires the root scope when
  already at the root;
- Window retirement retires every chain node exactly once;
- stale owners, stale popup publication revisions, or retired Widgets cannot mutate a
  newer chain;
- overlay traversal remains bounded and does not scan unrelated Widgets; and
- the existing generic overlay owner remains authoritative for storage, retain/release,
  publication, and reclamation.

The chain must have an explicit finite active-depth bound. MI-02 shall choose and
document that bound after auditing current menu/snapshot constraints. Exceeding the
configured active-depth budget is a controlled resource/policy failure: it must preserve
the already-valid ancestor chain and must not partially publish the over-depth child.

Do not expose overlay ids, popup publication revisions, or chain internals through the
public Menu API.

## Keyboard And Focus Contract

Keyboard navigation must use the existing canonical key model and Window focus
authority. Do not build a parallel menu keyboard dispatcher or alternate focus graph.

The completed baseline must provide:

### Menu Bar

- Enter or Space on a keyboard-reachable top-level header opens that menu.
- Left/Right moves among enabled top-level headers with wraparound while menu mode is
  active.
- If a root menu is open, Left/Right root movement switches the visible root in the same
  semantic transition.
- Down opens the focused/current top-level menu and selects its first enabled item.
- Escape closes the active menu scope.

### Menu View

- Up/Down moves among enabled Action/Submenu rows and skips separators and disabled
  Actions, with conventional wraparound.
- Home/End moves to the first/last selectable row.
- Enter/Space executes an Action or opens a Submenu.
- Right opens a Submenu and selects its first enabled item.
- Left from a child submenu closes that child and returns current selection/focus to the
  parent submenu row.
- Escape closes one child level when nested; at the root it closes the menu interaction.
- Key repeat must not create duplicate popup chains or duplicate Action execution.

### Focus ownership and return

Opening a keyboard-operated menu must establish one predictable menu focus/current-item
state through existing Window focus authority or the smallest internal presentation
extension needed to scope it.

On final dismissal:

- a Menu Bar invocation returns keyboard focus/current-menu position to an appropriate
  live invoker/header;
- a context-menu invocation restores the previously valid focus owner when still live;
- a destroyed/disabled/stale return target is not dereferenced and does not fabricate a
  replacement;
- Window teardown requires no focus restoration callback into retiring Widgets.

Do not let ordinary Window-wide Tab traversal accidentally walk into or out of an active
menu chain in a way that violates menu-mode semantics. MI-03 must decide the smallest
existing-focus-compatible mechanism. If Window needs one internal popup focus-scope
policy, keep it internal to Presentation and make ordinary existing popups retain their
current behavior by default.

### Entry shortcuts and mnemonics

Alt/F10 menu-mode entry, label mnemonics, application accelerators, and keyboard context
menu invocation are desirable desktop conventions but are separate from the core
interaction repair.

MI-03 must first verify whether the existing canonical key/modifier contract can express
the needed entry gestures without a new key system. Add only the smallest direct support
that the existing event model can represent cleanly. Do not add an accelerator/mnemonic
registry merely to complete this roadmap. Any remaining entry-shortcut work shall be
recorded explicitly rather than hidden behind a keyboard-complete claim.

## Pointer Contract

Pointer behavior must remain consistent with Widget capture and popup ownership.

- Press/release activation must preserve the existing captured-Widget safety semantics.
- An Action must not execute from an unmatched release that was never admitted as an
  activation for that row.
- Dragging out of a pressed menu row cancels pressed presentation and must not execute
  the row unless the existing Button capture contract explicitly re-enters and validates
  activation.
- Pointer motion over an open parent popup remains routable even while a child submenu
  is open.
- Pointer motion onto a different selectable submenu row may switch the child at that
  depth without rebuilding ancestors.
- Pointer motion onto an Action row closes only deeper child submenus; it does not
  execute the Action.
- Pointer motion through separators/disabled rows does not execute or focus them.
- Outside press closes the complete active menu chain exactly once.
- Clicking a sibling top-level header while the root is open is treated as a root switch,
  not as an outside-dismissal press that gets swallowed.

No per-motion allocation is permitted after the necessary menu views already exist,
apart from work explicitly required to publish a different submenu/root. Equivalent
motion must remain allocation-free and O(1).

## Resource And Scale Bounds

This roadmap must not treat desktop menus as normally small as a resource contract.

MI-01/MI-02 must audit current menu snapshot and presentation limits before claiming
extreme-scale safety. The audit shall distinguish:

- total captured snapshot items;
- maximum label bytes;
- direct children per Menu View;
- menu-tree depth;
- active popup-chain depth;
- retained Action references;
- live Menu Item Widgets;
- popup overlay entries; and
- work performed per motion/key event.

The immutable Snapshot now owns the shared hard safety contract:
**16,384 total items, 4,096 direct children per Menu, 64 semantic submenu edges, and
4,096 label bytes per item**. Capture remains iterative/cycle-checking and rejects
one-past input transactionally without exposing a partial Snapshot. These ceilings are
resource-safety bounds, not recommendations for ordinary desktop menu size. The
4,096-byte label ceiling combined with the total-item ceiling bounds raw label payload
to roughly 64 MiB before container/allocator overhead.

BFS capture already stores each Menu's direct children contiguously. Snapshot records
only the immutable `first_position + count` range for each parent. Menu_Bar root
lookup is therefore bounded by root direct children and Menu_View submenu construction
by that submenu's direct children, both at most 4,096, rather than by unrelated total
Snapshot topology. No interaction-local cache, global lookup table, mutable index, or
second Widget limit exists.

The semantic nesting bound of 64 is independent of the Window Presentation
`MAX_POPUP_CHAIN_DEPTH = 16`: the former bounds backend-neutral semantic capture,
while the latter bounds simultaneously published transient popups.

All coordinate, count, vector-index, depth, and popup-placement arithmetic remains
checked under existing architecture rules.

## DCTR / LCBS / EBRA

### DCTR

Menu interaction is logical Widget/Window state and should not add Display commands,
Display recovery snapshots, ready slots, or a menu-specific DCTR queue.

Top-level switching, item selection, submenu ancestry, keyboard current item, and
dismissal are not native Display resource state. They must not be serialized through DCTR
merely because the final pixels are rendered by a backend.

If future native-global-menubar integration is required by a concrete platform
consumer, design that separately. It must not distort this backend-neutral desktop menu
interaction contract.

### LCBS

LCBS remains authoritative for mutable Menu Bar/Menu View/Window logical interaction
state, Widget lifecycle, focus, capture, and popup presentation bookkeeping.

Rules:

- no application callback executes while a Menu/Window Widget lock is held;
- no transition simultaneously holds unrelated Widget locks unless an existing
  documented lock order already permits it;
- cross-owner work captures bounded immutable values plus exact live holds, releases the
  first owner, then enters the next owner;
- active-root/current-item/chain-depth state is published only after the corresponding
  popup/focus transition has committed;
- stale publication revisions or retired owners are rejected before mutating a newer
  interaction;
- teardown closes new admission before retiring the chain; and
- cleanup is idempotent only where the owning contract explicitly defines it.

Prefer one authoritative state transition routine per semantic operation:
open/switch-root, open/switch-child, select-item, activate-action, close-level, and
close-all.

### EBRA

EBRA/Display remains unaware of Menu Bar, Menu View, Actions, menu topology, or keyboard
menu semantics.

EBRA continues to:

- deliver normalized native input through existing event boundaries;
- present ordinary render output;
- own backend-native Window resources; and
- report native failures through existing contracts.

Menu interaction must behave identically under Reference/headless tests and each
maintained backend given the same normalized event sequence.

No backend-specific menu event loop, grab manager, native menu object, or pointer polling
is introduced for this roadmap.

## Failure Model

### Internal contract violations

Treat these as internal errors, not fallback:

- a published child popup whose declared parent is not an active ancestor;
- duplicate/cyclic active popup-chain topology;
- stale popup generation/revision mutating a newer menu interaction;
- action execution without a valid retained Action from the owning Snapshot;
- double retirement/release of a chain node;
- impossible current-item index/kind;
- active menu state referring to a retired Menu Bar/Menu View/header; or
- Window/Menu ownership disagreement after a transition that claimed success.

Do not silently close the menu and pretend success after an internal invariant failure.

### Controlled external/resource failures

Allocation failure, configured menu/popup budget exhaustion, or failure to publish a new
popup before commit is a controlled failure.

Required behavior:

- preserve the first causative failure;
- retain a still-valid old root/ancestor chain if the new candidate never committed;
- if publication committed and later repaint/cleanup fails, preserve the existing
  Popup_Published_Failure distinction so callers do not double-free ownership;
- cleanup already-acquired holds exactly once;
- do not execute an Action when activation preparation/retirement failed before the
  semantic execution point; and
- leave the next independent menu interaction usable when ownership is unambiguous.

Application Action.execute failure remains the Action failure. The menu chain may already
be retired by then, but cleanup failures must not overwrite the original Action
exception.

## Reentrancy And Teardown

Assume Action callbacks and other application callbacks may:

- destroy the source Menu model;
- destroy or disable the Menu Bar;
- destroy the owning Window;
- open another popup/menu/dialog;
- mutate Action enabled state;
- reenter Guiyom; or
- raise an exception.

Therefore:

- retain the exact Action before menu-chain retirement can destroy the Snapshot owner;
- do not retain borrowed Menu Model pointers in callbacks;
- do not invoke application code under Window/Menu Widget locks;
- publication/replacement must have a clear linearization point;
- a callback-created newer popup/menu must not be retired by late cleanup from the older
  interaction;
- Window retirement wins over new menu admission; and
- no delayed task/timer may outlive the Window solely for menu behavior.

## Visual State

This roadmap repairs interaction first. It may add only visual state needed to make the
new semantics legible:

- active/open top-level header;
- keyboard-current/selected menu row;
- existing hover/pressed/disabled states; and
- submenu direction indicator consistency.

Use existing Theme semantic colors/metrics. Do not create a Menu-specific public styling
schema in this work.

The active/open header state must remain visible while the pointer is inside the popup
chain. Keyboard-current state must be distinguishable from disabled state and must not
depend only on transient pointer hover.

Broader visual polish remains a separate Theme review.

## Work Packages

### MI-01 - Top-level active-menu contract — COMPLETE (2026-09-18)

The smallest complete Menu Bar root interaction is implemented and validated. The surviving behavior, ownership/failure contract, and final evidence are recorded in Current Checkpoint above.

Required:

- one-gesture sibling click switching;
- active-root sibling hover switching;
- clicking the active header dismisses the root;
- ordinary hover does not open menus when no root is active;
- active/open header presentation remains coherent while pointer enters the popup;
- repeated equivalent motion does not reconstruct/reallocate the popup;
- stale/retired header and Window races are rejected safely; and
- deterministic tests cover switch, toggle, failure-before-publication,
  post-publication failure classification, reentrant destruction, and repeated motion.

Do not add cascading submenus or keyboard menu mode in MI-01.

Completion evidence:

- focused debug/release Menu/Window tests;
- warning-as-error rake test-build;
- applicable Theme-boundary verification if active-state drawing changes;
- full restricted regression with only pre-existing environment failures; and
- native/Xvfb pointer confirmation when available.

### MI-02 - Bounded cascading submenu chain

Extend internal Window Presentation from one menu popup to one bounded active menu
chain without exposing overlay internals.

Required:

- parent popup remains visible while child opens;
- one child per depth;
- sibling child switch truncates deeper descendants only;
- outside press/action/root replacement closes the correct scope;
- placement stays inside existing Window popup bounds;
- active-depth exhaustion fails without corrupting ancestors;
- Window teardown and reentrant popup replacement remain exactly-once; and
- unrelated popup users such as Combo Box and Tooltip retain existing semantics.

Completion evidence includes deterministic chain-depth, replacement, teardown,
allocation-failure, reentrancy, and stale-publication stress plus debug/release full
regression.

### MI-03 - Keyboard navigation, dismissal, and focus return — COMPLETE

Converge keyboard operation with the same semantic menu transitions.

Progress on 2026-09-18:

- existing Window Focus/Key routing is confirmed as the single LCBS authority;
- Standard V1 already represents every core MI-03 navigation/activation key;
- Action and Submenu pointer/Enter/Space activation converge through
  `Menu_Item_View` -> `Button_Base.on_clicked`;
- unmatched release and 1,000-repeat activation cases are deterministic;
- common focus admission now rejects non-focusable as well as disabled targets, and
  focusability demotion retires current focus;
- popup descendants use the same Window `Focus.Context`; foreign scopes are
  rejected at the internal Window Presentation boundary;
- Menu_View Up/Down/Home/End reuse generic scoped Focus traversal with wraparound and
  skip separators/activation-disabled Actions without a Menu current-index cache;
- Menu_Bar Enter/Space/Down and active Left/Right use the same Window root-popup/focus
  authorities, including pointer->keyboard convergence, disabled-header skip,
  wraparound, 1,000-repeat idempotence, pre-publication rollback, and committed
  post-publication focus-failure classification;
- nested Menu_View Right/Left/Escape now reuse the same popup chain plus retained
  popup-anchor provenance, including pointer-open suffix convergence and depth-3
  keyboard descent/ascent;
- active-menu Tab/Shift+Tab uses the deepest authoritative popup as the existing Focus
  traversal scope, and root cleanup owns one bounded retained invocation target for
  live-only focus return across Escape/outside/semantic dismissal;
- logically-retired old focused Widgets cannot retain a stale `is_focused=True`
  mirror after Focus.Context authority replacement;
- the entry-gesture audit rejects Menu-specific F10/Alt/mnemonic/accelerator/context-key
  synthesis because Standard V1 and current focused-only routing do not provide the
  necessary portable identity/target-discovery contract; and
- DCTR and EBRA remain unchanged, and no C boundary, menu manager, popup stack, shortcut
  registry, second dispatcher, traversal engine, or focus graph was added.

Required baseline:

- Menu Bar Enter/Space/Down and active Left/Right;
- Menu View Up/Down/Home/End;
- Enter/Space Action/Submenu activation;
- Right child open;
- Left child close/parent return;
- Escape level/root dismissal;
- predictable focus/current-item publication;
- final focus return when the target remains live;
- no ordinary Tab traversal escape that violates active menu-mode semantics;
- key-repeat idempotence; and
- pointer/keyboard switching without divergent state.

Entry-gesture audit result: no additional Menu-specific core implementation is admitted.
`Standard_Alt` exists, but closed-menu target discovery does not; F10/context-key and
printable mnemonic/accelerator identities are not portable Standard V1 keys. The
remaining entry-shortcut work is explicit follow-up on a future generic shortcut
normalization/routing contract.

### MI-04 - Extreme-scale and failure validation — COMPLETE (2026-09-19)

First three deterministic stress slices complete on 2026-09-19:

- `tests/stress` is excluded from the ordinary generated registry and built/run
  through the dedicated `guiyom_menu_interaction_stress.gpr` /
  `menu-interaction-stress` gate;
- 100,000 equivalent hover events preserve the active root popup id and Menu_Bar/header
  active-reference counts;
- 100,000 Window-routed sibling root switches preserve one-overlay/depth-one authority,
  exact even-parity final focus, and active-reference counts;
- 100,000 Window-routed row transitions preserve popup identity, exact final focus, and
  row active-reference counts;
- dismissal after both workloads returns overlay count to zero;
- deterministic test-only topology probes add no production counter/state. Before
  indexing they measured root-position work **4 -> 256** for **4 -> 256** roots and
  direct-child work **6 -> 258** with only **2** target children; after Snapshot
  indexing root-local work remains **4 -> 256** while direct-child work is **2 -> 2**;
- Snapshot now admits at most **16,384 items / 4,096 direct children / 64 semantic
  submenu edges / 4,096 label bytes**, with exact-bound success and one-past
  transactional rejection covered in ordinary regression;
- projected Menu_View ownership also remains local: the selected first submenu owns a
  Snapshot of length **2** for both 4-root and 256-root source topology, proving
  unrelated source labels/Actions/topology are not copied into the popup view;
- 10,000 complete open/Action/dismiss cycles use real Window key routing and require
  popup count/depth zero, exact header focus return, stable Menu_Bar/header Widget
  active refs, exact Action refcount restoration after **every** cycle, and exactly-once
  final Action destruction;
- debug/release stress now passes **4 cases / 15 assertions**; measured current-host
  runtime is roughly **58.9s debug / 44.9s release**, so the gate remains opt-in; and
- no mutable interaction index/current authority was added: lookup metadata is immutable
  Snapshot-owned `first+count` topology derived during capture, and Action refcount
  observation exists only in the test child package.

Closure audit on 2026-09-19 maps every required hostile-but-valid condition to
maintained deterministic evidence:

- 100,000 root sibling switches, equivalent hover events, and keyboard transitions
  preserve exact authority/refcount/focus baselines in the opt-in stress gate;
- 10,000 complete open/Action/dismiss cycles restore popup, focus, Widget, and Action
  ownership after every cycle;
- Snapshot exact-bound/one-past tests cover 4,096 direct children, 16,384 total items,
  64 semantic submenu edges, and 4,096 label bytes;
- Window overlay tests cover exact active cascade depth 16, depth-17 rejection,
  preparation/publication/cleanup failure, exact-once teardown, stale-root rejection,
  and failed-old-child cleanup without retiring a newer chain;
- Menu semantic tests cover callback reentry that publishes a newer popup, callback
  failure propagation, and Window destruction during Action activation with the
  bounded active-dispatch deferred-teardown invariant;
- structural probes prove Menu_View direct-child discovery is independent of unrelated
  Snapshot topology after the immutable child-range index; and
- existing Combo_Box/Theme Menu focused suites remain green on the current head.

No additional production cache, index, manager, registry, task, DCTR/EBRA state, or C
boundary is justified by the closure evidence. The immutable Snapshot child-range
metadata remains the only representation aid admitted by MI-04.

### MI-05 - Native acceptance and contract closure — COMPLETE (2026-09-19)

Historical MI-05 execution policy (2026-09-19):

- Guiyom validation must not depend on the concurrent dirty Clair worktree. Pin the
  latest committed Clair revision observed at MI-05 start,
  `ffe611280ba947f4ece27ff43fbf437fa54da311`, export that committed tree into
  Guiyom-controlled `build/tmp/`, and use only that clean source tree for MI-05
  automated rebuild/regression work. Do not modify, reset, stash, switch, or otherwise
  disturb the live `../clair` worktree.
- Sonbal remains intentionally isolated from the user's desktop authorization. Do not
  weaken X/Wayland authentication or file permissions. Automated headless/Xvfb work is
  performed under Sonbal; any checklist item that requires the real authenticated
  GNOME/Xwayland desktop is requested from the operator as the smallest reproducible
  manual acceptance step, and operator evidence is recorded separately.
- The authorized 2026-09-07 Menus & Dialogs review remains historical presentation
  evidence only because it predates final active-root hot switching, cascading,
  keyboard navigation, Tab containment, and focus-return semantics.

Recorded MI-05 execution order:

1. create and verify the clean committed-Clair export under `build/tmp/`;
2. rebuild and run maintained debug/release automated regression against that pinned
   Clair tree, including focused Menu/Window and opt-in Menu stress evidence;
3. prepare a minimal native-operator checklist executable/path and request only the
   desktop-authenticated observations Sonbal cannot perform;
4. record Light/Dark, non-unit scale, rapid interaction, pointer/keyboard, cascade,
   dismissal, and focus-return evidence without conflating operator evidence with
   headless evidence; and
5. close MI-05 only after roadmap/architecture contract review confirms no native
   observation disproves the existing DCTR/LCBS/EBRA design.

Steps 1-3 are complete. The operator binary is
`build/tmp/mi05-project/guiyom/build/bin/x86_64-linux-gnu/debug/guiyom-demo`.

On Unix, the existing Default Runtime selects Wayland whenever
`WAYLAND_DISPLAY` is non-empty and selects XCB when only `DISPLAY` is
present. Therefore an ordinary launch from the authenticated GNOME Wayland terminal is
the first native pass; a second launch with `WAYLAND_DISPLAY=` is the Xwayland/XCB
pass without adding a test-only backend switch.

The 2026-09-19 authenticated GNOME Wayland operator pass now records the following
native evidence separately from headless/Xvfb results:

- moving the pointer onto the preview `Submenu` row, without clicking, opens its
  child menu beside the parent while the parent remains visible;
- activating `Nested Action` closes the menu chain and the Action executes exactly
  once;
- the Light/Dark presentation pass showed no reported Menu regression;
- the desktop is running at **200% HiDPI scale**, satisfying the current non-unit-scale
  acceptance opportunity; and
- approximately 20 rapid open/switch/close repetitions showed no stuck Menu, stale open
  presentation, crash, or diagnostic.

Keyboard navigation/containment/focus-return requires a later operator recheck and is
intentionally not marked accepted. Top-level File/Edit/Help sibling click/hot-tracking
and outside-dismissal evidence also remain unclaimed unless explicitly observed; do not
infer them from the successful rapid-use pass.

The 2026-09-19 authenticated Xwayland/XCB operator pass also reports the requested
interaction-critical checks as working at **200% HiDPI scale**: File/Edit/Help root
opening and switching, active-root pointer tracking, outside dismissal, Light/Dark
presentation, and rapid repeated open/switch/close use showed no stuck/stale Menu,
crash, or diagnostic. The operator explicitly requested a later recheck of
**Nested Action hover-related behavior**. That observation is left intentionally
unclassified here; do not infer a pass or a defect until it is reproduced and described
more precisely.

MI-05 is complete. The maintainer accepted the accumulated automated plus
Wayland/Xwayland native evidence as sufficient to close the cross-cutting acceptance
gate. The two remaining native rechecks are intentionally non-blocking widget follow-up
owned by the Menus & Dialogs section of `demo-application.md`:
(1) Wayland Menu_Bar/Menu_View keyboard/focus confirmation, and
(2) Xwayland/XCB preview Menu_View/Nested Action hover-related confirmation.
Neither item keeps this roadmap active; only a reproduced contract violation may open
the smallest relevant widget slice.

**MI-05 closure resume:** return to the portfolio index. The native-only rechecks
remain with `demo-application.md`; the later popup-hover repair and its validation
limits are recorded below.

Checklist:

- File/Edit/Help root open;
- one-click sibling root switch;
- active-root sibling hover tracking;
- active header remains visibly open while pointer is in menu;
- nested submenu cascade keeps parent visible;
- moving among sibling submenu rows replaces only descendants;
- Action execution closes the menu and occurs once;
- outside click closes the complete chain;
- full keyboard navigation and Escape semantics;
- focus return;
- Light/Dark presentation;
- non-unit scale; and
- repeated rapid open/switch/close use without stale state or diagnostics.

Linux Wayland/Xwayland and FreeBSD X11 are both relevant maintained Unix acceptance
opportunities. A missing authenticated native environment is an environment gate, not
evidence that the interaction is unsupported.

Post-completion housekeeping:

1. surviving generic popup/focus/menu contracts should move into the appropriate
   normative architecture/UI documents before this detailed roadmap is deleted;
2. `docs/roadmaps/README.md` owns the final evidence and global resume point;
3. the two non-blocking native rechecks are owned by `demo-application.md`; and
4. active development returns to portfolio-level work selection.

This roadmap is complete and no longer an active execution owner. Keep it only until
the surviving normative contracts are transferred, then remove it under the roadmap
retirement rule.

## Post-completion defect repair — popup hover routing (2026-10-01)

The previously unclassified popup-row hover observation is now a reproduced
backend-neutral Window routing defect rather than an XCB-specific behavior.

Failure model:

- popup hit testing selected the correct overlay root and delivered
  `Mouse_Motion` into the popup subtree;
- `route_to_overlay` then returned `Routed_Consumed`, so the base-tree-only
  `update_hover_target` path never ran;
- `Menu_Item_View` inherits `Button_Base`, whose transient hover presentation is
  driven by `Mouse_Enter`/`Mouse_Leave`, not by raw `Mouse_Motion`; and
- an overlay could therefore be clickable and fully routed while its rows never
  entered the Hovered presentation state.

Repair contract:

- one Window `hovered_widget` remains the sole hover authority across the base
  tree and all active overlays;
- overlay routing supplies its already-selected popup root and local pointer
  coordinates to the same descendant hover resolver used by ordinary Window
  routing;
- the authoritative target swap is committed under LCBS, and the resolved
  candidate retain transfers to Window ownership exactly once;
- callbacks execute outside the Window lock; after `Mouse_Leave`, the current
  authority is re-snapshotted before `Mouse_Enter` so callback-driven popup
  retirement/replacement cannot force use of a stale target; and
- overlay cleanup clears any hover authority inside the retiring subtree and
  delivers `Mouse_Leave` before destruction, preventing retained stale popup
  descendants.

Maintained evidence:

- `Tests.Menu_Presentation_Lifetime` now drives motion through the real Window
  overlay route, requires the popup row to become hovered, and verifies popup
  retirement clears hover state;
- the opt-in Menu interaction stress suite adds 100,000 alternating
  Window-routed popup-row hover transitions with stable popup identity and
  exact active-reference baselines; the current debug/release runs pass
  **5 cases / 18 assertions** in **75.098s / 56.589s**; and
- `rake test-build`, the focused Menu lifetime suite, and `rake demo-build`
  pass on the current Linux host. The full headless runner executes **113
  suites / 827 cases / 4,569 assertions** with all **4,569/4,569 assertions
  passing**; its 21 suite errors are the existing unavailable XCB/peer display
  environment boundary. An isolated Xvfb `-noreset` run then passes **113/113
  suites / 943 cases / 5,363/5,363 assertions** with zero failures. Full native
  visual confirmation remains a desktop-environment acceptance opportunity
  rather than an implementation dependency.

This repair reopens and closes only the Window/Menu hover-routing slice. MI-01
through MI-05 remain complete; DCTR transport, EBRA execution-boundary semantics,
Menu model/Snapshot semantics, popup-chain bounds, and public APIs are unchanged.

## Completion Criteria

The cross-cutting Menu Interaction roadmap is complete. The two native-only rechecks
transferred to `demo-application.md` are widget-level confirmation opportunities,
not unsatisfied architecture/interaction criteria; deterministic coverage already owns
the underlying keyboard/focus and submenu interaction contracts.

Menu Interaction is complete only when all of the following are true:

- top-level sibling click and active-hover switching match the contract above;
- nested submenus form a bounded cascade;
- pointer and keyboard use shared semantic activation paths;
- keyboard navigation, dismissal, and focus return satisfy the UI design contract;
- Actions execute exactly once with retained-snapshot lifetime safety;
- no menu-specific manager/task/registry/native dependency was introduced;
- DCTR remains unchanged unless a concrete, documented requirement disproves that design;
- LCBS ownership and Window popup publication remain race-safe and reentrant;
- EBRA remains menu-semantics-free;
- resource/depth/work bounds are explicit and stress-validated;
- failure injection preserves primary errors and exactly-once cleanup;
- existing popup-consumer regressions remain green;
- relevant native acceptance is recorded separately from headless evidence; and
- roadmap/current-resume documentation is updated before the closing commit.

# Wayland Backend Roadmap

## Current Checkpoint

- **Qualified borrowed input-context integration:** the public Ada
  Wayland_Host facade reuses the existing Provider/Runtime/Session, exact target,
  Window/Renderer and return/retirement owners. Installed static/shared consumers
  and isolated Sway mapping/input/focus/deactivation/loss qualify only the
  [declared popup profiles](../architecture/window-size-control.md#supported-popup-profiles).
  General auxiliary/ordinary capability remains False; fixed extent/unit scale,
  one-shot target, missing outside/fitting authority and unverified compositors
  remain explicit limits, not an unfinished substitute API or Nimf-specific path.
  Native lifecycle contracts belong to
  [Runtime](../architecture/runtime-model.md#private-borrowed-wayland-no-window-binding);
  [build/test procedures](../build-system.md#native-facade-and-isolated-sdk-consumer-aux-11-a4a)
  retain separate synthetic, SDK and actual compositor oracles. This delivery
  does not change the independent owned-connection WB gates below.

- **2026-10-01 CSD control geometry and circular chrome:** the reactivated
  Wayland CSD polish now preserves the unified control geometry from e0674ac
  while replacing only the painted control face. The 18-pixel control
  allocation, 3-pixel inter-control gap, radius-plus-gap trailing inset, hit
  regions, and minimize/maximize/close behavior are unchanged. Backend-local
  visual geometry now follows the current circular Image_Button chrome model:
  the canonical two-logical-pixel bottom relief is reserved inside each control,
  the front face is a true circle centered in the remaining area, and Pressed
  moves the face and glyph down by one logical pixel while consuming the same
  amount of visible depth. At 1x this produces a 16-pixel circular face inside
  the existing 18x18 control rectangle with two pixels of bottom relief; at 2x
  the corresponding values are 32, 36x36, and four pixels, with two physical
  pixels of press travel. Hover still changes only visual state and requests
  redraw through the existing backend-owned path. Active-window face, outline,
  and glyph grays mirror the current Guiyom light Button presentation locally;
  inactive chrome retains the existing subdued backend grayscale. No Widget,
  Theme, Renderer, DCTR/LCBS, task, queue, cache, mutable global, or new EBRA
  owner was introduced into Display; CSD remains backend-owned.
  Deterministic coverage now drives the same visual-geometry helper used by
  painting and verifies normal/pressed relief geometry at 1x and 2x while the
  existing 1x/1.25x/1.5x/1.75x/2x tests continue to prove unchanged button
  placement, spacing, trailing clearance, and hit regions. Warning-as-error
  rake test-build and rake demo-build pass. The restricted full rake test
  run executes 113 suites / 827 cases with **4,568/4,568 assertions passing**,
  zero assertion or diagnostic failures, and only the same 21 known
  XCB/display-authorization errors; Tests.Wayland_Contracts passes.
  A follow-up restore-glyph refinement removes the two complete overlapping
  window outlines used while maximized. The foreground window remains a full
  square, while the rear window is represented only by its top and right edges,
  preserving the familiar two-window restore metaphor with substantially less
  interior line overlap. The existing maximize square, control geometry, hit
  testing, state transitions, relief, and spacing are unchanged. After this
  refinement, warning-as-error rake test-build and rake demo-build pass; the
  restricted full rake test remains at 4,568/4,568 assertions with the same
  21 known XCB/display-environment errors and Tests.Wayland_Contracts passing.
  **Exact Wayland resume:** in the maintained GNOME Wayland session, run the
  demo and visually confirm the circular faces, bottom-only relief, hover
  presentation, one-logical-pixel press travel, the simplified foreground-square
  plus rear-top/right restore glyph, and unchanged control spacing /
  close-button trailing clearance; include the maintained fractional/HiDPI
  scale if available. This is a bounded visual acceptance gate only and does not
  reopen WB-01 through WB-06 architecture work or change the portfolio's macOS
  Active Execution Order.

- Status: WB-01 Provider/default-runtime integration, WB-02 mapping/rendering
  and lifecycle acceptance, WB-03A/B/C decoration negotiation/client-side
  fallback/visual polish, WB-04 surface-local integer/fractional HiDPI, WB-05
  extreme-scale/failure-path audit, and WB-06 Native Size-Control Parity are
  complete. WB-06 was reactivated by a concrete Debian Wayland consumer failure
  on 2026-09-07 and received authorized native acceptance on 2026-09-08. WB-01
  through WB-06 are accepted at their recorded checkpoints on the authorized
  GNOME Wayland desktop. The native server-side decoration path remains
  environment-dependent because current Mutter does not advertise the decoration
  manager.
- A 2026-09-07 Debian GNOME Wayland `rake demo` run provides the concrete
  WB-06 trigger: startup reached `Guiyom.Widget.Window.set_size_limits` and raised
  `Program_Error` because Wayland advertised no native size-control capabilities.
  FreeBSD/XCB accepts the same demo call. Standard xdg-shell has no ordinary
  client-selected exact `set_size`, so `client_size_request` remains unsupported.
  WB-06 now implements the protocol-supported subset: Wayland advertises
  `size_limits => True`, `resizable_control => True`, maps explicit limits through
  `xdg_toplevel.set_min_size` / `set_max_size`, and represents fixed mode with one
  min=max anchor. Backend-neutral mutation/command/recovery gates now treat all
  three capability bits independently rather than requiring the XCB all-or-nothing
  set. The demo was not weakened with an exception catch or XCB fallback.
- Wayland stores application limits in client-area coordinates and converts them
  to xdg-shell window geometry only while Guiyom CSD is visible. Unset zero values
  remain zero; finite conversions are checked before protocol requests. A Window-
  local CSD-mode cache avoids resending unchanged min/max hints on ordinary
  configure/resize traffic. Explicit size-control commands commit the double-
  buffered xdg-toplevel state on the existing Wayland backend task, which also
  serializes pending presentation, so the limit commit cannot interleave inside
  an attach/damage/present sequence.
- WB-06 automated validation is complete. Debug/release warning-as-error
  `rake test-build`, `rake demo-build`, Ada SDK/Theme checks, static/shared C smoke,
  C ABI verification, external Ada shared-consumer smoke, and `rake systray-test`
  pass. The restricted runner executes 91 suites / 517 cases with 2,659/2,659
  assertions passing plus only the known 21 XCB authorization errors. Xvfb executes
  91 suites / 629 cases with 3,340/3,341 assertions; its sole failure remains the
  pre-existing `Tests.Thread_Stress` native-size prerequisite. The expanded
  `Tests.Wayland_Contracts` covers partial capabilities, server/CSD mapping, fully
  cleared limits, unbounded maxima, fixed min=max policy, exact-request rejection,
  and signed-32 CSD overflow. After changing the demo policy to 800x600 initial /
  640x480 minimum, warning-as-error `rake demo-build` and `rake test-build`
  pass as well. The Sonbal host `/tmp` was full during this recheck, so the
  successful builds used the repository-local ignored `build/tmp` as `TMPDIR`;
  this is an execution-environment condition, not a Guiyom build failure.
  On 2026-09-08 the authorized operator reports the specified Debian GNOME
  Wayland WB-06 native acceptance run complete and passing. This closes the
  remaining native gate; no further WB-06 work is pending.
- Current Wayland resume is the 2026-10-01 CSD visual gate above; the portfolio
  [Active Execution Order](README.md#active-execution-order) owns global priority.
  The former DGA-04 `Framework` return point is historical. Theme Review and
  Tab_View UI refinement remain separately deferred.
- The first authorized 2026-09-04 run selected Wayland correctly and failed in
  GNAT's SIGSEGV/SIGBUS `Storage_Error` path. The root cause was structural FFI:
  C `struct wl_interface` data objects had been represented as Ada address
  values. Typed C protocol wrappers now own those foreign types and expose only
  semantic operations and opaque handles to Ada.
- The native audit also removed linked lifecycle and bounded-work debt: startup
  is staged with backend-task readiness, shutdown distinguishes live protocol
  destruction from disconnected abandon, the backend task is the sole Wayland
  display reader, presentation is bounded/nonblocking, callback batching is
  fixed-capacity under Session queue pressure, and transport/output failure is
  explicit. Pointer, keyboard/XKB, XDG resize/close, and buffer-release redraw
  paths share that owner-local boundary.
- `Window_Realized` is sourced from successful native creation independently of
  mapping/configure. Native callback exceptions remain contained at the C/Ada
  boundary, and callback-generated requests such as `ack_configure` and `pong`
  are flushed by the backend task with writable-interest backpressure on
  `EAGAIN`.
- The first invisible-window defect had two layers. Ada originally rejected
  legal xdg-shell zero-size configure hints; after that was corrected, the C
  callback was found to still discard `(0, 0)` before Ada could see it. C now
  forwards compositor dimensions verbatim and Ada exclusively owns validation
  and client-size fallback.
- The authorized rerun after that boundary fix now opens the demo Window and the
  application operates normally. This is the first positive native evidence for
  create -> initial configure -> first redraw/render -> present -> mapped Window
  progress on the Wayland backend.
- The same authorized `rake test` run reached 75/76 suites, 510 cases, 2,563
  assertions, zero errors, and one assertion failure in
  `Tests.Theme_Observation`. That failure was not a Wayland product regression:
  the boundary-identity test assigned `COLOR_BLACK` to its second Window even
  though black is the default Theme text color, so that Window correctly stayed
  at Revision 0 while the test incorrectly expected two independent Revision-1
  boundaries. The test now uses a second non-default color and runs under the
  deterministic reference Runtime.
- Test Runtime ownership is explicit rather than environment-dependent. XCB-only
  Causality and Session-shutdown suites use an XCB Runtime fixture; the
  backend-neutral Theme observation suite uses a reference Runtime fixture; and
  the common owned-Runtime lifetime machinery is factored into one generic
  test-only fixture. Native/default-backend tests remain explicit where native
  behavior is what they intend to cover.
- Current tool-side validation is warning-clean: `rake test-build` and
  `rake demo-build` pass. In Sonbal's restricted session,
  `Tests.Theme_Observation` now passes and the full runner has 1,879/1,879
  assertions passing; its remaining 21 errors are only XCB authorization
  failures from suites that still intentionally or historically instantiate the
  XCB/default native backend without Sonbal desktop authority.
- Native decoration parity is a confirmed gap. WB-03A generates and binds
  `xdg-decoration-unstable-v1` when the compositor advertises it, creates the
  per-toplevel decoration object before the first surface commit, and requests
  server-side decoration. Decoration mode is now staged on
  `zxdg_toplevel_decoration_v1.configure` and applied only when the paired
  `xdg_surface.configure` has been acknowledged, matching the protocol state
  transition rather than changing chrome early. Decoration resources are
  destroyed before their `xdg_toplevel`, and manager removal remains optional.
- Authorized GNOME/Mutter validation after WB-03A kept the Window frameless while
  the complete `rake test` still passed. That is the expected fallback condition:
  current Mutter does not advertise `zxdg_decoration_manager_v1`, so there is no
  server-decoration peer to negotiate with. The result does not indicate a
  failed Guiyom decoration request.
- WB-03B now implements the backend-owned client-side fallback without changing
  application Widget geometry. The renderer continues to produce only the exact
  client extent. Wayland presentation composes that frame into a slightly larger
  SHM surface; for the current UNIT_SCALE path a 900x600 client area becomes a
  912x642 outer surface with client origin `(6, 36)`. The xdg-shell
  `window_geometry` is the user's visible Window bounds, so functional CSD is
  included as `(0, 0, 912, 642)` rather than incorrectly naming only the client
  rectangle. Configure sizes are translated from compositor window-geometry
  coordinates back to Guiyom client dimensions before entering the Ada/native
  size contract. Decoration drawing touches only titlebar/border pixels before
  row-copying client content, avoiding a second full-client-area clear.
- CSD input ownership is native/backend-local. The titlebar supplies close,
  minimize, and maximize/restore controls; titlebar press uses the compositor
  move request, border/corner presses use compositor resize with the exact pointer
  serial, and client coordinates are translated back to the backend-neutral
  client origin. Client-started implicit button grabs retain motion/release even
  outside the client rectangle, while decoration-started move/resize never leaks
  unmatched client motion or release. Fullscreen suppresses CSD geometry, and
  resize requests are not issued while maximized/fullscreen.
- WB-03B deliberately keeps the first fallback chrome small: it establishes
  geometry, controls, move/resize, and input/lifecycle semantics first. Window
  title text, hover/pressed visual states, cursor-shape polish, and theme matching
  remain follow-up presentation work after native behavior is accepted; the
  `xdg_toplevel` title is still published for compositor shell/task-switcher use.
- The corrected authorized Debian regression baseline before WB-03B passes all
  76/76 suites: 514 cases, 2,579 assertions, 2,579 passes, zero assertion
  failures, zero errors, zero diagnostic failures, and zero total failures. The
  same baseline passes on FreeBSD, providing cross-platform evidence for the
  shared Linux/FreeBSD test surface.
- Current WB-03B deterministic validation is warning-clean: `rake test-build`
  and `rake demo-build` pass. `Tests.Wayland_Contracts` now covers decoration
  mode mapping plus the actual C helper geometry/hit-test contract, including
  the 900x600 -> 912x642 client-preserving mapping, compositor-geometry -> client
  size round-trip, zero-axis configure sentinel preservation, titlebar/client
  separation, close/resize hit regions, and invalid extents. In Sonbal's
  restricted session the full runner has 1,890/1,890 assertions passing; the
  remaining 21 suite errors are only the known XCB authorization boundary.
- Authorized GNOME/Wayland `rake test` after WB-03B now passes all 76/76 suites:
  516 cases, 2,586 assertions, 2,586 passes, zero assertion failures, zero errors,
  zero diagnostic failures, and zero total failures. This closes the native
  regression-test portion of WB-03B acceptance.
- Authorized GNOME `rake demo` interaction is mostly green: CSD appears;
  edge/corner resize, minimize/maximize/restore/close, and client click/wheel/
  menu/keyboard coordinates operate normally. One native defect remained: the
  Window jumped slightly upward at the instant a titlebar drag began. Root cause
  was the CSD path declaring `(6, 36, client_width, client_height)` as
  `xdg_surface.set_window_geometry`, even though xdg-shell defines window
  geometry as the visible Window bounds including functional CSD. Mutter then
  preserved the wrong geometry origin when interactive move started. The code
  now declares the full outer CSD bounds and translates later compositor
  configure sizes back into client dimensions.
- Authorized GNOME rerun after the window-geometry correction confirms that
  titlebar drag now starts and moves normally with no upward jump. The complete
  native `rake test` also remains green at 76/76 suites, 516 cases, and
  2,590/2,590 assertions, with zero errors, diagnostics, or failures. Resize,
  controls, and client input/menu behavior remain operational.
- That interaction pass exposed the next concrete parity defect: Wayland pointer
  imagery was never owned by Guiyom, so crossing CSD resize hit regions could
  leave a stale/default cursor image. WB-03B now also generates/binds the optional
  `wp_cursor_shape_manager_v1` protocol, preserves the latest `wl_pointer.enter`
  serial, and maps CSD edge/corner hit regions to compositor-owned standard
  resize shapes. Client content, titlebar, and control buttons use the compositor
  default shape; maximized Windows suppress resize shapes, pointer-enter serial
  validity is tracked separately from the 32-bit serial value so wrap-to-zero is
  safe, and unchanged motion does not emit redundant shape requests. Pointer/shape-device and manager destruction order
  follows seat/global lifetime, including runtime manager removal and disconnected
  abandon paths. `tablet-unstable-v2` is generated only because cursor-shape
  protocol metadata references its interface; Guiyom does not bind tablet globals.
- Cursor-shape deterministic validation is warning-clean: `rake test-build` and
  `rake demo-build` pass, `Tests.Wayland_Contracts` covers default and directional
  CSD cursor mapping, and Sonbal's restricted runner has 1,892/1,892 assertions
  passing with only the known 21 XCB authorization errors.
- Authorized GNOME cursor acceptance is now positive: cursor imagery changes
  correctly at CSD resize edges/corners and returns to the default pointer across
  ordinary titlebar/client regions. Together with the preceding 76/76 native
  regression run and corrected titlebar-drag geometry, this closes WB-03B
  functional acceptance.
- WB-03C is complete as a bounded visual polish slice. The six-pixel resize
  frame remains the input/geometry contract, while the titlebar is 28 logical
  pixels and each control keeps one compact 18-pixel backend-owned allocation.
  The current control face is circular and follows Guiyom Button depth semantics:
  two logical pixels of bottom-only relief are reserved inside the allocation,
  Pressed moves face plus glyph down by one logical pixel, and the active-window
  grayscale face/outline follows the current light Guiyom Button presentation.
  Active/inactive titlebar chrome keeps the light Weston-inspired vertical gray
  gradient with a one-pixel inner keyline. Hover/pressed state requests a redraw
  only when the visual hit state changes; the control allocation, spacing, and
  backend-owned hit semantics remain unchanged.
- The outer CSD uses an 8-pixel rounded silhouette for ordinary Windows.
  Maximized Windows switch back to a square silhouette so screen-edge corners do
  not expose transparent holes. Composition clears only the small rounded corner
  masks after the normal client-row copy, and the same normal/maximized geometry
  policy is installed as the `wl_surface` input region so transparent corners do
  not steal input from surfaces behind the Window. No blur, drop
  shadow, unbounded effect, or new text-rendering dependency is introduced. The
  existing xdg toplevel title remains shell/task-switcher metadata; drawing title
  text inside CSD remains deferred until a concrete backend-typography bridge is
  justified.
- WB-03C deterministic validation is warning-clean: `rake test-build` and
  `rake demo-build` pass; `Tests.Wayland_Contracts` covers the new 900x600 ->
  912x634 geometry, client origin `(6, 28)`, transparent rounded-corner exclusion,
  resize hit/cursor mapping, maximized square-corner restoration, and geometry
  round-trip. Sonbal's restricted full
  runner has 1,894/1,894 assertions passing; the remaining 21 errors are only the
  known XCB authorization boundary.
- Authorized GNOME visual/interaction review accepts the WB-03C frame and rounded
  corners. The accompanying full `rake test` passes 76/76 suites, 516 cases, and
  2,594/2,594 assertions with zero assertion failures, errors, diagnostic
  failures, or total failures. WB-03C native acceptance is therefore closed.
- The remaining WB-02 lifecycle acceptance now has a dedicated native regression
  fixture. `Tests.Wayland_Provider_Teardown` runs only when `WAYLAND_DISPLAY` is
  non-empty and performs 32 complete Runtime/Window cycles. Odd iterations use
  ordinary `Window.destroy`; even iterations inject the exact exported
  `guiyom_wayland_on_toplevel_close` callback and let the Window close listener
  retire the Window. Every iteration requires native realization, waits until the
  Display resource is retired, verifies zero backend-task crashes and callback
  boundary failures, then finalizes the owned Runtime. A deterministic
  `Tests.Wayland_Contracts` case independently proves the toplevel-close callback
  publishes one native `Window_Close` for the exact Display handle.
- Current tool-side validation is warning-clean: `rake test-build` passes. The
  restricted full runner now registers 77 suites and executes 404 cases with
  1,896/1,896 assertions passing; its 21 errors are only the existing XCB
  authorization boundary. The native teardown suite intentionally runs no
  scenario there because Sonbal has no `WAYLAND_DISPLAY`, so this is not native
  lifecycle acceptance evidence.
- 2026-09-05 operator/native lifecycle acceptance is complete. The authorized
  GNOME Wayland `rake test` passes 79/79 suites, 524 cases, and 2,821/2,821
  assertions with zero errors, diagnostics failures, or total failures, so the
  native-only 32-cycle teardown fixture executes cleanly. The following
  `rake demo` main Window also closes normally through the compositor `Alt+F4`
  path. This closes the remaining WB-02 lifecycle gate. Keep the unavailable
  Mutter server-decoration path as an explicit environment-dependent WB-03 item
  rather than adding another fallback.

## Selection Contract

The no-argument Session compatibility path must use the native desktop protocol
selected by the active environment rather than treating XWayland as the default
on a Wayland session.

```text
WAYLAND_DISPLAY non-empty -> Wayland
otherwise DISPLAY non-empty -> XCB
otherwise -> XCB compatibility fallback
```

When both Wayland and X11 endpoints are present, Wayland wins. This is the
normal
Wayland + XWayland environment and prevents the compatibility X server from
silently masking Wayland backend defects.

The selection is captured once in the owning `Guiyom.Default_Runtime` object.
Finalization uses that same backend even if process environment variables change
later. A selected backend startup failure is reported as that backend's failure;
Guiyom does not silently retry a different native protocol.

## WB-01. Provider and Default Runtime Integration

Implemented requirements:

- add a stable Wayland Display Provider identity;
- make Wayland implement `Guiyom.Display_Provider` and
  `Guiyom.Display_Factory` using the same explicit Owner/lifecycle contract as
  the other production backends;
- bind every Wayland Display instance to the exact Provider object that created
  it and reject foreign-provider release;
- keep Wayland connection, registry, input state, and backend task per Display
  instance rather than Provider-global;
- move the Unix default-runtime composition out of the XCB implementation
  directory and select Wayland/XCB from the desktop environment; and
- validate Wayland priority over XWayland without requiring a live compositor.

WB-01 does not imply full Wayland production support. Provider parity and
correct
selection only ensure that a native Wayland session actually reaches the Wayland
backend instead of hiding behind XCB.

## WB-02. Authorized Native Wayland Acceptance

The first authorized run reached the native Wayland backend but crashed before
a Window could be exercised. The subsequent authorized reruns recorded in Current
Checkpoint close WB-02; the following checklist records its acceptance scope.

Validate at minimum:

- Default Runtime selects Wayland with both `WAYLAND_DISPLAY` and XWayland
  `DISPLAY` present;
- startup reaches a ready managed backend task without SIGSEGV, fallback, or
  duplicate teardown;
- window create/show/render and repeated startup/shutdown;
- pointer enter/leave/motion/button/wheel and keyboard/XKB/repeat input;
- popup/menu interaction used by the current demo;
- compositor resize publication and continued render/present progress;
- native close and ordinary Guiyom close paths both finish lifecycle cleanly;
  and
- no unexpected XCB connection or protocol fallback occurs.

Any native defect found here must be fixed at its ownership, lifecycle,
protocol,
or bounded-work boundary with deterministic regression evidence where possible.
Do not add an XCB fallback as a substitute for fixing the selected Wayland
backend.

## WB-03. Window Decoration Negotiation, Fallback, and Visual Polish

Wayland window decoration is an explicit protocol responsibility rather than an
implicit xdg-shell feature. Implement it as a backend-owned lifecycle, not as a
visual patch in application content.

Implementation slices:

- **WB-03A — protocol negotiation:** complete in `8181b69`. Bind the optional
  decoration manager, request server-side mode per toplevel, gate first
  presentation on decoration configure, and preserve destruction order.
- **WB-03B — client-side fallback:** complete in `23c5e51`. Supply Guiyom-owned
  chrome only when the manager is unavailable or the compositor selects
  client-side mode, while preserving client-area geometry and native input
  semantics.
- **WB-03C — visual polish:** complete and natively accepted. Use a compact
  Weston-inspired light frame, bounded hover/pressed feedback, radius-8 ordinary
  corners, and square maximized corners without adding blur/shadow or a new
  typography dependency.

Required structure:

- generate and bind `xdg-decoration-unstable-v1` as an optional registry global;
- when available, create one `zxdg_toplevel_decoration_v1` immediately after the
  `xdg_toplevel` and before the first committed buffer, then request
  server-side decoration;
- store the effective decoration mode per native Window and apply mode changes
  only through the same configure/ack lifecycle as the owning `xdg_surface`;
- when server-side decoration is selected, keep Guiyom content free of client
  chrome and let the compositor own title bar, border, move, resize, and window
  controls;
- when the manager is absent or the compositor selects client-side mode, provide
  a real Guiyom client-side decoration implementation. The fallback must preserve
  the backend-neutral meaning of client content size and must not simply consume
  application Widget space with an injected title bar;
- client-side chrome must own close/minimize/maximize, move, resize hit regions,
  pointer serial authority, scale changes, and destruction ordering as bounded
  Wayland backend state; and
- deterministic tests must cover negotiation ordering, manager absence, both
  configured modes, repeated configure, destruction order, and client-content
  geometry invariants. Native acceptance must cover at least one compositor path
  that supplies server-side decoration and one path that requires client-side
  decoration when environments are available.

A deliberate dependency such as `libdecor` may only replace Guiyom-owned CSD if
that is chosen as a maintained architectural dependency after review. It must not
be introduced merely as a temporary workaround for the frameless demo.

## WB-04. Surface-Local HiDPI Production Parity

Status: complete. Authorized GNOME at 200 percent scale exposed visible whole-
surface resampling from the former `UNIT_SCALE`/1x presentation path. The
structural HiDPI implementation now renders cleanly at both 150 and 200 percent,
follows live compositor scale changes without restarting the demo application,
and passes the complete authorized native regression.

WB-04 completes the existing `architecture/hidpi-model.md` contract on Wayland.
It does not add percent-specific rendering paths. One surface-local rational
scale pipeline must accept integer and fractional compositor preferences and
preserve the same backend-neutral logical geometry.

Initial audit result:

- core `Surface_Configuration` already keeps logical client extent, exact
  physical render extent, rational display scale, and configuration revision;
- Window render jobs already size renderer targets from the physical extent;
- the Window render batch already publishes the committed scale and Skia applies
  it to the logical Canvas;
- at audit time Wayland hard-coded `UNIT_SCALE` for both scale publication and
  physical extent, forcing the compositor to enlarge the completed 1x raster;
  and
- at audit time `wp_fractional_scale_v1` and `wp_viewporter` were deliberately
  unbound, so fractional Surface configuration could not reach the existing core
  contract.

Required structure:

- obtain scale from Wayland surface/compositor protocol state, never from a
  desktop setting, environment percentage, monitor name, or application option;
- keep one generic rational representation; 100/125/150/175/200 percent are
  validation points, not implementation cases;
- support ordinary integer buffer scale and the standard fractional-scale +
  viewporter path behind one Surface scale authority;
- publish scale changes as complete Surface observations containing unchanged
  logical client extent plus the newly derived physical render extent;
- resize/recreate renderer targets only through the existing configuration
  revision/generation path;
- keep xdg-shell Window geometry, pointer/input coordinates, and Widget layout
  logical while raster buffers and client-side-decoration pixels are physical;
- scale backend-owned CSD raster geometry without changing its logical hit-test
  or client-size contract;
- process runtime scale transitions without stale-frame presentation, double
  scaling, or full Widget-tree policy changes; and
- keep scale arithmetic checked and edge-based as required by the HiDPI model.

Validation must include deterministic 1/1, 5/4, 3/2, 7/4, and 2/1 scale cases,
physical extent rounding, CSD client/outer geometry, same-logical-size scale
transitions, stale revision rejection, and warning-as-error regression. Native
acceptance must include the current 200 percent GNOME environment and, when
available, at least one fractional-scale setting.

Current implementation result:

- Wayland generation now includes `wp_viewporter` and
  `wp_fractional_scale_v1`. When both are advertised, the per-Surface fractional
  object is authoritative and publishes its 120-based preferred scale; otherwise
  modern `wl_surface.preferred_buffer_scale` supplies the integer preference.
- `Surface_Context` now owns xdg-shell logical client extent separately from the
  Display resource's physical renderer extent. Scale callbacks never infer scale
  from GNOME settings or application policy, and a preference received before
  the first toplevel configure is retained without prematurely publishing a
  fabricated geometry observation.
- Fractional presentation keeps buffer scale one and maps the physical buffer to
  the logical Surface through `wp_viewport`; integer presentation uses the same
  rational path and applies an integer `wl_surface` buffer scale. Widget layout,
  xdg-shell geometry, damage, and pointer/CSD hit testing remain logical.
- CSD raster composition is now generic over rational scale. The renderer's
  physical client pixels are copied unchanged into a separately scaled physical
  CSD buffer, while the existing 6/28/radius-8 CSD interaction geometry remains
  logical. The obsolete parallel 1x-only compose path was removed.
- The audit exposed a backend-neutral provenance defect: Display admission and
  recovery retained only the Surface configuration revision. The configuration
  gate, present-frame snapshot, Window-to-Display publication, and recovery slot
  now retain the complete immutable `Surface_Configuration`, so an admitted
  frame carries the exact scale/logical/physical configuration that produced it
  and recovery cannot silently lose HiDPI state. Equal revision with differing
  configuration is rejected.
- Deterministic CSD coverage fixes the same 912x634 logical outer geometry for a
  900x600 client while validating physical rasters at 1/1, 5/4, 3/2, 7/4, and
  2/1. Display resource coverage also proves a real 2/1 transition keeps logical
  200x100 while changing physical extent to 400x200 and preserves that complete
  configuration across resource recovery.
- Tool-side validation is warning-clean: `rake test-build` and `rake demo-build`
  pass, Skia smoke passes, and the restricted full run executes 411 cases with
  2,125/2,125 assertions passing. Its 21 errors are only the existing Sonbal XCB
  authorization boundary.
- 2026-09-05 authorized GNOME visual/transition acceptance is positive. At 200
  percent integer scale and 150 percent fractional scale, text and thin control
  geometry are clean rather than compositor-resampled, apparent Window/CSD size
  remains correct, and the demo remains operational. Changing GNOME display scale
  while the demo stays open is applied immediately to the existing Window, which
  confirms the runtime Surface scale transition path rather than only startup
  scale selection. No percent-specific application restart or rendering branch is
  required. Because no residual sharpness defect is presently observed, do not
  add pixel snapping merely for symmetry.

2026-09-05 authorized GNOME native regression closes WB-04: `rake test` passes
79/79 suites, 525 cases, and 2,827/2,827 assertions with zero assertion failures,
errors, diagnostic failures, or total failures. Together with the accepted 150
percent fractional, 200 percent integer, and live scale-transition demo checks,
this establishes native integer/fractional HiDPI production parity for the
current supported Wayland protocol path.

Exact next point: no further WB-04 work is required. Older compositors that expose
neither the fractional pair nor `wl_surface.preferred_buffer_scale` still require
a separately justified legacy `wl_output.scale` fallback; do not claim that
compatibility from the current implementation.

Do not pixel-snap or disable antialiasing as a workaround for compositor scaling.
The completed native sharpness review found no residual defect requiring such a
change; revisit physical-pixel alignment only if a concrete future defect appears.
Native size-control parity was completed in WB-06 below, triggered by the concrete
Debian demo failure rather than speculative backend expansion.

## WB-05. Extreme-Scale Backend Audit

Status: complete. After WB-04 acceptance, the Wayland backend was audited
against the repository's large-scale, long-running, and hostile/failure-path
requirements rather than only native happy-path behavior. The audit remained
read-only first; fixes were admitted only for demonstrated defects.

First repair slice complete:

- control-command consumption is capped at `MAX_EVENTS_PER_CYCLE` per backend
  opportunity. A retained consumer buffer is explicitly rearmed through a
  checked wakeup, so sustained producers cannot keep one event-loop callback in
  an unbounded drain; rearm failure becomes a terminal Display failure;
- a `Control_Command` execution exception is no longer reduced to a log. The
  command is released, one sticky terminal failure is published, and the failed
  backend stops accepting further command progress pending Session recovery; and
- transport sever now abandons `wp_viewporter` and fractional-scale-manager
  proxy authority together with the other Wayland proxies. Later shutdown cannot
  issue destroy requests through WB-04 proxy pointers invalidated by
  `wl_display_disconnect`.

Deterministic `Tests.Wayland_Contracts` coverage proves a budget-plus-one command
stream splits across two processing opportunities, injected command execution
failure becomes terminal, and disconnected optional scale proxies are cleared.
`rake test-build` and `rake demo-build` pass. The restricted full runner executes
414 cases with 2,196/2,196 assertions passing; its 21 errors remain only the
known XCB authorization boundary.

Second repair slice complete:

- the rounded CSD outer keyline no longer calls the generic whole-rectangle
  outline scanner. Straight edges and bounded corner quadrants are visited
  directly, reducing that extra chrome pass from `O(width * height)` to
  `O(width + height + radius^2)` per keyline; a deterministic work-counter test
  holds the large-raster path to perimeter growth, and an exhaustive temporary
  old/new geometry comparison found pixel-equivalent outlines across small edge
  cases; and
- `wl_shm_pool` and the original memfd are now construction-only owners. After
  `wl_buffer` plus its release listener are established, the pool is destroyed
  and the fd is closed immediately; cached frames retain only the mmap,
  `wl_buffer`, listener, and busy state needed for presentation. This removes up
  to one transient fd and pool proxy per Window/frame-cache slot from long-lived
  ownership.

`rake test-build` and `rake demo-build` remain warning-clean. The restricted
runner now executes 415 cases with 2,197/2,197 assertions passing; its 21 errors
remain only the known XCB authorization boundary.

Third repair slice complete:

- command, transport, callback, and presentation-resource terminalization now
  share one private `fail_wayland_backend` boundary. It publishes the first
  sticky terminal status and closes further Wayland backend admission instead of
  allowing a failed subsystem to continue native work;
- `memfd_create`, `ftruncate`, `mmap`, and transient-fd close failures capture
  errno before logging/cleanup and publish the mapped status. `wl_shm_pool`,
  `wl_buffer`, and release-listener allocation failures publish OOM terminal
  status. No resource-allocation failure is reduced to a logged, silently
  dropped frame; and
- `present` rejects new work once shutdown/terminal transition has begun, so a
  shared pending-present sweep cannot continue touching native resources after
  one presentation resource fails.

A deterministic Wayland contract injects the common backend-failure primitive and
proves that presentation resource failure becomes pending terminal authority for
Session recovery. `rake test-build` and `rake demo-build` pass; the restricted
runner executes 416 cases with 2,199/2,199 assertions passing, with only the known
21 XCB authorization errors.

Fourth repair slice complete:

- runtime seat disappearance now uses an explicit input-detach path. Active
  client pointer state is cancelled and keyboard focus is terminated before the
  seat/input objects are discarded, matching capability-loss semantics; normal
  backend shutdown uses a separate destroy path that releases protocol objects
  without manufacturing new client input events during teardown;
- pointer and keyboard destroy helpers clear semantic state even if the matching
  protocol object is already absent, so partial construction/removal cannot leave
  stale grab/focus bookkeeping behind; and
- wheel discrete and fallback accumulators use saturating int32 addition. Extreme
  or hostile compositor input therefore cannot trigger C signed-overflow UB;
  ordinary deltas remain exact and overflow clamps to the representable endpoint.

Deterministic Wayland contracts verify runtime-detach versus shutdown notification
policy and both positive/negative wheel-overflow saturation. `rake test-build`
and `rake demo-build` pass; the restricted runner executes 418 cases with
2,203/2,203 assertions passing, with only the known 21 XCB authorization errors.

Fifth repair slice complete:

- backend shutdown now owns a dedicated per-Display Wakeup watched by the same
  backend Event Loop. Shutdown first accepts an already-quiescent task without a
  descriptor dependency; otherwise the dedicated Wakeup is signaled, with the
  existing checked command-channel Wakeup retained only as a bounded liveness
  fallback. Failure of both paths is reported rather than followed by a blocking
  rendezvous or timeout;
- task-local `Clair.Event_Loop.Context` ownership is retained until
  `Event_Loop.finalize` succeeds. A failed finalization no longer clears source
  handles or marks the loop uninitialized; one automatic cleanup attempt plus one
  attempt per later `stop` rendezvous preserves retryable source/backend cleanup
  without an internal retry loop. Transport-error disconnect is deferred until
  that Event Loop cleanup has released descriptor-watch authority;
- Wayland now implements the existing bounded Display teardown diagnostic
  snapshot. The first cleanup failure remains sticky across a later successful
  retry, cleanup attempts are counted saturatingly, and successful shutdown is
  marked complete only after the backend task and shutdown Wakeup ownership are
  released. A shutdown-Wakeup close failure retains only that Wakeup ownership
  while independent known native cleanup continues; and
- deterministic contracts prove checked shutdown-signal fallback/failure and
  first-failure cleanup diagnostics. `rake test-build`, `rake demo-build`, and
  Skia smoke pass. The restricted full runner executes 420 cases with
  2,207/2,207 assertions passing; its 21 errors remain only the known XCB
  authorization boundary. `Tests.Wayland_Contracts` passes. Authorized GNOME
  Wayland validation on the current source then passes 79/79 suites, 534 cases,
  and 2,909/2,909 assertions with zero errors, diagnostics failures, or total
  failures. `Tests.Wayland_Provider_Teardown` executes its native 32-cycle
  ordinary/native close loop in 0.909 seconds and passes, directly exercising
  the new task wake/join path.

The native validation originally exposed unconditional successful Wayland
lifecycle stdout traces (`Initializing`, backend task start/stop, and `Finalized`).
They were not failure signals and were removed after acceptance because lifecycle
state and teardown diagnostics already provide the authoritative evidence without
repeated normal-path stdout I/O.

Sixth repair slice complete:

- repeat timer registration, removal, snapshot-contract, and callback failures
  now return a non-OK status through the backend Event Loop and publish the same
  sticky terminal Display failure. Guiyom no longer logs those failures and then
  continues with silently degraded keyboard-repeat semantics;
- failed timer removal retains the Clair source handle exactly as the Event Loop
  ownership contract requires. Clearing repeat state attempts both known timer
  removals, preserves the first failure, and lets terminal backend teardown own
  bounded final cleanup instead of retrying removal on later display callbacks;
- a negative C repeat snapshot result is classified as a contract violation,
  because the current boundary can produce it only for invalid snapshot outputs.
  Event Loop timer-registration and internal repeating-reschedule failures remain
  non-OK backend failures rather than fallback opportunities; and
- `repeat_fire = 0` remains a normal stale/cancel result for focus, generation,
  or repeat-activity changes, so valid cancellation does not manufacture a
  backend failure. A deterministic Wayland contract exercises the shared repeat
  failure terminalization boundary. `rake test-build`, `rake demo-build`, and
  Skia smoke pass. The restricted full runner executes 421 cases with
  2,208/2,208 assertions passing; its 21 errors remain only the known XCB
  authorization boundary and `Tests.Wayland_Contracts` passes.

Seventh repair/classification slice complete:

- the 16,384-axis renderer-frame ceiling was confirmed to predate Wayland and to
  live in the backend-neutral Display Resource Pool present snapshot. It is now
  named once as the private `MAX_RENDER_FRAME_EXTENT` contract and reused by the
  Wayland physical Surface observation path instead of duplicating a magic
  number. The constant is explicitly a supported physical raster/presentation
  bound, not a memory budget;
- WB-04 had carried the old pre-HiDPI 16,384 native-size check into CSD as a
  logical-size check. That mixed coordinate spaces: Guiyom's Rational Scale
  contract explicitly supports sub-unity scales, so a logical extent above
  16,384 can map to a physical renderer frame below the common ceiling. CSD
  logical geometry now requires only a positive value representable by the
  existing Ada/C boundary, while the C helper continues to check int32 CSD
  additions and scaled narrowing;
- a deterministic regression proves a 20,000x10,000 logical CSD client at scale
  1/2 maps to a 10,000x5,000 physical client and a bounded 10,006x5,017 composed
  surface. The old logical ceiling would have rejected this valid mapping before
  the physical bound was evaluated; and
- allocation review confirms four fixed renderer frame slots, checked Wayland
  decorated-SHM stride/byte arithmetic, and terminal allocation failure handling.
  It also confirms there is no repository-wide configured raster byte budget yet.
  A 16,384x16,384x4-byte frame is about 1 GiB before buffering/composition, so
  treating the axis ceiling as an operational memory budget would be false. No
  Wayland-only byte cap was invented; the missing shared raster-allocation budget
  is recorded as project-wide backlog.

`rake test-build`, `rake demo-build`, and Skia smoke pass. The restricted full
runner executes 421 cases with 2,209/2,209 assertions passing; its 21 errors are
only the known XCB authorization boundary, and `Tests.Wayland_Contracts` passes.
Normal native behavior is unchanged; the repaired success case is the explicit
sub-unity extreme-scale contract above, which a normal desktop regression would
not exercise.

WB-05 is complete. Its fixes leave bounded work, explicit terminal failure,
retained cleanup ownership, saturation at hostile arithmetic boundaries, and
separate logical-versus-physical extent semantics without claiming an invented
memory budget. The next active Wayland work should come from a concrete consumer
or newly demonstrated defect rather than extending this audit speculatively.

## WB-06. Native Size-Control Parity

Status: complete. Implementation and automated validation completed on 2026-09-07;
authorized operator-run Debian GNOME Wayland acceptance passed on 2026-09-08.

Concrete goal: make the existing backend-neutral Window size-control contract
truthfully expose and consume partial backend capabilities. Wayland shall publish
xdg-shell client-size limits without pretending that standard xdg-shell supplies
an ordinary exact client-size request.

Implementation requirements:

- map `Guiyom.Client_Size_Limits` to `xdg_toplevel.set_min_size` and
  `xdg_toplevel.set_max_size`; zero minimum and unbounded maximum map to the
  protocol's unset values;
- convert Guiyom client-area limits to xdg-shell window-geometry dimensions when
  Guiyom client-side decorations are active, while server-side/no-decoration
  surfaces keep client dimensions unchanged;
- keep `client_size_request => False` unless a separate protocol and semantic
  contract is justified; do not emulate exact resize by abusing min/max hints;
- audit `resizable_control` against Guiyom's fixed-anchor contract before
  advertising it. If xdg-shell min=max is sufficient for the existing native-hint
  semantics, implement and test it; otherwise leave that capability false;
- make backend-neutral command/recovery gating honor capability bits independently;
- preserve full immutable `Size_Control_Snapshot` ordering/recovery and commit a
  revision only after all natively supported parts apply successfully; and
- add deterministic Wayland contracts for capability publication, min/max
  mapping, CSD geometry conversion, clearing limits, and any admitted resizable
  mapping; keep the existing backend-neutral revision/recovery regressions passing.

All implementation, automated validation, and native acceptance requirements above
are complete. Current Checkpoint records the automated evidence and the authorized
2026-09-08 Debian GNOME Wayland `rake demo` acceptance of this checklist:

1. the demo opens without the former size-limit `Program_Error` and initially
   presents an 800x600 client area;
2. interactive resize can shrink to 640x480, but not below that minimum where the
   compositor honors xdg-shell constraints;
3. enlarging the Window again plus maximize -> restore preserves normal geometry
   and does not leave stale min/max state;
4. Guiyom CSD resize borders/titlebar and ordinary input continue to behave normally;
5. the existing HiDPI path remains visually and geometrically normal at the
   operator-accessible scale.

WB-06 has no remaining gate. The current CSD visual follow-up is owned by Current
Checkpoint above; global work selection belongs to the portfolio
[Active Execution Order](README.md#active-execution-order). Theme Review and
Tab_View UI refinement remain separately deferred.

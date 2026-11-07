-- ============================================================================
-- guiyom-widget-menu_view.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
private with Guiyom.Theme;
private with Guiyom.Boundary_Lifetime;
with Interfaces;
with Guiyom.Widget.Scroll_Area;
with Guiyom.Session;
with Guiyom.Menus;
with Guiyom.Menus.Snapshots;
with Guiyom.Widget.Layout.Box;
with Guiyom.Widget.Window;

package Guiyom.Widget.Menu_View is

  type Object is new Guiyom.Widget.Object with private;

  overriding function border_surface (self : Object)
  return Guiyom.Widget.Border_Surface_Kind
  is (Guiyom.Widget.Painted_Border_Surface);
  type Menu_View_Access is access all Object'class;

  -- Builds an independently retained menu view from a menu model. The model
  -- tree may be destroyed after this function returns.
  function create (model : not null Guiyom.Menus.Menu_Model_Access)
     return Menu_View_Access;

  -- Builds an independently retained view of the direct children of
  -- `parent_position` in an existing immutable Menu snapshot. Position 0
  -- denotes the snapshot root. The source Snapshot may be cleared after this
  -- function returns.
  function create
    (snapshot        : Guiyom.Menus.Snapshots.Snapshot;
     parent_position : Natural := 0) return Menu_View_Access;

  type Overflow_Policy is (Reject_Overflow, Scroll_Overflow);

  -- A caller-driven non-activating selection Window. The Session owns the
  -- returned ordinary Window facade and its immutable Menu snapshot. Creation
  -- is hidden; callers explicitly request an anchor and Show. No native key
  -- grab, outside-click observation, automatic sizing or focus transfer occurs.
  -- This first capability accepts flat Action/Separator models only; Submenu
  -- is rejected before Window admission. The caller supplies a finite client
  -- extent suitable for its content; native anchor fitting may keep it hidden.
  -- Reject_Overflow retains live complete-fit admission; unlike the measured
  -- factory below it does not promise pre-Create oversized-content rejection.
  -- Scroll_Overflow prepares the existing flat scrolling composition against
  -- exactly this extent, including the complete-row and numeric admission floor.
  -- A nonnull qualification borrows one native construction opportunity only
  -- for this synchronous call. It is not retained by the Window or menu; all
  -- referenced owner storage must remain alive. Native currentness, Session,
  -- policy and exact-extent admission occurs before composition/target adoption.
  -- Qualified construction preserves the native constructor's failure classes
  -- and original callback exception; it does not normalize them to
  -- Unsupported_Fixed_Size. Ordinary exact Scroll retains its initial
  -- fixed-size/numeric admission translation.
  -- No fallback, second event loop or generic native-handle adoption is implied.
  -- Default remains non-activating. Ordinary_Menu_Window opts into the
  -- ordinary interaction contract and may refuse static or transient admission.
  -- Ordinary_Window is not a menu policy. A qualified input-context target
  -- accepts only the non-activating policy; no role fallback is performed.
  function create_window
    (context : not null Guiyom.Session.Context_Access;
     model : not null Guiyom.Menus.Menu_Model_Access;
     initial_client_size : Guiyom.Size;
     title : String := "";
     overflow : Overflow_Policy := Reject_Overflow;
     qualification : access Guiyom.Widget.Window.Creation_Qualification'Class := null;
     policy : Guiyom.Window_Creation_Policy :=
       (role => Guiyom.Non_Activating_Auxiliary_Window))
    return Guiyom.Widget.Window.Handle;

  -- Hierarchical menus reserve a finite root pane inside a larger client.
  -- Children occupy non-overlapping columns to its right. A complete child
  -- that cannot fit is not opened; a live root that no longer fits is hidden.
  -- The root is included in the maximum 16 menu levels. No native subwindows,
  -- automatic client resizing, scrolling or global key ownership is implied.
  function create_window
    (context : not null Guiyom.Session.Context_Access;
     model : not null Guiyom.Menus.Menu_Model_Access;
     initial_client_size : Guiyom.Size;
     root_pane_extent : Guiyom.Size;
     title : String := "";
     policy : Guiyom.Window_Creation_Policy :=
       (role => Guiyom.Non_Activating_Auxiliary_Window))
    return Guiyom.Widget.Window.Handle;

  -- Fixed-size capability or opted-in backend numeric geometry is unsupported.
  -- The exception message distinguishes these expected admission reasons.
  Unsupported_Fixed_Size : exception;

  -- Measures root content under the captured initial typography, then publishes
  -- one hidden fixed-size Window. The positive finite logical client maximum is
  -- caller supplied, NOT an automatic workarea query. Reject_Overflow remains
  -- flat-only and rejects oversized content before native Create.
  -- Flat Scroll_Overflow requires a complete tallest row plus scrollbar/padding
  -- chrome. A hierarchical Scroll_Overflow snapshot instead uses compact panes:
  -- exactly the current pane is presented in the same fixed client, with a
  -- pointer Back control outside its scrollable content. Root reserves disabled
  -- Back chrome too. Upfront depth is at most 16 panes including root/empty child.
  -- Children are built lazily; construction/admission rejection before publication
  -- preserves the current pane. Committed publication is not rolled back by
  -- later cleanup or application callback failures.
  -- Compact rows retain their full natural geometry but need not fit at once:
  -- wheel/scrollbars and Scroll_Page_* expose both axes without changing focus.
  -- The minimum admits Back, both possible bars and a positive control-sized
  -- viewport, not every descendant row. No whole-model font shaping is implied.
  -- This is a closed pane composition: unrelated overlays and tooltips are
  -- unsupported. Mandatory Back visibility/input policy is private chrome;
  -- changing it through generic child access violates the composition contract.
  -- Scroll geometry also requires current provider numeric evidence. Unsupported
  -- local paragraph/row projection rejects before Create; cumulative list origins
  -- are handled by integer rebasing, not a list-length precision cap.
  -- No resize loop or implicit Show occurs. Later metrics that invalidate the
  -- selected policy hide the root Window or retire an unsupported child suffix;
  -- a restored ancestor must pass current admission before becoming ready.
  function create_measured_window
    (context : not null Guiyom.Session.Context_Access;
     model : not null Guiyom.Menus.Menu_Model_Access;
     maximum_client_extent : Guiyom.Size;
     title : String := "";
     overflow : Overflow_Policy := Reject_Overflow;
     policy : Guiyom.Window_Creation_Policy :=
       (role => Guiyom.Non_Activating_Auxiliary_Window)) return Guiyom.Widget.Window.Handle;

  type Navigation_Command is
    (Previous_Item, Next_Item, First_Item, Last_Item,
     Activate_Current, Enter_Submenu, Leave_Submenu, Dismiss,
     Scroll_Page_Up, Scroll_Page_Down, Scroll_Page_Left, Scroll_Page_Right);

  -- Explicit caller commands, not synthetic native keys. The existing Window
  -- Focus.Context owns selection in the deepest active pane. False means
  -- hidden/stale fit/no eligible row, root Back, or child space/depth rejection;
  -- wrong Window topology and stale handles are contract errors. Dismiss never
  -- executes an Action. Activation conditionally requests Hide before executing
  -- one retained Action; it does not wait for native completion or roll back
  -- application callbacks. No trailing cleanup hides a reentrant reopen.
  -- Compact entry is accepted once child publication commits, even if focus/layout
  -- settlement is pending or a later callback supersedes that pane. It is not
  -- reported as retryable rejection after commit; later failures remain failures.
  -- Accepted item navigation in scrolling menus schedules reveal; it does not wait for
  -- layout, rendering or native presentation to complete.
  -- Scroll_Page_* moves the current scrolling pane by one viewport extent,
  -- preserving selection/focus and not scheduling selected-row reveal. Uses
  -- current admitted arranged geometry, not a saved position. False means no
  -- effective clamped movement, unsupported policy, or stale/unready pane.
  -- Effective movement supersedes older pending selection reveal at the same
  -- offset commit; a subsequent focus/reflow request can reveal normally.
  -- False/no-op does not consume pending reveal. Offset acceptance precedes
  -- observers; their failure does not roll it back.
  function navigate
    (window : in out Guiyom.Widget.Window.Handle;
     command : Navigation_Command) return Boolean;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect);

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch);

  overriding procedure on_destroying (self : in out Object);
  overriding procedure on_finalize_owned_resources (self : in out Object);

private

  -- Fresh detached root only; no mutation of a published view's semantics.
  function create_standalone_flat_root
    (model : not null Guiyom.Menus.Menu_Model_Access) return Menu_View_Access;

  type Initial_Extent_Rule is (Within_Maximum, Exact_Client);

  function create_standalone_flat_scroll_root
    (model : not null Guiyom.Menus.Menu_Model_Access;
     client_extent : Guiyom.Size) return Menu_View_Access;

  -- Exclusive unpublished detached root; no provider work or ownership transfer.
  procedure require_fresh_flat_scroll_root
    (root : not null Menu_View_Access; client_extent : Guiyom.Size);

  -- Borrows an attached initial root after its external hold has settled.
  procedure prepare_initial_menu_measurements
    (owner : not null Guiyom.Widget.Widget_Access;
     view : not null Menu_View_Access;
     maximum_client_extent : Guiyom.Size;
     extent_rule : Initial_Extent_Rule;
     size : in out Guiyom.Size);

  -- Existing exact owned composition admission, shared only with internal
  -- compact Window preparation; caller holds the effective root boundary.
  procedure require_content_locked (self : in out Object);

  -- Test-child observation only; no instrumentation counters or cache mutation.
  procedure query_scroll_cache_for_test
    (self : in out Object; measurement_current, arrangement_current : out Boolean;
     witness_bytes : out Natural);

  -- Private scalar/exact-type seams shared with the ordinary owner.
  function is_separator_locked (row : not null Guiyom.Widget.Widget_Access)
    return Boolean;
  function separator_measurement (scales : Guiyom.Scale_Set)
    return Guiyom.Measure_Result;
  function ordinary_inset (scales : Guiyom.Scale_Set) return Guiyom.Extent;
  function ordinary_column_rectangle
    (scales : Guiyom.Scale_Set; allocation : Guiyom.Rect) return Guiyom.Rect;

  type Bar_Witness is record
    valid : Boolean := False;
    area : Guiyom.Rect := (others => 0);
    bounds : Guiyom.Rect := (others => 0);
    visible : Boolean := False;
    viewport_extent, content_extent : Guiyom.Extent := 0;
    metrics : Guiyom.Theme.Metrics;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
  end record;
  type Bar_Witnesses is array (Positive range 1 .. 2) of Bar_Witness;
  type Bar_Reset_Flags is array (Positive range 1 .. 2) of Boolean;

  type Object is new Guiyom.Widget.Object with record
    prepared_cache_valid : Boolean := False;
    prepared_measurement_only_valid : Boolean := False;
    prepared_participates : Boolean := False;
    prepared_input_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    prepared_parent, prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation, prepared_column_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    inner_col : Guiyom.Widget.Layout.Box.Box_Access := null;
    column_hold : Guiyom.Widget.Live_Hold;
    scroll_area : Guiyom.Widget.Scroll_Area.Scroll_Area_Access := null;
    overflow : Overflow_Policy := Reject_Overflow;
    compact : Boolean := False;
    compact_child : Boolean := False;
    back_chrome : Guiyom.Widget.Widget_Access := null;
    maximum_client_extent : Guiyom.Size := (0, 0);
    reveal_valid : aliased Boolean := False;
    -- At most one serialized Session visual callback owns this receipt.
    -- Manual viewport commits revoke it; focus/reflow never arms it.
    reveal_inflight : Boolean := False;
    reveal_generation : Interfaces.Unsigned_64 := 0;
    reveal_row : Guiyom.Rect := (0, 0, 0, 0);
    reveal_viewport : Guiyom.Size := (0, 0);
    pointer_layout_revision : Interfaces.Unsigned_64 := 0;
    pending_content_reset : Boolean := False;
    pending_back_reset : Boolean := False;
    pending_bar_reset : Bar_Reset_Flags := [others => False];
    bar_witness : Bar_Witnesses;
    snapshot  : Guiyom.Menus.Snapshots.Snapshot;
    popup_anchor : Guiyom.Widget.Widget_Access := null;
    popup_position : Natural := 0;
    standalone : Boolean := False;
  end record;

  overriding procedure on_child_detached_locked
    (self : in out Object; child : Guiyom.Widget.Widget_Access; index : Positive);

end Guiyom.Widget.Menu_View;

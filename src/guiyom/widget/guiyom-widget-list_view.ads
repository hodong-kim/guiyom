-- ===========================================================================
-- guiyom-widget-list_view.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ===========================================================================
with Interfaces;
with Guiyom.Render_Commands;
with Guiyom.Widget.Scroll;
with Ada.Containers.Vectors;
with Guiyom.Adapters;
private with Guiyom.Protocol.Widget_Initialization;

package Guiyom.Widget.List_View is

  -- List_View owns pointer hit testing, selection, item activation, and its
  -- keyboard-focus handoff.  A focusable List_View requests its owning Window
  -- focus on primary pointer press; an embedding control may mark a derived
  -- List_View non-focusable when the embedding owner must retain focus.
  --
  -- Adapter-created item widgets render row content only.  They must not
  -- independently update List_View selection state.  Semantic activation is
  -- reported through on_item_activated after List_View validates the viewport
  -- coordinate and item index. A failed arrange suppresses row presentation
  -- and row input until a complete pass succeeds. Programmatic selection still
  -- commits, with visibility deferred until that recovery.

  -- Zero is an automatic-height intent, never a resolved row height.
  AUTO_ITEM_HEIGHT : constant Guiyom.Coord := 0;
  type Object is new Guiyom.Widget.Object with private;
  type List_View_Access is access all Object'class;

  --! Initializes an already allocated List_View instance.  Invalid arguments
  --! are rejected before setup begins.  Once setup begins, initialization is a
  --! single-attempt operation.  If setup raises, the instance is not usable and
  --! must be finalized or destroyed rather than reinitialized.  This lets
  --! derived views reuse the standard virtualization setup while preserving
  --! explicit failure ownership.
  -- Automatic rows use the root default-font line box plus list padding.
  -- preferred_visible_rows is a parent-constrained viewport preference,
  -- independent of model count (including an empty model); zero leaves it unset.
  procedure initialize
    (self        : in out Object'class;
     adapter     : not null access Guiyom.Adapters.List_Adapter'class;
     item_height : Guiyom.Coord := AUTO_ITEM_HEIGHT;
     preferred_visible_rows : Natural := 0);

  --! The List_View retains the adapter for the lifetime of the widget and
  --! releases it during destruction.  A failed create does not publish a
  --! List_View and reclaims any allocated List_View storage before propagating
  --! the construction failure.
  function create
    (adapter     : not null access Guiyom.Adapters.List_Adapter'class;
     item_height : Guiyom.Coord := AUTO_ITEM_HEIGHT;
     preferred_visible_rows : Natural := 0) return List_View_Access;

  procedure destroy (self : in out Guiyom.Widget.List_View.List_View_Access);

  -- Sets the requested uniform logical row height without replacing the pool.
  -- Positive heights are explicit; AUTO_ITEM_HEIGHT restores the root default
  -- font line height plus Theme list-row padding. No model rows are measured.
  -- Explicit height times one current Adapter count must be representable.
  -- Equal requests are strict no-ops. Selection is preserved; pending pointer
  -- input is retired. Row geometry, hit testing and Scroll line step adopt the
  -- captured requested height together on successful arrange. A newer request
  -- from an arrange callback remains pending for the next pass.
  procedure set_item_height
    (self : in out Object; item_height : Guiyom.Coord);

  -- Returns the effective height, which may await arrangement. Automatic mode
  -- requires current root font metrics; before preparation (including detached
  -- creation) it raises Program_Error rather than returning a guessed value.
  -- Use preferred_visible_rows at creation for a font-responsive N-row viewport.
  -- N does not shrink with model count; zero keeps the existing viewport preference.
  function get_item_height (self : in out Object) return Guiyom.Coord;

  --! summary: Returns the vertical scroll context for `Scroll_Bar` binding.
  --! ownership: The returned access value is borrowed from `self`.
  function get_vertical_scroll_context (self : in out Object)
  return Guiyom.Widget.Scroll.Context_Access;

  -- Zero clears selection and 1 .. item_count selects one adapter item.
  -- A direct request above the current adapter item count raises Program_Error
  -- before committed selection state changes.
  procedure set_selected_index
    (self  : in out Object;
     index : Natural);

  -- Same selection transaction, but rejects an index above the current item
  -- count without raising.  This is the foreign-input boundary used by APIs
  -- that have no exception channel.
  function try_set_selected_index
    (self  : in out Object;
     index : Natural) return Boolean;

  function get_selected_index (self : in out Object) return Natural;

  -- Revalidates selection against the current adapter item count.  A stale
  -- selection is cleared rather than mapped to a different item and reports
  -- one semantic selection change.  An unchanged selection does not notify.
  procedure reload (self : in out Object);

  --! Applies one contiguous adapter splice to List_View-owned interaction
  --! state.  The adapter must already expose the post-splice item count.
  --! `position` and `removed` describe the pre-splice range, while `added`
  --! describes the replacement range.  An inconsistent splice raises
  --! Program_Error before List_View interaction state changes.
  --!
  --! A selected item that survives the splice remains semantically selected
  --! even if its ordinal shifts.  Removing or replacing the selected item
  --! clears selection and reports one semantic selection change.
  procedure items_changed
    (self     : in out Object;
     position : Positive;
     removed  : Natural;
     added    : Natural);

  -- Called after semantic selection state is committed and layout/paint
  -- invalidation has been scheduled.  The List_View boundary is not held while
  -- the callback runs.  The callback may reenter or destroy the List_View.
  procedure on_selection_changed (self : in out Object) is null;

  -- Called after List_View performs semantic item activation.
  procedure on_item_activated
    (self  : in out Object;
     index : Natural) is null;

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

  overriding procedure on_mouse_wheel
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event);

  overriding procedure on_mouse_motion
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_button_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_button_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_mouse_leave
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_input_retired_locked
    (self : in out Object; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean);

  overriding procedure on_key_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event);

private

  -- Shared scalar arithmetic; never dispatches Widget or Adapter callbacks.
  function effective_item_height_locked (self : in out Object)
    return Guiyom.Coord;
  function checked_content_height
    (item_height : Guiyom.Coord; item_count : Natural) return Guiyom.Coord;
  function visible_offset
    (index : Natural; item_height : Guiyom.Coord;
     state : Guiyom.Widget.Scroll.Snapshot) return Guiyom.Coord;
  function layout_intrinsic_locked
    (self : in out Object; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result;

  function item_colors_locked
    (self : in out Object; index : Positive; palette : Guiyom.Theme.Palette)
  return Guiyom.Theme.Item_Colors;

  package Widget_Pool is new Ada.Containers.Vectors
    (index_type   => Positive,
     element_type => Guiyom.Widget.Widget_Access);

  type Object is new Guiyom.Widget.Object with record
    init_state : Guiyom.Protocol.Widget_Initialization.State :=
      Guiyom.Protocol.Widget_Initialization.Uninitialized;
    adapter     : Guiyom.Adapters.List_Adapter_Access := null;
    v_scroll    : aliased Guiyom.Widget.Scroll.Context;
    item_height : Guiyom.Coord   := AUTO_ITEM_HEIGHT;
    preferred_visible_rows : Natural := 0;
    arranged_item_height : Guiyom.Coord := 0;
    pool        : Widget_Pool.Vector;
    selected_index : Natural := 0;
    pressed_index  : Natural := 0;
    hovered_index  : Natural := 0;
    selection_visibility_pending : Boolean := False;
    arrangement_available : Boolean := False;
    -- Exclusively owned by one Prepared candidate, never an input-setter lock.
    prepared_staging : Boolean := False;
    legacy_arrange_depth : Natural := 0;
    prepared_valid, prepared_measurement_only, prepared_visible : Boolean := False;
    prepared_revision : Interfaces.Unsigned_64 := 0;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_theme : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    prepared_factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    prepared_allocation : Guiyom.Rect := (others => 0);
    prepared_measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    prepared_axis : Guiyom.Widget.Scroll.Snapshot;
    prepared_axis_revision : Interfaces.Unsigned_64 := 0;
    prepared_count : Natural := 0;
  end record;

  overriding procedure on_destroying (self : in out Object);
  overriding function owned_resources_ready_for_finalize
    (self : in out Object) return Boolean;
  overriding procedure on_finalize_owned_resources (self : in out Object);

end Guiyom.Widget.List_View;

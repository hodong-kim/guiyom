-- ============================================================================
-- guiyom-widget-split_pane.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Guiyom.Events;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;

package Guiyom.Widget.Split_Pane is

  type Orientation_Kind is (Horizontal, Vertical);

  type Object is new Guiyom.Widget.Object with private;
  type Split_Pane_Access is access all Object'class;

  --! summary: Creates an empty two-child split container.
  --! contract: The first direct child is the leading pane and the second is
  --! the trailing pane. A third direct child is rejected. Child attachment,
  --! reparenting, removal, and destruction use the ordinary Widget contract.
  function create
    (orientation     : Orientation_Kind;
     preferred_split : Guiyom.Extent)
  return Split_Pane_Access;

  --! summary: Returns the immutable split orientation.
  function get_orientation (self : in out Object) return Orientation_Kind;

  --! summary: Sets the requested leading-pane extent.
  --! contract: The value is logical state and may exceed the current
  --! allocation. Arrangement clamps the actual divider position without
  --! rewriting the requested value. Equal assignment is a strict no-op.
  procedure set_preferred_split
    (self  : in out Object;
     value : Guiyom.Extent);

  function get_preferred_split (self : in out Object) return Guiyom.Extent;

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

  overriding procedure on_button_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_button_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_mouse_motion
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

  overriding procedure on_destroying (self : in out Object);

private
  DIVIDER_EXTENT     : constant Guiyom.Extent := 4;
  DIVIDER_HIT_EXTENT : constant Guiyom.Extent := 32;
  KEYBOARD_STEP      : constant Guiyom.Extent := 8;

  type Prepared_Revisions is array (Positive range 1 .. 2)
    of Interfaces.Unsigned_64;
  type Object is new Guiyom.Widget.Object with record
    orientation          : Orientation_Kind := Horizontal;
    preferred_split      : Guiyom.Extent := 0;
    actual_split         : Guiyom.Extent := 0;
    minimum_split        : Guiyom.Extent := 0;
    maximum_split        : Guiyom.Extent := 0;
    divider_geometry     : Guiyom.Rect := (0, 0, 0, 0);
    divider_hit_geometry : Guiyom.Rect := (0, 0, 0, 0);
    divider_active       : Boolean := False;
    divider_hovered      : Boolean := False;
    divider_dragging     : Boolean := False;
    drag_start_split     : Guiyom.Extent := 0;
    drag_start_pointer   : Guiyom.Coord := 0;
    -- Exact two-Button prepared cache, owned by this live Split_Pane.
    prepared_cache_valid : Boolean := False;
    prepared_measurement_only : Boolean := False;
    prepared_revision : Interfaces.Unsigned_64 := 0;
    prepared_child_revisions : Prepared_Revisions :=
      [others => 0];
    prepared_label_revisions : Prepared_Revisions :=
      [others => 0];
    prepared_parent : Guiyom.Widget.Widget_Access := null;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
  end record;

  overriding procedure validate_child_attachment_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access);

  overriding procedure on_child_attached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive);

  overriding procedure on_child_detached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive);

end Guiyom.Widget.Split_Pane;

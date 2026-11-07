-- guiyom/src/widgets/guiyom-widget-scroll_bar.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY

private with Ada.Real_Time;
private with Interfaces;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;
with Guiyom.Render_Commands;
with Guiyom.Widget.Scroll;

package Guiyom.Widget.Scroll_Bar is

  type Orientation_Kind is (Horizontal, Vertical);

  -- Both_Side_Rails and Leading_Side_Rail change track-side paint only.
  -- Leading is the low minor-axis edge: left for
  -- vertical, top for horizontal. Endpoint outlines, geometric border width,
  -- thumb clearance and input are independent. A composition that supplies
  -- the trailing outer outline explicitly selects Leading_Side_Rail.
  -- Frame_Shared_Trailing_Contour additionally delegates the trailing half
  -- of endpoint outer contours to a containing Frame painted afterward.
  -- The full cap fill, arrows, leading border and track-facing separators
  -- remain owned here. This is paint-only; allocation and input are unchanged.
  type Track_Side_Rail_Policy is
    (Both_Side_Rails, Leading_Side_Rail, Frame_Shared_Trailing_Contour);

  type Object is new Guiyom.Widget.Object with private;

  overriding function border_surface (self : Object)
  return Guiyom.Widget.Border_Surface_Kind
  is (Guiyom.Widget.Painted_Border_Surface);
  type Scroll_Bar_Access is access all Object'class;

  function create
    (orientation : Orientation_Kind;
     context     : Guiyom.Widget.Scroll.Context_Access;
     track_side_rails : Track_Side_Rail_Policy := Both_Side_Rails)
  return Scroll_Bar_Access;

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

  overriding procedure on_mouse_motion
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_mouse_leave
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_mouse_wheel
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event);

  overriding procedure on_button_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_button_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_input_retired_locked
    (self : in out Object; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean);

  overriding procedure on_destroying (self : in out Object);


private
  function intrinsic_measurement
    (orientation : Orientation_Kind; thickness, minimum_thumb : Guiyom.Extent)
  return Guiyom.Measure_Result;

  type Interaction_Region is
    (No_Region,
     Leading_Arrow,
     Leading_Track,
     Thumb,
     Trailing_Track,
     Trailing_Arrow);

  -- Internal scalar admission shared by pointer press, drag and repeat.
  -- Caller enters off-LCBS and keeps this Widget alive; the exact claim,
  -- copied geometry and
  -- Scroll value/revision are revalidated before mutation. Notifications
  -- run off-LCBS and may retire this Widget. False has no offset effect.
  function commit_pointer_offset
    (self : in out Object; context : Guiyom.Widget.Pointer_Context;
     expected : Guiyom.Widget.Scroll.Snapshot;
     expected_revision : Interfaces.Unsigned_64;
     allocation : Guiyom.Rect; metrics : Guiyom.Theme.Metrics;
     scales : Guiyom.Scale_Set; value : Guiyom.Coord;
     region : Interaction_Region; dragging : Boolean;
     start_v, start_p : Guiyom.Coord := 0;
     repeating : Boolean := False;
     major, minor : Guiyom.Coord := 0) return Boolean;

  INITIAL_REPEAT_DELAY : constant Duration := 0.400;
  REPEAT_INTERVAL      : constant Duration := 0.050;

  -- Library-level static hook; no dependency on non-SDK Prepared units.
  type Manual_Commit_Callback is access function
    (source : not null Guiyom.Widget.Widget_Access; commit : Boolean) return Boolean;
  type Object is new Guiyom.Widget.Object with record
    manual_commit : Manual_Commit_Callback := null;

    prepared_cache_valid : Boolean := False;
    prepared_measurement_only_valid : Boolean := False;
    prepared_input_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    prepared_parent : Guiyom.Widget.Widget_Access := null;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    orientation  : Orientation_Kind;
    -- Construction-time presentation intent; never changed after publication.
    track_side_rails : Track_Side_Rail_Policy := Both_Side_Rails;
    scroll_lease : Guiyom.Widget.Scroll.Context_Lease;

    hover_region   : Interaction_Region := No_Region;
    pressed_region : Interaction_Region := No_Region;
    is_dragging    : Boolean := False;
    drag_start_v   : Guiyom.Coord := 0;
    drag_start_p   : Guiyom.Coord := 0;

    repeat_active        : Boolean := False;
    repeat_pointer_valid : Boolean := False;
    repeat_pointer_major : Guiyom.Coord := 0;
    repeat_pointer_minor : Guiyom.Coord := 0;
    repeat_next_at       : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
  end record;

  overriding procedure on_pointer_repeat_tick
    (self : in out Object; context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_temporal_detached_locked (self : in out Object);

  overriding function owned_resources_ready_for_finalize
    (self : in out Object) return Boolean;

end Guiyom.Widget.Scroll_Bar;

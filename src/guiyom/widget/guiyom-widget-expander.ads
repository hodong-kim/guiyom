-- ============================================================================
-- guiyom-widget-expander.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Ada.Task_Identification;
private with Interfaces;
private with Guiyom.Boundary_Lifetime;
private with Ada.Real_Time;
with Guiyom.Widget.Label;

package Guiyom.Widget.Expander is

  type Object is new Guiyom.Widget.Object with private;
  type Expander_Access is access all Object'class;

  -- Header minimum and vertical clearance come from the Window Theme.
  -- Measured title/indicator extents remain the content floor; application
  -- container spacing is independent of these header-internal metrics.
  function create (title : String) return Expander_Access;

  procedure set_title
    (self  : in out Object;
     title : String);

  procedure set_content
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access);

  procedure set_expanded
    (self  : in out Object;
     state : Boolean);

  function is_expanded (self : in out Object) return Boolean;

  -- LCBS NVI measurement, arrangement, and rendering hooks.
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

  -- The header consumes pointer events while content handles its own events.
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

  overriding procedure commit_focus_state_locked
    (self    : in out Object;
     focused : Boolean;
     effects : in out Guiyom.Widget.Focus_Effects);

private
  subtype Animation_Unit is Natural range 0 .. 1000;
  ANIMATION_FULL : constant Animation_Unit := Animation_Unit'last;
  ANIMATION_DURATION : constant Duration := 0.18;

  type Object is new Guiyom.Widget.Object with record
    title_label : Guiyom.Widget.Label.Label_Access := null;
    content     : Guiyom.Widget.Widget_Access := null;

    -- Serializes content replacement across child teardown, which must run
    -- outside LCBS. At most one detached child remains owned here for resumable
    -- cleanup after an interrupted Widget.destroy.
    content_change_mutex : Guiyom.Mutex;
    content_change_owner : Ada.Task_Identification.Task_Id :=
      Ada.Task_Identification.Null_Task_Id;
    pragma atomic (content_change_owner);
    pending_content_cleanup : Guiyom.Widget.Widget_Access := null;

    expanded      : Boolean := False;
    hovered       : Boolean := False;
    key_armed     : Boolean := False;
    pointer_armed : Boolean := False;

    animation_active     : Boolean := False;
    animation_started_at : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
    animation_duration   : Duration := 0.0;
    animation_from       : Animation_Unit := 0;
    animation_value      : Animation_Unit := 0;

    -- Cache the header boundary used for layout and event routing.
    header_h : Guiyom.Coord := 0;
    -- Only an exact Window-owned stable-state Prepared root may populate
    -- this non-owning provenance. A fresh whole-root walk precedes reuse.
    prepared_cache_valid : Boolean := False;
    prepared_measurement_only_valid : Boolean := False;
    prepared_participates, prepared_expanded : Boolean := False;
    prepared_parent : Guiyom.Widget.Widget_Access := null;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_revision : Interfaces.Unsigned_64 := 0;
    prepared_title_revision : Interfaces.Unsigned_64 := 0;
    prepared_content_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
  end record;

  overriding procedure on_child_detached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive);

  overriding procedure on_temporal_detached_locked (self : in out Object);

  overriding function on_animation_frame
    (self : in out Object) return Boolean;

  overriding procedure on_animation_schedule_failure_locked
    (self : in out Object);

  procedure advance_animation_elapsed_locked
    (self    : in out Object;
     elapsed : Duration);

  overriding procedure on_finalize_owned_resources (self : in out Object);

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

  overriding procedure on_key_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event);

end Guiyom.Widget.Expander;

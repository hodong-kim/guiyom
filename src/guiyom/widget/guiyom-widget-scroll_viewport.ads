-- ============================================================================
-- guiyom-widget-scroll_viewport.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Guiyom.Widget.Scroll;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;
private with Interfaces;

package Guiyom.Widget.Scroll_Viewport is

  type Object is new Guiyom.Widget.Object with private;
  type Scroll_Viewport_Access is access all Object'class;

  -- Scrollable removes the viewport maximum for child measurement on that
  -- axis. Constrained preserves the incoming maximum and fills the viewport on
  -- arrange, so that axis has no scroll range.
  type Axis_Policy is (Constrained, Scrollable);

  function create
    (horizontal : Axis_Policy := Scrollable;
     vertical   : Axis_Policy := Scrollable)
  return Scroll_Viewport_Access;

  --! summary: Returns the vertical scroll context for `Scroll_Bar` binding.
  --! ownership: The returned access value is borrowed from `self`.
  function get_vertical_scroll_context (self : in out Object)
  return Guiyom.Widget.Scroll.Context_Access;

  --! summary: Returns the horizontal scroll context for `Scroll_Bar` binding.
  --! ownership: The returned access value is borrowed from `self`.
  function get_horizontal_scroll_context (self : in out Object)
  return Guiyom.Widget.Scroll.Context_Access;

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

  overriding procedure on_destroying (self : in out Object);


private
  -- Value-only projection shared by legacy Arrange and future bounded
  -- Window preparation. Never reads or changes a Scroll Context.
  type View_Projection is record
    horizontal : Guiyom.Widget.Scroll.Snapshot;
    vertical : Guiyom.Widget.Scroll.Snapshot;
    content : Guiyom.Rect := (others => 0);
    clip : Guiyom.Rect := (others => 0);
  end record;

  function project_view
    (horizontal_policy, vertical_policy : Axis_Policy;
     allocation : Guiyom.Rect;
     measured_content : Guiyom.Size;
     horizontal, vertical : Guiyom.Widget.Scroll.Snapshot)
     return View_Projection;

  -- Library-level static hook; no dependency on non-SDK Prepared units.
  type Manual_Commit_Callback is access function
    (source : not null Guiyom.Widget.Widget_Access; commit : Boolean) return Boolean;
  type Content_Projection_State is
    (Projection_Unconfigured, Projection_Active, Projection_Retired);
  type Object is new Guiyom.Widget.Object with record
    content_projection : Content_Projection_State := Projection_Unconfigured;
    manual_commit : Manual_Commit_Callback := null;

    v_scroll : aliased Guiyom.Widget.Scroll.Context;
    h_scroll : aliased Guiyom.Widget.Scroll.Context;
    -- Immutable cached witness, not a second Scroll.Context owner.
    prepared_cache_valid : Boolean := False;
    prepared_measurement_only_valid : Boolean := False;
    prepared_layouts_mode : Boolean := False;
    prepared_navigation_mode : Boolean := False;
    prepared_flat_labels_mode : Boolean := False;
    prepared_generic_content_mode : Boolean := False;
    prepared_log_label_mode : Boolean := False;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_revision, prepared_column_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    prepared_h_scroll, prepared_v_scroll : Guiyom.Widget.Scroll.Snapshot;
    prepared_h_revision, prepared_v_revision : Interfaces.Unsigned_64 := 0;

    horizontal_policy : Axis_Policy := Scrollable;
    vertical_policy   : Axis_Policy := Scrollable;

    -- Last actual viewport and child-measure maxima.  A constrained axis may
    -- receive a broader measure-time maximum than its eventual Box allocation;
    -- these O(1) fields let arrange correct that width-sensitive measurement
    -- once and let steady-state layouts reuse the actual viewport constraint.
    has_arranged_viewport : Boolean := False;
    last_viewport_w       : Guiyom.Extent := 0;
    last_viewport_h       : Guiyom.Extent := 0;
    measured_h_max        : Guiyom.Extent_Limit := (kind => Guiyom.Unbounded);
    measured_v_max        : Guiyom.Extent_Limit := (kind => Guiyom.Unbounded);

    -- Cached content size from the most recent child measurement.
    content_w : Guiyom.Coord := 0;
    content_h : Guiyom.Coord := 0;
  end record;

  -- Pure policy functions shared by Legacy and off-root preparation inputs.
  function child_axis_constraints
    (policy : Axis_Policy; parent : Guiyom.Axis_Constraints;
     has_viewport : Boolean; last_viewport : Guiyom.Extent)
    return Guiyom.Axis_Constraints;
  function exact_axis_constraints
    (policy : Axis_Policy; extent : Guiyom.Extent)
    return Guiyom.Axis_Constraints;
  -- Original-root LCBS held. Scalar-only: no geometry, axis, callback or cache.
  procedure commit_content_measurement
    (self : in out Object; content : Guiyom.Size;
     constraints : Guiyom.Measure_Constraints);

  overriding procedure validate_child_attachment_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access);

  overriding procedure on_child_attached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive);

  overriding procedure on_child_detached_locked
    (self : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive);

  overriding function owned_resources_ready_for_finalize
    (self : in out Object) return Boolean;

end Guiyom.Widget.Scroll_Viewport;

-- ============================================================================
-- guiyom-widget-scroll_area.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Scroll_Bar;

package Guiyom.Widget.Scroll_Area is

  type Scroll_Bar_Policy is (Automatic, Always, Never);
  type Object is new Guiyom.Widget.Object with private;
  type Scroll_Area_Access is access all Object'class;

  function create
    (horizontal_policy : Scroll_Bar_Policy := Automatic;
     vertical_policy   : Scroll_Bar_Policy := Automatic;
     horizontal_axis   : Guiyom.Widget.Scroll_Viewport.Axis_Policy :=
       Guiyom.Widget.Scroll_Viewport.Scrollable;
     vertical_axis     : Guiyom.Widget.Scroll_Viewport.Axis_Policy :=
       Guiyom.Widget.Scroll_Viewport.Scrollable;
     scroll_bar_spacing : Guiyom.Extent := 0;
     horizontal_track_side_rails : Guiyom.Widget.Scroll_Bar.Track_Side_Rail_Policy :=
       Guiyom.Widget.Scroll_Bar.Both_Side_Rails;
     vertical_track_side_rails : Guiyom.Widget.Scroll_Bar.Track_Side_Rail_Policy :=
       Guiyom.Widget.Scroll_Bar.Both_Side_Rails)
  return Scroll_Area_Access;

  -- Track-side choices are forwarded to the respective internal bar at
  -- construction. They add no Frame, inset, clipping or ancestor inference.

  -- Transfers ordinary Widget parent ownership to the internal viewport.
  -- Initially only one content child is accepted. The fixed internal
  -- viewport and bars are not replaceable: directly retiring/detaching one
  -- makes this Area unusable until the Area itself is destroyed.
  procedure set_content
    (self : in out Object; content : not null Guiyom.Widget.Widget_Access);

  -- Updates both axis visibility policies as one logical transition.
  procedure set_scroll_bar_policies
    (self : in out Object;
     horizontal : Scroll_Bar_Policy;
     vertical   : Scroll_Bar_Policy);

  -- Schedules this Area's viewport offsets for a live content descendant
  -- through both Scroll owners atomically. Call outside LCBS and keep target
  -- storage alive. Acceptance may be followed by observer-triggered destruction.
  -- Uses last committed arranged geometry; it neither measures nor lays out.
  -- False rejects stale/wrong-content/hidden/not-focused or empty geometry
  -- without mutation. A later layout may change the revealed geometry.
  -- Acceptance concerns this Area only, not ancestor viewports/native visibility.
  -- Observer failure propagates after commit and does not roll back either axis.
  -- True includes an already-visible target. Oversized regions align leading
  -- edges; observer delivery occurs after all logical/Scroll locks are released.
  function ensure_visible
    (self : in out Object;
     target : not null Guiyom.Widget.Widget_Access;
     only_if_focused : Boolean := False) return Boolean;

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

private
  -- Toolkit-only synchronous validation under this operation's exact LCBS.
  -- The predicate must be bounded, nonallocating and callback/lock-free.
  -- Optional Page commit publication runs before unlock/notification: only
  -- trusted nonraising scalar writes; no locks, allocation, callbacks or reentry.
  type Offset_Operation is (Reveal_Target, Page_Offsets);
  function update_offsets_internal
    (self : in out Object;
     target : Guiyom.Widget.Widget_Access;
     only_if_focused : Boolean;
     current : access function return Boolean;
     expected_boundary : Guiyom.Widget.Widget_Access;
     operation : Offset_Operation := Reveal_Target;
     horizontal_pages, vertical_pages : Guiyom.Coord := 0;
     committed : access procedure := null) return Boolean;

  -- A per-invocation, private constructor failure seam for the test child
  -- package. No package-global state or application-visible fault control.
  type Construction_Fault is
    (No_Fault, Pending_Viewport, Adopted_Viewport,
     Pending_Horizontal, Adopted_Horizontal,
     Pending_Vertical, Adopted_Vertical);

  type Fault_Capture is record
    area : Guiyom.Widget.Widget_Access := null;
    pending : Guiyom.Widget.Widget_Access := null;
  end record;

  function create_internal
    (horizontal_policy : Scroll_Bar_Policy;
     vertical_policy : Scroll_Bar_Policy;
     horizontal_axis : Guiyom.Widget.Scroll_Viewport.Axis_Policy;
     vertical_axis : Guiyom.Widget.Scroll_Viewport.Axis_Policy;
     scroll_bar_spacing : Guiyom.Extent;
     fail_at : Construction_Fault;
     capture : access Fault_Capture;
     horizontal_track_side_rails : Guiyom.Widget.Scroll_Bar.Track_Side_Rail_Policy :=
       Guiyom.Widget.Scroll_Bar.Both_Side_Rails;
     vertical_track_side_rails : Guiyom.Widget.Scroll_Bar.Track_Side_Rail_Policy :=
       Guiyom.Widget.Scroll_Bar.Both_Side_Rails)
  return Scroll_Area_Access;

  type Object is new Guiyom.Widget.Object with record
    viewport : Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access := null;
    horizontal_bar : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    vertical_bar   : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    horizontal_policy : Scroll_Bar_Policy := Automatic;
    vertical_policy   : Scroll_Bar_Policy := Automatic;
    horizontal_axis : Guiyom.Widget.Scroll_Viewport.Axis_Policy :=
      Guiyom.Widget.Scroll_Viewport.Scrollable;
    vertical_axis : Guiyom.Widget.Scroll_Viewport.Axis_Policy :=
      Guiyom.Widget.Scroll_Viewport.Scrollable;
    scroll_bar_spacing : Guiyom.Extent := 0;
    constructing : Boolean := True;
  end record;

  overriding procedure validate_child_attachment_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access);

  -- Internal children are individually Widgets. If one is explicitly
  -- destroyed or detached, atomically revoke our borrowed typed pointer.
  overriding procedure on_child_detached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive);

end Guiyom.Widget.Scroll_Area;

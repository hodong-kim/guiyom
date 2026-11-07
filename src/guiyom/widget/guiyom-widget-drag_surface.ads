-- ============================================================================
-- guiyom-widget-drag_surface.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.DnD;
with Guiyom.Render_Commands;
with System;
private with Guiyom.Theme;
private with Guiyom.Widget.Label;

package Guiyom.Widget.Drag_Surface is
  type Object is new Guiyom.Widget.Object with private;
  type Drag_Surface_Access is access all Object;
  overriding function border_surface (self : Object)
    return Guiyom.Widget.Border_Surface_Kind
    is (Guiyom.Widget.Painted_Border_Surface);

  type Start_Handler is access function
    (sender : access Object'class; user_data : System.Address)
    return Guiyom.DnD.Offer;
  type Offer_Handler is access function
    (sender : access Object'class; offer : Guiyom.DnD.Offer;
     user_data : System.Address) return Boolean;
  type Transition_Handler is access procedure
    (sender : access Object'class; user_data : System.Address);
  type Finished_Handler is access procedure
    (sender : access Object'class; result : Guiyom.DnD.Terminal_Result;
     user_data : System.Address);
  type Handlers is record
    on_start : Start_Handler := null;
    on_accept : Offer_Handler := null;
    on_enter : Transition_Handler := null;
    on_leave : Transition_Handler := null;
    on_drop : Offer_Handler := null;
    on_finished : Finished_Handler := null;
  end record;

  -- Creates one passive Label and owns at most that child thereafter.
  -- No extra or replacement child is admitted.
  -- Public removal or destruction of that Label leaves a safe empty surface;
  -- set_text then refuses, while layout, paint and surface destruction remain
  -- valid. No child ownership is hidden outside the ordinary Widget tree.
  function create (text : String) return Drag_Surface_Access;
  procedure set_text (self : in out Object; text : String);

  -- Requires Alive authority. The handler record/context are borrowed and
  -- replaced atomically. Clearing does not drain callbacks already copied:
  -- their code/context must remain valid until those invocations have ended.
  -- Registration emits no notification and changes no layout or paint state.
  procedure set_handlers
    (self : in out Object; callbacks : Handlers;
     user_data : System.Address := System.Null_Address);

  -- Paint intent only, not drag-session or target-acceptance authority.
  -- Requires Alive authority; repeated values are no-ops. Repaint happens
  -- after unlock only on a change; layout revisions are not advanced.
  procedure set_drag_over
    (self : in out Object; state : Boolean; changed : out Boolean);

  -- The default hooks snapshot under Alive authority and invoke off-lock,
  -- with no receiver access afterward. Existing Window routing owns retain,
  -- readmission and terminal delivery. Overrides may explicitly chain here;
  -- there is no additional automatic callback dispatch.
  overriding function on_drag_start (self : in out Object) return Guiyom.DnD.Offer;
  overriding function on_drag_accept
    (self : in out Object; offer : Guiyom.DnD.Offer) return Boolean;
  overriding procedure on_drag_enter (self : in out Object);
  overriding procedure on_drag_leave (self : in out Object);
  overriding function on_drag_drop
    (self : in out Object; offer : Guiyom.DnD.Offer) return Boolean;
  overriding procedure on_drag_finished
    (self : in out Object; result : Guiyom.DnD.Terminal_Result);
  -- Layout and paint hooks require the ordinary Widget.measure/arrange/draw
  -- dispatch entry, which retains this receiver and holds its original LCBS
  -- boundary. Call those entries rather than invoking hooks directly.
  -- Measurement/draw refuse terminal receiver or Label input revisions:
  -- a saturated stamp can no longer prove unchanged callback inputs.
  overriding function on_measure
    (self : in out Object; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result;
  overriding procedure on_arrange
    (self : in out Object; allocated_rect : Guiyom.Rect);
  overriding procedure on_draw
    (self : in out Object; batch : in out Guiyom.Render_Commands.Batch);

private
  -- Pointer-free equations shared by ordinary layout and future directed
  -- preparation. Original constraint minima are inset, not discarded.
  function child_constraints
    (metrics : Guiyom.Theme.Metrics; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Constraints;
  function intrinsic_measurement
    (metrics : Guiyom.Theme.Metrics; child_result : Guiyom.Measure_Result)
    return Guiyom.Measure_Result;
  function child_allocation
    (allocation : Guiyom.Rect; desired : Guiyom.Size) return Guiyom.Rect;

  type Prepared_Receipt_Mode is (Invalid, Ordinary, Intrinsic);

  type Object is new Guiyom.Widget.Object with record
    prepared_mode : Prepared_Receipt_Mode := Invalid;
    prepared_visible : Boolean := False;
    prepared_input_revision : Interfaces.Unsigned_64 := 0;
    prepared_label_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    prepared_parent : Guiyom.Widget.Widget_Access := null;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_label_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    inner_label : Guiyom.Widget.Label.Label_Access := null;
    callbacks : Handlers;
    callback_data : System.Address := System.Null_Address;
    drag_over : Boolean := False;
  end record;
  overriding procedure validate_child_attachment_locked
    (self : in out Object; child : Guiyom.Widget.Widget_Access);
  overriding procedure on_child_detached_locked
    (self : in out Object; child : Guiyom.Widget.Widget_Access; index : Positive);
end Guiyom.Widget.Drag_Surface;

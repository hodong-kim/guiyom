-- ============================================================================
-- guiyom-widget-hyperlink.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Guiyom.Widget.Button_Base;
with Guiyom.Widget.Label;
with System;
private with Interfaces;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;

package Guiyom.Widget.Hyperlink is

  type Object is new Guiyom.Widget.Button_Base.Object with private;
  type Hyperlink_Access is access all Object;

  type Activation_Handler is access procedure
    (sender    : access Object'class;
     user_data : System.Address);

  function create (text : String) return Hyperlink_Access;

  -- Registers one borrowed semantic activation callback. The callback and
  -- user_data must remain valid while the Hyperlink can be activated.
  procedure set_activation_handler
    (self      : in out Object;
     handler   : Activation_Handler;
     user_data : System.Address := System.NULL_ADDRESS);

  overriding procedure on_clicked (self : in out Object);

  procedure set_text
    (self : in out Object;
     text : String);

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

  function link_state_locked
    (self : in out Object) return Guiyom.Theme.Visual_State;

  -- Shared scalar arithmetic for legacy and immutable prepared layout.
  type Layout_Parameters is record
    minimum_target : Guiyom.Extent := 0;
  end record;
  function resolve_layout_parameters
    (scales : Guiyom.Scale_Set) return Layout_Parameters;
  function intrinsic_measurement
    (parameters : Layout_Parameters;
     label_result : Guiyom.Measure_Result) return Guiyom.Measure_Result;
  function label_allocation
    (allocation : Guiyom.Rect;
     label_size : Guiyom.Size) return Guiyom.Rect;

  type Object is new Guiyom.Widget.Button_Base.Object with record
    inner_label         : Guiyom.Widget.Label.Label_Access := null;
    activation_callback : Activation_Handler := null;
    activation_data     : System.Address := System.NULL_ADDRESS;
    -- Reset on explicit legacy measurement; stale prepared draw fails closed.
    prepared_cache_valid : Boolean := False;
    -- Distinct from the ordinary Geometry cache; legacy measure invalidates both.
    prepared_measurement_only_valid : Boolean := False;
    prepared_color : Guiyom.Color_RGBA := Guiyom.COLOR_BLACK;
    prepared_input_revision : Interfaces.Unsigned_64 := 0;
    prepared_label_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    -- Compare nonowning cache stamps only after fresh whole-tree admission.
    prepared_parent : Guiyom.Widget.Widget_Access := null;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_label_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
  end record;

  procedure initialize_composition
    (self : in out Object'class;
     text : String);

end Guiyom.Widget.Hyperlink;

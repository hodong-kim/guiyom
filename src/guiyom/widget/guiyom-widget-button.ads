-- ============================================================================
-- guiyom-widget-button.ads
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Guiyom.Widget.Button_Base;
with Guiyom.Widget.Label;
with System;
private with Interfaces;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;

package Guiyom.Widget.Button is

  type Object is new Guiyom.Widget.Button_Base.Object with private;

  overriding function border_surface (self : Object)
  return Guiyom.Widget.Border_Surface_Kind
  is (Guiyom.Widget.Painted_Border_Surface);
  type Button_Access is access all Object;

  type Click_Handler is access procedure
    (sender    : access Object'class;
     user_data : System.Address);

  function create (text : String) return Button_Access;

  --! Registers a borrowed semantic activation callback. The callback and its
  --! user_data must remain valid while the Button can be activated.
  procedure set_click_handler
    (self      : in out Object;
     handler   : Click_Handler;
     user_data : System.Address := System.NULL_ADDRESS);

  overriding procedure on_clicked (self : in out Object);

  procedure destroy (self : in out Button_Access);

  procedure set_text
    (self : in out Object;
     text  : String);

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

  -- Shared scalar arithmetic for legacy and immutable prepared layout.
  type Layout_Parameters is record
    horizontal_inset : Guiyom.Extent := 0;
    vertical_inset : Guiyom.Extent := 0;
    relief_extent : Guiyom.Extent := 0;
  end record;
  function resolve_layout_parameters
    (definition : Guiyom.Theme.Definition;
     scales : Guiyom.Scale_Set) return Layout_Parameters;
  function intrinsic_measurement
    (parameters : Layout_Parameters;
     label_result : Guiyom.Measure_Result) return Guiyom.Measure_Result;
  function label_allocation
    (parameters : Layout_Parameters;
     allocation : Guiyom.Rect;
     label_size : Guiyom.Size) return Guiyom.Rect;

  type Object is new Guiyom.Widget.Button_Base.Object with record
    inner_label        : Guiyom.Widget.Label.Label_Access := null;
    activation_handler : Click_Handler := null;
    click_data          : System.Address := System.NULL_ADDRESS;
    prepared_cache_valid : Boolean := False;
    prepared_measurement_only_valid : Boolean := False;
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

end Guiyom.Widget.Button;

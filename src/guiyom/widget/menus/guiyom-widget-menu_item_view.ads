-- ============================================================================
-- guiyom-widget-menu_item_view.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Guiyom.Widget.Label;
with Guiyom.Widget.Button_Base;
with System;
private with Interfaces;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;

package Guiyom.Widget.Menu_Item_View is

  type Object is new Guiyom.Widget.Button_Base.Object with private;
  type Menu_Item_View_Access is access all Object'class;

  type Activation_Handler is access procedure
    (sender    : access Object'class;
     user_data : System.Address);

  -- Creates a visual menu item shell with a text label. activation_enabled
  -- controls Action activation/presentation without disabling the Widget
  -- itself, so an unavailable Action row remains pointer-navigable for menu
  -- cascade tracking while never becoming activatable.
  function create
    (label              : String;
     activation_enabled : Boolean := True) return Menu_Item_View_Access;

  -- Registers one borrowed semantic activation callback. Pointer and keyboard
  -- activation converge through Button_Base.on_clicked before this callback.
  -- The callback code and user_data must remain valid while this item can be
  -- activated.
  procedure set_activation_handler
    (self      : in out Object;
     handler   : Activation_Handler;
     user_data : System.Address := System.NULL_ADDRESS);

  overriding procedure on_clicked (self : in out Object);

  -- Internal persistent presentation state used by Menu_Bar while one root
  -- menu is authoritative. It is separate from transient pointer hover/press.
  procedure set_open_state
    (self  : in out Object'class;
     state : Boolean);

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

  type Object is new Guiyom.Widget.Button_Base.Object with record
    prepared_cache_valid : Boolean := False;
    prepared_measurement_only_valid : Boolean := False;
    prepared_participates : Boolean := False;
    prepared_color : Guiyom.Color_RGBA := Guiyom.COLOR_BLACK;
    prepared_input_revision : Interfaces.Unsigned_64 := 0;
    prepared_label_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    -- Nonowning stamps are inspected only after fresh original-root authority.
    prepared_parent : Guiyom.Widget.Widget_Access := null;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_label_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    inner_label        : Guiyom.Widget.Label.Label_Access := null;
    open_state         : Boolean := False;
    activation_enabled : Boolean := True;
    activation_callback : Activation_Handler := null;
    activation_data    : System.Address := System.NULL_ADDRESS;
  end record;

  -- Shared resolved paint input for Legacy and the exact Prepared child owner.
  function current_item_colors
    (self : in out Object; definition : Guiyom.Theme.Definition)
    return Guiyom.Theme.Item_Colors;

end Guiyom.Widget.Menu_Item_View;

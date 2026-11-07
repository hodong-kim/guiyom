-- ============================================================================
-- guiyom-widget-image_button.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Guiyom.Image_Resource_Factory;
with Guiyom.Widget.Button_Base;
with Guiyom.Widget.Image;
with System;
private with Interfaces;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;

package Guiyom.Widget.Image_Button is

  MAX_CONTENT_EXTENT : constant Guiyom.Extent := 512;

  type Object is new Guiyom.Widget.Button_Base.Object with private;

  overriding function border_surface (self : Object)
  return Guiyom.Widget.Border_Surface_Kind
  is (Guiyom.Widget.Painted_Border_Surface);
  type Image_Button_Access is access all Object;

  type Click_Handler is access procedure
    (sender    : access Object'class;
     user_data : System.Address);

  -- Content extent is a logical square viewport in 1 .. MAX_CONTENT_EXTENT,
  -- independent of source dimensions. Preferred circular size satisfies Theme
  -- image_button_padding, image_button_minimum_diameter and opaque-corner
  -- containment independently, plus vertical relief. Minimum diameter describes
  -- the front only, excluding relief and focus paint overflow.
  -- Parent constraints may shrink content; surplus never enlarges the viewport.
  -- The passive Image aspect-fits without cropping. Hit testing uses the
  -- inherited rectangular allocation, including its ordinary relief footprint.
  function create
    (path           : String;
     content_extent : Guiyom.Extent;
     factory        : Guiyom.Image_Resource_Factory.Factory_Access := null)
  return Image_Button_Access;

  function create_from_icon_name
    (icon_name      : String;
     content_extent : Guiyom.Extent;
     factory        : Guiyom.Image_Resource_Factory.Factory_Access := null)
  return Image_Button_Access;

  procedure set_click_handler
    (self      : in out Object;
     handler   : Click_Handler;
     user_data : System.Address := System.NULL_ADDRESS);

  overriding procedure on_clicked (self : in out Object);

  procedure destroy (self : in out Image_Button_Access);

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
  -- Shared scalar arithmetic; no Image resource or provider work.
  type Layout_Parameters is record
    content_extent : Guiyom.Extent := 1;
    padding, minimum_diameter, relief : Guiyom.Extent := 0;
  end record;
  function resolve_layout_parameters
    (definition : Guiyom.Theme.Definition; scales : Guiyom.Scale_Set;
     content_extent : Guiyom.Extent) return Layout_Parameters;
  function intrinsic_measurement (parameters : Layout_Parameters)
  return Guiyom.Measure_Result;
  function image_allocation
    (parameters : Layout_Parameters; allocated_rect : Guiyom.Rect)
  return Guiyom.Rect;

  type Object is new Guiyom.Widget.Button_Base.Object with record
    prepared_cache_valid : Boolean := False;
    prepared_measurement_only : Boolean := False;
    prepared_input_revision : Interfaces.Unsigned_64 := 0;
    prepared_image_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    prepared_parent : Guiyom.Widget.Widget_Access := null;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_image_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    inner_image        : Guiyom.Widget.Image.Image_Access := null;
    content_extent     : Guiyom.Extent := 1;
    activation_handler : Click_Handler := null;
    click_data         : System.Address := System.NULL_ADDRESS;
  end record;

end Guiyom.Widget.Image_Button;

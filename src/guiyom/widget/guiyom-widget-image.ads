-- ============================================================================
-- guiyom-widget-image.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Ada.Strings.Unbounded;
with Guiyom.Image_Resource_Factory;
with Guiyom.Render_Resources;
with Interfaces;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;

package Guiyom.Widget.Image is

  --! summary: Defines how images scale within their allocated bounds.
  type Scaling_Mode is (Stretch, Aspect_Fit, Aspect_Fill);

  type Object is new Guiyom.Widget.Object with private;
  type Image_Access is access all Object'class;

  -- Controlled external asset failure. Allocation exhaustion remains
  -- Storage_Error; internal ownership/lifecycle violations remain Program_Error.
  Image_Load_Error : exception;

  --! summary: Creates an image widget for `path`. Resource loading occurs
  --! through the explicit factory or when the Widget joins a bound tree.
  function create
    (path    : String;
     factory : Guiyom.Image_Resource_Factory.Factory_Access := null)
  return Image_Access;

  procedure set_scaling_mode
    (self : in out Object;
     mode : Scaling_Mode);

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

  overriding procedure on_image_resource_factory_changed
    (self     : in out Object;
     previous : Guiyom.Image_Resource_Factory.Factory_Access;
     current  : Guiyom.Image_Resource_Factory.Factory_Access);

private
  -- Shared scalar measurement; resource acquisition/drawing remain separate.
  function intrinsic_measurement
    (binding_revision, resource_revision : Interfaces.Unsigned_64;
     orig_w, orig_h : Float) return Guiyom.Measure_Result;

  type Image_Source_Kind is (File_Path_Source, Icon_Name_Source);

  function create_from_icon_name_internal
    (icon_name        : String;
     requested_extent : Guiyom.Extent;
     factory          : Guiyom.Image_Resource_Factory.Factory_Access := null)
  return Image_Access;

  procedure draw_with_foreground_internal
    (self       : in out Object'class;
     batch      : in out Guiyom.Render_Commands.Batch;
     foreground : Guiyom.Color_RGBA;
     color_mode : out Guiyom.Render_Resources.Image_Color_Mode);

  type Object is new Guiyom.Widget.Object with record
    prepared_cache_valid : Boolean := False;
    prepared_measurement_only : Boolean := False;
    prepared_input_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    prepared_parent : Guiyom.Widget.Widget_Access := null;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    -- Refresh can publish these inputs before cleanup/invalidation completes.
    prepared_binding_revision : Interfaces.Unsigned_64 := 0;
    prepared_resource_revision : Interfaces.Unsigned_64 := 0;
    prepared_orig_w : Float := 0.0;
    prepared_orig_h : Float := 0.0;
    source_kind       : Image_Source_Kind := File_Path_Source;
    source_text       : Ada.Strings.Unbounded.Unbounded_String;
    icon_extent       : Guiyom.Extent := 0;
    resource          : Guiyom.Render_Resources.Image_Reference;
    -- Exact factory view that produced the active resource. The resource's
    -- Provider acquisition pins the underlying Provider object for this borrowed
    -- view's lifetime. This lets a failed rebind rollback revalidate the still-
    -- active exact resource instead of performing a second external load.
    resource_factory  : Guiyom.Image_Resource_Factory.Factory_Access := null;
    orig_w            : Float := 0.0;
    orig_h            : Float := 0.0;
    mode              : Scaling_Mode := Aspect_Fit;

    -- Resource construction is deliberately outside Widget LCBS. The transition
    -- mutex serializes only Image resource staging/finalization; ordinary draw,
    -- measure, and interaction never acquire it.
    resource_transition : Guiyom.Mutex;
    binding_revision    : Interfaces.Unsigned_64 := 0;
    resource_revision   : Interfaces.Unsigned_64 := 0;

    -- A failed provider-pin release retains exact ownership rather than
    -- pretending cleanup completed. Such an Image is quarantined until its
    -- owning operation reports/fixes the provider failure.
    failed_provider_pin : Guiyom.Image_Resource_Factory.Factory_Access := null;
  end record;

  overriding procedure on_image_resource_factory_refresh (self : in out Object);
  overriding procedure on_finalize_owned_resources (self : in out Object);

end Guiyom.Widget.Image;

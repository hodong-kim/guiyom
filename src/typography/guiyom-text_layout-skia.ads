-- ============================================================================
-- guiyom-text_layout-skia.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Lifecycle;
with Guiyom.Text_Layout_Factory;
with Guiyom.Text_Layout_Provider;
private with Guiyom.Render_Resources;
private with Interfaces.C;
private with Skia.Font_Collection;
private with Skia.FontMgr;

package Guiyom.Text_Layout.Skia is

  type Provider_Owner is limited private;

  function create_provider (owner : in out Provider_Owner)
  return Clair.Status.Code;

  function get_provider (owner : Provider_Owner)
  return Guiyom.Text_Layout_Provider.Provider_Access;

  function destroy_provider (owner : in out Provider_Owner)
  return Clair.Status.Code;

private

  function to_layout_extent
    (value : Float; numeric_required : Boolean) return Guiyom.Coord;

  type Native_Font_Style is record
    weight : Interfaces.C.int := 400;
    width  : Interfaces.C.int := 5;
    slant  : Interfaces.C.int := 0;
  end record;

  function lower_font_style
    (description : Guiyom.Fonts.Description) return Native_Font_Style;

  type Provider_Implementation is limited new
    Guiyom.Text_Layout_Provider.Provider and
    Guiyom.Text_Layout_Factory.Factory with record
      lifecycle_state : Guiyom.Provider_Lifecycle.Control;
      construction_mutex : Guiyom.Mutex;
      font_manager : Standard.Skia.FontMgr.Handle := Standard.Skia.FontMgr.NULL_HANDLE;
      font_collection : Standard.Skia.Font_Collection.Handle :=
        Standard.Skia.Font_Collection.NULL_HANDLE;
      cached_constructions : Natural := 0;
      cached_input_bytes : Natural := 0;
    end record;

  overriding function acquire (self : in out Provider_Implementation)
  return Clair.Status.Code;

  overriding function release (self : in out Provider_Implementation)
  return Clair.Status.Code;

  overriding function get_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function get_capabilities (self : Provider_Implementation)
  return Guiyom.Text_Layout_Provider.Capabilities;

  overriding function accepts_font_resource_family
    (self   : Provider_Implementation;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean;

  overriding function get_text_resource_family (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Resource_Family_Id;

  overriding function get_text_resource_kind (self : Provider_Implementation)
  return Guiyom.Text_Layout_Provider.Text_Resource_Kind;

  overriding function create_layout
    (self   : in out Provider_Implementation;
     layout : out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code;

  overriding function destroy_layout
    (self   : in out Provider_Implementation;
     layout : in out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code;

  overriding function get_provider_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id;

  type Provider_Implementation_Access is access all Provider_Implementation;

  type Provider_Owner is limited record
    provider : Provider_Implementation_Access := null;
  end record;

  type Layout_Object is new Guiyom.Text_Layout.Object with record
    provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    paragraph_resource : Guiyom.Render_Resources.Paragraph_Reference;

    failure_stage : Natural range 0 .. 5 := 0;
    cleanup_failed : Boolean := False;
  end record;

  type Layout_Access is access all Layout_Object'class;

  overriding procedure compute_layout (self : in out Layout_Object);

  overriding function get_rects_for_range_impl
    (self        : in out Layout_Object;
     start_idx   : Natural;
     end_idx     : Natural;
     height_mode : Guiyom.Text_Layout.Rect_Height_Mode;
     width_mode  : Guiyom.Text_Layout.Rect_Width_Mode)
  return Guiyom.Text_Layout.Text_Box_Array;

  overriding function get_text_position_at_coordinate_impl
    (self : in out Layout_Object;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Text_Layout.Text_Hit;

  overriding procedure acquire_current_paragraph_reference
    (self      : in out Layout_Object;
     reference : in out Guiyom.Render_Resources.Paragraph_Reference);

  overriding procedure finalize (self : in out Layout_Object);

  function diagnostic_reference_count (owner : Provider_Owner) return Natural;
  function diagnostic_initialization_count
    (owner : Provider_Owner) return Natural;
  function diagnostic_finalization_count
    (owner : Provider_Owner) return Natural;
  function diagnostic_has_fault (owner : Provider_Owner) return Boolean;
  procedure reset_diagnostics_for_test (owner : in out Provider_Owner);

end Guiyom.Text_Layout.Skia;

-- ============================================================================
-- guiyom-graphics-skia.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Graphics_Provider;
with Guiyom.Image_Resource_Factory;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Lifecycle;
with Guiyom.Renderer;
with Guiyom.Renderer_Factory;
with Guiyom.Render_Resources;

package Guiyom.Graphics.Skia is

  type Provider_Owner is limited private;

  function create_provider (owner : in out Provider_Owner)
  return Clair.Status.Code;

  function get_provider (owner : Provider_Owner)
  return Guiyom.Graphics_Provider.Provider_Access;

  function destroy_provider (owner : in out Provider_Owner)
  return Clair.Status.Code;

private

  type Provider_Implementation is limited new
    Guiyom.Graphics_Provider.Provider and
    Guiyom.Renderer_Factory.Factory and
    Guiyom.Image_Resource_Factory.Named_Icon_Factory with record
      lifecycle_state : Guiyom.Provider_Lifecycle.Control;
    end record;

  overriding function get_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function get_capabilities (self : Provider_Implementation)
  return Guiyom.Graphics_Provider.Capabilities;

  overriding function get_surface_resource_family
    (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Resource_Family_Id;

  overriding function accepts_target_resource_family
    (self   : Provider_Implementation;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean;

  overriding function accepts_text_resource_family
    (self   : Provider_Implementation;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean;

  overriding function get_provider_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function get_resource_family (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Resource_Family_Id;

  overriding function create_from_file
    (self     : in out Provider_Implementation;
     path     : String;
     resource : in out Guiyom.Render_Resources.Image_Reference;
     width    : out Float;
     height   : out Float;
     kind     : out Guiyom.Render_Resources.Image_Kind)
  return Guiyom.Image_Resource_Factory.Load_Result;

  overriding function create_from_icon_name
    (self             : in out Provider_Implementation;
     name             : String;
     requested_extent : Guiyom.Extent;
     resource         : in out Guiyom.Render_Resources.Image_Reference;
     width    : out Float;
     height   : out Float;
     kind     : out Guiyom.Render_Resources.Image_Kind)
  return Guiyom.Image_Resource_Factory.Load_Result;

  overriding function create_renderer
    (self     : in out Provider_Implementation;
     width    : Integer;
     height   : Integer;
     renderer : out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code;

  overriding function destroy_renderer
    (self     : in out Provider_Implementation;
     renderer : in out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code;

  overriding function acquire (self : in out Provider_Implementation)
  return Clair.Status.Code;

  overriding function release (self : in out Provider_Implementation)
  return Clair.Status.Code;

  type Provider_Implementation_Access is access all Provider_Implementation;

  type Provider_Owner is limited record
    provider : Provider_Implementation_Access := null;
  end record;

  function diagnostic_reference_count (owner : Provider_Owner) return Natural;
  function diagnostic_initialization_count (owner : Provider_Owner) return Natural;
  function diagnostic_finalization_count (owner : Provider_Owner) return Natural;
  function diagnostic_has_fault (owner : Provider_Owner) return Boolean;
  procedure reset_diagnostics_for_test (owner : in out Provider_Owner);

end Guiyom.Graphics.Skia;

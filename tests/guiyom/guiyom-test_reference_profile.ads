-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Font_Provider;
with Guiyom.Graphics_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Renderer;
with Guiyom.Renderer_Factory;
with Guiyom.Rendering_Profile;
with Guiyom.Text_Layout_Provider;

-- Test-only coherent profile for Reference text resources. The renderer is a
-- deliberate non-drawing stub: these fixtures must not submit native drawing.
-- Provider identities, capabilities and public counters preserve the original
-- Tests.Label_Presentation implementation.
package Guiyom.Test_Reference_Profile is

  PREPARED_GRAPHICS_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (16#4755_4959_4F4D_9301#, 1);
  PREPARED_FONT_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (16#4755_4959_4F4D_9301#, 2);
  PREPARED_PROFILE_ID : constant Guiyom.Provider_Identity.Profile_Id :=
    Guiyom.Provider_Identity.make_profile_id (16#4755_4959_4F4D_9401#, 1);
  PREPARED_SURFACE_FAMILY_ID : constant Guiyom.Provider_Identity.Resource_Family_Id :=
    Guiyom.Provider_Identity.make_resource_family_id
      (16#4755_4959_4F4D_9501#, 1);

  type Prepared_Graphics is new Guiyom.Graphics_Provider.Provider and
    Guiyom.Renderer_Factory.Factory with record
      acquire_count : Natural := 0;
      release_count : Natural := 0;
    end record;

  overriding function get_identity (self : Prepared_Graphics)
  return Guiyom.Provider_Identity.Provider_Id;
  overriding function get_capabilities (self : Prepared_Graphics)
  return Guiyom.Graphics_Provider.Capabilities;
  overriding function get_surface_resource_family (self : Prepared_Graphics)
  return Guiyom.Provider_Identity.Resource_Family_Id;
  overriding function accepts_target_resource_family
    (self : Prepared_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id) return Boolean;
  overriding function accepts_text_resource_family
    (self : Prepared_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id) return Boolean;
  overriding function create_renderer
    (self : in out Prepared_Graphics;
     width : Integer;
     height : Integer;
     renderer : out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code;
  overriding function destroy_renderer
    (self : in out Prepared_Graphics;
     renderer : in out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code;
  overriding function acquire (self : in out Prepared_Graphics)
  return Clair.Status.Code;
  overriding function release (self : in out Prepared_Graphics)
  return Clair.Status.Code;

  type Prepared_Font is new Guiyom.Font_Provider.Provider with record
    acquire_count : Natural := 0;
    release_count : Natural := 0;
  end record;

  overriding function get_identity (self : Prepared_Font)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function get_font_resource_family (self : Prepared_Font)
  return Guiyom.Provider_Identity.Resource_Family_Id;
  overriding function acquire (self : in out Prepared_Font)
  return Clair.Status.Code;
  overriding function release (self : in out Prepared_Font)
  return Clair.Status.Code;

  type Prepared_Profile is new Guiyom.Rendering_Profile.Profile with record
    graphics : Guiyom.Graphics_Provider.Provider_Access := null;
    font : Guiyom.Font_Provider.Provider_Access := null;
    text : Guiyom.Text_Layout_Provider.Provider_Access := null;
  end record;

  overriding function get_identity (self : Prepared_Profile)
  return Guiyom.Provider_Identity.Profile_Id;
  overriding function get_graphics_provider (self : Prepared_Profile)
  return Guiyom.Graphics_Provider.Provider_Access;
  overriding function get_font_provider (self : Prepared_Profile)
  return Guiyom.Font_Provider.Provider_Access;
  overriding function get_text_layout_provider (self : Prepared_Profile)
  return Guiyom.Text_Layout_Provider.Provider_Access;

end Guiyom.Test_Reference_Profile;

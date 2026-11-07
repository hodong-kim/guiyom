-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Text_Layout.Reference_Provider;

package body Guiyom.Test_Reference_Profile is
  use type Guiyom.Provider_Identity.Resource_Family_Id;
  use type Guiyom.Renderer.Renderer_Access;

  overriding function get_identity (self : Prepared_Graphics)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return PREPARED_GRAPHICS_ID;
  end get_identity;

  overriding function get_capabilities (self : Prepared_Graphics)
  return Guiyom.Graphics_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return
      (supports_shapes => True,
       supports_images => False,
       supports_native_text_resources => True,
       supports_portable_glyph_runs => False);
  end get_capabilities;

  overriding function get_surface_resource_family (self : Prepared_Graphics)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return PREPARED_SURFACE_FAMILY_ID;
  end get_surface_resource_family;

  overriding function accepts_target_resource_family
    (self : Prepared_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id) return Boolean
  is
    pragma unreferenced (self);
  begin
    return not Guiyom.Provider_Identity.is_null (family);
  end accepts_target_resource_family;

  overriding function accepts_text_resource_family
    (self : Prepared_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id) return Boolean
  is
    pragma unreferenced (self);
  begin
    return family =
      Guiyom.Text_Layout.Reference_Provider.text_resource_family;
  end accepts_text_resource_family;

  overriding function create_renderer
    (self : in out Prepared_Graphics;
     width : Integer;
     height : Integer;
     renderer : out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code
  is
    pragma unreferenced (self, width, height);
  begin
    renderer := null;
    return Clair.Status.INTERNAL_ERROR;
  end create_renderer;

  overriding function destroy_renderer
    (self : in out Prepared_Graphics;
     renderer : in out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code
  is
    pragma unreferenced (self);
  begin
    if renderer = null then
      return Clair.Status.INVALID_ARGUMENT;
    end if;
    return Clair.Status.INTERNAL_ERROR;
  end destroy_renderer;

  overriding function acquire (self : in out Prepared_Graphics)
  return Clair.Status.Code is
  begin
    self.acquire_count := self.acquire_count + 1;
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Prepared_Graphics)
  return Clair.Status.Code is
  begin
    self.release_count := self.release_count + 1;
    return Clair.Status.OK;
  end release;

  overriding function get_identity (self : Prepared_Font)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return PREPARED_FONT_ID;
  end get_identity;

  overriding function get_font_resource_family (self : Prepared_Font)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Text_Layout.Reference_Provider.font_resource_family;
  end get_font_resource_family;

  overriding function acquire (self : in out Prepared_Font)
  return Clair.Status.Code is
  begin
    self.acquire_count := self.acquire_count + 1;
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Prepared_Font)
  return Clair.Status.Code is
  begin
    self.release_count := self.release_count + 1;
    return Clair.Status.OK;
  end release;

  overriding function get_identity (self : Prepared_Profile)
  return Guiyom.Provider_Identity.Profile_Id
  is
    pragma unreferenced (self);
  begin
    return PREPARED_PROFILE_ID;
  end get_identity;

  overriding function get_graphics_provider (self : Prepared_Profile)
  return Guiyom.Graphics_Provider.Provider_Access is
  begin
    return self.graphics;
  end get_graphics_provider;

  overriding function get_font_provider (self : Prepared_Profile)
  return Guiyom.Font_Provider.Provider_Access is
  begin
    return self.font;
  end get_font_provider;

  overriding function get_text_layout_provider (self : Prepared_Profile)
  return Guiyom.Text_Layout_Provider.Provider_Access is
  begin
    return self.text;
  end get_text_layout_provider;

end Guiyom.Test_Reference_Profile;

-- ============================================================================
-- guiyom-rendering_profile-skia.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Font_Provider;
with Guiyom.Fonts.Skia;
with Guiyom.Graphics.Skia;
with Guiyom.Graphics_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Text_Layout_Provider;
with Guiyom.Text_Layout.Skia;

package Guiyom.Rendering_Profile.Skia is

  type Owner is limited private;

  function create_profile (self : in out Owner) return Clair.Status.Code;

  -- Borrowed while Owner retains the Profile and all referenced Providers.
  function get_profile (self : Owner)
  return Guiyom.Rendering_Profile.Profile_Access;

  -- Rejected or partial Provider teardown leaves retained state retryable and
  -- never leaves the retained Profile pointing at successfully freed Providers.
  function destroy_profile (self : in out Owner) return Clair.Status.Code;

  function is_empty (self : Owner) return Boolean;

private

  type Profile_Implementation is limited new
    Guiyom.Rendering_Profile.Profile with record
      graphics    : Guiyom.Graphics_Provider.Provider_Access := null;
      font        : Guiyom.Font_Provider.Provider_Access := null;
      text_layout : Guiyom.Text_Layout_Provider.Provider_Access := null;
    end record;

  overriding function get_identity (self : Profile_Implementation)
  return Guiyom.Provider_Identity.Profile_Id;

  overriding function get_graphics_provider (self : Profile_Implementation)
  return Guiyom.Graphics_Provider.Provider_Access;

  overriding function get_font_provider (self : Profile_Implementation)
  return Guiyom.Font_Provider.Provider_Access;

  overriding function get_text_layout_provider (self : Profile_Implementation)
  return Guiyom.Text_Layout_Provider.Provider_Access;

  type Profile_Implementation_Access is access all Profile_Implementation;

  type Owner is limited record
    graphics_owner   : Guiyom.Graphics.Skia.Provider_Owner;
    font_owner       : Guiyom.Fonts.Skia.Provider_Owner;
    text_layout_owner : Guiyom.Text_Layout.Skia.Provider_Owner;
    profile          : Profile_Implementation_Access := null;
  end record;

end Guiyom.Rendering_Profile.Skia;

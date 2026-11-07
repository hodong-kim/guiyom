-- ============================================================================
-- guiyom-rendering_profile-skia.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
with Guiyom.Provider_Identity.Skia;

package body Guiyom.Rendering_Profile.Skia is

  use type Clair.Status.Code;
  use type Guiyom.Font_Provider.Provider_Access;
  use type Guiyom.Graphics_Provider.Provider_Access;
  use type Guiyom.Text_Layout_Provider.Provider_Access;

  procedure free_profile is new Ada.Unchecked_Deallocation
    (object => Profile_Implementation,
     name   => Profile_Implementation_Access);

  function is_empty (self : Owner) return Boolean is
  begin
    return self.profile = null and then
      Guiyom.Graphics.Skia.get_provider (self.graphics_owner) = null and then
      Guiyom.Fonts.Skia.get_provider (self.font_owner) = null and then
      Guiyom.Text_Layout.Skia.get_provider (self.text_layout_owner) = null;
  end is_empty;

  function destroy_profile (self : in out Owner) return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    -- Provider storage must remain valid for every active Profile lease.  Tear
    -- down the owned Providers first and retain the Profile object whenever
    -- any Provider still rejects destruction.
    if Guiyom.Text_Layout.Skia.get_provider (self.text_layout_owner) /= null then
      status := Guiyom.Text_Layout.Skia.destroy_provider (self.text_layout_owner);
      if status /= Clair.Status.OK then
        return status;
      end if;
      if self.profile /= null then
        self.profile.text_layout := null;
      end if;
    end if;

    if Guiyom.Fonts.Skia.get_provider (self.font_owner) /= null then
      status := Guiyom.Fonts.Skia.destroy_provider (self.font_owner);
      if status /= Clair.Status.OK then
        return status;
      end if;
      if self.profile /= null then
        self.profile.font := null;
      end if;
    end if;

    if Guiyom.Graphics.Skia.get_provider (self.graphics_owner) /= null then
      status := Guiyom.Graphics.Skia.destroy_provider (self.graphics_owner);
      if status /= Clair.Status.OK then
        return status;
      end if;
      if self.profile /= null then
        self.profile.graphics := null;
      end if;
    end if;

    if self.profile /= null then
      begin
        free_profile (self.profile);
      exception
        when others =>
          return Clair.Status.INTERNAL_ERROR;
      end;
    end if;

    return Clair.Status.OK;
  end destroy_profile;

  function create_profile (self : in out Owner) return Clair.Status.Code
  is
    status  : Clair.Status.Code;
    graphics : Guiyom.Graphics_Provider.Provider_Access;
    font : Guiyom.Font_Provider.Provider_Access;
    text_layout : Guiyom.Text_Layout_Provider.Provider_Access;

    procedure cleanup_failed_create is
    begin
      begin
        declare
          ignored : constant Clair.Status.Code := destroy_profile (self);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      exception
        when others =>
          null;
      end;
    end cleanup_failed_create;
  begin
    if not is_empty (self) then
      return Clair.Status.INVALID_STATE;
    end if;

    status := Guiyom.Graphics.Skia.create_provider (self.graphics_owner);
    if status /= Clair.Status.OK then
      return status;
    end if;

    status := Guiyom.Fonts.Skia.create_provider (self.font_owner);
    if status /= Clair.Status.OK then
      cleanup_failed_create;
      return status;
    end if;

    status := Guiyom.Text_Layout.Skia.create_provider (self.text_layout_owner);
    if status /= Clair.Status.OK then
      cleanup_failed_create;
      return status;
    end if;

    graphics := Guiyom.Graphics.Skia.get_provider (self.graphics_owner);
    font := Guiyom.Fonts.Skia.get_provider (self.font_owner);
    text_layout := Guiyom.Text_Layout.Skia.get_provider (self.text_layout_owner);
    if graphics = null or else font = null or else text_layout = null then
      cleanup_failed_create;
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    begin
      self.profile := new Profile_Implementation'
        (graphics    => graphics,
         font        => font,
         text_layout => text_layout);
    exception
      when Storage_Error =>
        cleanup_failed_create;
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        cleanup_failed_create;
        return Clair.Status.INTERNAL_ERROR;
    end;

    return Clair.Status.OK;
  end create_profile;

  function get_profile (self : Owner)
  return Guiyom.Rendering_Profile.Profile_Access is
  begin
    return Guiyom.Rendering_Profile.Profile_Access(self.profile);
  end get_profile;

  overriding function get_identity (self : Profile_Implementation)
  return Guiyom.Provider_Identity.Profile_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.Skia.SKIA_PROFILE_ID;
  end get_identity;

  overriding function get_graphics_provider (self : Profile_Implementation)
  return Guiyom.Graphics_Provider.Provider_Access is
  begin
    return self.graphics;
  end get_graphics_provider;

  overriding function get_font_provider (self : Profile_Implementation)
  return Guiyom.Font_Provider.Provider_Access is
  begin
    return self.font;
  end get_font_provider;

  overriding function get_text_layout_provider (self : Profile_Implementation)
  return Guiyom.Text_Layout_Provider.Provider_Access is
  begin
    return self.text_layout;
  end get_text_layout_provider;

end Guiyom.Rendering_Profile.Skia;

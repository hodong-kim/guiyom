-- ============================================================================
-- guiyom-rendering_profile.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Image_Resource_Factory;
with Guiyom.Renderer_Factory;
with Guiyom.Text_Layout_Factory;

package body Guiyom.Rendering_Profile is

  use type Clair.Status.Code;
  use type Guiyom.Display_Provider.Provider_Access;
  use type Guiyom.Font_Provider.Provider_Access;
  use type Guiyom.Graphics_Provider.Provider_Access;
  use type Guiyom.Image_Resource_Factory.Factory_Access;
  use type Guiyom.Renderer_Factory.Factory_Access;
  use type Guiyom.Text_Layout_Provider.Provider_Access;
  use type Guiyom.Text_Layout_Provider.Text_Resource_Kind;
  use type Guiyom.Text_Layout_Factory.Factory_Access;

  type Provider_Set is record
    graphics    : Guiyom.Graphics_Provider.Provider_Access;
    font        : Guiyom.Font_Provider.Provider_Access;
    text_layout : Guiyom.Text_Layout_Provider.Provider_Access;
  end record;

  function get_providers (self : Profile'class) return Provider_Set is
  begin
    return
      (graphics    => get_graphics_provider (self),
       font        => get_font_provider (self),
       text_layout => get_text_layout_provider (self));
  end get_providers;

  function providers_are_present (providers : Provider_Set) return Boolean is
  begin
    return providers.graphics /= null and then
           providers.font /= null and then
           providers.text_layout /= null;
  end providers_are_present;

  function identities_are_valid
    (self      : Profile'class;
     providers : Provider_Set)
  return Boolean
  is
    use Guiyom.Provider_Identity;
  begin
    return not is_null (get_identity (self)) and then
           not is_null
             (Guiyom.Graphics_Provider.get_identity
                (providers.graphics.all)) and then
           not is_null
             (Guiyom.Font_Provider.get_identity
                (providers.font.all)) and then
           not is_null
             (Guiyom.Text_Layout_Provider.get_identity
                (providers.text_layout.all));
  end identities_are_valid;

  function resource_families_are_valid (providers : Provider_Set) return Boolean
  is
    use Guiyom.Provider_Identity;
  begin
    return not is_null
      (Guiyom.Graphics_Provider.get_surface_resource_family
         (providers.graphics.all)) and then
      not is_null
        (Guiyom.Font_Provider.get_font_resource_family
           (providers.font.all)) and then
      not is_null
        (Guiyom.Text_Layout_Provider.get_text_resource_family
           (providers.text_layout.all));
  end resource_families_are_valid;

  function profile_structure_is_valid
    (self      : Profile'class;
     providers : Provider_Set)
  return Boolean
  is
    renderer_factory   : Guiyom.Renderer_Factory.Factory_Access;
    text_layout_factory : Guiyom.Text_Layout_Factory.Factory_Access;
    image_factory      : Guiyom.Image_Resource_Factory.Factory_Access;
    graphics_caps      : Guiyom.Graphics_Provider.Capabilities;
  begin
    if not providers_are_present (providers) or else
       not identities_are_valid (self, providers) or else
       not resource_families_are_valid (providers)
    then
      return False;
    end if;

    renderer_factory := Guiyom.Renderer_Factory.from_provider
      (providers.graphics);
    text_layout_factory := Guiyom.Text_Layout_Factory.from_provider
      (providers.text_layout);
    graphics_caps := providers.graphics.get_capabilities;

    if graphics_caps.supports_images then
      image_factory := Guiyom.Image_Resource_Factory.from_provider
        (providers.graphics);
    end if;

    return renderer_factory /= null and then
           text_layout_factory /= null and then
           (not graphics_caps.supports_images or else image_factory /= null);
  end profile_structure_is_valid;

  function validate_compatibility_for
    (self      : Profile'class;
     providers : Provider_Set;
     display   : Guiyom.Display_Provider.Provider_Access)
  return Clair.Status.Code
  is
    use Guiyom.Provider_Identity;

    display_family        : Resource_Family_Id;
    font_family           : Resource_Family_Id;
    text_family           : Resource_Family_Id;
    graphics_capabilities : Guiyom.Graphics_Provider.Capabilities;
    text_kind : Guiyom.Text_Layout_Provider.Text_Resource_Kind;
  begin
    if display = null or else
       not profile_structure_is_valid (self, providers)
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    if is_null
      (Guiyom.Display_Provider.get_identity (display.all))
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    display_family :=
      Guiyom.Display_Provider.get_target_resource_family (display.all);
    font_family :=
      Guiyom.Font_Provider.get_font_resource_family (providers.font.all);
    text_family :=
      Guiyom.Text_Layout_Provider.get_text_resource_family
        (providers.text_layout.all);

    if is_null (display_family) then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    if not Guiyom.Graphics_Provider.accepts_target_resource_family
      (providers.graphics.all, display_family)
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    if not Guiyom.Text_Layout_Provider.accepts_font_resource_family
      (providers.text_layout.all, font_family)
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    if not Guiyom.Graphics_Provider.accepts_text_resource_family
      (providers.graphics.all, text_family)
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    graphics_capabilities :=
      Guiyom.Graphics_Provider.get_capabilities (providers.graphics.all);
    text_kind :=
      Guiyom.Text_Layout_Provider.get_text_resource_kind
        (providers.text_layout.all);

    if text_kind = Guiyom.Text_Layout_Provider.Native_Text_Resource and then
       not graphics_capabilities.supports_native_text_resources
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    if text_kind = Guiyom.Text_Layout_Provider.Portable_Glyph_Run and then
       not graphics_capabilities.supports_portable_glyph_runs
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    return Clair.Status.OK;
  end validate_compatibility_for;

  function validate_compatibility
    (self    : Profile'class;
     display : Guiyom.Display_Provider.Provider_Access)
  return Clair.Status.Code
  is
    providers : constant Provider_Set := get_providers (self);
  begin
    return validate_compatibility_for (self, providers, display);
  end validate_compatibility;

  procedure clear_lease (lease : in out Profile_Lease) is
  begin
    lease.state            := Empty;
    lease.graphics         := null;
    lease.font             := null;
    lease.text_layout      := null;
    lease.owns_graphics    := False;
    lease.owns_font        := False;
    lease.owns_text_layout := False;
    lease.diagnostics      := (others => <>);
  end clear_lease;

  procedure bind_prepared
    (lease     : in out Profile_Lease;
     providers : Provider_Set) is
  begin
    lease.state            := Prepared;
    lease.graphics         := providers.graphics;
    lease.font             := providers.font;
    lease.text_layout      := providers.text_layout;
    lease.owns_graphics    := False;
    lease.owns_font        := False;
    lease.owns_text_layout := False;
    lease.diagnostics      := (others => <>);
  end bind_prepared;

  procedure record_cleanup_failure
    (lease  : in out Profile_Lease;
     status : Clair.Status.Code) is
  begin
    if status = Clair.Status.OK then
      return;
    end if;

    if lease.diagnostics.failure_count = 0 then
      lease.diagnostics.first_failure := status;
    end if;

    if lease.diagnostics.failure_count < 3 then
      lease.diagnostics.failure_count :=
        lease.diagnostics.failure_count + 1;
    end if;
  end record_cleanup_failure;

  function prepare_acquire
    (self    : Profile'class;
     display : Guiyom.Display_Provider.Provider_Access;
     lease   : in out Profile_Lease)
  return Clair.Status.Code
  is
    providers : constant Provider_Set := get_providers (self);
    status    : Clair.Status.Code;
  begin
    if lease.state /= Empty then
      return Clair.Status.INVALID_STATE;
    end if;

    status := validate_compatibility_for (self, providers, display);
    if status /= Clair.Status.OK then
      return status;
    end if;

    bind_prepared (lease, providers);
    return Clair.Status.OK;
  end prepare_acquire;

  function acquire (lease : in out Profile_Lease) return Clair.Status.Code
  is
    status          : Clair.Status.Code;
    rollback_status : Clair.Status.Code;
  begin
    if lease.state /= Prepared or else
       lease.graphics = null or else
       lease.font = null or else
       lease.text_layout = null
    then
      return Clair.Status.INVALID_STATE;
    end if;

    status := Guiyom.Graphics_Provider.acquire (lease.graphics.all);
    if status /= Clair.Status.OK then
      clear_lease (lease);
      return status;
    end if;
    lease.owns_graphics := True;

    status := Guiyom.Font_Provider.acquire (lease.font.all);
    if status /= Clair.Status.OK then
      rollback_status := Guiyom.Graphics_Provider.release (lease.graphics.all);
      if rollback_status = Clair.Status.OK then
        lease.owns_graphics := False;
        lease.graphics      := null;
        clear_lease (lease);
      else
        record_cleanup_failure (lease, rollback_status);
        lease.state       := Faulted;
        lease.font        := null;
        lease.text_layout := null;
      end if;
      return status;
    end if;
    lease.owns_font := True;

    status := Guiyom.Text_Layout_Provider.acquire (lease.text_layout.all);
    if status /= Clair.Status.OK then
      rollback_status := Guiyom.Font_Provider.release (lease.font.all);
      if rollback_status = Clair.Status.OK then
        lease.owns_font := False;
        lease.font      := null;
      else
        record_cleanup_failure (lease, rollback_status);
      end if;

      rollback_status := Guiyom.Graphics_Provider.release (lease.graphics.all);
      if rollback_status = Clair.Status.OK then
        lease.owns_graphics := False;
        lease.graphics      := null;
      else
        record_cleanup_failure (lease, rollback_status);
      end if;

      lease.text_layout := null;
      if lease.diagnostics.failure_count = 0 then
        clear_lease (lease);
      else
        lease.state := Faulted;
      end if;
      return status;
    end if;
    lease.owns_text_layout := True;
    lease.state            := Active;
    return Clair.Status.OK;
  end acquire;

  function acquire
    (self  : Profile'class;
     lease : in out Profile_Lease)
  return Clair.Status.Code
  is
    providers : constant Provider_Set := get_providers (self);
  begin
    if lease.state /= Empty then
      return Clair.Status.INVALID_STATE;
    end if;

    if not profile_structure_is_valid (self, providers) then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    bind_prepared (lease, providers);
    return acquire (lease);
  end acquire;

  function cancel_prepare (lease : in out Profile_Lease)
  return Clair.Status.Code is
  begin
    if lease.state /= Prepared then
      return Clair.Status.INVALID_STATE;
    end if;

    clear_lease (lease);
    return Clair.Status.OK;
  end cancel_prepare;

  function release (lease : in out Profile_Lease) return Clair.Status.Code
  is
    result : Clair.Status.Code := Clair.Status.OK;
    status : Clair.Status.Code;
  begin
    if lease.state = Faulted then
      return Clair.Status.INTERNAL_ERROR;
    end if;

    if lease.state /= Active then
      return Clair.Status.INVALID_STATE;
    end if;

    if lease.owns_text_layout then
      status := Guiyom.Text_Layout_Provider.release (lease.text_layout.all);
      if status = Clair.Status.OK then
        lease.owns_text_layout := False;
        lease.text_layout      := null;
      else
        if result = Clair.Status.OK then
          result := status;
        end if;
        record_cleanup_failure (lease, status);
      end if;
    end if;

    if lease.owns_font then
      status := Guiyom.Font_Provider.release (lease.font.all);
      if status = Clair.Status.OK then
        lease.owns_font := False;
        lease.font      := null;
      else
        if result = Clair.Status.OK then
          result := status;
        end if;
        record_cleanup_failure (lease, status);
      end if;
    end if;

    if lease.owns_graphics then
      status := Guiyom.Graphics_Provider.release (lease.graphics.all);
      if status = Clair.Status.OK then
        lease.owns_graphics := False;
        lease.graphics      := null;
      else
        if result = Clair.Status.OK then
          result := status;
        end if;
        record_cleanup_failure (lease, status);
      end if;
    end if;

    if result = Clair.Status.OK then
      clear_lease (lease);
    else
      lease.state := Faulted;
    end if;

    return result;
  end release;

  function is_active (lease : Profile_Lease) return Boolean is
  begin
    return lease.owns_graphics or else
           lease.owns_font or else
           lease.owns_text_layout;
  end is_active;

  function has_fault (lease : Profile_Lease) return Boolean is
  begin
    return lease.state = Faulted;
  end has_fault;

  function get_cleanup_diagnostics (lease : Profile_Lease)
  return Cleanup_Diagnostic_Snapshot is
  begin
    return lease.diagnostics;
  end get_cleanup_diagnostics;

  function get_graphics_provider (lease : Profile_Lease)
  return Guiyom.Graphics_Provider.Provider_Access is
  begin
    return lease.graphics;
  end get_graphics_provider;

  function get_font_provider (lease : Profile_Lease)
  return Guiyom.Font_Provider.Provider_Access is
  begin
    return lease.font;
  end get_font_provider;

  function get_text_layout_provider (lease : Profile_Lease)
  return Guiyom.Text_Layout_Provider.Provider_Access is
  begin
    return lease.text_layout;
  end get_text_layout_provider;

end Guiyom.Rendering_Profile;

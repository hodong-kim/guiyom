-- ============================================================================
-- guiyom-runtime-default_generic.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Runtime.Default_Generic is

  use type Clair.Status.Code;
  use type Guiyom.Display_Provider.Provider_Access;
  use type Guiyom.Rendering_Profile.Profile_Access;

  function is_empty (self : Owner) return Boolean is
  begin
    return Guiyom.Runtime.get_state (self.runtime) = Guiyom.Runtime.Uninitialized
      and then get_provider (self.backend_owner) = null
      and then rendering_profile_is_empty (self.profile_owner);
  end is_empty;

  function initialize
    (self          : in out Owner;
     config        : Guiyom.Runtime.Configuration :=
       Guiyom.Runtime.DEFAULT_CONFIGURATION) return Clair.Status.Code
  is
    provider : Guiyom.Display_Provider.Provider_Access;
    profile  : Guiyom.Rendering_Profile.Profile_Access;
    status   : Clair.Status.Code;

    procedure cleanup_failed_initialize is
    begin
      begin
        if not rendering_profile_is_empty (self.profile_owner) then
          declare
            ignored : constant Clair.Status.Code :=
              destroy_rendering_profile (self.profile_owner);
            pragma unreferenced (ignored);
          begin
            null;
          end;
        end if;
      exception
        when others =>
          null;
      end;

      begin
        if get_provider (self.backend_owner) /= null then
          declare
            ignored : constant Clair.Status.Code :=
              destroy_provider (self.backend_owner);
            pragma unreferenced (ignored);
          begin
            null;
          end;
        end if;
      exception
        when others =>
          null;
      end;
    end cleanup_failed_initialize;
  begin
    if not is_empty (self) then
      return Clair.Status.INVALID_STATE;
    end if;

    status := create_provider (self.backend_owner);
    if status /= Clair.Status.OK then
      return status;
    end if;

    status := create_rendering_profile (self.profile_owner);
    if status /= Clair.Status.OK then
      cleanup_failed_initialize;
      return status;
    end if;

    provider := get_provider (self.backend_owner);
    profile  := get_rendering_profile (self.profile_owner);
    if provider = null or else profile = null then
      status := Clair.Status.CONTRACT_VIOLATION;
      cleanup_failed_initialize;
      return status;
    end if;

    status := Guiyom.Runtime.initialize
      (self.runtime, provider, profile, config);
    if status /= Clair.Status.OK then
      cleanup_failed_initialize;
    end if;
    return status;
  exception
    when others =>
      cleanup_failed_initialize;
      raise;
  end initialize;

  function get_runtime (self : in out Owner) return Runtime_Access is
  begin
    if Guiyom.Runtime.get_state (self.runtime) /= Guiyom.Runtime.Ready then
      raise Program_Error with
        "Guiyom.Runtime.Default_Generic: Runtime is not ready";
    end if;
    return self.runtime'unchecked_access;
  end get_runtime;

  function finalize (self : in out Owner) return Clair.Status.Code
  is
    result : Clair.Status.Code := Clair.Status.OK;
    status : Clair.Status.Code;
  begin
    case Guiyom.Runtime.get_state (self.runtime) is
      when Guiyom.Runtime.Ready =>
        status := Guiyom.Runtime.shutdown (self.runtime);
        if status /= Clair.Status.OK then
          return status;
        end if;
      when Guiyom.Runtime.Closing | Guiyom.Runtime.Uninitialized =>
        null;
    end case;

    if Guiyom.Runtime.get_state (self.runtime) = Guiyom.Runtime.Closing then
      status := Guiyom.Runtime.finalize (self.runtime);
      if Guiyom.Runtime.get_state (self.runtime) /= Guiyom.Runtime.Uninitialized
      then
        return (if status = Clair.Status.OK
                then Clair.Status.CONTRACT_VIOLATION else status);
      elsif status /= Clair.Status.OK then
        result := status;
      end if;
    end if;

    if not rendering_profile_is_empty (self.profile_owner) then
      status := destroy_rendering_profile (self.profile_owner);
      if status /= Clair.Status.OK and then result = Clair.Status.OK then
        result := status;
      end if;
    end if;

    if get_provider (self.backend_owner) /= null then
      status := destroy_provider (self.backend_owner);
      if status /= Clair.Status.OK and then result = Clair.Status.OK then
        result := status;
      end if;
    end if;

    return result;
  end finalize;

end Guiyom.Runtime.Default_Generic;

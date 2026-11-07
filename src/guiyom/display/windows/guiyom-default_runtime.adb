-- ============================================================================
-- guiyom-default_runtime.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
with Guiyom.Display.Windows;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Runtime.Default_Generic;

package body Guiyom.Default_Runtime is

  package Backend is new Guiyom.Runtime.Default_Generic
    (Backend_Provider_Owner => Guiyom.Display.Windows.Provider_Owner,
     create_provider        => Guiyom.Display.Windows.create_provider,
     get_provider           => Guiyom.Display.Windows.get_provider,
     destroy_provider       => Guiyom.Display.Windows.destroy_provider,
     Rendering_Profile_Owner     => Guiyom.Rendering_Profile.Skia.Owner,
     create_rendering_profile    => Guiyom.Rendering_Profile.Skia.create_profile,
     get_rendering_profile       => Guiyom.Rendering_Profile.Skia.get_profile,
     destroy_rendering_profile   => Guiyom.Rendering_Profile.Skia.destroy_profile,
     rendering_profile_is_empty  => Guiyom.Rendering_Profile.Skia.is_empty);

  type Backend_Implementation is new Implementation with record
    owner : Backend.Owner;
  end record;

  procedure free_implementation is new Ada.Unchecked_Deallocation
    (object => Implementation'class,
     name   => Implementation_Access);

  function initialize
    (self          : in out Owner;
     config        : Guiyom.Runtime.Configuration :=
       Guiyom.Runtime.DEFAULT_CONFIGURATION) return Clair.Status.Code is
  begin
    if self.implementation /= null then
      return Clair.Status.INVALID_STATE;
    end if;

    begin
      self.implementation := new Backend_Implementation;
    exception
      when Storage_Error =>
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end;

    return Backend.initialize
      (Backend_Implementation(self.implementation.all).owner, config);
  end initialize;

  function get_runtime (self : in out Owner) return Runtime_Access is
  begin
    if self.implementation = null or else
       not (self.implementation.all in Backend_Implementation'class)
    then
      raise Program_Error with
        "Guiyom.Default_Runtime: Runtime owner is not initialized";
    end if;

    return Runtime_Access
      (Backend.get_runtime
         (Backend_Implementation(self.implementation.all).owner));
  end get_runtime;

  function finalize (self : in out Owner) return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    if self.implementation = null then
      return Clair.Status.OK;
    elsif not (self.implementation.all in Backend_Implementation'class) then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    status := Backend.finalize
      (Backend_Implementation(self.implementation.all).owner);

    if Backend.is_empty
         (Backend_Implementation(self.implementation.all).owner)
    then
      free_implementation (self.implementation);
    end if;

    return status;
  end finalize;

  function is_empty (self : Owner) return Boolean is
  begin
    return self.implementation = null;
  end is_empty;

end Guiyom.Default_Runtime;

-- ============================================================================
-- guiyom-default_runtime.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
with Guiyom.Display.Unix_Selection;
with Guiyom.Display.Wayland;
with Guiyom.Display.XCB;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Runtime.Default_Generic;

package body Guiyom.Default_Runtime is

  package XCB_Backend is new Guiyom.Runtime.Default_Generic
    (Backend_Provider_Owner => Guiyom.Display.XCB.Provider_Owner,
     create_provider        => Guiyom.Display.XCB.create_provider,
     get_provider           => Guiyom.Display.XCB.get_provider,
     destroy_provider       => Guiyom.Display.XCB.destroy_provider,
     Rendering_Profile_Owner     => Guiyom.Rendering_Profile.Skia.Owner,
     create_rendering_profile    => Guiyom.Rendering_Profile.Skia.create_profile,
     get_rendering_profile       => Guiyom.Rendering_Profile.Skia.get_profile,
     destroy_rendering_profile   => Guiyom.Rendering_Profile.Skia.destroy_profile,
     rendering_profile_is_empty  => Guiyom.Rendering_Profile.Skia.is_empty);

  package Wayland_Backend is new Guiyom.Runtime.Default_Generic
    (Backend_Provider_Owner => Guiyom.Display.Wayland.Provider_Owner,
     create_provider        => Guiyom.Display.Wayland.create_provider,
     get_provider           => Guiyom.Display.Wayland.get_provider,
     destroy_provider       => Guiyom.Display.Wayland.destroy_provider,
     Rendering_Profile_Owner     => Guiyom.Rendering_Profile.Skia.Owner,
     create_rendering_profile    => Guiyom.Rendering_Profile.Skia.create_profile,
     get_rendering_profile       => Guiyom.Rendering_Profile.Skia.get_profile,
     destroy_rendering_profile   => Guiyom.Rendering_Profile.Skia.destroy_profile,
     rendering_profile_is_empty  => Guiyom.Rendering_Profile.Skia.is_empty);

  subtype Backend_Kind is Guiyom.Display.Unix_Selection.Backend_Kind;
  use type Guiyom.Display.Unix_Selection.Backend_Kind;

  type Backend_Implementation is new Implementation with record
    kind          : Backend_Kind := Guiyom.Display.Unix_Selection.XCB_Backend;
    xcb_owner     : XCB_Backend.Owner;
    wayland_owner : Wayland_Backend.Owner;
  end record;

  procedure free_implementation is new Ada.Unchecked_Deallocation
    (object => Implementation'class,
     name   => Implementation_Access);

  function initialize
    (self          : in out Owner;
     config        : Guiyom.Runtime.Configuration :=
       Guiyom.Runtime.DEFAULT_CONFIGURATION) return Clair.Status.Code
  is
    impl : access Backend_Implementation;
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

    impl := Backend_Implementation(self.implementation.all)'access;
    impl.kind := Guiyom.Display.Unix_Selection.current;

    case impl.kind is
      when Guiyom.Display.Unix_Selection.Wayland_Backend =>
        return Wayland_Backend.initialize (impl.wayland_owner, config);
      when Guiyom.Display.Unix_Selection.XCB_Backend =>
        return XCB_Backend.initialize (impl.xcb_owner, config);
    end case;
  end initialize;

  function get_runtime (self : in out Owner) return Runtime_Access
  is
    impl : access Backend_Implementation;
  begin
    if self.implementation = null or else
       not (self.implementation.all in Backend_Implementation'class)
    then
      raise Program_Error with
        "Guiyom.Default_Runtime: Runtime owner is not initialized";
    end if;

    impl := Backend_Implementation(self.implementation.all)'access;
    case impl.kind is
      when Guiyom.Display.Unix_Selection.Wayland_Backend =>
        return Runtime_Access
          (Wayland_Backend.get_runtime (impl.wayland_owner));
      when Guiyom.Display.Unix_Selection.XCB_Backend =>
        return Runtime_Access
          (XCB_Backend.get_runtime (impl.xcb_owner));
    end case;
  end get_runtime;

  function finalize (self : in out Owner) return Clair.Status.Code
  is
    status : Clair.Status.Code;
    impl   : access Backend_Implementation;
    empty  : Boolean;
  begin
    if self.implementation = null then
      return Clair.Status.OK;
    elsif not (self.implementation.all in Backend_Implementation'class) then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    impl := Backend_Implementation(self.implementation.all)'access;
    case impl.kind is
      when Guiyom.Display.Unix_Selection.Wayland_Backend =>
        status := Wayland_Backend.finalize (impl.wayland_owner);
        empty  := Wayland_Backend.is_empty (impl.wayland_owner);
      when Guiyom.Display.Unix_Selection.XCB_Backend =>
        status := XCB_Backend.finalize (impl.xcb_owner);
        empty  := XCB_Backend.is_empty (impl.xcb_owner);
    end case;

    if empty then
      free_implementation (self.implementation);
    end if;

    return status;
  end finalize;

  function is_empty (self : Owner) return Boolean is
  begin
    return self.implementation = null;
  end is_empty;

end Guiyom.Default_Runtime;

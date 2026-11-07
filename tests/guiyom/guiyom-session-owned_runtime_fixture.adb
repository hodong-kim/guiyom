-- ============================================================================
-- guiyom-session-owned_runtime_fixture.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
with System;
with System.Address_To_Access_Conversions;

package body Guiyom.Session.Owned_Runtime_Fixture is

  use type Clair.Status.Code;
  use type System.Address;

  type Fixture_Ownership is limited record
    owner : Owner_Type;
  end record;

  package Fixture_Conversions is new System.Address_To_Access_Conversions
    (Fixture_Ownership);

  subtype Fixture_Access is Fixture_Conversions.Object_Pointer;

  use type Fixture_Access;

  procedure free_fixture is new Ada.Unchecked_Deallocation
    (object => Fixture_Ownership,
     name   => Fixture_Access);

  procedure destroy_fixture (fixture : in out Fixture_Access)
  is
    status : Clair.Status.Code;
  begin
    if fixture = null then
      return;
    end if;

    status := finalize_owner (fixture.owner);
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Session owned Runtime fixture finalization failed: status=" &
        Clair.Status.Code'image (status) &
        ", owner_empty=" & Boolean'image (owner_is_empty (fixture.owner));
    end if;

    free_fixture (fixture);
  end destroy_fixture;

  procedure initialize (self : in out Context)
  is
    fixture : Fixture_Access := null;
    status  : Clair.Status.Code;
  begin
    if self.is_initialized then
      if self.runtime_owner = null or else
         self.runtime_fixture_storage = System.NULL_ADDRESS
      then
        raise Program_Error with
          "Session was not initialized by an owned Runtime fixture";
      end if;

      Guiyom.Session.initialize (self, self.runtime_owner.all);
      return;
    end if;

    if self.runtime_owner /= null or else
       self.runtime_fixture_storage /= System.NULL_ADDRESS
    then
      raise Program_Error with
        "Uninitialized Session retains a Runtime owner";
    end if;

    fixture := new Fixture_Ownership;
    status  := initialize_owner (fixture.owner);
    if status /= Clair.Status.OK then
      declare
        ignored : constant Clair.Status.Code := finalize_owner (fixture.owner);
        pragma unreferenced (ignored);
      begin
        null;
      end;
      free_fixture (fixture);
      raise Program_Error with
        "Session owned Runtime fixture initialization failed";
    end if;

    begin
      Guiyom.Session.initialize
        (self, get_owned_runtime (fixture.owner).all);
      self.runtime_fixture_storage := Fixture_Conversions.To_Address (fixture);
    exception
      when others =>
        begin
          destroy_fixture (fixture);
        exception
          when others =>
            null;
        end;
        raise;
    end;

    if not self.is_initialized or else
       self.runtime_owner = null or else
       self.runtime_fixture_storage = System.NULL_ADDRESS
    then
      begin
        Guiyom.Session.finalize (self);
        destroy_fixture (fixture);
        self.runtime_fixture_storage := System.NULL_ADDRESS;
      exception
        when others =>
          null;
      end;

      raise Program_Error with
        "Session owned Runtime fixture did not publish Runtime ownership";
    end if;
  end initialize;

  procedure finalize (self : in out Context)
  is
    fixture : Fixture_Access;
    storage : constant System.Address := self.runtime_fixture_storage;
  begin
    if self.runtime_owner = null then
      if storage /= System.NULL_ADDRESS then
        fixture := Fixture_Conversions.To_Pointer (storage);
        destroy_fixture (fixture);
        self.runtime_fixture_storage := System.NULL_ADDRESS;
        return;
      end if;

      Guiyom.Session.finalize (self);
      return;
    end if;

    if storage = System.NULL_ADDRESS then
      raise Program_Error with
        "Session owned Runtime fixture Runtime owner lacks storage";
    end if;

    fixture := Fixture_Conversions.To_Pointer (storage);
    Guiyom.Session.finalize (self);

    destroy_fixture (fixture);
    self.runtime_fixture_storage := System.NULL_ADDRESS;
  end finalize;

end Guiyom.Session.Owned_Runtime_Fixture;

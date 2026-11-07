-- ============================================================================
-- tests-default_runtime_ownership.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display_Provider;
with Guiyom.Fonts.Skia.Tester;
with Guiyom.Provider_Identity;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Runtime.Default_Generic;

package body Tests.Default_Runtime_Ownership is

  use type Clair.Status.Code;

  TEST_PROVIDER_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (16#4452_4F4C_4C42_4143#, 1);

  type Rejecting_Display is new Guiyom.Display_Provider.Provider with null record;

  overriding function get_identity (self : Rejecting_Display)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function get_capabilities (self : Rejecting_Display)
  return Guiyom.Display_Provider.Capabilities;

  overriding function get_target_resource_family (self : Rejecting_Display)
  return Guiyom.Provider_Identity.Resource_Family_Id;

  overriding function acquire (self : in out Rejecting_Display)
  return Clair.Status.Code;

  overriding function release (self : in out Rejecting_Display)
  return Clair.Status.Code;

  overriding function get_identity (self : Rejecting_Display)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return TEST_PROVIDER_ID;
  end get_identity;

  overriding function get_capabilities (self : Rejecting_Display)
  return Guiyom.Display_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return (supports_windowed_targets => True,
            supports_headless_targets => True,
            supports_remote_targets   => False);
  end get_capabilities;

  overriding function get_target_resource_family (self : Rejecting_Display)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.NULL_RESOURCE_FAMILY_ID;
  end get_target_resource_family;

  overriding function acquire (self : in out Rejecting_Display)
  return Clair.Status.Code
  is
    pragma unreferenced (self);
  begin
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Rejecting_Display)
  return Clair.Status.Code
  is
    pragma unreferenced (self);
  begin
    return Clair.Status.OK;
  end release;

  type Rejecting_Display_Access is access all Rejecting_Display;

  procedure free_display is new Ada.Unchecked_Deallocation
    (object => Rejecting_Display,
     name   => Rejecting_Display_Access);

  type Backend_Owner is limited record
    provider : Rejecting_Display_Access := null;
  end record;

  function create_backend (owner : in out Backend_Owner)
  return Clair.Status.Code is
  begin
    if owner.provider /= null then
      return Clair.Status.INVALID_STATE;
    end if;

    begin
      owner.provider := new Rejecting_Display;
    exception
      when Storage_Error =>
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end;
    return Clair.Status.OK;
  end create_backend;

  function get_backend (owner : Backend_Owner)
  return Guiyom.Display_Provider.Provider_Access is
  begin
    return Guiyom.Display_Provider.Provider_Access(owner.provider);
  end get_backend;

  function destroy_backend (owner : in out Backend_Owner)
  return Clair.Status.Code is
  begin
    if owner.provider = null then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    free_display (owner.provider);
    return Clair.Status.OK;
  end destroy_backend;

  type Failing_Profile_Owner is limited null record;

  function fail_profile_create (owner : in out Failing_Profile_Owner)
  return Clair.Status.Code
  is
    pragma unreferenced (owner);
  begin
    return Clair.Status.INVALID_ARGUMENT;
  end fail_profile_create;

  function get_failed_profile (owner : Failing_Profile_Owner)
  return Guiyom.Rendering_Profile.Profile_Access
  is
    pragma unreferenced (owner);
  begin
    return null;
  end get_failed_profile;

  function destroy_failed_profile (owner : in out Failing_Profile_Owner)
  return Clair.Status.Code
  is
    pragma unreferenced (owner);
  begin
    return Clair.Status.CONTRACT_VIOLATION;
  end destroy_failed_profile;

  function failed_profile_is_empty (owner : Failing_Profile_Owner)
  return Boolean
  is
    pragma unreferenced (owner);
  begin
    return True;
  end failed_profile_is_empty;

  package Profile_Create_Failure is new Guiyom.Runtime.Default_Generic
    (Backend_Provider_Owner       => Backend_Owner,
     create_provider              => create_backend,
     get_provider                 => get_backend,
     destroy_provider             => destroy_backend,
     Rendering_Profile_Owner      => Failing_Profile_Owner,
     create_rendering_profile     => fail_profile_create,
     get_rendering_profile        => get_failed_profile,
     destroy_rendering_profile    => destroy_failed_profile,
     rendering_profile_is_empty   => failed_profile_is_empty);

  package Compatibility_Failure is new Guiyom.Runtime.Default_Generic
    (Backend_Provider_Owner       => Backend_Owner,
     create_provider              => create_backend,
     get_provider                 => get_backend,
     destroy_provider             => destroy_backend,
     Rendering_Profile_Owner      => Guiyom.Rendering_Profile.Skia.Owner,
     create_rendering_profile     => Guiyom.Rendering_Profile.Skia.create_profile,
     get_rendering_profile        => Guiyom.Rendering_Profile.Skia.get_profile,
     destroy_rendering_profile    => Guiyom.Rendering_Profile.Skia.destroy_profile,
     rendering_profile_is_empty   => Guiyom.Rendering_Profile.Skia.is_empty);

  procedure assert_status
    (reporter : in out Clair.Test.Reporter.Context;
     actual   : Clair.Status.Code;
     expected : Clair.Status.Code;
     message  : String) is
  begin
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(actual), Integer(expected), message);
  end assert_status;

  procedure test_profile_creation_failure_rolls_back_backend
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner  : Profile_Create_Failure.Owner;
    status : Clair.Status.Code;
  begin
    for cycle in 1 .. 3 loop
      pragma unreferenced (cycle);
      status := Profile_Create_Failure.initialize (owner);
      assert_status
        (reporter, status, Clair.Status.INVALID_ARGUMENT,
         "Profile creation failure must remain the primary status.");
      Clair.Test.Assertions.assert_true
        (reporter,
         Profile_Create_Failure.is_empty (owner),
         "Failed Profile creation must roll back the created backend Owner.");
    end loop;

    assert_status
      (reporter, Profile_Create_Failure.finalize (owner), Clair.Status.OK,
       "An Owner emptied by initialization rollback must finalize as a no-op.");
  end test_profile_creation_failure_rolls_back_backend;

  procedure test_runtime_rejection_rolls_back_profile_and_backend
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner  : Compatibility_Failure.Owner;
    status : Clair.Status.Code;
  begin
    for cycle in 1 .. 3 loop
      pragma unreferenced (cycle);
      status := Compatibility_Failure.initialize (owner);
      assert_status
        (reporter, status, Clair.Status.INVALID_ARGUMENT,
         "Runtime compatibility rejection must remain the primary status.");
      Clair.Test.Assertions.assert_true
        (reporter,
         Compatibility_Failure.is_empty (owner) and then
         Guiyom.Fonts.Skia.Tester.get_manager_share_count = 0,
         "Runtime rejection must roll back Profile and backend ownership " &
         "without activating the process FontCollection.");
    end loop;

    assert_status
      (reporter, Compatibility_Failure.finalize (owner), Clair.Status.OK,
       "A fully rolled-back compatibility Owner must finalize as a no-op.");
  end test_runtime_rejection_rolls_back_profile_and_backend;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Default Runtime rolls back backend after Profile creation failure",
       test_profile_creation_failure_rolls_back_backend'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Default Runtime rolls back Profile and backend after Runtime rejection",
       test_runtime_rejection_rolls_back_profile_and_backend'access);
  end run;

end Tests.Default_Runtime_Ownership;

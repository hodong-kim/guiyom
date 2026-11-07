-- ============================================================================
-- tests-display_xcb_provider.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display;
with Guiyom.Display.XCB;
with Guiyom.Display.XCB.Tester;
with Guiyom.Display_Factory;
with Guiyom.Display_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Identity.Host_Raster;
with Guiyom.Provider_Identity.XCB;

package body Tests.Display_XCB_Provider is

  use type Clair.Status.Code;
  use type Guiyom.Display_Provider.Provider_Access;
  use type Guiyom.Display_Factory.Factory_Access;
  use type Guiyom.Display_Factory.Instance_Access;
  use type Guiyom.Provider_Identity.Provider_Id;
  use type Guiyom.Provider_Identity.Resource_Family_Id;

  test_owner : Guiyom.Display.XCB.Provider_Owner;

  function test_provider return Guiyom.Display_Provider.Provider_Access is
  begin
    return Guiyom.Display.XCB.get_provider (test_owner);
  end test_provider;

  procedure assert_status
    (reporter : in out Clair.Test.Reporter.Context;
     actual   : Clair.Status.Code;
     expected : Clair.Status.Code;
     message  : String) is
  begin
    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       Integer(actual),
       Integer(expected),
       message);
  end assert_status;

  function release_instance_for_test
    (factory  : Guiyom.Display_Factory.Factory_Access;
     instance : in out Guiyom.Display_Factory.Instance_Access)
  return Clair.Status.Code
  is
    diagnostics : Guiyom.Display.Release_Diagnostic_Snapshot;
    preparation : Guiyom.Display_Factory.Release_Preparation_Outcome;
    storage     : Guiyom.Display_Factory.Storage_Release_Outcome;
    status      : Clair.Status.Code;
  begin
    status := Guiyom.Display_Factory.prepare_instance_release
      (factory.all, instance, diagnostics, preparation);
    if status /= Clair.Status.OK then
      return status;
    end if;

    case preparation is
      when Guiyom.Display_Factory.Release_Prepared =>
        null;
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end case;

    status := Guiyom.Display_Factory.release_instance_storage
      (factory.all, instance, storage);
    if status /= Clair.Status.OK then
      return status;
    end if;

    case storage is
      when Guiyom.Display_Factory.Storage_Consumed =>
        return Clair.Status.OK;
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end case;
  end release_instance_for_test;

  procedure release_all
  is
    provider : constant Guiyom.Display_Provider.Provider_Access :=
      test_provider;
    retval : Clair.Status.Code;
  begin
    if provider = null then
      return;
    end if;

    for index in 1 ..
      Guiyom.Display.XCB.Tester.provider_reference_count (test_owner)
    loop
      pragma unreferenced (index);
      retval := Guiyom.Display_Provider.release (provider.all);
      exit when retval /= Clair.Status.OK;
    end loop;
  end release_all;

  procedure prepare_test
  is
    status : Clair.Status.Code;
  begin
    if test_provider = null then
      status := Guiyom.Display.XCB.create_provider (test_owner);
      if status /= Clair.Status.OK then
        raise Program_Error with "XCB Provider Owner creation failed";
      end if;
    end if;

    release_all;
    Guiyom.Display.XCB.Tester.reset_provider_diagnostics (test_owner);
  end prepare_test;

  procedure finish_tests
  is
    status : Clair.Status.Code;
  begin
    release_all;
    if test_provider /= null then
      status := Guiyom.Display.XCB.destroy_provider (test_owner);
      if status /= Clair.Status.OK then
        raise Program_Error with "XCB Provider Owner destruction failed";
      end if;
    end if;
  end finish_tests;

  procedure test_identity_and_capabilities
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner_b      : Guiyom.Display.XCB.Provider_Owner;
    provider_a   : Guiyom.Display_Provider.Provider_Access;
    provider_b   : Guiyom.Display_Provider.Provider_Access;
    capabilities : Guiyom.Display_Provider.Capabilities;
    status       : Clair.Status.Code;
  begin
    prepare_test;
    status := Guiyom.Display.XCB.create_provider (owner_b);
    assert_status
      (reporter, status, Clair.Status.OK,
       "A second independent XCB Provider Owner must be creatable.");
    assert_status
      (reporter,
       Guiyom.Display.XCB.create_provider (owner_b),
       Clair.Status.INVALID_STATE,
       "An initialized XCB Provider Owner must reject duplicate creation.");
    provider_a   := test_provider;
    provider_b   := Guiyom.Display.XCB.get_provider (owner_b);
    capabilities := Guiyom.Display_Provider.get_capabilities (provider_a.all);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       provider_a /= provider_b,
       True,
       "Distinct XCB Provider Owners must own distinct Provider objects.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display_Provider.get_identity (provider_a.all) =
         Guiyom.Provider_Identity.XCB.DISPLAY_PROVIDER_ID and then
       Guiyom.Display_Provider.get_target_resource_family
         (provider_a.all) =
           Guiyom.Provider_Identity.Host_Raster.TARGET_FAMILY_ID,
       True,
       "The XCB display provider must publish stable identities.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       capabilities.supports_windowed_targets and then
       not capabilities.supports_headless_targets and then
       not capabilities.supports_remote_targets,
       True,
       "XCB capabilities must describe a windowed local display.");

    assert_status
      (reporter,
       Guiyom.Display.XCB.destroy_provider (owner_b),
       Clair.Status.OK,
       "An idle independent XCB Provider Owner must be destroyable.");
    assert_status
      (reporter,
       Guiyom.Display.XCB.destroy_provider (owner_b),
       Clair.Status.CONTRACT_VIOLATION,
       "An XCB Provider Owner must reject duplicate destruction.");
  exception
    when others =>
      if Guiyom.Display.XCB.get_provider (owner_b) /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Display.XCB.destroy_provider (owner_b);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      raise;
  end test_identity_and_capabilities;

  procedure test_reference_counted_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : Guiyom.Display_Provider.Provider_Access;
  begin
    prepare_test;
    provider := test_provider;

    assert_status
      (reporter,
       Guiyom.Display_Provider.acquire (provider.all),
       Clair.Status.OK,
       "The first XCB display provider acquire must succeed.");
    assert_status
      (reporter,
       Guiyom.Display_Provider.acquire (provider.all),
       Clair.Status.OK,
       "A shared XCB display provider acquire must succeed.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.XCB.Tester.provider_reference_count
         (test_owner) = 2 and then
       Guiyom.Display.XCB.Tester.provider_initialization_count
         (test_owner) = 1 and then
       Guiyom.Display.XCB.Tester.provider_finalization_count
         (test_owner) = 0,
       True,
       "Only the first acquire may initialize the XCB provider generation.");

    assert_status
      (reporter,
       Guiyom.Display.XCB.destroy_provider (test_owner),
       Clair.Status.INVALID_STATE,
       "An XCB Provider Owner must reject destroy while " &
       "references are active.");

    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider.all),
       Clair.Status.OK,
       "The first shared XCB display provider release must succeed.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.XCB.Tester.provider_reference_count
         (test_owner) = 1 and then
       Guiyom.Display.XCB.Tester.provider_finalization_count
         (test_owner) = 0,
       True,
       "A remaining reference must keep the XCB provider active.");

    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider.all),
       Clair.Status.OK,
       "The last XCB display provider release must succeed.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.XCB.Tester.provider_reference_count
         (test_owner) = 0 and then
       Guiyom.Display.XCB.Tester.provider_initialization_count
         (test_owner) = 1 and then
       Guiyom.Display.XCB.Tester.provider_finalization_count
         (test_owner) = 1 and then
       not Guiyom.Display.XCB.Tester.provider_has_fault (test_owner),
       True,
       "Only the last release may finalize the XCB provider generation.");

    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider.all),
       Clair.Status.CONTRACT_VIOLATION,
       "XCB display providers must reject release without ownership.");
  exception
    when others =>
      release_all;
      raise;
  end test_reference_counted_lifecycle;

  procedure test_instance_factory_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : Guiyom.Display_Provider.Provider_Access;
    factory  : Guiyom.Display_Factory.Factory_Access;

    instance : Guiyom.Display_Factory.Instance_Access := null;
    retval   : Clair.Status.Code;
    owner_b  : Guiyom.Display.XCB.Provider_Owner;
    provider_b : Guiyom.Display_Provider.Provider_Access;
    factory_b  : Guiyom.Display_Factory.Factory_Access;
    provider_b_acquired : Boolean := False;
  begin
    prepare_test;
    provider := test_provider;
    factory  := Guiyom.Display_Factory.from_provider (provider);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       factory /= null,
       True,
       "The XCB display provider must implement the instance factory.");

    if factory = null then
      return;
    end if;

    assert_status
      (reporter,
       Guiyom.Display_Factory.create_instance
         (factory.all, instance),
       Clair.Status.INVALID_STATE,
       "Instance creation must require an acquired display provider.");

    assert_status
      (reporter,
       Guiyom.Display_Provider.acquire (provider.all),
       Clair.Status.OK,
       "The XCB provider must acquire before creating an instance.");

    retval := Guiyom.Display_Factory.create_instance
      (factory.all, instance);
    assert_status
      (reporter,
       retval,
       Clair.Status.OK,
       "An acquired XCB provider must create an XCB display instance.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display.XCB.Tester.provider_live_instance_count (test_owner),
       1,
       "Successful XCB instance creation must publish one live instance.");

    assert_status
      (reporter,
       Guiyom.Display.XCB.create_provider (owner_b),
       Clair.Status.OK,
       "The ownership test must create a second XCB Provider.");
    provider_b := Guiyom.Display.XCB.get_provider (owner_b);
    factory_b  := Guiyom.Display_Factory.from_provider (provider_b);
    assert_status
      (reporter,
       Guiyom.Display_Provider.acquire (provider_b.all),
       Clair.Status.OK,
       "The second XCB Provider must acquire for ownership validation.");
    provider_b_acquired := True;
    assert_status
      (reporter,
       release_instance_for_test (factory_b, instance),
       Clair.Status.INVALID_ARGUMENT,
       "An XCB Provider must reject an instance created by another owner.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       instance /= null,
       True,
       "Foreign-provider rejection must preserve instance ownership.");
    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider_b.all),
       Clair.Status.OK,
       "The second XCB Provider reference must release.");
    provider_b_acquired := False;
    assert_status
      (reporter,
       Guiyom.Display.XCB.destroy_provider (owner_b),
       Clair.Status.OK,
       "The idle second XCB Provider must be destroyable.");

    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider.all),
       Clair.Status.INVALID_STATE,
       "The last XCB Provider reference must not release a live instance.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       instance /= null and then
       instance.all in Guiyom.Display.XCB.Context'class,
       True,
       "The XCB factory must return an XCB display instance.");

    assert_status
      (reporter,
       release_instance_for_test (factory, instance),
       Clair.Status.OK,
       "The XCB factory must destroy its display instance.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display.XCB.Tester.provider_live_instance_count (test_owner),
       0,
       "XCB instance destruction must retire the live-instance count.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       instance = null,
       True,
       "Successful instance destruction must clear the owner access.");

    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider.all),
       Clair.Status.OK,
       "The XCB provider must release after instance destruction.");
  exception
    when others =>
      if instance /= null then
        declare
          ignored : constant Clair.Status.Code :=
            release_instance_for_test (factory, instance);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;

      if provider_b_acquired and then provider_b /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Display_Provider.release (provider_b.all);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      if Guiyom.Display.XCB.get_provider (owner_b) /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Display.XCB.destroy_provider (owner_b);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;

      release_all;
      raise;
  end test_instance_factory_contract;

  procedure test_repeated_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : Guiyom.Display_Provider.Provider_Access;
  begin
    prepare_test;
    provider := test_provider;

    for cycle in Natural range 1 .. 3 loop
      assert_status
        (reporter,
         Guiyom.Display_Provider.acquire (provider.all),
         Clair.Status.OK,
         "Repeated XCB display provider acquire must succeed.");
      assert_status
        (reporter,
         Guiyom.Display_Provider.release (provider.all),
         Clair.Status.OK,
         "Repeated XCB display provider release must succeed.");

      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         Guiyom.Display.XCB.Tester.provider_initialization_count (test_owner),
         cycle,
         "Each zero-to-one transition must initialize exactly once.");
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         Guiyom.Display.XCB.Tester.provider_finalization_count (test_owner),
         cycle,
         "Each one-to-zero transition must finalize exactly once.");
    end loop;
  exception
    when others =>
      release_all;
      raise;
  end test_repeated_lifecycle;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB display provider publishes concrete capability metadata",
       test_identity_and_capabilities'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB display provider owns a process-global reference count",
       test_reference_counted_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB display provider owns display instance construction",
       test_instance_factory_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "XCB display provider supports repeated lifecycle generations",
       test_repeated_lifecycle'access);
    finish_tests;
  exception
    when others =>
      begin
        finish_tests;
      exception
        when others =>
          null;
      end;
      raise;
  end run;

end Tests.Display_XCB_Provider;

-- ============================================================================
-- tests-display_wayland_provider.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display;
with Guiyom.Display.Wayland;
with Guiyom.Display_Factory;
with Guiyom.Display_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Identity.Host_Raster;
with Guiyom.Provider_Identity.Wayland;

package body Tests.Display_Wayland_Provider is

  use type Clair.Status.Code;
  use type Guiyom.Display_Factory.Factory_Access;
  use type Guiyom.Display_Factory.Instance_Access;
  use type Guiyom.Display_Provider.Provider_Access;
  use type Guiyom.Provider_Identity.Provider_Id;
  use type Guiyom.Provider_Identity.Resource_Family_Id;

  procedure assert_status
    (reporter : in out Clair.Test.Reporter.Context;
     actual   : Clair.Status.Code;
     expected : Clair.Status.Code;
     message  : String) is
  begin
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(actual), Integer(expected), message);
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

  procedure test_identity_and_owner_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner        : Guiyom.Display.Wayland.Provider_Owner;
    provider     : Guiyom.Display_Provider.Provider_Access;
    capabilities : Guiyom.Display_Provider.Capabilities;
  begin
    assert_status
      (reporter,
       Guiyom.Display.Wayland.create_provider (owner),
       Clair.Status.OK,
       "A Wayland Provider Owner must create one Provider object.");
    assert_status
      (reporter,
       Guiyom.Display.Wayland.create_provider (owner),
       Clair.Status.INVALID_STATE,
       "A Wayland Provider Owner must reject duplicate creation.");

    provider := Guiyom.Display.Wayland.get_provider (owner);
    capabilities := Guiyom.Display_Provider.get_capabilities (provider.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display_Provider.get_identity (provider.all) =
         Guiyom.Provider_Identity.Wayland.DISPLAY_PROVIDER_ID and then
       Guiyom.Display_Provider.get_target_resource_family (provider.all) =
         Guiyom.Provider_Identity.Host_Raster.TARGET_FAMILY_ID and then
       capabilities.supports_windowed_targets and then
       not capabilities.supports_headless_targets and then
       not capabilities.supports_remote_targets,
       "Wayland must publish stable local-windowed Provider identities.");

    assert_status
      (reporter,
       Guiyom.Display_Provider.acquire (provider.all),
       Clair.Status.OK,
       "Wayland Provider acquire must succeed without opening session state.");
    assert_status
      (reporter,
       Guiyom.Display.Wayland.destroy_provider (owner),
       Clair.Status.INVALID_STATE,
       "A referenced Wayland Provider must reject Owner destruction.");
    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider.all),
       Clair.Status.OK,
       "Wayland Provider release must succeed.");
    assert_status
      (reporter,
       Guiyom.Display.Wayland.destroy_provider (owner),
       Clair.Status.OK,
       "An idle Wayland Provider Owner must destroy its Provider.");
    assert_status
      (reporter,
       Guiyom.Display.Wayland.destroy_provider (owner),
       Clair.Status.CONTRACT_VIOLATION,
       "Wayland Provider destruction must reject duplicate destruction.");
  exception
    when others =>
      provider := Guiyom.Display.Wayland.get_provider (owner);
      if provider /= null then
        declare
          ignored_release : constant Clair.Status.Code :=
            Guiyom.Display_Provider.release (provider.all);
          ignored_destroy : constant Clair.Status.Code :=
            Guiyom.Display.Wayland.destroy_provider (owner);
          pragma unreferenced (ignored_release, ignored_destroy);
        begin
          null;
        end;
      end if;
      raise;
  end test_identity_and_owner_lifecycle;

  procedure test_instance_factory_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner_a : Guiyom.Display.Wayland.Provider_Owner;
    owner_b : Guiyom.Display.Wayland.Provider_Owner;
    provider_a : Guiyom.Display_Provider.Provider_Access;
    provider_b : Guiyom.Display_Provider.Provider_Access;
    factory_a  : Guiyom.Display_Factory.Factory_Access;
    factory_b  : Guiyom.Display_Factory.Factory_Access;
    instance   : Guiyom.Display_Factory.Instance_Access := null;
    acquired_a : Boolean := False;
    acquired_b : Boolean := False;
  begin
    assert_status
      (reporter, Guiyom.Display.Wayland.create_provider (owner_a),
       Clair.Status.OK, "The first Wayland Provider must be creatable.");
    assert_status
      (reporter, Guiyom.Display.Wayland.create_provider (owner_b),
       Clair.Status.OK, "The second Wayland Provider must be creatable.");

    provider_a := Guiyom.Display.Wayland.get_provider (owner_a);
    provider_b := Guiyom.Display.Wayland.get_provider (owner_b);
    factory_a := Guiyom.Display_Factory.from_provider (provider_a);
    factory_b := Guiyom.Display_Factory.from_provider (provider_b);
    Clair.Test.Assertions.assert_true
      (reporter, factory_a /= null and then factory_b /= null,
       "Wayland Providers must implement Display_Factory.");

    assert_status
      (reporter, Guiyom.Display_Provider.acquire (provider_a.all),
       Clair.Status.OK, "The first Wayland Provider must acquire.");
    acquired_a := True;
    assert_status
      (reporter, Guiyom.Display_Provider.acquire (provider_b.all),
       Clair.Status.OK, "The second Wayland Provider must acquire.");
    acquired_b := True;

    assert_status
      (reporter,
       Guiyom.Display_Factory.create_instance
         (factory_a.all, instance),
       Clair.Status.OK,
       "An acquired Wayland Provider must create an owned Display instance.");
    Clair.Test.Assertions.assert_true
      (reporter,
       instance /= null and then
       instance.all in Guiyom.Display.Wayland.Context'class,
       "Wayland factory output must be a Wayland Context.");

    assert_status
      (reporter,
       release_instance_for_test (factory_b, instance),
       Clair.Status.INVALID_ARGUMENT,
       "A foreign Wayland Provider must reject another owner's instance.");
    Clair.Test.Assertions.assert_true
      (reporter, instance /= null,
       "Foreign-provider rejection must preserve instance ownership.");

    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider_a.all),
       Clair.Status.INVALID_STATE,
       "The last Wayland Provider reference must not release a live instance.");
    assert_status
      (reporter,
       release_instance_for_test (factory_a, instance),
       Clair.Status.OK,
       "The creating Wayland Provider must destroy its idle instance.");
    Clair.Test.Assertions.assert_true
      (reporter, instance = null,
       "Successful Wayland instance destruction must consume storage.");

    assert_status
      (reporter, Guiyom.Display_Provider.release (provider_a.all),
       Clair.Status.OK,
       "The first Wayland Provider must release after instance teardown.");
    acquired_a := False;
    assert_status
      (reporter, Guiyom.Display_Provider.release (provider_b.all),
       Clair.Status.OK, "The second Wayland Provider must release.");
    acquired_b := False;
    assert_status
      (reporter, Guiyom.Display.Wayland.destroy_provider (owner_a),
       Clair.Status.OK,
       "The first Wayland Provider Owner must destroy cleanly.");
    assert_status
      (reporter, Guiyom.Display.Wayland.destroy_provider (owner_b),
       Clair.Status.OK,
       "The second Wayland Provider Owner must destroy cleanly.");
  exception
    when others =>
      if instance /= null and then factory_a /= null then
        declare
          ignored : constant Clair.Status.Code :=
            release_instance_for_test (factory_a, instance);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      if acquired_a and then provider_a /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Display_Provider.release (provider_a.all);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      if acquired_b and then provider_b /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Display_Provider.release (provider_b.all);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      if Guiyom.Display.Wayland.get_provider (owner_a) /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Display.Wayland.destroy_provider (owner_a);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      if Guiyom.Display.Wayland.get_provider (owner_b) /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Display.Wayland.destroy_provider (owner_b);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      raise;
  end test_instance_factory_ownership;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland Provider identity and Owner lifecycle",
       test_identity_and_owner_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wayland Provider instance factory ownership",
       test_instance_factory_ownership'access);
  end run;

end Tests.Display_Wayland_Provider;

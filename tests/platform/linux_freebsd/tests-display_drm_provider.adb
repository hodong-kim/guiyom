-- ============================================================================
-- tests-display_drm_provider.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Guiyom.Display_Channels;
with Guiyom.Display.Channel_Binding;
with Guiyom.Display_Commands;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Diagnostics;
with Guiyom.Display;
with Guiyom.Display_Commands.Channel;
with Guiyom.Display.DRM;
with Guiyom.Display.DRM.Tester;
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Display_Factory;
with Guiyom.Display_Provider;
with Guiyom.Events;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Runtime;
with Guiyom.Session;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.Tester;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Identity.DRM;
with Guiyom.Provider_Identity.Host_Raster;
with Guiyom.Raster_Allocation;
with Interfaces.C;

package body Tests.Display_DRM_Provider is

  use type Clair.Status.Code;
  use type Guiyom.Display_Factory.Factory_Access;
  use type Guiyom.Display_Factory.Instance_Access;
  use type Guiyom.Display_Provider.Provider_Access;
  use type Guiyom.Provider_Identity.Provider_Id;
  use type Guiyom.Provider_Identity.Resource_Family_Id;
  use type Guiyom.Runtime.State;
  use type Guiyom.Display.DRM.Tester.Startup_Stage;
  use type Interfaces.C.int;
  use type Interfaces.Unsigned_32;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Diagnostics.Counter;
  use type Guiyom.Events.Input_Model_Id;
  use type Guiyom.Events.Input_Model_Value;
  use type Guiyom.Events.Modifier_State_Position;
  use type Guiyom.Events.Observation_Coverage;
  use type Guiyom.Events.Standard_Key;
  use type Guiyom.Events.Standard_Modifier_Mask;

  test_owner : Guiyom.Display.DRM.Provider_Owner;

  -- Recovery_Tick is FIFO ordered behind already-published Session events.
  -- One visual fallback may run between queued events under saturation.
  SESSION_QUEUE_DRAIN_LIMIT : constant Positive :=
    Guiyom.MAX_EVENTS_PER_CYCLE * 8;

  function session_diagnostics (session : Guiyom.Session.Context)
  return Guiyom.Diagnostics.Snapshot is
  begin
    return Guiyom.Session.get_diagnostics_snapshot (session);
  end session_diagnostics;

  function test_provider return Guiyom.Display_Provider.Provider_Access
  is
    provider : constant Guiyom.Display_Provider.Provider_Access :=
      Guiyom.Display.DRM.get_provider (test_owner);
    status : Clair.Status.Code;
  begin
    if provider /= null then
      return provider;
    end if;

    status := Guiyom.Display.DRM.create_provider (test_owner);
    if status /= Clair.Status.OK then
      raise Program_Error with "DRM Provider Owner creation failed";
    end if;

    return Guiyom.Display.DRM.get_provider (test_owner);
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

  procedure require_ok
    (status  : Clair.Status.Code;
     message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message;
    end if;
  end require_ok;

  procedure release_all
  is
    provider : constant Guiyom.Display_Provider.Provider_Access :=
      Guiyom.Display.DRM.get_provider (test_owner);
    status : Clair.Status.Code;
  begin
    if provider = null then
      return;
    end if;

    while Guiyom.Display.DRM.Tester.provider_reference_count
      (test_owner) > 0
    loop
      status := Guiyom.Display_Provider.release (provider.all);
      exit when status /= Clair.Status.OK;
    end loop;
  end release_all;

  procedure prepare_test is
  begin
    if test_provider = null then
      raise Program_Error with "DRM Provider Owner publication failed";
    end if;

    release_all;
    Guiyom.Display.DRM.Tester.reset_provider_diagnostics (test_owner);
  end prepare_test;

  procedure finish_tests
  is
    status : Clair.Status.Code;
  begin
    release_all;
    if Guiyom.Display.DRM.get_provider (test_owner) /= null then
      status := Guiyom.Display.DRM.destroy_provider (test_owner);
      if status /= Clair.Status.OK then
        raise Program_Error with "DRM Provider Owner destruction failed";
      end if;
    end if;
  end finish_tests;

  procedure configure_clean_session_display
    (display : in out Guiyom.Display.Context'class) is
  begin
    Guiyom.Display.DRM.Tester.configure_native_test
      (Guiyom.Display.DRM.Context(display));
  end configure_clean_session_display;

  procedure configure_restore_failure_session_display
    (display : in out Guiyom.Display.Context'class)
  is
    use Guiyom.Display.DRM.Tester;
  begin
    configure_native_test
      (Guiyom.Display.DRM.Context(display),
       cleanup_failure_mask => cleanup_mask (Restore_CRTC));
  end configure_restore_failure_session_display;

  procedure configure_poll_failure_session_display
    (display : in out Guiyom.Display.Context'class) is
  begin
    Guiyom.Display.DRM.Tester.configure_native_test
      (Guiyom.Display.DRM.Context(display), poll_failure_code => -5);
  end configure_poll_failure_session_display;

  procedure configure_poll_and_restore_failure_session_display
    (display : in out Guiyom.Display.Context'class)
  is
    use Guiyom.Display.DRM.Tester;
  begin
    configure_native_test
      (Guiyom.Display.DRM.Context(display),
       cleanup_failure_mask => cleanup_mask (Restore_CRTC),
       poll_failure_code    => -5);
  end configure_poll_and_restore_failure_session_display;

  procedure configure_final_teardown_session_display
    (display : in out Guiyom.Display.Context'class)
  is
    use Guiyom.Display.DRM.Tester;
    drm_display : Guiyom.Display.DRM.Context renames
      Guiyom.Display.DRM.Context(display);
  begin
    configure_native_test
      (drm_display,
       cleanup_failure_mask => cleanup_mask (Restore_CRTC),
       force_flip_pending   => True);
  end configure_final_teardown_session_display;

  procedure dispatch_session_once
    (session : aliased in out Guiyom.Session.Context) is
  begin
    Guiyom.Session.dispatch_event
      (Guiyom.Session.get_event_queue_fd (session),
       1,
       Guiyom.Session.Widget_Bridge.to_address (session'unchecked_access));
  end dispatch_session_once;

  procedure dispatch_recovery_tick
    (session : aliased in out Guiyom.Session.Context)
  is
    event : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Recovery_Tick, others => <>);
    attempt_baseline : constant Natural :=
      Guiyom.Session.Tester.display_recovery_attempt_count (session);
    success : Boolean := False;
  begin
    Guiyom.Session.Widget_Bridge.enqueue_event (session, event, success);
    if not success then
      raise Program_Error with "DRM Recovery_Tick enqueue failed";
    end if;

    for pass in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
      dispatch_session_once (session);
      exit when Guiyom.Session.Tester.display_recovery_attempt_count
        (session) > attempt_baseline;
    end loop;

    if Guiyom.Session.Tester.display_recovery_attempt_count (session) <=
       attempt_baseline
    then
      raise Program_Error with
        "Recovery_Tick did not reach a bounded recovery attempt";
    end if;
  end dispatch_recovery_tick;

  function session_has_display (session : Guiyom.Session.Context)
  return Boolean is
  begin
    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      return display /= null;
    end;
  exception
    when Program_Error =>
      return False;
  end session_has_display;

  procedure cleanup_runtime_session
    (session         : in out Guiyom.Session.Context;
     runtime         : aliased in out Guiyom.Runtime.Context;
     profile_fixture : in out Guiyom.Rendering_Profile.Skia.Test_Fixture.Context)
  is
    ignored : Clair.Status.Code;
    pragma unreferenced (ignored);
  begin
    begin
      Guiyom.Session.finalize (session);
    exception
      when others =>
        null;
    end;

    if Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Ready then
      ignored := Guiyom.Runtime.shutdown (runtime);
    end if;

    if Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Closing and then
       Guiyom.Runtime.get_active_session_count (runtime) = 0
    then
      ignored := Guiyom.Runtime.finalize (runtime);
    end if;

    ignored := Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
      (profile_fixture);
    release_all;
  exception
    when others =>
      release_all;
  end cleanup_runtime_session;

  procedure initialize_runtime_session
    (session         : aliased in out Guiyom.Session.Context;
     runtime         : aliased in out Guiyom.Runtime.Context;
     profile_fixture : in out Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
     hook            : Guiyom.Session.Tester.Display_Startup_Hook)
  is
    status : Clair.Status.Code;
  begin
    Guiyom.Session.Tester.set_display_startup_hook (session, hook);
    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
      (profile_fixture);
    require_ok (status, "DRM Skia profile creation failed");
    begin
      require_ok
        (Guiyom.Runtime.initialize
           (runtime,
            test_provider,
            Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile
              (profile_fixture)),
         "DRM Runtime initialization failed");
      Guiyom.Session.initialize (session, runtime);
    exception
      when others =>
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
              (profile_fixture);
          pragma unreferenced (ignored);
        begin
          null;
        end;
        raise;
    end;
  end initialize_runtime_session;

  procedure finalize_profile_fixture
    (profile_fixture : in out Guiyom.Rendering_Profile.Skia.Test_Fixture.Context)
  is
    status : constant Clair.Status.Code :=
      Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize (profile_fixture);
  begin
    require_ok (status, "DRM Skia profile destruction failed");
  end finalize_profile_fixture;

  procedure test_identity_and_capabilities
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner_b      : Guiyom.Display.DRM.Provider_Owner;
    provider_a   : Guiyom.Display_Provider.Provider_Access;
    provider_b   : Guiyom.Display_Provider.Provider_Access;
    capabilities : Guiyom.Display_Provider.Capabilities;
    status       : Clair.Status.Code;
  begin
    prepare_test;
    status := Guiyom.Display.DRM.create_provider (owner_b);
    assert_status
      (reporter, status, Clair.Status.OK,
       "A second independent DRM Provider Owner must be creatable.");
    assert_status
      (reporter,
       Guiyom.Display.DRM.create_provider (owner_b),
       Clair.Status.INVALID_STATE,
       "An initialized DRM Provider Owner must reject duplicate creation.");

    provider_a   := test_provider;
    provider_b   := Guiyom.Display.DRM.get_provider (owner_b);
    capabilities := Guiyom.Display_Provider.get_capabilities (provider_a.all);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       provider_a /= provider_b,
       True,
       "Distinct DRM Provider Owners must own distinct Provider objects.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display_Provider.get_identity (provider_a.all) =
         Guiyom.Provider_Identity.DRM.DISPLAY_PROVIDER_ID and then
       Guiyom.Display_Provider.get_target_resource_family
         (provider_a.all) =
           Guiyom.Provider_Identity.Host_Raster.TARGET_FAMILY_ID,
       True,
       "The DRM display provider must publish stable identities.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       capabilities.supports_windowed_targets and then
       not capabilities.supports_headless_targets and then
       not capabilities.supports_remote_targets,
       True,
       "DRM capabilities must describe a local display target.");

    assert_status
      (reporter,
       Guiyom.Display.DRM.destroy_provider (owner_b),
       Clair.Status.OK,
       "An idle independent DRM Provider Owner must be destroyable.");
    assert_status
      (reporter,
       Guiyom.Display.DRM.destroy_provider (owner_b),
       Clair.Status.CONTRACT_VIOLATION,
       "A DRM Provider Owner must reject duplicate destruction.");
  exception
    when others =>
      if Guiyom.Display.DRM.get_provider (owner_b) /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Display.DRM.destroy_provider (owner_b);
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
    provider : constant Guiyom.Display_Provider.Provider_Access :=
      test_provider;
  begin
    prepare_test;

    assert_status
      (reporter,
       Guiyom.Display_Provider.acquire (provider.all),
       Clair.Status.OK,
       "The first DRM provider acquire must succeed.");
    assert_status
      (reporter,
       Guiyom.Display_Provider.acquire (provider.all),
       Clair.Status.OK,
       "A shared DRM provider acquire must succeed.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.DRM.Tester.provider_reference_count (test_owner) = 2
         and then
       Guiyom.Display.DRM.Tester.provider_initialization_count
         (test_owner) = 1 and then
       Guiyom.Display.DRM.Tester.provider_finalization_count
         (test_owner) = 0,
       True,
       "Only the first acquire may initialize a DRM provider generation.");

    assert_status
      (reporter,
       Guiyom.Display.DRM.destroy_provider (test_owner),
       Clair.Status.INVALID_STATE,
       "A DRM Provider Owner must reject destroy while references are active.");

    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider.all),
       Clair.Status.OK,
       "The first shared DRM provider release must succeed.");
    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider.all),
       Clair.Status.OK,
       "The last DRM provider release must succeed.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.DRM.Tester.provider_reference_count (test_owner) = 0
         and then
       Guiyom.Display.DRM.Tester.provider_initialization_count
         (test_owner) = 1 and then
       Guiyom.Display.DRM.Tester.provider_finalization_count
         (test_owner) = 1 and then
       not Guiyom.Display.DRM.Tester.provider_has_fault (test_owner),
       True,
       "The last release must finalize the DRM provider generation.");

    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider.all),
       Clair.Status.CONTRACT_VIOLATION,
       "DRM providers must reject release without ownership.");
  exception
    when others =>
      release_all;
      raise;
  end test_reference_counted_lifecycle;

  procedure test_instance_owner_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : constant Guiyom.Display_Provider.Provider_Access :=
      test_provider;
    factory : constant Guiyom.Display_Factory.Factory_Access :=
      Guiyom.Display_Factory.from_provider (provider);
    owner_b : Guiyom.Display.DRM.Provider_Owner;
    provider_b : Guiyom.Display_Provider.Provider_Access;
    factory_b : Guiyom.Display_Factory.Factory_Access;
    provider_b_acquired : Boolean := False;
    instance : Guiyom.Display_Factory.Instance_Access := null;
  begin
    prepare_test;

    assert_status
      (reporter,
       Guiyom.Display_Provider.acquire (provider.all),
       Clair.Status.OK,
       "The DRM Provider must acquire before creating an instance.");
    assert_status
      (reporter,
       Guiyom.Display_Factory.create_instance
         (factory.all, instance),
       Clair.Status.OK,
       "An acquired DRM Provider must create a Display instance.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display.DRM.Tester.provider_live_instance_count (test_owner),
       1,
       "DRM instance creation must publish one live instance.");

    assert_status
      (reporter,
       Guiyom.Display.DRM.create_provider (owner_b),
       Clair.Status.OK,
       "The ownership test must create a second DRM Provider.");
    provider_b := Guiyom.Display.DRM.get_provider (owner_b);
    factory_b  := Guiyom.Display_Factory.from_provider (provider_b);
    assert_status
      (reporter,
       Guiyom.Display_Provider.acquire (provider_b.all),
       Clair.Status.OK,
       "The second DRM Provider must acquire for ownership validation.");
    provider_b_acquired := True;

    assert_status
      (reporter,
       release_instance_for_test (factory_b, instance),
       Clair.Status.INVALID_ARGUMENT,
       "A DRM Provider must reject an instance created by another owner.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       instance /= null,
       True,
       "Foreign-provider rejection must preserve instance ownership.");

    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider_b.all),
       Clair.Status.OK,
       "The second DRM Provider reference must release.");
    provider_b_acquired := False;
    assert_status
      (reporter,
       Guiyom.Display.DRM.destroy_provider (owner_b),
       Clair.Status.OK,
       "The idle second DRM Provider must be destroyable.");

    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider.all),
       Clair.Status.INVALID_STATE,
       "The last DRM Provider reference must not release a live instance.");

    assert_status
      (reporter,
       release_instance_for_test (factory, instance),
       Clair.Status.OK,
       "The creating DRM Provider must destroy its Display instance.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display.DRM.Tester.provider_live_instance_count (test_owner),
       0,
       "DRM instance destruction must retire the live-instance count.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       instance = null,
       True,
       "Successful DRM instance destruction must clear the owner access.");

    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider.all),
       Clair.Status.OK,
       "The DRM Provider must release after instance destruction.");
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

      if Guiyom.Display.DRM.get_provider (owner_b) /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Display.DRM.destroy_provider (owner_b);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;

      release_all;
      raise;
  end test_instance_owner_contract;

  procedure exercise_startup_failure
    (reporter : in out Clair.Test.Reporter.Context;
     stage    : Guiyom.Display.DRM.Tester.Startup_Stage)
  is
    provider : constant Guiyom.Display_Provider.Provider_Access :=
      test_provider;
    factory : constant Guiyom.Display_Factory.Factory_Access :=
      Guiyom.Display_Factory.from_provider (provider);
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    instance : Guiyom.Display_Factory.Instance_Access := null;
    snapshot : Guiyom.Display.DRM.Tester.Lifecycle_Snapshot;
    provider_acquired : Boolean := False;
    channel_ready     : Boolean := False;
    queue_ready       : Boolean := False;
    failed            : Boolean := False;
    failure_message_ok : Boolean := False;

    procedure cleanup
    is
      ignored : Clair.Status.Code;
      pragma unreferenced (ignored);
    begin
      if instance /= null then
        ignored := release_instance_for_test
          (factory, instance);
      end if;
      if channel_ready then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        channel_ready := False;
      end if;
      if queue_ready then
        ignored     := Guiyom.Events.Queue.finalize (event_queue);
        queue_ready := False;
      end if;
      if provider_acquired then
        ignored           := Guiyom.Display_Provider.release (provider.all);
        provider_acquired := False;
      end if;
    end cleanup;
  begin
    require_ok
      (Guiyom.Events.Queue.initialize (event_queue, 8),
       "DRM lifecycle event queue initialize failed");
    queue_ready := True;
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    channel_ready := True;

    require_ok
      (Guiyom.Display_Provider.acquire (provider.all),
       "DRM lifecycle provider acquire failed");
    provider_acquired := True;
    require_ok
      (Guiyom.Display_Factory.create_instance
         (factory.all, instance),
       "DRM lifecycle instance creation failed");
    Guiyom.Display.Channel_Binding.bind
      (instance.all, channels'unchecked_access);

    Guiyom.Display.DRM.Tester.configure_native_test
      (Guiyom.Display.DRM.Context(instance.all), fail_stage => stage);
    begin
      Guiyom.Display.startup (instance.all);
    exception
      when error : Guiyom.Display.DRM.Device_Initialization_Error =>
        failed := True;
        declare
          message : constant String :=
            Ada.Exceptions.Exception_Message (error);
          expected_stage : constant String :=
            "stage=" &
            Interfaces.C.int'image
              (Interfaces.C.int
                 (Guiyom.Display.DRM.Tester.Startup_Stage'pos (stage)));
        begin
          failure_message_ok :=
            Ada.Strings.Fixed.Index (message, expected_stage) /= 0 and then
            Ada.Strings.Fixed.Index (message, "code=-5") /= 0 and then
            Ada.Strings.Fixed.Index (message, "cleanup= 0") /= 0 and then
            Ada.Strings.Fixed.Index (message, "unreleased= 0") /= 0;
        end;
    end;

    snapshot := Guiyom.Display.DRM.Tester.get_lifecycle_snapshot
      (Guiyom.Display.DRM.Context(instance.all));
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       failed and then
       failure_message_ok and then
       snapshot.primary_failure_stage = stage and then
       snapshot.primary_failure_code = -5 and then
       snapshot.cleanup_failure_mask = 0 and then
       snapshot.unreleased_mask = 0 and then
       snapshot.acquired_mask = snapshot.released_mask and then
       Guiyom.Display.DRM.Tester.cleanup_order_is_reverse_and_unique
         (Guiyom.Display.DRM.Context(instance.all)) and then
       not Guiyom.Display.DRM.Tester.has_backend_task
         (Guiyom.Display.DRM.Context(instance.all)) and then
       not Guiyom.Display.DRM.Tester.has_native_context
         (Guiyom.Display.DRM.Context(instance.all)),
       True,
       "Each DRM startup stage must preserve its failure and roll back once.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end exercise_startup_failure;

  procedure test_stage_specific_startup_rollback
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Display.DRM.Tester;
  begin
    prepare_test;
    for stage in Context_Allocation .. DRM_Master_Check loop
      exercise_startup_failure (reporter, stage);
    end loop;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.DRM.Tester.provider_reference_count (test_owner) = 0
         and then
       not Guiyom.Display.DRM.Tester.provider_has_fault (test_owner),
       True,
       "Startup fault generations must not contaminate provider ownership.");
  end test_stage_specific_startup_rollback;

  procedure exercise_cleanup_failure
    (reporter  : in out Clair.Test.Reporter.Context;
     operation : Guiyom.Display.DRM.Tester.Cleanup_Operation)
  is
    use Guiyom.Display.DRM.Tester;
    provider : constant Guiyom.Display_Provider.Provider_Access :=
      test_provider;
    factory : constant Guiyom.Display_Factory.Factory_Access :=
      Guiyom.Display_Factory.from_provider (provider);
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    instance : Guiyom.Display_Factory.Instance_Access := null;
    snapshot : Lifecycle_Snapshot;
    first_cleanup_count : Natural;
    provider_acquired : Boolean := False;
    channel_ready     : Boolean := False;
    queue_ready       : Boolean := False;
    startup_failed    : Boolean := False;

    procedure cleanup
    is
      ignored : Clair.Status.Code;
      pragma unreferenced (ignored);
    begin
      if instance /= null then
        ignored := release_instance_for_test
          (factory, instance);
      end if;
      if channel_ready then
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        channel_ready := False;
      end if;
      if queue_ready then
        ignored     := Guiyom.Events.Queue.finalize (event_queue);
        queue_ready := False;
      end if;
      if provider_acquired then
        ignored           := Guiyom.Display_Provider.release (provider.all);
        provider_acquired := False;
      end if;
    end cleanup;
  begin
    require_ok
      (Guiyom.Events.Queue.initialize (event_queue, 8),
       "DRM cleanup event queue initialize failed");
    queue_ready := True;
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    channel_ready := True;
    require_ok
      (Guiyom.Display_Provider.acquire (provider.all),
       "DRM cleanup provider acquire failed");
    provider_acquired := True;
    require_ok
      (Guiyom.Display_Factory.create_instance
         (factory.all, instance),
       "DRM cleanup instance creation failed");
    Guiyom.Display.Channel_Binding.bind
      (instance.all, channels'unchecked_access);

    configure_native_test
      (Guiyom.Display.DRM.Context(instance.all),
       failure_code         =>
         (if operation = Drain_Pending_Flip then -110 else -5),
       cleanup_failure_mask => cleanup_mask (operation),
       force_flip_pending   => operation = Drain_Pending_Flip);
    begin
      Guiyom.Display.startup (instance.all);
    exception
      when Guiyom.Display.DRM.Device_Initialization_Error =>
        startup_failed := True;
    end;

    if operation = Free_Resources then
      Clair.Test.Assertions.assert_equal_boolean
        (reporter,
         startup_failed,
         True,
         "A resource-release failure during startup must fail startup.");
    else
      Clair.Test.Assertions.assert_equal_boolean
        (reporter,
         not startup_failed,
         True,
         "A shutdown fault plan must permit native startup.");
      Guiyom.Display.shutdown (instance.all);
    end if;

    snapshot := get_lifecycle_snapshot
      (Guiyom.Display.DRM.Context(instance.all));
    first_cleanup_count := snapshot.cleanup_order_count;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       (snapshot.cleanup_failure_mask and
        cleanup_mask (operation)) /= 0 and then
       snapshot.first_cleanup_failure_code =
         (if operation = Drain_Pending_Flip then -110 else -5) and then
       (operation /= Drain_Pending_Flip or else
        snapshot.flip_drain_result = -110) and then
       (operation /= Restore_CRTC or else
        (snapshot.restore_attempted and then
         snapshot.restore_result = -5)) and then
       (operation = Drain_Pending_Flip or else
        snapshot.unreleased_mask /= 0) and then
       cleanup_order_is_reverse_and_unique
         (Guiyom.Display.DRM.Context(instance.all)) and then
       not has_native_context (Guiyom.Display.DRM.Context(instance.all)),
       True,
       "Each DRM cleanup operation must preserve its failure diagnostic.");

    Guiyom.Display.shutdown (instance.all);
    snapshot := get_lifecycle_snapshot
      (Guiyom.Display.DRM.Context(instance.all));
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       snapshot.cleanup_order_count = first_cleanup_count,
       True,
       "Repeated DRM shutdown must not release native ownership twice.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end exercise_cleanup_failure;

  procedure test_cleanup_fault_diagnostics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Display.DRM.Tester;
  begin
    prepare_test;
    for operation in Free_Resources .. Release_Context_Storage loop
      exercise_cleanup_failure (reporter, operation);
    end loop;
  end test_cleanup_fault_diagnostics;

  procedure test_primary_failure_survives_cleanup_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Display.DRM.Tester;
    provider : constant Guiyom.Display_Provider.Provider_Access :=
      test_provider;
    factory : constant Guiyom.Display_Factory.Factory_Access :=
      Guiyom.Display_Factory.from_provider (provider);
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    instance : Guiyom.Display_Factory.Instance_Access := null;
    snapshot : Lifecycle_Snapshot;
    failed   : Boolean := False;
    ignored  : Clair.Status.Code;
    pragma unreferenced (ignored);
  begin
    prepare_test;
    require_ok (Guiyom.Events.Queue.initialize (event_queue, 8),
                "DRM primary failure queue initialize failed");
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access, control_producer, control_consumer);
    require_ok (Guiyom.Display_Provider.acquire (provider.all),
                "DRM primary failure provider acquire failed");
    require_ok
      (Guiyom.Display_Factory.create_instance
         (factory.all, instance),
       "DRM primary failure instance create failed");
    Guiyom.Display.Channel_Binding.bind
      (instance.all, channels'unchecked_access);

    configure_native_test
      (Guiyom.Display.DRM.Context(instance.all),
       fail_stage           => XKB_State_Creation,
       cleanup_failure_mask => cleanup_mask (Buffer_1_Destroy));
    begin
      Guiyom.Display.startup (instance.all);
    exception
      when Guiyom.Display.DRM.Device_Initialization_Error =>
        failed := True;
    end;
    snapshot := get_lifecycle_snapshot
      (Guiyom.Display.DRM.Context(instance.all));

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       failed and then
       snapshot.primary_failure_stage = XKB_State_Creation and then
       snapshot.primary_failure_code = -5 and then
       (snapshot.cleanup_failure_mask and
        cleanup_mask (Buffer_1_Destroy)) /= 0 and then
       snapshot.first_cleanup_failure_code = -5,
       True,
       "Cleanup failures must not overwrite the original startup failure.");

    ignored := release_instance_for_test (factory, instance);
    Guiyom.Display_Commands.Channel.finalize
      (control_shared'unchecked_access, control_producer, control_consumer);
    ignored := Guiyom.Events.Queue.finalize (event_queue);
    ignored := Guiyom.Display_Provider.release (provider.all);
  exception
    when others =>
      if instance /= null then
        ignored := release_instance_for_test
          (factory, instance);
      end if;
      begin
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access, control_producer, control_consumer);
      exception
        when others => null;
      end;
      ignored := Guiyom.Events.Queue.finalize (event_queue);
      release_all;
      raise;
  end test_primary_failure_survives_cleanup_failure;

  procedure test_failed_startup_retry_and_factory_destroy
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Display.DRM.Tester;
    provider : constant Guiyom.Display_Provider.Provider_Access :=
      test_provider;
    factory : constant Guiyom.Display_Factory.Factory_Access :=
      Guiyom.Display_Factory.from_provider (provider);
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    instance : Guiyom.Display_Factory.Instance_Access := null;
    snapshot : Lifecycle_Snapshot;
    failed   : Boolean := False;
    ignored  : Clair.Status.Code;
    pragma unreferenced (ignored);
  begin
    prepare_test;
    require_ok (Guiyom.Events.Queue.initialize (event_queue, 8),
                "DRM retry queue initialize failed");
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access, control_producer, control_consumer);
    require_ok (Guiyom.Display_Provider.acquire (provider.all),
                "DRM retry provider acquire failed");
    require_ok
      (Guiyom.Display_Factory.create_instance
         (factory.all, instance),
       "DRM retry instance creation failed");
    Guiyom.Display.Channel_Binding.bind
      (instance.all, channels'unchecked_access);

    configure_native_test
      (Guiyom.Display.DRM.Context(instance.all), fail_stage => Buffer_1);
    begin
      Guiyom.Display.startup (instance.all);
    exception
      when Guiyom.Display.DRM.Device_Initialization_Error =>
        failed := True;
    end;
    configure_native_test (Guiyom.Display.DRM.Context(instance.all));
    Guiyom.Display.startup (instance.all);
    Guiyom.Display.shutdown (instance.all);
    Guiyom.Display.shutdown (instance.all);
    snapshot := get_lifecycle_snapshot
      (Guiyom.Display.DRM.Context(instance.all));

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       failed and then
       snapshot.primary_failure_stage = No_Stage and then
       snapshot.primary_failure_code = 0 and then
       snapshot.cleanup_failure_mask = 0 and then
       snapshot.unreleased_mask = 0 and then
       snapshot.acquired_mask = snapshot.released_mask and then
       not has_backend_task (Guiyom.Display.DRM.Context(instance.all)) and then
       not has_native_context (Guiyom.Display.DRM.Context(instance.all)),
       True,
       "Failed startup must allow a clean retry and idempotent shutdown.");

    require_ok
      (release_instance_for_test (factory, instance),
       "DRM retry factory destroy failed");
    Guiyom.Display_Commands.Channel.finalize
      (control_shared'unchecked_access, control_producer, control_consumer);
    require_ok (Guiyom.Events.Queue.finalize (event_queue),
                "DRM retry queue finalize failed");
    require_ok (Guiyom.Display_Provider.release (provider.all),
                "DRM retry provider release failed");
  exception
    when others =>
      if instance /= null then
        ignored := release_instance_for_test
          (factory, instance);
      end if;
      begin
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access, control_producer, control_consumer);
      exception
        when others => null;
      end;
      ignored := Guiyom.Events.Queue.finalize (event_queue);
      release_all;
      raise;
  end test_failed_startup_retry_and_factory_destroy;

  procedure test_fatal_failure_is_sticky_without_window_or_queue_delivery
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Display.DRM.Tester;
    provider : constant Guiyom.Display_Provider.Provider_Access :=
      test_provider;
    factory : constant Guiyom.Display_Factory.Factory_Access :=
      Guiyom.Display_Factory.from_provider (provider);
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    instance : Guiyom.Display_Factory.Instance_Access := null;
    snapshot : Lifecycle_Snapshot;
    failure  : Guiyom.Display.Terminal_Failure_Snapshot;
    event    : Guiyom.Events.Event;
    found    : Boolean;
    ignored  : Clair.Status.Code;
    pragma unreferenced (ignored);
  begin
    prepare_test;
    require_ok (Guiyom.Events.Queue.initialize (event_queue, 8),
                "DRM fatal queue initialize failed");
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access, control_producer, control_consumer);
    require_ok (Guiyom.Display_Provider.acquire (provider.all),
                "DRM fatal provider acquire failed");
    require_ok
      (Guiyom.Display_Factory.create_instance
         (factory.all, instance),
       "DRM fatal instance creation failed");
    Guiyom.Display.Channel_Binding.bind
      (instance.all, channels'unchecked_access);

    configure_native_test
      (Guiyom.Display.DRM.Context(instance.all), poll_failure_code => -5);
    fail_next_fatal_notification (Guiyom.Display.DRM.Context(instance.all));
    Guiyom.Display.startup (instance.all);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       wait_for_terminal_failure (Guiyom.Display.DRM.Context(instance.all)),
       True,
       "A fatal DRM poll failure must become observable without a Window.");
    snapshot := get_lifecycle_snapshot
      (Guiyom.Display.DRM.Context(instance.all));
    failure := Guiyom.Display.get_terminal_failure (instance.all);
    ignored := Guiyom.Events.Queue.dequeue (event_queue, event, found);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       snapshot.terminal_failure.valid and then
       snapshot.terminal_failure.pending and then
       snapshot.terminal_failure.code = -5 and then
       snapshot.notification_failure_count = 1 and then
       snapshot.backend_task_crash_count = 0 and then
       snapshot.callback_failure_count = 0 and then
       failure.pending and then
       not found,
       True,
       "Sticky fatal state must survive System Error enqueue failure.");

    Guiyom.Display.acknowledge_terminal_failure
      (instance.all, failure.generation);
    snapshot := get_lifecycle_snapshot
      (Guiyom.Display.DRM.Context(instance.all));
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       snapshot.terminal_failure.valid and then
       not snapshot.terminal_failure.pending,
       True,
       "A Session-style acknowledgement must consume one fatal generation.");

    Guiyom.Display.shutdown (instance.all);
    require_ok
      (release_instance_for_test (factory, instance),
       "DRM fatal factory destroy failed");
    Guiyom.Display_Commands.Channel.finalize
      (control_shared'unchecked_access, control_producer, control_consumer);
    require_ok (Guiyom.Events.Queue.finalize (event_queue),
                "DRM fatal queue finalize failed");
    require_ok (Guiyom.Display_Provider.release (provider.all),
                "DRM fatal provider release failed");
  exception
    when others =>
      if instance /= null then
        ignored := release_instance_for_test
          (factory, instance);
      end if;
      begin
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access, control_producer, control_consumer);
      exception
        when others => null;
      end;
      ignored := Guiyom.Events.Queue.finalize (event_queue);
      release_all;
      raise;
  end test_fatal_failure_is_sticky_without_window_or_queue_delivery;

  procedure test_task_callback_and_notification_diagnostics_are_distinct
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Display.DRM.Tester;
    provider : constant Guiyom.Display_Provider.Provider_Access :=
      test_provider;
    factory : constant Guiyom.Display_Factory.Factory_Access :=
      Guiyom.Display_Factory.from_provider (provider);
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    event_queue      : aliased Guiyom.Events.Queue.Context;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    instance : Guiyom.Display_Factory.Instance_Access := null;
    snapshot : Lifecycle_Snapshot;
    ignored  : Clair.Status.Code;
    pragma unreferenced (ignored);
  begin
    prepare_test;
    require_ok (Guiyom.Events.Queue.initialize (event_queue, 8),
                "DRM diagnostic queue initialize failed");
    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access, control_producer, control_consumer);
    require_ok (Guiyom.Display_Provider.acquire (provider.all),
                "DRM diagnostic provider acquire failed");
    require_ok
      (Guiyom.Display_Factory.create_instance
         (factory.all, instance),
       "DRM diagnostic instance creation failed");
    Guiyom.Display.Channel_Binding.bind
      (instance.all, channels'unchecked_access);

    configure_native_test (Guiyom.Display.DRM.Context(instance.all));
    Guiyom.Display.startup (instance.all);
    inject_callback_boundary_failure (Guiyom.Display.DRM.Context(instance.all));
    inject_backend_task_exception (Guiyom.Display.DRM.Context(instance.all));

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       wait_for_backend_task_crash (Guiyom.Display.DRM.Context(instance.all)),
       True,
       "The injected backend task exception must terminate the task.");
    snapshot := get_lifecycle_snapshot
      (Guiyom.Display.DRM.Context(instance.all));
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       snapshot.backend_task_crash_count = 1 and then
       snapshot.callback_failure_count = 1 and then
       snapshot.notification_failure_count = 0 and then
       snapshot.terminal_failure.valid,
       True,
       "Task, callback, and notification failures need separate counters.");

    Guiyom.Display.shutdown (instance.all);
    require_ok
      (release_instance_for_test (factory, instance),
       "DRM diagnostic factory destroy failed");
    Guiyom.Display_Commands.Channel.finalize
      (control_shared'unchecked_access, control_producer, control_consumer);
    require_ok (Guiyom.Events.Queue.finalize (event_queue),
                "DRM diagnostic queue finalize failed");
    require_ok (Guiyom.Display_Provider.release (provider.all),
                "DRM diagnostic provider release failed");
  exception
    when others =>
      if instance /= null then
        ignored := release_instance_for_test
          (factory, instance);
      end if;
      begin
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access, control_producer, control_consumer);
      exception
        when others => null;
      end;
      ignored := Guiyom.Events.Queue.finalize (event_queue);
      release_all;
      raise;
  end test_task_callback_and_notification_diagnostics_are_distinct;

  procedure test_runtime_finalize_preserves_teardown_diagnostics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime    : aliased Guiyom.Runtime.Context;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    session    : aliased Guiyom.Session.Context;
    snapshot   : Guiyom.Display.Teardown_Diagnostic_Snapshot;
    generation : Guiyom.Diagnostics.Counter;
    cleanup_operation_count : Natural;
    repeated_finalize_rejected : Boolean := False;
  begin
    prepare_test;
    initialize_runtime_session
      (session,
       runtime,
       profile_fixture,
       configure_restore_failure_session_display'access);

    Guiyom.Session.finalize (session);
    snapshot   := session_diagnostics (session).display_teardown;
    generation :=
      session_diagnostics (session).display_teardown_generation;
    cleanup_operation_count := snapshot.cleanup_operation_count;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       snapshot.valid and then
       not snapshot.capture_failed and then
       snapshot.teardown_completed and then
       snapshot.teardown_had_failure and then
       snapshot.native_cleanup_code = -5 and then
       snapshot.cleanup_operation_count > 0 and then
       snapshot.restore_attempted and then
       not snapshot.restore_succeeded and then
       snapshot.restore_result = -5 and then
       snapshot.unreleased_present and then
       generation = 1 and then
       session_diagnostics (session).display_backend_crash_count = 0
         and then
       session_diagnostics (session).display_callback_failure_count = 0
         and then
       session_diagnostics (session).display_notification_failure_count = 0,
       True,
       "Runtime Session finalize must retain post-shutdown DRM diagnostics.");

    begin
      Guiyom.Session.finalize (session);
    exception
      when Program_Error =>
        repeated_finalize_rejected := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       repeated_finalize_rejected,
       True,
       "A Closed Session must reject repeated finalization.");

    snapshot := session_diagnostics (session).display_teardown;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       session_diagnostics (session).display_teardown_generation =
         generation and then
       snapshot.cleanup_operation_count = cleanup_operation_count,
       True,
       "Rejected finalization must not duplicate DRM cleanup diagnostics.");

    require_ok (Guiyom.Runtime.shutdown (runtime),
                "DRM Runtime shutdown after Session finalize failed");
    require_ok (Guiyom.Runtime.finalize (runtime),
                "DRM Runtime finalize after Session finalize failed");
    finalize_profile_fixture (profile_fixture);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.DRM.Tester.provider_reference_count (test_owner) = 0,
       True,
       "Runtime teardown diagnostics must not leak provider ownership.");
  exception
    when others =>
      cleanup_runtime_session (session, runtime, profile_fixture);
      raise;
  end test_runtime_finalize_preserves_teardown_diagnostics;

  procedure test_reconnect_preserves_previous_generation_teardown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Display.DRM.Tester;
    runtime  : aliased Guiyom.Runtime.Context;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    session  : aliased Guiyom.Session.Context;
    snapshot : Guiyom.Display.Teardown_Diagnostic_Snapshot;
    event    : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Recovery_Tick, others => <>);
    display  : access Guiyom.Display.Context'class;
    recovery_completed : Boolean := False;
  begin
    prepare_test;
    initialize_runtime_session
      (session,
       runtime,
       profile_fixture,
       configure_poll_and_restore_failure_session_display'access);
    Guiyom.Session.Tester.set_display_startup_hook
      (session, configure_clean_session_display'access);

    display := Guiyom.Session.Widget_Bridge.get_display (session);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       wait_for_terminal_failure (Guiyom.Display.DRM.Context(display.all)),
       True,
       "Runtime DRM poll failure must publish sticky fatal state.");

    dispatch_session_once (session);
    Guiyom.Session.Widget_Bridge.enqueue_event (session, event);

    -- Recovery_Tick may be behind the bootstrap or fatal-notification event.
    -- Advance bounded processing opportunities until the exact recovery
    -- completion state is observed instead of assuming one callback drains
    -- the Session FIFO.
    for pass in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
      dispatch_session_once (session);
      if not Guiyom.Session.Tester.display_recovery_is_active (session)
        and then Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
          (session) = 1
        and then Guiyom.Session.Tester.snapshot_recovery_publish_success_count
          (session) = 1
        and then
        not Guiyom.Session.Tester.snapshot_recovery_is_pending (session)
      then
        recovery_completed := True;
        exit;
      end if;
    end loop;

    snapshot := session_diagnostics (session).display_teardown;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       recovery_completed and then
       snapshot.valid and then
       snapshot.teardown_completed and then
       snapshot.restore_attempted and then
       snapshot.restore_result = -5 and then
       snapshot.unreleased_present and then
       session_diagnostics (session).display_teardown_generation = 1 and then
       not Guiyom.Session.Tester.display_recovery_is_active (session) and then
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
         (session) = 1 and then
       Guiyom.Session.Tester.snapshot_recovery_publish_success_count
         (session) = 1 and then
       not Guiyom.Session.Tester.snapshot_recovery_is_pending (session),
       True,
       "Reconnect must preserve teardown and publish restoration once.");

    Guiyom.Session.finalize (session);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       session_diagnostics (session).display_teardown_generation = 2 and then
       not Guiyom.Session.Tester.has_live_display_recovery_task (session),
       True,
       "Finalize must stop the recovery task and capture generation two.");
    require_ok (Guiyom.Runtime.shutdown (runtime),
                "DRM reconnect Runtime shutdown failed");
    require_ok (Guiyom.Runtime.finalize (runtime),
                "DRM reconnect Runtime finalize failed");
    finalize_profile_fixture (profile_fixture);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.DRM.Tester.provider_reference_count (test_owner) = 0,
       True,
       "DRM reconnect must restore provider ownership after cleanup.");
  exception
    when others =>
      cleanup_runtime_session (session, runtime, profile_fixture);
      raise;
  end test_reconnect_preserves_previous_generation_teardown;

  procedure exercise_recovery_start_failure
    (reporter         : in out Clair.Test.Reporter.Context;
     fail_allocation  : Boolean)
  is
    use Guiyom.Display.DRM.Tester;
    runtime : aliased Guiyom.Runtime.Context;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    session : aliased Guiyom.Session.Context;
    display : access Guiyom.Display.Context'class;
    failure : Guiyom.Display.Terminal_Failure_Snapshot;
  begin
    prepare_test;
    initialize_runtime_session
      (session, runtime, profile_fixture, configure_poll_failure_session_display'access);
    display := Guiyom.Session.Widget_Bridge.get_display (session);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       wait_for_terminal_failure (Guiyom.Display.DRM.Context(display.all)),
       True,
       "Recovery transaction test requires a sticky fatal generation.");

    if fail_allocation then
      Guiyom.Session.Tester.fail_next_display_recovery_task_allocation
        (session);
    else
      Guiyom.Session.Tester.fail_next_display_recovery_task_start (session);
    end if;
    dispatch_session_once (session);

    failure := Guiyom.Display.get_terminal_failure (display.all);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       failure.pending and then
       not Guiyom.Session.Tester.display_recovery_is_active (session) and then
       not Guiyom.Session.Tester.has_live_display_recovery_task
         (session) and then
       Guiyom.Session.Tester.display_recovery_task_start_count (session) = 0,
       True,
       "Failed recovery startup must leave fatal ownership retryable.");

    dispatch_session_once (session);
    failure := Guiyom.Display.get_terminal_failure (display.all);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       not failure.pending and then
       Guiyom.Session.Tester.display_recovery_is_active (session) and then
       Guiyom.Session.Tester.has_live_display_recovery_task (session) and then
       Guiyom.Session.Tester.display_recovery_task_start_count (session) = 1
         and then Guiyom.Display.get_backend_crash_count (display.all) = 0
         and then Guiyom.Display.get_callback_boundary_failure_count
           (display.all) = 0
         and then Guiyom.Display.get_fatal_notification_failure_count
           (display.all) = 0,
       True,
       "The next processing opportunity must establish recovery ownership.");

    dispatch_session_once (session);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.display_recovery_task_start_count (session) = 1,
       True,
       "An active recovery owner must suppress duplicate task creation.");

    Guiyom.Session.finalize (session);
    require_ok (Guiyom.Runtime.shutdown (runtime),
                "Recovery transaction Runtime shutdown failed");
    require_ok (Guiyom.Runtime.finalize (runtime),
                "Recovery transaction Runtime finalize failed");
    finalize_profile_fixture (profile_fixture);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.DRM.Tester.provider_reference_count (test_owner) = 0,
       True,
       "Recovery transaction cleanup must restore provider ownership.");
  exception
    when others =>
      cleanup_runtime_session (session, runtime, profile_fixture);
      raise;
  end exercise_recovery_start_failure;

  procedure test_recovery_task_allocation_failure_is_retryable
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    exercise_recovery_start_failure (reporter, True);
  end test_recovery_task_allocation_failure_is_retryable;

  procedure test_recovery_task_start_failure_is_retryable
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    exercise_recovery_start_failure (reporter, False);
  end test_recovery_task_start_failure_is_retryable;

  procedure test_terminated_recovery_task_is_not_an_owner
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Display.DRM.Tester;
    runtime : aliased Guiyom.Runtime.Context;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    session : aliased Guiyom.Session.Context;
    display : access Guiyom.Display.Context'class;
    failure : Guiyom.Display.Terminal_Failure_Snapshot;
  begin
    prepare_test;
    initialize_runtime_session
      (session, runtime, profile_fixture, configure_poll_failure_session_display'access);
    display := Guiyom.Session.Widget_Bridge.get_display (session);
    if not wait_for_terminal_failure (Guiyom.Display.DRM.Context(display.all))
    then
      raise Program_Error with "DRM terminal failure was not published";
    end if;

    dispatch_session_once (session);
    Guiyom.Session.Tester.terminate_display_recovery_task (session);
    inject_terminal_failure (Guiyom.Display.DRM.Context(display.all));
    dispatch_session_once (session);

    failure := Guiyom.Display.get_terminal_failure (display.all);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       not failure.pending and then
       Guiyom.Session.Tester.display_recovery_is_active (session) and then
       Guiyom.Session.Tester.has_live_display_recovery_task (session) and then
       Guiyom.Session.Tester.display_recovery_task_start_count (session) = 2
         and then Guiyom.Display.get_backend_crash_count (display.all) = 0
         and then Guiyom.Display.get_callback_boundary_failure_count
           (display.all) = 0,
       True,
       "A terminated recovery task must be reaped before fatal acknowledge.");

    Guiyom.Session.finalize (session);
    require_ok (Guiyom.Runtime.shutdown (runtime),
                "Terminated-owner Runtime shutdown failed");
    require_ok (Guiyom.Runtime.finalize (runtime),
                "Terminated-owner Runtime finalize failed");
    finalize_profile_fixture (profile_fixture);
  exception
    when others =>
      cleanup_runtime_session (session, runtime, profile_fixture);
      raise;
  end test_terminated_recovery_task_is_not_an_owner;

  procedure test_pending_fatal_does_not_start_during_finalize
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Display.DRM.Tester;
    runtime : aliased Guiyom.Runtime.Context;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    session : aliased Guiyom.Session.Context;
    display : access Guiyom.Display.Context'class;
    terminal_failure : Guiyom.Display.Terminal_Failure_Snapshot;
    finalization_failed : Boolean := False with atomic;
  begin
    prepare_test;
    initialize_runtime_session
      (session, runtime, profile_fixture, configure_poll_failure_session_display'access);
    display := Guiyom.Session.Widget_Bridge.get_display (session);
    if not wait_for_terminal_failure (Guiyom.Display.DRM.Context(display.all))
    then
      raise Program_Error with "DRM terminal failure was not published";
    end if;

    Guiyom.Session.Tester.pause_display_finalization (session);
    declare
      task Finalize_Worker;

      task body Finalize_Worker is
      begin
        Guiyom.Session.finalize (session);
      exception
        when others =>
          finalization_failed := True;
      end Finalize_Worker;
    begin
      if not Guiyom.Session.Tester.wait_for_display_finalization_pause
        (session)
      then
        raise Program_Error with
          "Session finalization did not publish its teardown boundary";
      end if;

      dispatch_session_once (session);
      Clair.Test.Assertions.assert_equal_boolean
        (reporter,
         Guiyom.Session.Tester.display_recovery_task_start_count
           (session) = 0 and then
         not Guiyom.Session.Tester.has_live_display_recovery_task (session),
         True,
         "Terminal observation during teardown must not start recovery.");

      Guiyom.Session.Tester.resume_display_finalization (session);
    exception
      when others =>
        Guiyom.Session.Tester.resume_display_finalization (session);
        raise;
    end;

    terminal_failure :=
      session_diagnostics (session).display_terminal_failure;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       not finalization_failed and then
       terminal_failure.pending and then
       Guiyom.Session.Tester.display_recovery_task_start_count (session) = 0,
       True,
       "Session teardown must retain fatal state without a recovery owner.");

    require_ok (Guiyom.Runtime.shutdown (runtime),
                "DRM finalize-race Runtime shutdown failed");
    require_ok (Guiyom.Runtime.finalize (runtime),
                "DRM finalize-race Runtime finalize failed");
    finalize_profile_fixture (profile_fixture);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.DRM.Tester.provider_reference_count (test_owner) = 0,
       True,
       "Finalize-race cleanup must restore provider ownership.");
  exception
    when others =>
      Guiyom.Session.Tester.resume_display_finalization (session);
      cleanup_runtime_session (session, runtime, profile_fixture);
      raise;
  end test_pending_fatal_does_not_start_during_finalize;

  procedure test_recovery_restoration_serializes_finalization
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime : aliased Guiyom.Runtime.Context;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    session : aliased Guiyom.Session.Context;
    display : access Guiyom.Display.Context'class;
    recovery_event : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Recovery_Tick, others => <>);
    worker_failed : Boolean := False with atomic;
    recovery_publish_attempt_baseline : Natural := 0;

    task type Recovery_Worker_Task is
      entry start;
      entry wait_finished;
    end Recovery_Worker_Task;

    task body Recovery_Worker_Task is
    begin
      accept start;
      begin
        for pass in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
          dispatch_session_once (session);
          exit when
            Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
              (session) > recovery_publish_attempt_baseline;
        end loop;
      exception
        when others =>
          worker_failed := True;
      end;
      accept wait_finished;
    end Recovery_Worker_Task;

    task type Finalize_Worker_Task is
      entry start;
      entry wait_finished;
    end Finalize_Worker_Task;

    task body Finalize_Worker_Task is
    begin
      accept start;
      begin
        Guiyom.Session.finalize (session);
      exception
        when others =>
          worker_failed := True;
      end;
      accept wait_finished;
    end Finalize_Worker_Task;

    recovery_worker : Recovery_Worker_Task;
    finalize_worker : Finalize_Worker_Task;
  begin
    prepare_test;
    initialize_runtime_session
      (session, runtime, profile_fixture, configure_poll_failure_session_display'access);
    Guiyom.Session.Tester.set_display_startup_hook
      (session, configure_clean_session_display'access);
    display := Guiyom.Session.Widget_Bridge.get_display (session);
    if not Guiyom.Display.DRM.Tester.wait_for_terminal_failure
      (Guiyom.Display.DRM.Context(display.all))
    then
      raise Program_Error with "DRM terminal failure was not published";
    end if;

    dispatch_session_once (session);
    recovery_publish_attempt_baseline :=
      Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count (session);

    Guiyom.Session.Tester.pause_recovery_before_snapshot_publish (session);
    Guiyom.Session.Widget_Bridge.enqueue_event (session, recovery_event);
    recovery_worker.start;
    if not Guiyom.Session.Tester.wait_for_recovery_snapshot_publish_pause
      (session)
    then
      raise Program_Error with "Recovery did not reach restoration barrier";
    end if;

    finalize_worker.start;
    if not Guiyom.Session.Tester.wait_for_display_finalization_request
      (session)
    then
      raise Program_Error with "Finalization request was not observed";
    end if;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.display_recovery_transition_is_active
         (session) and then
       session_diagnostics (session).display_teardown_generation = 1 and then
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
         (session) = 0,
       True,
       "Finalization must wait while restoration owns Session lifetime.");

    Guiyom.Session.Tester.resume_recovery_snapshot_publish (session);
    select
      recovery_worker.wait_finished;
    or
      delay 1.0;
      raise Program_Error with "Recovery restoration deadlocked";
    end select;
    select
      finalize_worker.wait_finished;
    or
      delay 1.0;
      raise Program_Error with "Session finalization deadlocked";
    end select;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       not worker_failed and then
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
         (session) = 1 and then
       Guiyom.Session.Tester.snapshot_recovery_publish_success_count
         (session) = 1 and then
       session_diagnostics (session).display_teardown_generation = 2 and then
       Guiyom.Session.Tester.display_recovery_task_start_count (session) = 1
         and then
       session_diagnostics (session).display_backend_crash_count = 0
         and then
       session_diagnostics (session).display_callback_failure_count = 0
         and then
       session_diagnostics (session).display_notification_failure_count = 0
         and then
       not Guiyom.Session.Tester.has_live_display_recovery_task (session),
       True,
       "Restoration publication must complete before teardown proceeds.");

    require_ok (Guiyom.Runtime.shutdown (runtime),
                "Recovery-finalize Runtime shutdown failed");
    require_ok (Guiyom.Runtime.finalize (runtime),
                "Recovery-finalize Runtime finalize failed");
    finalize_profile_fixture (profile_fixture);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.DRM.Tester.provider_reference_count (test_owner) = 0,
       True,
       "Recovery-finalize race must restore provider ownership.");
  exception
    when others =>
      Guiyom.Session.Tester.resume_recovery_snapshot_publish (session);
      abort recovery_worker, finalize_worker;
      cleanup_runtime_session (session, runtime, profile_fixture);
      raise;
  end test_recovery_restoration_serializes_finalization;

  procedure test_reconnect_failure_retries_on_next_tick
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Display.DRM.Tester;
    runtime : aliased Guiyom.Runtime.Context;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    session : aliased Guiyom.Session.Context;
    display : access Guiyom.Display.Context'class;
  begin
    prepare_test;
    initialize_runtime_session
      (session, runtime, profile_fixture, configure_poll_failure_session_display'access);
    Guiyom.Session.Tester.set_display_startup_hook
      (session, configure_clean_session_display'access);
    display := Guiyom.Session.Widget_Bridge.get_display (session);
    if not wait_for_terminal_failure (Guiyom.Display.DRM.Context(display.all))
    then
      raise Program_Error with "DRM terminal failure was not published";
    end if;

    dispatch_session_once (session);
    Guiyom.Session.Tester.fail_display_creation_after_channels_once (session);
    dispatch_recovery_tick (session);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.display_recovery_is_active (session) and then
       Guiyom.Session.Tester.has_live_display_recovery_task (session) and then
       not Guiyom.Session.Tester.snapshot_recovery_is_pending (session) and then
       not session_has_display (session) and then
       Guiyom.Session.Tester.display_recovery_task_start_count (session) = 1
         and then
       session_diagnostics (session).display_teardown_generation = 1 and then
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
         (session) = 0 and then
       session_diagnostics (session).display_backend_crash_count = 0
         and then
       session_diagnostics (session).display_callback_failure_count = 0
         and then
       session_diagnostics (session).display_notification_failure_count = 0,
       True,
       "A transient reconnect failure must retain one live recovery owner.");

    dispatch_recovery_tick (session);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       not Guiyom.Session.Tester.display_recovery_is_active (session) and then
       Guiyom.Session.Tester.has_live_display_recovery_task (session) and then
       not Guiyom.Session.Tester.snapshot_recovery_is_pending (session) and then
       session_has_display (session) and then
       Guiyom.Session.Tester.display_recovery_task_start_count (session) = 1
         and then
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
         (session) = 1 and then
       Guiyom.Session.Tester.snapshot_recovery_publish_success_count
         (session) = 1,
       True,
       "The next Recovery_Tick must complete reconnect and restoration.");

    Guiyom.Session.finalize (session);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       not Guiyom.Session.Tester.has_live_display_recovery_task (session),
       True,
       "Session finalization must stop the retained recovery task.");
    require_ok (Guiyom.Runtime.shutdown (runtime),
                "Reconnect retry Runtime shutdown failed");
    require_ok (Guiyom.Runtime.finalize (runtime),
                "Reconnect retry Runtime finalize failed");
    finalize_profile_fixture (profile_fixture);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.DRM.Tester.provider_reference_count (test_owner) = 0,
       True,
       "Reconnect retry cleanup must restore provider ownership.");
  exception
    when others =>
      cleanup_runtime_session (session, runtime, profile_fixture);
      raise;
  end test_reconnect_failure_retries_on_next_tick;

  procedure test_repeated_reconnect_failures_reuse_owner
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Display.DRM.Tester;
    runtime : aliased Guiyom.Runtime.Context;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    session : aliased Guiyom.Session.Context;
    display : access Guiyom.Display.Context'class;
  begin
    prepare_test;
    initialize_runtime_session
      (session, runtime, profile_fixture, configure_poll_failure_session_display'access);
    Guiyom.Session.Tester.set_display_startup_hook
      (session, configure_clean_session_display'access);
    display := Guiyom.Session.Widget_Bridge.get_display (session);
    if not wait_for_terminal_failure (Guiyom.Display.DRM.Context(display.all))
    then
      raise Program_Error with "DRM terminal failure was not published";
    end if;

    dispatch_session_once (session);
    for failure in 1 .. 2 loop
      Guiyom.Session.Tester.fail_display_creation_after_channels_once (session);
      dispatch_recovery_tick (session);

      Clair.Test.Assertions.assert_equal_boolean
        (reporter,
         Guiyom.Session.Tester.display_recovery_is_active (session) and then
         Guiyom.Session.Tester.has_live_display_recovery_task (session) and then
         not Guiyom.Session.Tester.snapshot_recovery_is_pending
           (session) and then
         not session_has_display (session) and then
         Guiyom.Session.Tester.display_recovery_task_start_count (session) = 1
           and then
         session_diagnostics (session).display_teardown_generation = 1 and then
         Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
           (session) = 0,
         True,
         "Reconnect failure" & Positive'image (failure) &
         " must retain the same recovery owner.");
    end loop;

    dispatch_recovery_tick (session);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       not Guiyom.Session.Tester.display_recovery_is_active (session) and then
       Guiyom.Session.Tester.has_live_display_recovery_task (session) and then
       session_has_display (session) and then
       Guiyom.Session.Tester.display_recovery_task_start_count (session) = 1
         and then
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
         (session) = 1 and then
       Guiyom.Session.Tester.snapshot_recovery_publish_success_count
         (session) = 1 and then
       session_diagnostics (session).display_backend_crash_count = 0
         and then
       session_diagnostics (session).display_callback_failure_count = 0
         and then
       session_diagnostics (session).display_notification_failure_count = 0,
       True,
       "Repeated reconnect failures must converge without task accumulation.");

    Guiyom.Session.finalize (session);
    require_ok (Guiyom.Runtime.shutdown (runtime),
                "Repeated reconnect Runtime shutdown failed");
    require_ok (Guiyom.Runtime.finalize (runtime),
                "Repeated reconnect Runtime finalize failed");
    finalize_profile_fixture (profile_fixture);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.DRM.Tester.provider_reference_count (test_owner) = 0,
       True,
       "Repeated reconnect cleanup must restore provider ownership.");
  exception
    when others =>
      cleanup_runtime_session (session, runtime, profile_fixture);
      raise;
  end test_repeated_reconnect_failures_reuse_owner;

  procedure test_reconnect_retry_is_cancelled_by_finalize
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Display.DRM.Tester;
    runtime : aliased Guiyom.Runtime.Context;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    session : aliased Guiyom.Session.Context;
    display : access Guiyom.Display.Context'class;
  begin
    prepare_test;
    initialize_runtime_session
      (session, runtime, profile_fixture, configure_poll_failure_session_display'access);
    Guiyom.Session.Tester.set_display_startup_hook
      (session, configure_clean_session_display'access);
    display := Guiyom.Session.Widget_Bridge.get_display (session);
    if not wait_for_terminal_failure (Guiyom.Display.DRM.Context(display.all))
    then
      raise Program_Error with "DRM terminal failure was not published";
    end if;

    dispatch_session_once (session);
    Guiyom.Session.Tester.fail_display_creation_after_channels_once (session);
    dispatch_recovery_tick (session);
    if not Guiyom.Session.Tester.display_recovery_is_active (session) then
      raise Program_Error with "Reconnect retry ownership was not retained";
    end if;

    Guiyom.Session.finalize (session);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       not Guiyom.Session.Tester.display_recovery_is_active (session) and then
       not Guiyom.Session.Tester.has_live_display_recovery_task
         (session) and then
       not Guiyom.Session.Tester.snapshot_recovery_is_pending (session) and then
       not session_has_display (session) and then
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
         (session) = 0 and then
       Guiyom.Session.Tester.display_recovery_task_start_count (session) = 1
         and then
       session_diagnostics (session).display_backend_crash_count = 0
         and then
       session_diagnostics (session).display_callback_failure_count = 0
         and then
       session_diagnostics (session).display_notification_failure_count = 0,
       True,
       "Finalization must cancel reconnect retry without restoration publish.");

    require_ok (Guiyom.Runtime.shutdown (runtime),
                "Reconnect-finalize Runtime shutdown failed");
    require_ok (Guiyom.Runtime.finalize (runtime),
                "Reconnect-finalize Runtime finalize failed");
    finalize_profile_fixture (profile_fixture);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.DRM.Tester.provider_reference_count (test_owner) = 0,
       True,
       "Reconnect-finalize cleanup must restore provider ownership.");
  exception
    when others =>
      cleanup_runtime_session (session, runtime, profile_fixture);
      raise;
  end test_reconnect_retry_is_cancelled_by_finalize;

  procedure test_snapshot_publication_failure_then_finalize
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime : aliased Guiyom.Runtime.Context;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    session : aliased Guiyom.Session.Context;
    display : access Guiyom.Display.Context'class;
  begin
    prepare_test;
    initialize_runtime_session
      (session, runtime, profile_fixture, configure_poll_failure_session_display'access);
    Guiyom.Session.Tester.set_display_startup_hook
      (session, configure_clean_session_display'access);
    display := Guiyom.Session.Widget_Bridge.get_display (session);
    if not Guiyom.Display.DRM.Tester.wait_for_terminal_failure
      (Guiyom.Display.DRM.Context(display.all))
    then
      raise Program_Error with "DRM terminal failure was not published";
    end if;

    dispatch_session_once (session);
    Guiyom.Session.Tester.fail_next_snapshot_recovery_publish (session);
    dispatch_recovery_tick (session);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       not Guiyom.Session.Tester.display_recovery_is_active (session) and then
       Guiyom.Session.Tester.has_live_display_recovery_task (session) and then
       Guiyom.Session.Tester.snapshot_recovery_is_pending (session) and then
       Guiyom.Session.Tester.display_recovery_task_start_count (session) = 1
         and then
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
         (session) = 1 and then
       Guiyom.Session.Tester.snapshot_recovery_publish_success_count
         (session) = 0,
       True,
       "Failed publication must transfer ownership to one bounded retry flag.");

    Guiyom.Session.finalize (session);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       not Guiyom.Session.Tester.snapshot_recovery_is_pending (session) and then
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
         (session) = 1 and then
       Guiyom.Session.Tester.display_recovery_task_start_count (session) = 1
         and then
       session_diagnostics (session).display_backend_crash_count = 0
         and then
       session_diagnostics (session).display_callback_failure_count = 0
         and then
       session_diagnostics (session).display_notification_failure_count = 0
         and then
       not Guiyom.Session.Tester.has_live_display_recovery_task (session),
       True,
       "Finalization must cancel pending restoration without retrying it.");

    require_ok (Guiyom.Runtime.shutdown (runtime),
                "Pending snapshot Runtime shutdown failed");
    require_ok (Guiyom.Runtime.finalize (runtime),
                "Pending snapshot Runtime finalize failed");
    finalize_profile_fixture (profile_fixture);
  exception
    when others =>
      cleanup_runtime_session (session, runtime, profile_fixture);
      raise;
  end test_snapshot_publication_failure_then_finalize;

  procedure test_factory_preparation_captures_final_teardown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime : aliased Guiyom.Runtime.Context;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    session : aliased Guiyom.Session.Context;
    snapshot : Guiyom.Display.Teardown_Diagnostic_Snapshot;
  begin
    prepare_test;
    initialize_runtime_session
      (session,
       runtime,
       profile_fixture,
       configure_final_teardown_session_display'access);

    Guiyom.Session.finalize (session);
    snapshot := session_diagnostics (session).display_teardown;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       snapshot.valid and then
       not snapshot.capture_failed and then
       snapshot.teardown_completed and then
       snapshot.teardown_had_failure and then
       snapshot.shutdown_attempt_count = 1 and then
       snapshot.shutdown_failure_count = 0 and then
       not snapshot.initial_shutdown_failed and then
       snapshot.factory_shutdown_attempt_count = 1 and then
       snapshot.factory_shutdown_failure_count = 0 and then
       snapshot.native_cleanup_code = -5 and then
       snapshot.cleanup_operation_count = 18 and then
       snapshot.flip_drain_result = 0 and then
       snapshot.restore_attempted and then
       not snapshot.restore_succeeded and then
       snapshot.restore_result = -5 and then
       snapshot.unreleased_present and then
       session_diagnostics (session).display_teardown_generation = 1 and then
       session_diagnostics (session).display_backend_crash_count = 0
         and then
       session_diagnostics (session).display_callback_failure_count = 0
         and then
       session_diagnostics (session).display_notification_failure_count = 0,
       True,
       "Session must retain the sole Factory preparation result before free.");

    require_ok (Guiyom.Runtime.shutdown (runtime),
                "Final-teardown Runtime shutdown failed");
    require_ok (Guiyom.Runtime.finalize (runtime),
                "Final-teardown Runtime finalize failed");
    finalize_profile_fixture (profile_fixture);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.DRM.Tester.provider_reference_count (test_owner) = 0,
       True,
       "Final teardown must not leak provider ownership.");
  exception
    when others =>
      cleanup_runtime_session (session, runtime, profile_fixture);
      raise;
  end test_factory_preparation_captures_final_teardown;

  procedure test_default_xkb_alt_does_not_become_standard_alt
    (reporter : in out Clair.Test.Reporter.Context)
  is
    standard_known  : Interfaces.Unsigned_32;
    standard_active : Interfaces.Unsigned_32;
    model_known     : Interfaces.Unsigned_64;
    model_active    : Interfaces.Unsigned_64;
    probed : constant Boolean :=
      Guiyom.Display.DRM.Tester.probe_default_alt_modifiers_for_test
        (standard_known  => standard_known,
         standard_active => standard_active,
         model_known     => model_known,
         model_active    => model_active);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       probed,
       "DRM default XKB modifier probe must create an Alt-capable keymap.");

    Clair.Test.Assertions.assert_true
      (reporter,
       standard_known = 16#03# and then
       (standard_active and 16#04#) = 0,
       "An active XKB Mod1 must not be published as Standard Alt.");

    Clair.Test.Assertions.assert_true
      (reporter,
       model_known = 16#00FF# and then
       (model_active and 16#0008#) /= 0,
       "Default Alt must remain visible as exact real XKB Mod1 state.");
  end test_default_xkb_alt_does_not_become_standard_alt;

  procedure test_key_modifier_observation_preserves_xkb_real_model
    (reporter : in out Clair.Test.Reporter.Context)
  is
    key : constant Guiyom.Events.Key_Event :=
      Guiyom.Display.DRM.Tester.build_key_data_for_test
        (code            => 56,
         keyval          => 16#FFE9#,
         standard_known  => 16#03#,
         standard_active => 16#01#,
         model_known     => 16#00FF#,
         model_active    => 16#0009#);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       key.source_key.model_id =
         Guiyom.Events.EVDEV_SOURCE_KEY_MODEL_V1 and then
       key.source_key.value = 56,
       "DRM key source must retain the evdev model and source code.");

    Clair.Test.Assertions.assert_true
      (reporter,
       key.logical_key.model_id =
         Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1 and then
       key.logical_key.standard = Guiyom.Events.Standard_Alt and then
       key.logical_key.coverage = Guiyom.Events.Complete,
       "DRM logical Alt must remain an XKB logical observation.");

    Clair.Test.Assertions.assert_true
      (reporter,
       key.modifiers.standard_known =
         (Guiyom.Events.STANDARD_MOD_SHIFT or
          Guiyom.Events.STANDARD_MOD_CTRL) and then
       key.modifiers.standard_active =
           Guiyom.Events.STANDARD_MOD_SHIFT and then
       (key.modifiers.standard_known and
        Guiyom.Events.STANDARD_MOD_ALT) = 0 and then
       (key.modifiers.standard_active and
        Guiyom.Events.STANDARD_MOD_ALT) = 0,
       "DRM must not reinterpret active XKB Mod1 as Standard Alt state.");

    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       Integer(Guiyom.Events.XKB_MODIFIER_MODEL_V1),
       5,
       "XKB modifier schema identity must remain stable.");

    Clair.Test.Assertions.assert_true
      (reporter,
       key.modifiers.model_id = Guiyom.Events.XKB_MODIFIER_MODEL_V1 and then
       key.modifiers.model_known = 16#00FF# and then
       key.modifiers.model_active = 16#0009# and then
       key.modifiers.model_coverage = Guiyom.Events.Partial and then
       key.modifiers.state_position = Guiyom.Events.Before_Transition and then
       Guiyom.Events.is_valid (key.modifiers),
       "DRM must publish exact real XKB modifier facts before the transition.");
  end test_key_modifier_observation_preserves_xkb_real_model;

  procedure test_scanout_raster_budget
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Display.DRM.Tester;

    PACKED_SCANOUT_BYTES : constant Guiyom.Raster_Allocation_Byte_Count :=
      640 * 480 * 4;
    TWO_PACKED_SCANOUT_BYTES : constant Guiyom.Raster_Allocation_Byte_Count :=
      PACKED_SCANOUT_BYTES * 2;

    procedure exercise
      (capacity                  : Guiyom.Raster_Allocation_Byte_Count;
       buffer_size_extra        : Interfaces.Unsigned_64;
       cleanup_failure          : Cleanup_Operation;
       expect_startup           : Boolean;
       expected_running_bytes   : Guiyom.Raster_Allocation_Byte_Count;
       expected_terminal_bytes  : Guiyom.Raster_Allocation_Byte_Count;
       expected_failure_stage   : Startup_Stage)
    is
      provider : Guiyom.Display_Provider.Provider_Access;
    begin
      prepare_test;
      provider := test_provider;

      declare
        factory : constant Guiyom.Display_Factory.Factory_Access :=
          Guiyom.Display_Factory.from_provider (provider);
        control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
        control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
        control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
        event_queue      : aliased Guiyom.Events.Queue.Context;
        channels         : aliased Guiyom.Display_Channels.Bundle :=
          (control_consumer => control_consumer'unchecked_access,
           event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
        budget_fixture : aliased
          Guiyom.Display.Resource_Pool.Tester.Raster_Budget_Fixture;
        instance : Guiyom.Display_Factory.Instance_Access := null;
        budget_state : Guiyom.Raster_Allocation.Budget_Snapshot;
        lifecycle : Lifecycle_Snapshot;
        provider_acquired : Boolean := False;
        channel_ready     : Boolean := False;
        queue_ready       : Boolean := False;
        started           : Boolean := False;

        procedure cleanup
        is
          ignored : Clair.Status.Code;
          pragma unreferenced (ignored);
        begin
          if instance /= null then
            ignored := release_instance_for_test (factory, instance);
          end if;
          if channel_ready then
            Guiyom.Display_Commands.Channel.finalize
              (control_shared'unchecked_access,
               control_producer,
               control_consumer);
            channel_ready := False;
          end if;
          if queue_ready then
            ignored := Guiyom.Events.Queue.finalize (event_queue);
            queue_ready := False;
          end if;
          if provider_acquired then
            ignored := Guiyom.Display_Provider.release (provider.all);
            provider_acquired := False;
          end if;
        end cleanup;
      begin
        require_ok
          (Guiyom.Events.Queue.initialize (event_queue, 8),
           "DRM raster-budget event queue initialize failed");
        queue_ready := True;
        Guiyom.Display_Commands.Channel.initialize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        channel_ready := True;

        require_ok
          (Guiyom.Display_Provider.acquire (provider.all),
           "DRM raster-budget provider acquire failed");
        provider_acquired := True;
        require_ok
          (Guiyom.Display_Factory.create_instance (factory.all, instance),
           "DRM raster-budget instance creation failed");
        Guiyom.Display.Channel_Binding.bind
          (instance.all, channels'unchecked_access);
        Guiyom.Display.Resource_Pool.Tester.bind_raster_budget_for_test
          (instance.all, budget_fixture, capacity);
        configure_native_test
          (Guiyom.Display.DRM.Context(instance.all),
           cleanup_failure_mask =>
             (if cleanup_failure = No_Cleanup then 0
              else cleanup_mask (cleanup_failure)),
           buffer_size_extra => buffer_size_extra);

        begin
          Guiyom.Display.startup (instance.all);
          started := True;
        exception
          when Guiyom.Display.DRM.Device_Initialization_Error =>
            started := False;
        end;

        budget_state :=
          Guiyom.Display.Resource_Pool.Tester.
            raster_budget_fixture_snapshot_for_test (budget_fixture);
        lifecycle := get_lifecycle_snapshot
          (Guiyom.Display.DRM.Context(instance.all));

        if expect_startup then
          Clair.Test.Assertions.assert_true
            (reporter,
             started and then
             budget_state.reserved_bytes = expected_running_bytes and then
             budget_state.waiter_count = 0 and then
             budget_state.granted_waiter_count = 0,
             "DRM scanout startup must reserve the exact reported native bytes.");

          Guiyom.Display.shutdown (instance.all);
          budget_state :=
            Guiyom.Display.Resource_Pool.Tester.
              raster_budget_fixture_snapshot_for_test (budget_fixture);
          lifecycle := get_lifecycle_snapshot
            (Guiyom.Display.DRM.Context(instance.all));

          Clair.Test.Assertions.assert_true
            (reporter,
             budget_state.reserved_bytes = expected_terminal_bytes and then
             budget_state.waiter_count = 0 and then
             budget_state.granted_waiter_count = 0 and then
             (if cleanup_failure = No_Cleanup
              then lifecycle.unreleased_mask = 0
              else lifecycle.unreleased_mask /= 0),
             "DRM cleanup must return only certain scanout capacity: operation=" &
             Cleanup_Operation'image (cleanup_failure) &
             " reserved=" &
             Guiyom.Raster_Allocation_Byte_Count'image
               (budget_state.reserved_bytes) &
             " expected=" &
             Guiyom.Raster_Allocation_Byte_Count'image
               (expected_terminal_bytes) &
             " unreleased=" &
             Interfaces.Unsigned_64'image (lifecycle.unreleased_mask) &
             " token0=" &
             Guiyom.Raster_Allocation_Byte_Count'image
               (scanout_raster_reserved_bytes_for_test
                  (Guiyom.Display.DRM.Context(instance.all), 0)) &
             " token1=" &
             Guiyom.Raster_Allocation_Byte_Count'image
               (scanout_raster_reserved_bytes_for_test
                  (Guiyom.Display.DRM.Context(instance.all), 1)));
        else
          Clair.Test.Assertions.assert_true
            (reporter,
             not started and then
             lifecycle.primary_failure_stage = expected_failure_stage and then
             lifecycle.primary_failure_code /= 0 and then
             lifecycle.unreleased_mask = 0 and then
             budget_state.reserved_bytes = expected_terminal_bytes and then
             budget_state.waiter_count = 0 and then
             budget_state.granted_waiter_count = 0 and then
             not has_native_context (Guiyom.Display.DRM.Context(instance.all)),
             "A final DRM size beyond provisional capacity must roll native and budget ownership back exactly.");
        end if;

        require_ok
          (release_instance_for_test (factory, instance),
           "DRM raster-budget instance release failed");
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        channel_ready := False;
        require_ok
          (Guiyom.Events.Queue.finalize (event_queue),
           "DRM raster-budget event queue finalize failed");
        queue_ready := False;
        require_ok
          (Guiyom.Display_Provider.release (provider.all),
           "DRM raster-budget provider release failed");
        provider_acquired := False;
      exception
        when others =>
          cleanup;
          raise;
      end;
    end exercise;
  begin
    exercise
      (capacity                 => TWO_PACKED_SCANOUT_BYTES,
       buffer_size_extra       => 0,
       cleanup_failure         => No_Cleanup,
       expect_startup          => True,
       expected_running_bytes  => TWO_PACKED_SCANOUT_BYTES,
       expected_terminal_bytes => 0,
       expected_failure_stage  => No_Stage);

    exercise
      (capacity                 => 3_028_800,
       buffer_size_extra       => 400_000,
       cleanup_failure         => No_Cleanup,
       expect_startup          => False,
       expected_running_bytes  => 0,
       expected_terminal_bytes => 0,
       expected_failure_stage  => Buffer_1);

    exercise
      (capacity                 => TWO_PACKED_SCANOUT_BYTES,
       buffer_size_extra       => 0,
       cleanup_failure         => Buffer_1_Destroy,
       expect_startup          => True,
       expected_running_bytes  => TWO_PACKED_SCANOUT_BYTES,
       expected_terminal_bytes => PACKED_SCANOUT_BYTES,
       expected_failure_stage  => No_Stage);
  end test_scanout_raster_budget;

  procedure test_window_capabilities_default_false
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display : Guiyom.Display.DRM.Context;
    capabilities : constant Guiyom.Display.Native_Window_Capabilities :=
      display.get_native_window_capabilities;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       not capabilities.absolute_position_request and then
       not capabilities.undecorated_creation and then
       not capabilities.non_activating_auxiliary_creation and then
       not capabilities.active_focus_request and then
       not capabilities.client_size_request and then
       not capabilities.size_limits and then
       not capabilities.resizable_control,
       "DRM must inherit the false-by-default native Window capability matrix.");
  end test_window_capabilities_default_false;

  procedure test_pointer_modifier_snapshots
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Events.Event_Type;
    use type Guiyom.Window_Handle;

    event_queue : aliased Guiyom.Events.Queue.Context;
    consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => consumer'unchecked_access,
       event_queue => event_queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.DRM.Context;
    window : constant Guiyom.Window_Handle := 16#0000_0001_0000_0001#;
    event : Guiyom.Events.Event;
    status : Clair.Status.Code;
    found : Boolean;
    probed : Boolean;
    queue_ready : Boolean := False;

    procedure cleanup is
      ignored : Clair.Status.Code;
    begin
      if queue_ready then
        ignored := Guiyom.Events.Queue.finalize (event_queue);
        queue_ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Channel_Binding.bind (display, channels'unchecked_access);
    status := Guiyom.Events.Queue.initialize (event_queue, capacity => 1);
    queue_ready := status = Clair.Status.OK;
    Clair.Test.Assertions.assert_true
      (reporter, queue_ready, "DRM modifier snapshot queue must initialize.");
    if not queue_ready then
      return;
    end if;

    for phase in Interfaces.C.int range 0 .. 5 loop
      for pressed in Boolean loop
        probed := Guiyom.Display.DRM.Tester.probe_pointer_modifiers_for_test
          (display, window, phase, pressed);
        status := Guiyom.Events.Queue.dequeue (event_queue, event, found);
        Clair.Test.Assertions.assert_true
          (reporter, probed and then status = Clair.Status.OK and then
           found and then
           event.kind = (if pressed then Guiyom.Events.Mouse_Button_Press
                         else Guiyom.Events.Mouse_Button_Release) and then
           event.window_id = window and then event.timestamp = 45,
           "DRM button ingress must preserve both transition directions.");
        if found and then event.kind in
          Guiyom.Events.Mouse_Button_Press .. Guiyom.Events.Mouse_Button_Release
        then
          Clair.Test.Assertions.assert_true
            (reporter, Guiyom.Events.is_valid (event.button.modifiers) and then
             event.button.modifiers.state_position =
               Guiyom.Events.Relation_Unspecified,
             "DRM callback-local state must not claim historical timing.");
          if phase = 2 or else phase = 3 then
            Clair.Test.Assertions.assert_true
              (reporter,
               event.button.modifiers.model_id =
                 Guiyom.Events.XKB_MODIFIER_MODEL_V1 and then
               event.button.modifiers.model_coverage = Guiyom.Events.Partial and then
               event.button.modifiers.standard_known = 16#03# and then
               event.button.modifiers.model_known = 16#00FF# and then
               event.button.modifiers.standard_active =
                 (if phase = 3 then 1 else 0) and then
               event.button.modifiers.model_active =
                 (if phase = 3 then 1 else 0),
               "DRM copied snapshot must survive later XKB change/teardown.");
          else
            Clair.Test.Assertions.assert_true
              (reporter,
               event.button.modifiers.model_id = Guiyom.Events.NO_INPUT_MODEL and then
               event.button.modifiers.model_coverage = Guiyom.Events.Unavailable and then
               event.button.modifiers.standard_known = 0 and then
               event.button.modifiers.standard_active = 0 and then
               event.button.modifiers.model_known = 0 and then
               event.button.modifiers.model_active = 0,
               "DRM absent or lost XKB authority must remain unavailable.");
          end if;
        end if;
      end loop;
    end loop;
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_pointer_modifier_snapshots;

  procedure test_reverse_tab_key_projection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    key : Guiyom.Events.Key_Event;
    symbols : constant array (1 .. 2) of Interfaces.Unsigned_32 :=
      [16#FF09#, 16#FE20#];
  begin
    for symbol of symbols loop
      key := Guiyom.Display.DRM.Tester.build_key_data_for_test
        (code => 15, keyval => symbol, standard_known => 16#03#,
         standard_active => 1, model_known => 16#FF#, model_active => 1);
      Clair.Test.Assertions.assert_true
        (reporter,
         key.logical_key.standard = Guiyom.Events.Standard_Tab and then
         key.logical_key.value =
           Guiyom.Events.Input_Model_Value(symbol) and then
         key.logical_key.coverage = Guiyom.Events.Complete and then
         key.source_key.value = 15 and then
         key.modifiers.standard_known = 3 and then
         key.modifiers.standard_active =
           Guiyom.Events.STANDARD_MOD_SHIFT and then
         key.modifiers.model_known = 16#FF# and then
         key.modifiers.model_active = 1,
         "DRM preserves Tab alias provenance and observed Shift authority.");
    end loop;
  end test_reverse_tab_key_projection;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "DRM reverse Tab logical projection",
       test_reverse_tab_key_projection'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "DRM pointer modifier snapshots preserve validity and copied facts",
       test_pointer_modifier_snapshots'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "DRM Window capabilities default to unsupported",
       test_window_capabilities_default_false'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "DRM default XKB Alt does not alias Standard Alt state",
       test_default_xkb_alt_does_not_become_standard_alt'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "DRM key modifiers preserve exact XKB real-model facts",
       test_key_modifier_observation_preserves_xkb_real_model'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "DRM display provider publishes stable capability metadata",
       test_identity_and_capabilities'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "DRM display provider owns a reference-counted lifecycle",
       test_reference_counted_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "DRM display instances remain bound to their creating Provider",
       test_instance_owner_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "DRM startup stages roll back acquired ownership in reverse order",
       test_stage_specific_startup_rollback'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "DRM scanout buffers share exact Runtime raster budget ownership",
       test_scanout_raster_budget'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "DRM cleanup faults remain observable after deterministic teardown",
       test_cleanup_fault_diagnostics'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "DRM primary startup failure survives cleanup failures",
       test_primary_failure_survives_cleanup_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "DRM failed startup permits retry and idempotent shutdown",
       test_failed_startup_retry_and_factory_destroy'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "DRM fatal failure persists without Window or queue delivery",
       test_fatal_failure_is_sticky_without_window_or_queue_delivery'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "DRM task and callback diagnostics remain distinct",
       test_task_callback_and_notification_diagnostics_are_distinct'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Runtime finalize preserves DRM teardown diagnostics",
       test_runtime_finalize_preserves_teardown_diagnostics'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "DRM reconnect preserves previous generation teardown diagnostics",
       test_reconnect_preserves_previous_generation_teardown'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Recovery task allocation failure remains retryable",
       test_recovery_task_allocation_failure_is_retryable'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Recovery task start failure remains retryable",
       test_recovery_task_start_failure_is_retryable'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Terminated recovery task is not treated as an owner",
       test_terminated_recovery_task_is_not_an_owner'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Pending DRM fatal state does not start recovery during finalize",
       test_pending_fatal_does_not_start_during_finalize'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Recovery restoration serializes Session finalization",
       test_recovery_restoration_serializes_finalization'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Transient reconnect failure retries on the next Recovery Tick",
       test_reconnect_failure_retries_on_next_tick'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Repeated reconnect failures reuse one recovery owner",
       test_repeated_reconnect_failures_reuse_owner'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Finalization cancels pending reconnect retry ownership",
       test_reconnect_retry_is_cancelled_by_finalize'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Snapshot publication failure is cancelled by finalization",
       test_snapshot_publication_failure_then_finalize'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Sole Factory preparation captures final diagnostics before release",
       test_factory_preparation_captures_final_teardown'access);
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

end Tests.Display_DRM_Provider;

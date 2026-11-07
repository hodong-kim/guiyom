-- ============================================================================
-- tests-backend_neutral_contracts.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Commands;
with Guiyom.Display.Command_Execution;
with Ada.Exceptions;
with Ada.Strings.Unbounded;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display;
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Display_Factory;
with Guiyom.Display_Provider;
with Guiyom.Display.Reference_Provider;
with Guiyom.Protocol.Window_Control;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Runtime;
with Guiyom.Session;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.Tester;
with Interfaces;
with System;
with System.Storage_Elements;

package body Tests.Backend_Neutral_Contracts is

  use type Guiyom.Window_Size_Control_Revision;
  use type Clair.Status.Code;
  use type Guiyom.Display_Factory.Factory_Access;
  use type Guiyom.Display_Factory.Instance_Access;
  use type Guiyom.Display_Provider.Provider_Access;
  use type Guiyom.Display_Commands.Command_Access;
  use type Guiyom.Display_Commands.Kind;
  use type Guiyom.Rendering_Profile.Profile_Access;
  use type Guiyom.Runtime.Generation;
  use type Guiyom.Runtime.State;
  use type Guiyom.Window_Handle;
  use type Guiyom.Window_Identity;
  use type Interfaces.Unsigned_64;

  POLL_DELAY         : constant Duration := 0.001;
  POLL_LIMIT         : constant Positive := 2_000;
  PENDING_POLL_LIMIT : constant Positive := 50;

  finalize_started   : Boolean := False with atomic;
  finalize_completed : Boolean := False with atomic;
  finalize_failed    : Boolean := False with atomic;

  startup_hook_entered : Boolean := False with atomic;
  startup_hook_release : Boolean := False with atomic;
  initialize_completed : Boolean := False with atomic;
  initialize_failed    : Boolean := False with atomic;

  subtype Probe_Id is Positive range 1 .. 2;

  function make_probe
    (id : Probe_Id) return Guiyom.Display_Commands.Command_Access is
  begin
    return new Guiyom.Display_Commands.Command'
      (kind  => Guiyom.Display_Commands.Request_Focus,
       focus =>
         (handle    => Guiyom.NULL_WINDOW_HANDLE,
          timestamp => Long_Long_Integer(id)));
  end make_probe;

  function command_probe_id
    (command : Guiyom.Display_Commands.Command_Access) return Probe_Id is
  begin
    if command = null or else
       command.kind /= Guiyom.Display_Commands.Request_Focus
    then
      raise Program_Error with "backend-neutral fixture acquired wrong kind";
    end if;
    return Probe_Id(command.focus.timestamp);
  end command_probe_id;

  test_owner : Guiyom.Display.Reference_Provider.Provider_Owner;
  test_profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
  test_profile_ready   : Boolean := False;

  function test_profile return Guiyom.Rendering_Profile.Profile_Access
  is
    status : Clair.Status.Code;
  begin
    if not test_profile_ready then
      status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
        (test_profile_fixture);
      if status /= Clair.Status.OK then
        raise Program_Error with "Skia Profile Owner creation failed";
      end if;
      test_profile_ready := True;
    end if;

    return Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile
      (test_profile_fixture);
  end test_profile;

  function test_provider return Guiyom.Display_Provider.Provider_Access
  is
    provider : Guiyom.Display_Provider.Provider_Access :=
      Guiyom.Display.Reference_Provider.get_provider (test_owner);
    status : Clair.Status.Code;
  begin
    if provider /= null then
      return provider;
    end if;

    status :=
      Guiyom.Display.Reference_Provider.create_provider (test_owner);
    if status /= Clair.Status.OK then
      raise Program_Error with "Reference Provider Owner creation failed";
    end if;

    provider :=
      Guiyom.Display.Reference_Provider.get_provider (test_owner);
    return provider;
  end test_provider;

  procedure prepare_test is
  begin
    if test_provider = null then
      raise Program_Error with "Reference Provider Owner publication failed";
    end if;
    if test_profile = null then
      raise Program_Error with "Skia Profile Owner publication failed";
    end if;

    Guiyom.Display.Reference_Provider.reset_diagnostics (test_owner);
  end prepare_test;

  procedure finish_tests
  is
    status : Clair.Status.Code;
  begin
    if test_profile_ready then
      status := Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
        (test_profile_fixture);
      if status /= Clair.Status.OK then
        raise Program_Error with "Skia Profile Owner destruction failed";
      end if;
      test_profile_ready := False;
    end if;

    if Guiyom.Display.Reference_Provider.get_provider (test_owner) /= null then
      status := Guiyom.Display.Reference_Provider.destroy_provider (test_owner);
      if status /= Clair.Status.OK then
        raise Program_Error with "Reference Provider Owner destruction failed";
      end if;
    end if;
  end finish_tests;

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

  function slot_of (handle : Guiyom.Window_Handle) return Natural is
  begin
    return Natural(Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#);
  end slot_of;

  function generation_of (handle : Guiyom.Window_Handle) return Natural is
  begin
    return Natural
      (Interfaces.Shift_Right (Interfaces.Unsigned_64(handle), 32));
  end generation_of;

  procedure prepare_resource
    (display       : not null access Guiyom.Display.Context'class;
     owner         : Guiyom.Window_Identity;
     width         : Integer;
     height        : Integer;
     handle        : out Guiyom.Window_Handle)
  is
    lease : Guiyom.Display.Resource_Lease;
  begin
    handle := display.allocate_handle (owner);
    display.acquire_resource_lease (handle, lease);

    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with "reference resource allocation failed";
    end if;

    Guiyom.Display.set_native_handle
      (lease, System'to_address
        (System.Storage_Elements.Integer_Address
           (slot_of (handle) + 16#1000#)));
    Guiyom.Display.set_device_context
      (lease, System'to_address
        (System.Storage_Elements.Integer_Address
           (slot_of (handle) + 16#2000#)));
    Guiyom.Display.set_native_size (lease, width, height);
    Guiyom.Display.release (lease);
  end prepare_resource;

  -- Effect-dependent fixtures must obtain completion from the real Reference
  -- executor. Pool-only ownership fixtures deliberately remain Not_Attempted.
  procedure complete_resource_on_executor
    (session : in out Guiyom.Session.Context;
     display : not null access Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle;
     size : Guiyom.Size)
  is
    use type Guiyom.Display.Native_Creation_State;
    observed : Guiyom.Display.Resource_Lease;
    ready : Boolean := False;
  begin
    Guiyom.Session.Widget_Bridge.append_command
      (session, new Guiyom.Display_Commands.Command'
        (kind => Guiyom.Display_Commands.Create_Window,
         create_window =>
           (handle => handle, initial_client_size => size,
            title => Ada.Strings.Unbounded.to_unbounded_string
              ("Backend-neutral effect fixture"), others => <>)));
    Guiyom.Session.Tester.publish_control_commands_for_test (session);
    for pass in 1 .. POLL_LIMIT loop
      display.acquire_resource_lease (handle, observed);
      if Guiyom.Display.is_valid (observed) then
        ready := Guiyom.Display.creation_state (observed) =
          Guiyom.Display.Creation_Completed;
        Guiyom.Display.release (observed);
      end if;
      exit when ready;
      delay POLL_DELAY;
    end loop;
    if not ready then
      raise Program_Error with "Fixture native creation did not complete";
    end if;
    -- The completion fact precedes event flush. Rendezvous establishes return
    -- of the complete create command before test-side observations/effects.
    Guiyom.Display.Reference_Provider.pause_control_processing (display.all);
    Guiyom.Display.Reference_Provider.resume_control_processing (display.all);
  exception
    when others =>
      if Guiyom.Display.is_valid (observed) then
        Guiyom.Display.release (observed);
      end if;
      raise;
  end complete_resource_on_executor;

  procedure finish_session (session : in out Guiyom.Session.Context) is
  begin
    Guiyom.Session.finalize (session);
  exception
    when others =>
      null;
  end finish_session;

  procedure finish_runtime (runtime : aliased in out Guiyom.Runtime.Context)
  is
    status : Clair.Status.Code;
  begin
    if Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Ready then
      status := Guiyom.Runtime.shutdown (runtime);
      if status /= Clair.Status.OK then
        raise Program_Error with "reference Runtime shutdown failed";
      end if;
    end if;

    if Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Closing and then
       Guiyom.Runtime.get_active_session_count (runtime) = 0
    then
      status := Guiyom.Runtime.finalize (runtime);
      if status /= Clair.Status.OK then
        raise Program_Error with "reference Runtime finalize failed";
      end if;
    end if;
  end finish_runtime;

  procedure initialize_runtime
    (runtime : in out Guiyom.Runtime.Context;
     config  : Guiyom.Runtime.Configuration :=
       Guiyom.Runtime.DEFAULT_CONFIGURATION)
  is
    status : constant Clair.Status.Code :=
      Guiyom.Runtime.initialize
        (runtime,
         test_provider,
         test_profile,
         config);
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with "reference Runtime initialization failed";
    end if;
  end initialize_runtime;

  function wait_for_execution_lease
    (display : not null access Guiyom.Display.Context'class) return Boolean is
  begin
    for attempt in 1 .. POLL_LIMIT loop
      if Guiyom.Display.Reference_Provider.execution_lease_entered
           (display.all)
      then
        return True;
      end if;

      delay POLL_DELAY;
    end loop;

    return False;
  end wait_for_execution_lease;

  function wait_for_finalize_started return Boolean is
  begin
    for attempt in 1 .. POLL_LIMIT loop
      if finalize_started then
        return True;
      end if;

      delay POLL_DELAY;
    end loop;

    return False;
  end wait_for_finalize_started;

  function wait_for_finalize_completed return Boolean is
  begin
    for attempt in 1 .. POLL_LIMIT loop
      if finalize_completed then
        return True;
      end if;

      delay POLL_DELAY;
    end loop;

    return False;
  end wait_for_finalize_completed;

  function finalize_remained_pending return Boolean is
  begin
    for attempt in 1 .. PENDING_POLL_LIMIT loop
      if finalize_completed then
        return False;
      end if;

      delay POLL_DELAY;
    end loop;

    return True;
  end finalize_remained_pending;

  task type Finalize_Worker
    (session : Guiyom.Session.Context_Access)
  is
    entry start;
  end Finalize_Worker;

  task body Finalize_Worker is
  begin
    accept start;
    finalize_started := True;

    begin
      Guiyom.Session.finalize (session.all);
    exception
      when others =>
        finalize_failed := True;
    end;

    finalize_completed := True;
  end Finalize_Worker;

  procedure pause_display_startup
    (display : in out Guiyom.Display.Context'class)
  is
    pragma unreferenced (display);
  begin
    startup_hook_entered := True;
    while not startup_hook_release loop
      delay POLL_DELAY;
    end loop;
  end pause_display_startup;

  task type Initialize_Worker
    (session : access Guiyom.Session.Context;
     runtime : access Guiyom.Runtime.Context)
  is
    entry start;
  end Initialize_Worker;

  task body Initialize_Worker is
  begin
    accept start;

    begin
      Guiyom.Session.initialize (session.all, runtime.all);
    exception
      when others =>
        initialize_failed := True;
    end;

    initialize_completed := True;
  end Initialize_Worker;

  function wait_for_startup_hook return Boolean is
  begin
    for attempt in 1 .. POLL_LIMIT loop
      if startup_hook_entered then
        return True;
      end if;
      delay POLL_DELAY;
    end loop;

    return False;
  end wait_for_startup_hook;

  function wait_for_initialize_completed return Boolean is
  begin
    for attempt in 1 .. POLL_LIMIT loop
      if initialize_completed then
        return True;
      end if;
      delay POLL_DELAY;
    end loop;

    return False;
  end wait_for_initialize_completed;

  function wait_for_control_ingress_closed
    (session : Guiyom.Session.Context) return Boolean
  is
  begin
    for attempt in 1 .. POLL_LIMIT loop
      if not Guiyom.Session.Tester.control_ingress_is_open_for_test (session)
      then
        return True;
      end if;
      delay POLL_DELAY;
    end loop;

    return False;
  end wait_for_control_ingress_closed;

  procedure test_explicit_provider_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner_b : Guiyom.Display.Reference_Provider.Provider_Owner;
    provider_a : Guiyom.Display_Provider.Provider_Access := null;
    provider_b : Guiyom.Display_Provider.Provider_Access := null;
    factory_a : Guiyom.Display_Factory.Factory_Access := null;
    factory_b : Guiyom.Display_Factory.Factory_Access := null;
    instance_a : Guiyom.Display_Factory.Instance_Access := null;
    instance_b : Guiyom.Display_Factory.Instance_Access := null;
    provider_a_acquired : Boolean := False;
    provider_b_acquired : Boolean := False;
    diag_a : Guiyom.Display.Reference_Provider.Diagnostic_Snapshot;
    diag_b : Guiyom.Display.Reference_Provider.Diagnostic_Snapshot;
  begin
    prepare_test;
    provider_a := test_provider;
    factory_a  := Guiyom.Display_Factory.from_provider (provider_a);

    assert_status
      (reporter,
       Guiyom.Display.Reference_Provider.create_provider (test_owner),
       Clair.Status.INVALID_STATE,
       "An initialized Reference Provider Owner must reject creation.");
    assert_status
      (reporter,
       Guiyom.Display.Reference_Provider.create_provider (owner_b),
       Clair.Status.OK,
       "A second Reference Provider Owner must be creatable.");
    assert_status
      (reporter,
       Guiyom.Display.Reference_Provider.create_provider (owner_b),
       Clair.Status.INVALID_STATE,
       "A second initialized Owner must reject duplicate creation.");

    provider_b :=
      Guiyom.Display.Reference_Provider.get_provider (owner_b);
    factory_b := Guiyom.Display_Factory.from_provider (provider_b);
    Guiyom.Display.Reference_Provider.reset_diagnostics (owner_b);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       provider_a /= provider_b and then
       factory_a /= null and then factory_b /= null,
       True,
       "Distinct Reference Owners must publish distinct Provider objects.");

    assert_status
      (reporter,
       Guiyom.Display_Provider.acquire (provider_a.all),
       Clair.Status.OK,
       "The primary Reference Provider must acquire.");
    provider_a_acquired := True;
    assert_status
      (reporter,
       Guiyom.Display_Provider.acquire (provider_b.all),
       Clair.Status.OK,
       "The secondary Reference Provider must acquire.");
    provider_b_acquired := True;

    Guiyom.Display.Reference_Provider.fail_next
      (owner_b,
       Guiyom.Display.Reference_Provider.Create_Before_Allocation);
    assert_status
      (reporter,
       Guiyom.Display_Factory.create_instance
         (factory_a.all, instance_a),
       Clair.Status.OK,
       "Failure injection for one Owner must not affect another Owner.");
    assert_status
      (reporter,
       Guiyom.Display_Factory.create_instance
         (factory_b.all, instance_b),
       Clair.Status.INTERNAL_ERROR,
       "Failure injection must remain local to the selected Owner.");
    assert_status
      (reporter,
       Guiyom.Display_Factory.create_instance
         (factory_b.all, instance_b),
       Clair.Status.OK,
       "The secondary Owner must create after consuming its failure.");

    diag_a := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    diag_b := Guiyom.Display.Reference_Provider.diagnostics (owner_b);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       instance_a /= null and then instance_b /= null and then
       diag_a.create_attempts = 1 and then
       diag_a.create_successes = 1 and then
       diag_b.create_attempts = 2 and then
       diag_b.create_successes = 1,
       True,
       "Owner-local diagnostics must preserve independent create results.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.Reference_Provider.instance_identity
         (instance_a.all) = 1 and then
       Guiyom.Display.Reference_Provider.instance_identity
         (instance_b.all) = 1,
       True,
       "Each Reference Owner must allocate instance identities independently.");

    assert_status
      (reporter,
       Guiyom.Display.Reference_Provider.destroy_provider (test_owner),
       Clair.Status.INVALID_STATE,
       "An active Reference Provider Owner must reject destruction.");
    assert_status
      (reporter,
       release_instance_for_test (factory_b, instance_a),
       Clair.Status.INVALID_ARGUMENT,
       "A Reference Factory must reject another Owner's instance.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       instance_a /= null,
       True,
       "Foreign Factory rejection must preserve instance ownership.");

    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider_a.all),
       Clair.Status.INVALID_STATE,
       "The last Provider reference must not release a live instance.");
    assert_status
      (reporter,
       release_instance_for_test (factory_a, instance_a),
       Clair.Status.OK,
       "The creating Factory must destroy its Reference instance.");
    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider_a.all),
       Clair.Status.OK,
       "The primary Provider must release after instance destruction.");
    provider_a_acquired := False;
    assert_status
      (reporter,
       release_instance_for_test (factory_b, instance_b),
       Clair.Status.OK,
       "The secondary Factory must destroy its Reference instance.");
    assert_status
      (reporter,
       Guiyom.Display_Provider.release (provider_b.all),
       Clair.Status.OK,
       "The secondary Provider must release.");
    provider_b_acquired := False;

    assert_status
      (reporter,
       Guiyom.Display.Reference_Provider.destroy_provider (owner_b),
       Clair.Status.OK,
       "An idle secondary Reference Owner must be destroyable.");
    assert_status
      (reporter,
       Guiyom.Display.Reference_Provider.destroy_provider (owner_b),
       Clair.Status.CONTRACT_VIOLATION,
       "A Reference Provider Owner must reject duplicate destruction.");
  exception
    when others =>
      if instance_a /= null and then factory_a /= null then
        declare
          ignored : constant Clair.Status.Code :=
            release_instance_for_test (factory_a, instance_a);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      if instance_b /= null and then factory_b /= null then
        declare
          ignored : constant Clair.Status.Code :=
            release_instance_for_test (factory_b, instance_b);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      if provider_a_acquired and then provider_a /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Display_Provider.release (provider_a.all);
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
      if Guiyom.Display.Reference_Provider.get_provider (owner_b) /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Display.Reference_Provider.destroy_provider (owner_b);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      raise;
  end test_explicit_provider_ownership;

  procedure test_runtime_provider_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime      : aliased Guiyom.Runtime.Context;
    generation_1 : Guiyom.Runtime.Generation;
    generation_2 : Guiyom.Runtime.Generation;
    factory      : Guiyom.Display_Factory.Factory_Access;
    instance     : Guiyom.Display_Factory.Instance_Access := null;
    status       : Clair.Status.Code;
    diag         : Guiyom.Display.Reference_Provider.Diagnostic_Snapshot;
  begin
    prepare_test;
    factory := Guiyom.Display_Factory.from_provider (test_provider);
    Clair.Test.Assertions.assert_true
      (reporter, factory /= null,
       "The reference provider must expose the existing factory interface.");
    status := Guiyom.Display_Factory.create_instance
      (factory.all, instance);
    assert_status
      (reporter, status, Clair.Status.INVALID_STATE,
       "A display instance must not be created before provider acquire.");
    Clair.Test.Assertions.assert_true
      (reporter, instance = null,
       "Rejected pre-acquire creation must not publish an instance.");

    initialize_runtime (runtime);
    generation_1 := Guiyom.Runtime.get_generation (runtime);
    diag         := Guiyom.Display.Reference_Provider.diagnostics (test_owner);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Ready,
       "Reference Runtime must publish Ready after provider acquisition.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_acquire_calls, 1,
       "Runtime initialization must acquire the display provider once.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_references, 1,
       "One Runtime must own one provider reference.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.global_initializations, 1,
       "The first Runtime must initialize provider-global state once.");

    assert_status
      (reporter, Guiyom.Runtime.shutdown (runtime), Clair.Status.OK,
       "Reference Runtime shutdown must enter Closing.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Closing,
       "Runtime shutdown must publish the Closing state.");
    assert_status
      (reporter, Guiyom.Runtime.finalize (runtime), Clair.Status.OK,
       "Reference Runtime finalize must release an idle provider.");

    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_release_calls, 1,
       "Runtime finalize must release the display provider once.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_references, 0,
       "Provider references must return to zero.");
    Clair.Test.Assertions.assert_true
      (reporter,
       diag.last_release_sequence > diag.last_acquire_sequence,
       "Provider release must occur after acquisition.");

    initialize_runtime (runtime);
    generation_2 := Guiyom.Runtime.get_generation (runtime);
    Clair.Test.Assertions.assert_true
      (reporter, generation_2 > generation_1,
       "Runtime reinitialization must publish a newer generation.");
    finish_runtime (runtime);

    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_acquire_calls, 2,
       "Each Runtime generation must acquire exactly once.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_release_calls, 2,
       "Each Runtime generation must release exactly once.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.global_initializations, 2,
       "Each zero-to-one provider transition must initialize once.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.global_finalizations, 2,
       "Each one-to-zero provider transition must finalize once.");
  exception
    when others =>
      finish_runtime (runtime);
      raise;
  end test_runtime_provider_lifecycle;

  procedure test_runtime_raster_budget_reaches_display
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    display : access Guiyom.Display.Context'class;
    config  : constant Guiyom.Runtime.Configuration :=
      (raster_allocation_byte_budget => 83_886_080);
  begin
    prepare_test;
    initialize_runtime (runtime, config);
    Guiyom.Session.initialize (session, runtime);
    display := Guiyom.Session.Widget_Bridge.get_display (session);

    Clair.Test.Assertions.assert_true
      (reporter,
       display /= null and then
       Guiyom.Display.Resource_Pool.Tester
         .raster_allocation_byte_budget_for_test (display.all) =
         config.raster_allocation_byte_budget,
       "Session must bind the exact Runtime-generation raster budget before startup.");

    finish_session (session);
    finish_runtime (runtime);
  exception
    when others =>
      finish_session (session);
      finish_runtime (runtime);
      raise;
  end test_runtime_raster_budget_reaches_display;

  procedure test_session_instance_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    diag    : Guiyom.Display.Reference_Provider.Diagnostic_Snapshot;
    display : access Guiyom.Display.Context'class;
    handle  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    lease   : Guiyom.Display.Resource_Lease;
    display_unavailable : Boolean := False;
    renderer_factory_exercised : Boolean := False;
    repeated_finalize_rejected : Boolean := False;
  begin
    prepare_test;
    initialize_runtime (runtime);
    Guiyom.Session.initialize (session, runtime);

    display := Guiyom.Session.Widget_Bridge.get_display (session);
    prepare_resource
      (display, Guiyom.Window_Identity(16#A001#), 64, 48, handle);
    display.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "Runtime-selected renderer factory test requires a valid lease";
    end if;

    begin
      Guiyom.Display.create_renderer (lease, 64, 48);
      Guiyom.Display.free_renderer (lease);
      renderer_factory_exercised := True;
    exception
      when others =>
        Guiyom.Display.release (lease);
        raise;
    end;
    Guiyom.Display.release (lease);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       renderer_factory_exercised,
       True,
       "A Runtime-selected graphics provider must supply resource renderers.");

    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Runtime.get_active_session_count (runtime), 1,
       "An initialized Session must own one Runtime lease.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.create_attempts, 1,
       "Session initialization must attempt one factory creation.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.create_successes, 1,
       "Session initialization must create one display instance.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.startup_count, 1,
       "Session initialization must start the display instance once.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.worker_start_count, 1,
       "Reference display startup must start one managed worker.");

    Clair.Test.Assertions.assert_true
      (reporter,
       diag.last_acquire_sequence < diag.last_create_sequence and then
       diag.last_create_sequence < diag.last_startup_sequence,
       "Provider acquire, instance create, and startup must be ordered.");

    Guiyom.Session.finalize (session);
    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);

    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Runtime.get_active_session_count (runtime), 0,
       "Session finalization must return its Runtime lease.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.destroy_count, 1,
       "Session finalization must destroy its display instance once.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.shutdown_count, 1,
       "Factory destruction must shut down the instance once.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.worker_stop_count, 1,
       "Display shutdown must join its managed worker.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_release_calls, 0,
       "Session finalization must not release the Runtime provider.");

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

    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.destroy_count, 1,
       "Rejected repeated Session finalization must not destroy twice.");
    begin
      declare
        unexpected : constant access Guiyom.Display.Context'class :=
          Guiyom.Session.Widget_Bridge.get_display (session);
        pragma unreferenced (unexpected);
      begin
        null;
      end;
    exception
      when Program_Error =>
        display_unavailable := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, display_unavailable,
       "A finalized Session must not expose a display instance.");

    finish_runtime (runtime);
    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_release_calls, 1,
       "Runtime finalization must release the provider after Sessions.");
    Clair.Test.Assertions.assert_true
      (reporter,
       diag.last_destroy_sequence < diag.last_release_sequence,
       "Instance destruction must precede provider release.");
  exception
    when others =>
      finish_session (session);
      finish_runtime (runtime);
      raise;
  end test_session_instance_lifecycle;

  procedure test_two_sessions_one_runtime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime   : aliased Guiyom.Runtime.Context;
    session_a : aliased Guiyom.Session.Context;
    session_b : aliased Guiyom.Session.Context;
    display_a : access Guiyom.Display.Context'class;
    display_b : access Guiyom.Display.Context'class;
    handle_b  : Guiyom.Window_Handle;
    diag      : Guiyom.Display.Reference_Provider.Diagnostic_Snapshot;
  begin
    prepare_test;
    initialize_runtime (runtime);
    Guiyom.Session.initialize (session_a, runtime);
    Guiyom.Session.initialize (session_b, runtime);
    display_a := Guiyom.Session.Widget_Bridge.get_display (session_a);
    display_b := Guiyom.Session.Widget_Bridge.get_display (session_b);

    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Runtime.get_active_session_count (runtime), 2,
       "Two Sessions must hold two Runtime leases.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Reference_Provider.instance_identity (display_a.all) /=
         Guiyom.Display.Reference_Provider.instance_identity (display_b.all),
       "Each Session must own a distinct display instance.");

    Guiyom.Session.finalize (session_a);
    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Runtime.get_active_session_count (runtime), 1,
       "Finalizing one Session must preserve the other lease.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.destroy_count, 1,
       "Finalizing Session A must destroy only instance A.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.live_instances, 1,
       "Session B instance must remain live.");

    prepare_resource
      (display_b, Guiyom.Window_Identity(16#B001#), 320, 240, handle_b);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, display_b.get_native_width (handle_b), 320,
       "Session B resource operations must survive Session A teardown.");

    Guiyom.Session.finalize (session_b);
    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.destroy_count, 2,
       "Each Session instance must be destroyed exactly once.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_release_calls, 0,
       "The Runtime must retain its provider after both Sessions stop.");

    finish_runtime (runtime);
    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_release_calls, 1,
       "The owning Runtime must release the shared provider once.");
  exception
    when others =>
      finish_session (session_a);
      finish_session (session_b);
      finish_runtime (runtime);
      raise;
  end test_two_sessions_one_runtime;

  procedure test_two_runtimes_share_provider
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime_a : aliased Guiyom.Runtime.Context;
    runtime_b : aliased Guiyom.Runtime.Context;
    session_a : aliased Guiyom.Session.Context;
    session_b : aliased Guiyom.Session.Context;
    display_a : access Guiyom.Display.Context'class;
    display_b : access Guiyom.Display.Context'class;
    handle_b  : Guiyom.Window_Handle;
    diag      : Guiyom.Display.Reference_Provider.Diagnostic_Snapshot;
  begin
    prepare_test;
    initialize_runtime (runtime_a);
    initialize_runtime (runtime_b);
    Guiyom.Session.initialize (session_a, runtime_a);
    Guiyom.Session.initialize (session_b, runtime_b);
    display_a := Guiyom.Session.Widget_Bridge.get_display (session_a);
    display_b := Guiyom.Session.Widget_Bridge.get_display (session_b);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Reference_Provider.instance_identity (display_a.all) /=
         Guiyom.Display.Reference_Provider.instance_identity (display_b.all),
       "Distinct Runtimes must own distinct display instances.");

    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_acquire_calls, 2,
       "Two Runtimes must acquire two provider references.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_references, 2,
       "The reference provider must expose two active references.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.global_initializations, 1,
       "Shared provider-global state must initialize once.");

    Guiyom.Session.finalize (session_a);
    finish_runtime (runtime_a);
    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_references, 1,
       "Runtime A release must preserve Runtime B provider state.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.global_finalizations, 0,
       "Provider-global finalization must wait for the last Runtime.");

    prepare_resource
      (display_b, Guiyom.Window_Identity(16#B002#), 800, 600, handle_b);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, display_b.get_native_height (handle_b), 600,
       "Runtime B display must remain operational after Runtime A exits.");

    Guiyom.Session.finalize (session_b);
    finish_runtime (runtime_b);
    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_references, 0,
       "The last Runtime release must clear provider references.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.global_finalizations, 1,
       "Provider-global state must finalize exactly once.");
  exception
    when others =>
      finish_session (session_a);
      finish_session (session_b);
      finish_runtime (runtime_a);
      finish_runtime (runtime_b);
      raise;
  end test_two_runtimes_share_provider;

  procedure test_two_runtimes_distinct_providers
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner_b : Guiyom.Display.Reference_Provider.Provider_Owner;
    runtime_a : aliased Guiyom.Runtime.Context;
    runtime_b : aliased Guiyom.Runtime.Context;
    session_a : aliased Guiyom.Session.Context;
    session_b : aliased Guiyom.Session.Context;
    provider_a : Guiyom.Display_Provider.Provider_Access := null;
    provider_b : Guiyom.Display_Provider.Provider_Access := null;
    display_b : access Guiyom.Display.Context'class := null;
    handle_b : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    diag_a : Guiyom.Display.Reference_Provider.Diagnostic_Snapshot;
    diag_b : Guiyom.Display.Reference_Provider.Diagnostic_Snapshot;
    owner_b_created : Boolean := False;
    status : Clair.Status.Code;
  begin
    prepare_test;
    provider_a := test_provider;
    status := Guiyom.Display.Reference_Provider.create_provider (owner_b);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The second Runtime Provider Owner must be created.");
    owner_b_created := status = Clair.Status.OK;
    if not owner_b_created then
      return;
    end if;

    provider_b := Guiyom.Display.Reference_Provider.get_provider (owner_b);
    Guiyom.Display.Reference_Provider.reset_diagnostics (owner_b);
    Clair.Test.Assertions.assert_true
      (reporter, provider_a /= provider_b,
       "Distinct Provider Owners must publish distinct Provider objects.");

    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime_a, provider_a, test_profile),
       Clair.Status.OK,
       "Runtime A must initialize with Provider A.");
    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime_b, provider_b, test_profile),
       Clair.Status.OK,
       "Runtime B must initialize with Provider B.");

    Guiyom.Session.initialize (session_a, runtime_a);
    Guiyom.Session.initialize (session_b, runtime_b);
    display_b := Guiyom.Session.Widget_Bridge.get_display (session_b);
    diag_a := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    diag_b := Guiyom.Display.Reference_Provider.diagnostics (owner_b);

    Clair.Test.Assertions.assert_true
      (reporter,
       diag_a.provider_references = 1 and then
       diag_b.provider_references = 1 and then
       diag_a.live_instances = 1 and then
       diag_b.live_instances = 1,
       "Each Runtime must own only its selected Provider and instance.");

    Guiyom.Session.finalize (session_a);
    finish_runtime (runtime_a);
    diag_a := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    diag_b := Guiyom.Display.Reference_Provider.diagnostics (owner_b);
    Clair.Test.Assertions.assert_true
      (reporter,
       diag_a.provider_references = 0 and then
       diag_a.live_instances = 0 and then
       diag_b.provider_references = 1 and then
       diag_b.live_instances = 1,
       "Runtime A teardown must not change Provider B ownership.");

    prepare_resource
      (display_b, Guiyom.Window_Identity(16#B102#), 640, 480, handle_b);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, display_b.get_native_width (handle_b), 640,
       "Runtime B resource state must survive Runtime A teardown.");

    Guiyom.Session.finalize (session_b);
    finish_runtime (runtime_b);
    diag_b := Guiyom.Display.Reference_Provider.diagnostics (owner_b);
    Clair.Test.Assertions.assert_true
      (reporter,
       diag_b.provider_references = 0 and then
       diag_b.live_instances = 0 and then
       diag_b.global_finalizations = 1,
       "Provider B must finalize only after Runtime B exits.");

    assert_status
      (reporter,
       Guiyom.Display.Reference_Provider.destroy_provider (owner_b),
       Clair.Status.OK,
       "The idle secondary Provider Owner must be destroyed.");
    owner_b_created := False;
  exception
    when others =>
      finish_session (session_a);
      finish_session (session_b);
      finish_runtime (runtime_a);
      finish_runtime (runtime_b);
      if owner_b_created then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Display.Reference_Provider.destroy_provider (owner_b);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      raise;
  end test_two_runtimes_distinct_providers;

  procedure test_context_local_pool_isolation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime   : aliased Guiyom.Runtime.Context;
    session_a : aliased Guiyom.Session.Context;
    session_b : aliased Guiyom.Session.Context;
    display_a : access Guiyom.Display.Context'class;
    display_b : access Guiyom.Display.Context'class;
    handle_a       : Guiyom.Window_Handle;
    handle_b       : Guiyom.Window_Handle;
    foreign_handle : Guiyom.Window_Handle;
    snapshot_a       : Guiyom.Display.Resource_Snapshot;
    snapshot_b       : Guiyom.Display.Resource_Snapshot;
    foreign_snapshot : Guiyom.Display.Resource_Snapshot;
    lease_a       : Guiyom.Display.Resource_Lease;
    lease_b       : Guiyom.Display.Resource_Lease;
    foreign_lease : Guiyom.Display.Resource_Lease;
    found_a       : Boolean;
    found_b       : Boolean;
    foreign_found : Boolean;
    rev_1 : constant Guiyom.Protocol.Window_Control.Control_Revision := 1;
    rev_2 : constant Guiyom.Protocol.Window_Control.Control_Revision := 2;
  begin
    prepare_test;
    initialize_runtime (runtime);
    Guiyom.Session.initialize (session_a, runtime);
    Guiyom.Session.initialize (session_b, runtime);
    display_a := Guiyom.Session.Widget_Bridge.get_display (session_a);
    display_b := Guiyom.Session.Widget_Bridge.get_display (session_b);

    prepare_resource
      (display_a, Guiyom.Window_Identity(16#A001#), 111, 222, handle_a);
    prepare_resource
      (display_b, Guiyom.Window_Identity(16#B001#), 333, 444, handle_b);
    found_a := display_a.snapshot_resource (handle_a, snapshot_a);
    found_b := display_b.snapshot_resource (handle_b, snapshot_b);

    Clair.Test.Assertions.assert_true
      (reporter, found_a and then found_b,
       "Each Context must contain its own first resource.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, slot_of (handle_a), slot_of (handle_b),
       "Equal slot numbers are valid in distinct Display Contexts.");
    Clair.Test.Assertions.assert_true
      (reporter, handle_a = handle_b,
       "Equal numeric handles may be independently valid in two Contexts.");
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot_a.owner_identity = Guiyom.Window_Identity(16#A001#) and then
       snapshot_b.owner_identity = Guiyom.Window_Identity(16#B001#),
       "Context-local resources must retain independent owners.");

    prepare_resource
      (display_a,
       Guiyom.Window_Identity(16#A002#),
       901,
       902,
       foreign_handle);
    foreign_found := display_b.snapshot_resource
      (foreign_handle, foreign_snapshot);
    display_b.acquire_resource_lease (foreign_handle, foreign_lease);
    Clair.Test.Assertions.assert_false
      (reporter, foreign_found,
       "A handle value absent from Context B must not resolve there.");
    Clair.Test.Assertions.assert_true
      (reporter, foreign_snapshot.handle = Guiyom.NULL_WINDOW_HANDLE,
       "Rejected foreign lookup must return a null resource snapshot.");
    Clair.Test.Assertions.assert_false
      (reporter, Guiyom.Display.is_valid (foreign_lease),
       "Context B must reject an A-only handle value for Resource Lease.");
    Clair.Test.Assertions.assert_equal_integer
      (reporter, display_b.get_native_width (handle_b), 333,
       "Rejected foreign handle use must not modify Context B state.");

    display_a.set_native_size (handle_a, 555, 666);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, display_a.get_native_width (handle_a), 555,
       "Context A must observe its own resource update.");
    Clair.Test.Assertions.assert_equal_integer
      (reporter, display_b.get_native_width (handle_b), 333,
       "Context A updates must not modify Context B.");

    display_b.set_native_size (handle_b, 777, 888);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, display_a.get_native_height (handle_a), 666,
       "Context B updates must not modify Context A.");
    Clair.Test.Assertions.assert_equal_integer
      (reporter, display_b.get_native_height (handle_b), 888,
       "Context B must observe its own resource update.");

    display_a.acquire_resource_lease (handle_a, lease_a);
    display_b.acquire_resource_lease (handle_b, lease_b);
    Guiyom.Display.commit_control_revision (lease_a, rev_1);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.is_control_revision_newer (lease_b, rev_1),
       "Context A revision changes must not modify Context B.");
    Guiyom.Display.commit_control_revision (lease_b, rev_2);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.is_control_revision_newer (lease_a, rev_2),
       "Context B revision changes must not modify Context A.");
    Guiyom.Display.release (lease_a);
    Guiyom.Display.release (lease_b);

    finish_session (session_a);
    finish_session (session_b);
    finish_runtime (runtime);
  exception
    when others =>
      if Guiyom.Display.is_valid (lease_a) then
        Guiyom.Display.release (lease_a);
      end if;
      if Guiyom.Display.is_valid (lease_b) then
        Guiyom.Display.release (lease_b);
      end if;
      if Guiyom.Display.is_valid (foreign_lease) then
        Guiyom.Display.release (foreign_lease);
      end if;
      finish_session (session_a);
      finish_session (session_b);
      finish_runtime (runtime);
      raise;
  end test_context_local_pool_isolation;

  procedure test_context_internal_stale_generation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime  : aliased Guiyom.Runtime.Context;
    session  : aliased Guiyom.Session.Context;
    display  : access Guiyom.Display.Context'class;
    handle_a : Guiyom.Window_Handle;
    handle_b : Guiyom.Window_Handle;
    lease_a  : Guiyom.Display.Resource_Lease;
    lease_b  : Guiyom.Display.Resource_Lease;
    snapshot : Guiyom.Display.Resource_Snapshot;
    found    : Boolean;
    diag     : Guiyom.Display.Reference_Provider.Diagnostic_Snapshot;
    rev_1    : constant Guiyom.Protocol.Window_Control.Control_Revision := 1;
    rev_2    : constant Guiyom.Protocol.Window_Control.Control_Revision := 2;
    stale_show : aliased Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Show_Window) :=
        (kind        => Guiyom.Display_Commands.Show_Window,
         show_window =>
           (content_readiness => <>, handle          => Guiyom.NULL_WINDOW_HANDLE,
            revision        => rev_2,
            is_modal        => False,
            parent_handle   => Guiyom.NULL_WINDOW_HANDLE,
            activation_mode => Guiyom.No_Activate, position_control => <>));
    fresh_show : aliased Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Show_Window) :=
        (kind        => Guiyom.Display_Commands.Show_Window,
         show_window =>
           (content_readiness => <>, handle          => Guiyom.NULL_WINDOW_HANDLE,
            revision        => rev_1,
            is_modal        => False,
            parent_handle   => Guiyom.NULL_WINDOW_HANDLE,
            activation_mode => Guiyom.No_Activate, position_control => <>));
  begin
    prepare_test;
    initialize_runtime (runtime);
    Guiyom.Session.initialize (session, runtime);
    display := Guiyom.Session.Widget_Bridge.get_display (session);

    prepare_resource
      (display, Guiyom.Window_Identity(16#A003#), 100, 101, handle_a);
    display.invalidate_handle (handle_a);
    display.confirm_destruction (handle_a, rev_1);
    display.cleanup_deferred_resources;

    Guiyom.Display.Reference_Provider.select_next_free_slot
      (display.all, handle_a);
    prepare_resource
      (display, Guiyom.Window_Identity(16#B003#), 200, 201, handle_b);

    complete_resource_on_executor
      (session, display, handle_b, (200, 201));

    Clair.Test.Assertions.assert_equal_natural
      (reporter, slot_of (handle_a), slot_of (handle_b),
       "A reclaimed slot may be reused inside one Context.");
    Clair.Test.Assertions.assert_true
      (reporter, generation_of (handle_b) > generation_of (handle_a),
       "Slot reuse must publish a newer handle generation.");

    stale_show.show_window.handle := handle_a;
    fresh_show.show_window.handle := handle_b;
    Guiyom.Display.Command_Execution.execute (stale_show'access, display.all);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display.Reference_Provider.shown_window_count (display.all),
       0,
       "A stale-generation command must not act on the replacement resource.");
    Guiyom.Display.Command_Execution.execute (fresh_show'access, display.all);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display.Reference_Provider.shown_window_count (display.all),
       1,
       "The replacement generation must still accept its own command.");

    display.acquire_resource_lease (handle_a, lease_a);
    Clair.Test.Assertions.assert_false
      (reporter, Guiyom.Display.is_valid (lease_a),
       "The stale handle must not acquire a lease.");
    found := display.snapshot_resource (handle_a, snapshot);
    Clair.Test.Assertions.assert_false
      (reporter, found,
       "The stale handle must not produce a resource snapshot.");

    Clair.Test.Assertions.assert_true
      (reporter, snapshot.handle = Guiyom.NULL_WINDOW_HANDLE,
       "A rejected stale snapshot must return the null handle value.");

    display.invalidate_handle (handle_a);
    display.confirm_destruction (handle_a, rev_2);
    display.acquire_resource_lease (handle_b, lease_b);
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Display.is_valid (lease_b),
       "Stale operations must not invalidate the new generation.");
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Guiyom.Display.native_width (lease_b), 200,
       "The new generation resource state must remain intact.");
    Guiyom.Display.release (lease_b);

    display.invalidate_handle (handle_b);
    display.confirm_destruction (handle_b, rev_2);
    display.cleanup_deferred_resources;
    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.physical_destroy_count, 2,
       "Each real generation must be physically destroyed once.");

    finish_session (session);
    finish_runtime (runtime);
  exception
    when others =>
      if Guiyom.Display.is_valid (lease_a) then
        Guiyom.Display.release (lease_a);
      end if;
      if Guiyom.Display.is_valid (lease_b) then
        Guiyom.Display.release (lease_b);
      end if;
      finish_session (session);
      finish_runtime (runtime);
      raise;
  end test_context_internal_stale_generation;

  procedure test_control_revision_ordering
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    display : access Guiyom.Display.Context'class;
    handle  : Guiyom.Window_Handle;
    lease   : Guiyom.Display.Resource_Lease;
    regression_raised : Boolean := False;
    rev_0 : constant Guiyom.Protocol.Window_Control.Control_Revision := 0;
    rev_1 : constant Guiyom.Protocol.Window_Control.Control_Revision := 1;
    rev_2 : constant Guiyom.Protocol.Window_Control.Control_Revision := 2;
    size_rev_3 : constant
      Guiyom.Protocol.Window_Control.Size_Control_Revision := 3;
    size_rev_4 : constant
      Guiyom.Protocol.Window_Control.Size_Control_Revision := 4;
    show_1 : aliased Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Show_Window) :=
        (kind        => Guiyom.Display_Commands.Show_Window,
         show_window =>
           (content_readiness => <>, handle          => Guiyom.NULL_WINDOW_HANDLE,
            revision        => rev_1,
            is_modal        => False,
            parent_handle   => Guiyom.NULL_WINDOW_HANDLE,
            activation_mode => Guiyom.No_Activate, position_control => <>));
    show_duplicate : aliased Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Show_Window) := show_1;
    hide_0 : aliased Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Hide_Window) :=
        (kind        => Guiyom.Display_Commands.Hide_Window,
         hide_window =>
           (handle => Guiyom.NULL_WINDOW_HANDLE, revision => rev_0));
    hide_2 : aliased Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Hide_Window) :=
        (kind        => Guiyom.Display_Commands.Hide_Window,
         hide_window =>
           (handle => Guiyom.NULL_WINDOW_HANDLE, revision => rev_2));
    show_stale : aliased Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Show_Window) := show_1;
  begin
    prepare_test;
    initialize_runtime (runtime);
    Guiyom.Session.initialize (session, runtime);
    display := Guiyom.Session.Widget_Bridge.get_display (session);
    prepare_resource
      (display, Guiyom.Window_Identity(16#C001#), 10, 20, handle);
    complete_resource_on_executor (session, display, handle, (10, 20));

    show_1.show_window.handle         := handle;
    show_duplicate.show_window.handle := handle;
    hide_0.hide_window.handle         := handle;
    hide_2.hide_window.handle         := handle;
    show_stale.show_window.handle     := handle;

    Guiyom.Display.Command_Execution.execute (show_1'access, display.all);
    Guiyom.Display.Command_Execution.execute
      (show_duplicate'access, display.all);
    Guiyom.Display.Command_Execution.execute (hide_0'access, display.all);
    Guiyom.Display.Command_Execution.execute (hide_2'access, display.all);
    Guiyom.Display.Command_Execution.execute (show_stale'access, display.all);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display.Reference_Provider.shown_window_count (display.all),
       1,
       "Only the first strictly newer Show command may apply.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display.Reference_Provider.hidden_window_count (display.all),
       1,
       "Only revision 2 may apply a Hide command.");

    display.acquire_resource_lease (handle, lease);
    Clair.Test.Assertions.assert_false
      (reporter, Guiyom.Display.is_control_revision_newer (lease, rev_2),
       "An equal incremental revision must not apply twice.");
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Display.is_control_revision_stale (lease, rev_1),
       "Revision 1 must be stale after revision 2 commits.");
    Clair.Test.Assertions.assert_false
      (reporter, Guiyom.Display.is_control_revision_stale (lease, rev_2),
       "Recovery may observe the committed equal revision 2.");

    Guiyom.Display.commit_size_control_revision (lease, size_rev_3);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Display.is_control_revision_newer (lease, rev_2) and then
       not Guiyom.Display.is_control_revision_stale (lease, rev_2) and then
       Guiyom.Display.current_size_control_revision (lease) = size_rev_3,
       "Visibility and size-control revisions must commit independently.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.is_size_control_revision_newer
         (lease, size_rev_4) and then
       not Guiyom.Display.is_control_revision_newer (lease, rev_2),
       "A newer size revision must not make visibility revision newer.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.is_size_control_revision_stale (lease, 2) and then
       not Guiyom.Display.is_size_control_revision_stale (lease, size_rev_3),
       "Size recovery may reapply equal state and must reject older state.");

    begin
      Guiyom.Display.commit_control_revision (lease, rev_1);
    exception
      when Program_Error =>
        regression_raised := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, regression_raised,
       "A direct control revision regression must fail fast.");
    Clair.Test.Assertions.assert_false
      (reporter, Guiyom.Display.is_control_revision_stale (lease, rev_2),
       "The final resource revision must remain revision 2.");

    Guiyom.Display.release (lease);
    finish_session (session);
    finish_runtime (runtime);
  exception
    when others =>
      if Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
      end if;
      finish_session (session);
      finish_runtime (runtime);
      raise;
  end test_control_revision_ordering;

  procedure test_deferred_reclamation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    display : access Guiyom.Display.Context'class;
    handle  : Guiyom.Window_Handle;
    lease   : Guiyom.Display.Resource_Lease;
    second  : Guiyom.Display.Resource_Lease;
    snapshot : Guiyom.Display.Resource_Snapshot;
    found    : Boolean;
    diag     : Guiyom.Display.Reference_Provider.Diagnostic_Snapshot;
    rev_1    : constant Guiyom.Protocol.Window_Control.Control_Revision := 1;
  begin
    prepare_test;
    initialize_runtime (runtime);
    Guiyom.Session.initialize (session, runtime);
    display := Guiyom.Session.Widget_Bridge.get_display (session);
    prepare_resource
      (display, Guiyom.Window_Identity(16#D001#), 40, 50, handle);
    display.acquire_resource_lease (handle, lease);

    display.invalidate_handle (handle);
    display.confirm_destruction (handle, rev_1);
    found := display.snapshot_resource (handle, snapshot);
    Clair.Test.Assertions.assert_false
      (reporter, found,
       "Logical invalidation must be visible immediately.");

    Clair.Test.Assertions.assert_true
      (reporter, snapshot.handle = Guiyom.NULL_WINDOW_HANDLE,
       "An invalidated handle must not expose a resource snapshot.");

    display.acquire_resource_lease (handle, second);
    Clair.Test.Assertions.assert_false
      (reporter, Guiyom.Display.is_valid (second),
       "Logical invalidation must reject new leases.");
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Display.is_valid (lease),
       "The already acquired execution-path lease must remain valid.");

    display.cleanup_deferred_resources;
    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.physical_destroy_count, 0,
       "Deferred cleanup must preserve an actively leased resource.");

    Guiyom.Display.release (lease);
    display.cleanup_deferred_resources;
    display.cleanup_deferred_resources;
    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.physical_destroy_count, 1,
       "The last lease release must permit one physical destruction.");

    finish_session (session);
    finish_runtime (runtime);
  exception
    when others =>
      if Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
      end if;
      if Guiyom.Display.is_valid (second) then
        Guiyom.Display.release (second);
      end if;
      finish_session (session);
      finish_runtime (runtime);
      raise;
  end test_deferred_reclamation;

  procedure test_managed_execution_lease_shutdown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    display : access Guiyom.Display.Context'class;
    handle  : Guiyom.Window_Handle;
    entered : Boolean := False;
    started : Boolean := False;
    pending : Boolean := False;
    release_requested : Boolean := False;
    completed : Boolean := False;
    status : Clair.Status.Code;
    diag : Guiyom.Display.Reference_Provider.Diagnostic_Snapshot;
  begin
    prepare_test;
    finalize_started   := False;
    finalize_completed := False;
    finalize_failed    := False;
    initialize_runtime (runtime);
    Guiyom.Session.initialize (session, runtime);
    display := Guiyom.Session.Widget_Bridge.get_display (session);
    prepare_resource
      (display, Guiyom.Window_Identity(16#E001#), 70, 80, handle);

    Guiyom.Display.Reference_Provider.hold_execution_lease
      (display.all, handle);
    entered := wait_for_execution_lease (display);
    Clair.Test.Assertions.assert_true
      (reporter, entered,
       "The managed backend worker must reach the lease barrier.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Reference_Provider.execution_lease_is_valid
         (display.all),
       "The managed backend worker must hold a valid resource lease.");

    status := Guiyom.Runtime.shutdown (runtime);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Runtime shutdown must enter Closing while the execution lease is " &
       "held.");
    status := Guiyom.Runtime.finalize (runtime);
    assert_status
      (reporter, status, Clair.Status.INVALID_STATE,
       "Provider release must be rejected while the Session lease is active.");

    declare
      worker : Finalize_Worker (session'unchecked_access);
    begin
      worker.start;
      started := wait_for_finalize_started;
      if started then
        pending := finalize_remained_pending;
      end if;

      Guiyom.Display.Reference_Provider.release_execution_lease (display.all);
      release_requested := True;
      completed         := wait_for_finalize_completed;

      if not completed then
        abort worker;
      end if;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, started,
       "Session finalization must start while the backend lease is held.");
    Clair.Test.Assertions.assert_true
      (reporter, pending,
       "Session finalization must wait for the managed backend worker.");
    Clair.Test.Assertions.assert_true
      (reporter, completed and then not finalize_failed,
       "Session finalization must complete without a worker failure.");

    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.execution_lease_acquires, 1,
       "The backend worker must acquire one execution-path lease.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.execution_lease_releases, 1,
       "The backend worker must release its execution-path lease.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.worker_stop_count, 1,
       "Session shutdown must join the managed backend worker.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.worker_crash_count, 0,
       "The managed backend worker must not crash.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.destroy_count, 1,
       "Instance destruction must follow worker and lease completion.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.physical_destroy_count, 1,
       "Managed shutdown must physically destroy its resource once.");
    Clair.Test.Assertions.assert_true
      (reporter,
       diag.last_execution_release_sequence <
         diag.last_shutdown_sequence and then
       diag.last_shutdown_sequence < diag.last_destroy_sequence,
       "Lease release, backend shutdown, and destroy must be ordered.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_release_calls, 0,
       "Session shutdown must not release the Runtime provider.");

    finish_runtime (runtime);
    diag := Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_release_calls, 1,
       "Runtime finalization must release its Display provider once.");
    Clair.Test.Assertions.assert_true
      (reporter,
       diag.last_execution_release_sequence <
         diag.last_shutdown_sequence and then
       diag.last_shutdown_sequence < diag.last_destroy_sequence and then
       diag.last_destroy_sequence < diag.last_release_sequence,
       "Resource Lease return, Display teardown, and Provider release must " &
       "remain ordered.");
  exception
    when others =>
      begin
        if display /= null and then entered and then
           not release_requested
        then
          Guiyom.Display.Reference_Provider.release_execution_lease
            (display.all);
        end if;
      exception
        when others =>
          null;
      end;
      finish_session (session);
      finish_runtime (runtime);
      raise;
  end test_managed_execution_lease_shutdown;

  procedure test_session_shutdown_command_consumption_ordering
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    display : access Guiyom.Display.Context'class := null;
    handle  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    acquired : Guiyom.Display_Commands.Command_Access := null;
    found    : Boolean := False;
    execution_failed : Boolean := False;
    execution_error  : Ada.Exceptions.Exception_Occurrence;
    lease_entered    : Boolean := False;
    release_requested : Boolean := False;
    started          : Boolean := False;
    ingress_closed   : Boolean := False;
    remained_pending : Boolean := False;
    completed        : Boolean := False;
    session_open     : Boolean := False;
  begin
    prepare_test;
    finalize_started   := False;
    finalize_completed := False;
    finalize_failed    := False;
    initialize_runtime (runtime);
    Guiyom.Session.initialize (session, runtime);
    session_open := True;
    display      := Guiyom.Session.Widget_Bridge.get_display (session);
    prepare_resource
      (display, Guiyom.Window_Identity(16#E101#), 80, 90, handle);

    Guiyom.Display.Reference_Provider.hold_execution_lease
      (display.all, handle);
    lease_entered := wait_for_execution_lease (display);
    Clair.Test.Assertions.assert_true
      (reporter, lease_entered,
       "The backend lease must keep Display shutdown pending.");

    Guiyom.Session.Widget_Bridge.append_command (session, make_probe (1));
    Guiyom.Session.Tester.publish_control_commands_for_test (session);
    -- hold_execution_lease keeps the Reference backend task inside the lease
    -- rendezvous, so this test temporarily owns the single DCTR consumer.
    Guiyom.Session.Tester.take_control_command_for_test
      (session, acquired, found);
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then acquired /= null and then command_probe_id(acquired) = 1,
       "The consumer must acquire the exact pre-shutdown command.");

    declare
      worker : Finalize_Worker (session'unchecked_access);
    begin
      worker.start;
      started        := wait_for_finalize_started;
      ingress_closed := wait_for_control_ingress_closed (session);
      if ingress_closed then
        remained_pending := finalize_remained_pending;
      end if;

      Guiyom.Session.Widget_Bridge.append_command (session, make_probe (2));

      if acquired /= null then
        Guiyom.Display.Command_Execution.execute_and_release
          (acquired, display.all, execution_failed, execution_error);
      end if;

      Guiyom.Display.Reference_Provider.release_execution_lease (display.all);
      release_requested := True;
      completed         := wait_for_finalize_completed;

      if not completed then
        abort worker;
      end if;
    exception
      when others =>
        if lease_entered and then not release_requested then
          Guiyom.Display.Reference_Provider.release_execution_lease
            (display.all);
          release_requested := True;
        end if;
        abort worker;
        raise;
    end;

    if completed and then not finalize_failed then
      session_open := False;
      display      := null;
    end if;

    Clair.Test.Assertions.assert_true
      (reporter, started and then ingress_closed and then remained_pending,
       "Session teardown must close ingress and wait for owned backend work.");
    Clair.Test.Assertions.assert_false
      (reporter, execution_failed,
       "The acquired pre-shutdown command must execute successfully.");
    Clair.Test.Assertions.assert_true
      (reporter, acquired = null,
       "Consumer completion must clear the acquired command ownership.");
    Clair.Test.Assertions.assert_true
      (reporter, completed and then not finalize_failed,
       "Session finalization must finish after backend work is released.");

    finish_runtime (runtime);
  exception
    when others =>
      if acquired /= null then
        Guiyom.Display_Commands.release (acquired);
      end if;
      if display /= null and then lease_entered and then
         not release_requested
      then
        begin
          Guiyom.Display.Reference_Provider.release_execution_lease
            (display.all);
        exception
          when others =>
            null;
        end;
      end if;
      if session_open then
        finish_session (session);
      end if;
      finish_runtime (runtime);
      raise;
  end test_session_shutdown_command_consumption_ordering;

  procedure test_runtime_shutdown_session_initialization_ordering
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime : aliased Guiyom.Runtime.Context;
    first   : aliased Guiyom.Session.Context;
    second  : aliased Guiyom.Session.Context;
    status  : Clair.Status.Code;
    hook_entered : Boolean := False;
    init_done    : Boolean := False;
    second_failed : Boolean := False;
    first_open    : Boolean := False;
  begin
    prepare_test;
    startup_hook_entered := False;
    startup_hook_release := False;
    initialize_completed := False;
    initialize_failed    := False;
    initialize_runtime (runtime);
    Guiyom.Session.Tester.set_display_startup_hook
      (first, pause_display_startup'access);

    declare
      worker : Initialize_Worker
        (first'unchecked_access, runtime'unchecked_access);
    begin
      worker.start;
      hook_entered := wait_for_startup_hook;

      Clair.Test.Assertions.assert_true
        (reporter, hook_entered,
         "Session initialization must reach the post-lease startup barrier.");
      Clair.Test.Assertions.assert_equal_natural
        (reporter, Guiyom.Runtime.get_active_session_count (runtime), 1,
         "The paused Session must already own its Runtime lease.");

      status := Guiyom.Runtime.shutdown (runtime);
      Clair.Test.Assertions.assert_equal_integer
        (reporter, Integer(status), Integer(Clair.Status.OK),
         "Runtime shutdown must win after an already acquired Session lease.");

      startup_hook_release := True;
      init_done            := wait_for_initialize_completed;
    exception
      when others =>
        startup_hook_release := True;
        abort worker;
        raise;
    end;

    first_open := init_done and then not initialize_failed;
    Clair.Test.Assertions.assert_true
      (reporter, first_open,
       "A Session with an acquired lease must finish initialization safely.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Closing and then
       Guiyom.Runtime.get_active_session_count (runtime) = 1 and then
       Guiyom.Session.Tester.runtime_lease_is_active_for_test (first),
       "Runtime Closing must retain the already acquired Session lease.");

    if first_open then
      Guiyom.Session.finalize (first);
      first_open := False;
    end if;
    status := Guiyom.Runtime.finalize (runtime);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(status), Integer(Clair.Status.OK),
       "Runtime finalization must succeed after the acquired Session exits.");

    initialize_runtime (runtime);
    status := Guiyom.Runtime.shutdown (runtime);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(status), Integer(Clair.Status.OK),
       "The shutdown-first ordering must enter Runtime Closing.");

    begin
      Guiyom.Session.initialize (second, runtime);
    exception
      when others =>
        second_failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, second_failed,
       "Runtime Closing must reject a new Session initialization.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Runtime.get_active_session_count (runtime) = 0 and then
       not Guiyom.Session.Tester.runtime_lease_is_active_for_test (second),
       "Rejected shutdown-first Session creation must not leak a lease.");
    status := Guiyom.Runtime.finalize (runtime);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(status), Integer(Clair.Status.OK),
       "Shutdown-first Runtime finalization must remain reusable.");
  exception
    when others =>
      startup_hook_release := True;
      if first_open then
        finish_session (first);
      end if;
      finish_session (second);
      finish_runtime (runtime);
      raise;
  end test_runtime_shutdown_session_initialization_ordering;

  procedure test_peer_command_progress_during_session_shutdown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime   : aliased Guiyom.Runtime.Context;
    session_a : aliased Guiyom.Session.Context;
    session_b : aliased Guiyom.Session.Context;
    display_b : access Guiyom.Display.Context'class := null;
    handle_b  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    peer_progressed : Boolean := False;
    paused    : Boolean := False;
    completed : Boolean := False;
    a_open    : Boolean := False;
    b_open    : Boolean := False;
  begin
    prepare_test;
    finalize_started   := False;
    finalize_completed := False;
    finalize_failed    := False;
    initialize_runtime (runtime);
    Guiyom.Session.initialize (session_a, runtime);
    a_open := True;
    Guiyom.Session.initialize (session_b, runtime);
    b_open    := True;
    display_b := Guiyom.Session.Widget_Bridge.get_display (session_b);
    prepare_resource
      (display_b, Guiyom.Window_Identity(16#B202#), 320, 240, handle_b);
    complete_resource_on_executor (session_b, display_b, handle_b, (320, 240));

    Guiyom.Session.Tester.pause_display_finalization (session_a);
    declare
      worker : Finalize_Worker (session_a'unchecked_access);
    begin
      worker.start;
      paused :=
        Guiyom.Session.Tester.wait_for_display_finalization_pause (session_a);
      Clair.Test.Assertions.assert_true
        (reporter, paused,
         "Session A teardown must reach the deterministic pause barrier.");

      Guiyom.Session.Widget_Bridge.append_command
        (session_b, new Guiyom.Display_Commands.Command'
          (kind        => Guiyom.Display_Commands.Show_Window,
           show_window =>
             (content_readiness => <>, handle          => handle_b,
              revision        => 1,
              is_modal        => False,
              parent_handle   => Guiyom.NULL_WINDOW_HANDLE,
              activation_mode => Guiyom.No_Activate, position_control => <>)));
      Guiyom.Session.Tester.publish_control_commands_for_test (session_b);
      for attempt in 1 .. POLL_LIMIT loop
        if Guiyom.Display.Reference_Provider.shown_window_count
             (display_b.all) = 1
        then
          peer_progressed := True;
          exit;
        end if;
        delay POLL_DELAY;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter,
         peer_progressed,
         "Session B Reference EBRA must consume and execute its DCTR command " &
         "while Session A is paused.");
      Clair.Test.Assertions.assert_false
        (reporter, finalize_completed,
         "Session A teardown must remain paused during Session B progress.");

      Guiyom.Session.Tester.resume_display_finalization (session_a);
      paused    := False;
      completed := wait_for_finalize_completed;
      if not completed then
        abort worker;
      end if;
    exception
      when others =>
        if paused then
          Guiyom.Session.Tester.resume_display_finalization (session_a);
          paused := False;
        end if;
        abort worker;
        raise;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, completed and then not finalize_failed,
       "Session A teardown must complete after the pause is released.");
    if completed and then not finalize_failed then
      a_open := False;
    end if;

    declare
      diag : constant Guiyom.Display.Reference_Provider.Diagnostic_Snapshot :=
        Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         diag.live_instances = 1 and then
         Guiyom.Runtime.get_active_session_count (runtime) = 1,
         "Session A teardown must leave Session B ownership intact.");
    end;

    Guiyom.Session.finalize (session_b);
    b_open := False;
    finish_runtime (runtime);
  exception
    when others =>
      if paused then
        Guiyom.Session.Tester.resume_display_finalization (session_a);
      end if;
      if a_open then
        finish_session (session_a);
      end if;
      if b_open then
        finish_session (session_b);
      end if;
      finish_runtime (runtime);
      raise;
  end test_peer_command_progress_during_session_shutdown;

  procedure test_failure_rollback_and_recovery
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime      : aliased Guiyom.Runtime.Context;
    active       : aliased Guiyom.Session.Context;
    failed       : aliased Guiyom.Session.Context;
    replacement  : aliased Guiyom.Session.Context;
    display      : access Guiyom.Display.Context'class;
    handle       : Guiyom.Window_Handle;
    create_failed  : Boolean := False;
    startup_failed : Boolean := False;
    before       : Guiyom.Display.Reference_Provider.Diagnostic_Snapshot;
    after_create : Guiyom.Display.Reference_Provider.Diagnostic_Snapshot;
    after_start  : Guiyom.Display.Reference_Provider.Diagnostic_Snapshot;
  begin
    prepare_test;
    initialize_runtime (runtime);
    Guiyom.Session.initialize (active, runtime);
    before :=
      Guiyom.Display.Reference_Provider.diagnostics (test_owner);

    Guiyom.Display.Reference_Provider.fail_next
      (test_owner,
       Guiyom.Display.Reference_Provider.Create_After_Allocation);
    begin
      Guiyom.Session.initialize (failed, runtime);
    exception
      when others =>
        create_failed := True;
    end;
    after_create :=
      Guiyom.Display.Reference_Provider.diagnostics (test_owner);

    Clair.Test.Assertions.assert_true
      (reporter, create_failed,
       "Injected factory failure must reject Session initialization.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Runtime.get_active_session_count (runtime), 1,
       "Factory failure must return only the failed Session lease.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, after_create.live_instances, 1,
       "Allocation rollback must leave only the active instance.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, after_create.create_successes, before.create_successes,
       "A failed factory result must not count as a created instance.");

    Guiyom.Display.Reference_Provider.fail_next
      (test_owner,
       Guiyom.Display.Reference_Provider.Startup_Failure);
    begin
      Guiyom.Session.initialize (failed, runtime);
    exception
      when others =>
        startup_failed := True;
    end;
    after_start :=
      Guiyom.Display.Reference_Provider.diagnostics (test_owner);

    Clair.Test.Assertions.assert_true
      (reporter, startup_failed,
       "Injected startup failure must reject Session initialization.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Runtime.get_active_session_count (runtime), 1,
       "Startup failure must return the failed Session lease.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, after_start.live_instances, 1,
       "Startup rollback must destroy the failed instance.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, after_start.destroy_count, before.destroy_count + 1,
       "Startup rollback must destroy its created instance exactly once.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, after_start.shutdown_count, before.shutdown_count + 1,
       "Startup rollback must invoke instance shutdown exactly once.");

    display := Guiyom.Session.Widget_Bridge.get_display (active);
    prepare_resource
      (display, Guiyom.Window_Identity(16#F001#), 91, 92, handle);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, display.get_native_width (handle), 91,
       "Failure rollback must not damage an existing Session.");

    Guiyom.Session.initialize (replacement, runtime);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Runtime.get_active_session_count (runtime), 2,
       "A new Session must initialize after injected failures.");

    finish_session (failed);
    finish_session (replacement);
    finish_session (active);
    finish_runtime (runtime);

    after_start :=
      Guiyom.Display.Reference_Provider.diagnostics (test_owner);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, after_start.live_instances, 0,
       "All successfully created instances must be destroyed.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, after_start.provider_references, 0,
       "Failure recovery must leave no provider reference.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, after_start.provider_acquire_calls, 1,
       "Session failures must not reacquire the Runtime provider.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, after_start.provider_release_calls, 1,
       "Runtime cleanup must release the provider exactly once.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, after_start.create_attempts, 4,
       "The scenario must perform four deterministic create attempts.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, after_start.create_successes, 3,
       "Only active, startup-failing, and replacement instances are created.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, after_start.destroy_count, 3,
       "Every successfully created instance must be destroyed once.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, after_start.worker_start_count, 2,
       "Only successful startups may start backend workers.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, after_start.worker_stop_count, 2,
       "Every started backend worker must be joined once.");
  exception
    when others =>
      finish_session (failed);
      finish_session (replacement);
      finish_session (active);
      finish_runtime (runtime);
      raise;
  end test_failure_rollback_and_recovery;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Reference Provider Owners isolate lifecycle and diagnostics",
       test_explicit_provider_ownership'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Reference Runtime provider lifecycle",
       test_runtime_provider_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Runtime raster budget propagates to each Display instance",
       test_runtime_raster_budget_reaches_display'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Reference Session instance lifecycle",
       test_session_instance_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Two Sessions own independent reference instances",
       test_two_sessions_one_runtime'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Two Runtimes share provider-global lifecycle",
       test_two_runtimes_share_provider'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Two Runtimes isolate distinct Provider objects",
       test_two_runtimes_distinct_providers'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display handles and pools are Context local",
       test_context_local_pool_isolation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Context-local generations reject stale handles",
       test_context_internal_stale_generation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Common resource pool orders control revisions",
       test_control_revision_ordering'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Logical invalidation defers physical reclamation",
       test_deferred_reclamation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session shutdown joins managed execution lease",
       test_managed_execution_lease_shutdown'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session shutdown orders acquired and rejected commands",
       test_session_shutdown_command_consumption_ordering'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Runtime shutdown orders concurrent Session initialization",
       test_runtime_shutdown_session_initialization_ordering'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Peer Session commands progress during Session shutdown",
       test_peer_command_progress_during_session_shutdown'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Factory and startup failures roll back in reverse order",
       test_failure_rollback_and_recovery'access);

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

end Tests.Backend_Neutral_Contracts;

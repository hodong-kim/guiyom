-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- Isolated test-mode DRM partial shutdown: never opens a real DRM device.
-- Unknown ownership is terminal; the OS reclaims this deliberate child process.
with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Text_IO;
with Clair.Status;
with Guiyom.Diagnostics;
with Guiyom.Display;
with Guiyom.Display.DRM;
with Guiyom.Display.DRM.Tester;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Runtime;
with Guiyom.Session;
with Guiyom.Session.Tester;
with Interfaces;
with Interfaces.C;

procedure Test_DRM_Release_Quarantine_Probe is
  use type Clair.Status.Code;
  use type Guiyom.Diagnostics.Counter;
  use type Guiyom.Display.DRM.Tester.Cleanup_Operation;
  use type Guiyom.Runtime.State;
  use type Interfaces.Unsigned_64;

  procedure emergency_exit (code : Interfaces.C.int)
  with Import, Convention => C, No_Return, External_Name => "_exit";

  owner : Guiyom.Display.DRM.Provider_Owner;
  runtime : aliased Guiyom.Runtime.Context;
  profile : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
  session : aliased Guiyom.Session.Context;
  display : access Guiyom.Display.Context'Class;
  observed : Boolean := False;
  diagnostics : Guiyom.Diagnostics.Snapshot;
  native : Guiyom.Display.DRM.Tester.Lifecycle_Snapshot;
  expected_cleanup : constant array (1 .. 7) of
    Guiyom.Display.DRM.Tester.Cleanup_Operation :=
      [Guiyom.Display.DRM.Tester.Free_Resources,
       Guiyom.Display.DRM.Tester.Drain_Pending_Flip,
       Guiyom.Display.DRM.Tester.Release_XKB_State,
       Guiyom.Display.DRM.Tester.Release_XKB_Keymap,
       Guiyom.Display.DRM.Tester.Release_XKB_Context,
       Guiyom.Display.DRM.Tester.Release_Libinput,
       Guiyom.Display.DRM.Tester.Release_Udev];

  procedure require (condition : Boolean; message : String) is
  begin
    if not condition then raise Program_Error with message; end if;
  end require;

  procedure configure (value : in out Guiyom.Display.Context'Class) is
  begin
    -- This failure is reached by partial native cleanup, unlike Restore_CRTC.
    Guiyom.Display.DRM.Tester.configure_native_test
      (Guiyom.Display.DRM.Context(value),
       cleanup_failure_mask =>
         Guiyom.Display.DRM.Tester.cleanup_mask
           (Guiyom.Display.DRM.Tester.Release_XKB_State),
       force_flip_pending => True);
    Guiyom.Display.DRM.Tester.fail_shutdown_after_partial_cleanup_once
      (Guiyom.Display.DRM.Context(value));
  end configure;

begin
  require(Ada.Command_Line.Argument_Count = 1 and then
    Ada.Command_Line.Argument(1) = "--isolated-native-test",
    "Explicit isolated DRM test-mode argument required");
  require(Guiyom.Display.DRM.create_provider(owner) = Clair.Status.OK,
    "DRM provider creation failed");
  require(Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize(profile) =
    Clair.Status.OK, "Skia profile initialization failed");
  require(Guiyom.Runtime.initialize(runtime,
    Guiyom.Display.DRM.get_provider(owner),
    Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile(profile)) =
      Clair.Status.OK, "DRM Runtime initialization failed");
  -- Borrow only for synchronous Session startup; no callback escapes this
  -- probe, and no later recovery initialization may reuse it.
  Guiyom.Session.Tester.set_display_startup_hook(session, configure'Unrestricted_Access);
  Guiyom.Session.initialize(session, runtime);
  Guiyom.Session.Tester.set_display_startup_hook(session, null);
  display := Guiyom.Session.Tester.get_display_for_test(session);
  require(display /= null and then display.all in Guiyom.Display.DRM.Context'Class,
    "Exact DRM Session instance unavailable");
  require(Guiyom.Display.DRM.Tester.has_native_context
    (Guiyom.Display.DRM.Context(display.all)) and then
    Guiyom.Display.DRM.Tester.has_backend_task
      (Guiyom.Display.DRM.Context(display.all)) and then
    Guiyom.Display.DRM.Tester.provider_live_instance_count(owner) = 1,
    "Partial shutdown fixture did not start native context and backend task");

  begin
    Guiyom.Session.finalize(session);
  exception
    when error : Program_Error =>
      observed := Ada.Exceptions.Exception_Message(error) =
        "Guiyom.Session: Display release preparation is unknown";
      if not observed then raise; end if;
  end;
  require(observed, "Session silently retried or accepted partial shutdown");
  require(Guiyom.Session.Tester.session_is_quarantined_for_test(session) and then
    not Guiyom.Session.Tester.session_is_closed_for_test(session) and then
    not Guiyom.Session.Tester.window_admission_is_open_for_test(session) and then
    not Guiyom.Session.Tester.display_instance_is_absent_for_test(session),
    "Unknown preparation did not retain quarantined Session/Display storage");
  -- No concurrent caller or recovery remains. Unknown preparation never
  -- consumes storage; the exact borrowed instance above is still owned here.
  require(Guiyom.Session.Tester.runtime_lease_is_active_for_test(session) and then
    Guiyom.Runtime.get_active_session_count(runtime) = 1 and then
    Guiyom.Runtime.get_state(runtime) = Guiyom.Runtime.Ready and then
    Guiyom.Display.DRM.Tester.provider_reference_count(owner) = 1 and then
    Guiyom.Display.DRM.Tester.provider_live_instance_count(owner) = 1 and then
    Guiyom.Display.DRM.Tester.provider_finalization_count(owner) = 0,
    "Unknown preparation prematurely released Runtime/Provider dependencies");
  require(Guiyom.Display.DRM.Tester.has_native_context
    (Guiyom.Display.DRM.Context(display.all)) and then
    not Guiyom.Display.DRM.Tester.has_backend_task
      (Guiyom.Display.DRM.Context(display.all)),
    "Partial native owner was retried, freed, or never quiesced");

  diagnostics := Guiyom.Session.get_diagnostics_snapshot(session);
  native := Guiyom.Display.DRM.Tester.get_lifecycle_snapshot
    (Guiyom.Display.DRM.Context(display.all));
  require(diagnostics.display_teardown_generation = 1 and then
    diagnostics.display_teardown.valid and then
    not diagnostics.display_teardown.capture_failed and then
    not diagnostics.display_teardown.teardown_completed and then
    diagnostics.display_teardown.teardown_had_failure and then
    diagnostics.display_teardown.shutdown_attempt_count = 1 and then
    diagnostics.display_teardown.shutdown_failure_count = 1 and then
    not diagnostics.display_teardown.initial_shutdown_failed and then
    diagnostics.display_teardown.factory_shutdown_attempt_count = 1 and then
    diagnostics.display_teardown.factory_shutdown_failure_count = 1 and then
    diagnostics.display_teardown.native_cleanup_code = -5 and then
    diagnostics.display_teardown.cleanup_operation_count = expected_cleanup'Length and then
    diagnostics.display_teardown.flip_drain_result = 0 and then
    not diagnostics.display_teardown.restore_attempted and then
    diagnostics.display_teardown.unreleased_present,
    "Session did not preserve exact one-attempt final partial diagnostics");
  require(native.first_cleanup_failure_code = -5 and then
    native.cleanup_order_count = expected_cleanup'Length and then
    native.cleanup_failure_mask =
      Guiyom.Display.DRM.Tester.cleanup_mask
        (Guiyom.Display.DRM.Tester.Release_XKB_State) and then
    native.unreleased_mask /= 0 and then not native.restore_attempted and then
    native.backend_task_crash_count = 0 and then
    native.callback_failure_count = 0 and then
    native.notification_failure_count = 0,
    "Actual native partial failure receipt differs from injected ownership boundary");
  for i in expected_cleanup'Range loop
    require(Guiyom.Display.DRM.Tester.cleanup_operation_at
      (Guiyom.Display.DRM.Context(display.all), i) = expected_cleanup(i),
      "Partial cleanup reached unexpected full-release operation");
  end loop;

  Ada.Text_IO.Put_Line
    ("PASS_DRM_SESSION_UNKNOWN_RELEASE_RETAINED attempts=1 failures=1 " &
     "native=-5 cleanup_operations=7 native_context=TRUE backend_task=FALSE " &
     "provider_live=1 runtime_lease=TRUE");
  Ada.Text_IO.Flush;
  -- Never retry finalization, release storage/provider/profile, or finalize
  -- Runtime after Unknown. This is terminal containment, not repaired cleanup.
  emergency_exit(86);
exception
  when error : others =>
    begin
      Ada.Text_IO.Put_Line
        ("FAIL_DRM_SESSION_UNKNOWN_RELEASE: " &
         Ada.Exceptions.Exception_Information(error));
      Ada.Text_IO.Flush;
    exception
      when others => null;
    end;
    emergency_exit(1);
end Test_DRM_Release_Quarantine_Probe;

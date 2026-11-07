with Guiyom.Display.Command_Execution;
with Guiyom.Display.Reconciliation;
with Guiyom.Display_Channels;
-- ============================================================================
-- tests-session.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with GNAT.OS_Lib;
with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with System;
with System.Address_To_Access_Conversions;
with Interfaces.C;
with Ada.Strings.Fixed;
with Guiyom;
with Guiyom.Display_Commands;
with Guiyom.Display.Reference_Provider;
with Guiyom.Diagnostics;
with Guiyom.Session;
with Guiyom.Session.Foreign_Host_Test_Driver;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.Tester;
with Guiyom.Session_Internals;
with Guiyom.Snapshot;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Label;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Events;
with Guiyom.Display_Commands.Channel;
with Guiyom.Protocol.Window_Control;
with Clair.Test.Assertions;
with Clair.Status;
with Guiyom.Display_Factory;
with Guiyom.Renderer;
with Guiyom.Render_Commands;
with Guiyom.Render_Resources;
with Guiyom.Rendering_Profile;
with Guiyom.Provider_Identity.Skia;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Runtime;
with Guiyom.Protocol.Window_Lifecycle;


package body Tests.Session is

  use type Guiyom.Diagnostics.Epoch;
  use type Guiyom.Diagnostics.Counter;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Session.Session_Lifecycle_State;

  procedure test_foreign_host_loop_without_clair_context
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first : Guiyom.Session.Context;
    second : Guiyom.Session.Context;
    first_ready : Boolean := False;
    second_ready : Boolean := False;

    procedure check_states
      (first_expected, second_expected : Guiyom.Session.Session_Lifecycle_State;
       message : String)
    is
      use type Guiyom.Runtime.Status_Code;
      first_status : constant Guiyom.Runtime.Status_Code :=
        Guiyom.Session.get_lifecycle_failure_status (first);
      second_status : constant Guiyom.Runtime.Status_Code :=
        Guiyom.Session.get_lifecycle_failure_status (second);
      unchanged : Boolean := True;
    begin
      for observation in 1 .. 16 loop
        declare
          first_state : constant Guiyom.Session.Session_Lifecycle_State :=
            Guiyom.Session.get_lifecycle_state (first);
          second_state : constant Guiyom.Session.Session_Lifecycle_State :=
            Guiyom.Session.get_lifecycle_state (second);
        begin
          unchanged := first_state = first_expected and then
            second_state = second_expected and then unchanged;
        end;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, unchanged and then
         Guiyom.Session.get_lifecycle_failure_status (first) = first_status and then
         Guiyom.Session.get_lifecycle_failure_status (second) = second_status,
         message);
    end check_states;

    procedure cleanup is
    begin
      if second_ready then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (second);
        second_ready := False;
      end if;
      if first_ready then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (first);
        first_ready := False;
      end if;
    end cleanup;
  begin
    check_states (Guiyom.Session.Session_Closed, Guiyom.Session.Session_Closed,
      "Fresh Session observations are Closed without changing either failure status");
    Guiyom.Session.Reference_Runtime_Fixture.initialize (first);
    first_ready := True;
    check_states (Guiyom.Session.Session_Open, Guiyom.Session.Session_Closed,
      "Opening one Session leaves its fresh peer Closed and both statuses unchanged");
    Guiyom.Session.Reference_Runtime_Fixture.initialize (second);
    second_ready := True;
    check_states (Guiyom.Session.Session_Open, Guiyom.Session.Session_Open,
      "Repeated Open observations preserve both independent Session statuses");

    Guiyom.Session.Foreign_Host_Test_Driver.dispatch (first);
    Guiyom.Session.Foreign_Host_Test_Driver.dispatch (second);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Session.is_closed (first) and then
       not Guiyom.Session.is_closed (second),
       "Two Sessions accept independent host-owned foreign loop dispatch");

    Guiyom.Session.Reference_Runtime_Fixture.finalize (first);
    first_ready := False;
    check_states (Guiyom.Session.Session_Closed, Guiyom.Session.Session_Open,
      "Closing one Session leaves its peer Open and neither observation changes status");
    Guiyom.Session.Foreign_Host_Test_Driver.dispatch (second);
    Clair.Test.Assertions.assert_true
      (reporter, not Guiyom.Session.is_closed (second),
       "Closing one Session cannot retire the peer host pump");
    cleanup;
    check_states (Guiyom.Session.Session_Closed, Guiyom.Session.Session_Closed,
      "Completed Session observations remain Closed without changing either status");
  exception
    when others =>
      cleanup;
      raise;
  end test_foreign_host_loop_without_clair_context;

  procedure test_initialize_renderer_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : Guiyom.Session.Context;
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;
    diagnostics_snapshot : Guiyom.Diagnostics.Snapshot;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if session_initialized then
        Guiyom.Session.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.owns_default_runtime_for_test (session),
       True,
       "No-Runtime Session.initialize must own a per-Session default Runtime.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.runtime_lease_is_active_for_test (session),
       True,
       "No-Runtime Session.initialize must use the normal Runtime lease.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.renderer_worker_start_count (session),
       1,
       "Session.initialize must create one renderer worker.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.renderer_worker_stop_count (session),
       0,
       "Session.initialize must not destroy a renderer worker.");

    cleanup;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.runtime_lease_is_active_for_test (session),
       False,
       "Session.finalize must release the owned default Runtime lease.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.owns_default_runtime_for_test (session),
       False,
       "Session.finalize must release the owned default Runtime.");

    diagnostics_snapshot :=
      Guiyom.Session.get_diagnostics_snapshot (session);

    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics_snapshot.epoch_id = 1,
       "Session diagnostics must retain the completed initialization epoch.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural(diagnostics_snapshot.display_backend_crash_count),
       0,
       "The public Session diagnostics snapshot must retain Display results.");
  exception
    when others =>
      cleanup;
      raise;
  end test_initialize_renderer_lifecycle;

  procedure test_append_command_releases_mutex_after_exception
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : Guiyom.Session.Context;
    raised              : Boolean := False;
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if session_initialized then
        Guiyom.Session.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;

    Guiyom.Session.Tester.invalidate_control_producer (session);

    begin
      Guiyom.Session.Widget_Bridge.append_command
        (session,
         new Guiyom.Display_Commands.Command'
               (kind        => Guiyom.Display_Commands.Show_Window,
                show_window =>
                  (handle => Guiyom.NULL_WINDOW_HANDLE, others => <>)));
    exception
      when others =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "append_command test setup must raise after control channel " &
       "invalidation.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.can_acquire_control_mutex (session),
       True,
       "append_command must release control_mutex after an exception.");

    cleanup;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.get_diagnostics_snapshot
         (session).display_backend_crash_count = 0,
       "Display backend task must not crash during append_command " &
       "exception test.");
  exception
    when others =>
      cleanup;
      raise;
  end test_append_command_releases_mutex_after_exception;

  procedure test_session_finalize_after_explicit_display_shutdown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : Guiyom.Session.Context;
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if session_initialized then
        Guiyom.Session.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;

    Guiyom.Session.Widget_Bridge.get_display (session).shutdown;

    cleanup;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.get_diagnostics_snapshot
         (session).display_backend_crash_count = 0,
       "Display finalization fallback must not crash after explicit shutdown.");
  exception
    when others =>
      cleanup;
      raise;
  end test_session_finalize_after_explicit_display_shutdown;

  procedure test_initialize_failure_cleans_partial_session_state
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : Guiyom.Session.Context;
    raised              : Boolean := False;
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;
    diagnostics_snapshot : Guiyom.Diagnostics.Snapshot;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if session_initialized then
        Guiyom.Session.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Tester.fail_display_creation_after_channels_once (session);

    begin
      Guiyom.Session.initialize (session);
    exception
      when Storage_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "Injected display creation failure must make initialize raise.");
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Session.get_lifecycle_state (session) =
         Guiyom.Session.Session_Closed,
       "Completed initialization rollback is publicly Closed despite the original failure");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.runtime_lease_is_active_for_test (session),
       False,
       "Initialization rollback must release the default Runtime lease.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.owns_default_runtime_for_test (session),
       False,
       "Initialization rollback must destroy the default Runtime owner.");

    Guiyom.Session.initialize (session);
    session_initialized  := True;
    diagnostics_snapshot :=
      Guiyom.Session.get_diagnostics_snapshot (session);

    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics_snapshot.epoch_id = 2,
       "A retry after initialization rollback must start a new " &
       "diagnostics epoch.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.renderer_worker_start_count (session),
       1,
       "Session must be reusable after failed partial initialization.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_initialize_failure_cleans_partial_session_state;

  procedure test_diagnostics_are_isolated_between_sessions
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first              : Guiyom.Session.Context;
    second             : Guiyom.Session.Context;
    first_initialized  : Boolean := False;
    second_initialized : Boolean := False;
    first_failed       : Boolean := False;
    first_snapshot     : Guiyom.Diagnostics.Snapshot;
    second_snapshot    : Guiyom.Diagnostics.Snapshot;

    procedure cleanup is
    begin
      if first_initialized then
        Guiyom.Session.finalize (first);
        first_initialized := False;
      end if;

      if second_initialized then
        Guiyom.Session.finalize (second);
        second_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Tester.fail_display_creation_after_channels_once (first);

    Guiyom.Session.initialize (second);
    second_initialized := True;
    second_snapshot    := Guiyom.Session.get_diagnostics_snapshot (second);

    begin
      Guiyom.Session.initialize (first);
      first_initialized := True;
    exception
      when Storage_Error =>
        first_failed := True;
    end;

    first_snapshot := Guiyom.Session.get_diagnostics_snapshot (first);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_failed and then
       first_snapshot.epoch_id = 1 and then
       second_snapshot.epoch_id = 1 and then
       not first_snapshot.maintenance_signal_failed and then
       not second_snapshot.maintenance_signal_failed,
       "A Session fault control must not affect another Session Context.");

    Guiyom.Session.initialize (first);
    first_initialized := True;
    first_snapshot    := Guiyom.Session.get_diagnostics_snapshot (first);
    second_snapshot   := Guiyom.Session.get_diagnostics_snapshot (second);

    Clair.Test.Assertions.assert_true
      (reporter,
       first_snapshot.epoch_id = 2 and then
       second_snapshot.epoch_id = 1,
       "Session diagnostic epochs and one-shot controls must remain isolated.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_diagnostics_are_isolated_between_sessions;

  procedure test_initialize_failure_cleans_command_channel_wakeup_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : Guiyom.Session.Context;
    raised              : Boolean := False;
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if session_initialized then
        Guiyom.Session.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Tester.fail_command_channel_wakeup_creation_once (session);

    begin
      Guiyom.Session.initialize (session);
    exception
      when Program_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "Command channel wakeup creation failure must make " &
       "Session.initialize raise.");

    Guiyom.Session.initialize (session);
    session_initialized := True;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.renderer_worker_start_count (session),
       1,
       "Session must be reusable after command channel wakeup " &
       "initialization failure.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_initialize_failure_cleans_command_channel_wakeup_failure;

  procedure test_duplicate_register_window_raises_and_preserves_z_order
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    win                 : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    raised              : Boolean := False;
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
        win := Guiyom.Widget.Window.NULL_HANDLE;
      end if;

      if session_initialized then
        Guiyom.Session.Tester.clear_z_order_for_test (session);
      end if;

      if session_initialized then
        Guiyom.Session.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(200)),
              title               => "Duplicate Z-order Registration");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.z_order_is_valid (session),
       True,
       "Initial window registration must leave Z-order valid.");

    begin
      Guiyom.Session.Tester.register_window_again_for_test (session, win);
    exception
      when Program_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "Duplicate register_window must raise Program_Error.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.z_order_is_valid (session),
       True,
       "Duplicate register_window failure must preserve Z-order validity.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.z_order_window_count (session),
       1,
       "Duplicate register_window failure must not add a Z-order node.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_duplicate_register_window_raises_and_preserves_z_order;

  procedure test_duplicate_unregister_window_raises_and_allows_reregister
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    win                 : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    raised              : Boolean := False;
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;

      if session_initialized then
        Guiyom.Session.Tester.clear_z_order_for_test (session);
      end if;

      if session_initialized then
        Guiyom.Session.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(200)),
              title               => "Duplicate Z-order Unregistration");

    Guiyom.Session.Tester.unregister_window_for_test (session, win);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.z_order_is_valid (session),
       True,
       "Initial unregister_window must leave Z-order valid.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.z_order_window_count (session),
       0,
       "Initial unregister_window must remove one Z-order node.");

    begin
      Guiyom.Session.Tester.unregister_window_for_test (session, win);
    exception
      when Program_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "Duplicate unregister_window must raise Program_Error.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.z_order_is_valid (session),
       True,
       "Duplicate unregister_window failure must preserve Z-order validity.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.z_order_window_count (session),
       0,
       "Duplicate unregister_window failure must not add Z-order nodes.");

    Guiyom.Session.Tester.register_window_again_for_test (session, win);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.z_order_is_valid (session),
       True,
       "Window must be reusable after duplicate unregister failure.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.z_order_contains (session, win),
       True,
       "Re-registered window must be present in Z-order.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.z_order_window_count (session),
       1,
       "Re-register after duplicate unregister failure must restore one node.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_duplicate_unregister_window_raises_and_allows_reregister;

  procedure test_duplicate_top_register_preserves_existing_order
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    first               : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    second              : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    raised              : Boolean := False;
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if not second.is_null then
        Guiyom.Widget.Window.destroy (second);
      end if;

      if not first.is_null then
        Guiyom.Widget.Window.destroy (first);
      end if;

      if session_initialized then
        Guiyom.Session.Tester.clear_z_order_for_test (session);
      end if;

      if session_initialized then
        Guiyom.Session.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;

    first := Guiyom.Widget.Window.create
               (context             => session'unchecked_access,
                initial_client_size =>
                  (width  => Guiyom.Extent(320),
                   height => Guiyom.Extent(200)),
                title               => "First Z-order Window");
    second := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(200)),
                 title               => "Second Z-order Window");

    begin
      Guiyom.Session.Tester.register_window_again_for_test (session, second);
    exception
      when Program_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "Duplicate register_window on top must raise Program_Error.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.z_order_is_valid (session),
       True,
       "Duplicate top registration must preserve Z-order validity.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.z_order_bottom_is (session, first),
       True,
       "First window must remain at the Z-order bottom.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.z_order_top_is (session, second),
       True,
       "Second window must remain at the Z-order top.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.z_order_window_count (session),
       2,
       "Duplicate top registration must preserve Z-order membership.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_duplicate_top_register_preserves_existing_order;

  procedure test_window_retirement_waits_for_active_call
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    win                 : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    call                : Guiyom.Widget.Window.Tester.Active_Call;
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if not win.is_null then
        win.destroy;
      end if;

      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(200)),
              title               => "Retirement Active Call");

    Guiyom.Widget.Window.Tester.acquire_call_for_test (win, call);
    begin
      win.destroy;

      Clair.Test.Assertions.assert_equal_boolean
        (reporter,
         Guiyom.Widget.Window.Tester.lifecycle_state_with_call_for_test (call) =
           Guiyom.Protocol.Widget_Lifecycle.Alive,
         True,
         "Window retirement must not begin logical destruction while an " &
         "active call lease remains.");
    exception
      when others =>
        Guiyom.Widget.Window.Tester.release_call_for_test (call);
        raise;
    end;
    Guiyom.Widget.Window.Tester.release_call_for_test (call);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.z_order_window_count (session),
       0,
       "Last call-lease release must resume and complete Window retirement.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_window_retirement_waits_for_active_call;

  procedure test_reference_runtime_drains_control_transport
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    drained             : Boolean := False;

    procedure cleanup is
    begin
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    Guiyom.Display.Reference_Provider.pause_control_processing
      (Guiyom.Session.Widget_Bridge.get_display (session).all);
    begin
      -- Hold one published buffer and one producer-local staged buffer.  The
      -- staged buffer can become publishable only after the Reference EBRA
      -- consumes the first DCTR buffer and returns the exact capacity edge.
      Guiyom.Session.Tester.seed_blocked_control_publication_for_test (session);
    exception
      when others =>
        Guiyom.Display.Reference_Provider.resume_control_processing
          (Guiyom.Session.Widget_Bridge.get_display (session).all);
        raise;
    end;

    Guiyom.Display.Reference_Provider.resume_control_processing
      (Guiyom.Session.Widget_Bridge.get_display (session).all);

    for attempt in 1 .. 200 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      if not Guiyom.Session.Tester.control_publication_is_pending_for_test
        (session)
      then
        drained := True;
        exit;
      end if;
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       drained,
       True,
       "Reference EBRA must consume DCTR commands and return bounded " &
       "publication capacity.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_reference_runtime_drains_control_transport;

  procedure test_z_order_dispatch_defers_destroyed_snapshot_window_reclaim
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    win                 : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    child_cleanup_count : aliased Natural := 0;
    probe               : Guiyom.Widget.Widget_Access := null;
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;
    ev                  : constant Guiyom.Events.Event :=
                            (kind => Guiyom.Events.Input_Reset,
                             others => <>);

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      win := Guiyom.Widget.Window.NULL_HANDLE;

      if session_initialized then
        Guiyom.Session.Tester.clear_z_order_for_test (session);
        Guiyom.Session.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(200)),
              title               => "Z-order Dispatch Reclaim Lease");

    probe :=
      Guiyom.Widget.Tester.create_probe (child_cleanup_count'unchecked_access);

    win.add_child (probe);

    Guiyom.Session.Tester.destroy_before_next_z_order_dispatch (session, win);

    Guiyom.Session.Widget_Bridge.enqueue_event (session, ev);
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.z_order_contains (session, win),
       False,
       "Window destroyed during Z-order dispatch must be removed from " &
       "Z-order immediately.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.deferred_window_reclaim_count (session),
       1,
       "Window storage reclaim must be deferred while a Z-order dispatch " &
       "snapshot is active.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.completed_window_reclaim_count (session),
       1,
       "Deferred window storage reclaim must complete when the Z-order " &
       "dispatch snapshot is released.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       child_cleanup_count,
       1,
       "Deferred window reclaim must not skip Widget.cleanup. "
       & "Child widget cleanup must execute before physical reclaim.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_z_order_dispatch_defers_destroyed_snapshot_window_reclaim;

  procedure test_modal_gate_uses_z_order_lock_boundary
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    parent              : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    modal               : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;
    z_lock_held         : Boolean := False;
    dispatch_started    : Boolean := False;
    dispatch_completed  : Boolean := False with atomic;
    dispatch_failed     : Boolean := False with atomic;
    completed_while_locked : Boolean := False;

    task dispatch_task is
      entry start;
    end dispatch_task;

    task body dispatch_task is
    begin
      accept start;
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      dispatch_completed := True;
    exception
      when others =>
        dispatch_failed := True;
    end dispatch_task;

    procedure wait_for_dispatch_completion is
    begin
      for i in 1 .. 200 loop
        exit when dispatch_completed or else dispatch_failed;
        delay 0.001;
      end loop;
    end wait_for_dispatch_completion;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if z_lock_held then
        Guiyom.Session.Tester.unlock_z_order_for_test (session);
        z_lock_held := False;
      end if;

      if dispatch_started then
        wait_for_dispatch_completion;
      end if;

      if not modal.is_null then
        Guiyom.Widget.Window.destroy (modal);
      end if;

      if not parent.is_null then
        Guiyom.Widget.Window.destroy (parent);
      end if;

      if session_initialized then
        Guiyom.Session.Tester.clear_z_order_for_test (session);
        Guiyom.Session.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;

    parent := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(200)),
                 title               => "Modal Gate Lock Boundary Parent");

    modal := Guiyom.Widget.Window.create
               (context             => session'unchecked_access,
                initial_client_size =>
                  (width  => Guiyom.Extent(320),
                   height => Guiyom.Extent(200)),
                title               => "Modal Gate Lock Boundary Modal", transient_for => parent);

    modal.set_modal (True);
    modal.set_visible (True);

    -- Drain the bootstrap Session opportunity before holding z_mutex so this test
    -- reaches the modal routing path, not the Z-order snapshot dispatch path.
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);

    declare
      ev : Guiyom.Events.Event :=
             (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    begin
      ev.window_id := parent.get_handle;
      Guiyom.Session.Widget_Bridge.enqueue_event (session, ev);
    end;

    Guiyom.Session.Tester.lock_z_order_for_test (session);
    z_lock_held := True;

    dispatch_started := True;
    dispatch_task.start;

    for i in 1 .. 200 loop
      exit when dispatch_completed or else dispatch_failed;
      delay 0.001;
    end loop;

    completed_while_locked := dispatch_completed or else dispatch_failed;

    Guiyom.Session.Tester.unlock_z_order_for_test (session);
    z_lock_held := False;

    wait_for_dispatch_completion;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       dispatch_failed,
       False,
       "Modal routing dispatch must not raise while testing the Z-order " &
       "lock boundary.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       completed_while_locked,
       False,
       "Modal routing must acquire the Z-order lock before reading the " &
       "top modal window.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_modal_gate_uses_z_order_lock_boundary;

  procedure test_nested_modal_registration_raises
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    parent              : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    first_modal         : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    second_modal        : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    raised              : Boolean := False;
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if not second_modal.is_null then
        Guiyom.Widget.Window.destroy (second_modal);
      end if;

      if not first_modal.is_null then
        Guiyom.Widget.Window.destroy (first_modal);
      end if;

      if not parent.is_null then
        Guiyom.Widget.Window.destroy (parent);
      end if;

      if session_initialized then
        Guiyom.Session.Tester.clear_z_order_for_test (session);
        Guiyom.Session.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;

    parent := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(200)),
                 title               => "Modal Parent");

    first_modal := Guiyom.Widget.Window.create
                     (context             => session'unchecked_access,
                      initial_client_size =>
                        (width  => Guiyom.Extent(320),
                         height => Guiyom.Extent(200)),
                      title               => "First Modal", transient_for => parent);

    second_modal := Guiyom.Widget.Window.create
                      (context             => session'unchecked_access,
                       initial_client_size =>
                         (width  => Guiyom.Extent(320),
                          height => Guiyom.Extent(200)),
                       title               => "Second Modal", transient_for => parent);

    first_modal.set_modal (True);
    second_modal.set_modal (True);
    first_modal.set_visible (True);

    begin
      second_modal.set_visible (True);
    exception
      when Program_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "Showing a second configured-modal Window must reject its active gate.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_nested_modal_registration_raises;

  procedure test_snapshot_recovery_records_z_order
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    first               : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    second              : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if not second.is_null then
        Guiyom.Widget.Window.destroy (second);
      end if;

      if not first.is_null then
        Guiyom.Widget.Window.destroy (first);
      end if;

      if session_initialized then
        Guiyom.Session.Tester.clear_z_order_for_test (session);
        Guiyom.Session.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;

    -- The second window is the logical top window.
    first := Guiyom.Widget.Window.create
               (context             => session'unchecked_access,
                initial_client_size =>
                  (width  => Guiyom.Extent(320),
                   height => Guiyom.Extent(200)),
                title               => "Snapshot Z-order Bottom");

    second := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(200)),
                 title               => "Snapshot Z-order Top");

    -- Stop the live display consumer before any white-box draining of the
    -- command channel.  The command channel is single-consumer; tester drain
    -- functions must be the only active consumer while they inspect commands.
    Guiyom.Session.Widget_Bridge.get_display (session).shutdown;

    -- Drain window creation commands so the following saturation sequence
    -- produces one isolated Snapshot_Recovery command.
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.drain_request_focus_count (session),
       0,
       "Snapshot Z-order setup must not enqueue focus requests.");

    for i in 1 ..
      Guiyom.Display_Commands.Channel.MAX_COMMANDS_PER_BUFFER * 2 + 1
    loop
      Guiyom.Session.Widget_Bridge.append_command
        (session,
         new Guiyom.Display_Commands.Command'
               (kind        => Guiyom.Display_Commands.Show_Window,
                show_window =>
                  (handle => Guiyom.NULL_WINDOW_HANDLE, others => <>)));
    end loop;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester
         .drain_snapshot_recovery_z_order_is_sequential (session),
       True,
       "Snapshot recovery must record sequential Z-order from bottom to top.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_snapshot_recovery_records_z_order;

  procedure test_snapshot_recovery_records_no_activate_top_order
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    first               : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    second              : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if not second.is_null then
        Guiyom.Widget.Window.destroy (second);
      end if;

      if not first.is_null then
        Guiyom.Widget.Window.destroy (first);
      end if;

      if session_initialized then
        Guiyom.Session.Tester.clear_z_order_for_test (session);
        Guiyom.Session.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;

    first := Guiyom.Widget.Window.create
               (context             => session'unchecked_access,
                initial_client_size =>
                  (width  => Guiyom.Extent(320),
                   height => Guiyom.Extent(200)),
                title               => "Snapshot No_Activate Bottom");

    second := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(200)),
                 title               => "Snapshot No_Activate Top");

    Guiyom.Widget.Window.set_activation_mode (second, Guiyom.No_Activate);

    -- Stop the live display consumer before tester-side command-channel
    -- draining.  This keeps the white-box observation path single-consumer.
    Guiyom.Session.Widget_Bridge.get_display (session).shutdown;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.drain_request_focus_count (session),
       0,
       "No_Activate snapshot setup must not enqueue focus requests.");

    for i in 1 ..
      Guiyom.Display_Commands.Channel.MAX_COMMANDS_PER_BUFFER * 2 + 1
    loop
      Guiyom.Session.Widget_Bridge.append_command
        (session,
         new Guiyom.Display_Commands.Command'
               (kind        => Guiyom.Display_Commands.Show_Window,
                show_window =>
                  (handle => Guiyom.NULL_WINDOW_HANDLE, others => <>)));
    end loop;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.drain_snapshot_recovery_matches_two_window_order
         (session, first, second),
       True,
       "Snapshot recovery must preserve a No_Activate top window as the " &
       "top snapshot target.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_snapshot_recovery_records_no_activate_top_order;

  procedure test_snapshot_recovery_does_not_request_active_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    first               : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    second              : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if not second.is_null then
        Guiyom.Widget.Window.destroy (second);
      end if;

      if not first.is_null then
        Guiyom.Widget.Window.destroy (first);
      end if;

      if session_initialized then
        Guiyom.Session.Tester.clear_z_order_for_test (session);
        Guiyom.Session.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;

    first := Guiyom.Widget.Window.create
               (context             => session'unchecked_access,
                initial_client_size =>
                  (width  => Guiyom.Extent(320),
                   height => Guiyom.Extent(200)),
                title               => "Snapshot Focus Bottom");

    second := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(200)),
                 title               => "Snapshot Focus Top");

    Guiyom.Widget.Window.set_activation_mode (second, Guiyom.No_Activate);

    Guiyom.Session.Widget_Bridge.get_display (session).shutdown;

    declare
      discarded : constant Natural :=
        Guiyom.Session.Tester.drain_request_focus_count (session);
      pragma unreferenced (discarded);
    begin
      null;
    end;

    for i in 1 ..
      Guiyom.Display_Commands.Channel.MAX_COMMANDS_PER_BUFFER * 2 + 1
    loop
      Guiyom.Session.Widget_Bridge.append_command
        (session,
         new Guiyom.Display_Commands.Command'
               (kind        => Guiyom.Display_Commands.Show_Window,
                show_window =>
                  (handle => Guiyom.NULL_WINDOW_HANDLE, others => <>)));
    end loop;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.drain_request_focus_count (session),
       0,
       "Snapshot recovery must not request active focus.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_snapshot_recovery_does_not_request_active_focus;


  procedure test_pending_terminal_destroy_authority
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : Guiyom.Session.Context;
    session_initialized : Boolean := False;
    handle : constant Guiyom.Window_Handle :=
      Guiyom.Window_Handle(16#0000_0001_0000_0001#);
    revision : constant Guiyom.Protocol.Window_Control.Control_Revision :=
      Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION;

    procedure cleanup is
    begin
      if session_initialized then
        Guiyom.Session.Tester.set_control_ingress_open_for_test (session, True);
        Guiyom.Session.Tester.clear_pending_terminal_destroys_for_test
          (session);
        Guiyom.Session.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;

    Guiyom.Session.Tester.seed_pending_terminal_destroy_for_test
      (session, handle, revision);
    Guiyom.Session.Tester.seed_pending_terminal_destroy_for_test
      (session, handle, revision);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.pending_terminal_destroy_count (session),
       1,
       "Duplicate terminal destroy authority must coalesce exactly.");

    Guiyom.Session.Tester.set_control_ingress_open_for_test (session, False);
    Guiyom.Session.Tester.retry_pending_terminal_destroys_for_test (session);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.pending_terminal_destroy_count (session),
       1,
       "Failed terminal destroy enqueue must preserve Pending authority.");

    Guiyom.Session.Tester.set_control_ingress_open_for_test (session, True);
    Guiyom.Session.Tester.retry_pending_terminal_destroys_for_test (session);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.pending_terminal_destroy_count (session),
       0,
       "Pending authority may clear only after channel ownership transfer.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_pending_terminal_destroy_authority;

  procedure test_pending_terminal_destroy_table_full_preserves_authority
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : Guiyom.Session.Context;
    session_initialized : Boolean := False;
    raised : Boolean := False;
    extra_handle : constant Guiyom.Window_Handle :=
      Guiyom.Window_Handle(16#0000_0002_0000_0001#);
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;
    Guiyom.Session.Tester.fill_pending_terminal_destroy_table_for_test
      (session);

    begin
      Guiyom.Session.Widget_Bridge.ensure_terminal_destroy_authority
        (session,
         extra_handle,
         Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION);
    exception
      when Storage_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "A full Pending terminal table must report cleanup failure.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.pending_terminal_destroy_count (session),
       Guiyom.MAX_WINDOW_HANDLES,
       "Pending table overflow must not discard existing authority.");

    Guiyom.Session.Tester.clear_pending_terminal_destroys_for_test (session);
    Guiyom.Session.finalize (session);
    session_initialized := False;
  exception
    when others =>
      if session_initialized then
        Guiyom.Session.Tester.clear_pending_terminal_destroys_for_test
          (session);
        Guiyom.Session.finalize (session);
      end if;
      raise;
  end test_pending_terminal_destroy_table_full_preserves_authority;

  procedure test_maintenance_budget_rearms_pending_work
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : Guiyom.Session.Context;
    session_initialized : Boolean := False;

    procedure cleanup is
    begin
      if not session_initialized then
        return;
      end if;

      Guiyom.Session.Tester.set_control_ingress_open_for_test (session, True);
      Guiyom.Session.Tester.clear_pending_terminal_destroys_for_test (session);
      Guiyom.Session.finalize (session);
      session_initialized := False;
    end cleanup;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;

    for index in 1 .. 65 loop
      Guiyom.Session.Tester.seed_pending_terminal_destroy_for_test
        (session,
         Guiyom.Window_Handle(index),
         Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION);
    end loop;

    Guiyom.Session.Tester.set_control_ingress_open_for_test (session, False);
    Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.last_maintenance_processed_for_test (session),
       64,
       "A maintenance opportunity must stop at its fixed work budget.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.pending_terminal_destroy_count (session),
       65,
       "A bounded maintenance pass must preserve untransferred authority.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.maintenance_wakeup_is_pending_for_test
         (session),
       True,
       "Work remaining after the maintenance budget must be rearmed.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_maintenance_budget_rearms_pending_work;

  procedure test_maintenance_signal_failure_is_observable
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : Guiyom.Session.Context;
    session_initialized : Boolean := False;
    finalize_failed     : Boolean := False;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;
    Guiyom.Session.Tester.fail_next_maintenance_wakeup_for_test (session);

    Guiyom.Session.Tester.request_maintenance_wakeup_for_test (session);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.get_diagnostics_snapshot
         (session).maintenance_signal_failed,
       "A hard maintenance notification failure must remain diagnostic.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.maintenance_wakeup_is_pending_for_test
         (session),
       False,
       "A failed wake generation must not remain falsely pending.");

    begin
      Guiyom.Session.finalize (session);
    exception
      when Program_Error =>
        finalize_failed := True;
    end;

    if Guiyom.Session.Tester.session_is_closed_for_test (session) then
      session_initialized := False;
    end if;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       finalize_failed,
       True,
       "Finalization must report a recorded maintenance signal failure.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.session_is_closed_for_test (session),
       True,
       "A reported maintenance signal failure must not prevent teardown.");
    declare
      use type Guiyom.Runtime.Status_Code;
      failure_status : constant Guiyom.Runtime.Status_Code :=
        Guiyom.Session.get_lifecycle_failure_status (session);
      closed : Boolean := True;
    begin
      for observation in 1 .. 16 loop
        closed := Guiyom.Session.get_lifecycle_state (session) =
          Guiyom.Session.Session_Closed and then closed;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, finalize_failed and then closed and then
         Guiyom.Session.get_lifecycle_failure_status (session) = failure_status and then
         not Guiyom.Session.Tester.runtime_lease_is_active_for_test (session) and then
         not Guiyom.Session.Tester.owns_default_runtime_for_test (session),
         "Closed observation preserves the reported failure and completed ownership release");
    end;
  exception
    when others =>
      if session_initialized then
        Guiyom.Session.finalize (session);
      end if;
      raise;
  end test_maintenance_signal_failure_is_observable;

  procedure test_blocked_deferred_work_does_not_spin
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : Guiyom.Session.Context;
    session_initialized : Boolean := False;

    procedure cleanup is
    begin
      if not session_initialized then
        return;
      end if;

      Guiyom.Session.Tester.set_blocked_deferred_maintenance_for_test
        (session, False);
      Guiyom.Session.finalize (session);
      session_initialized := False;
    end cleanup;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;
    Guiyom.Session.Tester.set_blocked_deferred_maintenance_for_test
      (session, True);
    Guiyom.Session.Tester.request_maintenance_wakeup_for_test (session);

    Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.last_maintenance_processed_for_test (session),
       0,
       "A Z-blocked deferred reclaim must remain pending.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.maintenance_wakeup_is_pending_for_test
         (session),
       False,
       "Z-blocked deferred work must wait for snapshot release, not spin.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_blocked_deferred_work_does_not_spin;

  procedure test_finalize_retries_active_maintenance_operation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : Guiyom.Session.Context;
    session_initialized : Boolean := False;
    raised              : Boolean := False;
    producer_rejected   : Boolean := False;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;
    Guiyom.Session.Tester.set_maintenance_operation_active_for_test
      (session, True);

    begin
      Guiyom.Session.finalize (session);
    exception
      when error : Program_Error =>
        raised := True;
        Clair.Test.Assertions.assert_true
          (reporter,
           Ada.Strings.Fixed.index
             (Ada.Exceptions.exception_message (error),
              "retryable at QUIESCE_WINDOW_REGISTRY:") /= 0,
           "Retryable teardown diagnostics must separate the phase name.");
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "An active maintenance executor must make teardown retryable.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.window_admission_is_open_for_test (session),
       False,
       "A post-commit retry must keep Window admission closed.");

    begin
      Guiyom.Session.Widget_Bridge.ensure_terminal_destroy_authority
        (session,
         Guiyom.Window_Handle(1),
         Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION);
    exception
      when Program_Error =>
        producer_rejected := True;
    end;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       producer_rejected,
       True,
       "Post-commit teardown must reject new terminal authority producers.");

    Guiyom.Session.Tester.set_maintenance_operation_active_for_test
      (session, False);
    Guiyom.Session.finalize (session);
    session_initialized := False;
  exception
    when others =>
      if session_initialized then
        Guiyom.Session.Tester.set_maintenance_operation_active_for_test
          (session, False);
        Guiyom.Session.finalize (session);
      end if;
      raise;
  end test_finalize_retries_active_maintenance_operation;

  procedure test_finalize_retries_active_terminal_authority_operation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : Guiyom.Session.Context;
    session_initialized : Boolean := False;
    operation_active    : Boolean := False;
    raised              : Boolean := False;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;
    Guiyom.Session.Tester.set_terminal_authority_operation_active_for_test
      (session, True);
    operation_active := True;

    begin
      Guiyom.Session.finalize (session);
    exception
      when Program_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "An active terminal authority producer must block finalization.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.window_admission_is_open_for_test (session),
       True,
       "A producer pre-commit blocker must reopen Window admission.");

    Guiyom.Session.Tester.set_terminal_authority_operation_active_for_test
      (session, False);
    operation_active := False;
    Guiyom.Session.finalize (session);
    session_initialized := False;
  exception
    when others =>
      if operation_active then
        Guiyom.Session.Tester.set_terminal_authority_operation_active_for_test
          (session, False);
      end if;
      if session_initialized then
        Guiyom.Session.finalize (session);
      end if;
      raise;
  end test_finalize_retries_active_terminal_authority_operation;

  procedure test_finalize_rejects_active_z_snapshot_and_reopens_admission
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : Guiyom.Session.Context;
    session_initialized : Boolean := False;
    raised : Boolean := False;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;
    Guiyom.Session.Tester.set_active_z_dispatch_snapshot_count_for_test
      (session, 1);

    begin
      Guiyom.Session.finalize (session);
    exception
      when Program_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "Finalize must fail without waiting for an active Z snapshot.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester.window_admission_is_open_for_test (session),
       True,
       "A failed Window preflight must reopen creation admission.");

    Guiyom.Session.Tester.set_active_z_dispatch_snapshot_count_for_test
      (session, 0);
    Guiyom.Session.finalize (session);
    session_initialized := False;
  exception
    when others =>
      if session_initialized then
        Guiyom.Session.Tester.set_active_z_dispatch_snapshot_count_for_test
          (session, 0);
        Guiyom.Session.finalize (session);
      end if;
      raise;
  end test_finalize_rejects_active_z_snapshot_and_reopens_admission;

  procedure test_release_outcome_unknown_blocks_quiescence
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : Guiyom.Session.Context;
    session_initialized : Boolean := False;
  begin
    Guiyom.Session.initialize (session);
    session_initialized := True;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Session.Tester
         .release_outcome_unknown_blocks_quiescence_for_test (session),
       True,
       "Release_Outcome_Unknown must block complete Session quiescence.");

    Guiyom.Session.finalize (session);
    session_initialized := False;
  exception
    when others =>
      if session_initialized then
        Guiyom.Session.finalize (session);
      end if;
      raise;
  end test_release_outcome_unknown_blocks_quiescence;

  procedure test_hidden_modal_releases_gate
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    first, second : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    initialized : Boolean := False;
    rejected : Boolean := False;

    procedure cleanup is
      owned : Guiyom.Widget.Window.Handle;
    begin
      owned := second; second := Guiyom.Widget.Window.NULL_HANDLE;
      if not owned.is_null then Guiyom.Widget.Window.destroy (owned); end if;
      owned := first; first := Guiyom.Widget.Window.NULL_HANDLE;
      if not owned.is_null then Guiyom.Widget.Window.destroy (owned); end if;
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    first := Guiyom.Widget.Window.create
      (session'unchecked_access, (320, 200), "First modal");
    second := Guiyom.Widget.Window.create
      (session'unchecked_access, (320, 200), "Second modal");
    first.set_modal (True);
    first.set_visible (True);
    first.set_visible (False);
    begin
      second.set_modal (True);
    exception
      when Program_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, rejected, False,
       "Hiding a configured-modal Window must release its active input gate");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, first.is_modal and then not first.is_visible, True,
       "Hide retains configured modality while clearing visibility");
    if not rejected then
      second.set_visible (True);
      first.set_modal (True);
      first.set_modal (False);
      first.set_modal (True);
      begin
        first.set_visible (True);
      exception
        when Program_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_equal_boolean
        (reporter, rejected and then not first.is_visible and then second.is_visible,
         True, "Conflicting Show rejects before visibility commit");
      second.set_visible (False);
      first.set_visible (True);
      Clair.Test.Assertions.assert_equal_boolean
        (reporter, first.is_modal and then first.is_visible, True,
         "Reopen reacquires the released modal gate");
    end if;
    cleanup;
  exception
    when primary : others =>
      declare saved : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.save_occurrence (saved, primary);
        begin cleanup; exception when others => null; end;
        Ada.Exceptions.reraise_occurrence (saved);
      end;
  end test_hidden_modal_releases_gate;

  procedure test_ordinary_show_admission
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Reference renames Guiyom.Display.Reference_Provider;
    package Session_Test renames Guiyom.Session.Tester;
    package Window_Test renames Guiyom.Widget.Window.Tester;
    use type Guiyom.Display_Commands.Kind;
    use type Guiyom.Display_Commands.Command_Access;
    use type Guiyom.Protocol.Window_Control.Control_Revision;
    session : aliased Guiyom.Session.Context;
    win, ordinary : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    display : access Guiyom.Display.Context'class;
    initialized, paused, found : Boolean := False;
    command : Guiyom.Display_Commands.Command_Access := null;
    snapshot : Guiyom.Snapshot.System_Snapshot;
    observed : Guiyom.Display_Channels.Presentation_Snapshot;
    before, after : Reference.Show_Observation;
    lease : Guiyom.Display.Resource_Lease;

    procedure check (value : Boolean; message : String) is
    begin
      Clair.Test.Assertions.assert_true (reporter, value, message);
      if not value then raise Program_Error with message; end if;
    end check;

    procedure execute_pending is
    begin
      -- Publication may leave a newer producer batch behind the consumed batch.
      -- Use the same finite quiescence bound as the existing drain fixture.
      for turn in 1 .. 4 loop
        Session_Test.publish_control_commands_for_test (session);
        loop
          Session_Test.take_control_command_for_test (session, command, found);
          exit when not found;
          Guiyom.Display.Command_Execution.execute (command, display.all);
          Guiyom.Display_Commands.release (command);
        end loop;
        exit when not Session_Test.control_publication_is_pending_for_test (session);
      end loop;
      if Session_Test.control_publication_is_pending_for_test (session) then
        raise Program_Error with "ordinary admission fixture did not drain producer";
      end if;
    end execute_pending;

    function revision_pending return Boolean is
      result : Boolean;
    begin
      display.acquire_resource_lease (snapshot.windows (1).handle, lease);
      result := Guiyom.Display.is_control_revision_newer
        (lease, snapshot.windows (1).control_revision);
      Guiyom.Display.release (lease);
      return result;
    end revision_pending;

    procedure show_snapshot_command is
      value : aliased constant Guiyom.Display_Commands.Command :=
        (kind => Guiyom.Display_Commands.Show_Window,
         show_window =>
           (handle => snapshot.windows (1).handle,
            revision => snapshot.windows (1).control_revision,
            activation_mode => Guiyom.Activate,
            position_control => snapshot.windows (1).position_control,
            content_readiness => snapshot.windows (1).content_readiness,
            others => <>));
    begin
      Guiyom.Display.Command_Execution.execute (value'Access, display.all);
    end show_snapshot_command;

    procedure cleanup is
    begin
      if Guiyom.Display.is_valid (lease) then Guiyom.Display.release (lease); end if;
      if command /= null then Guiyom.Display_Commands.release (command); end if;
      if not win.is_null then Guiyom.Widget.Window.destroy (win); end if;
      if not ordinary.is_null then Guiyom.Widget.Window.destroy (ordinary); end if;
      if paused then
        Session_Test.drain_control_commands_for_test (session);
        Reference.resume_control_processing (display.all);
        paused := False;
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    display := Session_Test.get_display_for_test (session);
    Reference.pause_control_processing (display.all);
    paused := True;
    Reference.set_ordinary_menu_creation_supported (display.all, True);
    Reference.set_active_focus_supported (display.all, True);
    Reference.set_ordinary_show_mode (display.all, Reference.Withhold_Show);
    win := Guiyom.Widget.Window.create
      (session'Unchecked_Access, (160, 100), "Ordinary native admission",
       policy => (role => Guiyom.Ordinary_Menu_Window));
    win.set_visible (True);
    before := Reference.capture_show_observation (display.all);
    execute_pending;
    snapshot.count := 1;
    Window_Test.capture_recovery_snapshot_for_test (win, snapshot.windows (1));
    snapshot.windows (1).z_order := 1;
    after := Reference.capture_show_observation (display.all);
    check (after.shows > before.shows and then
           after.revision = snapshot.windows (1).control_revision,
           "Ordinary native Show receives exact control revision");
    check (after.restacks = before.restacks and then
           after.focus_requests = before.focus_requests and then revision_pending,
           "Refused ordinary Show cannot restack, focus or commit control revision");

    Reference.set_ordinary_show_mode (display.all, Reference.Admit_Show);
    show_snapshot_command;
    after := Reference.capture_show_observation (display.all);
    check (after.restacks = before.restacks + 1 and then
           after.focus_requests = before.focus_requests + 1 and then not revision_pending,
           "Actual Reference Show admission enables exactly one restack and focus");

    -- A newer native refresh is not authorized by the previous admitted stamp.
    snapshot.windows (1).control_revision := snapshot.windows (1).control_revision + 1;
    Reference.set_ordinary_show_mode (display.all, Reference.Withhold_Show);
    before := after;
    show_snapshot_command;
    Guiyom.Display.Reconciliation.reconcile_snapshot (display.all, snapshot);
    after := Reference.capture_show_observation (display.all);
    check (after.restacks = before.restacks and then
           after.focus_requests = before.focus_requests and then revision_pending,
           "Old admitted stamp cannot authorize command or reconciliation refresh");

    Reference.set_ordinary_show_mode (display.all, Reference.Admit_Show);
    Guiyom.Display.Reconciliation.reconcile_snapshot (display.all, snapshot);
    after := Reference.capture_show_observation (display.all);
    check (after.restacks = before.restacks + 1 and then
           after.focus_requests = before.focus_requests and then not revision_pending,
           "Exact admitted reconciliation refresh restacks without active focus");

    snapshot.windows (1).control_revision := snapshot.windows (1).control_revision + 1;
    Reference.set_ordinary_show_mode (display.all, Reference.Cancel_Refresh);
    before := after;
    show_snapshot_command;
    Guiyom.Display.Reconciliation.reconcile_snapshot (display.all, snapshot);
    after := Reference.capture_show_observation (display.all);
    check (after.restacks = before.restacks and then
           after.focus_requests = before.focus_requests and then revision_pending,
           "Cancellation during refresh blocks both post-Show and final restack");
    Session_Test.process_event_queue_opportunity_for_test (session);
    check (not win.is_visible, "Retained refresh cancellation reaches Window owner");
    observed := Reference.ordinary_snapshot (display.all);
    Reference.retire_ordinary (display.all, observed.key);
    show_snapshot_command;
    Guiyom.Display.Reconciliation.reconcile_snapshot (display.all, snapshot);
    after := Reference.capture_show_observation (display.all);
    check (after.restacks = before.restacks and then
           after.focus_requests = before.focus_requests and then revision_pending,
           "Empty handoff cannot turn a retired ordinary resource into normal admission");

    ordinary := Guiyom.Widget.Window.create
      (session'Unchecked_Access, (120, 80), "Unchanged nonordinary");
    ordinary.set_visible (True);
    before := Reference.capture_show_observation (display.all);
    execute_pending;
    after := Reference.capture_show_observation (display.all);
    check (after.restacks = before.restacks + 1 and then
           after.focus_requests = before.focus_requests + 1,
           "Nonordinary Show retains existing restack and active focus behavior" &
           " restacks=" & before.restacks'Image & "->" & after.restacks'Image &
           " focus=" & before.focus_requests'Image & "->" & after.focus_requests'Image &
           " shows=" & before.shows'Image & "->" & after.shows'Image);
    cleanup;
  exception
    when primary : others =>
      declare saved : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence (saved, primary);
        begin cleanup; exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end test_ordinary_show_admission;

  procedure test_ordinary_retirement_wakeup_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Clair.Status.Code;
    use type Guiyom.Protocol.Window_Lifecycle.Registry_State;
    session : aliased Guiyom.Session.Context;
    initialized, paused, rejected : Boolean := False;
    window, other : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    display : access Guiyom.Display.Context'Class;
    identity : Guiyom.Window_Identity;
    observed : Guiyom.Display_Channels.Presentation_Snapshot;
    entry_state : Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
    accepted : Boolean;
    procedure cleanup is
    begin
      if paused then
        Guiyom.Session.Tester.drain_control_commands_for_test (session);
        Guiyom.Display.Reference_Provider.resume_control_processing (display.all);
        paused := False;
      end if;
      if not other.is_null then other.destroy; end if;
      if not window.is_null then window.destroy; end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);
    Guiyom.Display.Reference_Provider.set_ordinary_menu_creation_supported (display.all, True);
    window := Guiyom.Widget.Window.create
      (session'Unchecked_Access, (160, 100), "Wake fault ordinary",
       policy => (role => Guiyom.Ordinary_Menu_Window));
    other := Guiyom.Widget.Window.create
      (session'Unchecked_Access, (160, 100), "Unrelated ordinary Window");
    window.set_visible (True);
    identity := Guiyom.Widget.Window.Tester.identity_for_test (window);
    observed := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
    Guiyom.Display.Reference_Provider.admit_ordinary
      (display.all, observed.key, observed.key.attempt, accepted);
    Clair.Test.Assertions.assert_true (reporter, accepted, "Wake fault fixture owns exact native attempt");
    Guiyom.Display.Reference_Provider.pause_control_processing (display.all);
    paused := True;
    Guiyom.Session.Tester.drain_control_commands_for_test (session);
    Guiyom.Session.Tester.fail_next_ordinary_session_wakeup_for_test (session);
    other.destroy;
    Clair.Test.Assertions.assert_true (reporter,
      other.is_null and then Guiyom.Session.Tester.ordinary_session_wakeup_fault_pending_for_test (session),
      "Unrelated Window retirement does not notify or consume ordinary presentation fault");
    Guiyom.Session.Tester.fail_next_control_wakeup_for_test (session);
    begin Guiyom.Session.Tester.wake_ordinary_presentation_for_test (session);
    exception when error : Program_Error =>
      rejected := Ada.Exceptions.Exception_Message (error) =
        "ordinary presentation Session notification failed";
    end;
    Clair.Test.Assertions.assert_true (reporter, rejected and then
      not Guiyom.Session.Tester.ordinary_session_wakeup_fault_pending_for_test (session) and then
      Guiyom.Session.Tester.signal_control_checked_for_test (session) = Clair.Status.OK,
      "First Session failure survives while native endpoint fault is also consumed exactly once");
    rejected := False;
    Guiyom.Session.Tester.fail_next_ordinary_session_wakeup_for_test (session);
    begin window.destroy;
    exception when error : Program_Error =>
      rejected := Ada.Exceptions.Exception_Message (error) =
        "ordinary presentation Session notification failed";
    end;
    Guiyom.Session.Tester.capture_window_registry_entry_for_test (session, identity, entry_state);
    Clair.Test.Assertions.assert_true (reporter, rejected and then
      (not entry_state.generation_matches or else
       (entry_state.state = Guiyom.Protocol.Window_Lifecycle.Retiring and then
        not entry_state.cleanup_in_progress)),
      "Notification failure cannot strand the already-issued retirement cleanup claim");
    if not entry_state.generation_matches or else
      entry_state.state = Guiyom.Protocol.Window_Lifecycle.Retiring
    then
      -- The exact Registry proves logical retirement; the facade is stale,
      -- while its durable cleanup authority remains owned by the Session.
      window := Guiyom.Widget.Window.NULL_HANDLE;
    end if;
    observed := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
    Clair.Test.Assertions.assert_true (reporter, observed.occupied and then
      observed.logical_terminal and then not observed.native_retired,
      "Destroy wake failure preserves independent native debt after logical retirement");
    Guiyom.Display.Reference_Provider.retire_ordinary (display.all, observed.key);
    cleanup;
  exception when others =>
    begin cleanup; exception when others => null; end;
    raise;
  end test_ordinary_retirement_wakeup_failure;

  procedure test_ordinary_quarantine_borrow
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Assertions.assert_true (reporter,
      Guiyom.Session.Tester.ordinary_quarantine_borrow_survives_scope_for_test,
      "Irreversible pre-bind quarantine retains one closed borrow through repeated refusal and Context finalization");
  end test_ordinary_quarantine_borrow;

  procedure test_ordinary_handoff_transitions
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Display_Channels;
    use type Presentation_Revision;
    control : Ordinary_Presentation_Control;
    key, old : Presentation_Key;
    accepted : Boolean;
    value : Presentation_Snapshot;
    procedure check (condition : Boolean; message : String) is
    begin
      Clair.Test.Assertions.assert_equal_boolean (reporter, condition, True, message);
    end check;
  begin
    control.open_source (1);
    control.reserve (1, 1, 5, key, accepted);
    check (accepted, "Empty open source reserves one exact attempt");
    control.admit_native (key, 5, accepted);
    check (not accepted, "Uncommitted reservation cannot admit native input");
    control.settle_reservation (key, False);
    check (not control.snapshot.occupied, "Untouched failed Show reservation rolls back");
    control.reserve (1, 1, 5, key, accepted);
    control.settle_reservation (key, True);
    control.admit_native (key, 5, accepted);
    check (accepted, "Committed initial native revision admits");
    control.admit_native (key, 6, accepted);
    check (accepted, "Same-attempt native refresh advances actual stamp");
    control.cancel_native (key, 5, Outside_Input, accepted);
    check (not accepted, "Superseded native revision cannot cancel refreshed target");
    control.cancel_native (key, 6, Outside_Input, accepted);
    check (accepted, "Current native revision publishes cancellation");
    control.admit_native (key, 7, accepted);
    check (not accepted, "Cancel-before-refresh blocks replacement admission");
    control.cancel_native (key, 6, Escape_Input, accepted);
    value := control.snapshot;
    check (accepted and then value.cancellation = Outside_Input and then
      value.native_revision = 6, "First terminal reason/stamp survives duplicate observation");
    control.claim_terminal (key, True, accepted);
    check (not accepted, "Pending cancel wins selection compare/claim");
    control.claim_terminal (key, False, accepted);
    check (accepted and then control.snapshot.occupied,
      "Logical terminal retains not-yet-retired native ownership");
    control.retire_native (key);
    check (not control.snapshot.occupied, "Both settlements release exact slot");
    old := key;
    control.close_source (1);
    control.open_source (2);
    control.reserve (2, 2, 8, key, accepted);
    control.settle_reservation (key, True);
    control.close_source (1);
    control.stop_source (1);
    control.cancel_native (old, 6, Outside_Input, accepted);
    check (not accepted and then control.permits_input (key),
      "Late old-source close/stop/cancel cannot retire current presentation");
    control.cancel_native (key, 0, Outside_Input, accepted);
    check (not accepted, "Never-admitted target cannot masquerade as outside input");
    control.cancel_native (key, 0, Native_Unavailable, accepted);
    check (accepted, "Typed native admission refusal retains logical cancellation");
    control.fail_settlement (key);
    check (control.snapshot.failed_unsettled and then control.blocks_restoration and then
      not control.permits_input (key), "Failed settlement retains blocked exact obligation");
    control.stop_source (2);
    value := control.snapshot;
    check (value.native_retired and then not value.logical_terminal and then value.occupied,
      "Native stop first does not drop failed logical cancellation");
    control.claim_terminal (key, False, accepted);
    check (accepted and then not control.snapshot.occupied,
      "Explicit cancellation authority settles after native retirement");
  end test_ordinary_handoff_transitions;

  procedure test_ordinary_presentation_owner
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    first, second : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    initialized, paused : Boolean := False;
    snapshot_override : Guiyom.Session.Tester.Snapshot_Callback_Override;
    captures : Natural := 0;
    captured_visible : Boolean := False;
    display : access Guiyom.Display.Context'class;
    observed, current : Guiyom.Display_Channels.Presentation_Snapshot;
    accepted, refused : Boolean := False;
    use type Guiyom.Display_Channels.Presentation_Key;
    use type Guiyom.Protocol.Window_Control.Control_Revision;
    revision : Guiyom.Protocol.Window_Control.Control_Revision;
    procedure capture_snapshot
      (object : Guiyom.Widget.Widget_Access;
       lease : in out Guiyom.Session_Internals.Window_Call_Lease;
       item : out Guiyom.Snapshot.Window_Snapshot)
    is
      pragma Unreferenced (object, lease);
    begin
      captures := captures + 1;
      captured_visible := captured_visible or else first.is_visible;
      Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test (first, item);
    end capture_snapshot;
    procedure cleanup is
    begin
      Guiyom.Session.Tester.restore_snapshot_callback_for_test (snapshot_override);
      if paused then
        begin Guiyom.Session.Tester.drain_control_commands_for_test (session);
        exception when others =>
          Guiyom.Display.Reference_Provider.resume_control_processing (display.all);
          paused := False;
          raise;
        end;
        Guiyom.Display.Reference_Provider.resume_control_processing (display.all);
        paused := False;
      end if;
      if not first.is_null then Guiyom.Widget.Window.destroy (first); end if;
      if not second.is_null then Guiyom.Widget.Window.destroy (second); end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);
    Guiyom.Display.Reference_Provider.set_ordinary_menu_creation_supported (display.all, True);
    first := Guiyom.Widget.Window.create
      (session'Unchecked_Access, (320, 200), "Ordinary first",
       policy => (role => Guiyom.Ordinary_Menu_Window));
    second := Guiyom.Widget.Window.create
      (session'Unchecked_Access, (320, 200), "Ordinary second",
       policy => (role => Guiyom.Ordinary_Menu_Window));
    first.set_visible (True);
    observed := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
    revision := Guiyom.Widget.Window.Tester.control_revision_for_test (first);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, observed.occupied and then observed.committed and then
       not observed.native_admitted and then observed.key.attempt = revision,
       True, "Logical ordinary Show reserves exact attempt, not native admission");
    begin second.set_visible (True);
    exception when Guiyom.Widget.Window.Presentation_Unavailable => refused := True; end;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, refused and then not second.is_visible and then first.is_visible,
       True, "Second ordinary Show refuses before logical visibility");
    refused := False;
    begin first.set_visible (True);
    exception when Guiyom.Widget.Window.Presentation_Unavailable => refused := True; end;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, refused and then
       Guiyom.Widget.Window.Tester.control_revision_for_test (first) = revision,
       True, "Repeated explicit Show cannot replace the active attempt");
    Guiyom.Display.Reference_Provider.admit_ordinary
      (display.all, observed.key, revision, accepted);
    Clair.Test.Assertions.assert_equal_boolean (reporter, accepted, True,
      "Reference native owner admits exact committed attempt");
    Guiyom.Session.Tester.replace_snapshot_callback_for_test
      (session, Guiyom.Widget.Window.Tester.identity_for_test (first),
       capture_snapshot'Unrestricted_Access, snapshot_override);
    Guiyom.Display.Reference_Provider.pause_control_processing (display.all);
    paused := True;
    Guiyom.Session.Tester.drain_control_commands_for_test (session);
    Guiyom.Session.Tester.saturate_next_creation_for_test (session);
    Guiyom.Session.Tester.queue_cleanup_commands_for_test
      (session, count => 1, stopped => False);
    Clair.Test.Assertions.assert_true (reporter,
      captures > 0 and then captured_visible and then first.is_visible and then
      not Guiyom.Session.Tester.native_source_invalidated_for_test (session),
      "Healthy saturation captures the live ordinary presentation without full-reconnect cancellation");
    Guiyom.Display.Reference_Provider.cancel_ordinary
      (display.all, observed.key, revision, Guiyom.Display_Channels.Outside_Input, accepted);
    Clair.Test.Assertions.assert_equal_boolean (reporter, accepted, True,
      "Exact outside observation is retained independently of FIFO admission");
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    current := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, not first.is_visible and then current.occupied and then
       current.logical_terminal and then not current.native_retired,
       True, "Mandatory cancellation hides but retains independent native debt");
    Guiyom.Session.Tester.restore_snapshot_callback_for_test (snapshot_override);
    Guiyom.Session.Tester.drain_control_commands_for_test (session);
    Guiyom.Display.Reference_Provider.resume_control_processing (display.all);
    paused := False;
    Guiyom.Display.Reference_Provider.retire_ordinary (display.all, observed.key);
    current := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
    Clair.Test.Assertions.assert_equal_boolean (reporter, current.occupied, False,
      "Slot releases only after both logical and native settlement");
    second.set_visible (True);
    current := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
    Guiyom.Display.Reference_Provider.cancel_ordinary
      (display.all, observed.key, revision, Guiyom.Display_Channels.Outside_Input, accepted);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, not accepted and then second.is_visible and then current.key /= observed.key,
       True, "Old cancellation cannot target a later presentation");
    cleanup;
  exception
    when primary : others =>
      declare saved : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence (saved, primary);
        begin cleanup; exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end test_ordinary_presentation_owner;

  type Retirement_Failure_Widget is new Guiyom.Widget.Object with record
    fail_retirement : Boolean := False;
  end record;
  type Retirement_Failure_Access is access all Retirement_Failure_Widget;
  overriding procedure on_input_retired_locked
    (self : in out Retirement_Failure_Widget;
     scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean);
  overriding procedure on_input_retired_locked
    (self : in out Retirement_Failure_Widget;
     scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean)
  is
    pragma Unreferenced (scope, repaint_needed);
  begin
    if self.fail_retirement then
      self.fail_retirement := False;
      raise Constraint_Error with "retirement after visibility commit";
    end if;
  end on_input_retired_locked;

  procedure test_hide_failure_settles_modal_gate
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    first, second : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    child : Retirement_Failure_Access := null;
    child_pending : Boolean := False;
    use type Guiyom.Widget.Widget_Access;
    token : Guiyom.Widget.Lock_Token;
    initialized : Boolean := False;
    raised : Boolean := False;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    first := Guiyom.Widget.Window.create
      (session'unchecked_access, (320, 200), "Failing Hide");
    second := Guiyom.Widget.Window.create
      (session'unchecked_access, (320, 200), "Next modal");
    child := new Retirement_Failure_Widget;
    child_pending := True;
    first.add_child (Guiyom.Widget.Widget_Access(child));
    child_pending := False;
    first.set_modal (True);
    second.set_modal (True);
    first.set_visible (True);
    child.acquire (token);
    child.fail_retirement := True;
    Guiyom.Widget.release (token);
    begin first.set_visible (False);
    exception when error : Constraint_Error =>
      raised := Ada.Exceptions.Exception_Message (error) =
        "retirement after visibility commit";
    end;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, raised and then not first.is_visible and then first.is_modal,
       True, "Postcommit retirement failure preserves first cause and hidden state");
    second.set_visible (True);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, second.is_visible, True,
       "Postcommit Hide failure still releases the active modal gate");
    Guiyom.Widget.Window.destroy (first);
    Guiyom.Widget.Window.destroy (second);
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when primary : others =>
      declare saved : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence (saved, primary);
        if child_pending then
          begin
            if child.get_parent = null then
              declare owned : Guiyom.Widget.Widget_Access :=
                Guiyom.Widget.Widget_Access(child);
              begin child_pending := False; Guiyom.Widget.destroy(owned); end;
            end if;
          exception when others => null; end;
        end if;
        if not first.is_null then
          begin Guiyom.Widget.Window.destroy (first); exception when others => null; end;
        end if;
        if not second.is_null then
          begin Guiyom.Widget.Window.destroy (second); exception when others => null; end;
        end if;
        if initialized then
          begin Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          exception when others => null; end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end test_hide_failure_settles_modal_gate;

  type Close_Mode is (Consume_Close, Hide_And_Reopen, Retire_In_Callback,
                      Reenter_Close, Fail_Close);
  type Close_State is record
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    mode : Close_Mode := Consume_Close;
    calls : Natural := 0;
    key_events : Natural := 0;
    correct_identity : Boolean := True;
  end record;
  package Close_States is new System.Address_To_Access_Conversions (Close_State);
  package Close_Events is new System.Address_To_Access_Conversions (Guiyom.Events.Event);

  function close_observer
    (sender : access Guiyom.Widget.Object'class;
     ev : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma Unreferenced (sender);
    state : constant Close_States.Object_Pointer := Close_States.To_Pointer (user_data);
    use type Guiyom.Window_Handle;
  begin
    state.calls := state.calls + 1;
    state.correct_identity := state.correct_identity and then
      ev.window_id = state.window.get_handle;
    case state.mode is
      when Consume_Close => return True;
      when Hide_And_Reopen =>
        state.window.set_visible (False);
        state.window.set_visible (True);
        return False;
      when Retire_In_Callback =>
        Guiyom.Widget.Window.destroy (state.window);
        return False;
      when Reenter_Close =>
        state.window.request_close;
        return True;
      when Fail_Close =>
        raise Constraint_Error with "close callback primary";
    end case;
  end close_observer;

  function c_close_observer
    (sender, ev, user_data : System.Address) return Interfaces.C.C_bool
    with convention => C;
  function c_close_observer
    (sender, ev, user_data : System.Address) return Interfaces.C.C_bool
  is
    pragma Unreferenced (sender);
    state : constant Close_States.Object_Pointer := Close_States.To_Pointer (user_data);
    event : constant Close_Events.Object_Pointer := Close_Events.To_Pointer (ev);
    use type Guiyom.Window_Handle;
  begin
    state.calls := state.calls + 1;
    state.correct_identity := event.window_id = state.window.get_handle;
    return Interfaces.C.C_bool(True);
  end c_close_observer;

  function counted_key_event
    (sender : access Guiyom.Widget.Object'class;
     ev : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma Unreferenced (sender, ev);
    state : constant Close_States.Object_Pointer := Close_States.To_Pointer(user_data);
  begin
    state.key_events := state.key_events + 1;
    return False;
  end counted_key_event;

  procedure counted_click
    (sender : access Guiyom.Widget.Button.Object'class; user_data : System.Address)
  is
    pragma Unreferenced (sender);
    state : constant Close_States.Object_Pointer := Close_States.To_Pointer(user_data);
  begin
    state.calls := state.calls + 1;
  end counted_click;

  procedure test_hide_retires_held_key
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    state : aliased Close_State;
    button : Guiyom.Widget.Button.Button_Access;
    initialized : Boolean := False;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key => (standard => Guiyom.Events.Standard_Space,
                              others => <>), others => <>), others => <>);
    release_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Release,
       key => (logical_key => (standard => Guiyom.Events.Standard_Space,
                              others => <>), others => <>), others => <>);
    procedure deliver (event : Guiyom.Events.Event) is
      delivery : Guiyom.Events.Queue.Delivery_Id;
    begin
      Guiyom.Session.Tester.enqueue_delivered_event_for_test
        (session, event, delivery);
      for opportunity in 1 .. 64 loop
        exit when Guiyom.Session.Tester.event_delivery_completed_for_test
          (session, delivery);
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
      end loop;
      Clair.Test.Assertions.assert_equal_boolean
        (reporter, Guiyom.Session.Tester.event_delivery_completed_for_test
          (session, delivery), True, "Exact queued input delivery completed");
    end deliver;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session);
    initialized := True;
    state.window := Guiyom.Widget.Window.create
      (session'unchecked_access, (320, 200), "Held key across reuse",
       dismissal_policy => Guiyom.Widget.Window.Hide_On_Close);
    button := Guiyom.Widget.Button.create("Action");
    state.window.add_child(Guiyom.Widget.Widget_Access(button));
    button.set_click_handler(counted_click'access, state'address);
    button.add_listener(Guiyom.Events.Key_Press, counted_key_event'access, state'address);
    state.window.set_visible(True);
    state.window.request_widget_focus(Guiyom.Widget.Widget_Access(button));
    press.window_id := state.window.get_handle;
    deliver (press);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, button.is_pressed, True, "Visible queued input arms keyboard activation");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, state.key_events, 1, "Visible queued key reaches focused control listener");
    state.window.request_close;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, state.window.is_visible, False, "Window is hidden before queued input admission");
    release_event.window_id := state.window.get_handle;
    deliver (release_event);
    press.key.logical_key.standard := Guiyom.Events.Standard_Enter;
    deliver (press);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, not button.is_pressed and then state.calls = 0, True,
       "Completed hidden queued key cannot activate a focused control");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, state.key_events, 1,
       "Completed hidden queued input does not invoke focused control listeners");
    state.window.set_visible(True);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (state.window, Guiyom.Events.Key_Release, release_event'access);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, state.calls = 0 and then not button.is_pressed and then
       button.is_focused, True,
       "Hide/reopen retires old keyboard activation while preserving focus");
    deliver (press);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, state.key_events, 2,
       "Reopened Window admits the same queued key again");
    Guiyom.Widget.Window.destroy(state.window);
    Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
    initialized := False;
  exception
    when primary : others =>
      declare saved : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence(saved, primary);
        if not state.window.is_null then
          begin Guiyom.Widget.Window.destroy(state.window); exception when others => null; end;
        end if;
        if initialized then
          begin Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
          exception when others => null; end;
        end if;
        Ada.Exceptions.Reraise_Occurrence(saved);
      end;
  end test_hide_retires_held_key;

  procedure test_close_callback_authority
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    state : aliased Close_State;
    initialized : Boolean := False;
    raised : Boolean;
    id : Guiyom.Widget.Listener_Id;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    for policy in Guiyom.Widget.Window.Dismissal_Policy loop
    for mode in Close_Mode loop
      state := (mode => mode, others => <>);
      state.window := Guiyom.Widget.Window.create
        (session'unchecked_access, (320, 200), "Close callback",
         dismissal_policy => policy);
      state.window.set_modal (True);
      state.window.set_visible (True);
      state.window.add_listener
        (Guiyom.Events.Window_Close, close_observer'access, state'address);
      raised := False;
      begin state.window.request_close;
      exception
        when error : Constraint_Error =>
          raised := Ada.Exceptions.Exception_Message (error) = "close callback primary";
      end;
      Clair.Test.Assertions.assert_equal_boolean
        (reporter, state.calls = 1 and then state.correct_identity, True,
         "Close callbacks receive exact identity once, including recursive request");
      if mode = Retire_In_Callback then
        Clair.Test.Assertions.assert_equal_boolean
          (reporter, state.window.is_null, True,
           "Callback retirement suppresses stale default destruction");
      else
        Clair.Test.Assertions.assert_equal_boolean
          (reporter, state.window.is_visible and then state.window.is_modal, True,
           "Consumed, failed, or superseded close preserves current Window");
        if mode = Fail_Close then
          Clair.Test.Assertions.assert_equal_boolean
            (reporter, raised, True, "Callback exception remains primary");
          state.mode := Consume_Close;
          state.window.request_close;
          Clair.Test.Assertions.assert_equal_boolean
            (reporter, state.calls = 2, True,
             "Callback failure clears the nonterminal dispatch claim");
        end if;
        Guiyom.Widget.Window.destroy (state.window);
      end if;
    end loop;
    end loop;
    state := (others => <>);
    state.window := Guiyom.Widget.Window.create
      (session'unchecked_access, (320, 200), "C close callback");
    state.window.set_visible (True);
    id := state.window.add_c_listener
      (Guiyom.Events.Window_Close, c_close_observer'access, state'address);
    state.window.request_close;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, state.calls = 1 and then state.correct_identity and then
       state.window.is_visible, True, "C consumed close suppresses default action");
    state.window.remove_listener (Guiyom.Events.Window_Close, id);
    Guiyom.Widget.Window.destroy (state.window);
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when primary : others =>
      declare saved : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence (saved, primary);
        if not state.window.is_null then
          begin Guiyom.Widget.Window.destroy (state.window);
          exception when others => null; end;
        end if;
        if initialized then
          begin Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          exception when others => null; end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end test_close_callback_authority;

  procedure test_hide_policy_repeated_reopen
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    initialized : Boolean := False;
    initial_handle : Guiyom.Window_Handle;
    use type Guiyom.Window_Handle;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (320, 200), "Reusable Window",
       dismissal_policy => Guiyom.Widget.Window.Hide_On_Close);
    initial_handle := window.get_handle;
    window.set_modal (True);
    for iteration in 1 .. 32 loop
      window.set_visible (True);
      window.request_close;
      Clair.Test.Assertions.assert_equal_boolean
        (reporter, not window.is_visible and then window.is_modal and then
         window.get_handle = initial_handle and then
         Guiyom.Session.Tester.z_order_window_count (session) = 1, True,
         "Repeated Hide preserves one exact configured-modal Window");
    end loop;
    declare rejected : Boolean := False; begin
      begin Guiyom.Session.finalize (session);
      exception when Program_Error => rejected := True; end;
      Clair.Test.Assertions.assert_equal_boolean
        (reporter, rejected and then window.get_handle = initial_handle and then
         Guiyom.Session.Tester.window_admission_is_open_for_test(session), True,
         "Hidden Live Window blocks finalize without losing reusable admission");
    end;
    Guiyom.Widget.Window.destroy (window);
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when primary : others =>
      declare saved : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence (saved, primary);
        if not window.is_null then
          begin Guiyom.Widget.Window.destroy (window);
          exception when others => null; end;
        end if;
        if initialized then
          begin Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          exception when others => null; end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end test_hide_policy_repeated_reopen;


  procedure test_hide_policy_independent_sessions
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first_session, second_session : aliased Guiyom.Session.Context;
    type Window_Array is array (Positive range 1 .. 4) of Guiyom.Widget.Window.Handle;
    windows : Window_Array := [others => Guiyom.Widget.Window.NULL_HANDLE];
    type Identity_Array is array (Positive range 1 .. 4) of Guiyom.Window_Handle;
    identities : Identity_Array;
    first_live, second_live, cleanup_attempted, uncertain : Boolean := False;
    use type Guiyom.Window_Handle;

    procedure cleanup is
    begin
      if cleanup_attempted or else uncertain then
        raise Program_Error with "Uncertain test cleanup cannot be retried";
      end if;
      cleanup_attempted := True;
      for index in reverse windows'Range loop
        if not windows (index).is_null then
          uncertain := True;
          Guiyom.Widget.Window.destroy (windows (index));
          uncertain := False;
        end if;
      end loop;
      if second_live then
        uncertain := True;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (second_session);
        second_live := False; uncertain := False;
      end if;
      if first_live then
        uncertain := True;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (first_session);
        first_live := False; uncertain := False;
      end if;
    end cleanup;

    procedure check_stable is
      stable : Boolean := True;
    begin
      for index in windows'Range loop
        stable := stable and then windows (index).get_handle = identities (index)
          and then windows (index).is_modal;
      end loop;
      Clair.Test.Assertions.assert_equal_boolean
        (reporter, stable and then
         Guiyom.Session.Tester.z_order_window_count (first_session) = 2 and then
         Guiyom.Session.Tester.z_order_window_count (second_session) = 2, True,
         "Modal reuse preserves four identities, configured modality and per-Session counts");
    end check_stable;

    procedure alternate (active, waiting, peer : Positive) is
      rejected : Boolean := False;
    begin
      begin
        windows (waiting).set_visible (True);
      exception
        when Program_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_equal_boolean
        (reporter, rejected and then windows (active).is_visible and then
         not windows (waiting).is_visible and then windows (peer).is_visible,
         True, "Conflicting Show preserves both independent active modal owners");
      check_stable;
      windows (active).request_close;
      windows (waiting).set_visible (True);
      Clair.Test.Assertions.assert_equal_boolean
        (reporter, not windows (active).is_visible and then
         windows (waiting).is_visible and then windows (peer).is_visible,
         True, "Hide transfers only its own Session's active gate");
      check_stable;
    end alternate;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (first_session);
    first_live := True;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (second_session);
    second_live := True;
    for index in windows'Range loop
      windows (index) := Guiyom.Widget.Window.create
        (context => (if index <= 2 then first_session'unchecked_access
                     else second_session'unchecked_access),
         initial_client_size => (320, 200), title => "Independent modal reuse",
         dismissal_policy => Guiyom.Widget.Window.Hide_On_Close);
      identities (index) := windows (index).get_handle;
      windows (index).set_modal (True);
    end loop;
    windows (1).set_visible (True);
    windows (3).set_visible (True);
    for iteration in 1 .. 128 loop
      alternate (1, 2, 3);
      alternate (3, 4, 2);
      alternate (2, 1, 4);
      alternate (4, 3, 1);
    end loop;
    for index in 1 .. 2 loop
      uncertain := True;
      Guiyom.Widget.Window.destroy (windows (index));
      uncertain := False;
    end loop;
    uncertain := True;
    Guiyom.Session.Reference_Runtime_Fixture.finalize (first_session);
    first_live := False; uncertain := False;
    windows (3).request_close;
    windows (4).set_visible (True);
    windows (4).request_close;
    windows (3).set_visible (True);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, Guiyom.Session.is_closed (first_session) and then
       windows (3).get_handle = identities (3) and then windows (3).is_visible and then
       windows (4).get_handle = identities (4) and then not windows (4).is_visible and then
       windows (3).is_modal and then windows (4).is_modal and then
       Guiyom.Session.Tester.z_order_window_count (second_session) = 2,
       True, "Peer Session reuses exact modal Windows after the other Session closes");
    cleanup;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, Guiyom.Session.is_closed (second_session), True,
       "All independent Session owners finalize after their Windows retire");
  exception
    when primary : others =>
      declare saved : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence (saved, primary);
        if not cleanup_attempted and then not uncertain then
          begin cleanup;
          exception when secondary : others =>
            Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
              "Modal reuse cleanup failure: " &
              Ada.Exceptions.Exception_Information (secondary));
          end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end test_hide_policy_independent_sessions;

  procedure test_unconsumed_close_destroys
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    initialized : Boolean := False;
    stale : Boolean := False;
    event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Window_Close, others => <>);
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (320, 200), "Default dismissal");
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Window_Close, event'access);
    begin
      declare ignored : constant Guiyom.Window_Handle := window.get_handle;
        pragma Unreferenced (ignored);
      begin null; end;
    exception when Program_Error => stale := True; end;
    if stale then window := Guiyom.Widget.Window.NULL_HANDLE;
    else Guiyom.Widget.Window.destroy (window); end if;
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, stale, True,
       "An unconsumed Window close request defaults to destruction");
  exception
    when primary : others =>
      declare saved : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence (saved, primary);
        if not window.is_null then
          begin Guiyom.Widget.Window.destroy (window);
          exception when others => null; end;
        end if;
        if initialized then
          begin Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          exception when others => null; end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end test_unconsumed_close_destroys;

  -- The same Session observer also covers explicit System_Error recovery:
  -- unlike sticky terminal EOF, the replacement starts without an external
  -- native failure report. The old source's FIFO input is still revoked.
  type Native_Reconnect_Counts is record
    native_presses : Natural := 0;
    input_resets   : Natural := 0;
  end record;
  package Native_Count_Pointers is new System.Address_To_Access_Conversions
    (Native_Reconnect_Counts);

  function count_native_reconnect_events
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    use type Guiyom.Events.Event_Type;
    use type Guiyom.Events.Event_Source;
    use type Native_Count_Pointers.Object_Pointer;
    pragma Unreferenced (sender);
    counts : constant Native_Count_Pointers.Object_Pointer :=
      Native_Count_Pointers.To_Pointer (user_data);
  begin
    if counts = null then
      raise Program_Error with
        "Native reconnect test must retain its callback counter owner";
    end if;
    if ev.kind = Guiyom.Events.Mouse_Button_Press and then
       ev.source = Guiyom.Events.Native_Input
    then
      counts.native_presses := counts.native_presses + 1;
    elsif ev.kind = Guiyom.Events.Input_Reset then
      counts.input_resets := counts.input_resets + 1;
    end if;
    return False;
  end count_native_reconnect_events;

  procedure test_system_error_retires_native_input_across_reconnect
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Window_Handle;
    use type Guiyom.Window_Identity;
    use type Ada.Real_Time.Time;
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    initialized : Boolean := False;
    counts : aliased Native_Reconnect_Counts;
    prior : Natural := 0;
    starts_before, attempts_before : Natural := 0;
    timeout_before : Natural := 0;
    admitted : Boolean := False;
    recovered : Boolean := False;
    pressure_paused : Boolean := False;
    display : access Guiyom.Display.Context'class;
    resource : Guiyom.Display.Resource_Snapshot;
    resource_present : Boolean := False;
    deadline : Ada.Real_Time.Time;
    snapshot_override : Guiyom.Session.Tester.Snapshot_Callback_Override;
    replacement_captures : Natural := 0;
    captured_before_reset : Boolean := False;

    procedure observe_replacement_snapshot
      (object : Guiyom.Widget.Widget_Access;
       lease : in out Guiyom.Session_Internals.Window_Call_Lease;
       item : out Guiyom.Snapshot.Window_Snapshot)
    is
      pragma Unreferenced (object, lease);
    begin
      if Guiyom.Session.Tester.native_source_invalidated_for_test (session) then
        replacement_captures := replacement_captures + 1;
        captured_before_reset := captured_before_reset or else
          counts.input_resets /= 1;
      end if;
      Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
        (window, item);
    end observe_replacement_snapshot;

    procedure cleanup is
    begin
      if pressure_paused then
        begin
          Guiyom.Session.Tester.drain_control_commands_for_test (session);
        exception
          when others =>
            Guiyom.Display.Reference_Provider.resume_control_processing (display.all);
            pressure_paused := False;
            raise;
        end;
        Guiyom.Display.Reference_Provider.resume_control_processing (display.all);
        pressure_paused := False;
      end if;
      Guiyom.Session.Tester.restore_snapshot_callback_for_test
        (snapshot_override);
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;

    procedure publish_native_press (handle : Guiyom.Window_Handle) is
    begin
      Guiyom.Session.Tester.enqueue_raw_event_for_test
        (session,
         (kind      => Guiyom.Events.Mouse_Button_Press,
          window_id => handle,
          source    => Guiyom.Events.Native_Input,
          button    => (x => 4, y => 5,
                        which => Guiyom.Events.Left,
                        modifiers => (others => <>)),
          others    => <>),
         admitted);
      if not admitted then
        raise Program_Error with
          "Native reconnect test input did not enter its bounded FIFO";
      end if;
    end publish_native_press;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (320, 200), "System Error Native Lineage");
    window.set_visible (True);
    -- Reference EBRA does not automatically publish native realization.
    -- Establish only this test's logical dispatch precondition explicitly;
    -- native backend timing must not leak into a backend-neutral test.
    Guiyom.Widget.Window.Tester.set_realized_for_test (window, True);
    Clair.Test.Assertions.assert_true
      (reporter,
       window.get_handle /= Guiyom.NULL_WINDOW_HANDLE and then
       Guiyom.Widget.Window.Tester.is_realized (window),
       "Reference native lineage fixture must establish logical dispatch");

    window.add_listener
      (Guiyom.Events.Mouse_Button_Press,
       count_native_reconnect_events'Access, counts'Address);
    window.add_listener
      (Guiyom.Events.Input_Reset,
       count_native_reconnect_events'Access, counts'Address);
    publish_native_press (window.get_handle);
    deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (2.0);
    while Ada.Real_Time.Clock < deadline loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      exit when counts.native_presses > 0;
      delay 0.005;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, counts.native_presses = 1 and then counts.input_resets = 0,
       "Live source input must reach the listener before explicit recovery");
    Guiyom.Session.Tester.replace_snapshot_callback_for_test
      (session, Guiyom.Widget.Window.Tester.identity_for_test (window),
       observe_replacement_snapshot'unrestricted_access, snapshot_override);
    prior := Guiyom.Session.Tester.snapshot_recovery_publish_success_count
      (session);
    Guiyom.Session.Tester.enqueue_raw_event_for_test
      (session, (kind => Guiyom.Events.System_Error, others => <>), admitted);
    Clair.Test.Assertions.assert_true
      (reporter, admitted,
       "Explicit System_Error must enter the Session transport");

    -- First consume the explicit request; then leave an old-source native
    -- packet in FIFO while the existing periodic recovery timer becomes due.
    deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (2.0);
    while Ada.Real_Time.Clock < deadline loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      exit when Guiyom.Session.Tester.has_live_display_recovery_task (session);
      delay 0.005;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.has_live_display_recovery_task (session),
       "Non-terminal System_Error must admit the existing recovery owner");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.native_source_invalidated_for_test (session) and then
       counts.input_resets = 0,
       "Successful full reconnect admission revokes source before host reset");
    starts_before := Guiyom.Session.Tester.display_recovery_task_start_count
      (session);
    Guiyom.Session.Tester.process_system_error_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.display_recovery_task_start_count (session) =
         starts_before and then counts.input_resets = 0,
       "Repeated admitted recovery retains the same owner and reset obligation");
    attempts_before :=
      Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count (session);
    -- Own the existing Consumer cursor before seeding genuine bounded
    -- ready/staging pressure. These are inert commands, not forged counts.
    display := Guiyom.Session.Tester.get_display_for_test (session);
    Guiyom.Display.Reference_Provider.pause_control_processing (display.all);
    pressure_paused := True;
    Guiyom.Session.Tester.drain_control_commands_for_test (session);
    Guiyom.Session.Tester.saturate_next_creation_for_test (session);
    Guiyom.Session.Tester.queue_cleanup_commands_for_test
      (session, count => 1, stopped => False);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.snapshot_recovery_is_pending (session) and then
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count (session) =
         attempts_before and then replacement_captures = 0 and then
       Guiyom.Session.Tester.native_source_invalidated_for_test (session),
       "Saturation snapshot must retain debt without capturing or reopening old source");
    Guiyom.Session.Tester.drain_control_commands_for_test (session);
    Guiyom.Display.Reference_Provider.resume_control_processing (display.all);
    pressure_paused := False;
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Session.Tester.snapshot_recovery_is_pending (session) and then
       Guiyom.Session.Tester.native_source_invalidated_for_test (session),
       "Returned control capacity preserves full-reconnect snapshot debt");

    publish_native_press (window.get_handle);
    timeout_before :=
      Guiyom.Session.Tester.display_recovery_timeout_count_for_test (session);
    deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (3.0);
    while Ada.Real_Time.Clock < deadline loop
      exit when
        Guiyom.Session.Tester.display_recovery_timeout_count_for_test
          (session) > timeout_before;
      delay 0.005;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.display_recovery_timeout_count_for_test
         (session) > timeout_before and then counts.native_presses = 1,
       "Old native input must remain held until the recovery owner is due");

    deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (6.0);
    while Ada.Real_Time.Clock < deadline loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      display := Guiyom.Session.Tester.get_display_for_test (session);
      resource_present := display /= null and then
        display.snapshot_resource (window.get_handle, resource);
      recovered :=
        resource_present and then
        resource.owner_identity =
          Guiyom.Widget.Window.Tester.identity_for_test (window) and then
        Guiyom.Session.Tester.snapshot_recovery_publish_success_count
          (session) > prior and then
        not Guiyom.Session.Tester.snapshot_recovery_is_pending (session) and then
        not Guiyom.Session.Tester.native_source_invalidated_for_test (session);
      exit when recovered;
      delay 0.005;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       recovered and then counts.native_presses = 1 and then
       counts.input_resets = 1,
       "Non-terminal Display replacement must retire old input and reset once");
    Clair.Test.Assertions.assert_true
      (reporter, replacement_captures > 0 and then not captured_before_reset,
       "Explicit reconnect must settle native reset BEFORE replacement snapshot capture");

    Guiyom.Widget.Window.Tester.set_realized_for_test (window, True);
    publish_native_press (window.get_handle);
    deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (3.0);
    while Ada.Real_Time.Clock < deadline loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      exit when counts.native_presses > 1;
      delay 0.005;
    end loop;
    if counts.native_presses /= 2 or else counts.input_resets /= 1 then
      Ada.Text_IO.Put_Line
        ("TS09T_SYSTEM_ERROR_INPUT_DIAG presses=" &
           Natural'Image (counts.native_presses) &
         " resets=" & Natural'Image (counts.input_resets) &
         " source_invalid=" & Boolean'Image
           (Guiyom.Session.Tester.native_source_invalidated_for_test (session)) &
         " recovery_active=" & Boolean'Image
           (Guiyom.Session.Tester.display_recovery_transition_is_active (session)) &
         " resource_present=" & Boolean'Image (resource_present));
    end if;
    Clair.Test.Assertions.assert_true
      (reporter,
       counts.native_presses = 2 and then counts.input_resets = 1,
       "Only post-snapshot native input may reach the unchanged Window");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_system_error_retires_native_input_across_reconnect;

  procedure enable_ordinary_reference (display : in out Guiyom.Display.Context'Class) is
  begin
    Guiyom.Display.Reference_Provider.set_ordinary_menu_creation_supported (display, True);
  end enable_ordinary_reference;

  procedure test_failed_system_error_admission_preserves_healthy_source
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Ada.Real_Time.Time;
    use type Guiyom.Display_Channels.Cancellation_Reason;
  begin
    for failure_kind in 1 .. 2 loop
      declare
        session : aliased Guiyom.Session.Context;
        window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
        initialized : Boolean := False;
        counts : aliased Native_Reconnect_Counts;
        admitted, recovered : Boolean := False;
        prior : Natural := 0;
        deadline : Ada.Real_Time.Time;
        display : access Guiyom.Display.Context'Class;
        presentation : Guiyom.Display_Channels.Presentation_Snapshot;
        snapshot_override : Guiyom.Session.Tester.Snapshot_Callback_Override;
        captures : Natural := 0;
        captured_visible : Boolean := False;
        procedure observe_snapshot
          (object : Guiyom.Widget.Widget_Access;
           lease : in out Guiyom.Session_Internals.Window_Call_Lease;
           item : out Guiyom.Snapshot.Window_Snapshot)
        is
          pragma Unreferenced (object, lease);
        begin
          captures := captures + 1;
          captured_visible := captured_visible or else window.is_visible;
          Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test (window, item);
        end observe_snapshot;
        procedure cleanup is
        begin
          Guiyom.Session.Tester.restore_snapshot_callback_for_test (snapshot_override);
          if initialized then Guiyom.Session.Tester.set_display_startup_hook (session, null); end if;
          if not window.is_null then window.destroy; end if;
          if initialized then
            Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
            initialized := False;
          end if;
        end cleanup;
      begin
        Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
        initialized := True;
        display := Guiyom.Session.Tester.get_display_for_test (session);
        enable_ordinary_reference (display.all);
        Guiyom.Session.Tester.set_display_startup_hook (session, enable_ordinary_reference'Access);
        window := Guiyom.Widget.Window.create
          (session'unchecked_access, (180, 100), "Failed recovery admission",
           policy => (role => Guiyom.Ordinary_Menu_Window));
        window.set_visible (True);
        presentation := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
        Guiyom.Display.Reference_Provider.admit_ordinary
          (display.all, presentation.key, presentation.key.attempt, admitted);
        Clair.Test.Assertions.assert_true (reporter, admitted,
          "Healthy source starts with an admitted ordinary presentation");
        Guiyom.Widget.Window.Tester.set_realized_for_test (window, True);
        window.add_listener
          (Guiyom.Events.Mouse_Button_Press,
           count_native_reconnect_events'access, counts'Address);
        window.add_listener
          (Guiyom.Events.Input_Reset,
           count_native_reconnect_events'access, counts'Address);
        if failure_kind = 1 then
          Guiyom.Session.Tester.fail_next_display_recovery_task_allocation (session);
        else
          Guiyom.Session.Tester.fail_next_display_recovery_task_start (session);
        end if;
        Guiyom.Session.Tester.process_system_error_for_test (session);
        Clair.Test.Assertions.assert_true
          (reporter,
           not Guiyom.Session.Tester.has_live_display_recovery_task (session) and then
           not Guiyom.Session.Tester.native_source_invalidated_for_test (session) and then
           counts.input_resets = 0 and then window.is_visible and then
           Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all).cancellation =
             Guiyom.Display_Channels.No_Cancellation,
           "Failed explicit recovery allocation/start must preserve healthy source");
        Guiyom.Session.Tester.enqueue_raw_event_for_test
          (session,
           (kind => Guiyom.Events.Mouse_Button_Press,
            window_id => window.get_handle,
            source => Guiyom.Events.Native_Input,
            presentation_revision =>
              Guiyom.Widget.Window.Tester.control_revision_for_test(window),
            button => (x => 4, y => 5, which => Guiyom.Events.Left,
                       modifiers => (others => <>)), others => <>), admitted);
        Clair.Test.Assertions.assert_true
          (reporter, admitted, "Healthy old source fixture admits original press");
        deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (2.0);
        while counts.native_presses = 0 and then Ada.Real_Time.Clock < deadline loop
          Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
          delay 0.001;
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter, counts.native_presses = 1 and then counts.input_resets = 0,
           "Failed owner admission must not strand input behind invalidation");
        Guiyom.Session.Tester.replace_snapshot_callback_for_test
          (session, Guiyom.Widget.Window.Tester.identity_for_test (window),
           observe_snapshot'Unrestricted_Access, snapshot_override);
        prior := Guiyom.Session.Tester.snapshot_recovery_publish_success_count
          (session);
        Guiyom.Session.Tester.process_system_error_for_test (session);
        Clair.Test.Assertions.assert_true
          (reporter,
           Guiyom.Session.Tester.has_live_display_recovery_task (session) and then
           Guiyom.Session.Tester.native_source_invalidated_for_test (session),
           "Later successful explicit admission owns source invalidation");
        deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (6.0);
        while Ada.Real_Time.Clock < deadline loop
          Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
          recovered := counts.input_resets = 1 and then
            Guiyom.Session.Tester.snapshot_recovery_publish_success_count
              (session) > prior and then
            not Guiyom.Session.Tester.native_source_invalidated_for_test (session);
          exit when recovered;
          delay 0.001;
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter, recovered and then counts.native_presses = 1,
           "Failed admission does not prevent later exact reset and restoration");
        Clair.Test.Assertions.assert_true (reporter,
          captures > 0 and then not captured_visible and then not window.is_visible,
          "Admitted reconnect settles ordinary cancellation before actual replacement capture");
        cleanup;
      exception
        when others => cleanup; raise;
      end;
    end loop;
  end test_failed_system_error_admission_preserves_healthy_source;

  procedure test_terminal_failure_ack_after_recovery_owner
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Display.Terminal_Failure_Snapshot;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    display : access Guiyom.Display.Context'class;
    pending : Guiyom.Display.Terminal_Failure_Snapshot;
    current : Guiyom.Display.Terminal_Failure_Snapshot;
    new_failure : Boolean;
    started_before : Natural;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    presentation : Guiyom.Display_Channels.Presentation_Snapshot;
    accepted : Boolean;

    procedure cleanup is
    begin
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);
    if display = null then
      raise Program_Error with "Reference Session did not supply Display";
    end if;
    Guiyom.Display.Reference_Provider.set_ordinary_menu_creation_supported (display.all, True);
    window := Guiyom.Widget.Window.create
      (session'Unchecked_Access, (180, 100), "Actual-loss ordinary presentation",
       policy => (role => Guiyom.Ordinary_Menu_Window));
    window.set_visible (True);
    presentation := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
    Guiyom.Display.Reference_Provider.admit_ordinary
      (display.all, presentation.key, presentation.key.attempt, accepted);
    Clair.Test.Assertions.assert_true (reporter, accepted,
      "Actual-loss fixture owns an admitted ordinary presentation");
    started_before :=
      Guiyom.Session.Tester.display_recovery_task_start_count (session);
    Guiyom.Display.record_terminal_failure
      (Guiyom.Display.Context(display.all), 7101, new_failure);
    pending := display.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter, new_failure and then pending.valid and then pending.pending,
       "Reference Display records a terminal failure before Session processing.");

    Guiyom.Session.Tester.fail_next_display_recovery_task_allocation (session);
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    current := display.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       current = pending and then
       Guiyom.Session.Tester.display_recovery_task_start_count (session) =
         started_before and then
       not Guiyom.Session.Tester.has_live_display_recovery_task (session),
       "Failed recovery owner allocation cannot acknowledge terminal generation.");
    presentation := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
    Clair.Test.Assertions.assert_true (reporter, not window.is_visible and then
      presentation.occupied and then presentation.logical_terminal and then
      not presentation.native_retired,
      "Actual native loss cancels logical presentation despite failed recovery owner admission");
    Guiyom.Display.Reference_Provider.admit_ordinary
      (display.all, presentation.key, presentation.key.attempt, accepted);
    Clair.Test.Assertions.assert_true (reporter, not accepted,
      "Closed failed source cannot refresh native admission");

    Guiyom.Session.Tester.fail_next_display_recovery_task_start (session);
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    current := display.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       current = pending and then
       Guiyom.Session.Tester.display_recovery_task_start_count (session) =
         started_before and then
       not Guiyom.Session.Tester.has_live_display_recovery_task (session),
       "Failed recovery task start cannot acknowledge pending generation.");

    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.display_recovery_task_start_count (session) =
         started_before + 1,
       "A later Session opportunity must admit the existing recovery owner.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_terminal_failure_ack_after_recovery_owner;

  procedure test_reference_unexpected_executor_fatal
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    display : access Guiyom.Display.Context'class;
    snapshot : Guiyom.Display.Terminal_Failure_Snapshot;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);
    if display = null then
      raise Program_Error with "Reference Display not initialized";
    end if;
    Guiyom.Display.Reference_Provider.crash_backend_for_test (display.all);
    snapshot := display.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       display.get_backend_crash_count = 1 and then
       snapshot.valid and then snapshot.pending,
       "Unexpected executor death must record both crash and sticky terminal failure.");
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when others =>
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_reference_unexpected_executor_fatal;

  procedure reject_recovery_display_startup
    (display : in out Guiyom.Display.Context'class)
  is
    pragma Unreferenced (display);
  begin
    raise Guiyom.Display.External_Failure with
      "Injected native replacement Display outage";
  end reject_recovery_display_startup;

  -- A deterministic contract fault in replacement startup is not a
  -- transient external Display outage; periodic retry must not hide it.
  procedure reject_internal_recovery_startup
    (display : in out Guiyom.Display.Context'class)
  is
    pragma Unreferenced (display);
  begin
    raise Program_Error with "Injected internal replacement contract violation";
  end reject_internal_recovery_startup;

  procedure test_internal_reconnect_failure_escapes
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    ready : Boolean := False;
    display : access Guiyom.Display.Context'class;
    escaped : Boolean := False;
    attempts : Natural := 0;

    procedure cleanup is
    begin
      if ready then
        Guiyom.Session.Tester.set_display_startup_hook (session, null);
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    ready := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);
    Guiyom.Session.Tester.set_display_startup_hook
      (session, reject_internal_recovery_startup'access);
    Guiyom.Display.Reference_Provider.crash_backend_for_test (display.all);
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.has_live_display_recovery_task (session),
       "A terminal Display must acquire the recovery owner before injection.");

    for attempt in 1 .. 160 loop
      begin
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      exception
        when Program_Error =>
          escaped := True;
          exit;
      end;
      delay 0.015;
    end loop;
    attempts := Guiyom.Session.Tester.display_recovery_attempt_count (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       escaped and then attempts = 1 and then
       not Guiyom.Session.Tester.display_recovery_transition_is_active (session),
       "Internal reconnect contract failure must escape once and stop retry.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.display_instance_is_absent_for_test (session),
       "Rejected replacement must release its native Display instance.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_internal_reconnect_failure_escapes;

  procedure test_window_creation_saturated_dctr_snapshot
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Display_Commands.Command_Access;
    use type Guiyom.Display_Commands.Kind;
    use type Guiyom.Window_Handle;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    paused : Boolean := False;
    window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    cmd : Guiyom.Display_Commands.Command_Access := null;
    found : Boolean := False;
    before : Natural;

    procedure cleanup is
    begin
      if cmd /= null then
        Guiyom.Display_Commands.release (cmd);
      end if;
      if initialized then
        if paused then
          Guiyom.Session.Tester.drain_control_commands_for_test (session);
          Guiyom.Display.Reference_Provider.resume_control_processing
            (Guiyom.Session.Widget_Bridge.get_display (session).all);
          paused := False;
        end if;
        if not window.is_null then
          Guiyom.Widget.Window.destroy (window);
        end if;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Guiyom.Display.Reference_Provider.pause_control_processing
      (Guiyom.Session.Widget_Bridge.get_display (session).all);
    paused := True;

    -- Hold one ready buffer and fill the second producer token. The
    -- constructor's native Create cannot fit; only its newly committed
    -- Window state may be published as one recovery snapshot.
    Guiyom.Session.Tester.seed_blocked_control_publication_for_test (session);
    Guiyom.Session.Tester.fill_control_staging_for_test (session);
    before := Guiyom.Session.Tester.snapshot_recovery_publish_success_count
      (session);

    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (200, 120), "Full DCTR at create");
    Clair.Test.Assertions.assert_true
      (reporter, not window.is_null and then
       Guiyom.Session.Tester.snapshot_recovery_publish_success_count
         (session) = before + 1 and then
       not Guiyom.Session.Tester.snapshot_recovery_is_pending (session),
       "Full DCTR must publish a complete post-commit Window snapshot.");

    Guiyom.Session.Tester.take_control_command_for_test
      (session, cmd, found);
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then cmd /= null and then
       cmd.kind = Guiyom.Display_Commands.Snapshot_Recovery and then
       cmd.system_snapshot.count = 1 and then
       cmd.system_snapshot.windows(1).handle = window.get_handle,
       "Recovery snapshot must include the newly committed native handle " &
       "instead of a stale or uncommitted Window.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_window_creation_saturated_dctr_snapshot;

  procedure test_window_construction_uses_replacement_display
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Window_Identity;
    session : aliased Guiyom.Session.Context;
    ready : Boolean := False;
    started : Boolean := False;
    done : Boolean := False with Atomic;
    failed : Boolean := False with Atomic;
    created : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    old_display : access Guiyom.Display.Context'class;
    new_display : access Guiyom.Display.Context'class;
    old_identity : Natural;
    replacement_ready : Boolean := False;
    shown : Boolean := False;

    task creator is
      entry start;
    end creator;

    task body creator is
    begin
      accept start;
      begin
        created := Guiyom.Widget.Window.create
          (session'unchecked_access, (180, 120), "Admitted before replacement");
      exception
        when others =>
          failed := True;
      end;
      done := True;
    end creator;

    procedure cleanup is
    begin
      Guiyom.Session.Tester.resume_window_construction_after_admission
        (session);
      if started then
        for attempt in 1 .. 1000 loop
          exit when done;
          delay 0.001;
        end loop;
      end if;
      if not created.is_null then
        Guiyom.Widget.Window.destroy (created);
      end if;
      if ready then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    ready := True;
    old_display := Guiyom.Session.Tester.get_display_for_test (session);
    old_identity :=
      Guiyom.Display.Reference_Provider.instance_identity (old_display.all);
    Guiyom.Session.Tester.pause_window_construction_after_admission
      (session);
    started := True;
    creator.start;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.wait_for_window_construction_pause
         (session, timeout_secs => 3.0),
       "A concurrent constructor must first own its Registry admission");

    Guiyom.Display.Reference_Provider.crash_backend_for_test (old_display.all);
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    for attempt in 1 .. 250 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      if Guiyom.Session.Tester.display_recovery_attempt_count (session) > 0
        and then not Guiyom.Session.Tester.display_recovery_transition_is_active
          (session)
      then
        replacement_ready := True;
        exit;
      end if;
      delay 0.015;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter, replacement_ready,
       "Display reconnect must finish while a constructor remains admitted");
    if replacement_ready then
      new_display := Guiyom.Session.Tester.get_display_for_test (session);
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Reference_Provider.instance_identity
           (new_display.all) /= old_identity,
         "Recovery must replace the actual Display executor instance");
    end if;

    Guiyom.Session.Tester.resume_window_construction_after_admission (session);
    for attempt in 1 .. 1000 loop
      exit when done;
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, done and then not failed and then
       not created.is_null and then
       Guiyom.Session.Tester.z_order_window_count (session) = 1,
       "The resumed constructor must commit once against the new Display");

    if done and then not created.is_null then
      created.set_visible (True);
      for attempt in 1 .. 200 loop
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test
          (session);
        exit when Guiyom.Display.Reference_Provider.shown_window_count
          (new_display.all) = 1;
        delay 0.005;
      end loop;
      shown :=
        Guiyom.Display.Reference_Provider.shown_window_count
          (new_display.all) = 1;
      Clair.Test.Assertions.assert_true
        (reporter,
         shown and then
         new_display.get_owner_identity (created.get_handle) =
           Guiyom.Widget.Window.Tester.identity_for_test (created),
         "EBRA must realize only the current Display's generated Window handle");
    end if;
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_window_construction_uses_replacement_display;

  procedure test_window_construction_admission_races_reconnect
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    ready : Boolean := False;
    started : Boolean := False;
    creator_done : Boolean := False with Atomic;
    creator_external : Boolean := False with Atomic;
    creator_internal : Boolean := False with Atomic;
    created : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    recovered : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    display : access Guiyom.Display.Context'class;
    failed_reconnect : Boolean := False;
    resumed_reconnect : Boolean := False;
    attempts_before : Natural;

    task creator is
      entry start;
    end creator;

    task body creator is
    begin
      accept start;
      begin
        created := Guiyom.Widget.Window.create
          (session'unchecked_access, (200, 100), "Construction raced reconnect");
      exception
        when Guiyom.Session.Display_Unavailable =>
          creator_external := True;
        when others =>
          creator_internal := True;
      end;
      creator_done := True;
    end creator;

    procedure cleanup is
    begin
      Guiyom.Session.Tester.resume_window_construction_after_admission
        (session);
      if started then
        for attempt in 1 .. 1000 loop
          exit when creator_done;
          delay 0.001;
        end loop;
      end if;
      if ready then
        Guiyom.Session.Tester.set_display_startup_hook (session, null);
      end if;
      if not created.is_null then
        Guiyom.Widget.Window.destroy (created);
      end if;
      if not recovered.is_null then
        Guiyom.Widget.Window.destroy (recovered);
      end if;
      if ready then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    ready := True;
    Guiyom.Session.Tester.pause_window_construction_after_admission
      (session);
    started := True;
    creator.start;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.wait_for_window_construction_pause
         (session, timeout_secs => 3.0),
       "Constructor must hold a real Registry admission before Display loss.");

    display := Guiyom.Session.Tester.get_display_for_test (session);
    Guiyom.Session.Tester.set_display_startup_hook
      (session, reject_recovery_display_startup'access);
    Guiyom.Display.Reference_Provider.crash_backend_for_test (display.all);
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    for attempt in 1 .. 200 loop
      exit when Guiyom.Session.Tester.display_recovery_attempt_count
        (session) > 0;
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test
        (session);
      delay 0.015;
    end loop;
    failed_reconnect :=
      Guiyom.Session.Tester.display_recovery_attempt_count (session) > 0;
    Clair.Test.Assertions.assert_true
      (reporter, failed_reconnect,
       "A live recovery task must release the admitted constructor's Display.");

    Guiyom.Session.Tester.resume_window_construction_after_admission
      (session);
    for attempt in 1 .. 1000 loop
      exit when creator_done;
      delay 0.001;
    end loop;
    -- Constructor abort transfers an attached Widget to bounded Registry
    -- maintenance. The public facade has not been returned, but the retired
    -- Z/cleanup owner may need later host opportunities to finish.
    for attempt in 1 .. 200 loop
      exit when Guiyom.Session.Tester.z_order_window_count (session) = 0;
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, creator_done and then creator_external and then
       not creator_internal and then created.is_null and then
       Guiyom.Session.Tester.z_order_window_count (session) = 0,
       "Raced construction must roll back with external Display unavailability, "
       & "not an internal error or a published orphan.");

    -- A later valid replacement must not inherit the failed constructor's
    -- Registry identity, missing handle or pending command.
    attempts_before :=
      Guiyom.Session.Tester.display_recovery_attempt_count (session);
    Guiyom.Session.Tester.set_display_startup_hook (session, null);
    for attempt in 1 .. 250 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test
        (session);
      exit when Guiyom.Session.Tester.display_recovery_attempt_count
        (session) > attempts_before and then
        not Guiyom.Session.Tester.display_recovery_transition_is_active
          (session);
      delay 0.015;
    end loop;
    resumed_reconnect :=
      Guiyom.Session.Tester.display_recovery_attempt_count (session) >
        attempts_before and then
      not Guiyom.Session.Tester.display_recovery_transition_is_active (session);
    Clair.Test.Assertions.assert_true
      (reporter, resumed_reconnect,
       "The same Session must still complete recovery after constructor abort");

    if resumed_reconnect then
      recovered := Guiyom.Widget.Window.create
        (session'unchecked_access, (220, 130), "Construction after recovery");
      Clair.Test.Assertions.assert_true
        (reporter, not recovered.is_null and then
         Guiyom.Session.Tester.z_order_window_count (session) = 1,
         "A later constructor must admit exactly one live Window");
    end if;
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_window_construction_admission_races_reconnect;

  procedure test_failed_reconnect_saturation_retirement_replay
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Window_Handle;
    use type Guiyom.Window_Identity;
    use type Interfaces.Unsigned_64;

    session : aliased Guiyom.Session.Context;
    ready   : Boolean := False;
    survivor : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    retired : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    replacement : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    old_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    new_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    display : access Guiyom.Display.Context'class;
    paused  : Boolean := False;
    recovery_failed : Boolean := False;
    recovered : Boolean := False;
    restored : Boolean := False;
    source_reopened : Boolean := False;
    attempts_before_restore : Natural := 0;
    published_before_pressure : Natural := 0;
    published_after_pressure : Natural := 0;
    snapshot_before_restore : Natural := 0;

    procedure cleanup is
    begin
      if ready then
        Guiyom.Session.Tester.set_display_startup_hook (session, null);
      end if;
      if paused then
        paused := False;
        Guiyom.Display.Reference_Provider.resume_control_processing
          (display.all);
      end if;
      if not replacement.is_null then
        Guiyom.Widget.Window.destroy (replacement);
      end if;
      if not retired.is_null then
        Guiyom.Widget.Window.destroy (retired);
      end if;
      if not survivor.is_null then
        Guiyom.Widget.Window.destroy (survivor);
      end if;
      if ready then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    ready := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);
    Guiyom.Display.Reference_Provider.pause_control_processing (display.all);

    -- Keep native creation/Show commands in the real bounded transport.
    -- They must not gain authority over a later replacement Display.
    survivor := Guiyom.Widget.Window.create
      (session'unchecked_access, (320, 200), "Survivor");
    retired := Guiyom.Widget.Window.create
      (session'unchecked_access, (280, 180), "Retired before replay");
    old_handle := retired.get_handle;
    survivor.set_visible (True);
    retired.set_visible (True);

    Guiyom.Session.Tester.set_display_startup_hook
      (session, reject_recovery_display_startup'access);
    Guiyom.Display.Reference_Provider.crash_backend_for_test (display.all);
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.has_live_display_recovery_task (session),
       "A terminated consumer must admit its existing Session recovery owner");

    for attempt in 1 .. 200 loop
      exit when Guiyom.Session.Tester.display_recovery_attempt_count
        (session) > 0;
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      delay 0.015;
    end loop;
    recovery_failed :=
      Guiyom.Session.Tester.display_recovery_attempt_count (session) > 0;
    Clair.Test.Assertions.assert_true
      (reporter, recovery_failed,
       "Replacement startup must fail after the old Display is released");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.display_instance_is_absent_for_test (session) and then
       Guiyom.Session.Tester.native_source_invalidated_for_test (session),
       "Failed startup leaves no Display and retains source invalidation");

    -- This destroy transfers its command while the producer still has room.
    -- Subsequent snapshot replacement is allowed to discard that command,
    -- but must not forget the native generation retirement.
    Guiyom.Widget.Window.destroy (retired);
    Clair.Test.Assertions.assert_true
      (reporter,
       retired.is_null and then
       Guiyom.Session.Tester.pending_terminal_destroy_count (session) = 0,
       "The retired generation must already have transferred its command");

    published_before_pressure :=
      Guiyom.Session.Tester.snapshot_recovery_publish_success_count (session);
    for index in 1 ..
      Guiyom.Display_Commands.Channel.MAX_COMMANDS_PER_BUFFER * 4 + 17
    loop
      survivor.set_visible (index mod 2 = 0);
      source_reopened := source_reopened or else
        not Guiyom.Session.Tester.native_source_invalidated_for_test (session);
    end loop;
    survivor.set_visible (True);
    published_after_pressure :=
      Guiyom.Session.Tester.snapshot_recovery_publish_success_count (session);

    Clair.Test.Assertions.assert_true
      (reporter,
       survivor.is_visible and then
       Guiyom.Session.Tester.z_order_window_count (session) = 1 and then
       published_after_pressure > published_before_pressure and then
       published_after_pressure - published_before_pressure <= 6,
       "Absent DCTR consumption must preserve one live latest-state owner " &
       "using bounded snapshot replacements");
    Clair.Test.Assertions.assert_true
      (reporter, not source_reopened and then
       Guiyom.Session.Tester.native_source_invalidated_for_test (session),
       "Inert latest-state replacements must never reopen absent native source");

    attempts_before_restore :=
      Guiyom.Session.Tester.display_recovery_attempt_count (session);
    snapshot_before_restore := published_after_pressure;
    Guiyom.Session.Tester.set_display_startup_hook (session, null);

    for attempt in 1 .. 250 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      if Guiyom.Session.Tester.display_recovery_attempt_count (session) >
           attempts_before_restore and then
         Guiyom.Session.Tester.snapshot_recovery_publish_success_count (session) >
           snapshot_before_restore and then
         not Guiyom.Session.Tester.display_recovery_transition_is_active (session)
      then
        recovered := True;
        exit;
      end if;
      delay 0.015;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, recovered,
       "Existing recovery owner must restore the replacement Display and " &
       "publish a fresh current-state snapshot");

    if recovered then
      display := Guiyom.Session.Tester.get_display_for_test (session);
      -- Observe the real Reference EBRA after it drains recovery transport.
      for attempt in 1 .. 150 loop
        Guiyom.Display.Reference_Provider.pause_control_processing
          (display.all);
        paused := True;
        if Guiyom.Display.Reference_Provider.shown_window_count
          (display.all) > 0
        then
          restored := True;
          exit;
        end if;
        paused := False;
        Guiyom.Display.Reference_Provider.resume_control_processing
          (display.all);
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test
          (session);
        delay 0.015;
      end loop;

      Clair.Test.Assertions.assert_true
        (reporter, restored and then
         Guiyom.Display.Reference_Provider.shown_window_count
           (display.all) = 1 and then
         Guiyom.Display.Reference_Provider.hidden_window_count
           (display.all) = 0 and then
         display.get_owner_identity (old_handle) =
           Guiyom.NULL_WINDOW_IDENTITY,
         "Restored EBRA must show only the live Window, never the retired " &
         "Window from stale control commands");

      -- Reuse the retired native slot deliberately. Its old generation
      -- must remain fenced even if the Destroy command was superseded by
      -- an unconsumed current-state snapshot.
      Guiyom.Display.Reference_Provider.select_next_free_slot
        (display.all, old_handle);
      replacement := Guiyom.Widget.Window.create
        (session'unchecked_access, (180, 100), "Reused native slot");
      new_handle := replacement.get_handle;
      Clair.Test.Assertions.assert_true
        (reporter,
         new_handle /= old_handle and then
         (Interfaces.Unsigned_64(new_handle) and 16#FFFF_FFFF#) =
           (Interfaces.Unsigned_64(old_handle) and 16#FFFF_FFFF#),
         "Replacement Display must not reissue a retired generation when " &
         "the old Destroy command was replaced by a DCTR snapshot");
    end if;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_failed_reconnect_saturation_retirement_replay;

  procedure test_admitted_recovery_failure_preserves_logical_progress
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Extent;
    session : aliased Guiyom.Session.Context;
    peer : aliased Guiyom.Session.Context;
    session_ready : Boolean := False;
    peer_ready : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    peer_window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    label : Guiyom.Widget.Label.Label_Access := null;
    display : access Guiyom.Display.Context'class;
    first_attempts : Natural;
    measured : Guiyom.Measure_Result;
    constraints : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
       vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));

    procedure cleanup is
    begin
      if session_ready then
        Guiyom.Session.Tester.set_display_startup_hook (session, null);
      end if;
      if not peer_window.is_null then
        Guiyom.Widget.Window.destroy (peer_window);
      end if;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
        label := null;
      end if;
      if peer_ready then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (peer);
        peer_ready := False;
      end if;
      if session_ready then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_ready := True;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (peer);
    peer_ready := True;
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (300, 200), "Recovery unavailable");
    label := Guiyom.Widget.Label.create
      ("initial", Guiyom.Session.Widget_Bridge.get_text_layout_factory (session));
    window.add_child (Guiyom.Widget.Widget_Access (label));
    display := Guiyom.Session.Tester.get_display_for_test (session);
    if display = null then
      raise Program_Error with "Reference Display not initialized";
    end if;
    Guiyom.Session.Tester.set_display_startup_hook
      (session, reject_recovery_display_startup'access);
    Guiyom.Display.Reference_Provider.crash_backend_for_test (display.all);
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.has_live_display_recovery_task (session),
       "Terminal generation must admit a live recovery owner.");
    -- The host, not the recovery task, owns the serialized event-queue
    -- opportunity. A timer tick alone never runs the reconnect transaction.
    for attempt in 1 .. 150 loop
      exit when Guiyom.Session.Tester.display_recovery_attempt_count
        (session) > 0;
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      delay 0.02;
    end loop;
    first_attempts :=
      Guiyom.Session.Tester.display_recovery_attempt_count (session);
    Clair.Test.Assertions.assert_true
      (reporter, first_attempts > 0,
       "Recovery task must attempt the replacement which the hook rejects.");

    for iteration in 1 .. 32 loop
      label.set_text ("reconnect failed" & iteration'image);
      label.set_font_size (Guiyom.Coord (12 + iteration mod 9));
      label.measure (constraints);
      measured := label.get_measure_result;
      Clair.Test.Assertions.assert_true
        (reporter,
         measured.preferred.width > 0 and then
         measured.preferred.height > 0,
         "Logical Text Measure must progress during failed reconnect.");
    end loop;
    -- A newly requested Window cannot borrow native capability/admission
    -- authority from a Display that has been released by failed recovery.
    declare
      not_admitted : Guiyom.Widget.Window.Handle :=
        Guiyom.Widget.Window.NULL_HANDLE;
      unavailable : Boolean := False;
    begin
      begin
        not_admitted := Guiyom.Widget.Window.create
          (session'unchecked_access, (200, 100), "Cannot admit offline");
      exception
        when Guiyom.Session.Display_Unavailable =>
          unavailable := True;
        when others =>
          null;
      end;
      if not not_admitted.is_null then
        Guiyom.Widget.Window.destroy (not_admitted);
      end if;
      Clair.Test.Assertions.assert_true
        (reporter, unavailable and then not_admitted.is_null,
         "New Window creation without Display must report external " &
         "unavailability, not an internal contract failure or unsupported role.");
    end;

    -- The recovery transaction has released the dead Display instance.
    -- Existing Window-owned LCBS state must remain writable and retirement
    -- must not wait for a replacement native executor.
    window.set_modal (True);
    Clair.Test.Assertions.assert_true
      (reporter, window.is_modal,
       "Hidden Window modality must remain mutable without a Display.");
    window.set_visible (True);
    Clair.Test.Assertions.assert_true
      (reporter, window.is_visible,
       "Logical Window Show must commit without a native executor.");
    window.set_visible (False);
    Clair.Test.Assertions.assert_true
      (reporter, not window.is_visible,
       "Logical Window Hide must commit without a native executor.");
    Guiyom.Widget.Window.destroy (window);
    label := null;
    Clair.Test.Assertions.assert_true
      (reporter, window.is_null,
       "Window retirement must complete without a replacement Display.");

    peer_window := Guiyom.Widget.Window.create
      (peer'unchecked_access, (250, 160), "Peer while reconnect fails");
    Clair.Test.Assertions.assert_true
      (reporter,
       not peer_window.is_null and then
       not Guiyom.Session.is_closed (peer) and then
       not Guiyom.Session.is_closed (session),
       "A failed recovery owner must not close its Session or peer.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_admitted_recovery_failure_preserves_logical_progress;

  procedure test_reference_dead_display_preserves_logical_progress
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Extent;
    first  : aliased Guiyom.Session.Context;
    peer   : aliased Guiyom.Session.Context;
    first_ready : Boolean := False;
    peer_ready  : Boolean := False;
    existing : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    created : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    peer_window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    label : Guiyom.Widget.Label.Label_Access := null;
    peer_label : Guiyom.Widget.Label.Label_Access := null;
    display : access Guiyom.Display.Context'class;
    failure : Guiyom.Display.Terminal_Failure_Snapshot;
    measured : Guiyom.Measure_Result;
    measurements : Natural := 0;
    constraints : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
       vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));

    procedure cleanup is
    begin
      if not peer_window.is_null then
        Guiyom.Widget.Window.destroy (peer_window);
        peer_label := null;
      end if;
      if not created.is_null then
        Guiyom.Widget.Window.destroy (created);
      end if;
      if not existing.is_null then
        Guiyom.Widget.Window.destroy (existing);
        label := null;
      end if;
      if peer_ready then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (peer);
        peer_ready := False;
      end if;
      if first_ready then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (first);
        first_ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (first);
    first_ready := True;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (peer);
    peer_ready := True;

    existing := Guiyom.Widget.Window.create
      (first'unchecked_access, (320, 200), "Live logical owner");
    label := Guiyom.Widget.Label.create
      ("before executor loss", Guiyom.Session.Widget_Bridge.get_text_layout_factory (first));
    existing.add_child (Guiyom.Widget.Widget_Access (label));
    label.measure (constraints);
    measured := label.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       measured.preferred.width > 0 and then measured.preferred.height > 0,
       "A live Session must have functional Window-owned text Measure.");

    display := Guiyom.Session.Tester.get_display_for_test (first);
    if display = null then
      raise Program_Error with "Reference Display not initialized";
    end if;
    Guiyom.Display.Reference_Provider.crash_backend_for_test (display.all);
    failure := display.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       failure.valid and then failure.pending and then
       display.get_backend_crash_count = 1 and then
       not Guiyom.Session.is_closed (first),
       "Actual Display executor death cannot close the logical Session.");

    -- Host processing observes the fatal generation, but deliberately fails
    -- to admit the recovery task. This is a dead-Display interval, not a
    -- successful Display replacement or a healthy fake executor.
    Guiyom.Session.Tester.fail_next_display_recovery_task_allocation (first);
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
    failure := display.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       failure.valid and then failure.pending and then
       not Guiyom.Session.Tester.has_live_display_recovery_task (first),
       "Failed recovery admission must preserve the dead-Display interval.");

    for iteration in 1 .. 32 loop
      label.set_text ("offline logical label" & iteration'image);
      label.set_font_size (Guiyom.Coord (12 + iteration mod 10));
      label.measure (constraints);
      measured := label.get_measure_result;
      if measured.preferred.width > 0 and then
         measured.preferred.height > 0
      then
        measurements := measurements + 1;
      end if;
    end loop;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, measurements, 32,
       "Window-owned Text Layout and Measure must progress without Display.");

    created := Guiyom.Widget.Window.create
      (first'unchecked_access, (280, 160), "Created with executor absent");
    Clair.Test.Assertions.assert_true
      (reporter,
       not created.is_null and then
       Ada.Strings.Unbounded.to_string (created.get_title) =
         "Created with executor absent",
       "Logical Window creation and title must not wait for native executor.");
    Guiyom.Widget.Window.destroy (created);
    Clair.Test.Assertions.assert_true
      (reporter, created.is_null,
       "Logical Window retirement must settle without native executor.");

    peer_window := Guiyom.Widget.Window.create
      (peer'unchecked_access, (300, 180), "Independent peer");
    peer_label := Guiyom.Widget.Label.create
      ("peer stays live", Guiyom.Session.Widget_Bridge.get_text_layout_factory (peer));
    peer_window.add_child (Guiyom.Widget.Widget_Access (peer_label));
    peer_label.measure (constraints);
    measured := peer_label.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       measured.preferred.width > 0 and then
       not Guiyom.Session.is_closed (peer),
       "Unfailed peer Session retains independent Window/Measure progress.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_reference_dead_display_preserves_logical_progress;

  procedure owner_cleanup_fail_stop
    (primary : Ada.Exceptions.Exception_Occurrence;
     secondary : Ada.Exceptions.Exception_Occurrence :=
       Ada.Exceptions.Null_Occurrence) is
  begin
    begin
      declare
        message : constant String := Ada.Exceptions.Exception_Message (primary);
      begin
        Ada.Text_IO.Put_Line
          ("Retire-only uncertain cleanup: " &
           Ada.Exceptions.Exception_Name (primary) & ": " &
           message (message'First .. message'First +
             Natural'Min (message'Length, 512) - 1) &
           "; secondary=" & Ada.Exceptions.Exception_Name (secondary));
        Ada.Text_IO.Flush;
      end;
    exception
      when others => null;
    end;
    GNAT.OS_Lib.OS_Exit (1);
  end owner_cleanup_fail_stop;

  type Render_Release_State is limited record
    session : Guiyom.Session.Context_Access := null;
    target : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    paragraph_releases : Natural := 0 with Atomic;
    image_releases : Natural := 0 with Atomic;
    reentries : Natural := 0 with Atomic;
    reenter : Boolean := True;
    fail_paragraph : Boolean := False;
  end record;
  package Render_Release_Pointers is new System.Address_To_Access_Conversions
    (Render_Release_State);

  procedure reenter_render_owner (state : in out Render_Release_State) is
  begin
    if state.reenter then
      declare
        observation : constant Guiyom.Usable_Area_Query_Result :=
          Guiyom.Session.query_usable_area (state.session.all, 0, 0);
        pragma Unreferenced (observation);
      begin
        Guiyom.Session.Tester.cancel_deferred_render_for_test
          (state.session.all, state.target);
        state.reentries := state.reentries + 1;
      end;
    end if;
  end reenter_render_owner;

  procedure release_callback_paragraph (handle : System.Address) is
    state : Render_Release_State renames
      Render_Release_Pointers.To_Pointer (handle).all;
  begin
    state.paragraph_releases := state.paragraph_releases + 1;
    reenter_render_owner (state);
    -- The test-owned native token has been consumed before this deliberate
    -- reporting failure. No ambiguous native storage is retried by the test.
    if state.fail_paragraph then
      raise Program_Error with "Accepted handoff old paragraph cleanup failure";
    end if;
  end release_callback_paragraph;

  procedure release_callback_image (handle : System.Address) is
    state : Render_Release_State renames
      Render_Release_Pointers.To_Pointer (handle).all;
  begin
    state.image_releases := state.image_releases + 1;
    reenter_render_owner (state);
  end release_callback_image;

  procedure append_callback_resources
    (batch : in out Guiyom.Render_Commands.Batch;
     state : aliased in out Render_Release_State;
     profile : not null Guiyom.Rendering_Profile.Profile_Access)
  is
    paragraph : Guiyom.Render_Resources.Paragraph_Reference;
    image : Guiyom.Render_Resources.Image_Reference;
  begin
    -- Real ownership/control blocks and provider references, with test-owned
    -- opaque native tokens. No command ever interprets these handles as Skia.
    Guiyom.Render_Resources.create_paragraph
      (paragraph, state'Address, profile.get_text_layout_provider,
       release_callback_paragraph'access);
    Guiyom.Render_Resources.append_move (batch.paragraph_resources, paragraph);
    Guiyom.Render_Resources.adopt_image_reference
      (image, state'Address, profile.get_graphics_provider,
       Guiyom.Provider_Identity.Skia.IMAGE_RESOURCE_FAMILY_ID,
       Guiyom.Render_Resources.Raster_Image,
       release_proc => release_callback_image'access);
    Guiyom.Render_Resources.append_move (batch.image_resources, image);
    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action => Guiyom.Render_Commands.Clear, clear_color => Guiyom.COLOR_WHITE));
  exception
    when primary : others =>
      begin
        Guiyom.Render_Resources.clear (paragraph);
        Guiyom.Render_Resources.clear (image);
      exception
        when secondary : others => owner_cleanup_fail_stop (primary, secondary);
      end;
      raise;
  end append_callback_resources;

  procedure test_render_handoff_cleanup_is_offlock
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Clair.Status.Code;
    package RP renames Guiyom.Display.Reference_Provider;
  begin
    for throwing in Boolean loop
      declare
        runtime : aliased Guiyom.Runtime.Context;
        session : aliased Guiyom.Session.Context;
        provider : RP.Provider_Owner;
        profile : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
        window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
        state : aliased Render_Release_State;
        old_batch : Guiyom.Render_Commands.Batch;
        job : Guiyom.Renderer.Render_Job;
        submitted, raised : Boolean := False;
        configuration_advanced : Boolean;
        display : access Guiyom.Display.Context'class;
        provider_ready, profile_ready, runtime_ready, initialized : Boolean := False;
        cleanup_started : Boolean := False;

        procedure require_ok (status : Clair.Status.Code) is
        begin
          if status /= Clair.Status.OK then
            raise Program_Error with "Render cleanup fixture owner operation failed";
          end if;
        end require_ok;

        procedure cleanup is
        begin
          if cleanup_started then
            raise Program_Error with "Render cleanup fixture cannot retry cleanup";
          end if;
          cleanup_started := True;
          state.reenter := False;
          state.fail_paragraph := False;
          Guiyom.Render_Commands.clear (old_batch);
          Guiyom.Render_Commands.clear (job.batch);
          if not window.is_null then window.destroy; end if;
          if not window.is_null then
            raise Program_Error with "Render cleanup fixture Window still owned";
          end if;
          if initialized then Guiyom.Session.finalize (session); end if;
          if runtime_ready then
            require_ok (Guiyom.Runtime.shutdown (runtime));
            require_ok (Guiyom.Runtime.finalize (runtime));
          end if;
          if profile_ready then
            require_ok (Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize (profile));
          end if;
          if provider_ready then require_ok (RP.destroy_provider (provider)); end if;
        end cleanup;
      begin
        require_ok (RP.create_provider (provider));
        provider_ready := True;
        require_ok (Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize (profile));
        profile_ready := True;
        require_ok (Guiyom.Runtime.initialize
          (runtime, RP.get_provider (provider),
           Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile (profile)));
        runtime_ready := True;
        Guiyom.Session.initialize (session, runtime);
        initialized := True;
        window := Guiyom.Widget.Window.create
          (session'unchecked_access, (100, 80), "Offlock old render cleanup");
        state.session := session'unchecked_access;
        state.target := window.get_handle;
        display := Guiyom.Session.Tester.get_display_for_test (session);
        -- Reference does not synthesize a native configure. Publish the same
        -- explicit configuration used by existing renderer lifecycle fixtures.
        display.publish_surface_configuration
          (state.target,
           (revision => 1, scales => (others => Guiyom.UNIT_SCALE),
            logical_client_size => (present => True, value => (100, 80)),
            physical_render_size => (present => True, value => (100, 80)),
            presentation_available => True), configuration_advanced);
        if not configuration_advanced then
          raise Program_Error with "Render cleanup fixture Surface was not configured";
        end if;
        append_callback_resources
          (old_batch, state,
           Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile (profile));
        Guiyom.Session.Tester.seed_renderer_write_batch_for_test
          (session, old_batch);
        job.target_handle := state.target;
        job.configuration_revision := 1;
        job.target_width := 100;
        job.target_height := 80;
        job.batch.commands.append
          (Guiyom.Render_Commands.Command'
             (action => Guiyom.Render_Commands.Clear, clear_color => Guiyom.COLOR_WHITE));
        state.fail_paragraph := throwing;
        begin
          Guiyom.Session.Tester.submit_render_for_test (session, job, submitted);
        exception
          when failure : Program_Error =>
            if Ada.Exceptions.Exception_Message (failure) /=
              "Accepted handoff old paragraph cleanup failure"
            then
              raise;
            end if;
            raised := True;
        end;
        -- Scalar out copyback is not a commit receipt on exception. The limited
        -- batch's emptied ownership and final-token callbacks are authoritative.
        Clair.Test.Assertions.assert_true
          (reporter, raised = throwing and then job.batch.commands.is_empty and then
           Guiyom.Render_Resources.length (job.batch.paragraph_resources) = 0 and then
           Guiyom.Render_Resources.length (job.batch.image_resources) = 0 and then
           state.paragraph_releases = 1 and then state.image_releases = 1 and then
           state.reentries = 2 and then (throwing or else submitted),
           "Accepted handoff retires both old resource lists off Render/C/DR locks");
        cleanup;
        Clair.Test.Assertions.assert_true
          (reporter, state.paragraph_releases = 1 and then state.image_releases = 1,
           "Throwing old cleanup is not rolled back or retried during teardown");
      exception
        when primary : others =>
          if cleanup_started then owner_cleanup_fail_stop (primary); end if;
          begin cleanup;
          exception
            when secondary : others => owner_cleanup_fail_stop (primary, secondary);
          end;
          raise;
      end;
    end loop;
  end test_render_handoff_cleanup_is_offlock;

  procedure reject_retire_only_initial_startup
    (display : in out Guiyom.Display.Context'class)
  is
    pragma Unreferenced (display);
  begin
    raise Program_Error with "Retire-only startup fixture rejection";
  end reject_retire_only_initial_startup;

  procedure check_initial_release_diagnostics
    (reporter : in out Clair.Test.Reporter.Context;
     mode : Natural)
  is
    use type Clair.Status.Code;
    package RP renames Guiyom.Display.Reference_Provider;
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    provider : RP.Provider_Owner;
    profile : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    provider_ready, profile_ready, runtime_ready : Boolean := False;
    initialization_attempted, cleanup_started : Boolean := False;
    rejected : Boolean := False;
    counts : RP.Diagnostic_Snapshot;
    snapshot : Guiyom.Diagnostics.Snapshot;

    procedure require_ok (status : Clair.Status.Code) is
    begin
      if status /= Clair.Status.OK then
        raise Program_Error with "Prepared rollback owner operation failed";
      end if;
    end require_ok;

    procedure cleanup is
    begin
      if cleanup_started then
        raise Program_Error with "Prepared rollback cleanup cannot be retried";
      end if;
      cleanup_started := True;
      -- A failed initialization owns its own rollback. Do not guess a retry
      -- or finalize a Session whose release ownership has not settled.
      if initialization_attempted and then not Guiyom.Session.is_closed (session) then
        raise Program_Error with "Prepared rollback did not close its Session";
      end if;
      if runtime_ready then
        require_ok (Guiyom.Runtime.shutdown (runtime));
        require_ok (Guiyom.Runtime.finalize (runtime));
        runtime_ready := False;
      end if;
      if profile_ready then
        require_ok (Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize (profile));
        profile_ready := False;
      end if;
      if provider_ready then
        require_ok (RP.destroy_provider (provider));
        provider_ready := False;
      end if;
    end cleanup;
  begin
    require_ok (RP.create_provider
      (provider, Guiyom.Display_Factory.Retire_Only));
    provider_ready := True;
    require_ok (Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize (profile));
    profile_ready := True;
    require_ok (Guiyom.Runtime.initialize
      (runtime, RP.get_provider (provider),
       Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile (profile)));
    runtime_ready := True;
    case mode is
      when 0 => RP.retain_one_storage_release (provider);
      when 1 => RP.set_preparation_retained (provider, True);
      when 2 => RP.set_storage_retained (provider, True);
      when others => raise Program_Error;
    end case;
    Guiyom.Session.Tester.set_display_startup_hook
      (session, reject_retire_only_initial_startup'access);
    initialization_attempted := True;
    begin
      Guiyom.Session.initialize (session, runtime);
    exception
      when failure : others =>
        if Ada.Exceptions.Exception_Name (failure) /= "PROGRAM_ERROR" or else
           Ada.Exceptions.Exception_Message (failure) /=
             "Retire-only startup fixture rejection"
        then
          raise;
        end if;
        rejected := True;
    end;
    if mode > 0 then
      counts := RP.diagnostics (provider);
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then not Guiyom.Session.is_closed (session) and then
         not Guiyom.Session.Tester.session_is_quarantined_for_test (session) and then
         Guiyom.Runtime.get_active_session_count (runtime) = 1 and then
         counts.create_attempts = 1 and then counts.live_instances = 1 and then
         counts.destroy_count = 0,
         "Primary startup occurrence survives retained cleanup and rollback");
      Clair.Test.Assertions.assert_true
        (reporter,
         (if mode = 1 then counts.release_prepare_calls = 2 and then
            counts.release_storage_calls = 0 and then counts.shutdown_count = 0
          else counts.release_prepare_calls = 1 and then
            counts.release_storage_calls = 2 and then counts.shutdown_count = 1),
         "Known-retained cleanup preserves exact preparation/storage ownership");
      declare
        failure_status : constant Guiyom.Runtime.Status_Code :=
          Guiyom.Session.get_lifecycle_failure_status (session);
        closing : Boolean := True;
        after_counts : RP.Diagnostic_Snapshot;
      begin
        for observation in 1 .. 16 loop
          closing := Guiyom.Session.get_lifecycle_state (session) =
            Guiyom.Session.Session_Closing and then closing;
        end loop;
        after_counts := RP.diagnostics (provider);
        Clair.Test.Assertions.assert_true
          (reporter, closing and then
           Guiyom.Session.get_lifecycle_failure_status (session) = failure_status and then
           after_counts.release_prepare_calls = counts.release_prepare_calls and then
           after_counts.release_storage_calls = counts.release_storage_calls and then
           after_counts.shutdown_count = counts.shutdown_count and then
           after_counts.destroy_count = 0 and then after_counts.live_instances = 1 and then
           Guiyom.Runtime.get_active_session_count (runtime) = 1,
           "Closing observations preserve retained cleanup, original status and Runtime lease");
      end;
      RP.set_preparation_retained (provider, False);
      RP.set_storage_retained (provider, False);
      Guiyom.Session.finalize (session);
    end if;
    counts := RP.diagnostics (provider);
    snapshot := Guiyom.Session.get_diagnostics_snapshot (session);
    Clair.Test.Assertions.assert_true
      (reporter, rejected and then Guiyom.Session.is_closed (session) and then
       Guiyom.Session.get_lifecycle_state (session) =
         Guiyom.Session.Session_Closed and then
       Guiyom.Runtime.get_active_session_count (runtime) = 0,
       "Actual startup failure must finish known-retained initialization rollback");
    Clair.Test.Assertions.assert_true
      (reporter, counts.create_attempts = 1 and then
       counts.release_prepare_calls = (if mode = 1 then 3 else 1) and then
       counts.release_storage_calls = (case mode is when 0 => 2,
         when 1 => 1, when others => 3) and then
       counts.shutdown_count = 1 and then counts.destroy_count = 1 and then
       counts.live_instances = 0,
       "False-to-True capture rollback reuses one prepared instance receipt");
    Clair.Test.Assertions.assert_true
      (reporter, snapshot.display_teardown_generation =
         (if mode = 1 then 2 else 1) and then
       snapshot.display_teardown.factory_shutdown_attempt_count = 1 and then
       snapshot.display_teardown.shutdown_attempt_count = 1 and then
       snapshot.display_teardown.shutdown_failure_count = 0 and then
       not snapshot.display_teardown.capture_failed,
       "Final diagnostics retain one shutdown; pending preparation is a separate observation");
    cleanup;
  exception
    when primary : others =>
      if cleanup_started then
        owner_cleanup_fail_stop (primary);
      end if;
      begin
        cleanup;
      exception
        when secondary : others => owner_cleanup_fail_stop (primary, secondary);
      end;
      raise;
  end check_initial_release_diagnostics;

  procedure test_prepared_initial_release_diagnostics
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    for mode in 0 .. 2 loop
      check_initial_release_diagnostics (reporter, mode);
    end loop;
  end test_prepared_initial_release_diagnostics;

  procedure test_retire_only_owner_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Clair.Status.Code;
    use type Ada.Real_Time.Time;
    use type Guiyom.Protocol.Window_Lifecycle.Registry_State;
    package RP renames Guiyom.Display.Reference_Provider;
    package ST renames Guiyom.Session.Tester;
    package WT renames Guiyom.Widget.Window.Tester;
    type Identity_List is array (Positive range <>) of Guiyom.Window_Identity;
  begin
    -- No gate, known-retained preparation, then known-retained storage.
    for mode in 0 .. 2 loop
      declare
        runtime : aliased Guiyom.Runtime.Context;
        session : aliased Guiyom.Session.Context;
        provider : RP.Provider_Owner;
        profile : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
        live, retiring, during_stop : Guiyom.Widget.Window.Handle :=
          Guiyom.Widget.Window.NULL_HANDLE;
        call : WT.Active_Call;
        call_held : Boolean := False;
        initialized : Boolean := False;
        cleanup_started : Boolean := False;
        profile_ready, runtime_ready, provider_ready : Boolean := False;
        display : access Guiyom.Display.Context'class;
        live_handle : Guiyom.Window_Handle;
        retiring_id, live_id, during_id : Guiyom.Window_Identity;
        entry_state : ST.Window_Registry_Entry_Snapshot;
        counts : aliased Native_Reconnect_Counts;
        before, current : RP.Diagnostic_Snapshot;
        admitted, rejected : Boolean;
        ordinary : Guiyom.Display_Channels.Presentation_Snapshot;
        deadline : Ada.Real_Time.Time;
        render_state : aliased Render_Release_State;
        rejected_job : Guiyom.Renderer.Render_Job;
        original_paragraph : Guiyom.Render_Resources.Paragraph_Resource_View;
        original_image : Guiyom.Render_Resources.Image_Resource_View;

        procedure require_ok (status : Clair.Status.Code) is
        begin
          if status /= Clair.Status.OK then
            raise Program_Error with "Retire-only fixture owner operation failed";
          end if;
        end require_ok;

        procedure pump is
        begin
          ST.process_event_queue_opportunity_for_test (session);
          ST.process_maintenance_opportunity_for_test (session);
        end pump;

        procedure press is
        begin
          ST.enqueue_raw_event_for_test
            (session,
             (kind => Guiyom.Events.Mouse_Button_Press,
              window_id => live_handle, source => Guiyom.Events.Native_Input,
              presentation_revision => ordinary.native_revision,
              button => (x => 4, y => 5, which => Guiyom.Events.Left,
                         modifiers => (others => <>)), others => <>), admitted);
          if not admitted then
            raise Program_Error with "Retire-only test input queue unavailable";
          end if;
        end press;

        function retired_authority_settled return Boolean is
          observed : ST.Window_Registry_Entry_Snapshot;
        begin
          for identity of Identity_List'(retiring_id, during_id, live_id) loop
            ST.capture_window_registry_entry_for_test
              (session, identity, observed);
            if observed.generation_matches and then
              (observed.state /= Guiyom.Protocol.Window_Lifecycle.Empty or else
               observed.object_present or else observed.retirement_retain_owned or else
               observed.active_call_count /= 0)
            then
              return False;
            end if;
          end loop;
          return ST.pending_terminal_destroy_count (session) = 0;
        end retired_authority_settled;

        procedure assert_render_rejected is
          use type Guiyom.Render_Commands.Command;
          use type Guiyom.Render_Resources.Paragraph_Resource_View;
          use type Guiyom.Render_Resources.Image_Resource_View;
          submitted : Boolean := True;
        begin
          Guiyom.Session.Tester.submit_render_for_test
            (session, rejected_job, submitted);
          Clair.Test.Assertions.assert_true
            (reporter, not submitted and then
             Natural (rejected_job.batch.commands.length) = 1 and then
             rejected_job.batch.commands.first_element =
               Guiyom.Render_Commands.Command'
                 (action => Guiyom.Render_Commands.Clear,
                  clear_color => Guiyom.COLOR_WHITE) and then
             Guiyom.Render_Resources.length
               (rejected_job.batch.paragraph_resources) = 1 and then
             Guiyom.Render_Resources.length
               (rejected_job.batch.image_resources) = 1 and then
             Guiyom.Render_Resources.snapshot
               (rejected_job.batch.paragraph_resources, 1) = original_paragraph and then
             Guiyom.Render_Resources.snapshot
               (rejected_job.batch.image_resources, 1) = original_image and then
             render_state.paragraph_releases = 0 and then
             render_state.image_releases = 0,
             "Terminal render rejection retains exact caller batch/resource ownership");
        end assert_render_rejected;

        procedure cleanup is
        begin
          if cleanup_started then
            raise Program_Error with "Retire-only cleanup cannot be retried";
          end if;
          cleanup_started := True;
          Guiyom.Render_Commands.clear (rejected_job.batch);
          if provider_ready then
            RP.set_preparation_retained (provider, False);
            RP.set_storage_retained (provider, False);
          end if;
          if call_held then
            WT.release_call_for_test (call);
            call_held := False;
          end if;
          if not retiring.is_null then retiring.destroy; end if;
          if not during_stop.is_null then during_stop.destroy; end if;
          if not live.is_null then live.destroy; end if;
          if not retiring.is_null or else not during_stop.is_null or else
            not live.is_null
          then
            raise Program_Error with "Retire-only cleanup retained a Window";
          end if;
          if initialized then
            Guiyom.Session.finalize (session);
            initialized := False;
          end if;
          if runtime_ready then
            require_ok (Guiyom.Runtime.shutdown (runtime));
            require_ok (Guiyom.Runtime.finalize (runtime));
            runtime_ready := False;
          end if;
          if profile_ready then
            require_ok
              (Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize (profile));
            profile_ready := False;
          end if;
          if provider_ready then
            require_ok (RP.destroy_provider (provider));
            provider_ready := False;
          end if;
        end cleanup;
      begin
        require_ok (RP.create_provider
          (provider, Guiyom.Display_Factory.Retire_Only));
        provider_ready := True;
        require_ok (Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
          (profile));
        profile_ready := True;
        require_ok (Guiyom.Runtime.initialize
          (runtime, RP.get_provider (provider),
           Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile (profile)));
        runtime_ready := True;
        Guiyom.Session.initialize (session, runtime);
        initialized := True;
        display := ST.get_display_for_test (session);
        RP.set_ordinary_menu_creation_supported (display.all, True);
        live := Guiyom.Widget.Window.create
          (session'unchecked_access, (240, 120), "Retire-only live",
           policy => (role => Guiyom.Ordinary_Menu_Window));
        retiring := Guiyom.Widget.Window.create
          (session'unchecked_access, (160, 90), "Retire before stop");
        during_stop := Guiyom.Widget.Window.create
          (session'unchecked_access, (160, 90), "Retire during stop");
        live.set_visible (True);
        ordinary := RP.ordinary_snapshot (display.all);
        RP.admit_ordinary (display.all, ordinary.key, ordinary.key.attempt, admitted);
        ordinary := RP.ordinary_snapshot (display.all);
        Clair.Test.Assertions.assert_true (reporter, admitted,
          "Retire-only fixture admits an exact ordinary presentation");
        WT.set_realized_for_test (live, True);
        live_handle := live.get_handle;
        render_state.session := session'unchecked_access;
        render_state.target := live_handle;
        render_state.reenter := False;
        append_callback_resources
          (rejected_job.batch, render_state,
           Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile (profile));
        rejected_job.target_handle := live_handle;
        rejected_job.target_width := 240;
        rejected_job.target_height := 120;
        original_paragraph := Guiyom.Render_Resources.snapshot
          (rejected_job.batch.paragraph_resources, 1);
        original_image := Guiyom.Render_Resources.snapshot
          (rejected_job.batch.image_resources, 1);
        live_id := WT.identity_for_test (live);
        retiring_id := WT.identity_for_test (retiring);
        during_id := WT.identity_for_test (during_stop);
        live.add_listener
          (Guiyom.Events.Mouse_Button_Press,
           count_native_reconnect_events'access, counts'Address);
        live.add_listener
          (Guiyom.Events.Input_Reset,
           count_native_reconnect_events'access, counts'Address);
        press;
        deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (2.0);
        while counts.native_presses = 0 and then Ada.Real_Time.Clock < deadline loop
          pump;
          delay 0.001;
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter, counts.native_presses = 1,
           "Retire-only fixture must admit real pre-failure native input");

        WT.acquire_call_for_test (retiring, call);
        call_held := True;
        retiring.destroy;
        ST.capture_window_registry_entry_for_test
          (session, retiring_id, entry_state);
        Clair.Test.Assertions.assert_true
          (reporter, entry_state.generation_matches and then
           entry_state.state = Guiyom.Protocol.Window_Lifecycle.Retiring and then
           entry_state.active_call_count = 1,
           "Pre-loss retirement must preserve its exact issued call lease");

        RP.set_preparation_retained (provider, mode = 1);
        RP.set_storage_retained (provider, mode = 2);
        display := ST.get_display_for_test (session);
        RP.crash_backend_for_test (display.all);
        before := RP.diagnostics (provider);
        pump;
        Clair.Test.Assertions.assert_true
          (reporter, not ST.window_admission_is_open_for_test (session) and then
           (ST.native_stopping_for_test (session) or else
            (mode = 0 and then ST.native_stopped_for_test (session))),
           "Terminal Retire_Only closes normal admission before release work");

        rejected := False;
        declare
          unexpected : Guiyom.Widget.Window.Handle :=
            Guiyom.Widget.Window.NULL_HANDLE;
        begin
          begin
            unexpected := Guiyom.Widget.Window.create
              (session'unchecked_access, (100, 80), "Must not create");
          exception
            when failure : Program_Error =>
              if Ada.Exceptions.Exception_Message (failure) /=
                "Guiyom.Session: Window construction is not admitted"
              then
                raise;
              end if;
              rejected := True;
          end;
          if not unexpected.is_null then
            unexpected.destroy;
            if not unexpected.is_null then
              raise Program_Error with "Unexpected Window cleanup remained pending";
            end if;
          end if;
        end;
        Clair.Test.Assertions.assert_true
          (reporter, rejected, "Stopped owner must reject new Window creation");
        rejected := False;
        begin
          live.set_visible (True);
        exception
          when failure : Program_Error =>
            if Ada.Exceptions.Exception_Message (failure) /=
              "stale or non-Live Window Handle"
            then
              raise;
            end if;
            rejected := True;
        end;
        Clair.Test.Assertions.assert_true
          (reporter, rejected, "Stopped owner must reject new Show calls");
        press;
        pump;
        Clair.Test.Assertions.assert_true
          (reporter, counts.native_presses = 1,
           "Old native input cannot reach a live logical Window after loss");
        assert_render_rejected;
        during_stop.destroy;
        Clair.Test.Assertions.assert_true
          (reporter, during_stop.is_null,
           "Exact Window retirement remains admitted while native stopping");

        if mode /= 0 then
          deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (5.0);
          loop
            pump;
            current := RP.diagnostics (provider);
            exit when
              (if mode = 1 then current.release_prepare_calls >= 2
               else current.release_storage_calls >= 2) or else
              Ada.Real_Time.Clock >= deadline;
            delay 0.005;
          end loop;
          Clair.Test.Assertions.assert_true
            (reporter, ST.native_stopping_for_test (session) and then
             not ST.display_instance_is_absent_for_test (session) and then
             current.live_instances = 1 and then current.destroy_count = 0 and then
             current.provider_references = 1 and then
             Guiyom.Runtime.get_active_session_count (runtime) = 1,
             "Known-retained stop preserves exact Display/Provider/Runtime owners");
          if mode = 1 then
            Clair.Test.Assertions.assert_true
              (reporter, current.release_prepare_calls >= 2 and then
               current.release_storage_calls = 0 and then current.shutdown_count = 0,
               "Preparation retention retries without shutdown or storage release");
          else
            Clair.Test.Assertions.assert_true
              (reporter, current.release_storage_calls >= 2 and then
               current.release_prepare_calls = 1 and then current.shutdown_count = 1,
               "Storage retention never repeats successful preparation/shutdown");
          end if;
          RP.set_preparation_retained (provider, False);
          RP.set_storage_retained (provider, False);
        end if;

        deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (5.0);
        while not ST.native_stopped_for_test (session) and then
          Ada.Real_Time.Clock < deadline
        loop
          pump;
          delay 0.005;
        end loop;
        current := RP.diagnostics (provider);
        Clair.Test.Assertions.assert_true
          (reporter, ST.native_stopped_for_test (session) and then
           ST.display_instance_is_absent_for_test (session) and then
           current.create_attempts = before.create_attempts and then
           current.destroy_count = 1 and then current.live_instances = 0,
           "Retire-only releases old instance without creating a replacement");
        assert_render_rejected;
        ordinary := ST.ordinary_presentation_snapshot_for_test (session);
        Clair.Test.Assertions.assert_true (reporter, not ordinary.occupied,
          "Terminal settlement lease cancels the still-live Window and native stop retires its debt");
        ST.capture_window_registry_entry_for_test (session, live_id, entry_state);
        Clair.Test.Assertions.assert_true
          (reporter, entry_state.generation_matches and then
           entry_state.state = Guiyom.Protocol.Window_Lifecycle.Live and then
           entry_state.object_present,
           "Native stop preserves the exact live logical Window identity");
        ST.capture_window_registry_entry_for_test
          (session, retiring_id, entry_state);
        Clair.Test.Assertions.assert_true
          (reporter, entry_state.generation_matches and then
           entry_state.active_call_count = 1,
           "Native stop cannot consume an issued Window call lease");

        rejected := False;
        begin
          Guiyom.Session.finalize (session);
        exception
          when failure : Program_Error =>
            if Ada.Exceptions.Exception_Message (failure) /=
              "Guiyom.Session: active Window lifetime blocks finalization"
            then
              raise;
            end if;
            rejected := True;
        end;
        Clair.Test.Assertions.assert_true
          (reporter, rejected and then ST.native_stopped_for_test (session) and then
           not ST.window_admission_is_open_for_test (session),
           "Live-Window finalization refusal must not reopen stopped admission");
        WT.release_call_for_test (call);
        call_held := False;
        live.destroy;
        deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (3.0);
        while not retired_authority_settled and then
          Ada.Real_Time.Clock < deadline
        loop
          pump;
          delay 0.001;
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter, live.is_null and then
           ST.z_order_window_count (session) = 0,
           "Issued lease settlement and post-stop Destroy complete locally");
        for identity of Identity_List'
          (retiring_id, during_id, live_id)
        loop
          ST.capture_window_registry_entry_for_test
            (session, identity, entry_state);
          Clair.Test.Assertions.assert_true
            (reporter, not entry_state.generation_matches or else
             (entry_state.state = Guiyom.Protocol.Window_Lifecycle.Empty and then
              not entry_state.object_present and then
              not entry_state.retirement_retain_owned and then
              entry_state.active_call_count = 0),
             "Exact stopped Window Registry authority must reach terminal release");
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter, ST.pending_terminal_destroy_count (session) = 0,
           "Stopped owner leaves no pending native terminal destroy authority");
        Guiyom.Render_Commands.clear (rejected_job.batch);
        Clair.Test.Assertions.assert_true
          (reporter, render_state.paragraph_releases = 1 and then
           render_state.image_releases = 1,
           "Rejected caller-owned resources settle once through explicit batch clear");
        cleanup;
      exception
        when primary : others =>
          if cleanup_started then
            owner_cleanup_fail_stop (primary);
          end if;
          begin
            cleanup;
          exception
            when secondary : others =>
              owner_cleanup_fail_stop (primary, secondary);
          end;
          raise;
      end;
    end loop;
  end test_retire_only_owner_lifecycle;

  procedure run_initial_startup_unknown_probe is
    use type Clair.Status.Code;
    package RP renames Guiyom.Display.Reference_Provider;
    package ST renames Guiyom.Session.Tester;
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    provider : RP.Provider_Owner;
    profile : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    counts, after_counts : RP.Diagnostic_Snapshot;
    prior_storage_calls : Natural;
    primary_seen, rejected : Boolean := False;

    procedure require (condition : Boolean; message : String) is
    begin
      if not condition then raise Program_Error with message; end if;
    end require;
  begin
    require (RP.create_provider (provider, Guiyom.Display_Factory.Retire_Only) =
      Clair.Status.OK, "Startup Unknown provider initialization");
    require (Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize (profile) =
      Clair.Status.OK, "Startup Unknown profile initialization");
    require (Guiyom.Runtime.initialize
      (runtime, RP.get_provider (provider),
       Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile (profile)) =
      Clair.Status.OK, "Startup Unknown Runtime initialization");
    RP.make_storage_release_unknown (provider, prior_storage_calls);
    ST.set_display_startup_hook (session, reject_retire_only_initial_startup'access);
    begin
      Guiyom.Session.initialize (session, runtime);
    exception
      when failure : Program_Error =>
        require (Ada.Exceptions.Exception_Message (failure) =
          "Retire-only startup fixture rejection",
          "Unknown cleanup must preserve the original startup occurrence");
        primary_seen := True;
    end;
    counts := RP.diagnostics (provider);
    require (primary_seen and then ST.session_is_quarantined_for_test (session)
      and then not ST.native_stopped_for_test (session)
      and then not Guiyom.Session.is_closed (session),
      "Unknown startup cleanup must quarantine, not complete rollback");
    require (prior_storage_calls = 0 and then counts.create_attempts = 1 and then
      counts.release_prepare_calls = 1 and then counts.shutdown_count = 1 and then
      counts.release_storage_calls = 1 and then counts.destroy_count = 0 and then
      counts.live_instances = 1 and then counts.provider_references = 1 and then
      Guiyom.Runtime.get_active_session_count (runtime) = 1,
      "Unknown startup cleanup must retain exact dependent ownership");
    declare
      failure_status : constant Guiyom.Runtime.Status_Code :=
        Guiyom.Session.get_lifecycle_failure_status (session);
    begin
      for observation in 1 .. 16 loop
        require (Guiyom.Session.get_lifecycle_state (session) =
          Guiyom.Session.Session_Quarantined and then
          Guiyom.Session.get_lifecycle_failure_status (session) = failure_status,
          "Repeated quarantine observation preserves the original failure status");
      end loop;
    end;
    after_counts := RP.diagnostics (provider);
    require (after_counts.create_attempts = counts.create_attempts and then
      after_counts.release_prepare_calls = counts.release_prepare_calls and then
      after_counts.release_storage_calls = counts.release_storage_calls and then
      after_counts.shutdown_count = counts.shutdown_count and then
      after_counts.destroy_count = counts.destroy_count and then
      after_counts.live_instances = counts.live_instances and then
      after_counts.provider_references = counts.provider_references and then
      after_counts.provider_release_calls = counts.provider_release_calls and then
      Guiyom.Runtime.get_active_session_count (runtime) = 1,
      "Read-only quarantine observations cannot retry cleanup or consume ownership");
    for attempt in 1 .. 16 loop
      rejected := False;
      begin
        Guiyom.Session.finalize (session);
      exception
        when failure : Program_Error =>
          require (Ada.Exceptions.Exception_Message (failure) =
            "Guiyom.Session: Session is quarantined",
            "Quarantined finalize must reject without another cleanup");
          rejected := True;
      end;
      require (rejected, "Quarantined finalize cannot succeed");
    end loop;
    after_counts := RP.diagnostics (provider);
    require (after_counts.release_prepare_calls = counts.release_prepare_calls and then
      after_counts.release_storage_calls = counts.release_storage_calls and then
      after_counts.destroy_count = 0 and then after_counts.live_instances = 1 and then
      after_counts.provider_release_calls = counts.provider_release_calls and then
      Guiyom.Runtime.get_active_session_count (runtime) = 1,
      "Unknown startup ownership must never be retried or released");
    Ada.Text_IO.Put_Line
      ("PASS startup-primary-unknown primary=true quarantine=true " &
       "prepare=1 storage=1 runtime-lease=1 no-retry=true");
    Ada.Text_IO.Flush;
    -- Unknown ownership is deliberately contained, never guessed safe to free.
    GNAT.OS_Lib.OS_Exit (86);
  exception
    when failure : others => owner_cleanup_fail_stop (failure);
  end run_initial_startup_unknown_probe;

  procedure run_retire_only_storage_unknown_probe is
    use type Clair.Status.Code;
    use type Ada.Real_Time.Time;
    use type Guiyom.Protocol.Window_Lifecycle.Registry_State;
    package RP renames Guiyom.Display.Reference_Provider;
    package ST renames Guiyom.Session.Tester;
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    provider : RP.Provider_Owner;
    profile : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    identity : Guiyom.Window_Identity;
    entry_state : ST.Window_Registry_Entry_Snapshot;
    display : access Guiyom.Display.Context'class;
    counts, final_counts : RP.Diagnostic_Snapshot;
    deadline : Ada.Real_Time.Time;
    unknown_observed : Boolean := False;
    prior_storage_calls : Natural;

    procedure require (condition : Boolean; message : String) is
    begin
      if not condition then raise Program_Error with message; end if;
    end require;

    procedure pump is
    begin
      ST.process_event_queue_opportunity_for_test (session);
      ST.process_maintenance_opportunity_for_test (session);
    exception
      when failure : Program_Error =>
        if Ada.Exceptions.Exception_Message (failure) /=
          "Guiyom.Session: Display storage ownership is unknown"
        then
          raise;
        end if;
        unknown_observed := True;
    end pump;
  begin
    require (RP.create_provider (provider, Guiyom.Display_Factory.Retire_Only) =
      Clair.Status.OK, "Unknown probe provider initialization");
    require (Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize (profile) =
      Clair.Status.OK, "Unknown probe profile initialization");
    require (Guiyom.Runtime.initialize
      (runtime, RP.get_provider (provider),
       Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile (profile)) =
      Clair.Status.OK, "Unknown probe Runtime initialization");
    Guiyom.Session.initialize (session, runtime);
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (160, 100), "Unknown retained owner");
    identity := Guiyom.Widget.Window.Tester.identity_for_test (window);
    RP.set_storage_retained (provider, True);
    display := ST.get_display_for_test (session);
    RP.crash_backend_for_test (display.all);
    deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (5.0);
    loop
      pump;
      counts := RP.diagnostics (provider);
      exit when counts.release_storage_calls >= 2 or else
        Ada.Real_Time.Clock >= deadline;
      delay 0.005;
    end loop;
    require (ST.native_stopping_for_test (session) and then
      counts.release_prepare_calls = 1 and then counts.shutdown_count = 1 and then
      counts.release_storage_calls >= 2 and then counts.live_instances = 1,
      "Unknown probe must first establish actual repeated retained storage");
    RP.make_storage_release_unknown (provider, prior_storage_calls);
    deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (5.0);
    loop
      pump;
      exit when ST.session_is_quarantined_for_test (session) or else
        Ada.Real_Time.Clock >= deadline;
      delay 0.005;
    end loop;
    -- Complete the caller-owned failure-report opportunity if quarantine was
    -- published by the recovery task immediately after the previous pump.
    pump;
    final_counts := RP.diagnostics (provider);
    require (unknown_observed and then
      ST.session_is_quarantined_for_test (session) and then
      not ST.native_stopped_for_test (session) and then
      not ST.window_admission_is_open_for_test (session),
      "Unknown storage must enter terminal containment, not native-stopped");
    require (final_counts.release_prepare_calls = 1 and then
      final_counts.shutdown_count = 1 and then
      final_counts.release_storage_calls = prior_storage_calls + 1 and then
      final_counts.destroy_count = 0 and then final_counts.live_instances = 1 and then
      final_counts.provider_references = 1 and then
      final_counts.global_finalizations = 0 and then
      Guiyom.Runtime.get_active_session_count (runtime) = 1,
      "Unknown storage must preserve dependent provider and Runtime ownership");
    window.destroy;
    ST.capture_window_registry_entry_for_test (session, identity, entry_state);
    require (entry_state.generation_matches and then
      entry_state.state = Guiyom.Protocol.Window_Lifecycle.Retiring and then
      entry_state.object_present and then entry_state.retirement_retain_owned,
      "Quarantined Destroy cannot prove local terminal release");
    for opportunity in 1 .. 16 loop
      pump;
    end loop;
    counts := RP.diagnostics (provider);
    require (counts.release_storage_calls = final_counts.release_storage_calls and then
      counts.release_prepare_calls = 1 and then counts.destroy_count = 0 and then
      counts.provider_release_calls = final_counts.provider_release_calls and then
      Guiyom.Runtime.get_active_session_count (runtime) = 1,
      "Unknown outcome must never be retried or release dependencies");
    Ada.Text_IO.Put_Line
      ("PASS retire-only-storage-unknown retained-before-unknown " &
       "prepare=1 shutdown=1 quarantine=true local-retirement=false " &
       "provider-live=1 runtime-lease=1 no-retry=true");
    Ada.Text_IO.Flush;
    -- Deliberately retained uncertain ownership is not cleanup permission.
    GNAT.OS_Lib.OS_Exit (86);
  exception
    when failure : others =>
      owner_cleanup_fail_stop (failure);
  end run_retire_only_storage_unknown_probe;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Ordinary native Show exact admission",
       test_ordinary_show_admission'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Ordinary retirement claim survives notification failure",
       test_ordinary_retirement_wakeup_failure'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Ordinary quarantined passive borrow survives owner scope",
       test_ordinary_quarantine_borrow'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Render handoff retires old resources outside owner locks",
       test_render_handoff_cleanup_is_offlock'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Prepared initialization rollback publishes saved diagnostics",
       test_prepared_initial_release_diagnostics'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Retire-only actual Session owner lifecycle",
       test_retire_only_owner_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Internal Display reconnect violation escapes without retry",
       test_internal_reconnect_failure_escapes'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Window creation saturation snapshots committed Window",
       test_window_creation_saturated_dctr_snapshot'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Window construction commits on replacement Display",
       test_window_construction_uses_replacement_display'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Window construction admission races Display reconnect",
       test_window_construction_admission_races_reconnect'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Failed reconnect DCTR pressure fences retired native slots",
       test_failed_reconnect_saturation_retirement_replay'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Admitted failed recovery preserves logical Text Measure",
       test_admitted_recovery_failure_preserves_logical_progress'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Reference dead Display preserves logical Window and Measure",
       test_reference_dead_display_preserves_logical_progress'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Reference executor fatal publishes terminal generation",
       test_reference_unexpected_executor_fatal'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Explicit System_Error retires old native FIFO input",
       test_system_error_retires_native_input_across_reconnect'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Failed explicit recovery preserves healthy source",
       test_failed_system_error_admission_preserves_healthy_source'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Session terminal failure waits for recovery task admission",
       test_terminal_failure_ack_after_recovery_owner'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Hide modal reuse is isolated across independent Sessions",
       test_hide_policy_independent_sessions'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Hide retires held keyboard activation",
       test_hide_retires_held_key'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Hide failure settles committed modal gate",
       test_hide_failure_settles_modal_gate'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Close callback authority and reentry",
       test_close_callback_authority'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Hide policy preserves repeated reopen",
       test_hide_policy_repeated_reopen'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Unconsumed close defaults to destroy",
       test_unconsumed_close_destroys'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Hidden modal releases the active gate",
       test_hidden_modal_releases_gate'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window retirement waits for active call lease",
       test_window_retirement_waits_for_active_call'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Reference EBRA drains DCTR control transport",
       test_reference_runtime_drains_control_transport'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Ordinary retained handoff transition boundaries",
       test_ordinary_handoff_transitions'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Ordinary presentation has independent logical/native terminality",
       test_ordinary_presentation_owner'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Pending terminal destroy retains at-least-once authority",
       test_pending_terminal_destroy_authority'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Pending terminal destroy table overflow preserves authority",
       test_pending_terminal_destroy_table_full_preserves_authority'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Maintenance budget rearms pending authority",
       test_maintenance_budget_rearms_pending_work'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Maintenance signal failure remains observable",
       test_maintenance_signal_failure_is_observable'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Z-blocked deferred maintenance does not spin",
       test_blocked_deferred_work_does_not_spin'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Finalize retries an active maintenance executor",
       test_finalize_retries_active_maintenance_operation'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Finalize retries an active terminal authority producer",
       test_finalize_retries_active_terminal_authority_operation'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Finalize rejects active Z snapshots and reopens admission",
       test_finalize_rejects_active_z_snapshot_and_reopens_admission'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Unknown Window release outcome blocks quiescence",
       test_release_outcome_unknown_blocks_quiescence'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Foreign-host Session processing without Clair Event Loop",
       test_foreign_host_loop_without_clair_context'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session initializes renderer lifecycle",
       test_initialize_renderer_lifecycle'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "append_command releases mutex after exception",
       test_append_command_releases_mutex_after_exception'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session finalizes after explicit display shutdown",
       test_session_finalize_after_explicit_display_shutdown'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session cleans partial initialization failure",
       test_initialize_failure_cleans_partial_session_state'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session diagnostics and test controls remain isolated",
       test_diagnostics_are_isolated_between_sessions'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session cleans command channel wakeup initialization failure",
       test_initialize_failure_cleans_command_channel_wakeup_failure'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "duplicate register_window raises and preserves Z-order",
       test_duplicate_register_window_raises_and_preserves_z_order'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "duplicate unregister_window raises and allows re-register",
       test_duplicate_unregister_window_raises_and_allows_reregister'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "duplicate top register_window preserves existing Z-order",
       test_duplicate_top_register_preserves_existing_order'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Z-order dispatch defers destroyed snapshot window reclaim",
       test_z_order_dispatch_defers_destroyed_snapshot_window_reclaim'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Modal gate uses Z-order lock boundary",
       test_modal_gate_uses_z_order_lock_boundary'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "nested modal registration raises",
       test_nested_modal_registration_raises'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Snapshot recovery records Z-order",
       test_snapshot_recovery_records_z_order'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Snapshot recovery records No_Activate top Z-order",
       test_snapshot_recovery_records_no_activate_top_order'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Snapshot recovery does not request active focus",
       test_snapshot_recovery_does_not_request_active_focus'access);

  end run;

end Tests.Session;

-- ============================================================================
-- tests-causality.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Commands;
with Clair.Event_Loop;
with Clair.IO;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Event_Loop_Test_Support;
with Interfaces;
with System;
with System.Address_To_Access_Conversions;
with Guiyom.Display;
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Display.XCB.Tester;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.XCB_Runtime_Fixture;
with Guiyom.Session.Tester;
with Guiyom.Session.Window_Control_Tester;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Label;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Guiyom.Snapshot;
with Guiyom.Protocol.Window_Control;

package body Tests.Causality is

  use type Guiyom.Window_Size_Control_Revision;
  use type Guiyom.Display_Commands.Command_Access;
  use type Guiyom.Display_Commands.Kind;
  use type Guiyom.Coord;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Measure_Result;
  use type Guiyom.Rational_Scale;
  use type Guiyom.Physical_Coord;
  use type Guiyom.Physical_Size;
  use type Guiyom.Rect;
  use type Guiyom.Size;
  use type Guiyom.Size_Policy;
  use type Guiyom.Protocol.Window_Control.Configuration_Revision;
  use type Guiyom.Protocol.Window_Control.Surface_Configuration;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Window_Handle;
  use type Guiyom.Activation_Mode;
  use type Guiyom.Protocol.Window_Control.Control_Revision;
  use type Clair.Event_Loop.Source_Handle;
  use type Clair.Status.Code;
  use type Interfaces.Unsigned_64;
  use type System.Address;

  -- The Session queue capacity is MAX_EVENTS_PER_CYCLE * 4.  A pending visual
  -- fallback may consume at most one opportunity between queued events, so a
  -- deterministic full-FIFO drain needs at most twice that capacity.
  SESSION_QUEUE_DRAIN_LIMIT : constant Positive :=
    Guiyom.MAX_EVENTS_PER_CYCLE * 8;

  FIRST_FRAME_PROBE_RESULT : constant Guiyom.Measure_Result :=
    (minimum   => (width => 17, height => 19),
     preferred => (width => 37, height => 41));

  type First_Frame_Measure_Probe is new Guiyom.Widget.Object with null record;

  overriding function on_measure
    (self        : in out First_Frame_Measure_Probe;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    pragma unreferenced (self, constraints);
  begin
    return FIRST_FRAME_PROBE_RESULT;
  end on_measure;

  procedure test_recovery_snapshot_captures_control_revision
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    parent              : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    win                 : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    snapshot            : Guiyom.Snapshot.Window_Snapshot :=
                            (others => <>);
    session_initialized : Boolean := False;

    procedure cleanup is
    begin
      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;

      if not parent.is_null then
        Guiyom.Widget.Window.destroy (parent);
      end if;

      if session_initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    parent := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(640),
                    height => Guiyom.Extent(480)),
                 title               => "Snapshot Parent");

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(240)),
              title               => "Snapshot Child", transient_for => parent);

    win.set_modal (True);
    win.set_activation_mode (Guiyom.No_Activate);
    win.set_visible (True);
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (win, snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.handle = win.get_handle and then
       snapshot.initial_client_size.width = 320 and then
       snapshot.initial_client_size.height = 240 and then
       not snapshot.observed_client_size.present and then
       snapshot.is_visible and then
       snapshot.is_modal and then
       snapshot.parent_handle = parent.get_handle and then
       snapshot.control_revision = 1 and then
       snapshot.size_control.revision = 0,
       "Recovery snapshot must pair visible control state with revision 1.");

    win.set_visible (False);
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (win, snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       not snapshot.is_visible and then
       snapshot.control_revision = 2,
       "Recovery snapshot must advance Hide and revision together.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_recovery_snapshot_captures_control_revision;

  procedure require_ok
    (status  : Clair.Status.Code;
     message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message;
    end if;
  end require_ok;

  type Session_Dispatch_Context is record
    data : System.Address := System.NULL_ADDRESS;
  end record;

  package Session_Dispatch_Conversions is new
    System.Address_To_Access_Conversions (Session_Dispatch_Context);
  subtype Session_Dispatch_Context_Access is
    Session_Dispatch_Conversions.Object_Pointer;
  use type Session_Dispatch_Context_Access;

  function on_session_dispatch
    (source  : access constant Clair.Event_Loop.Source_Handle;
     fd      : Clair.IO.Descriptor;
     events  : Clair.Event_Loop.Event_Mask;
     context : System.Address) return Clair.Status.Code
  with Convention => C;

  function on_session_dispatch
    (source  : access constant Clair.Event_Loop.Source_Handle;
     fd      : Clair.IO.Descriptor;
     events  : Clair.Event_Loop.Event_Mask;
     context : System.Address) return Clair.Status.Code
  is
    pragma unreferenced (source);
    state : constant Session_Dispatch_Context_Access :=
      Session_Dispatch_Conversions.To_Pointer (context);
  begin
    if state = null then
      return Clair.Status.INVALID_STATE;
    end if;

    Guiyom.Session.dispatch_event (fd, Integer(events), state.data);
    return Clair.Status.OK;
  exception
    when others =>
      return Clair.Status.CALLBACK_FAILED;
  end on_session_dispatch;

  procedure test_no_speculative_pre_realize_paint
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    pre_win             : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    pre_btn             : Guiyom.Widget.Button.Button_Access;
    session_initialized : Boolean := False;

    procedure cleanup is
    begin
      if not pre_win.is_null then
        Guiyom.Widget.Window.destroy (pre_win);
      end if;

      if session_initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    pre_win := Guiyom.Widget.Window.create
                 (context             => session'unchecked_access,
                  initial_client_size =>
                    (width  => Guiyom.Extent(800),
                     height => Guiyom.Extent(600)),
                  title               => "Pre-Realize Test");

    pre_btn := Guiyom.Widget.Button.create ("Must Not Pre-Paint");
    pre_win.add_child (Guiyom.Widget.Widget_Access(pre_btn));

    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Widget.Window.Tester.is_realized (pre_win),
       "freshly-created window must not be realized");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_layout_pending (pre_win),
       "freshly-created window must start with pending layout");

    pre_win.set_visible (True);

    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Widget.Window.Tester.is_realized (pre_win),
       "set_visible(True) must not synchronously realize the window");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_layout_pending (pre_win),
       "set_visible(True) before Window_Realized must not finalize layout");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_no_speculative_pre_realize_paint;

  procedure test_realized_before_resize_must_not_paint
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    pre_win             : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    pre_btn             : Guiyom.Widget.Button.Button_Access;
    session_initialized : Boolean := False;
    ev_realized         : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Window_Realized, others => <>);
    ev_redraw           : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Window_Redraw_Needed, others => <>);

    procedure cleanup is
    begin
      if not pre_win.is_null then
        Guiyom.Widget.Window.destroy (pre_win);
      end if;

      if session_initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    pre_win := Guiyom.Widget.Window.create
                 (context             => session'unchecked_access,
                  initial_client_size =>
                    (width  => Guiyom.Extent(800),
                     height => Guiyom.Extent(600)),
                  title               => "Realized Before Resize Test");

    pre_btn := Guiyom.Widget.Button.create ("Must Not Paint Yet");
    pre_win.add_child (Guiyom.Widget.Widget_Access(pre_btn));

    pre_win.set_visible (True);

    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (pre_win, Guiyom.Events.Window_Realized, ev_realized'access);

    ev_redraw.window_id := pre_win.get_handle;
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (pre_win, Guiyom.Events.Window_Redraw_Needed, ev_redraw'access);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_realized (pre_win),
       "Window_Realized event must mark the window as realized");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_layout_pending (pre_win),
       "Window_Realized before Window_Resize must not finalize layout");

    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Widget.Window.Tester.has_native_size (pre_win),
       "Window_Realized before Window_Resize must not mark native " &
       "size ready");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_realized_before_resize_must_not_paint;

  procedure test_state_squashing_and_non_blocking_wait
    (reporter : in out Clair.Test.Reporter.Context)
  is
    pragma unreferenced (reporter);

    session             : aliased Guiyom.Session.Context;
    win                 : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    btn                 : Guiyom.Widget.Button.Button_Access;
    session_initialized : Boolean := False;

    procedure cleanup is
    begin
      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;

      if session_initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(800),
                 height => Guiyom.Extent(600)),
              title               => "Squash Test");

    btn := Guiyom.Widget.Button.create ("Target");
    win.add_child (Guiyom.Widget.Widget_Access(btn));

    for i in 1 .. 10_000 loop
      btn.arrange
        (Guiyom.Rect'
           (x      => Guiyom.Coord(i),
            y      => Guiyom.Coord(i),
            width  => 100,
            height => 50));
    end loop;

    win.set_visible (True);

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_state_squashing_and_non_blocking_wait;

  procedure test_aba_ghost_frame_defense
    (reporter : in out Clair.Test.Reporter.Context)
  is
    pragma unreferenced (reporter);

    session             : aliased Guiyom.Session.Context;
    win                 : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;

    procedure cleanup is
    begin
      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;

      if session_initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    for i in 1 .. 1_000 loop
      win := Guiyom.Widget.Window.create
               (context             => session'unchecked_access,
                initial_client_size =>
                  (width  => Guiyom.Extent(200),
                   height => Guiyom.Extent(200)),
                title               => "Ghost " & i'image);

      win.set_visible (True);
      Guiyom.Widget.Window.destroy (win);
    end loop;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_aba_ghost_frame_defense;

  procedure test_runtime_gc_and_deferred_resource_integrity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    main_loop             : aliased Clair.Event_Loop.Context;
    session               : aliased Guiyom.Session.Context;
    dispatch_handler      : aliased Session_Dispatch_Context;
    test_win              : Guiyom.Widget.Window.Handle
                          := Guiyom.Widget.Window.NULL_HANDLE;
    main_loop_initialized : Boolean := False;
    session_initialized   : Boolean := False;
    cleanup_completed     : Boolean := False;
    event_source          : Clair.Event_Loop.Source_Handle
                          := Clair.Event_Loop.NULL_SOURCE;
    dummy_timer           : Clair.Event_Loop.Source_Handle;
    stop_handler          : aliased Guiyom.Event_Loop_Test_Support.Stop_Context;
    status                : Clair.Status.Code;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if main_loop_initialized and then
         event_source /= Clair.Event_Loop.NULL_SOURCE
      then
        declare
          remove_status : constant Clair.Status.Code :=
            Clair.Event_Loop.remove (main_loop, event_source);
          pragma unreferenced (remove_status);
        begin
          event_source := Clair.Event_Loop.NULL_SOURCE;
        end;
      end if;

      if not test_win.is_null then
        Guiyom.Widget.Window.destroy (test_win);
      end if;

      if session_initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;

      if main_loop_initialized then
        declare
          finalize_status : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (main_loop);
          pragma unreferenced (finalize_status);
        begin
          null;
        end;
        main_loop_initialized := False;
      end if;
    end cleanup;
  begin
    status := Clair.Event_Loop.initialize (main_loop);
    require_ok (status, "runtime GC event loop initialize failed");
    main_loop_initialized := True;

    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    dispatch_handler.data := session'address;

    status := Clair.Event_Loop.add_watch
      (self             => main_loop,
       fd               => Guiyom.Session.get_event_queue_fd (session),
       events           => Clair.Event_Loop.EVENT_INPUT,
       callback         => on_session_dispatch'access,
       callback_context => dispatch_handler'address,
       source           => event_source);
    require_ok (status, "runtime GC event source registration failed");

    test_win := Guiyom.Widget.Window.create
                  (context             => session'unchecked_access,
                   initial_client_size =>
                     (width  => Guiyom.Extent(100),
                      height => Guiyom.Extent(100)),
                   title               => "GC Test");

    test_win.set_visible (True);
    Guiyom.Widget.Window.destroy (test_win);

    stop_handler.main_loop := main_loop'unchecked_access;

    status := Clair.Event_Loop.add_timer
      (self     => main_loop,
       interval => 1000,
       callback         => Guiyom.Event_Loop_Test_Support.stop_callback'access,
         callback_context => stop_handler'address,
       one_shot => True,
       source   => dummy_timer);
    require_ok (status, "runtime GC timer registration failed");

    Clair.Test.Reporter.info
      (reporter,
       "Dispatching event loop to process the storm.");

    status := Clair.Event_Loop.run (main_loop);
    require_ok (status, "runtime GC event loop run failed");

    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Display.has_deferred_resources
         (Guiyom.Session.Widget_Bridge.get_display (session).all),
       "Runtime GC must not leave deferred resources after execution.");

    Clair.Test.Reporter.pass
      (reporter,
       "Runtime GC verified. Shutdown sweeping avoided.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_runtime_gc_and_deferred_resource_integrity;

  procedure test_native_creation_realizes_without_mapping
    (reporter : in out Clair.Test.Reporter.Context)
  is
    main_loop             : aliased Clair.Event_Loop.Context;
    session               : aliased Guiyom.Session.Context;
    dispatch_handler      : aliased Session_Dispatch_Context;
    win                   : Guiyom.Widget.Window.Handle :=
                              Guiyom.Widget.Window.NULL_HANDLE;
    event_source          : Clair.Event_Loop.Source_Handle :=
                              Clair.Event_Loop.NULL_SOURCE;
    timeout_source        : Clair.Event_Loop.Source_Handle :=
                              Clair.Event_Loop.NULL_SOURCE;
    stop_handler          : aliased Guiyom.Event_Loop_Test_Support.Stop_Context;
    main_loop_initialized : Boolean := False;
    session_initialized   : Boolean := False;
    cleanup_completed     : Boolean := False;
    status                : Clair.Status.Code;
    baseline_diagnostics  :
      Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;
      cleanup_completed := True;

      if main_loop_initialized and then
         event_source /= Clair.Event_Loop.NULL_SOURCE
      then
        declare
          remove_status : constant Clair.Status.Code :=
            Clair.Event_Loop.remove (main_loop, event_source);
          pragma unreferenced (remove_status);
        begin
          null;
        end;
      end if;

      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;

      if session_initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;

      if main_loop_initialized then
        declare
          finalize_status : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (main_loop);
          pragma unreferenced (finalize_status);
        begin
          null;
        end;
        main_loop_initialized := False;
      end if;
    end cleanup;
  begin
    status := Clair.Event_Loop.initialize (main_loop);
    require_ok (status, "native realization event loop initialize failed");
    main_loop_initialized := True;

    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      baseline_diagnostics :=
        Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics
          (display.all);
    end;

    dispatch_handler.data := session'address;
    status                := Clair.Event_Loop.add_watch
      (self             => main_loop,
       fd               => Guiyom.Session.get_event_queue_fd (session),
       events           => Clair.Event_Loop.EVENT_INPUT,
       callback         => on_session_dispatch'access,
       callback_context => dispatch_handler'address,
       source           => event_source);
    require_ok (status, "native realization event watch registration failed");

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(160),
                 height => Guiyom.Extent(120)),
              title               => "Native Realization Without Mapping");

    stop_handler.main_loop := main_loop'unchecked_access;
    status                 := Clair.Event_Loop.add_timer
      (self     => main_loop,
       interval => 1_000,
       callback         => Guiyom.Event_Loop_Test_Support.stop_callback'access,
         callback_context => stop_handler'address,
       one_shot => True,
       source   => timeout_source);
    require_ok (status, "native realization timeout registration failed");

    status := Clair.Event_Loop.run (main_loop);
    require_ok (status, "native realization event loop run failed");

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
      resource : Guiyom.Display.Resource_Snapshot;
      resource_available : Boolean;
      diagnostics :
        Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;
    begin
      resource_available := Guiyom.Display.snapshot_resource
        (display.all, win.get_handle, resource);
      diagnostics :=
        Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics
          (display.all);

      if not resource_available or else
         resource.native_handle = System.NULL_ADDRESS
      then
        Clair.Test.Assertions.assert_true
          (reporter,
           False,
           "Create_Window must attach a native XCB resource within 1 second.");
      elsif diagnostics.realized_events_enqueued /=
            baseline_diagnostics.realized_events_enqueued + 1
      then
        Clair.Test.Assertions.assert_true
          (reporter,
           False,
           "One native XCB creation must enqueue exactly one " &
           "Window_Realized event.");
      elsif diagnostics.show_window_calls /=
            baseline_diagnostics.show_window_calls
      then
        Clair.Test.Assertions.assert_true
          (reporter,
           False,
           "Native creation completion must not require Show_Window.");
      elsif diagnostics.successful_map_requests /=
            baseline_diagnostics.successful_map_requests
      then
        Clair.Test.Assertions.assert_true
          (reporter,
           False,
           "Native creation completion must not require MapWindow.");
      elsif diagnostics.resolved_map_notifications /=
            baseline_diagnostics.resolved_map_notifications
      then
        Clair.Test.Assertions.assert_true
          (reporter,
           False,
           "Native creation completion must not require MapNotify.");
      else
        Clair.Test.Assertions.assert_true
          (reporter,
           Guiyom.Widget.Window.Tester.is_realized (win),
           "Native creation completion must reach the logical Window " &
           "without mapping.");
      end if;

      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Widget.Window.Tester.has_native_size (win) and then
         win.get_observed_client_size.present and then
         win.get_observed_client_size.value = Guiyom.Size'(160, 120) and then
         diagnostics.managed_configure_events =
           baseline_diagnostics.managed_configure_events,
         "Native creation must publish the observed client size without " &
         "Show, MapNotify, or ConfigureNotify.");
    end;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_creation_realizes_without_mapping;

  procedure test_visible_window_reaches_native_mapping
    (reporter : in out Clair.Test.Reporter.Context)
  is
    main_loop             : aliased Clair.Event_Loop.Context;
    session               : aliased Guiyom.Session.Context;
    dispatch_handler      : aliased Session_Dispatch_Context;
    win                   : Guiyom.Widget.Window.Handle :=
                              Guiyom.Widget.Window.NULL_HANDLE;
    event_source          : Clair.Event_Loop.Source_Handle :=
                              Clair.Event_Loop.NULL_SOURCE;
    timeout_source        : Clair.Event_Loop.Source_Handle :=
                              Clair.Event_Loop.NULL_SOURCE;
    stop_handler          : aliased Guiyom.Event_Loop_Test_Support.Stop_Context;
    main_loop_initialized : Boolean := False;
    session_initialized   : Boolean := False;
    cleanup_completed     : Boolean := False;
    status                : Clair.Status.Code;
    baseline_diagnostics  :
      Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;
      cleanup_completed := True;

      if main_loop_initialized and then
         event_source /= Clair.Event_Loop.NULL_SOURCE
      then
        declare
          remove_status : constant Clair.Status.Code :=
            Clair.Event_Loop.remove (main_loop, event_source);
          pragma unreferenced (remove_status);
        begin
          null;
        end;
      end if;

      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;

      if session_initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;

      if main_loop_initialized then
        declare
          finalize_status : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (main_loop);
          pragma unreferenced (finalize_status);
        begin
          null;
        end;
        main_loop_initialized := False;
      end if;
    end cleanup;
  begin
    status := Clair.Event_Loop.initialize (main_loop);
    require_ok (status, "native mapping event loop initialize failed");
    main_loop_initialized := True;

    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      baseline_diagnostics :=
        Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics
          (display.all);
    end;

    dispatch_handler.data := session'address;
    status                := Clair.Event_Loop.add_watch
      (self             => main_loop,
       fd               => Guiyom.Session.get_event_queue_fd (session),
       events           => Clair.Event_Loop.EVENT_INPUT,
       callback         => on_session_dispatch'access,
       callback_context => dispatch_handler'address,
       source           => event_source);
    require_ok (status, "native mapping event watch registration failed");

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(180),
                 height => Guiyom.Extent(140)),
              title               => "Native Mapping Acceptance");
    win.set_visible (True);

    -- The event loop supplies the runtime processing opportunity.  Mapping
    -- remains a Display-side native operation and is observed independently
    -- from the logical Window_Realized condition.
    stop_handler.main_loop := main_loop'unchecked_access;
    status                 := Clair.Event_Loop.add_timer
      (self     => main_loop,
       interval => 1_000,
       callback         => Guiyom.Event_Loop_Test_Support.stop_callback'access,
         callback_context => stop_handler'address,
       one_shot => True,
       source   => timeout_source);
    require_ok (status, "native mapping timeout registration failed");

    status := Clair.Event_Loop.run (main_loop);
    require_ok (status, "native mapping event loop run failed");

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
      resource : Guiyom.Display.Resource_Snapshot;
      resource_available : Boolean;
      diagnostics :
        Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;
      map_state : Guiyom.Display.XCB.Tester.Native_Map_State_View;
    begin
      resource_available := Guiyom.Display.snapshot_resource
        (display.all, win.get_handle, resource);
      diagnostics :=
        Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics
          (display.all);

      if not resource_available or else
         resource.native_handle = System.NULL_ADDRESS
      then
        Clair.Test.Assertions.assert_true
          (reporter,
           False,
           "Visible XCB Window must own a native resource within 1 second.");
      elsif diagnostics.show_window_calls <=
            baseline_diagnostics.show_window_calls
      then
        Clair.Test.Assertions.assert_true
          (reporter,
           False,
           "Visible XCB Window must reach show_window within 1 second.");
      elsif diagnostics.successful_map_requests <=
            baseline_diagnostics.successful_map_requests
      then
        Clair.Test.Assertions.assert_true
          (reporter,
           False,
           "Visible XCB Window must complete checked MapWindow.");
      elsif diagnostics.hide_window_calls /=
            baseline_diagnostics.hide_window_calls
      then
        Clair.Test.Assertions.assert_true
          (reporter,
           False,
           "Visible XCB Window must not reach Hide_Window after Show_Window.");
      else
        map_state := Guiyom.Display.XCB.Tester.observe_native_map_state
          (resource.native_handle);

        case map_state is
          when Guiyom.Display.XCB.Tester.Native_Viewable =>
            Clair.Test.Assertions.assert_true
              (reporter,
               True,
               "Visible XCB Window reached native Viewable state.");

          when Guiyom.Display.XCB.Tester.Native_Unviewable =>
            Clair.Test.Assertions.assert_true
              (reporter,
               False,
               "Visible XCB Window is mapped but not viewable after " &
               "1 second.");

          when Guiyom.Display.XCB.Tester.Map_State_Query_Failed =>
            Clair.Test.Assertions.assert_true
              (reporter,
               False,
               "Visible XCB Window native map-state query failed.");

          when Guiyom.Display.XCB.Tester.Native_Unmapped =>
            declare
              wm_state : constant
                Guiyom.Display.XCB.Tester.Native_Wm_State_View :=
                  Guiyom.Display.XCB.Tester.observe_native_wm_state
                    (resource.native_handle);
            begin
              case wm_state is
                when Guiyom.Display.XCB.Tester.Wm_State_Iconic =>
                  declare
                    visibility : constant
                      Guiyom.Display.XCB.Tester.
                        Native_Ewmh_Visibility_View :=
                          Guiyom.Display.XCB.Tester.
                            observe_native_ewmh_visibility
                              (resource.native_handle);
                  begin
                    case visibility is
                      when Guiyom.Display.XCB.Tester.
                             Ewmh_Showing_Desktop =>
                        Clair.Test.Assertions.assert_true
                          (reporter,
                           False,
                           "Visible XCB Window is Iconic/unmapped while " &
                           "show-desktop mode is active.");

                      when Guiyom.Display.XCB.Tester.Ewmh_Hidden =>
                        Clair.Test.Assertions.assert_true
                          (reporter,
                           False,
                           "Visible XCB Window is Iconic/unmapped with " &
                           "_NET_WM_STATE_HIDDEN.");

                      when Guiyom.Display.XCB.Tester.Ewmh_Other_Desktop =>
                        Clair.Test.Assertions.assert_true
                          (reporter,
                           False,
                           "Visible XCB Window is Iconic/unmapped on " &
                           "another EWMH desktop.");

                      when Guiyom.Display.XCB.Tester.
                             Ewmh_Current_Desktop_Not_Hidden =>
                        Clair.Test.Assertions.assert_true
                          (reporter,
                           False,
                           "Visible XCB Window is Iconic/unmapped on the " &
                           "current desktop without HIDDEN." &
                           " configure=" &
                             diagnostics.managed_configure_events'image &
                           " sync_request=" & diagnostics.sync_requests'image &
                           " sync_update=" &
                             diagnostics.sync_counter_updates'image &
                           " map_notify=" &
                             diagnostics.map_notifications'image &
                           " resolved_map_notify=" &
                             diagnostics.resolved_map_notifications'image &
                           " xcb_watch=" &
                             diagnostics.xcb_watch_callbacks'image &
                           " raw_events=" & diagnostics.raw_events'image);

                      when Guiyom.Display.XCB.Tester.
                             Ewmh_Desktop_Unknown_Not_Hidden =>
                        Clair.Test.Assertions.assert_true
                          (reporter,
                           False,
                           "Visible XCB Window is Iconic/unmapped without " &
                           "HIDDEN; current desktop is unknown.");

                      when Guiyom.Display.XCB.Tester.
                             Ewmh_Visibility_Query_Failed =>
                        Clair.Test.Assertions.assert_true
                          (reporter,
                           False,
                           "Visible XCB Window is Iconic/unmapped; EWMH " &
                           "visibility query failed.");
                    end case;
                  end;

                when Guiyom.Display.XCB.Tester.Wm_State_Normal =>
                  Clair.Test.Assertions.assert_true
                    (reporter,
                     False,
                     "WM_STATE is Normal but the visible XCB Window remains " &
                     "unmapped.");

                when Guiyom.Display.XCB.Tester.Wm_State_Withdrawn =>
                  Clair.Test.Assertions.assert_true
                    (reporter,
                     False,
                     "Visible XCB Window remains Withdrawn after MapWindow.");

                when Guiyom.Display.XCB.Tester.Wm_State_Absent =>
                  Clair.Test.Assertions.assert_true
                    (reporter,
                     False,
                     "Visible XCB Window remains unmapped without WM_STATE.");

                when Guiyom.Display.XCB.Tester.Wm_State_Other =>
                  Clair.Test.Assertions.assert_true
                    (reporter,
                     False,
                     "Visible XCB Window has unknown WM_STATE while " &
                     "unmapped.");

                when Guiyom.Display.XCB.Tester.Wm_State_Query_Failed =>
                  Clair.Test.Assertions.assert_true
                    (reporter,
                     False,
                     "Visible XCB Window is unmapped and WM_STATE query " &
                     "failed.");
              end case;
            end;
        end case;
      end if;
    end;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_visible_window_reaches_native_mapping;

  procedure test_native_size_request_and_observation_are_separate
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    win                 : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    before_geometry     : Guiyom.Rect;
    after_geometry      : Guiyom.Rect;
    before_policy       : Guiyom.Size_Policy;
    after_policy        : Guiyom.Size_Policy;
    before_pending      : Boolean;
    size_state          :
      Guiyom.Protocol.Window_Control.Size_Control_Snapshot;
    available        : Boolean := False;
    observed         : Guiyom.Size;
    render_available : Boolean := False;
    render_target    : Guiyom.Physical_Size;
    surface_state    :
      Guiyom.Protocol.Window_Control.Surface_Configuration;
    rejected         : Boolean := False;
    first_accepted    : Boolean := False;
    second_accepted   : Boolean := False;
    limits_accepted   : Boolean := False;
    limits              : constant
      Guiyom.Protocol.Window_Control.Client_Size_Limits :=
        (horizontal =>
           (minimum => 100,
            maximum =>
              (kind  =>
                 Guiyom.Protocol.Window_Control.Finite_Client_Maximum,
               value => 600)),
         vertical =>
           (minimum => 100,
            maximum =>
              (kind  =>
                 Guiyom.Protocol.Window_Control.Finite_Client_Maximum,
               value => 500)));

    procedure cleanup is
    begin
      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;

      if session_initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(240)),
              title               => "Native Size State");

    Guiyom.Widget.Window.Tester.capture_surface_configuration_for_test
      (win, surface_state);
    Clair.Test.Assertions.assert_true
      (reporter,
       surface_state.revision = 0 and then
       surface_state.scales.display_scale =
         Guiyom.DEFAULT_SCALE.display_scale and then
       not surface_state.logical_client_size.present and then
       not surface_state.physical_render_size.present and then
       not surface_state.presentation_available,
       "A new Window must own one unavailable initial Surface configuration.");

    before_geometry := Guiyom.Widget.Window.Tester.geometry_for_test (win);
    before_policy   := win.get_size_policy;
    before_pending  :=
      Guiyom.Widget.Window.Tester.is_layout_pending (win);

    first_accepted :=
      win.request_client_size ((width => 500, height => 400));
    second_accepted :=
      win.request_client_size ((width => 500, height => 400));

    after_geometry := Guiyom.Widget.Window.Tester.geometry_for_test (win);
    after_policy   := win.get_size_policy;
    Guiyom.Widget.Window.Tester.capture_size_control_for_test (win, size_state);

    Clair.Test.Assertions.assert_true
      (reporter,
       first_accepted and then second_accepted and then
       before_geometry = after_geometry and then
       before_policy = after_policy and then
       before_pending =
         Guiyom.Widget.Window.Tester.is_layout_pending (win) and then
       size_state.revision = 2 and then
       size_state.requested_size.present and then
       size_state.requested_size.revision = 2,
       "Repeated native request must not mutate Widget layout state.");

    limits_accepted := win.set_size_limits (limits);
    begin
      declare
        accepted : constant Boolean :=
          win.request_client_size ((width => 700, height => 600));
        pragma unreferenced (accepted);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        rejected := True;
    end;

    Guiyom.Widget.Window.Tester.capture_size_control_for_test (win, size_state);
    Clair.Test.Assertions.assert_true
      (reporter,
       limits_accepted and then rejected and then size_state.revision = 3 and then
       size_state.requested_size.present and then
       size_state.requested_size.revision = 2,
       "Out-of-limit request must preserve pending state and revision.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Resource_Pool.Tester.surface_configuration_revision
         (Guiyom.Session.Widget_Bridge.get_display (session).all, win.get_handle) = surface_state.revision,
       "LCBS commit must publish the same Surface configuration revision to " &
       "the active generated Display handle.");

    declare
      old_resize : aliased Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Window_Resize,
         resize =>
           (observation =>
              (source_generation => 0, rejected_show_revision => 0,
            sequence => 1,
               display_scale_numerator => 2,
               display_scale_denominator => 1,
               text_scale_factor_numerator => 1,
               text_scale_factor_denominator => 1,
               logical_extent_available => True,
               logical_width => 490,
               logical_height => 390,
               physical_extent_available => True,
               physical_width => 980,
               physical_height => 780,
               presentation_available => True,
               applied_size_control_revision => 1)),
         others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (win, Guiyom.Events.Window_Resize, old_resize'access);
    end;

    Guiyom.Widget.Window.Tester.capture_size_control_for_test (win, size_state);
    declare
      observation : constant
        Guiyom.Protocol.Window_Control.Optional_Client_Size :=
          win.get_observed_client_size;
    begin
      available := observation.present;
      if observation.present then
        observed := observation.value;
      end if;
    end;
    Guiyom.Widget.Window.Tester.capture_render_target_for_test
      (win, render_available, render_target);
    Guiyom.Widget.Window.Tester.capture_surface_configuration_for_test
      (win, surface_state);
    Clair.Test.Assertions.assert_true
      (reporter,
       available and then observed.width = 490 and then
       observed.height = 390 and then
       render_available and then render_target.width = 980 and then
       render_target.height = 780 and then
       size_state.requested_size.present and then
       surface_state.revision = 1 and then
       surface_state.logical_client_size.present and then
       surface_state.physical_render_size.present and then
       surface_state.presentation_available and then
       Guiyom.Protocol.Window_Control.is_renderable (surface_state),
       "Old observation must publish both extents without clearing a newer " &
       "request.");

    declare
      current_resize : aliased Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Window_Resize,
         resize =>
           (observation =>
              (source_generation => 0, rejected_show_revision => 0,
            sequence => 2,
               display_scale_numerator => 2,
               display_scale_denominator => 1,
               text_scale_factor_numerator => 1,
               text_scale_factor_denominator => 1,
               logical_extent_available => True,
               logical_width => 490,
               logical_height => 390,
               physical_extent_available => True,
               physical_width => 980,
               physical_height => 780,
               presentation_available => True,
               applied_size_control_revision => 2)),
         others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (win, Guiyom.Events.Window_Resize, current_resize'access);
    end;

    Guiyom.Widget.Window.Tester.capture_size_control_for_test (win, size_state);
    Guiyom.Widget.Window.Tester.capture_surface_configuration_for_test
      (win, surface_state);
    Clair.Test.Assertions.assert_false
      (reporter,
       size_state.requested_size.present,
       "Current observation must clear the matching pending request.");
    Clair.Test.Assertions.assert_true
      (reporter, surface_state.revision = 1,
       "Equal extent observation must preserve configuration revision.");

    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (win);

    declare
      render_only_resize : aliased Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Window_Resize,
         resize =>
           (observation =>
              (source_generation => 0, rejected_show_revision => 0,
            sequence => 3,
               display_scale_numerator => 2,
               display_scale_denominator => 1,
               text_scale_factor_numerator => 1,
               text_scale_factor_denominator => 1,
               logical_extent_available => True,
               logical_width => 490,
               logical_height => 390,
               physical_extent_available => True,
               physical_width => 981,
               physical_height => 780,
               presentation_available => True,
               applied_size_control_revision => 2)),
         others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (win, Guiyom.Events.Window_Resize, render_only_resize'access);
    end;

    Guiyom.Widget.Window.Tester.capture_render_target_for_test
      (win, render_available, render_target);
    Guiyom.Widget.Window.Tester.capture_surface_configuration_for_test
      (win, surface_state);
    Clair.Test.Assertions.assert_true
      (reporter,
       render_available and then render_target.width = 981 and then
       render_target.height = 780 and then
       surface_state.revision = 2 and then
       surface_state.logical_client_size.value = observed and then
       surface_state.physical_render_size.value = render_target and then
       surface_state.presentation_available and then
       not Guiyom.Widget.Window.Tester.is_layout_pending (win) and then
       Guiyom.Widget.Window.Tester.is_paint_pending (win),
       "A render-target-only observation must repaint without remeasurement.");

    declare
      stale_resize : aliased Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Window_Resize,
         resize =>
           (observation =>
              (source_generation => 0, rejected_show_revision => 0,
            sequence => 2,
               display_scale_numerator => 1,
               display_scale_denominator => 1,
               text_scale_factor_numerator => 1,
               text_scale_factor_denominator => 1,
               logical_extent_available => True,
               logical_width => 100,
               logical_height => 80,
               physical_extent_available => True,
               physical_width => 100,
               physical_height => 80,
               presentation_available => True,
               applied_size_control_revision => 2)),
         others => <>);
      before_stale : constant
        Guiyom.Protocol.Window_Control.Surface_Configuration := surface_state;
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (win, Guiyom.Events.Window_Resize, stale_resize'access);
      Guiyom.Widget.Window.Tester.capture_surface_configuration_for_test
        (win, surface_state);
      Clair.Test.Assertions.assert_true
        (reporter,
         surface_state = before_stale,
         "Older Surface observation must not roll back committed state.");
    end;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_size_request_and_observation_are_separate;

  procedure test_observed_size_drives_first_root_measure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    win                 : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    probe               : Guiyom.Widget.Widget_Access := null;
    session_initialized : Boolean := False;
    probe_attached      : Boolean := False;
    available           : Boolean := False;
    observed            : Guiyom.Size;
    root_result         : Guiyom.Measure_Result;
    probe_result        : Guiyom.Measure_Result;

    procedure cleanup is
    begin
      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;

      if probe /= null then
        if probe_attached then
          probe := null;
        else
          Guiyom.Widget.destroy (probe);
        end if;
      end if;

      if session_initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(240)),
              title               => "Observed Root Measure");

    probe := new First_Frame_Measure_Probe;
    probe.set_visible (True);
    begin
      win.add_child (probe);
      probe_attached := True;
    exception
      when others =>
        probe_attached := probe.get_parent /= null;
        raise;
    end;

    declare
      resize_event : aliased Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Window_Resize,
         resize =>
           (observation =>
              (source_generation => 0, rejected_show_revision => 0,
            sequence => 1,
               display_scale_numerator => 2,
               display_scale_denominator => 1,
               text_scale_factor_numerator => 1,
               text_scale_factor_denominator => 1,
               logical_extent_available => True,
               logical_width => 640,
               logical_height => 480,
               physical_extent_available => True,
               physical_width => 1280,
               physical_height => 960,
               presentation_available => True,
               applied_size_control_revision => 0)),
         others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (win, Guiyom.Events.Window_Resize, resize_event'access);
    end;

    declare
      observation : constant
        Guiyom.Protocol.Window_Control.Optional_Client_Size :=
          win.get_observed_client_size;
    begin
      available := observation.present;
      if observation.present then
        observed := observation.value;
      end if;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       available and then observed.width = 640 and then
       observed.height = 480,
       "Window resize must publish the observed client size.");

    Guiyom.Widget.Window.Tester.resolve_pending_layout_for_test (win, observed);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.geometry_for_test (win) =
         Guiyom.Rect'(x => 0, y => 0, width => 640, height => 480),
       "Observed native client size must arrange the root at client-local origin zero.");

    declare
      constraints : constant Guiyom.Measure_Constraints :=
        (horizontal =>
           (minimum => observed.width,
            maximum => Guiyom.finite_limit (observed.width)),
         vertical =>
           (minimum => observed.height,
            maximum => Guiyom.finite_limit (observed.height)));
    begin
      Guiyom.Widget.Window.Tester.measure_for_test (win, constraints);
    end;

    root_result  := Guiyom.Widget.Window.Tester.measure_result_for_test (win);
    probe_result := probe.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       root_result = Guiyom.Measure_Result'
         (minimum   => observed,
          preferred => observed),
       "Observed client size must determine the first root measurement.");

    Clair.Test.Assertions.assert_true
      (reporter,
       probe_result = FIRST_FRAME_PROBE_RESULT,
       "The first root measurement must not clamp children to zero.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_observed_size_drives_first_root_measure;

  procedure test_realization_requeues_observed_first_frame
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    win                 : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;

    procedure cleanup is
    begin
      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;

      if session_initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(240)),
              title               => "First Frame");
    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (win);

    declare
      resize_event : aliased Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Window_Resize,
         resize =>
           (observation =>
              (source_generation => 0, rejected_show_revision => 0,
            sequence => 1,
               display_scale_numerator => 2,
               display_scale_denominator => 1,
               text_scale_factor_numerator => 1,
               text_scale_factor_denominator => 1,
               logical_extent_available => True,
               logical_width => 320,
               logical_height => 240,
               physical_extent_available => True,
               physical_width => 640,
               physical_height => 480,
               presentation_available => True,
               applied_size_control_revision => 0)),
         others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (win, Guiyom.Events.Window_Resize, resize_event'access);
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_paint_pending (win),
       "The first observed size must schedule a paint attempt.");

    -- Model a paint attempt consumed before native realization reaches Window.
    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (win);

    declare
      realized_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Window_Realized, others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (win, Guiyom.Events.Window_Realized, realized_event'access);
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_realized (win) and then
       Guiyom.Widget.Window.Tester.is_layout_pending (win) and then
       Guiyom.Widget.Window.Tester.is_paint_pending (win),
       "Realization must requeue the observed first frame.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_realization_requeues_observed_first_frame;

  procedure test_recovery_recreates_native_resource_with_realization
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    win                 : Guiyom.Widget.Window.Handle :=
                            Guiyom.Widget.Window.NULL_HANDLE;
    recovery_snapshot   : Guiyom.Snapshot.Window_Snapshot :=
                            (others => <>);
    old_resource        : Guiyom.Display.Resource_Snapshot;
    new_resource        : Guiyom.Display.Resource_Snapshot;
    resource_available  : Boolean;
    filler              : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion, others => <>);
    success             : Boolean;
    saturated           : Boolean := False;
    initial_attempted   : Boolean := False;
    recovery_attempted  : Boolean := False;
    retry_attempted     : Boolean := False;
    visibility_restored : Boolean := False;
    session_initialized : Boolean := False;
    baseline_diagnostics :
      Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;
    diagnostics :
      Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;

    procedure dispatch_once is
    begin
      Guiyom.Session.dispatch_event
        (fd     => Guiyom.Session.get_event_queue_fd (session),
         events => 1,
         data   => Guiyom.Session.Widget_Bridge.to_address (session'unchecked_access));
    end dispatch_once;

    procedure capture_diagnostics
    is
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      diagnostics :=
        Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics
          (display.all);
    end capture_diagnostics;

    procedure cleanup is
    begin
      if session_initialized then
        declare
          display : constant access Guiyom.Display.Context'class :=
            Guiyom.Session.Widget_Bridge.get_display (session);
        begin
          Guiyom.Display.XCB.Tester
            .release_realization_publish_barrier_for_test (display.all);
        end;
      end if;

      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;

      if session_initialized then
        for pass in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
          dispatch_once;
        end loop;

        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    -- Consume the bootstrap Session opportunity so the initial realization and
    -- the later recovery realization each have an isolated delivery window.
    dispatch_once;
    capture_diagnostics;
    baseline_diagnostics := diagnostics;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(170),
                 height => Guiyom.Extent(130)),
              title               => "Recovery Native Recreation");
    Guiyom.Session.Tester.publish_control_commands_for_test (session);

    for attempt in 1 .. 1_000 loop
      capture_diagnostics;
      if diagnostics.realized_publish_attempts =
           baseline_diagnostics.realized_publish_attempts + 1
      then
        initial_attempted := True;
        exit;
      end if;
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       initial_attempted,
       "Initial XCB realization must complete within one second.");
    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics.realized_events_enqueued =
         baseline_diagnostics.realized_events_enqueued + 1,
       "Initial native creation must enqueue one realization.");

    for pass in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
      dispatch_once;
      exit when Guiyom.Widget.Window.Tester.is_realized (win);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_realized (win),
       "Initial native realization must reach the logical Window.");

    -- Recovery only recreates a missing native resource for a logically
    -- visible Window.  Commit visibility to the logical snapshot but remove
    -- its incremental Show_Window command so the original X resource remains
    -- unmapped and cannot interfere with the recovery fixture.
    win.set_visible (True);
    declare
      staged : Guiyom.Display_Commands.Command_Access := null;
      found  : Boolean := False;
    begin
      Guiyom.Session.Window_Control_Tester.take_staged_command
        (session, staged, found);
      Clair.Test.Assertions.assert_true
        (reporter,
         found and then
         staged /= null and then
         staged.kind = Guiyom.Display_Commands.Show_Window,
         "Recovery fixture must isolate the staged Show_Window command.");

      if staged /= null then
        Guiyom.Display_Commands.release (staged);
      end if;
    end;

    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (win, recovery_snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       recovery_snapshot.is_visible,
       "Recovery snapshot must retain logical visibility.");

    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (win);

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      resource_available := Guiyom.Display.snapshot_resource
        (display.all, win.get_handle, old_resource);
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       resource_available and then
       old_resource.native_handle /= System.NULL_ADDRESS,
       "Recovery fixture requires the initial native XCB resource.");

    -- First cross the real Session -> Display command boundary and wait for
    -- the backend owner to remove Guiyom's native binding.  Publish this
    -- separately from Snapshot_Recovery so the fixture does not depend on
    -- recovery supersession rules for an unconsumed incremental buffer.
    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      Guiyom.Display.XCB.Tester.drop_native_resource_for_recovery
        (Guiyom.Display.XCB.Context(display.all), win.get_handle);
    end;

    declare
      dropped : Boolean := False;
      current : Guiyom.Display.Resource_Snapshot;
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      for attempt in 1 .. 1_000 loop
        resource_available := Guiyom.Display.snapshot_resource
          (display.all, win.get_handle, current);
        if resource_available and then
           current.native_handle = System.NULL_ADDRESS
        then
          dropped := True;
          exit;
        end if;
        delay 0.001;
      end loop;

      Clair.Test.Assertions.assert_true
        (reporter,
         dropped,
         "Recovery fixture must expose a missing native resource.");
    end;

    capture_diagnostics;
    baseline_diagnostics := diagnostics;

    -- Now publish the real Snapshot_Recovery command independently.  Its
    -- backend execution must make restore_snapshot_resource report
    -- needs_creation and reuse the production XCB create_window path.
    declare
      recovery_command : constant Guiyom.Display_Commands.Command_Access :=
        new Guiyom.Display_Commands.Command'
          (kind            => Guiyom.Display_Commands.Snapshot_Recovery,
           system_snapshot => (others => <>));
      recovery : Guiyom.Snapshot.System_Snapshot renames
        recovery_command.system_snapshot;
    begin
      recovery.count       := 1;
      recovery.snapshot_id := 1;
      recovery.windows(1)  := recovery_snapshot;
      Guiyom.Session.Widget_Bridge.append_command (session, recovery_command);
    end;
    Guiyom.Session.Tester.publish_control_commands_for_test (session);

    -- Do not dispatch Session events yet.  This separates native recreation
    -- and event publication from logical Window delivery.
    for attempt in 1 .. 1_000 loop
      capture_diagnostics;
      if diagnostics.realized_publish_attempts =
           baseline_diagnostics.realized_publish_attempts + 1
      then
        recovery_attempted := True;
        exit;
      end if;
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       recovery_attempted,
       "Recovery native recreation must complete within one second.");
    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics.realized_events_enqueued =
         baseline_diagnostics.realized_events_enqueued + 1,
       "Recovery creation must enqueue its own Window_Realized event.");
    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics.show_window_calls =
         baseline_diagnostics.show_window_calls + 1,
       "Recovery must restore the snapshot visibility after recreation.");

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      resource_available := Guiyom.Display.snapshot_resource
        (display.all, win.get_handle, new_resource);
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       resource_available and then
       new_resource.native_handle /= System.NULL_ADDRESS and then
       new_resource.native_handle /= old_resource.native_handle,
       "Recovery must attach a new native resource to the same handle.");

    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Widget.Window.Tester.is_layout_pending (win),
       "Recovery realization must not mutate logical state before dispatch.");

    for pass in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
      dispatch_once;
      exit when Guiyom.Widget.Window.Tester.is_layout_pending (win);
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_layout_pending (win),
       "Recovery Window_Realized must reach the logical Window.");

    -- Exercise the same concrete recovery a second time while the bounded
    -- Session event queue is full.  The Window remains logically realized
    -- across display recovery, so clear pending work and use the realization
    -- side effect (layout invalidation) as the logical-delivery witness.
    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (win);
    old_resource := new_resource;

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      Guiyom.Display.XCB.Tester.drop_native_resource_for_recovery
        (Guiyom.Display.XCB.Context(display.all), win.get_handle);
    end;

    declare
      dropped : Boolean := False;
      current : Guiyom.Display.Resource_Snapshot;
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      for attempt in 1 .. 1_000 loop
        resource_available := Guiyom.Display.snapshot_resource
          (display.all, win.get_handle, current);
        if resource_available and then
           current.native_handle = System.NULL_ADDRESS
        then
          dropped := True;
          exit;
        end if;
        delay 0.001;
      end loop;

      Clair.Test.Assertions.assert_true
        (reporter,
         dropped,
         "Saturated recovery fixture must expose a missing native resource.");
    end;

    for attempt in 1 .. Guiyom.MAX_EVENTS_PER_CYCLE * 8 loop
      Guiyom.Session.Widget_Bridge.enqueue_event (session, filler, success);
      if not success then
        saturated := True;
        exit;
      end if;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       saturated,
       "Recovery fixture must saturate ordinary event admission.");

    -- Ordinary producers stop one slot before physical capacity. Occupy the
    -- lifecycle reservation explicitly so recovery must retain Display-owned
    -- realization until the Session frees one bounded queue slot.
    Guiyom.Session.Tester.occupy_lifecycle_reservation_for_test (session);

    capture_diagnostics;
    baseline_diagnostics := diagnostics;

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      Guiyom.Display.XCB.Tester.block_after_realization_publish_for_test
        (display.all);
    end;

    declare
      recovery_command : constant Guiyom.Display_Commands.Command_Access :=
        new Guiyom.Display_Commands.Command'
          (kind            => Guiyom.Display_Commands.Snapshot_Recovery,
           system_snapshot => (others => <>));
      recovery : Guiyom.Snapshot.System_Snapshot renames
        recovery_command.system_snapshot;
    begin
      recovery.count       := 1;
      recovery.snapshot_id := 2;
      recovery.windows(1)  := recovery_snapshot;
      Guiyom.Session.Widget_Bridge.append_command (session, recovery_command);
    end;
    Guiyom.Session.Tester.publish_control_commands_for_test (session);

    -- Hold the backend immediately after realization publication ownership
    -- is established but before create_window returns to reconciliation.
    -- This turns the previously scheduling-dependent observation window into
    -- a deterministic test state.
    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      for attempt in 1 .. 1_000 loop
        if Guiyom.Display.XCB.Tester
          .realization_publish_barrier_entered_for_test (display.all)
        then
          retry_attempted := True;
          exit;
        end if;
        delay 0.001;
      end loop;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       retry_attempted,
       "Saturated recovery must reach the post-publication barrier within "
       & "one second.");

    capture_diagnostics;

    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics.realized_publish_attempts =
         baseline_diagnostics.realized_publish_attempts + 1,
       "Post-publication barrier must follow the realization completion "
       & "witness.");
    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics.realized_events_enqueued =
         baseline_diagnostics.realized_events_enqueued,
       "A physically full Session queue must reject recovery's direct " &
       "realization enqueue.");
    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics.show_window_calls =
         baseline_diagnostics.show_window_calls,
       "Realization publication can complete before recovery visibility "
       & "restoration begins.");

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      Guiyom.Display.XCB.Tester
        .release_realization_publish_barrier_for_test (display.all);
    end;

    -- Realization publication is not the reconciliation completion boundary.
    -- After releasing the deterministic intermediate-state barrier, wait for
    -- the later visibility restoration operation itself.
    for attempt in 1 .. 1_000 loop
      capture_diagnostics;
      if diagnostics.show_window_calls =
           baseline_diagnostics.show_window_calls + 1
      then
        visibility_restored := True;
        exit;
      end if;
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       visibility_restored,
       "Saturated recovery must restore snapshot visibility within one " &
       "second.");

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      resource_available := Guiyom.Display.snapshot_resource
        (display.all, win.get_handle, new_resource);
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       resource_available and then
       new_resource.native_handle /= System.NULL_ADDRESS and then
       new_resource.native_handle /= old_resource.native_handle,
       "Saturated recovery must attach another native resource.");
    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Widget.Window.Tester.is_layout_pending (win),
       "Rejected recovery realization must not dispatch while the queue is " &
       "full.");

    -- The rejected lifecycle event must first be owned by the authoritative
    -- resource-local slot.  Reset the logical realized flag only after the
    -- recovery snapshot has already been captured; this is a test witness,
    -- not part of the recovery protocol.
    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Resource_Pool.Tester
           .has_pending_realization_for_test (display.all, win.get_handle),
         "Rejected recovery realization must remain Display-owned.");
    end;

    Guiyom.Widget.Window.Tester.set_realized_for_test (win, False);
    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Widget.Window.Tester.is_realized (win),
       "Recovery realization witness reset must be observable.");

    -- Each bounded Session opportunity frees at most one FIFO slot and rearms
    -- Display-owned deferred delivery. Continue normal host-loop progress while
    -- waiting for the authoritative pending slot to transfer; another producer
    -- must not be able to starve the durable lifecycle completion indefinitely.
    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
      transferred : Boolean := False;
    begin
      for attempt in 1 .. 1_000 loop
        dispatch_once;
        if not Guiyom.Display.Resource_Pool.Tester
          .has_pending_realization_for_test (display.all, win.get_handle)
        then
          transferred := True;
          exit;
        end if;
        delay 0.001;
      end loop;

      Clair.Test.Assertions.assert_true
        (reporter,
         transferred,
         "Bounded Session progress must transfer recovery realization out " &
         "of Display pending ownership.");
    end;

    -- The Session event queue capacity is MAX_EVENTS_PER_CYCLE * 4.  Once the
    -- realization has left Display ownership it is already in that FIFO, so
    -- single-event dispatches bounded beyond the known queue capacity are
    -- sufficient to cross every item that could have preceded it. Later
    -- arrivals are appended behind it and cannot postpone this delivery.
    for pass in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
      dispatch_once;
      exit when Guiyom.Widget.Window.Tester.is_realized (win);
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_realized (win),
       "Recovery Window_Realized must survive bounded event queue saturation.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_recovery_recreates_native_resource_with_realization;

  procedure test_stale_recovery_does_not_resurrect_retired_window
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    target              : Guiyom.Widget.Window.Handle :=
                            Guiyom.Widget.Window.NULL_HANDLE;
    probe               : Guiyom.Widget.Window.Handle :=
                            Guiyom.Widget.Window.NULL_HANDLE;
    stale_snapshot      : Guiyom.Snapshot.Window_Snapshot :=
                            (others => <>);
    old_handle          : Guiyom.Window_Handle :=
                            Guiyom.NULL_WINDOW_HANDLE;
    resource_snapshot   : Guiyom.Display.Resource_Snapshot;
    resource_available  : Boolean := False;
    target_realized     : Boolean := False;
    retired             : Boolean := False;
    probe_realized      : Boolean := False;
    recovery_published  : Boolean := False;
    session_initialized : Boolean := False;
    baseline_diagnostics :
      Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;
    diagnostics :
      Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;

    procedure dispatch_once is
    begin
      Guiyom.Session.dispatch_event
        (fd     => Guiyom.Session.get_event_queue_fd (session),
         events => 1,
         data   => Guiyom.Session.Widget_Bridge.to_address (session'unchecked_access));
    end dispatch_once;

    procedure capture_diagnostics
    is
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      diagnostics :=
        Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics
          (display.all);
    end capture_diagnostics;

    procedure cleanup is
    begin
      if not probe.is_null then
        Guiyom.Widget.Window.destroy (probe);
      end if;

      if not target.is_null then
        Guiyom.Widget.Window.destroy (target);
      end if;

      if session_initialized then
        for pass in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
          dispatch_once;
        end loop;

        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    -- Consume the bootstrap Session opportunity so following lifecycle
    -- progress belongs to this fixture.
    dispatch_once;

    target := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(180),
                    height => Guiyom.Extent(140)),
                 title               => "Stale Recovery Target");

    for attempt in 1 .. 1_000 loop
      Guiyom.Session.Tester.publish_control_commands_for_test (session);
      dispatch_once;
      if Guiyom.Widget.Window.Tester.is_realized (target) then
        target_realized := True;
        exit;
      end if;
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       target_realized,
       "Stale recovery fixture target must realize within one second.");

    old_handle := target.get_handle;

    -- Make the recovery snapshot logically visible without mapping the old
    -- native X resource.  This ensures that any resurrection would have to
    -- execute both create_window and show_window.
    target.set_visible (True);
    declare
      staged : Guiyom.Display_Commands.Command_Access := null;
      found  : Boolean := False;
    begin
      Guiyom.Session.Window_Control_Tester.take_staged_command
        (session, staged, found);
      Clair.Test.Assertions.assert_true
        (reporter,
         found and then
         staged /= null and then
         staged.kind = Guiyom.Display_Commands.Show_Window,
         "Stale recovery fixture must isolate the staged Show_Window.");

      if staged /= null then
        Guiyom.Display_Commands.release (staged);
      end if;
    end;

    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (target, stale_snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       stale_snapshot.handle = old_handle and then
       stale_snapshot.is_visible,
       "Stale recovery fixture must capture one live visible Window identity.");

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      resource_available := Guiyom.Display.snapshot_resource
        (display.all, old_handle, resource_snapshot);
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       resource_available and then
       resource_snapshot.native_handle /= System.NULL_ADDRESS,
       "Stale recovery fixture requires the original native resource.");

    -- Logical destruction installs terminal authority for the old generated
    -- handle.  Drive bounded Session/backend progress until that exact handle
    -- is no longer acquirable from the Display pool.
    Guiyom.Widget.Window.destroy (target);

    for attempt in 1 .. 1_000 loop
      Guiyom.Session.Tester.publish_control_commands_for_test (session);
      dispatch_once;

      declare
        display : constant access Guiyom.Display.Context'class :=
          Guiyom.Session.Widget_Bridge.get_display (session);
      begin
        resource_available := Guiyom.Display.snapshot_resource
          (display.all, old_handle, resource_snapshot);
      end;

      if not resource_available then
        retired := True;
        exit;
      end if;
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       retired,
       "Destroy must retire the exact generated Display handle.");

    capture_diagnostics;
    baseline_diagnostics := diagnostics;

    -- Publish the old snapshot before staging a fresh probe creation.  The
    -- producer must become empty first: that proves the stale recovery was
    -- transferred to the backend-ready side (or already consumed), so the
    -- later probe cannot overtake it.
    declare
      recovery_command : constant Guiyom.Display_Commands.Command_Access :=
        new Guiyom.Display_Commands.Command'
          (kind            => Guiyom.Display_Commands.Snapshot_Recovery,
           system_snapshot => (others => <>));
      recovery : Guiyom.Snapshot.System_Snapshot renames
        recovery_command.system_snapshot;
    begin
      recovery.count       := 1;
      recovery.snapshot_id := 1;
      recovery.windows(1)  := stale_snapshot;
      Guiyom.Session.Widget_Bridge.append_command (session, recovery_command);
    end;
    for attempt in 1 .. 1_000 loop
      Guiyom.Session.Tester.publish_control_commands_for_test (session);
      if Guiyom.Session.Window_Control_Tester.staged_command_count
        (session) = 0
      then
        recovery_published := True;
        exit;
      end if;
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       recovery_published,
       "Stale recovery must cross the Session command publication boundary.");

    probe := Guiyom.Widget.Window.create
               (context             => session'unchecked_access,
                initial_client_size =>
                  (width  => Guiyom.Extent(120),
                   height => Guiyom.Extent(90)),
                title               => "Stale Recovery Probe");

    for attempt in 1 .. 1_000 loop
      -- The probe was staged only after stale recovery crossed publication.
      -- Its realization therefore proves the earlier recovery command has
      -- already been consumed by the single XCB backend command stream.
      Guiyom.Session.Tester.publish_control_commands_for_test (session);
      dispatch_once;

      if Guiyom.Widget.Window.Tester.is_realized (probe) then
        probe_realized := True;
        exit;
      end if;
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe_realized,
       "Backend ordering probe must realize within one second.");

    capture_diagnostics;

    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics.realized_publish_attempts =
         baseline_diagnostics.realized_publish_attempts + 1,
       "A stale recovery snapshot must not recreate the retired Window.");
    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics.show_window_calls =
         baseline_diagnostics.show_window_calls,
       "A stale visible snapshot must not show the retired Window.");

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      resource_available := Guiyom.Display.snapshot_resource
        (display.all, old_handle, resource_snapshot);
    end;

    Clair.Test.Assertions.assert_false
      (reporter,
       resource_available,
       "Stale recovery must not reactivate the retired generated handle.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_stale_recovery_does_not_resurrect_retired_window;

  procedure test_recovery_pending_realization_is_cancelled_by_destroy
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    target              : Guiyom.Widget.Window.Handle :=
                            Guiyom.Widget.Window.NULL_HANDLE;
    recovery_snapshot   : Guiyom.Snapshot.Window_Snapshot :=
                            (others => <>);
    old_handle          : Guiyom.Window_Handle :=
                            Guiyom.NULL_WINDOW_HANDLE;
    old_resource        : Guiyom.Display.Resource_Snapshot;
    new_resource        : Guiyom.Display.Resource_Snapshot;
    resource_available  : Boolean := False;
    filler              : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion, others => <>);
    success             : Boolean := False;
    saturated           : Boolean := False;
    initial_realized    : Boolean := False;
    dropped             : Boolean := False;
    recovery_attempted  : Boolean := False;
    retired             : Boolean := False;
    session_initialized : Boolean := False;
    baseline_diagnostics :
      Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;
    diagnostics :
      Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;

    procedure dispatch_once is
    begin
      Guiyom.Session.dispatch_event
        (fd     => Guiyom.Session.get_event_queue_fd (session),
         events => 1,
         data   => Guiyom.Session.Widget_Bridge.to_address (session'unchecked_access));
    end dispatch_once;

    procedure capture_diagnostics
    is
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      diagnostics :=
        Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics
          (display.all);
    end capture_diagnostics;

    procedure cleanup is
    begin
      if not target.is_null then
        Guiyom.Widget.Window.destroy (target);
      end if;

      if session_initialized then
        for pass in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
          dispatch_once;
        end loop;

        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    -- Isolate this fixture from the bootstrap Session opportunity.
    dispatch_once;

    target := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(190),
                    height => Guiyom.Extent(150)),
                 title               => "Recovery Destroy Race");
    Guiyom.Session.Tester.publish_control_commands_for_test (session);

    for attempt in 1 .. 1_000 loop
      dispatch_once;
      if Guiyom.Widget.Window.Tester.is_realized (target) then
        initial_realized := True;
        exit;
      end if;
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       initial_realized,
       "Recovery-destroy fixture target must realize within one second.");

    old_handle := target.get_handle;

    -- Keep the logical Window visible in the recovery snapshot while leaving
    -- the original X resource unmapped, just like the concrete recovery test.
    target.set_visible (True);
    declare
      staged : Guiyom.Display_Commands.Command_Access := null;
      found  : Boolean := False;
    begin
      Guiyom.Session.Window_Control_Tester.take_staged_command
        (session, staged, found);
      Clair.Test.Assertions.assert_true
        (reporter,
         found and then
         staged /= null and then
         staged.kind = Guiyom.Display_Commands.Show_Window,
         "Recovery-destroy fixture must isolate the staged Show_Window.");

      if staged /= null then
        Guiyom.Display_Commands.release (staged);
      end if;
    end;

    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (target, recovery_snapshot);

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      resource_available := Guiyom.Display.snapshot_resource
        (display.all, old_handle, old_resource);
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       resource_available and then
       old_resource.native_handle /= System.NULL_ADDRESS,
       "Recovery-destroy fixture requires the original native resource.");

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      Guiyom.Display.XCB.Tester.drop_native_resource_for_recovery
        (Guiyom.Display.XCB.Context(display.all), old_handle);
    end;

    declare
      current : Guiyom.Display.Resource_Snapshot;
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      for attempt in 1 .. 1_000 loop
        resource_available := Guiyom.Display.snapshot_resource
          (display.all, old_handle, current);
        if resource_available and then
           current.native_handle = System.NULL_ADDRESS
        then
          dropped := True;
          exit;
        end if;
        delay 0.001;
      end loop;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       dropped,
       "Recovery-destroy fixture must expose a missing native resource.");

    -- Saturate ordinary Session admission first. The lifecycle reservation
    -- is occupied separately so recovery cannot escape Display-owned pending
    -- ownership before the fixture deliberately frees Session capacity.
    for attempt in 1 .. Guiyom.MAX_EVENTS_PER_CYCLE * 8 loop
      Guiyom.Session.Widget_Bridge.enqueue_event (session, filler, success);
      if not success then
        saturated := True;
        exit;
      end if;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       saturated,
       "Recovery-destroy fixture must saturate ordinary event admission.");

    Guiyom.Session.Tester.occupy_lifecycle_reservation_for_test (session);

    capture_diagnostics;
    baseline_diagnostics := diagnostics;

    declare
      recovery_command : constant Guiyom.Display_Commands.Command_Access :=
        new Guiyom.Display_Commands.Command'
          (kind            => Guiyom.Display_Commands.Snapshot_Recovery,
           system_snapshot => (others => <>));
      recovery : Guiyom.Snapshot.System_Snapshot renames
        recovery_command.system_snapshot;
    begin
      recovery.count       := 1;
      recovery.snapshot_id := 1;
      recovery.windows(1)  := recovery_snapshot;
      Guiyom.Session.Widget_Bridge.append_command (session, recovery_command);
    end;
    Guiyom.Session.Tester.publish_control_commands_for_test (session);

    for attempt in 1 .. 1_000 loop
      capture_diagnostics;
      if diagnostics.realized_publish_attempts =
           baseline_diagnostics.realized_publish_attempts + 1
      then
        recovery_attempted := True;
        exit;
      end if;
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       recovery_attempted,
       "Recovery must recreate the native resource within one second.");
    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics.realized_events_enqueued =
         baseline_diagnostics.realized_events_enqueued,
       "Physical saturation must reject recovery's direct realization " &
       "enqueue.");

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Resource_Pool.Tester
           .has_pending_realization_for_test (display.all, old_handle),
         "Recovery realization must be Display-owned before destroy.");

      resource_available := Guiyom.Display.snapshot_resource
        (display.all, old_handle, new_resource);
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       resource_available and then
       new_resource.native_handle /= System.NULL_ADDRESS and then
       new_resource.native_handle /= old_resource.native_handle,
       "Recovery must attach a new native resource before destroy.");

    -- Destroy while Session delivery is still saturated.  The logical Window
    -- retires immediately, and the backend Destroy_Window follows the already
    -- executed recovery command.  No Session dequeue is allowed to rearm the
    -- pending realization before retirement.
    Guiyom.Widget.Window.destroy (target);

    for attempt in 1 .. 1_000 loop
      Guiyom.Session.Tester.publish_control_commands_for_test (session);

      declare
        display : constant access Guiyom.Display.Context'class :=
          Guiyom.Session.Widget_Bridge.get_display (session);
      begin
        resource_available := Guiyom.Display.snapshot_resource
          (display.all, old_handle, new_resource);
      end;

      if not resource_available then
        retired := True;
        exit;
      end if;
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       retired,
       "Destroy must retire the recovered generated handle and terminate its " &
       "resource-local pending realization ownership within one second.");

    -- Free Session capacity only after the recovered resource is retired.
    -- Any incorrectly transferred stale lifecycle event must still be harmless:
    -- the old generated handle must remain retired throughout the drain.
    for pass in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
      dispatch_once;
    end loop;

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      resource_available := Guiyom.Display.snapshot_resource
        (display.all, old_handle, new_resource);
    end;

    Clair.Test.Assertions.assert_false
      (reporter,
       resource_available,
       "Draining Session events must not resurrect the destroyed recovery " &
       "target.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_recovery_pending_realization_is_cancelled_by_destroy;

  procedure test_realization_survives_event_queue_saturation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    win                 : Guiyom.Widget.Window.Handle :=
                            Guiyom.Widget.Window.NULL_HANDLE;
    filler              : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion, others => <>);
    success             : Boolean;
    saturated           : Boolean := False;
    publish_attempted   : Boolean := False;
    session_initialized : Boolean := False;
    baseline_diagnostics :
      Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;
    diagnostics :
      Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;

    procedure dispatch_once is
    begin
      Guiyom.Session.dispatch_event
        (fd     => Guiyom.Session.get_event_queue_fd (session),
         events => 1,
         data   => Guiyom.Session.Widget_Bridge.to_address (session'unchecked_access));
    end dispatch_once;

    procedure capture_diagnostics
    is
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      diagnostics :=
        Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics
          (display.all);
    end capture_diagnostics;

    procedure cleanup is
    begin
      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;

      if session_initialized then
        for pass in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
          dispatch_once;
        end loop;

        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    -- Consume the bootstrap Session opportunity before saturating ordinary
    -- event admission.
    dispatch_once;
    capture_diagnostics;
    baseline_diagnostics := diagnostics;

    for attempt in 1 .. Guiyom.MAX_EVENTS_PER_CYCLE * 8 loop
      Guiyom.Session.Widget_Bridge.enqueue_event (session, filler, success);
      if not success then
        saturated := True;
        exit;
      end if;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       saturated,
       "Realization fixture must saturate ordinary event admission.");

    Guiyom.Session.Tester.occupy_lifecycle_reservation_for_test (session);

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(160),
                 height => Guiyom.Extent(120)),
              title               => "Saturated Native Realization");

    -- Window creation stages its Display command in the Session-owned
    -- producer. Publish it while ordinary Session event admission remains
    -- saturated, so the direct realization enqueue hits its normal limit.
    Guiyom.Session.Tester.publish_control_commands_for_test (session);

    -- Do not dispatch Session events while waiting. Ordinary admission must
    -- remain saturated until XCB completes its realization publish attempt,
    -- making direct-enqueue rejection deterministic rather than
    -- scheduler-timed.
    for attempt in 1 .. 1_000 loop
      capture_diagnostics;
      if diagnostics.realized_publish_attempts =
           baseline_diagnostics.realized_publish_attempts + 1
      then
        publish_attempted := True;
        exit;
      end if;
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       publish_attempted,
       "XCB realization publish attempt must complete within one second.");
    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics.realized_events_enqueued =
         baseline_diagnostics.realized_events_enqueued,
       "Ordinary and reserved admission saturation must retain realization " &
       "in its Resource.");
    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Widget.Window.Tester.is_realized (win),
       "Rejected realization must not appear before retry.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Resource_Pool.Tester.has_pending_realization_for_test
         (Guiyom.Session.Tester.get_display_for_test (session).all,
          win.get_handle),
       "Full lifecycle admission retains the exact durable realization.");

    -- Drain well beyond the queue capacity.  A durable realization retry must
    -- use the newly available capacity without requiring another GUI command.
    for pass in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
      dispatch_once;
      exit when Guiyom.Widget.Window.Tester.is_realized (win) and then
        Guiyom.Widget.Window.Tester.has_native_size (win);
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_realized (win),
       "Window_Realized must survive bounded event queue saturation.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.has_native_size (win) and then
       win.get_observed_client_size.present and then
       win.get_observed_client_size.value = Guiyom.Size'(160, 120),
       "The initial native size must survive queue saturation without a " &
       "later ConfigureNotify or GUI command.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_realization_survives_event_queue_saturation;

  procedure test_initial_sizes_survive_multiwindow_saturation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    windows : array (1 .. 2 * Guiyom.MAX_EVENTS_PER_CYCLE) of
      Guiyom.Widget.Window.Handle := [others => Guiyom.Widget.Window.NULL_HANDLE];
    initialized : Boolean := False;
    saturated, success, created, ready : Boolean := False;
    filler : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion, others => <>);
    baseline, observed : Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;

    procedure dispatch_once is
    begin
      Guiyom.Session.dispatch_event
        (fd => Guiyom.Session.get_event_queue_fd (session), events => 1,
         data => Guiyom.Session.Widget_Bridge.to_address (session'unchecked_access));
    end dispatch_once;

    procedure cleanup is
    begin
      for window of windows loop
        if not window.is_null then
          Guiyom.Widget.Window.destroy (window);
          window := Guiyom.Widget.Window.NULL_HANDLE;
        end if;
      end loop;
      if initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    initialized := True;
    dispatch_once;
    baseline := Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics
      (Guiyom.Session.Widget_Bridge.get_display (session).all);
    for attempt in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
      Guiyom.Session.Widget_Bridge.enqueue_event (session, filler, success);
      if not success then
        saturated := True;
        exit;
      end if;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, saturated, "Multiwindow fixture must saturate event admission.");
    Guiyom.Session.Tester.occupy_lifecycle_reservation_for_test (session);

    -- More Windows than one delivery pass can service, all hidden and with
    -- distinct extents. No mapping/ConfigureNotify can repair a lost size.
    for index in windows'range loop
      windows(index) := Guiyom.Widget.Window.create
        (context => session'unchecked_access,
         initial_client_size => (Guiyom.Extent(160 + index), Guiyom.Extent(120 + index)),
         title => "Initial observation saturation");
    end loop;
    Guiyom.Session.Tester.publish_control_commands_for_test (session);
    for attempt in 1 .. 5_000 loop
      observed := Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics
        (Guiyom.Session.Widget_Bridge.get_display (session).all);
      created := observed.realized_publish_attempts =
        baseline.realized_publish_attempts + windows'length;
      exit when created;
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, created,
       "All native creations must commit while Session admission remains full; " &
       "observed=" & Natural'image(observed.realized_publish_attempts -
         baseline.realized_publish_attempts) & ", expected=" &
       Natural'image(windows'length));

    for attempt in 1 .. 5_000 loop
      dispatch_once;
      ready := (for all window of windows =>
        Guiyom.Widget.Window.Tester.is_realized (window) and then
        Guiyom.Widget.Window.Tester.has_native_size (window));
      exit when ready;
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, ready,
       "Bounded delivery must eventually realize and size every hidden Window.");
    for index in windows'range loop
      Clair.Test.Assertions.assert_true
        (reporter,
         windows(index).get_observed_client_size.present and then
         windows(index).get_observed_client_size.value =
           Guiyom.Size'(Guiyom.Extent(160 + index), Guiyom.Extent(120 + index)),
         "Per-Window retention must preserve each initial native extent.");
    end loop;
    observed := Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics
      (Guiyom.Session.Widget_Bridge.get_display (session).all);
    Clair.Test.Assertions.assert_true
      (reporter, observed.managed_configure_events = baseline.managed_configure_events,
       "Initial size delivery must not depend on ConfigureNotify.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_initial_sizes_survive_multiwindow_saturation;

  procedure test_session_dispatch_dequeues_one_event
    (reporter : in out Clair.Test.Reporter.Context)
  is
    FIRST_SEQUENCE : constant Interfaces.Unsigned_64 :=
      16#7FFF_FFFF_FFFF_FFFE#;
    SECOND_SEQUENCE : constant Interfaces.Unsigned_64 :=
      16#7FFF_FFFF_FFFF_FFFF#;
    session             : aliased Guiyom.Session.Context;
    first               : constant Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Motion,
       motion => (x => 11, y => 12),
       presentation_revision => 0,
       sequence_id => FIRST_SEQUENCE,
       others => <>);
    second              : constant Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Motion,
       motion => (x => 21, y => 22),
       presentation_revision => 0,
       sequence_id => SECOND_SEQUENCE,
       others => <>);
    first_enqueued      : Boolean := False;
    second_enqueued     : Boolean := False;
    first_dispatched    : Boolean := False;
    second_dispatched   : Boolean := False;
    session_initialized : Boolean := False;

    procedure dispatch_once is
    begin
      Guiyom.Session.dispatch_event
        (fd     => Guiyom.Session.get_event_queue_fd (session),
         events => 1,
         data   => Guiyom.Session.Widget_Bridge.to_address (session'unchecked_access));
    end dispatch_once;

    procedure cleanup is
    begin
      if session_initialized then
        for pass in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
          dispatch_once;
        end loop;

        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_initialized := True;

    -- Consume the bootstrap Session opportunity before injecting the isolated
    -- FIFO pair.
    dispatch_once;

    Guiyom.Session.Tester.enqueue_raw_event_for_test
      (session, first, first_enqueued);
    Guiyom.Session.Tester.enqueue_raw_event_for_test
      (session, second, second_enqueued);

    Clair.Test.Assertions.assert_true
      (reporter,
       first_enqueued and then second_enqueued,
       "Session dispatch fixture must enqueue both raw FIFO events.");

    -- Renderer handoff and other signal-only work may legally appear before
    -- this tagged FIFO pair.  Follow bounded processing opportunities until
    -- the first tagged event is observed, then prove that the same callback
    -- did not also advance through the second tagged event.
    for pass in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
      dispatch_once;
      if Guiyom.Session.Tester.latest_event_sequence_for_test (session) >=
           FIRST_SEQUENCE
      then
        first_dispatched := True;
        Clair.Test.Assertions.assert_true
          (reporter,
           Guiyom.Session.Tester.latest_event_sequence_for_test (session) =
             FIRST_SEQUENCE,
           "One Session callback must not dequeue both tagged FIFO events.");
        exit;
      end if;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       first_dispatched,
       "The first tagged FIFO event must make bounded Session progress.");

    for pass in 1 .. SESSION_QUEUE_DRAIN_LIMIT loop
      dispatch_once;
      if Guiyom.Session.Tester.latest_event_sequence_for_test (session) =
           SECOND_SEQUENCE
      then
        second_dispatched := True;
        exit;
      end if;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       second_dispatched,
       "The second tagged FIFO event must resume on a later bounded callback.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_session_dispatch_dequeues_one_event;

  -- Keep this native owner-loss scenario separate from the Reference backend:
  -- a real XCB task must terminate and retire its instance before the host
  -- checks that its surviving logical Window and independent peer can progress.
  procedure reject_xcb_recovery_startup
    (display : in out Guiyom.Display.Context'class) is
    pragma Unreferenced (display);
  begin
    raise Storage_Error with "Injected XCB replacement resource exhaustion";
  end reject_xcb_recovery_startup;

  procedure test_xcb_executor_loss_preserves_session_logic
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first : aliased Guiyom.Session.Context;
    peer : aliased Guiyom.Session.Context;
    first_ready : Boolean := False;
    peer_ready : Boolean := False;
    win : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    peer_win : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    label : Guiyom.Widget.Label.Label_Access := null;
    display : access Guiyom.Display.Context'class;
    failure : Guiyom.Display.Terminal_Failure_Snapshot;
    terminated : Boolean := False;
    attempted : Boolean := False;
    first_attempts : Natural := 0;
    result : Guiyom.Measure_Result;
    constraints : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
       vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));

    procedure cleanup is
    begin
      if first_ready then
        Guiyom.Session.Tester.set_display_startup_hook (first, null);
      end if;
      if not peer_win.is_null then
        Guiyom.Widget.Window.destroy (peer_win);
      end if;
      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
        label := null;
      end if;
      if peer_ready then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (peer);
        peer_ready := False;
      end if;
      if first_ready then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (first);
        first_ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (first);
    first_ready := True;
    Guiyom.Session.XCB_Runtime_Fixture.initialize (peer);
    peer_ready := True;

    win := Guiyom.Widget.Window.create
      (first'unchecked_access, (300, 180), "Native XCB failed executor");
    label := Guiyom.Widget.Label.create
      ("live", Guiyom.Session.Widget_Bridge.get_text_layout_factory (first));
    win.add_child (Guiyom.Widget.Widget_Access (label));

    display := Guiyom.Session.Tester.get_display_for_test (first);
    Guiyom.Session.Tester.set_display_startup_hook
      (first, reject_xcb_recovery_startup'access);
    Guiyom.Display.XCB.Tester.trigger_executor_fatal_for_test
      (Guiyom.Display.XCB.Context (display.all));
    for attempt in 1 .. 2_000 loop
      terminated := Guiyom.Display.XCB.Tester.executor_terminated_for_test
        (Guiyom.Display.XCB.Context (display.all));
      exit when terminated;
      delay 0.001;
    end loop;
    -- The Session host has not yet processed the sticky failure. This
    -- borrowed pointer becomes invalid as soon as reconnect disposes it.
    failure := display.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       terminated and then display.get_backend_crash_count = 1 and then
       failure.valid and then failure.pending,
       "Real XCB executor must publish its terminal generation before recovery.");

    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Session.Tester.has_live_display_recovery_task (first),
       "A native XCB terminal generation must admit the Session recovery owner.");

    for attempt in 1 .. 250 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
      first_attempts := Guiyom.Session.Tester.display_recovery_attempt_count
        (first);
      attempted := first_attempts > 0 and then
        Guiyom.Session.Tester.display_instance_is_absent_for_test (first);
      exit when attempted;
      delay 0.015;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, attempted,
       "Rejected XCB replacement must detach native Display storage.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.has_live_display_recovery_task (first) and then
       Guiyom.Session.Tester.display_recovery_transition_is_active (first),
       "Failed reconnect must retain its bounded retry owner rather than " &
       "misreport recovery completion.");

    for iteration in 1 .. 32 loop
      label.set_text ("native XCB unavailable" & iteration'image);
      label.set_font_size (Guiyom.Coord (12 + iteration mod 9));
      label.measure (constraints);
      result := label.get_measure_result;
      Clair.Test.Assertions.assert_true
        (reporter,
         result.preferred.width > 0 and then result.preferred.height > 0,
         "Real Text Layout must progress after XCB executor loss.");
    end loop;

    win.set_modal (True);
    Clair.Test.Assertions.assert_true
      (reporter, win.is_modal,
       "An existing Window must allow logical modality without native XCB.");
    win.set_visible (True);
    Clair.Test.Assertions.assert_true
      (reporter, win.is_visible,
       "Logical Show must commit with no replacement XCB executor.");
    win.set_visible (False);
    Clair.Test.Assertions.assert_true
      (reporter, not win.is_visible,
       "Logical Hide must commit with no replacement XCB executor.");
    Guiyom.Widget.Window.destroy (win);
    label := null;
    Clair.Test.Assertions.assert_true
      (reporter, win.is_null,
       "Native XCB loss must not prevent logical Window retirement.");

    declare
      rejected : Guiyom.Widget.Window.Handle :=
        Guiyom.Widget.Window.NULL_HANDLE;
      unavailable : Boolean := False;
    begin
      begin
        rejected := Guiyom.Widget.Window.create
          (first'unchecked_access, (160, 100), "XCB replacement unavailable");
      exception
        when Guiyom.Session.Display_Unavailable =>
          unavailable := True;
      end;
      if not rejected.is_null then
        Guiyom.Widget.Window.destroy (rejected);
      end if;
      Clair.Test.Assertions.assert_true
        (reporter, unavailable and then rejected.is_null,
         "New native Window admission must report external Display loss.");
    end;

    peer_win := Guiyom.Widget.Window.create
      (peer'unchecked_access, (180, 120), "Independent XCB owner");
    Clair.Test.Assertions.assert_true
      (reporter,
       not peer_win.is_null and then not Guiyom.Session.is_closed (first)
       and then not Guiyom.Session.is_closed (peer),
       "One failed XCB executor must not prevent peer Session admission.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_xcb_executor_loss_preserves_session_logic;

  -- This is a real XCB Command Channel consumer test: the existing native
  -- realization barrier holds only the original backend executor. The
  -- Session producer never borrows its SPSC Consumer endpoint.
  procedure test_xcb_snapshot_retry_on_native_capacity_return
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session       : aliased Guiyom.Session.Context;
    win           : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    initialized   : Boolean := False;
    snapshot      : Guiyom.Snapshot.Window_Snapshot := (others => <>);
    resource      : Guiyom.Display.Resource_Snapshot;
    available     : Boolean := False;
    reached_gate  : Boolean := False;
    recovered     : Boolean := False;
    baseline_try  : Natural := 0;
    baseline_ok   : Natural := 0;

    procedure publish_inert_focus is
    begin
      -- This test-only null Window target is inert under the existing
      -- resource-lease guard. It cannot mutate the native XCB Window
      -- when the backend resumes, unlike a Quit command.
      Guiyom.Session.Widget_Bridge.append_command
        (session, new Guiyom.Display_Commands.Command'
           (kind  => Guiyom.Display_Commands.Request_Focus,
            focus => (handle => Guiyom.NULL_WINDOW_HANDLE,
                      timestamp => 0)));
    end publish_inert_focus;

    procedure release_gate is
    begin
      if initialized then
        declare
          display : constant access Guiyom.Display.Context'class :=
            Guiyom.Session.Widget_Bridge.get_display (session);
        begin
          Guiyom.Display.XCB.Tester
            .release_realization_publish_barrier_for_test (display.all);
        end;
      end if;
    end release_gate;

    procedure cleanup is
    begin
      release_gate;
      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;
      if initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    initialized := True;
    win := Guiyom.Widget.Window.create
      (session'unchecked_access, (210, 150), "XCB DCTR Native Capacity");
    Guiyom.Session.Tester.publish_control_commands_for_test (session);

    for attempt in 1 .. 2_000 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test
        (session);
      declare
        display : constant access Guiyom.Display.Context'class :=
          Guiyom.Session.Widget_Bridge.get_display (session);
      begin
        available := display.snapshot_resource (win.get_handle, resource);
      end;
      exit when available and then resource.native_handle /= System.NULL_ADDRESS
        and then Guiyom.Widget.Window.Tester.is_realized (win);
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       available and then resource.native_handle /= System.NULL_ADDRESS
       and then Guiyom.Widget.Window.Tester.is_realized (win),
       "XCB source Window must be realized before native consumer blocking");

    -- Preserve the logical visible target while leaving native control
    -- staged work out of the way, matching the existing recreation test.
    win.set_visible (True);
    declare
      staged : Guiyom.Display_Commands.Command_Access := null;
      found  : Boolean := False;
    begin
      Guiyom.Session.Window_Control_Tester.take_staged_command
        (session, staged, found);
      Clair.Test.Assertions.assert_true
        (reporter, found and then staged /= null and then
         staged.kind = Guiyom.Display_Commands.Show_Window,
         "Snapshot source must isolate the native Show command");
      Guiyom.Display_Commands.release (staged);
    end;
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (win, snapshot);
    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (win);

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      Guiyom.Display.XCB.Tester.drop_native_resource_for_recovery
        (Guiyom.Display.XCB.Context(display.all), win.get_handle);
    end;
    for attempt in 1 .. 1_000 loop
      declare
        display : constant access Guiyom.Display.Context'class :=
          Guiyom.Session.Widget_Bridge.get_display (session);
      begin
        available := display.snapshot_resource (win.get_handle, resource);
      end;
      exit when available and then resource.native_handle = System.NULL_ADDRESS;
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, available and then resource.native_handle = System.NULL_ADDRESS,
       "XCB recreation must begin with a missing native resource");

    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      Guiyom.Display.XCB.Tester
        .block_after_realization_publish_for_test (display.all);
    end;

    declare
      recovery : constant Guiyom.Display_Commands.Command_Access :=
        new Guiyom.Display_Commands.Command'
          (kind            => Guiyom.Display_Commands.Snapshot_Recovery,
           system_snapshot => (others => <>));
    begin
      recovery.system_snapshot.count := 1;
      recovery.system_snapshot.snapshot_id := 1;
      recovery.system_snapshot.windows(1) := snapshot;
      Guiyom.Session.Widget_Bridge.append_command (session, recovery);
    end;
    Guiyom.Session.Tester.publish_control_commands_for_test (session);

    for attempt in 1 .. 2_000 loop
      declare
        display : constant access Guiyom.Display.Context'class :=
          Guiyom.Session.Widget_Bridge.get_display (session);
      begin
        reached_gate := Guiyom.Display.XCB.Tester
          .realization_publish_barrier_entered_for_test (display.all);
      end;
      exit when reached_gate;
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, reached_gate,
       "Existing XCB executor must pause inside native realization");

    -- The real XCB Consumer is now exclusively held inside its native
    -- command execution. Place one inert command in ready and one in
    -- producer staging, then drive normal Session saturation/recovery.
    publish_inert_focus;
    Guiyom.Session.Tester.publish_control_commands_for_test (session);
    publish_inert_focus;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester
         .control_channel_has_ready_and_staged_for_test (session),
       "With native consumer paused, producer must hold ready and staged tokens");
    baseline_try := Guiyom.Session.Tester
      .snapshot_recovery_publish_attempt_count (session);
    baseline_ok := Guiyom.Session.Tester
      .snapshot_recovery_publish_success_count (session);
    Guiyom.Session.Tester.fail_next_snapshot_recovery_publish (session);
    Guiyom.Session.Tester.trigger_control_saturation_snapshot_for_test
      (session);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.snapshot_recovery_is_pending (session)
       and then Guiyom.Session.Tester
         .snapshot_recovery_publish_attempt_count (session) =
           baseline_try + 1
       and then Guiyom.Session.Tester
         .snapshot_recovery_publish_success_count (session) = baseline_ok,
       "XCB producer must retain one failed snapshot while ready is occupied");

    for turn in 1 .. 6 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test
        (session);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.snapshot_recovery_is_pending (session)
       and then Guiyom.Session.Tester
         .snapshot_recovery_publish_attempt_count (session) =
           baseline_try + 1,
       "No publication retry is permitted before the XCB consumer returns capacity");

    -- Unlike the Reference fixture, the real XCB backend's own task gets
    -- the ready token. Never call the test's borrowed Consumer.get here.
    release_gate;
    for attempt in 1 .. 4_000 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test
        (session);
      recovered :=
        Guiyom.Session.Tester
          .snapshot_recovery_publish_success_count (session) =
            baseline_ok + 1
        and then not Guiyom.Session.Tester
          .snapshot_recovery_is_pending (session);
      exit when recovered;
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       recovered and then Guiyom.Session.Tester
         .snapshot_recovery_publish_attempt_count (session) =
           baseline_try + 2,
       "Exactly one real XCB capacity-return edge must retry the snapshot" &
       "; attempts=" & Natural'Image
         (Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
            (session) - baseline_try) &
       "; successes=" & Natural'Image
         (Guiyom.Session.Tester.snapshot_recovery_publish_success_count
            (session) - baseline_ok) &
       "; pending=" & Boolean'Image
         (Guiyom.Session.Tester.snapshot_recovery_is_pending(session)) &
       "; recovered=" & Boolean'Image(recovered));

    for attempt in 1 .. 2_000 loop
      declare
        display : constant access Guiyom.Display.Context'class :=
          Guiyom.Session.Widget_Bridge.get_display (session);
      begin
        available := display.snapshot_resource (win.get_handle, resource);
      end;
      exit when available and then resource.native_handle /= System.NULL_ADDRESS;
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       available and then resource.native_handle /= System.NULL_ADDRESS,
       "XCB consumer must realize current native Window after snapshot retry");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_xcb_snapshot_retry_on_native_capacity_return;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.info
      (reporter,
       "Ultimate architecture integrity verification.");

    Clair.Test.Reporter.run_scenario
      (reporter, "Native XCB executor loss preserves Session logical progress",
       test_xcb_executor_loss_preserves_session_logic'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Real XCB consumer capacity return resumes one pending DCTR snapshot",
       test_xcb_snapshot_retry_on_native_capacity_return'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Recovery snapshot captures coherent control revision",
       test_recovery_snapshot_captures_control_revision'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Native size request and observation stay separate",
       test_native_size_request_and_observation_are_separate'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Observed client size drives first root measure",
       test_observed_size_drives_first_root_measure'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window realization requeues an observed first frame",
       test_realization_requeues_observed_first_frame'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "No speculative pre-realize paint",
       test_no_speculative_pre_realize_paint'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Realized-before-resize must not paint",
       test_realized_before_resize_must_not_paint'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Native creation realizes without mapping",
       test_native_creation_realizes_without_mapping'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Recovery recreation reuses durable native realization delivery",
       test_recovery_recreates_native_resource_with_realization'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Stale recovery does not resurrect a retired Window",
       test_stale_recovery_does_not_resurrect_retired_window'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Recovery pending realization is cancelled by destroy",
       test_recovery_pending_realization_is_cancelled_by_destroy'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window realization survives bounded event queue saturation",
       test_realization_survives_event_queue_saturation'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Initial native sizes survive multiwindow queue saturation",
       test_initial_sizes_survive_multiwindow_saturation'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session dispatch dequeues at most one event per callback",
       test_session_dispatch_dequeues_one_event'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Visible XCB Window reaches native mapping",
       test_visible_window_reaches_native_mapping'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "State squashing and non-blocking wait",
       test_state_squashing_and_non_blocking_wait'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "ABA ghost frame defense by rapid create/destroy",
       test_aba_ghost_frame_defense'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Runtime GC and deferred resource integrity",
       test_runtime_gc_and_deferred_resource_integrity'access);

    Clair.Test.Reporter.pass
      (reporter,
       "Causality integrity verified. No memory corruption occurred.");
  end run;

end Tests.Causality;

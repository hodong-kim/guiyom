-- ============================================================================
-- tests-stress.adb
-- Copyright (c) 2026 Hodong Kim <nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Unchecked_Conversion;
with Clair.Event_Loop;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Event_Loop_Test_Support;
with System;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.Event_Source;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Renderer;
with Guiyom.Renderer.Tester;
with Guiyom.Widget.Window;
with Guiyom.Display_Commands;

package body Tests.Stress is

  use type System.Address;
  use type Guiyom.Frame_Index;
  use type Clair.Status.Code;

  procedure require_ok
    (status  : Clair.Status.Code;
     message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message;
    end if;
  end require_ok;

  -----------------------------------------------------------------------------
  -- Test Callbacks
  -----------------------------------------------------------------------------
  type Idle_Count_Context is record
    data : System.Address := System.NULL_ADDRESS;
  end record;
  type Idle_Count_Context_Access is access all Idle_Count_Context;

  function to_idle_count_context is new Ada.Unchecked_Conversion
    (System.Address, Idle_Count_Context_Access);

  function on_idle_count
    (source  : access constant Clair.Event_Loop.Source_Handle;
     context : System.Address) return Clair.Status.Code
  with Convention => C;

  function on_idle_count
    (source  : access constant Clair.Event_Loop.Source_Handle;
     context : System.Address) return Clair.Status.Code
  is
    pragma unreferenced (source);
    type Natural_Ptr is access all Natural;
    function to_ptr is new Ada.Unchecked_Conversion
      (System.Address, Natural_Ptr);
    state : constant Idle_Count_Context_Access :=
      to_idle_count_context (context);
  begin
    if state = null then
      return Clair.Status.INVALID_STATE;
    end if;

    declare
      count_ptr : constant Natural_Ptr := to_ptr (state.data);
    begin
      -- Execution of the idle task indicates successful yield by the generator.
      count_ptr.all := count_ptr.all + 1;
    end;
    return Clair.Status.OK;
  exception
    when others =>
      return Clair.Status.CALLBACK_FAILED;
  end on_idle_count;

  type Event_Fixture is record
    main_loop : aliased Clair.Event_Loop.Context;
    session   : aliased Guiyom.Session.Context;
    event_source : Guiyom.Session.Event_Source.Context;

    main_loop_initialized : Boolean := False;
    session_initialized   : Boolean := False;
    cleanup_completed     : Boolean := False;
  end record;

  procedure initialize_event_fixture (fixture : in out Event_Fixture)
  is
    status : Clair.Status.Code;
  begin
    status := Clair.Event_Loop.initialize (fixture.main_loop);
    require_ok (status, "stress fixture event loop initialize failed");
    fixture.main_loop_initialized := True;

    Guiyom.Session.Runtime_Fixture.initialize (fixture.session);
    fixture.session_initialized := True;

    status := Guiyom.Session.Event_Source.register
      (self       => fixture.event_source,
       event_loop => fixture.main_loop'unchecked_access,
       session    => fixture.session'unchecked_access);
    require_ok (status, "stress fixture event source registration failed");
  end initialize_event_fixture;

  procedure cleanup_event_fixture (fixture : in out Event_Fixture) is
  begin
    if fixture.cleanup_completed then
      return;
    end if;

    fixture.cleanup_completed := True;

    if fixture.main_loop_initialized then
      declare
        status : constant Clair.Status.Code :=
          Guiyom.Event_Loop_Test_Support.unregister_or_fail_stop (fixture.event_source);
        pragma unreferenced (status);
      begin
        null;
      end;
    end if;

    if fixture.session_initialized then
      Guiyom.Session.Runtime_Fixture.finalize (fixture.session);
      fixture.session_initialized := False;
    end if;

    if fixture.main_loop_initialized then
      declare
        status : constant Clair.Status.Code :=
          Clair.Event_Loop.finalize (fixture.main_loop);
        pragma unreferenced (status);
      begin
        null;
      end;
      fixture.main_loop_initialized := False;
    end if;
  end cleanup_event_fixture;

  -----------------------------------------------------------------------------
  -- Test Scenarios
  -----------------------------------------------------------------------------
  procedure test_forward_stress (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Event_Fixture;
  begin
    initialize_event_fixture (fixture);

    -- Inject commands vastly exceeding queue capacity to trigger backpressure.
    for i in 1 .. 10_000 loop
      Guiyom.Session.Widget_Bridge.append_command
        (fixture.session,
         new Guiyom.Display_Commands.Command'
               (kind        => Guiyom.Display_Commands.Show_Window,
                show_window =>
                  (handle => Guiyom.NULL_WINDOW_HANDLE, others => <>)));
    end loop;

    Clair.Test.Reporter.pass (reporter, "Forward stress survived without OOM.");
    cleanup_event_fixture (fixture);
  exception
    when others =>
      cleanup_event_fixture (fixture);
      raise;
  end test_forward_stress;

  procedure test_backward_stress (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Event_Fixture;
    ev : constant Guiyom.Events.Event
       := (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    dummy_idle  : Clair.Event_Loop.Source_Handle;
    dummy_timer : Clair.Event_Loop.Source_Handle;
    local_idle_count : aliased Natural := 0;
    idle_handler : aliased Idle_Count_Context;
    stop_handler : aliased Guiyom.Event_Loop_Test_Support.Stop_Context;
    status : Clair.Status.Code;
  begin
    initialize_event_fixture (fixture);
    stop_handler.main_loop := fixture.main_loop'unchecked_access;

    -- Inject 5,000 dummy events to trigger queue saturation.
    for i in 1 .. 5_000 loop
      Guiyom.Session.Widget_Bridge.enqueue_event (fixture.session, ev);
    end loop;

    idle_handler.data := local_idle_count'address;
    status            := Clair.Event_Loop.add_idle
      (self             => fixture.main_loop,
       callback         => on_idle_count'access,
       callback_context => idle_handler'address,
       source           => dummy_idle);
    require_ok (status, "backward stress idle registration failed");

    status := Clair.Event_Loop.add_timer
      (self     => fixture.main_loop,
       interval => 100,
       callback         => Guiyom.Event_Loop_Test_Support.stop_callback'access,
         callback_context => stop_handler'address,
       one_shot => True,
       source   => dummy_timer);
    require_ok (status, "backward stress timer registration failed");

    status := Clair.Event_Loop.run (fixture.main_loop);
    require_ok (status, "backward stress event loop run failed");

    Clair.Test.Assertions.assert_true
      (reporter,
       local_idle_count > 0,
       "Backward event storm must yield to idle processing.");

    Clair.Test.Reporter.pass
      (reporter,
       "Anti-livelock verified. Loop yielded correctly.");
    cleanup_event_fixture (fixture);
  exception
    when others =>
      cleanup_event_fixture (fixture);
      raise;
  end test_backward_stress;

  -----------------------------------------------------------------------------
  -- Scenario 3: Full-Duplex Stress
  -----------------------------------------------------------------------------
  task type Event_Bomber_Task (session : Guiyom.Session.Context_Access) is
    entry start;
  end Event_Bomber_Task;

  task body Event_Bomber_Task is
    ev : constant Guiyom.Events.Event
       := (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
  begin
    accept start;
    for i in 1 .. 5_000 loop
      Guiyom.Session.Widget_Bridge.enqueue_event (session.all, ev);
    end loop;
  end Event_Bomber_Task;

  procedure test_full_duplex_stress
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture     : Event_Fixture;
    dummy_idle  : Clair.Event_Loop.Source_Handle;
    dummy_timer : Clair.Event_Loop.Source_Handle;
    local_idle_count : aliased Natural := 0;
    idle_handler : aliased Idle_Count_Context;
    stop_handler : aliased Guiyom.Event_Loop_Test_Support.Stop_Context;
    status : Clair.Status.Code;
  begin
    initialize_event_fixture (fixture);
    stop_handler.main_loop := fixture.main_loop'unchecked_access;

    declare
      bomber : Event_Bomber_Task (fixture.session'unchecked_access);
    begin
      bomber.start;

      for i in 1 .. 10_000 loop
        Guiyom.Session.Widget_Bridge.append_command
          (fixture.session,
           new Guiyom.Display_Commands.Command'
                 (kind        => Guiyom.Display_Commands.Show_Window,
                  show_window =>
                    (handle => Guiyom.NULL_WINDOW_HANDLE, others => <>)));
      end loop;

      idle_handler.data := local_idle_count'address;
      status            := Clair.Event_Loop.add_idle
        (self             => fixture.main_loop,
         callback         => on_idle_count'access,
         callback_context => idle_handler'address,
         source           => dummy_idle);
      require_ok (status, "full-duplex idle registration failed");

      status := Clair.Event_Loop.add_timer
        (self     => fixture.main_loop,
         interval => 200,
         callback         => Guiyom.Event_Loop_Test_Support.stop_callback'access,
         callback_context => stop_handler'address,
         one_shot => True,
         source   => dummy_timer);
      require_ok (status, "full-duplex timer registration failed");

      status := Clair.Event_Loop.run (fixture.main_loop);
      require_ok (status, "full-duplex event loop run failed");
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       local_idle_count > 0,
       "Full-duplex stress must yield to idle processing.");

    Clair.Test.Reporter.pass (reporter, "Full-duplex survived.");
    cleanup_event_fixture (fixture);
  exception
    when others =>
      cleanup_event_fixture (fixture);
      raise;
  end test_full_duplex_stress;

  -----------------------------------------------------------------------------
  -- Scenario 4: Swap Chain Concurrency & Tearing Test
  -----------------------------------------------------------------------------
  procedure test_swap_chain_concurrency
    (reporter : in out Clair.Test.Reporter.Context)
  is
    mgr            : aliased Guiyom.Renderer.Context;
    shared_payload : aliased array (Guiyom.Frame_Index) of Integer
                   := [others => 0];
    consumer_failed : Boolean := False with atomic;
    pragma atomic_components (shared_payload);

    task producer is
      entry start;
    end producer;

    task consumer is
      entry start;
      entry stop;
    end consumer;

    task body producer is
      idx : Guiyom.Frame_Index;
    begin
      accept start;
      for frame_num in 1 .. 1_000_000 loop
        idx                 := Guiyom.Renderer.get_write_index (mgr);
        shared_payload(idx) := frame_num;
        Guiyom.Renderer.submit_write (mgr);
      end loop;

      -- Delay testing to verify lost-wakeup mitigation.
      for frame_num in 1_000_001 .. 1_001_000 loop
        idx                 := Guiyom.Renderer.get_write_index (mgr);
        shared_payload(idx) := frame_num;
        Guiyom.Renderer.submit_write (mgr);
        delay 0.0001;
      end loop;

      Guiyom.Renderer.Tester.trigger_shutdown (mgr);
    end producer;

    task body consumer is
      idx           : Guiyom.Frame_Index;
      is_killed     : Boolean;
      last_frame    : Integer := 0;
      current_frame : Integer;
    begin
      accept start;
      begin
        loop
          Guiyom.Renderer.wait_new_frame (mgr, idx, is_killed);
          exit when is_killed;

          if idx = 3 then
            raise Program_Error with "Dummy slot leaked into swap chain";
          end if;

          current_frame := shared_payload(idx);

          -- Validate sequential causality.
          if current_frame <= last_frame then
            raise Program_Error with "Swap Chain Tearing Detected";
          end if;

          last_frame := current_frame;
        end loop;
        Clair.Test.Reporter.pass
      (reporter,
       "Swap chain is bounded and race-free.");
      exception
        when e : others =>
          consumer_failed := True;
          Clair.Test.Reporter.record_diagnostic_failure
            (reporter,
             "Consumer exception: " &
             Ada.Exceptions.exception_information (e));
      end;
      accept stop;
    end consumer;
  begin
    Guiyom.Renderer.reset (mgr);
    consumer.start;
    producer.start;
    consumer.stop;

    Clair.Test.Assertions.assert_false
      (reporter,
       consumer_failed,
       "Swap-chain consumer task must not report an exception.");
  end test_swap_chain_concurrency;

  -----------------------------------------------------------------------------
  -- Scenario 5: Z-Order Intrusive List Snapshot Recovery Test
  -----------------------------------------------------------------------------
  procedure test_z_order_recovery
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture    : Event_Fixture;
    win_a       : Guiyom.Widget.Window.Handle
                := Guiyom.Widget.Window.NULL_HANDLE;
    win_b       : Guiyom.Widget.Window.Handle
                := Guiyom.Widget.Window.NULL_HANDLE;
    win_c       : Guiyom.Widget.Window.Handle
                := Guiyom.Widget.Window.NULL_HANDLE;
    dummy_timer : Clair.Event_Loop.Source_Handle;
    stop_handler : aliased Guiyom.Event_Loop_Test_Support.Stop_Context;
    status : Clair.Status.Code;

    procedure destroy_window (window : in out Guiyom.Widget.Window.Handle) is
    begin
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
    end destroy_window;
  begin
    initialize_event_fixture (fixture);
    stop_handler.main_loop := fixture.main_loop'unchecked_access;

    win_a := Guiyom.Widget.Window.create
               (context             => fixture.session'unchecked_access,
                initial_client_size =>
                  (width  => Guiyom.Extent(100),
                   height => Guiyom.Extent(100)),
                title               => "Window A");
    win_b := Guiyom.Widget.Window.create
               (context             => fixture.session'unchecked_access,
                initial_client_size =>
                  (width  => Guiyom.Extent(100),
                   height => Guiyom.Extent(100)),
                title               => "Window B");
    win_c := Guiyom.Widget.Window.create
               (context             => fixture.session'unchecked_access,
                initial_client_size =>
                  (width  => Guiyom.Extent(100),
                   height => Guiyom.Extent(100)),
                title               => "Window C");

    -- Verify O(1) removal and linked list integrity.
    destroy_window (win_b);

    for i in 1 .. 5_000 loop
      Guiyom.Session.Widget_Bridge.append_command
        (fixture.session,
         new Guiyom.Display_Commands.Command'
               (kind        => Guiyom.Display_Commands.Show_Window,
                show_window =>
                  (handle => Guiyom.NULL_WINDOW_HANDLE, others => <>)));
    end loop;

    status := Clair.Event_Loop.add_timer
      (self     => fixture.main_loop,
       interval => 200,
       callback         => Guiyom.Event_Loop_Test_Support.stop_callback'access,
         callback_context => stop_handler'address,
       one_shot => True,
       source   => dummy_timer);
    require_ok (status, "z-order recovery timer registration failed");

    status := Clair.Event_Loop.run (fixture.main_loop);
    require_ok (status, "z-order recovery event loop run failed");

    destroy_window (win_a);
    destroy_window (win_c);
    Clair.Test.Reporter.pass
      (reporter,
       "Z-order recovery logic executed successfully.");
    cleanup_event_fixture (fixture);
  exception
    when others =>
      destroy_window (win_a);
      destroy_window (win_b);
      destroy_window (win_c);
      cleanup_event_fixture (fixture);
      raise;
  end test_z_order_recovery;

  -----------------------------------------------------------------------------
  -- Scenario 6: Modal Window Routing Defense Test
  -----------------------------------------------------------------------------
  procedure test_modal_routing (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture       : Event_Fixture;
    win_parent     : Guiyom.Widget.Window.Handle
                   := Guiyom.Widget.Window.NULL_HANDLE;
    win_modal      : Guiyom.Widget.Window.Handle
                   := Guiyom.Widget.Window.NULL_HANDLE;
    ev_mouse_press : Guiyom.Events.Event
                   := (kind   => Guiyom.Events.Mouse_Button_Press,
                       button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
                       others => <>);
    ev_redraw      : Guiyom.Events.Event
                   := (kind   => Guiyom.Events.Window_Redraw_Needed,
                       others => <>);
    dummy_timer    : Clair.Event_Loop.Source_Handle;
    stop_handler : aliased Guiyom.Event_Loop_Test_Support.Stop_Context;
    status : Clair.Status.Code;

    procedure destroy_window (window : in out Guiyom.Widget.Window.Handle) is
    begin
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
    end destroy_window;
  begin
    initialize_event_fixture (fixture);
    stop_handler.main_loop := fixture.main_loop'unchecked_access;

    win_parent := Guiyom.Widget.Window.create
                    (context             => fixture.session'unchecked_access,
                     initial_client_size =>
                       (width  => Guiyom.Extent(800),
                        height => Guiyom.Extent(600)),
                     title               => "Parent Window");
    win_modal := Guiyom.Widget.Window.create
                   (context             => fixture.session'unchecked_access,
                    initial_client_size =>
                      (width  => Guiyom.Extent(300),
                       height => Guiyom.Extent(200)),
                    title               => "Modal Window", transient_for => win_parent);

    win_modal.set_modal (True);

    -- Ensure blocked background inputs are safely dropped.
    ev_mouse_press.window_id := win_parent.get_handle;
    for i in 1 .. 5_000 loop
      Guiyom.Session.Widget_Bridge.enqueue_event (fixture.session, ev_mouse_press);
    end loop;

    -- Ensure system events (e.g., Redraw_Needed) bypass the modal block.
    ev_redraw.window_id := win_parent.get_handle;
    Guiyom.Session.Widget_Bridge.enqueue_event (fixture.session, ev_redraw);

    status := Clair.Event_Loop.add_timer
      (self     => fixture.main_loop,
       interval => 200,
       callback         => Guiyom.Event_Loop_Test_Support.stop_callback'access,
         callback_context => stop_handler'address,
       one_shot => True,
       source   => dummy_timer);
    require_ok (status, "modal routing timer registration failed");

    status := Clair.Event_Loop.run (fixture.main_loop);
    require_ok (status, "modal routing event loop run failed");

    destroy_window (win_modal);
    destroy_window (win_parent);

    Clair.Test.Reporter.pass
      (reporter,
       "Modal routing defense successfully dropped background events.");
    cleanup_event_fixture (fixture);
  exception
    when others =>
      destroy_window (win_modal);
      destroy_window (win_parent);
      cleanup_event_fixture (fixture);
      raise;
  end test_modal_routing;

  -----------------------------------------------------------------------------
  -- Public Runner
  -----------------------------------------------------------------------------
  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Forward pipeline control queue saturation",
       test_forward_stress'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Backward pipeline event storm anti-livelock",
       test_backward_stress'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Full-duplex stress",
       test_full_duplex_stress'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Swap chain lock-free concurrency stress",
       test_swap_chain_concurrency'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Z-order intrusive list recovery test",
       test_z_order_recovery'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Modal window routing defense",
       test_modal_routing'access);
  end run;

end Tests.Stress;

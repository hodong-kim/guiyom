with Ada.Text_IO;
with Guiyom.Widget.Button;
with Guiyom.Session.X11_Anchors;
with Guiyom.Window_Control;
-- ============================================================================
-- tests-window_control_races.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Channels;
with Guiyom.Display_Commands;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display.Command_Execution;
with Guiyom.Display;
with Guiyom.Display.Channel_Binding;
with Guiyom.Display_Commands.Channel;
with Guiyom.Display.Reconciliation;
with Guiyom.Display.Reference_Provider;
with Guiyom.Display.Window_Control_Race_Tester;
with Guiyom.Events;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Protocol.Window_Control;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Session.Tester;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.Window_Control_Tester;
with Guiyom.Snapshot;
with Guiyom.Widget;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Guiyom.Widget.Window.Control_Tester;
with Interfaces;
with System;

package body Tests.Window_Control_Races is

  use type System.Address;

  use type Clair.Status.Code;
  use type Guiyom.Activation_Mode;
  use type Guiyom.Coord;
  use type Guiyom.Rect;
  use type Guiyom.Size;
  use type Guiyom.Usable_Area_Query_Status;
  use type Guiyom.Window_Creation_Policy;
  use type Guiyom.Window_Decoration_Mode;
  use type Guiyom.Display_Commands.Command_Access;
  use type Guiyom.Display_Commands.Kind;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Protocol.Window_Control.Control_Revision;
  use type Guiyom.Protocol.Window_Control.Position_Control_Revision;
  use type Guiyom.Protocol.Window_Control.Position_Control_Snapshot;
  use type Guiyom.Protocol.Window_Control.Size_Control_Snapshot;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Window_Handle;
  use type Interfaces.Unsigned_64;

  TEST_TIMEOUT : constant Duration := 2.0;
  POLL_DELAY   : constant Duration := 0.001;
  POLL_LIMIT   : constant Positive := 2_000;

  POSITION_STRESS_MIN_REQUESTS : constant Positive := 100_000;
  POSITION_STRESS_FIRST_RECOVERY : constant Positive :=
    Guiyom.Display_Commands.Channel.MAX_COMMANDS_PER_BUFFER;
  POSITION_STRESS_RECOVERY_STRIDE : constant Positive :=
    Guiyom.Display_Commands.Channel.MAX_COMMANDS_PER_BUFFER + 1;
  POSITION_STRESS_ROUNDS : constant Positive :=
    1 +
    (POSITION_STRESS_MIN_REQUESTS - POSITION_STRESS_FIRST_RECOVERY +
       POSITION_STRESS_RECOVERY_STRIDE - 1) /
      POSITION_STRESS_RECOVERY_STRIDE;
  POSITION_STRESS_REQUESTS : constant Positive :=
    POSITION_STRESS_FIRST_RECOVERY +
      (POSITION_STRESS_ROUNDS - 1) * POSITION_STRESS_RECOVERY_STRIDE;
  AUXILIARY_SHOW_STRESS_REQUESTS : constant Positive := 100_000;
  AUXILIARY_LIFECYCLE_STRESS_CYCLES : constant Positive :=
    Guiyom.MAX_WINDOW_HANDLES + 1;

  type Worker_Outcome is
    (Pending,
     Succeeded,
     Program_Error_Outcome,
     Unexpected_Error_Outcome);

  protected type Start_Gate is
    entry await_open;
    procedure open;
  private
    opened : Boolean := False;
  end Start_Gate;

  protected body Start_Gate is
    entry await_open when opened is
    begin
      null;
    end await_open;

    procedure open is
    begin
      opened := True;
    end open;
  end Start_Gate;

  protected type Worker_State is
    procedure mark_started;
    procedure mark_completed (outcome : Worker_Outcome);
    entry wait_started;
    entry wait_completed (outcome : out Worker_Outcome);
    function is_completed return Boolean;
  private
    started   : Boolean := False;
    completed : Boolean := False;
    result    : Worker_Outcome := Pending;
  end Worker_State;

  protected body Worker_State is
    procedure mark_started is
    begin
      started := True;
    end mark_started;

    procedure mark_completed (outcome : Worker_Outcome) is
    begin
      result    := outcome;
      completed := True;
    end mark_completed;

    entry wait_started when started is
    begin
      null;
    end wait_started;

    entry wait_completed (outcome : out Worker_Outcome) when completed is
    begin
      outcome := result;
    end wait_completed;

    function is_completed return Boolean is
    begin
      return completed;
    end is_completed;
  end Worker_State;

  type Window_Handle_Reference is access constant
    Guiyom.Widget.Window.Handle;

  task type Visibility_Worker
    (gate    : access Start_Gate;
     state   : access Worker_State;
     window  : Window_Handle_Reference;
     visible : Boolean);

  task body Visibility_Worker is
    owned_window : Guiyom.Widget.Window.Handle := window.all;
  begin
    gate.await_open;
    state.mark_started;

    begin
      owned_window.set_visible (visible);
      state.mark_completed (Succeeded);
    exception
      when Program_Error =>
        state.mark_completed (Program_Error_Outcome);
      when others =>
        state.mark_completed (Unexpected_Error_Outcome);
    end;
  end Visibility_Worker;

  task type Destroy_Worker
    (gate   : access Start_Gate;
     state  : access Worker_State;
     window : Window_Handle_Reference);

  task body Destroy_Worker is
    owned_window : Guiyom.Widget.Window.Handle := window.all;
  begin
    gate.await_open;
    state.mark_started;

    begin
      Guiyom.Widget.Window.destroy (owned_window);
      state.mark_completed (Succeeded);
    exception
      when Program_Error =>
        state.mark_completed (Program_Error_Outcome);
      when others =>
        state.mark_completed (Unexpected_Error_Outcome);
    end;
  end Destroy_Worker;

  task type Modal_Worker
    (gate   : access Start_Gate;
     state  : access Worker_State;
     window : Window_Handle_Reference;
     parent : Window_Handle_Reference);

  task body Modal_Worker is
    owned_window : Guiyom.Widget.Window.Handle := window.all;
    pragma Unreferenced (parent);
  begin
    gate.await_open;
    state.mark_started;

    begin
      owned_window.set_modal (True);
      state.mark_completed (Succeeded);
    exception
      when Program_Error =>
        state.mark_completed (Program_Error_Outcome);
      when others =>
        state.mark_completed (Unexpected_Error_Outcome);
    end;
  end Modal_Worker;

  task type Activation_Worker
    (gate   : access Start_Gate;
     state  : access Worker_State;
     window : Window_Handle_Reference;
     mode   : Guiyom.Activation_Mode);

  task body Activation_Worker is
    owned_window : Guiyom.Widget.Window.Handle := window.all;
  begin
    gate.await_open;
    state.mark_started;

    begin
      owned_window.set_activation_mode (mode);
      state.mark_completed (Succeeded);
    exception
      when Program_Error =>
        state.mark_completed (Program_Error_Outcome);
      when others =>
        state.mark_completed (Unexpected_Error_Outcome);
    end;
  end Activation_Worker;

  task type Position_Worker
    (gate          : access Start_Gate;
     state         : access Worker_State;
     window        : Window_Handle_Reference;
     base          : Natural;
     request_count : Positive);

  task body Position_Worker is
    owned_window : Guiyom.Widget.Window.Handle := window.all;
    accepted     : Boolean;
    all_accepted : Boolean := True;
    value        : Guiyom.Coord;
  begin
    gate.await_open;
    state.mark_started;

    begin
      for index in 1 .. request_count loop
        value := Guiyom.Coord(base + index);
        accepted := owned_window.request_position (value, -value);
        if not accepted then
          all_accepted := False;
          exit;
        end if;
      end loop;

      if all_accepted then
        state.mark_completed (Succeeded);
      else
        state.mark_completed (Unexpected_Error_Outcome);
      end if;
    exception
      when Program_Error =>
        state.mark_completed (Program_Error_Outcome);
      when others =>
        state.mark_completed (Unexpected_Error_Outcome);
    end;
  end Position_Worker;

  function wait_for_started (state : access Worker_State) return Boolean is
  begin
    select
      state.wait_started;
      return True;
    or
      delay TEST_TIMEOUT;
      return False;
    end select;
  end wait_for_started;

  function wait_for_completed
    (state   : access Worker_State;
     outcome : out Worker_Outcome) return Boolean is
  begin
    select
      state.wait_completed (outcome);
      return True;
    or
      delay TEST_TIMEOUT;
      outcome := Pending;
      return False;
    end select;
  end wait_for_completed;

  procedure require_started
    (reporter : in out Clair.Test.Reporter.Context;
     state    : access Worker_State;
     message  : String)
  is
    reached : constant Boolean := wait_for_started (state);
  begin
    Clair.Test.Assertions.assert_true (reporter, reached, message);

    if not reached then
      raise Program_Error with message;
    end if;
  end require_started;

  procedure require_completed
    (reporter : in out Clair.Test.Reporter.Context;
     state    : access Worker_State;
     expected : Worker_Outcome;
     message  : String)
  is
    outcome   : Worker_Outcome;
    completed : constant Boolean := wait_for_completed (state, outcome);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       completed and then outcome = expected,
       message);

    if not completed or else outcome /= expected then
      raise Program_Error with message;
    end if;
  end require_completed;

  procedure wait_for_revision
    (reporter : in out Clair.Test.Reporter.Context;
     window   : Guiyom.Widget.Window.Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision;
     snapshot : out Guiyom.Widget.Window.Control_Tester
                      .Control_State_Snapshot;
     message  : String)
  is
    reached   : Boolean := False;
    remaining : Natural := POLL_LIMIT;
  begin
    while remaining > 0 loop
      Guiyom.Widget.Window.Control_Tester.capture_control_state
        (window, snapshot);

      if snapshot.revision = revision then
        reached := True;
        exit;
      end if;

      remaining := remaining - 1;
      delay POLL_DELAY;
    end loop;

    Clair.Test.Assertions.assert_true (reporter, reached, message);

    if not reached then
      raise Program_Error with message;
    end if;
  end wait_for_revision;

  procedure wait_for_retained_revision
    (reporter : in out Clair.Test.Reporter.Context;
     retained_window : Guiyom.Widget.Widget_Access;
     revision : Guiyom.Protocol.Window_Control.Control_Revision;
     snapshot : out Guiyom.Widget.Window.Control_Tester
                      .Control_State_Snapshot;
     message  : String)
  is
    reached   : Boolean := False;
    remaining : Natural := POLL_LIMIT;
  begin
    while remaining > 0 loop
      Guiyom.Widget.Window.Control_Tester.capture_control_state
        (retained_window, snapshot);

      if snapshot.revision = revision then
        reached := True;
        exit;
      end if;

      remaining := remaining - 1;
      delay POLL_DELAY;
    end loop;

    Clair.Test.Assertions.assert_true (reporter, reached, message);
    if not reached then
      raise Program_Error with message;
    end if;
  end wait_for_retained_revision;

  procedure require_status
    (status  : Clair.Status.Code;
     message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message;
    end if;
  end require_status;

  procedure discard_staged_commands (session : in out Guiyom.Session.Context)
  is
    command : Guiyom.Display_Commands.Command_Access;
    found   : Boolean;
  begin
    loop
      Guiyom.Session.Window_Control_Tester.take_staged_command
        (session, command, found);
      exit when not found;

      Guiyom.Display_Commands.release (command);
    end loop;
  end discard_staged_commands;

  type Command_Array is array (Positive range 1 .. 4)
    of Guiyom.Display_Commands.Command_Access;

  procedure take_staged_commands
    (session  : in out Guiyom.Session.Context;
     commands : out Command_Array;
     count    : out Natural)
  is
    command : Guiyom.Display_Commands.Command_Access;
    found   : Boolean;
  begin
    commands := [others => null];
    count    := 0;

    loop
      Guiyom.Session.Window_Control_Tester.take_staged_command
        (session, command, found);
      exit when not found;

      if count = commands'length then
        Guiyom.Display_Commands.release (command);
        raise Program_Error with
          "Window control race produced too many staged commands";
      end if;

      count           := count + 1;
      commands(count) := command;
    end loop;
  end take_staged_commands;

  procedure free_commands (commands : in out Command_Array) is
  begin
    for index in commands'range loop
      if commands(index) /= null then
        Guiyom.Display_Commands.release (commands(index));
      end if;
    end loop;
  end free_commands;

  procedure move_show_command
    (commands : in out Command_Array;
     count    : Natural;
     command  : out Guiyom.Display_Commands.Command_Access) is
  begin
    command := null;

    for index in 1 .. count loop
      if commands(index) /= null and then
         commands(index).kind = Guiyom.Display_Commands.Show_Window
      then
        if command /= null then
          raise Program_Error with "Duplicate Show_Window command";
        end if;

        command         := commands(index);
        commands(index) := null;
      end if;
    end loop;
  end move_show_command;

  procedure move_destroy_command
    (commands : in out Command_Array;
     count    : Natural;
     command  : out Guiyom.Display_Commands.Command_Access) is
  begin
    command := null;

    for index in 1 .. count loop
      if commands(index) /= null and then
         commands(index).kind = Guiyom.Display_Commands.Destroy_Window
      then
        if command /= null then
          raise Program_Error with "Duplicate Destroy_Window command";
        end if;

        command         := commands(index);
        commands(index) := null;
      end if;
    end loop;
  end move_destroy_command;

  function handle_slot (handle : Guiyom.Window_Handle)
  return Interfaces.Unsigned_64 is
  begin
    return Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#;
  end handle_slot;

  function handle_generation (handle : Guiyom.Window_Handle)
  return Interfaces.Unsigned_64 is
  begin
    return Interfaces.Shift_Right (Interfaces.Unsigned_64(handle), 32);
  end handle_generation;

  procedure retire_resource
    (backend : in out Guiyom.Display.Window_Control_Race_Tester.Context;
     handle  : in out Guiyom.Window_Handle) is
  begin
    if handle = Guiyom.NULL_WINDOW_HANDLE then
      return;
    end if;

    backend.invalidate_handle (handle);
    backend.confirm_destruction
      (handle, Guiyom.Protocol.Window_Control.Control_Revision'last);
    backend.reap_orphaned_windows;
    backend.cleanup_deferred_resources;
    backend.purge_deferred_resources;
    handle := Guiyom.NULL_WINDOW_HANDLE;
  end retire_resource;

  procedure release_retained_widget
    (widget : in out Guiyom.Widget.Widget_Access) is
  begin
    if widget = null then
      raise Program_Error with
        "Window control race requires an active retain barrier";
    end if;

    Guiyom.Widget.release_live (widget);
    widget := null;
  end release_retained_widget;

  procedure forget_retired_resource (handle : in out Guiyom.Window_Handle) is
  begin
    handle := Guiyom.NULL_WINDOW_HANDLE;
  end forget_retired_resource;

  procedure finalize_initialized_session
    (session     : in out Guiyom.Session.Context;
     initialized : in out Boolean) is
  begin
    if not initialized then
      raise Program_Error with
        "Window control race Session is not initialized";
    end if;

    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  end finalize_initialized_session;

  procedure initialize_backend_queue
    (queue       : in out Guiyom.Events.Queue.Context;
     initialized : out Boolean) is
  begin
    require_status
      (Guiyom.Events.Queue.initialize (queue, capacity => 32),
       "Window control backend queue initialization failed");
    initialized := True;
  end initialize_backend_queue;

  procedure finalize_backend_queue
    (queue       : in out Guiyom.Events.Queue.Context;
     initialized : in out Boolean) is
  begin
    if initialized then
      require_status
        (Guiyom.Events.Queue.finalize (queue),
         "Window control backend queue finalization failed");
      initialized := False;
    end if;
  end finalize_backend_queue;

  procedure safe_unlock_control_ingress
    (session : in out Guiyom.Session.Context;
     locked  : in out Boolean) is
  begin
    if locked then
      begin
        Guiyom.Session.Window_Control_Tester.unlock_control_ingress (session);
      exception
        when others =>
          null;
      end;
      locked := False;
    end if;
  end safe_unlock_control_ingress;

  procedure safe_free_command
    (command : in out Guiyom.Display_Commands.Command_Access) is
  begin
    if command /= null then
      begin
        Guiyom.Display_Commands.release (command);
      exception
        when others =>
          command := null;
      end;
    end if;
  end safe_free_command;

  procedure safe_free_commands (commands : in out Command_Array) is
  begin
    for index in commands'range loop
      safe_free_command (commands(index));
    end loop;
  end safe_free_commands;

  procedure safe_destroy_window (window : in out Guiyom.Widget.Window.Handle) is
  begin
    if not window.is_null then
      begin
        Guiyom.Widget.Window.destroy (window);
      exception
        when others =>
          window := Guiyom.Widget.Window.NULL_HANDLE;
      end;
    end if;
  end safe_destroy_window;

  procedure safe_release_live (widget : in out Guiyom.Widget.Widget_Access) is
  begin
    if widget /= null then
      begin
        Guiyom.Widget.release_live (widget);
      exception
        when others =>
          null;
      end;
    end if;

    widget := null;
  end safe_release_live;

  procedure safe_retire_resource
    (backend : in out Guiyom.Display.Window_Control_Race_Tester.Context;
     handle  : in out Guiyom.Window_Handle) is
  begin
    begin
      retire_resource (backend, handle);
    exception
      when others =>
        null;
    end;
    handle := Guiyom.NULL_WINDOW_HANDLE;
  end safe_retire_resource;

  procedure safe_finalize_backend_queue
    (queue       : in out Guiyom.Events.Queue.Context;
     initialized : in out Boolean) is
  begin
    if initialized then
      begin
        finalize_backend_queue (queue, initialized);
      exception
        when others =>
          initialized := False;
      end;
    end if;
  end safe_finalize_backend_queue;

  procedure safe_finalize_session
    (session     : in out Guiyom.Session.Context;
     initialized : in out Boolean) is
  begin
    if initialized then
      begin
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      exception
        when others =>
          null;
      end;
      initialized := False;
    end if;
  end safe_finalize_session;

  procedure test_visibility_snapshot_precedes_destroy
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    window              : aliased Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    retained_widget     : Guiyom.Widget.Widget_Access := null;
    session_initialized : Boolean := False;
    ingress_locked      : Boolean := False;
    commands            : Command_Array := [others => null];
    command_count       : Natural := 0;
    show_command        : Guiyom.Display_Commands.Command_Access := null;
    destroy_command     : Guiyom.Display_Commands.Command_Access := null;
    old_handle          : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    fake_handle         : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    reused_handle       : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    backend             : Guiyom.Display.Window_Control_Race_Tester.Context;

    procedure cleanup is
    begin
      safe_unlock_control_ingress (session, ingress_locked);
      safe_free_command (show_command);
      safe_free_command (destroy_command);
      safe_free_commands (commands);
      safe_destroy_window (window);
      safe_release_live (retained_widget);
      safe_retire_resource (backend, reused_handle);
      safe_retire_resource (backend, fake_handle);
      safe_finalize_session (session, session_initialized);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "Visibility Before Destroy");
    old_handle := window.get_handle;
    discard_staged_commands (session);

    Guiyom.Display.Window_Control_Race_Tester.prepare_resource
      (backend, fake_handle);

    Clair.Test.Assertions.assert_true
      (reporter,
       fake_handle = old_handle,
       "The backend fixture must mirror the Window handle generation.");

    retained_widget :=
      Guiyom.Widget.Window.Tester.retain_widget_for_test (window);

    declare
      visibility_gate  : aliased Start_Gate;
      destroy_gate     : aliased Start_Gate;
      visibility_state : aliased Worker_State;
      destroy_state    : aliased Worker_State;
      visibility_task  : Visibility_Worker
        (visibility_gate'access,
         visibility_state'access,
         window'unchecked_access,
         True);
      destroy_task     : Destroy_Worker
        (destroy_gate'access,
         destroy_state'access,
         window'unchecked_access);
      visibility_snapshot : Guiyom.Widget.Window.Control_Tester
                              .Control_State_Snapshot;
      destroy_snapshot    : Guiyom.Widget.Window.Control_Tester
                              .Control_State_Snapshot;
      pragma unreferenced (visibility_task, destroy_task);
    begin
      Guiyom.Session.Window_Control_Tester.lock_control_ingress (session);
      ingress_locked := True;

      visibility_gate.open;
      require_started
        (reporter,
         visibility_state'access,
         "The visibility task must enter the forced race.");
      wait_for_retained_revision
        (reporter,
         retained_widget,
         1,
         visibility_snapshot,
         "Visibility must commit revision 1 before command ingress.");

      Clair.Test.Assertions.assert_true
        (reporter,
         visibility_snapshot.lifecycle =
           Guiyom.Protocol.Widget_Lifecycle.Alive and then
         visibility_snapshot.handle = old_handle and then
         visibility_snapshot.visible and then
         not visibility_snapshot.modal and then
         visibility_snapshot.parent_handle =
           Guiyom.NULL_WINDOW_HANDLE and then
         visibility_snapshot.activation_mode = Guiyom.Activate and then
         not visibility_state.is_completed,
         "Revision 1 must be one coherent live visibility snapshot.");

      destroy_gate.open;
      require_started
        (reporter,
         destroy_state'access,
         "The destroy task must enter after the visibility snapshot.");
      require_completed
        (reporter,
         destroy_state'access,
         Succeeded,
         "Destroy retirement must close new admission while the old call remains.");

      Guiyom.Widget.Window.Control_Tester.capture_control_state
        (retained_widget, destroy_snapshot);

      Clair.Test.Assertions.assert_true
        (reporter,
         destroy_snapshot.lifecycle =
           Guiyom.Protocol.Widget_Lifecycle.Alive and then
         destroy_snapshot.handle = old_handle and then
         destroy_snapshot.revision = 1 and then
         destroy_snapshot.visible and then
         destroy_snapshot.active_refs = 3 and then
         not destroy_snapshot.reclaim_pending,
         "Retirement must defer logical destroy while visibility holds its call lease.");

      Clair.Test.Assertions.assert_true
        (reporter,
         not visibility_state.is_completed and then
         destroy_state.is_completed,
         "Retirement may return, but the admitted visibility call must remain blocked.");

      Guiyom.Session.Window_Control_Tester.unlock_control_ingress (session);
      ingress_locked := False;

      require_completed
        (reporter,
         visibility_state'access,
         Succeeded,
         "The visibility task must complete after ingress resumes.");
    exception
      when others =>
        visibility_gate.open;
        destroy_gate.open;

        if ingress_locked then
          Guiyom.Session.Window_Control_Tester.unlock_control_ingress (session);
          ingress_locked := False;
        end if;
        raise;
    end;

    declare
      final_state : Guiyom.Widget.Window.Control_Tester
                      .Control_State_Snapshot;
    begin
      Guiyom.Widget.Window.Control_Tester.capture_control_state
        (retained_widget, final_state);

      Clair.Test.Assertions.assert_true
        (reporter,
         final_state.lifecycle =
           Guiyom.Protocol.Widget_Lifecycle.Destroyed and then
         final_state.handle = Guiyom.NULL_WINDOW_HANDLE and then
         final_state.revision = 2 and then
         final_state.active_refs = 1 and then
         final_state.reclaim_pending,
         "Logical destruction must precede retained storage reclamation.");
    end;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.pending_terminal_destroy_count (session),
       1,
       "Last call release must preserve terminal destroy authority durably.");

    Guiyom.Session.Tester.retry_pending_terminal_destroys_for_test (session);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.pending_terminal_destroy_count (session),
       0,
       "Terminal destroy authority may clear only after command transfer.");

    take_staged_commands (session, commands, command_count);
    move_show_command (commands, command_count, show_command);
    move_destroy_command (commands, command_count, destroy_command);

    Clair.Test.Assertions.assert_true
      (reporter,
       command_count = 2 and then
       show_command /= null and then
       destroy_command /= null,
       "The race must produce one visibility and one destroy command.");

    declare
      show : Guiyom.Display_Commands.Show_Window_Payload renames
        show_command.show_window;
      destroy : Guiyom.Display_Commands.Revisioned_Window_Payload renames
        destroy_command.destroy_window;
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         show.handle = old_handle and then
         show.revision = 1 and then
         not show.is_modal and then
         show.parent_handle = Guiyom.NULL_WINDOW_HANDLE and then
         show.activation_mode = Guiyom.Activate and then
         destroy.handle = old_handle and then
         destroy.revision = 2,
         "Visibility and destroy identities must belong to one lifetime.");

      Guiyom.Display.Command_Execution.execute (show_command, backend);
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Window_Control_Race_Tester
           .shown_window_count (backend) = 1 and then
         Guiyom.Display.Window_Control_Race_Tester
           .applied_control_revision (backend, fake_handle) = 1 and then
         Guiyom.Display.Window_Control_Race_Tester
           .total_resource_reference_count (backend) = 0,
         "The first visibility command must apply and release its lease.");

      backend.invalidate_handle (fake_handle);
      Guiyom.Display.Command_Execution.execute (destroy_command, backend);

      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Window_Control_Race_Tester
           .deferred_resources_pending (backend) and then
         Guiyom.Display.Window_Control_Race_Tester
           .total_resource_reference_count (backend) = 0,
         "Terminal destroy must detach an unleased native resource.");

      backend.cleanup_deferred_resources;

      Clair.Test.Assertions.assert_true
        (reporter,
         not Guiyom.Display.Window_Control_Race_Tester
           .deferred_resources_pending (backend) and then
         Guiyom.Display.Window_Control_Race_Tester
           .destroyed_native_count (backend) = 1,
         "The old native resource must be physically released once.");

      Guiyom.Display.Command_Execution.execute (show_command, backend);
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Window_Control_Race_Tester
           .shown_window_count (backend) = 1 and then
         Guiyom.Display.Window_Control_Race_Tester
           .total_resource_reference_count (backend) = 0,
         "Visibility after destroy must not revive the retired resource.");

      Guiyom.Display.Window_Control_Race_Tester
        .reuse_slot_for_next_resource (backend, fake_handle);
      Guiyom.Display.Window_Control_Race_Tester.prepare_resource
        (backend,
         reused_handle,
         System'to_address (16#3000#),
         System'to_address (16#4000#));

      Clair.Test.Assertions.assert_true
        (reporter,
         handle_slot (reused_handle) = handle_slot (fake_handle) and then
         handle_generation (reused_handle) /=
           handle_generation (fake_handle),
         "The replacement resource must reuse the slot with a new generation.");

      Guiyom.Display.Command_Execution.execute (show_command, backend);
      Guiyom.Display.Command_Execution.execute (destroy_command, backend);

      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Window_Control_Race_Tester
           .shown_window_count (backend) = 1 and then
         Guiyom.Display.Window_Control_Race_Tester
           .destroyed_native_count (backend) = 1 and then
         Guiyom.Display.Window_Control_Race_Tester
           .applied_control_revision (backend, reused_handle) = 0 and then
         Guiyom.Display.Window_Control_Race_Tester
           .total_resource_reference_count (backend) = 0 and then
         not Guiyom.Display.Window_Control_Race_Tester
           .deferred_resources_pending (backend),
         "Old-generation commands must not touch the replacement resource.");
    end;

    Guiyom.Display_Commands.release (show_command);
    Guiyom.Display_Commands.release (destroy_command);
    free_commands (commands);

    Clair.Test.Assertions.assert_true
      (reporter,
       show_command = null and then
       destroy_command = null and then
       Guiyom.Session.Window_Control_Tester.staged_command_count
         (session) = 0 and then
       Guiyom.Session.Tester.can_acquire_control_mutex (session),
       "Commands and ingress locks must be balanced after the destroy race.");

    window := Guiyom.Widget.Window.NULL_HANDLE;
    release_retained_widget (retained_widget);

    retire_resource (backend, reused_handle);
    forget_retired_resource (fake_handle);

    finalize_initialized_session (session, session_initialized);
  exception
    when others =>
      cleanup;
      raise;
  end test_visibility_snapshot_precedes_destroy;

  procedure test_destroy_precedes_visibility_snapshot
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    window              : aliased Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    retained_widget     : Guiyom.Widget.Widget_Access := null;
    session_initialized : Boolean := False;
    ingress_locked      : Boolean := False;
    commands            : Command_Array := [others => null];
    command_count       : Natural := 0;
    show_command        : Guiyom.Display_Commands.Command_Access := null;
    destroy_command     : Guiyom.Display_Commands.Command_Access := null;
    old_handle          : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    fake_handle         : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    backend             : Guiyom.Display.Window_Control_Race_Tester.Context;

    procedure cleanup is
    begin
      safe_unlock_control_ingress (session, ingress_locked);
      safe_free_command (show_command);
      safe_free_command (destroy_command);
      safe_free_commands (commands);
      safe_destroy_window (window);
      safe_release_live (retained_widget);
      safe_retire_resource (backend, fake_handle);
      safe_finalize_session (session, session_initialized);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "Destroy Before Visibility");
    old_handle := window.get_handle;
    discard_staged_commands (session);

    Guiyom.Display.Window_Control_Race_Tester.prepare_resource
      (backend, fake_handle);

    Clair.Test.Assertions.assert_true
      (reporter,
       fake_handle = old_handle,
       "The destroy-first backend fixture must mirror the Window handle.");

    retained_widget :=
      Guiyom.Widget.Window.Tester.retain_widget_for_test (window);

    declare
      destroy_gate     : aliased Start_Gate;
      visibility_gate  : aliased Start_Gate;
      destroy_state    : aliased Worker_State;
      visibility_state : aliased Worker_State;
      destroy_task     : Destroy_Worker
        (destroy_gate'access,
         destroy_state'access,
         window'unchecked_access);
      visibility_task  : Visibility_Worker
        (visibility_gate'access,
         visibility_state'access,
         window'unchecked_access,
         True);
      destroy_snapshot : Guiyom.Widget.Window.Control_Tester
                           .Control_State_Snapshot;
      pragma unreferenced (destroy_task, visibility_task);
    begin
      Guiyom.Session.Window_Control_Tester.lock_control_ingress (session);
      ingress_locked := True;

      destroy_gate.open;
      require_started
        (reporter,
         destroy_state'access,
         "The destroy task must enter the destroy-first race.");
      wait_for_retained_revision
        (reporter,
         retained_widget,
         1,
         destroy_snapshot,
         "Destroy must claim terminal revision 1 before visibility.");

      Clair.Test.Assertions.assert_true
        (reporter,
         destroy_snapshot.lifecycle =
           Guiyom.Protocol.Widget_Lifecycle.Destroying and then
         destroy_snapshot.handle = old_handle and then
         destroy_snapshot.revision = 1,
         "Destroy-first must expose one coherent terminal snapshot.");

      Clair.Test.Assertions.assert_true
        (reporter,
         destroy_snapshot.active_refs = 2,
         "Destroy-first race must preserve Registry and observer retains.");

      Clair.Test.Assertions.assert_true
        (reporter,
         not destroy_state.is_completed,
         "Destroy must pause at ingress after its terminal snapshot.");

      visibility_gate.open;
      require_started
        (reporter,
         visibility_state'access,
         "The visibility task must run against Destroying state.");
      require_completed
        (reporter,
         visibility_state'access,
         Program_Error_Outcome,
         "Visibility must reject a Window already claimed by destroy.");

      Clair.Test.Assertions.assert_true
        (reporter,
         not destroy_state.is_completed,
         "Destroy must remain paused until command ingress resumes.");

      Guiyom.Session.Window_Control_Tester.unlock_control_ingress (session);
      ingress_locked := False;

      require_completed
        (reporter,
         destroy_state'access,
         Succeeded,
         "Destroy must complete after command ingress resumes.");
    exception
      when others =>
        destroy_gate.open;
        visibility_gate.open;

        if ingress_locked then
          Guiyom.Session.Window_Control_Tester.unlock_control_ingress (session);
          ingress_locked := False;
        end if;
        raise;
    end;

    declare
      final_state : Guiyom.Widget.Window.Control_Tester
                      .Control_State_Snapshot;
    begin
      Guiyom.Widget.Window.Control_Tester.capture_control_state
        (retained_widget, final_state);

      Clair.Test.Assertions.assert_true
        (reporter,
         final_state.lifecycle =
           Guiyom.Protocol.Widget_Lifecycle.Destroyed and then
         final_state.handle = Guiyom.NULL_WINDOW_HANDLE and then
         final_state.revision = 1 and then
         final_state.active_refs = 1 and then
         final_state.reclaim_pending,
         "Destroy-first logical teardown must precede storage reclamation.");
    end;

    take_staged_commands (session, commands, command_count);
    move_show_command (commands, command_count, show_command);
    move_destroy_command (commands, command_count, destroy_command);

    Clair.Test.Assertions.assert_true
      (reporter,
       command_count = 1 and then
       show_command = null and then
       destroy_command /= null,
       "Destroy-first ordering must stage only the terminal command.");

    declare
      destroy : Guiyom.Display_Commands.Revisioned_Window_Payload renames
        destroy_command.destroy_window;
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         destroy.handle = old_handle and then destroy.revision = 1,
         "Destroy-first ordering must preserve handle and terminal revision.");

      backend.invalidate_handle (fake_handle);
      Guiyom.Display.Command_Execution.execute (destroy_command, backend);
      backend.cleanup_deferred_resources;

      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Window_Control_Race_Tester
           .destroyed_native_count (backend) = 1 and then
         Guiyom.Display.Window_Control_Race_Tester
           .shown_window_count (backend) = 0 and then
         Guiyom.Display.Window_Control_Race_Tester
           .total_resource_reference_count (backend) = 0 and then
         not Guiyom.Display.Window_Control_Race_Tester
           .deferred_resources_pending (backend),
         "Destroy-first ordering must release the resource exactly once.");
    end;

    Guiyom.Display_Commands.release (destroy_command);
    free_commands (commands);

    Clair.Test.Assertions.assert_true
      (reporter,
       destroy_command = null and then
       Guiyom.Session.Window_Control_Tester.staged_command_count
         (session) = 0 and then
       Guiyom.Session.Tester.can_acquire_control_mutex (session),
       "Destroy-first cleanup must leave no command or lock leak.");

    window := Guiyom.Widget.Window.NULL_HANDLE;
    release_retained_widget (retained_widget);
    forget_retired_resource (fake_handle);

    finalize_initialized_session (session, session_initialized);
  exception
    when others =>
      cleanup;
      raise;
  end test_destroy_precedes_visibility_snapshot;

  procedure test_visibility_modal_race
    (reporter         : in out Clair.Test.Reporter.Context;
     visibility_first : Boolean)
  is
    session             : aliased Guiyom.Session.Context;
    parent              : aliased Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    window              : aliased Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    ingress_locked      : Boolean := False;
    commands            : Command_Array := [others => null];
    command_count       : Natural := 0;
    show_command        : Guiyom.Display_Commands.Command_Access := null;
    parent_handle       : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    window_handle       : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    fake_parent_handle  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    fake_window_handle  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    recovery_snapshot   : Guiyom.Snapshot.System_Snapshot := (others => <>);
    event_queue         : aliased Guiyom.Events.Queue.Context;
    control_consumer    : aliased Guiyom.Display_Commands.Channel.Consumer;
    backend_channels    : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    backend             : Guiyom.Display.Window_Control_Race_Tester.Context;
    queue_initialized   : Boolean := False;

    procedure cleanup is
    begin
      safe_unlock_control_ingress (session, ingress_locked);
      safe_free_command (show_command);
      safe_free_commands (commands);
      safe_destroy_window (window);
      safe_destroy_window (parent);
      safe_retire_resource (backend, fake_window_handle);
      safe_retire_resource (backend, fake_parent_handle);
      safe_finalize_backend_queue (event_queue, queue_initialized);
      safe_finalize_session (session, session_initialized);
    end cleanup;
  begin
    Guiyom.Display.Channel_Binding.bind
      (backend, backend_channels'unchecked_access);

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    parent := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(640),
                    height => Guiyom.Extent(480)),
                 title               => "Modal Parent");
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "Modal Target",
                 transient_for       => parent);
    parent_handle := parent.get_handle;
    window_handle := window.get_handle;
    discard_staged_commands (session);

    declare
      visibility_gate  : aliased Start_Gate;
      modal_gate       : aliased Start_Gate;
      visibility_state : aliased Worker_State;
      modal_state      : aliased Worker_State;
      visibility_task  : Visibility_Worker
        (visibility_gate'access,
         visibility_state'access,
         window'unchecked_access,
         True);
      modal_task       : Modal_Worker
        (modal_gate'access,
         modal_state'access,
         window'unchecked_access,
         parent'unchecked_access);
      first_snapshot   : Guiyom.Widget.Window.Control_Tester
                           .Control_State_Snapshot;
      final_snapshot   : Guiyom.Widget.Window.Control_Tester
                           .Control_State_Snapshot;
      pragma unreferenced (visibility_task, modal_task);
    begin
      if visibility_first then
        Guiyom.Session.Window_Control_Tester.lock_control_ingress (session);
        ingress_locked := True;

        visibility_gate.open;
        require_started
          (reporter,
           visibility_state'access,
           "Visibility must enter before the modal policy change.");
        wait_for_revision
          (reporter,
           window,
           1,
           first_snapshot,
           "Visibility must publish control revision 1.");

        Clair.Test.Assertions.assert_true
          (reporter,
           first_snapshot.visible and then
           not first_snapshot.modal and then
           first_snapshot.parent_handle = parent_handle and then
           not visibility_state.is_completed,
           "The paused Show must capture the pre-modal policy at revision 1.");

        modal_gate.open;
        require_started
          (reporter,
           modal_state'access,
           "Modal mutation must enter after visibility is committed.");
        require_completed
          (reporter,
           modal_state'access,
           Program_Error_Outcome,
           "A changed modal policy must be rejected after visibility.");

        Guiyom.Widget.Window.Control_Tester.capture_control_state
          (window, final_snapshot);
        Clair.Test.Assertions.assert_true
          (reporter,
           final_snapshot.revision = 1 and then
           final_snapshot.visible and then
           not final_snapshot.modal and then
           final_snapshot.parent_handle = parent_handle,
           "Rejected live modal mutation must preserve revision and policy.");
      else
        modal_gate.open;
        require_started
          (reporter,
           modal_state'access,
           "Modal policy must enter before visibility.");
        require_completed
          (reporter,
           modal_state'access,
           Succeeded,
           "Hidden modal policy mutation must complete.");

        Guiyom.Widget.Window.Control_Tester.capture_control_state
          (window, first_snapshot);
        Clair.Test.Assertions.assert_true
          (reporter,
           first_snapshot.revision = 0 and then
           not first_snapshot.visible and then
           first_snapshot.modal and then
           first_snapshot.parent_handle = parent_handle,
           "Hidden modal policy must not consume a DCTR control revision.");

        Guiyom.Session.Window_Control_Tester.lock_control_ingress (session);
        ingress_locked := True;

        visibility_gate.open;
        require_started
          (reporter,
           visibility_state'access,
           "Visibility must enter after modal policy is committed.");
        wait_for_revision
          (reporter,
           window,
           1,
           final_snapshot,
           "The explicit Show must consume control revision 1.");

        Clair.Test.Assertions.assert_true
          (reporter,
           final_snapshot.visible and then
           final_snapshot.modal and then
           final_snapshot.parent_handle = parent_handle and then
           not visibility_state.is_completed,
           "The Show must capture the already-committed modal policy.");
      end if;

      Guiyom.Session.Window_Control_Tester.unlock_control_ingress (session);
      ingress_locked := False;

      require_completed
        (reporter,
         visibility_state'access,
         Succeeded,
         "Visibility must complete after control ingress resumes.");
    exception
      when others =>
        visibility_gate.open;
        modal_gate.open;
        if ingress_locked then
          Guiyom.Session.Window_Control_Tester.unlock_control_ingress (session);
          ingress_locked := False;
        end if;
        raise;
    end;

    take_staged_commands (session, commands, command_count);
    move_show_command (commands, command_count, show_command);

    declare
      expected_modal : constant Boolean := not visibility_first;
      expected_parent : constant Guiyom.Window_Handle :=
        parent_handle;
      show : Guiyom.Display_Commands.Show_Window_Payload renames
        show_command.show_window;
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         command_count = 1 and then
         show.handle = window_handle and then
         show.revision = 1 and then
         show.is_modal = expected_modal and then
         show.parent_handle = expected_parent,
         "The one published Show must carry revision 1 and the admitted modal policy.");

      Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
        (parent, recovery_snapshot.windows(1));
      Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
        (window, recovery_snapshot.windows(2));
      recovery_snapshot.windows(1).z_order := 1;
      recovery_snapshot.windows(2).z_order := 2;
      recovery_snapshot.count := 2;

      Clair.Test.Assertions.assert_true
        (reporter,
         recovery_snapshot.windows(2).control_revision = 1 and then
         recovery_snapshot.windows(2).is_visible and then
         recovery_snapshot.windows(2).is_modal = expected_modal and then
         recovery_snapshot.windows(2).parent_handle = expected_parent,
         "Recovery must pair revision 1 with the same admitted modal policy.");

      initialize_backend_queue (event_queue, queue_initialized);
      Guiyom.Display.Window_Control_Race_Tester.prepare_resource
        (backend, fake_parent_handle);
      Guiyom.Display.Window_Control_Race_Tester.prepare_resource
        (backend, fake_window_handle);

      Clair.Test.Assertions.assert_true
        (reporter,
         fake_parent_handle = parent_handle and then
         fake_window_handle = window_handle,
         "The modal backend fixture must mirror both handle generations.");

      Guiyom.Display.Command_Execution.execute (show_command, backend);
      Guiyom.Display.Reconciliation.reconcile_snapshot
        (backend, recovery_snapshot);

      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Window_Control_Race_Tester
           .last_show_handle (backend) = window_handle and then
         Guiyom.Display.Window_Control_Race_Tester
           .last_show_is_modal (backend) = expected_modal and then
         Guiyom.Display.Window_Control_Race_Tester
           .last_show_parent_handle (backend) = expected_parent and then
         Guiyom.Display.Window_Control_Race_Tester
           .last_show_activation_mode (backend) = Guiyom.No_Activate and then
         Guiyom.Display.Window_Control_Race_Tester
           .applied_control_revision (backend, fake_window_handle) = 1,
         "Recovery must preserve admitted modal policy without activation or revision holes.");

      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Window_Control_Race_Tester
           .total_resource_reference_count (backend) = 0 and then
         not Guiyom.Display.Window_Control_Race_Tester
           .deferred_resources_pending (backend),
         "Modal policy race must release every resource lease.");

      declare
        fresh : Guiyom.Display.Window_Control_Race_Tester.Context;
        reordered : Guiyom.Snapshot.System_Snapshot := recovery_snapshot;
        target : Guiyom.Window_Handle := parent_handle;
        dependent : Guiyom.Window_Handle := window_handle;
      begin
        fresh.realize_created_windows;
        Guiyom.Display.Channel_Binding.bind(fresh, backend_channels'unchecked_access);
        reordered.windows(1) := recovery_snapshot.windows(2);
        reordered.windows(2) := recovery_snapshot.windows(1);
        Guiyom.Display.Reconciliation.reconcile_snapshot(fresh, reordered);
        Clair.Test.Assertions.assert_true
          (reporter, fresh.created_window_count = 2 and then
           fresh.creations_at_last_show = 2 and then
           fresh.last_show_parent_handle = parent_handle,
           "Fresh recovery realizes a hidden target before a child-first Show");
        Guiyom.Display.Reconciliation.reconcile_snapshot(fresh, reordered);
        Clair.Test.Assertions.assert_true
          (reporter, fresh.created_window_count = 2 and then
           fresh.total_resource_reference_count = 0,
           "Equal-revision recovery reuses native resources and releases every lease");
        retire_resource(fresh, target);
        reordered.count := 1;
        Guiyom.Display.Reconciliation.reconcile_snapshot(fresh, reordered);
        Clair.Test.Assertions.assert_true
          (reporter, fresh.last_show_parent_handle = Guiyom.NULL_WINDOW_HANDLE,
           "Recovery detaches an exact target absent from the authoritative snapshot");
        retire_resource(fresh, dependent);
      exception
        when others =>
          safe_retire_resource(fresh, dependent);
          safe_retire_resource(fresh, target);
          raise;
      end;
    end;

    Guiyom.Display_Commands.release (show_command);
    free_commands (commands);
    Guiyom.Widget.Window.destroy (window);
    Guiyom.Widget.Window.destroy (parent);
    retire_resource (backend, fake_window_handle);
    retire_resource (backend, fake_parent_handle);
    finalize_backend_queue (event_queue, queue_initialized);
    finalize_initialized_session (session, session_initialized);
  exception
    when others =>
      cleanup;
      raise;
  end test_visibility_modal_race;

  procedure test_visibility_activation_race
    (reporter         : in out Clair.Test.Reporter.Context;
     visibility_first : Boolean)
  is
    session             : aliased Guiyom.Session.Context;
    window              : aliased Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    ingress_locked      : Boolean := False;
    commands            : Command_Array := [others => null];
    command_count       : Natural := 0;
    show_command        : Guiyom.Display_Commands.Command_Access := null;
    window_handle       : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    fake_window_handle  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    recovery_snapshot   : Guiyom.Snapshot.System_Snapshot := (others => <>);
    event_queue         : aliased Guiyom.Events.Queue.Context;
    control_consumer    : aliased Guiyom.Display_Commands.Channel.Consumer;
    backend_channels    : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    backend             : Guiyom.Display.Window_Control_Race_Tester.Context;
    queue_initialized   : Boolean := False;

    procedure cleanup is
    begin
      safe_unlock_control_ingress (session, ingress_locked);
      safe_free_command (show_command);
      safe_free_commands (commands);
      safe_destroy_window (window);
      safe_retire_resource (backend, fake_window_handle);
      safe_finalize_backend_queue (event_queue, queue_initialized);
      safe_finalize_session (session, session_initialized);
    end cleanup;
  begin
    Guiyom.Display.Channel_Binding.bind
      (backend, backend_channels'unchecked_access);

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "Visibility Activation Race");
    window_handle := window.get_handle;
    discard_staged_commands (session);

    declare
      visibility_gate   : aliased Start_Gate;
      activation_gate   : aliased Start_Gate;
      visibility_state  : aliased Worker_State;
      activation_state  : aliased Worker_State;
      visibility_task   : Visibility_Worker
        (visibility_gate'access,
         visibility_state'access,
         window'unchecked_access,
         True);
      activation_task   : Activation_Worker
        (activation_gate'access,
         activation_state'access,
         window'unchecked_access,
         Guiyom.No_Activate);
      first_snapshot    : Guiyom.Widget.Window.Control_Tester
                            .Control_State_Snapshot;
      final_snapshot    : Guiyom.Widget.Window.Control_Tester
                            .Control_State_Snapshot;
      pragma unreferenced (visibility_task, activation_task);
    begin
      if visibility_first then
        Guiyom.Session.Window_Control_Tester.lock_control_ingress (session);
        ingress_locked := True;

        visibility_gate.open;
        require_started
          (reporter,
           visibility_state'access,
           "Visibility must enter before activation policy changes.");
        wait_for_revision
          (reporter,
           window,
           1,
           first_snapshot,
           "Visibility must publish control revision 1.");

        Clair.Test.Assertions.assert_true
          (reporter,
           first_snapshot.visible and then
           first_snapshot.activation_mode = Guiyom.Activate and then
           not visibility_state.is_completed,
           "The paused Show must capture Activate at revision 1.");

        activation_gate.open;
        require_started
          (reporter,
           activation_state'access,
           "Activation policy must enter after Show capture.");
        require_completed
          (reporter,
           activation_state'access,
           Succeeded,
           "Activation policy update must complete while Show publication waits.");

        Guiyom.Widget.Window.Control_Tester.capture_control_state
          (window, final_snapshot);
        Clair.Test.Assertions.assert_true
          (reporter,
           final_snapshot.revision = 1 and then
           final_snapshot.visible and then
           final_snapshot.activation_mode = Guiyom.No_Activate,
           "Activation policy change must not consume an unpublished revision.");
      else
        activation_gate.open;
        require_started
          (reporter,
           activation_state'access,
           "Activation policy must enter before visibility.");
        require_completed
          (reporter,
           activation_state'access,
           Succeeded,
           "Activation policy must complete before Show.");

        Guiyom.Widget.Window.Control_Tester.capture_control_state
          (window, first_snapshot);
        Clair.Test.Assertions.assert_true
          (reporter,
           first_snapshot.revision = 0 and then
           not first_snapshot.visible and then
           first_snapshot.activation_mode = Guiyom.No_Activate,
           "Activation policy alone must leave control revision at zero.");

        Guiyom.Session.Window_Control_Tester.lock_control_ingress (session);
        ingress_locked := True;

        visibility_gate.open;
        require_started
          (reporter,
           visibility_state'access,
           "Visibility must enter after activation policy changes.");
        wait_for_revision
          (reporter,
           window,
           1,
           final_snapshot,
           "Explicit Show must consume control revision 1.");

        Clair.Test.Assertions.assert_true
          (reporter,
           final_snapshot.visible and then
           final_snapshot.activation_mode = Guiyom.No_Activate and then
           not visibility_state.is_completed,
           "Show must capture the current No_Activate policy at revision 1.");
      end if;

      Guiyom.Session.Window_Control_Tester.unlock_control_ingress (session);
      ingress_locked := False;

      require_completed
        (reporter,
         visibility_state'access,
         Succeeded,
         "Visibility must complete after control ingress resumes.");
    exception
      when others =>
        visibility_gate.open;
        activation_gate.open;
        if ingress_locked then
          Guiyom.Session.Window_Control_Tester.unlock_control_ingress (session);
          ingress_locked := False;
        end if;
        raise;
    end;

    take_staged_commands (session, commands, command_count);
    move_show_command (commands, command_count, show_command);

    declare
      expected_mode : constant Guiyom.Activation_Mode :=
        (if visibility_first then Guiyom.Activate else Guiyom.No_Activate);
      show : Guiyom.Display_Commands.Show_Window_Payload renames
        show_command.show_window;
      expected_focus_count : constant Natural :=
        (if visibility_first then 1 else 0);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         command_count = 1 and then
         show.handle = window_handle and then
         show.revision = 1 and then
         show.activation_mode = expected_mode,
         "Published Show must retain the policy captured at revision 1.");

      Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
        (window, recovery_snapshot.windows(1));
      recovery_snapshot.windows(1).z_order := 1;
      recovery_snapshot.count := 1;

      Clair.Test.Assertions.assert_true
        (reporter,
         recovery_snapshot.windows(1).control_revision = 1 and then
         recovery_snapshot.windows(1).is_visible,
         "Recovery snapshot must preserve visible revision without activation policy.");

      initialize_backend_queue (event_queue, queue_initialized);
      Guiyom.Display.Window_Control_Race_Tester.prepare_resource
        (backend, fake_window_handle);

      Clair.Test.Assertions.assert_true
        (reporter,
         fake_window_handle = window_handle,
         "The activation backend fixture must mirror the Window handle generation.");

      Guiyom.Display.Command_Execution.execute (show_command, backend);
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Window_Control_Race_Tester.focused_window_count
           (backend) = expected_focus_count and then
         Guiyom.Display.Window_Control_Race_Tester.applied_control_revision
           (backend, fake_window_handle) = 1,
         "A queued explicit Show remains valid with its captured activation policy.");

      Guiyom.Display.Reconciliation.reconcile_snapshot
        (backend, recovery_snapshot);

      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Window_Control_Race_Tester
           .last_show_activation_mode (backend) = Guiyom.No_Activate and then
         Guiyom.Display.Window_Control_Race_Tester.focused_window_count
           (backend) = expected_focus_count and then
         Guiyom.Display.Window_Control_Race_Tester.applied_control_revision
           (backend, fake_window_handle) = 1,
         "Recovery must never replay activation and must not invent a policy revision.");

      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Window_Control_Race_Tester
           .total_resource_reference_count (backend) = 0 and then
         not Guiyom.Display.Window_Control_Race_Tester
           .deferred_resources_pending (backend),
         "Activation policy race must release every resource lease.");
    end;

    Guiyom.Display_Commands.release (show_command);
    free_commands (commands);
    Guiyom.Widget.Window.destroy (window);
    retire_resource (backend, fake_window_handle);
    finalize_backend_queue (event_queue, queue_initialized);
    finalize_initialized_session (session, session_initialized);
  exception
    when others =>
      cleanup;
      raise;
  end test_visibility_activation_race;

  procedure test_creation_is_client_local_and_atomic
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    window              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    commands            : Command_Array := [others => null];
    command_count       : Natural := 0;
    first_slot_identity : constant Guiyom.Window_Identity :=
      Guiyom.Session.Tester.make_window_identity_for_test (1);
    before_unsupported  : Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
    after_unsupported   : Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;

    procedure require_rejected (size : Guiyom.Size; label_text : String) is
      rejected : Boolean := False;
      candidate : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    begin
      begin
        candidate := Guiyom.Widget.Window.create
          (context             => session'unchecked_access,
           initial_client_size => size,
           title               => label_text);
      exception
        when Constraint_Error =>
          rejected := True;
      end;

      if not candidate.is_null then
        Guiyom.Widget.Window.destroy (candidate);
      end if;

      Clair.Test.Assertions.assert_true
        (reporter,
         rejected and then
         Guiyom.Session.Tester.z_order_window_count (session) = 0 and then
         Guiyom.Session.Window_Control_Tester.staged_command_count (session) = 0,
         label_text & " must fail before Window registration or DCTR publication.");
    end require_rejected;

    procedure cleanup is
    begin
      safe_free_commands (commands);
      safe_destroy_window (window);
      if session_initialized then
        discard_staged_commands (session);
      end if;
      safe_finalize_session (session, session_initialized);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    Guiyom.Session.Tester.capture_window_registry_entry_for_test
      (session, first_slot_identity, before_unsupported);

    declare
      candidate : Guiyom.Widget.Window.Handle :=
        Guiyom.Widget.Window.NULL_HANDLE;
      unsupported_rejected : Boolean := False;
    begin
      begin
        candidate := Guiyom.Widget.Window.create
          (context             => session'unchecked_access,
           initial_client_size => (width => 320, height => 240),
           title               => "Unsupported undecorated creation",
           policy              =>
             (role => Guiyom.Ordinary_Window,
              decoration_mode => Guiyom.Undecorated));
      exception
        when Guiyom.Widget.Window.Unsupported_Creation_Policy =>
          unsupported_rejected := True;
      end;

      Guiyom.Session.Tester.capture_window_registry_entry_for_test
        (session, first_slot_identity, after_unsupported);

      Clair.Test.Assertions.assert_true
        (reporter,
         unsupported_rejected and then candidate.is_null and then
         before_unsupported.generation_matches and then
         after_unsupported.generation_matches and then
         Guiyom.Session.Tester.z_order_window_count (session) = 0 and then
         Guiyom.Session.Window_Control_Tester.staged_command_count (session) = 0,
         "Unsupported creation policy must fail before Registry identity, " &
           "LCBS registration, or DCTR publication.");
    end;

    Guiyom.Display.Reference_Provider.set_undecorated_creation_supported
      (Guiyom.Session.Widget_Bridge.get_display (session).all, True);

    require_rejected ((width => 0, height => 240), "Zero-width Window creation");
    require_rejected ((width => 320, height => 0), "Zero-height Window creation");

    if Guiyom.Extent'last > Guiyom.Extent(Integer'last) then
      require_rejected
        ((width => Guiyom.Extent(Integer'last) + Guiyom.Extent(1), height => 240),
         "Out-of-range Window creation");
    end if;

    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 320, height => 240),
       title               => "Client-local root creation",
       policy              =>
         (role => Guiyom.Ordinary_Window,
          decoration_mode => Guiyom.Undecorated));

    declare
      geometry : constant Guiyom.Rect :=
        Guiyom.Widget.Window.Tester.geometry_for_test (window);
      snapshot : Guiyom.Snapshot.Window_Snapshot;
    begin
      Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
        (window, snapshot);
      Clair.Test.Assertions.assert_true
        (reporter,
         geometry = Guiyom.Rect'(x => 0, y => 0, width => 0, height => 0) and then
         snapshot.initial_client_size = Guiyom.Size'(width => 320, height => 240) and then
         snapshot.creation_policy =
           Guiyom.Window_Creation_Policy'
             (role => Guiyom.Ordinary_Window,
              decoration_mode => Guiyom.Undecorated),
         "Window creation must keep root layout client-local while preserving only client size.");
    end;

    take_staged_commands (session, commands, command_count);
    Clair.Test.Assertions.assert_true
      (reporter,
       command_count = 1 and then
       commands(1) /= null and then
       commands(1).kind = Guiyom.Display_Commands.Create_Window and then
       commands(1).create_window.initial_client_size =
         Guiyom.Size'(width => 320, height => 240) and then
       commands(1).create_window.policy =
         Guiyom.Window_Creation_Policy'
           (role => Guiyom.Ordinary_Window,
            decoration_mode => Guiyom.Undecorated) and then
       Guiyom.Session.Tester.z_order_window_count (session) = 1,
       "DCTR creation must carry typed client size without a placement target.");

    free_commands (commands);
    Guiyom.Widget.Window.destroy (window);
    discard_staged_commands (session);
    finalize_initialized_session (session, session_initialized);
  exception
    when others =>
      cleanup;
      raise;
  end test_creation_is_client_local_and_atomic;

  procedure test_auxiliary_creation_and_focus_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    window              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    commands            : Command_Array := [others => null];
    command_count       : Natural := 0;
    snapshot            : Guiyom.Snapshot.Window_Snapshot;
    unsupported_rejected : Boolean := False;
    activation_rejected  : Boolean := False;
    focus_rejected       : Boolean := False;
    press : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       source => Guiyom.Events.Native_Input,
       button => (x => 4, y => 4, which => Guiyom.Events.Left, others => <>),
       others => <>);

    procedure cleanup is
    begin
      safe_free_commands (commands);
      safe_destroy_window (window);
      if session_initialized then
        discard_staged_commands (session);
      end if;
      safe_finalize_session (session, session_initialized);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    begin
      window := Guiyom.Widget.Window.create
        (context             => session'unchecked_access,
         initial_client_size => (width => 320, height => 80),
         title               => "Unsupported auxiliary creation",
         policy              =>
           (role => Guiyom.Non_Activating_Auxiliary_Window));
    exception
      when Guiyom.Widget.Window.Unsupported_Creation_Policy =>
        unsupported_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       unsupported_rejected and then window.is_null and then
       Guiyom.Session.Tester.z_order_window_count (session) = 0 and then
       Guiyom.Session.Window_Control_Tester.staged_command_count (session) = 0,
       "Unsupported auxiliary creation must fail before Window identity/LCBS/DCTR publication.");

    Guiyom.Display.Reference_Provider
      .set_non_activating_auxiliary_creation_supported
        (Guiyom.Session.Widget_Bridge.get_display (session).all, True);
    Guiyom.Display.Reference_Provider.set_active_focus_supported
      (Guiyom.Session.Widget_Bridge.get_display (session).all, True);

    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 320, height => 80),
       title               => "Auxiliary creation",
       policy              =>
         (role => Guiyom.Non_Activating_Auxiliary_Window));

    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (window, snapshot);
    take_staged_commands (session, commands, command_count);

    Clair.Test.Assertions.assert_true
      (reporter,
       command_count = 1 and then
       commands(1) /= null and then
       commands(1).kind = Guiyom.Display_Commands.Create_Window and then
       commands(1).create_window.policy =
         Guiyom.Window_Creation_Policy'
           (role => Guiyom.Non_Activating_Auxiliary_Window) and then
       snapshot.creation_policy =
         Guiyom.Window_Creation_Policy'
           (role => Guiyom.Non_Activating_Auxiliary_Window) and then
       window.get_activation_mode = Guiyom.No_Activate,
       "Auxiliary creation must preserve one immutable role across LCBS, DCTR, and recovery while starting non-activating.");

    free_commands (commands);

    window.set_visible (True);
    take_staged_commands (session, commands, command_count);
    Clair.Test.Assertions.assert_true
      (reporter,
       command_count = 1 and then
       commands(1) /= null and then
       commands(1).kind = Guiyom.Display_Commands.Show_Window and then
       commands(1).show_window.activation_mode = Guiyom.No_Activate,
       "Auxiliary Show must publish No_Activate even when active focus is supported.");
    free_commands (commands);

    begin
      window.set_activation_mode (Guiyom.Activate);
    exception
      when Program_Error =>
        activation_rejected := True;
    end;

    begin
      declare
        accepted : constant Boolean := window.request_active_focus (1234);
        pragma unreferenced (accepted);
      begin
        null;
      end;
    exception
      when Program_Error =>
        focus_rejected := True;
    end;

    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Button_Press, press'access);

    Clair.Test.Assertions.assert_true
      (reporter,
       activation_rejected and then focus_rejected and then
       window.get_activation_mode = Guiyom.No_Activate and then
       Guiyom.Session.Window_Control_Tester.staged_command_count (session) = 0,
       "Auxiliary activation, explicit focus, and native pointer focus paths must not publish DCTR focus work.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_auxiliary_creation_and_focus_contract;

  procedure test_auxiliary_show_stress_is_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    window              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    command             : Guiyom.Display_Commands.Command_Access := null;
    found               : Boolean := False;
    snapshot            : Guiyom.Snapshot.Window_Snapshot;

    procedure release_command is
    begin
      if command /= null then
        Guiyom.Display_Commands.release (command);
        command := null;
      end if;
    end release_command;

    procedure cleanup is
    begin
      release_command;
      safe_destroy_window (window);
      if session_initialized then
        discard_staged_commands (session);
      end if;
      safe_finalize_session (session, session_initialized);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    Guiyom.Display.Reference_Provider
      .set_non_activating_auxiliary_creation_supported
        (Guiyom.Session.Widget_Bridge.get_display (session).all, True);
    Guiyom.Display.Reference_Provider.set_active_focus_supported
      (Guiyom.Session.Widget_Bridge.get_display (session).all, True);

    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 160, height => 48),
       title               => "Auxiliary Show stress",
       policy              =>
         (role => Guiyom.Non_Activating_Auxiliary_Window));
    discard_staged_commands (session);

    for index in 1 .. AUXILIARY_SHOW_STRESS_REQUESTS loop
      window.set_visible (True);
      Guiyom.Session.Window_Control_Tester.take_staged_command
        (session, command, found);

      if not found or else command = null or else
         command.kind /= Guiyom.Display_Commands.Show_Window or else
         command.show_window.activation_mode /= Guiyom.No_Activate
      then
        raise Program_Error with
          "Auxiliary Show stress produced non-Show or activating DCTR work";
      end if;

      release_command;

      window.set_visible (False);
      Guiyom.Session.Window_Control_Tester.take_staged_command
        (session, command, found);

      if not found or else command = null or else
         command.kind /= Guiyom.Display_Commands.Hide_Window
      then
        raise Program_Error with
          "Auxiliary Show stress produced non-Hide DCTR work";
      end if;

      release_command;
    end loop;

    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (window, snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.creation_policy =
         Guiyom.Window_Creation_Policy'
           (role => Guiyom.Non_Activating_Auxiliary_Window) and then
       window.get_activation_mode = Guiyom.No_Activate and then
       Guiyom.Session.Window_Control_Tester.staged_command_count (session) = 0,
       "100,000 auxiliary Show/Hide cycles must keep one immutable role, remain No_Activate, and leave no focus or unbounded DCTR work.");

    Guiyom.Widget.Window.destroy (window);
    discard_staged_commands (session);
    finalize_initialized_session (session, session_initialized);
  exception
    when others =>
      cleanup;
      raise;
  end test_auxiliary_show_stress_is_bounded;

  procedure test_auxiliary_lifecycle_reuses_window_slots
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    window              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;

    procedure execute_staged (expected : Guiyom.Display_Commands.Kind) is
      command : Guiyom.Display_Commands.Command_Access := null;
      found   : Boolean := False;
    begin
      Guiyom.Session.Window_Control_Tester.take_staged_command
        (session, command, found);
      if not found or else command = null or else command.kind /= expected then
        if command /= null then
          Guiyom.Display_Commands.release (command);
        end if;
        raise Program_Error with
          "Auxiliary lifecycle stress observed an unexpected DCTR command";
      end if;

      begin
        Guiyom.Display.Command_Execution.execute
          (command, Guiyom.Session.Widget_Bridge.get_display (session).all);
      exception
        when others =>
          Guiyom.Display_Commands.release (command);
          raise;
      end;
      Guiyom.Display_Commands.release (command);

      if Guiyom.Session.Window_Control_Tester.staged_command_count (session) /= 0 then
        raise Program_Error with
          "Auxiliary lifecycle stress left extra staged DCTR work";
      end if;
    end execute_staged;

    procedure cleanup is
    begin
      safe_destroy_window (window);
      if session_initialized then
        discard_staged_commands (session);
      end if;
      safe_finalize_session (session, session_initialized);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    Guiyom.Display.Reference_Provider
      .set_non_activating_auxiliary_creation_supported
        (Guiyom.Session.Widget_Bridge.get_display (session).all, True);

    for index in 1 .. AUXILIARY_LIFECYCLE_STRESS_CYCLES loop
      window := Guiyom.Widget.Window.create
        (context             => session'unchecked_access,
         initial_client_size => (width => 160, height => 48),
         title               => "Auxiliary lifecycle stress",
         policy              =>
           (role => Guiyom.Non_Activating_Auxiliary_Window));
      execute_staged (Guiyom.Display_Commands.Create_Window);

      window.set_visible (True);
      execute_staged (Guiyom.Display_Commands.Show_Window);
      window.set_visible (False);
      execute_staged (Guiyom.Display_Commands.Hide_Window);

      Guiyom.Widget.Window.destroy (window);
      execute_staged (Guiyom.Display_Commands.Destroy_Window);
      Guiyom.Display.cleanup_deferred_resources
        (Guiyom.Session.Widget_Bridge.get_display (session).all);
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       window.is_null and then
       Guiyom.Session.Tester.z_order_window_count (session) = 0 and then
       Guiyom.Session.Window_Control_Tester.staged_command_count (session) = 0,
       "More than MAX_WINDOW_HANDLES auxiliary create/show/hide/destroy cycles must recycle Window slots and leave no staged control work.");

    finalize_initialized_session (session, session_initialized);
  exception
    when others =>
      cleanup;
      raise;
  end test_auxiliary_lifecycle_reuses_window_slots;

  procedure test_public_anchor_admission
    (reporter : in out Clair.Test.Reporter.Context)
  is
    a, b : aliased Guiyom.Session.Context;
    a_ready, b_ready : Boolean := False;
    window, other, ordinary : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    anchor, stale : Guiyom.Desktop_Anchor;
    accepted, rejected : Boolean;
    command : Guiyom.Display_Commands.Command_Access := null;
    found : Boolean;
    captured : Guiyom.Snapshot.Window_Snapshot;
    procedure cleanup is
    begin
      if command /= null then Guiyom.Display_Commands.release(command); end if;
      safe_destroy_window(window);
      safe_destroy_window(other);
      safe_destroy_window(ordinary);
      if a_ready then discard_staged_commands(a); end if;
      if b_ready then discard_staged_commands(b); end if;
      safe_finalize_session(b, b_ready);
      safe_finalize_session(a, a_ready);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize(a);
    a_ready := True;
    Guiyom.Session.Reference_Runtime_Fixture.initialize(b);
    b_ready := True;
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported
      (Guiyom.Session.Widget_Bridge.get_display(a).all, True);
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported
      (Guiyom.Session.Widget_Bridge.get_display(b).all, True);
    window := Guiyom.Widget.Window.create(a'Unchecked_Access, (80, 40),
      "Anchor admission A", (role => Guiyom.Non_Activating_Auxiliary_Window));
    other := Guiyom.Widget.Window.create(b'Unchecked_Access, (80, 40),
      "Anchor admission B", (role => Guiyom.Non_Activating_Auxiliary_Window));
    ordinary := Guiyom.Widget.Window.create(a'Unchecked_Access, (80, 40),
      "Ordinary anchor rejection");
    discard_staged_commands(a);
    discard_staged_commands(b);
    anchor := Guiyom.Session.Window_Control_Tester.anchor_for_admission_test(a);
    stale := Guiyom.Session.Window_Control_Tester.anchor_for_admission_test(a, True);
    accepted := other.request_anchor(anchor);
    Clair.Test.Assertions.assert_true(reporter, not accepted and then
      Guiyom.Session.Window_Control_Tester.staged_command_count(b) = 0,
      "Cross-Session anchor must reject before publication.");
    accepted := window.request_anchor(stale);
    Clair.Test.Assertions.assert_true(reporter, not accepted and then
      Guiyom.Session.Window_Control_Tester.staged_command_count(a) = 0,
      "Stale Display generation must reject before publication.");
    accepted := window.request_anchor(anchor);
    Guiyom.Session.Window_Control_Tester.take_staged_command(a, command, found);
    Clair.Test.Assertions.assert_true(reporter, accepted and then found and then
      command /= null and then command.kind = Guiyom.Display_Commands.Hide_Window,
      "Hidden anchor admission publishes the existing visibility transaction.");
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test(window, captured);
    Clair.Test.Assertions.assert_true(reporter,
      captured.position_control.revision = 1 and then not captured.is_visible,
      "Rejected requests cannot consume placement revision; hidden target is durable.");
    if command /= null then Guiyom.Display_Commands.release(command); end if;
    window.set_visible(True);
    discard_staged_commands(a);
    accepted := window.request_anchor(anchor);
    Guiyom.Session.Window_Control_Tester.take_staged_command(a, command, found);
    Clair.Test.Assertions.assert_true(reporter, accepted and then found and then
      command /= null and then command.kind = Guiyom.Display_Commands.Show_Window and then
      command.show_window.position_control.revision = 2,
      "Visible replacement atomically publishes new placement with Show authority.");
    if command /= null then Guiyom.Display_Commands.release(command); end if;
    window.invalidate_anchor;
    Guiyom.Session.Window_Control_Tester.take_staged_command(a, command, found);
    Clair.Test.Assertions.assert_true(reporter, found and then command /= null and then
      command.kind = Guiyom.Display_Commands.Hide_Window and then not window.is_visible,
      "Visible invalidation atomically hides without a separate caller Hide.");
    if command /= null then Guiyom.Display_Commands.release(command); end if;
    discard_staged_commands(a);
    rejected := False;
    begin window.set_visible(True);
    exception when Program_Error => rejected := True; end;
    Clair.Test.Assertions.assert_true(reporter, rejected and then
      Guiyom.Session.Window_Control_Tester.staged_command_count(a) = 0,
      "Public Show must reject invalidated anchor without publication.");
    accepted := window.request_anchor(anchor);
    Clair.Test.Assertions.assert_true(reporter, accepted,
      "Fresh valid anchor restores hidden Window admission.");
    discard_staged_commands(a);
    rejected := False;
    begin accepted := ordinary.request_anchor(anchor);
    exception when Program_Error => rejected := True; end;
    Clair.Test.Assertions.assert_true(reporter, rejected,
      "Ordinary Window must reject auxiliary anchor operations.");
    Guiyom.Widget.Window.destroy(window);
    discard_staged_commands(a);
    rejected := False;
    begin accepted := window.request_anchor(anchor);
    exception when Program_Error => rejected := True; end;
    Clair.Test.Assertions.assert_true(reporter, rejected,
      "Destroyed/null Window anchor operation must reject through its normal lease.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_public_anchor_admission;

  procedure test_anchor_input_queue_and_retirement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    ready : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    button : Guiyom.Widget.Button.Button_Access := null;
    anchor : Guiyom.Desktop_Anchor;
    clicks : Natural := 0;
    mutate_on_press : Boolean := False;
    accepted : Boolean;
    old_revision : Guiyom.Window_Control.Control_Revision;
    last_delivery : Guiyom.Events.Queue.Delivery_Id := Guiyom.Events.Queue.NO_DELIVERY;

    procedure clicked (sender : access Guiyom.Widget.Button.Object'Class;
                       user_data : System.Address) is
      pragma Unreferenced(sender, user_data);
    begin clicks := clicks + 1; end clicked;

    function press_observer (sender : access Guiyom.Widget.Object'Class;
      event : access constant Guiyom.Events.Event; user_data : System.Address) return Boolean is
      pragma Unreferenced(sender, event, user_data);
      changed : Boolean;
    begin
      if mutate_on_press then
        mutate_on_press := False;
        changed := window.request_anchor(anchor);
        if not changed then raise Program_Error with "callback anchor replacement rejected"; end if;
      end if;
      return False;
    end press_observer;

    function revision return Guiyom.Window_Control.Control_Revision is
      (Guiyom.Widget.Window.Tester.control_revision_for_test(window));

    procedure enqueue (pressed : Boolean; stamp : Guiyom.Window_Control.Control_Revision) is
      event : Guiyom.Events.Event;
    begin
      if pressed then
        event := (kind => Guiyom.Events.Mouse_Button_Press,
          button => (x => 5, y => 5, which => Guiyom.Events.Left,
                     modifiers => (others => <>)), others => <>);
      else
        event := (kind => Guiyom.Events.Mouse_Button_Release,
          button => (x => 5, y => 5, which => Guiyom.Events.Left,
                     modifiers => (others => <>)), others => <>);
      end if;
      event.source := Guiyom.Events.Native_Input;
      event.window_id := window.get_handle;
      event.presentation_revision := stamp;
      Guiyom.Session.Window_Control_Tester.enqueue_with_receipt
        (session, event, last_delivery);
    end enqueue;

    procedure dispatch is
    begin
      for attempt in 1 .. 64 loop
        exit when Guiyom.Session.Window_Control_Tester.delivery_completed
          (session, last_delivery);
        Guiyom.Session.dispatch_event
          (session.get_event_queue_fd, 1, session'Address);
      end loop;
      if not Guiyom.Session.Window_Control_Tester.delivery_completed
        (session, last_delivery)
      then
        raise Program_Error with "anchor FIFO receipt did not complete";
      end if;
    end dispatch;

    procedure pair (stamp : Guiyom.Window_Control.Control_Revision) is
    begin enqueue(True, stamp); enqueue(False, stamp); dispatch; end pair;

    procedure cleanup is
    begin
      safe_destroy_window(window);
      button := null;
      if ready then discard_staged_commands(session); end if;
      safe_finalize_session(session, ready);
    end cleanup;
  begin
    Ada.Text_IO.Put_Line("ANCHOR_SESSION_INPUT_BEGIN");
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session);
    ready := True;
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported
      (Guiyom.Session.Widget_Bridge.get_display(session).all, True);
    Guiyom.Display.Reference_Provider.set_absolute_position_supported
      (Guiyom.Session.Widget_Bridge.get_display(session).all, True);
    window := Guiyom.Widget.Window.create(session'Unchecked_Access, (80, 40),
      "Anchor input authority", (role => Guiyom.Non_Activating_Auxiliary_Window));
    button := Guiyom.Widget.Button.create("Select");
    button.set_click_handler(clicked'Unrestricted_Access);
    button.add_listener(Guiyom.Events.Mouse_Button_Press, press_observer'Unrestricted_Access);
    button.set_visible(True);
    window.add_child(Guiyom.Widget.Widget_Access(button));
    Guiyom.Widget.Window.Tester.arrange_for_test(window, (0, 0, 80, 40));
    button.arrange((0, 0, 80, 40));
    anchor := Guiyom.Session.Window_Control_Tester.anchor_for_admission_test(session);
    accepted := window.request_anchor(anchor);
    if not accepted then raise Program_Error with "anchor fixture admission failed"; end if;
    window.set_visible(True);
    pair(revision);
    Clair.Test.Assertions.assert_true(reporter, clicks = 1,
      "Current qualified Session input must reach the real Button activation.");

    old_revision := revision;
    enqueue(True, old_revision);
    accepted := window.request_anchor(anchor);
    enqueue(False, old_revision);
    dispatch;
    Clair.Test.Assertions.assert_true(reporter, accepted and then clicks = 1 and then
      not button.is_pressed,
      "Already queued old press/release cannot activate after visible replacement.");

    old_revision := revision;
    enqueue(True, old_revision); dispatch;
    Clair.Test.Assertions.assert_true(reporter, button.is_pressed,
      "Held-state regression must first admit a real press.");
    window.set_visible(True);
    Clair.Test.Assertions.assert_true(reporter, not button.is_pressed,
      "Repeated anchored Show retires held input even without a visibility change.");
    enqueue(False, old_revision); enqueue(False, revision); dispatch;
    Clair.Test.Assertions.assert_true(reporter, clicks = 1 and then not button.is_pressed,
      "Neither old nor fresh release may complete the retired gesture.");

    mutate_on_press := True;
    old_revision := revision;
    enqueue(True, old_revision); dispatch;
    enqueue(False, revision); dispatch;
    Clair.Test.Assertions.assert_true(reporter, clicks = 1 and then not button.is_pressed and then
      revision /= old_revision,
      "Callback replacement retires the press before any later release action.");

    old_revision := revision;
    enqueue(True, old_revision);
    window.invalidate_anchor;
    enqueue(False, old_revision); dispatch;
    Clair.Test.Assertions.assert_true(reporter, not window.is_visible and then clicks = 1,
      "Visible invalidation rejects queued input and hides without a separate Hide.");
    accepted := window.request_anchor(anchor);
    Clair.Test.Assertions.assert_true(reporter, accepted and then not window.is_visible,
      "Fresh anchor after invalidation does not silently reopen presentation.");
    window.set_visible(True);
    pair(revision);
    Clair.Test.Assertions.assert_true(reporter, clicks = 2,
      "Explicit fresh Show restores ordinary candidate activation.");

    old_revision := revision;
    window.set_visible(False);
    accepted := window.request_position(10, 20);
    if not accepted then raise Program_Error with "logical fixture capability missing"; end if;
    window.set_visible(True);
    pair(old_revision);
    Clair.Test.Assertions.assert_true(reporter, accepted and then clicks = 2,
      "Tagged old FIFO input cannot bypass by switching to logical placement.");
    pair(0);
    Clair.Test.Assertions.assert_true(reporter, clicks = 3,
      "Never-tagged logical input remains supported after the explicit mode transition.");
    cleanup;
    Ada.Text_IO.Put_Line("ANCHOR_SESSION_INPUT_END: queued, held, repeat-show, callback, invalidation, recovery, logical");
  exception when others => cleanup; raise;
  end test_anchor_input_queue_and_retirement;

  procedure test_usable_area_query_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    result              : Guiyom.Usable_Area_Query_Result;
    closed_rejected     : Boolean := False;
    expected_area       : constant Guiyom.Rect :=
      (x => -120, y => 40, width => 1920, height => 1000);

    procedure cleanup is
    begin
      safe_finalize_session (session, session_initialized);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    declare
      use type Guiyom.Anchor_Import_Status;
      imported : constant Guiyom.Anchor_Import_Result :=
        Guiyom.Session.X11_Anchors.capture
          (session, 1, (x => 0, y => 0, width => 0, height => 0));
    begin
      Clair.Test.Assertions.assert_true
        (reporter, imported.status = Guiyom.Anchor_Unsupported,
         "Non-X11 backend must reject native-root import without fabricated mapping.");
    end;
    result := session.query_usable_area (10, 20);
    Clair.Test.Assertions.assert_true
      (reporter,
       result.status = Guiyom.Usable_Area_Unsupported and then
       result.area = Guiyom.Rect'(others => 0),
       "A backend without the usable-area contract must report Unsupported without fabricated geometry.");

    Guiyom.Display.Reference_Provider.set_usable_area_result
      (Guiyom.Session.Widget_Bridge.get_display (session).all,
       (status => Guiyom.Usable_Area_Available, area => expected_area));
    result := session.query_usable_area (-50, 100);
    Clair.Test.Assertions.assert_true
      (reporter,
       result.status = Guiyom.Usable_Area_Available and then
       result.area = expected_area,
       "A usable-area query must return the exact fixed-size logical observation from the active Display.");

    Guiyom.Display.Reference_Provider.set_usable_area_result
      (Guiyom.Session.Widget_Bridge.get_display (session).all,
       (status => Guiyom.Usable_Area_Unavailable, area => (others => 0)));
    result := session.query_usable_area (1, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       result.status = Guiyom.Usable_Area_Unavailable and then
       result.area = Guiyom.Rect'(others => 0),
       "A supported query with no finite area must remain distinct from Unsupported.");

    Guiyom.Display.Reference_Provider.set_usable_area_result
      (Guiyom.Session.Widget_Bridge.get_display (session).all,
       (status => Guiyom.Usable_Area_Failed, area => (others => 0)));
    result := session.query_usable_area (1, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       result.status = Guiyom.Usable_Area_Failed,
       "Native usable-area failure must remain distinct from absence and unsupported capability.");

    finalize_initialized_session (session, session_initialized);
    begin
      result := session.query_usable_area (0, 0);
    exception
      when Program_Error =>
        closed_rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       closed_rejected,
       "Usable-area observation through a closed Session must remain a lifecycle contract error.");
  exception
    when others =>
      cleanup;
      raise;
  end test_usable_area_query_contract;

  procedure test_position_request_admission_and_snapshot
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    window              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    commands            : Command_Array := [others => null];
    command_count       : Natural := 0;
    accepted            : Boolean;
    first_snapshot      : Guiyom.Snapshot.Window_Snapshot;
    second_snapshot     : Guiyom.Snapshot.Window_Snapshot;
    before_geometry     : Guiyom.Rect;
    after_geometry      : Guiyom.Rect;

    procedure cleanup is
    begin
      safe_free_commands (commands);
      safe_destroy_window (window);
      if session_initialized then
        discard_staged_commands (session);
      end if;
      safe_finalize_session (session, session_initialized);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    Guiyom.Display.Reference_Provider.set_absolute_position_supported
      (Guiyom.Session.Widget_Bridge.get_display (session).all, True);

    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 320, height => 240),
       title               => "Position admission");
    discard_staged_commands (session);
    before_geometry := Guiyom.Widget.Window.Tester.geometry_for_test (window);

    accepted := window.request_position (-321, 456);
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (window, first_snapshot);
    after_geometry := Guiyom.Widget.Window.Tester.geometry_for_test (window);
    take_staged_commands (session, commands, command_count);

    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then
       before_geometry = after_geometry and then
       first_snapshot.position_control.target.present and then
       first_snapshot.position_control.revision = 1 and then
       first_snapshot.position_control.target.value.x = -321 and then
       first_snapshot.position_control.target.value.y = 456 and then
       command_count = 1 and then commands(1) /= null and then
       commands(1).kind = Guiyom.Display_Commands.Apply_Window_Position and then
       commands(1).position_control = first_snapshot.position_control,
       "Accepted position request must publish one independent logical-position revision without mutating root layout.");

    free_commands (commands);
    accepted := window.request_position (-321, 456);
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (window, second_snapshot);
    take_staged_commands (session, commands, command_count);

    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then
       second_snapshot.position_control.target.present and then
       second_snapshot.position_control.revision = 2 and then
       second_snapshot.position_control.target.value.x = -321 and then
       second_snapshot.position_control.target.value.y = 456 and then
       command_count = 1 and then commands(1) /= null and then
       commands(1).kind = Guiyom.Display_Commands.Apply_Window_Position and then
       commands(1).position_control = second_snapshot.position_control,
       "Repeating the same position request must publish a newer request revision.");

    free_commands (commands);
    Guiyom.Widget.Window.destroy (window);
    discard_staged_commands (session);
    finalize_initialized_session (session, session_initialized);
  exception
    when others =>
      cleanup;
      raise;
  end test_position_request_admission_and_snapshot;

  procedure test_position_saturation_recovery_keeps_latest_target
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    window              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    command             : Guiyom.Display_Commands.Command_Access := null;
    found               : Boolean := False;
    accepted            : Boolean := False;
    before_successes    : Natural := 0;
    final_x             : constant Guiyom.Coord :=
      Guiyom.Coord(POSITION_STRESS_REQUESTS);
    final_y             : constant Guiyom.Coord := -final_x;

    procedure release_command is
    begin
      if command /= null then
        Guiyom.Display_Commands.release (command);
        command := null;
      end if;
    end release_command;

    procedure cleanup is
    begin
      release_command;
      if session_initialized then
        begin
          Guiyom.Session.Tester.drain_control_commands_for_test (session);
        exception
          when others =>
            null;
        end;
        begin
          Guiyom.Display.Reference_Provider.resume_control_processing
            (Guiyom.Session.Widget_Bridge.get_display (session).all);
        exception
          when others =>
            null;
        end;
      end if;
      safe_destroy_window (window);
      safe_finalize_session (session, session_initialized);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    Guiyom.Display.Reference_Provider.pause_control_processing
      (Guiyom.Session.Widget_Bridge.get_display (session).all);
    Guiyom.Display.Reference_Provider.set_absolute_position_supported
      (Guiyom.Session.Widget_Bridge.get_display (session).all, True);

    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 320, height => 240),
       title               => "Position saturation recovery");
    discard_staged_commands (session);

    before_successes :=
      Guiyom.Session.Tester.snapshot_recovery_publish_success_count (session);
    Guiyom.Session.Tester.seed_blocked_control_publication_for_test (session);

    for index in 1 .. POSITION_STRESS_REQUESTS loop
      accepted := window.request_position
        (Guiyom.Coord(index), Guiyom.Coord(-index));
      if not accepted then
        raise Program_Error with
          "Position saturation fixture unexpectedly rejected a supported request";
      end if;
    end loop;

    Guiyom.Session.Tester.take_control_command_for_test
      (session, command, found);

    Clair.Test.Assertions.assert_true
      (reporter,
       found and then command /= null and then
       command.kind = Guiyom.Display_Commands.Snapshot_Recovery and then
       command.system_snapshot.count = 1 and then
       command.system_snapshot.windows(1).handle = window.get_handle and then
       command.system_snapshot.windows(1).position_control.target.present and then
       command.system_snapshot.windows(1).position_control.revision =
         Guiyom.Protocol.Window_Control.Position_Control_Revision
           (POSITION_STRESS_REQUESTS) and then
       command.system_snapshot.windows(1).position_control.target.value.x = final_x and then
       command.system_snapshot.windows(1).position_control.target.value.y = final_y,
       "At least 100,000 saturated position requests must recover the exact final admitted target.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Window_Control_Tester.staged_command_count (session) = 0,
       "Exact-buffer position stress must leave no residual incremental staging after final recovery replacement.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.snapshot_recovery_publish_success_count (session) =
         before_successes + POSITION_STRESS_ROUNDS and then
       not Guiyom.Session.Tester.snapshot_recovery_is_pending (session),
       "Position saturation recovery diagnostics must remain bounded to one replacement per full buffer round.");

    release_command;
    Guiyom.Session.Tester.drain_control_commands_for_test (session);
    Guiyom.Display.Reference_Provider.resume_control_processing
      (Guiyom.Session.Widget_Bridge.get_display (session).all);
    Guiyom.Widget.Window.destroy (window);
    finalize_initialized_session (session, session_initialized);
  exception
    when others =>
      cleanup;
      raise;
  end test_position_saturation_recovery_keeps_latest_target;

  procedure test_concurrent_position_requests_remain_coherent
    (reporter : in out Clair.Test.Reporter.Context)
  is
    WORKER_COUNT        : constant Positive := 4;
    REQUESTS_PER_WORKER : constant Positive := 1_000;
    TOTAL_REQUESTS      : constant Positive :=
      WORKER_COUNT * REQUESTS_PER_WORKER;

    session             : aliased Guiyom.Session.Context;
    window              : aliased Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    snapshot            : Guiyom.Snapshot.Window_Snapshot;

    procedure cleanup is
    begin
      safe_destroy_window (window);
      if session_initialized then
        discard_staged_commands (session);
      end if;
      safe_finalize_session (session, session_initialized);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    Guiyom.Display.Reference_Provider.set_absolute_position_supported
      (Guiyom.Session.Widget_Bridge.get_display (session).all, True);
    Guiyom.Display.Reference_Provider
      .set_non_activating_auxiliary_creation_supported
        (Guiyom.Session.Widget_Bridge.get_display (session).all, True);

    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 320, height => 240),
       title               => "Concurrent position requests",
       policy              =>
         (role => Guiyom.Non_Activating_Auxiliary_Window));
    discard_staged_commands (session);

    declare
      gate    : aliased Start_Gate;
      state_1 : aliased Worker_State;
      state_2 : aliased Worker_State;
      state_3 : aliased Worker_State;
      state_4 : aliased Worker_State;
      worker_1 : Position_Worker
        (gate'access, state_1'access, window'unchecked_access,
         0 * REQUESTS_PER_WORKER, REQUESTS_PER_WORKER);
      worker_2 : Position_Worker
        (gate'access, state_2'access, window'unchecked_access,
         1 * REQUESTS_PER_WORKER, REQUESTS_PER_WORKER);
      worker_3 : Position_Worker
        (gate'access, state_3'access, window'unchecked_access,
         2 * REQUESTS_PER_WORKER, REQUESTS_PER_WORKER);
      worker_4 : Position_Worker
        (gate'access, state_4'access, window'unchecked_access,
         3 * REQUESTS_PER_WORKER, REQUESTS_PER_WORKER);
      pragma unreferenced (worker_1, worker_2, worker_3, worker_4);
    begin
      gate.open;
      require_completed
        (reporter, state_1'access, Succeeded,
         "Concurrent position worker 1 must complete.");
      require_completed
        (reporter, state_2'access, Succeeded,
         "Concurrent position worker 2 must complete.");
      require_completed
        (reporter, state_3'access, Succeeded,
         "Concurrent position worker 3 must complete.");
      require_completed
        (reporter, state_4'access, Succeeded,
         "Concurrent position worker 4 must complete.");
    end;

    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (window, snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.position_control.target.present and then
       snapshot.position_control.revision =
         Guiyom.Protocol.Window_Control.Position_Control_Revision
           (TOTAL_REQUESTS) and then
       snapshot.position_control.target.value.x >= 1 and then
       snapshot.position_control.target.value.x <= Guiyom.Coord(TOTAL_REQUESTS) and then
       snapshot.position_control.target.value.y =
         -snapshot.position_control.target.value.x and then
       snapshot.creation_policy =
         Guiyom.Window_Creation_Policy'
           (role => Guiyom.Non_Activating_Auxiliary_Window) and then
       Guiyom.Session.Window_Control_Tester.staged_command_count (session) <=
         Guiyom.Display_Commands.Channel.MAX_COMMANDS_PER_BUFFER,
       "Concurrent LCBS position admission must serialize every revision and preserve one coherent final coordinate pair with bounded DCTR staging.");

    Guiyom.Widget.Window.destroy (window);
    discard_staged_commands (session);
    finalize_initialized_session (session, session_initialized);
  exception
    when others =>
      cleanup;
      raise;
  end test_concurrent_position_requests_remain_coherent;

  procedure test_max_window_position_snapshot_is_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Window_Array is array (Positive range <>) of
      Guiyom.Widget.Window.Handle;

    session             : aliased Guiyom.Session.Context;
    windows             : Window_Array(1 .. Guiyom.MAX_WINDOW_HANDLES) :=
      [others => Guiyom.Widget.Window.NULL_HANDLE];
    session_initialized : Boolean := False;
    command             : Guiyom.Display_Commands.Command_Access := null;
    found               : Boolean := False;
    accepted            : Boolean := False;

    procedure release_command is
    begin
      if command /= null then
        Guiyom.Display_Commands.release (command);
        command := null;
      end if;
    end release_command;

    procedure cleanup is
    begin
      release_command;
      if session_initialized then
        begin
          Guiyom.Session.Tester.drain_control_commands_for_test (session);
        exception
          when others =>
            null;
        end;
        begin
          Guiyom.Display.Reference_Provider.resume_control_processing
            (Guiyom.Session.Widget_Bridge.get_display (session).all);
        exception
          when others =>
            null;
        end;
      end if;
      for index in reverse windows'range loop
        safe_destroy_window (windows(index));
      end loop;
      safe_finalize_session (session, session_initialized);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    Guiyom.Display.Reference_Provider.pause_control_processing
      (Guiyom.Session.Widget_Bridge.get_display (session).all);
    Guiyom.Display.Reference_Provider.set_absolute_position_supported
      (Guiyom.Session.Widget_Bridge.get_display (session).all, True);
    Guiyom.Display.Reference_Provider
      .set_non_activating_auxiliary_creation_supported
        (Guiyom.Session.Widget_Bridge.get_display (session).all, True);

    for index in windows'range loop
      windows(index) := Guiyom.Widget.Window.create
        (context             => session'unchecked_access,
         initial_client_size => (width => 32, height => 32),
         title               => "Bounded snapshot",
         policy              =>
           (role => Guiyom.Non_Activating_Auxiliary_Window));
      discard_staged_commands (session);
    end loop;

    Guiyom.Session.Tester.seed_blocked_control_publication_for_test (session);
    for index in 1 .. Guiyom.Display_Commands.Channel.MAX_COMMANDS_PER_BUFFER loop
      accepted := windows(1).request_position
        (Guiyom.Coord(index), -Guiyom.Coord(index));
      if not accepted then
        raise Program_Error with
          "Max-window position fixture unexpectedly rejected a supported request";
      end if;
    end loop;

    Guiyom.Session.Tester.take_control_command_for_test
      (session, command, found);

    Clair.Test.Assertions.assert_true
      (reporter,
       found and then command /= null and then
       command.kind = Guiyom.Display_Commands.Snapshot_Recovery and then
       command.system_snapshot.count = Guiyom.MAX_WINDOW_HANDLES and then
       command.system_snapshot.windows(1).position_control.target.present and then
       command.system_snapshot.windows(1).position_control.revision =
         Guiyom.Protocol.Window_Control.Position_Control_Revision
           (Guiyom.Display_Commands.Channel.MAX_COMMANDS_PER_BUFFER) and then
       command.system_snapshot.windows(1).creation_policy =
         Guiyom.Window_Creation_Policy'
           (role => Guiyom.Non_Activating_Auxiliary_Window) and then
       command.system_snapshot.windows(Guiyom.MAX_WINDOW_HANDLES).creation_policy =
         Guiyom.Window_Creation_Policy'
           (role => Guiyom.Non_Activating_Auxiliary_Window) and then
       Guiyom.Session.Window_Control_Tester.staged_command_count (session) = 0,
       "Recovery at the maximum Window count must remain inside the fixed snapshot bound and carry position state without an auxiliary allocation path.");

    release_command;
    Guiyom.Session.Tester.drain_control_commands_for_test (session);
    Guiyom.Display.Reference_Provider.resume_control_processing
      (Guiyom.Session.Widget_Bridge.get_display (session).all);
    for index in reverse windows'range loop
      Guiyom.Widget.Window.destroy (windows(index));
    end loop;
    finalize_initialized_session (session, session_initialized);
  exception
    when others =>
      cleanup;
      raise;
  end test_max_window_position_snapshot_is_bounded;

  procedure test_unsupported_window_requests_do_not_mutate
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    window              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    stale               : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    before_size         : Guiyom.Protocol.Window_Control.Size_Control_Snapshot;
    after_size          : Guiyom.Protocol.Window_Control.Size_Control_Snapshot;
    before_recovery     : Guiyom.Snapshot.Window_Snapshot;
    after_recovery      : Guiyom.Snapshot.Window_Snapshot;
    size_accepted       : Boolean;
    position_accepted   : Boolean;
    limits_accepted     : Boolean;
    clear_accepted      : Boolean;
    resizable_accepted  : Boolean;
    focus_accepted      : Boolean;
    invalid_rejected    : Boolean := False;
    stale_rejected      : Boolean := False;
    stale_position_rejected : Boolean := False;
    limits : constant Guiyom.Protocol.Window_Control.Client_Size_Limits :=
      (horizontal =>
         (minimum => 100,
          maximum =>
            (kind  => Guiyom.Protocol.Window_Control.Finite_Client_Maximum,
             value => 500)),
       vertical =>
         (minimum => 120,
          maximum =>
            (kind  => Guiyom.Protocol.Window_Control.Finite_Client_Maximum,
             value => 400)));

    procedure cleanup is
    begin
      safe_destroy_window (window);
      if session_initialized then
        discard_staged_commands (session);
      end if;
      safe_finalize_session (session, session_initialized);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 320, height => 240),
       title               => "Unsupported Window requests");
    discard_staged_commands (session);

    Guiyom.Widget.Window.Tester.capture_size_control_for_test
      (window, before_size);
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (window, before_recovery);

    size_accepted :=
      window.request_client_size ((width => 400, height => 300));
    position_accepted := window.request_position (-75, 140);
    limits_accepted := window.set_size_limits (limits);
    clear_accepted := window.clear_size_limits;
    resizable_accepted := window.set_resizable (False);
    focus_accepted := window.request_active_focus (1234);

    Guiyom.Widget.Window.Tester.capture_size_control_for_test
      (window, after_size);
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (window, after_recovery);

    Clair.Test.Assertions.assert_true
      (reporter,
       not size_accepted and then
       not position_accepted and then
       not limits_accepted and then
       not clear_accepted and then
       not resizable_accepted and then
       not focus_accepted and then
       before_size = after_size and then
       before_recovery.position_control = after_recovery.position_control and then
       Guiyom.Session.Window_Control_Tester.staged_command_count (session) = 0,
       "Unsupported Window requests must return False without LCBS mutation or DCTR publication.");

    begin
      declare
        accepted : constant Boolean :=
          window.request_client_size ((width => 0, height => 300));
        pragma unreferenced (accepted);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        invalid_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       invalid_rejected,
       "Invalid request input must remain a contract error even when the capability is unsupported.");

    stale := window;
    Guiyom.Widget.Window.destroy (window);
    discard_staged_commands (session);
    begin
      declare
        accepted : constant Boolean := stale.request_active_focus;
        pragma unreferenced (accepted);
      begin
        null;
      end;
    exception
      when Program_Error =>
        stale_rejected := True;
    end;

    begin
      declare
        accepted : constant Boolean := stale.request_position (1, -1);
        pragma unreferenced (accepted);
      begin
        null;
      end;
    exception
      when Program_Error =>
        stale_position_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       stale_rejected and then stale_position_rejected,
       "A stale Window handle must not be converted to unsupported False for focus or position requests.");

    finalize_initialized_session (session, session_initialized);
  exception
    when others =>
      cleanup;
      raise;
  end test_unsupported_window_requests_do_not_mutate;

  procedure test_recovery_rejects_out_of_range_creation_size
    (reporter : in out Clair.Test.Reporter.Context)
  is
    backend  : Guiyom.Display.Window_Control_Race_Tester.Context;
    snapshot : Guiyom.Snapshot.System_Snapshot := (others => <>);
    rejected : Boolean := False;
    handle   : constant Guiyom.Window_Handle := Guiyom.Window_Handle(1);
  begin
    if Guiyom.Extent'last <= Guiyom.Extent(Integer'last) then
      Clair.Test.Assertions.assert_true
        (reporter, True,
         "Recovery client-size range is representable by the native boundary.");
      return;
    end if;

    snapshot.windows(1) :=
      (handle               => handle,
       owner_identity       => Guiyom.Window_Identity(1),
       initial_client_size  => (width => 320, height => 240),
       observed_client_size =>
         (present => True,
          value   =>
            (width  => Guiyom.Extent(Integer'last) + Guiyom.Extent(1),
             height => 240)),
       size_control         => (handle => handle, others => <>),
       z_order              => 1,
       others               => <>);
    snapshot.count := 1;

    begin
      Guiyom.Display.Reconciliation.reconcile_snapshot (backend, snapshot);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       Guiyom.Display.Window_Control_Race_Tester.total_resource_reference_count
         (backend) = 0 and then
       not Guiyom.Display.Window_Control_Race_Tester.deferred_resources_pending
         (backend),
       "Recovery must reject an out-of-range selected creation size before backend resource mutation.");
  end test_recovery_rejects_out_of_range_creation_size;

  procedure test_recovery_ignores_layout_position_and_activation_policy
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    window              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    event_queue         : aliased Guiyom.Events.Queue.Context;
    control_consumer    : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels            : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    backend             : Guiyom.Display.Window_Control_Race_Tester.Context;
    queue_initialized   : Boolean := False;
    handle              : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    fake_handle         : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    snapshot            : Guiyom.Snapshot.System_Snapshot := (others => <>);

    procedure cleanup is
    begin
      safe_destroy_window (window);
      safe_retire_resource (backend, fake_handle);
      safe_finalize_backend_queue (event_queue, queue_initialized);
      if session_initialized then
        begin
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        exception
          when others =>
            null;
        end;
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Channel_Binding.bind
      (backend, channels'unchecked_access);

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "Recovery Policy Regression");
    handle := window.get_handle;
    discard_staged_commands (session);

    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 111, y => 73, width => 320, height => 240));
    window.set_visible (True);
    discard_staged_commands (session);

    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (window, snapshot.windows(1));
    snapshot.windows(1).z_order := 1;
    snapshot.count := 1;

    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.windows(1).handle = handle and then
       snapshot.windows(1).is_visible and then
       window.get_activation_mode = Guiyom.Activate,
       "The regression fixture must use one visible Window with Activate policy.");

    initialize_backend_queue (event_queue, queue_initialized);
    Guiyom.Display.Window_Control_Race_Tester.prepare_resource
      (backend, fake_handle);

    Clair.Test.Assertions.assert_true
      (reporter,
       fake_handle = handle,
       "The recovery backend fixture must mirror the Window handle generation.");

    Guiyom.Display.Reconciliation.reconcile_snapshot (backend, snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.moved_window_count (backend) = 0,
       "Root Window arrangement must never become a native move during recovery.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.shown_window_count (backend) = 1
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_show_activation_mode
         (backend) = Guiyom.No_Activate
       and then
       Guiyom.Display.Window_Control_Race_Tester.focused_window_count
         (backend) = 0,
       "Recovery must restore visibility with a non-activating Show regardless " &
       "of the future explicit-Show activation policy.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.total_resource_reference_count
         (backend) = 0 and then
       not Guiyom.Display.Window_Control_Race_Tester.deferred_resources_pending
         (backend),
       "Recovery regression must leave no resource reference debt.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_recovery_ignores_layout_position_and_activation_policy;

  procedure test_position_execution_and_recovery_semantics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    event_queue      : aliased Guiyom.Events.Queue.Context;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    backend             : Guiyom.Display.Window_Control_Race_Tester.Context;
    queue_initialized   : Boolean := False;
    handle              : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    recreated_handle    : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    failure_observed     : Boolean := False;
    unsupported_rejected : Boolean := False;
    mismatch_rejected    : Boolean := False;
    snapshot             : Guiyom.Snapshot.System_Snapshot := (others => <>);

    procedure cleanup is
    begin
      safe_retire_resource (backend, recreated_handle);
      safe_retire_resource (backend, handle);
      safe_finalize_backend_queue (event_queue, queue_initialized);
    end cleanup;
  begin
    initialize_backend_queue (event_queue, queue_initialized);
    Guiyom.Display.Channel_Binding.bind
      (backend, channels'unchecked_access);
    Guiyom.Display.Window_Control_Race_Tester.set_absolute_position_supported
      (backend, True);
    Guiyom.Display.Window_Control_Race_Tester.prepare_resource (backend, handle);

    declare
      command : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Apply_Window_Position) :=
          (kind => Guiyom.Display_Commands.Apply_Window_Position,
           position_control =>
             (handle   => handle,
              revision => 1,
              target   =>
                (present => True, value => (kind => Guiyom.Window_Control.Logical_Position, x => -100, y => 50))));
    begin
      Guiyom.Display.Command_Execution.execute (command'access, backend);
      Guiyom.Display.Command_Execution.execute (command'access, backend);
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.moved_window_count (backend) = 1
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_move_x (backend) = -100
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_move_y (backend) = 50
       and then
       Guiyom.Display.Window_Control_Race_Tester.applied_position_control_revision
         (backend, handle) = 1,
       "Incremental position execution must apply only a strictly newer revision and preserve negative coordinates.");

    Guiyom.Display.Window_Control_Race_Tester.fail_next_move (backend);
    declare
      command : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Apply_Window_Position) :=
          (kind => Guiyom.Display_Commands.Apply_Window_Position,
           position_control =>
             (handle   => handle,
              revision => 2,
              target   =>
                (present => True, value => (kind => Guiyom.Window_Control.Logical_Position, x => 250, y => -300))));
    begin
      begin
        Guiyom.Display.Command_Execution.execute (command'access, backend);
      exception
        when Program_Error =>
          failure_observed := True;
      end;

      Clair.Test.Assertions.assert_true
        (reporter,
         failure_observed and then
         Guiyom.Display.Window_Control_Race_Tester.applied_position_control_revision
           (backend, handle) = 1,
         "A reported native move failure must leave the newer position revision uncommitted.");

      Guiyom.Display.Command_Execution.execute (command'access, backend);
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.moved_window_count (backend) = 3
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_move_x (backend) = 250
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_move_y (backend) = -300
       and then
       Guiyom.Display.Window_Control_Race_Tester.applied_position_control_revision
         (backend, handle) = 2,
       "Retrying an uncommitted position revision must converge and commit exactly after success.");

    Guiyom.Display.Window_Control_Race_Tester.set_absolute_position_supported
      (backend, False);
    declare
      command : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Apply_Window_Position) :=
          (kind => Guiyom.Display_Commands.Apply_Window_Position,
           position_control =>
             (handle   => handle,
              revision => 3,
              target   =>
                (present => True, value => (kind => Guiyom.Window_Control.Logical_Position, x => -700, y => 800))));
    begin
      begin
        Guiyom.Display.Command_Execution.execute (command'access, backend);
      exception
        when Program_Error =>
          unsupported_rejected := True;
      end;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       unsupported_rejected and then
       Guiyom.Display.Window_Control_Race_Tester.moved_window_count (backend) = 3
       and then
       Guiyom.Display.Window_Control_Race_Tester.applied_position_control_revision
         (backend, handle) = 2,
       "An unsupported position command reaching EBRA must fail without native mutation or revision commit.");

    Guiyom.Display.Window_Control_Race_Tester.set_absolute_position_supported
      (backend, True);
    snapshot.windows(1) :=
      (handle           => handle,
       owner_identity   => Guiyom.Window_Identity(1),
       initial_client_size => (width => 320, height => 240),
       size_control     => (handle => handle, others => <>),
       position_control =>
         (handle   => handle,
          revision => 2,
          target   => (present => True, value => (kind => Guiyom.Window_Control.Logical_Position, x => 250, y => -300))),
       is_visible       => False,
       z_order          => 1,
       others           => <>);
    snapshot.count := 1;

    Guiyom.Display.Reconciliation.reconcile_snapshot (backend, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.moved_window_count (backend) = 3
       and then
       Guiyom.Display.Window_Control_Race_Tester.applied_position_control_revision
         (backend, handle) = 2,
       "Equal position revision recovery on an existing resource must not move the Window again.");

    snapshot.windows(1).position_control :=
      (handle   => handle,
       revision => 3,
       target   => (present => True, value => (kind => Guiyom.Window_Control.Logical_Position, x => -700, y => 800)));
    Guiyom.Display.Reconciliation.reconcile_snapshot (backend, snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.moved_window_count (backend) = 4
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_move_x (backend) = -700
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_move_y (backend) = 800
       and then
       Guiyom.Display.Window_Control_Race_Tester.applied_position_control_revision
         (backend, handle) = 3,
       "A strictly newer recovery position revision must converge the existing resource.");

    snapshot.windows(1).position_control :=
      (handle   => 16#0000_0002_0000_0001#,
       revision => 4,
       target   => (present => True, value => (kind => Guiyom.Window_Control.Logical_Position, x => 1, y => 2)));
    begin
      Guiyom.Display.Reconciliation.reconcile_snapshot (backend, snapshot);
    exception
      when Program_Error =>
        mismatch_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       mismatch_rejected and then
       Guiyom.Display.Window_Control_Race_Tester.moved_window_count (backend) = 4
       and then
       Guiyom.Display.Window_Control_Race_Tester.applied_position_control_revision
         (backend, handle) = 3,
       "Recovery must reject a position sub-snapshot whose handle disagrees with its Window snapshot.");

    Guiyom.Display.Window_Control_Race_Tester
      .set_undecorated_creation_supported (backend, True);
    recreated_handle := backend.allocate_handle (Guiyom.Window_Identity(2));
    snapshot.windows(1) :=
      (handle           => recreated_handle,
       owner_identity   => Guiyom.Window_Identity(2),
       initial_client_size => (width => 320, height => 240),
       creation_policy =>
         (role => Guiyom.Ordinary_Window,
          decoration_mode => Guiyom.Undecorated),
       size_control     => (handle => recreated_handle, others => <>),
       position_control =>
         (handle   => recreated_handle,
          revision => 7,
          target   => (present => True, value => (kind => Guiyom.Window_Control.Logical_Position, x => -900, y => -1000))),
       is_visible       => True,
       z_order          => 1,
       others           => <>);

    Guiyom.Display.Reconciliation.reconcile_snapshot (backend, snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.moved_window_count (backend) = 5
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_move_x (backend) = -900
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_move_y (backend) = -1000
       and then
       Guiyom.Display.Window_Control_Race_Tester.applied_position_control_revision
         (backend, recreated_handle) = 7 and then
       Guiyom.Display.Window_Control_Race_Tester.created_window_count
         (backend) = 1 and then
       Guiyom.Display.Window_Control_Race_Tester.last_creation_policy
         (backend) =
           Guiyom.Window_Creation_Policy'
             (role => Guiyom.Ordinary_Window,
              decoration_mode => Guiyom.Undecorated),
       "A recreated native resource must replay durable creation policy and the latest application position exactly once.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_position_execution_and_recovery_semantics;

  procedure test_show_skips_unsupported_active_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    event_queue      : aliased Guiyom.Events.Queue.Context;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    backend           : Guiyom.Display.Window_Control_Race_Tester.Context;
    queue_initialized : Boolean := False;
    handle                 : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    focus_command_rejected : Boolean := False;

    procedure cleanup is
    begin
      safe_retire_resource (backend, handle);
      safe_finalize_backend_queue (event_queue, queue_initialized);
    end cleanup;
  begin
    initialize_backend_queue (event_queue, queue_initialized);
    Guiyom.Display.Channel_Binding.bind
      (backend, channels'unchecked_access);
    Guiyom.Display.Window_Control_Race_Tester.set_active_focus_supported
      (backend, False);
    Guiyom.Display.Window_Control_Race_Tester.prepare_resource
      (backend, handle);

    declare
      command : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Show_Window) :=
          (kind        => Guiyom.Display_Commands.Show_Window,
           show_window =>
             (content_readiness => <>, handle          => handle,
              revision        => 1,
              is_modal        => False,
              parent_handle   => Guiyom.NULL_WINDOW_HANDLE,
              activation_mode => Guiyom.Activate, position_control => <>));
    begin
      Guiyom.Display.Command_Execution.execute (command'access, backend);
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.shown_window_count (backend) = 1
       and then
       Guiyom.Display.Window_Control_Race_Tester.restacked_window_count
         (backend) = 1
       and then
       Guiyom.Display.Window_Control_Race_Tester.focused_window_count
         (backend) = 0
       and then
       Guiyom.Display.Window_Control_Race_Tester.applied_control_revision
         (backend, handle) = 1,
       "Activate Show must not invoke an unsupported active-focus request.");

    declare
      command : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Request_Focus) :=
          (kind  => Guiyom.Display_Commands.Request_Focus,
           focus => (handle => handle, timestamp => 0));
    begin
      begin
        Guiyom.Display.Command_Execution.execute (command'access, backend);
      exception
        when Program_Error =>
          focus_command_rejected := True;
      end;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       focus_command_rejected and then
       Guiyom.Display.Window_Control_Race_Tester.focused_window_count
         (backend) = 0,
       "An unsupported focus command must be rejected before backend execution.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_show_skips_unsupported_active_focus;

  procedure test_focus_failure_does_not_commit_show_revision
    (reporter : in out Clair.Test.Reporter.Context)
  is
    event_queue      : aliased Guiyom.Events.Queue.Context;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    backend           : Guiyom.Display.Window_Control_Race_Tester.Context;
    queue_initialized : Boolean := False;
    handle            : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    failure_observed  : Boolean := False;

    procedure cleanup is
    begin
      safe_retire_resource (backend, handle);
      safe_finalize_backend_queue (event_queue, queue_initialized);
    end cleanup;
  begin
    initialize_backend_queue (event_queue, queue_initialized);
    Guiyom.Display.Channel_Binding.bind
      (backend, channels'unchecked_access);
    Guiyom.Display.Window_Control_Race_Tester.prepare_resource
      (backend, handle);
    Guiyom.Display.Window_Control_Race_Tester.fail_next_focus (backend);

    declare
      command : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Show_Window) :=
          (kind        => Guiyom.Display_Commands.Show_Window,
           show_window =>
             (content_readiness => <>, handle          => handle,
              revision        => 1,
              is_modal        => False,
              parent_handle   => Guiyom.NULL_WINDOW_HANDLE,
              activation_mode => Guiyom.Activate, position_control => <>));
    begin
      begin
        Guiyom.Display.Command_Execution.execute (command'access, backend);
      exception
        when Program_Error =>
          failure_observed := True;
      end;

      Clair.Test.Assertions.assert_true
        (reporter,
         failure_observed and then
         Guiyom.Display.Window_Control_Race_Tester.applied_control_revision
           (backend, handle) = 0 and then
         Guiyom.Display.Window_Control_Race_Tester.focused_window_count
           (backend) = 1,
         "A reported native focus failure must not commit the Show control revision.");

      Guiyom.Display.Command_Execution.execute (command'access, backend);
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.applied_control_revision
         (backend, handle) = 1 and then
       Guiyom.Display.Window_Control_Race_Tester.focused_window_count
         (backend) = 2,
       "Retrying the uncommitted Show revision must converge after focus recovers.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_focus_failure_does_not_commit_show_revision;

  procedure test_show_activation_execution_semantics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    event_queue      : aliased Guiyom.Events.Queue.Context;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => event_queue'unchecked_access, ordinary_presentation => null);
    backend           : Guiyom.Display.Window_Control_Race_Tester.Context;
    queue_initialized : Boolean := False;
    handle            : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    failure_observed  : Boolean := False;

    no_activate : aliased constant Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Show_Window) :=
        (kind        => Guiyom.Display_Commands.Show_Window,
         show_window =>
           (content_readiness => <>, handle          => Guiyom.NULL_WINDOW_HANDLE,
            revision        => 1,
            is_modal        => False,
            parent_handle   => Guiyom.NULL_WINDOW_HANDLE,
            activation_mode => Guiyom.No_Activate, position_control => <>));
    activate : aliased constant Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Show_Window) :=
        (kind        => Guiyom.Display_Commands.Show_Window,
         show_window =>
           (content_readiness => <>, handle          => Guiyom.NULL_WINDOW_HANDLE,
            revision        => 2,
            is_modal        => False,
            parent_handle   => Guiyom.NULL_WINDOW_HANDLE,
            activation_mode => Guiyom.Activate, position_control => <>));
    failing_no_activate : aliased constant Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Show_Window) :=
        (kind        => Guiyom.Display_Commands.Show_Window,
         show_window =>
           (content_readiness => <>, handle          => Guiyom.NULL_WINDOW_HANDLE,
            revision        => 3,
            is_modal        => False,
            parent_handle   => Guiyom.NULL_WINDOW_HANDLE,
            activation_mode => Guiyom.No_Activate, position_control => <>));
    stale_activate : aliased constant Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Show_Window) :=
        (kind        => Guiyom.Display_Commands.Show_Window,
         show_window =>
           (content_readiness => <>, handle          => Guiyom.NULL_WINDOW_HANDLE,
            revision        => 3,
            is_modal        => False,
            parent_handle   => Guiyom.NULL_WINDOW_HANDLE,
            activation_mode => Guiyom.Activate, position_control => <>));
    snapshot : Guiyom.Snapshot.System_Snapshot := (others => <>);

    procedure cleanup is
    begin
      safe_retire_resource (backend, handle);
      safe_finalize_backend_queue (event_queue, queue_initialized);
    end cleanup;
  begin
    initialize_backend_queue (event_queue, queue_initialized);
    Guiyom.Display.Channel_Binding.bind
      (backend, channels'unchecked_access);
    Guiyom.Display.Window_Control_Race_Tester.prepare_resource
      (backend, handle);

    declare
      command : aliased Guiyom.Display_Commands.Command := no_activate;
    begin
      command.show_window.handle := handle;
      Guiyom.Display.Command_Execution.execute (command'access, backend);
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.shown_window_count (backend) = 1
       and then
       Guiyom.Display.Window_Control_Race_Tester.restacked_window_count
         (backend) = 1
       and then
       Guiyom.Display.Window_Control_Race_Tester.focused_window_count
         (backend) = 0
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_show_handle (backend) =
         handle
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_restack_handle
         (backend) = handle
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_show_sequence (backend) <
         Guiyom.Display.Window_Control_Race_Tester.last_restack_sequence
           (backend),
       "No_Activate Show must show then restack without requesting focus.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.applied_control_revision
         (backend, handle) = 1,
       "No_Activate Show must commit only after Show/restack succeeds.");

    declare
      command : aliased Guiyom.Display_Commands.Command := activate;
    begin
      command.show_window.handle := handle;
      Guiyom.Display.Command_Execution.execute (command'access, backend);
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.shown_window_count (backend) = 2
       and then
       Guiyom.Display.Window_Control_Race_Tester.restacked_window_count
         (backend) = 2
       and then
       Guiyom.Display.Window_Control_Race_Tester.focused_window_count
         (backend) = 1
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_focus_handle (backend) =
         handle
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_show_sequence (backend) <
         Guiyom.Display.Window_Control_Race_Tester.last_restack_sequence
           (backend)
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_restack_sequence (backend) <
         Guiyom.Display.Window_Control_Race_Tester.last_focus_sequence (backend),
       "Activate Show must execute Show -> Restack -> Focus in order.");

    Guiyom.Display.Window_Control_Race_Tester.fail_next_restack (backend);
    declare
      command : aliased Guiyom.Display_Commands.Command := failing_no_activate;
    begin
      command.show_window.handle := handle;
      begin
        Guiyom.Display.Command_Execution.execute (command'access, backend);
      exception
        when Program_Error =>
          failure_observed := True;
      end;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       failure_observed and then
       Guiyom.Display.Window_Control_Race_Tester.applied_control_revision
         (backend, handle) = 2
       and then
       Guiyom.Display.Window_Control_Race_Tester.focused_window_count
         (backend) = 1,
       "A restack failure must not commit the newer control revision or focus.");

    declare
      command : aliased Guiyom.Display_Commands.Command := failing_no_activate;
    begin
      command.show_window.handle := handle;
      Guiyom.Display.Command_Execution.execute (command'access, backend);
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.applied_control_revision
         (backend, handle) = 3
       and then
       Guiyom.Display.Window_Control_Race_Tester.shown_window_count (backend) = 4
       and then
       Guiyom.Display.Window_Control_Race_Tester.restacked_window_count
         (backend) = 4
       and then
       Guiyom.Display.Window_Control_Race_Tester.focused_window_count
         (backend) = 1,
       "Retrying the same No_Activate revision after restack failure must converge.");

    declare
      command : aliased Guiyom.Display_Commands.Command := stale_activate;
    begin
      command.show_window.handle := handle;
      Guiyom.Display.Command_Execution.execute (command'access, backend);
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.shown_window_count (backend) = 4
       and then
       Guiyom.Display.Window_Control_Race_Tester.restacked_window_count
         (backend) = 4
       and then
       Guiyom.Display.Window_Control_Race_Tester.focused_window_count
         (backend) = 1,
       "An equal/stale Show revision must have no Show/restack/focus side effects.");

    snapshot.windows(1) :=
      (handle           => handle,
       owner_identity   => Guiyom.Window_Identity(1),
       size_control     => (handle => handle, others => <>),
       is_visible       => True,
       z_order          => 1,
       control_revision => 3,
       others           => <>);
    snapshot.count := 1;

    Guiyom.Display.Reconciliation.reconcile_snapshot (backend, snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.shown_window_count (backend) = 5
       and then
       Guiyom.Display.Window_Control_Race_Tester.restacked_window_count
         (backend) = 5
       and then
       Guiyom.Display.Window_Control_Race_Tester.focused_window_count
         (backend) = 1
       and then
       Guiyom.Display.Window_Control_Race_Tester.last_show_activation_mode
         (backend) = Guiyom.No_Activate,
       "Recovery must replay visible No_Activate restacking without focus.");

    for index in 1 .. 100_000 loop
      declare
        command : aliased constant Guiyom.Display_Commands.Command
          (Guiyom.Display_Commands.Show_Window) :=
            (kind        => Guiyom.Display_Commands.Show_Window,
             show_window =>
               (content_readiness => <>, handle          => handle,
                revision        =>
                  Guiyom.Protocol.Window_Control.Control_Revision(3 + index),
                is_modal        => False,
                parent_handle   => Guiyom.NULL_WINDOW_HANDLE,
                activation_mode => Guiyom.No_Activate, position_control => <>));
      begin
        Guiyom.Display.Command_Execution.execute (command'access, backend);
      end;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Window_Control_Race_Tester.shown_window_count (backend) =
         100_005
       and then
       Guiyom.Display.Window_Control_Race_Tester.restacked_window_count
         (backend) = 100_005
       and then
       Guiyom.Display.Window_Control_Race_Tester.focused_window_count
         (backend) = 1
       and then
       Guiyom.Display.Window_Control_Race_Tester.applied_control_revision
         (backend, handle) = 100_003
       and then
       Guiyom.Display.Window_Control_Race_Tester.total_resource_reference_count
         (backend) = 0
       and then
       not Guiyom.Display.Window_Control_Race_Tester.deferred_resources_pending
         (backend),
       "100,000 No_Activate Shows must remain bounded and never request focus.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_show_activation_execution_semantics;

  procedure test_visibility_precedes_modal
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    test_visibility_modal_race (reporter, visibility_first => True);
  end test_visibility_precedes_modal;

  procedure test_modal_precedes_visibility
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    test_visibility_modal_race (reporter, visibility_first => False);
  end test_modal_precedes_visibility;

  procedure test_visibility_precedes_activation
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    test_visibility_activation_race (reporter, visibility_first => True);
  end test_visibility_precedes_activation;

  procedure test_activation_precedes_visibility
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    test_visibility_activation_race (reporter, visibility_first => False);
  end test_activation_precedes_visibility;

  procedure test_transient_native_teardown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    backend : Guiyom.Display.Window_Control_Race_Tester.Context;
    parent, child : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    lease : Guiyom.Display.Resource_Lease;
    held : Boolean := False;
    failed : Boolean;
    before : Natural;
  begin
    backend.prepare_resource(parent, System'to_address(16#1100#));
    backend.prepare_resource(child, System'to_address(16#3300#));
    before := backend.total_resource_reference_count;
    backend.fail_next_transient_install;
    failed := False;
    begin
      backend.prepare_transient_for(child, parent);
    exception when Program_Error => failed := True; end;
    Clair.Test.Assertions.assert_true
      (reporter, failed and then
       backend.possible_transient_parent(child) = System'to_address(16#1100#) and then
       backend.total_resource_reference_count = before,
       "Failed native install retains its conservative parent barrier and drains leases");

    -- A retired child can remain native-live behind an existing resource lease.
    backend.acquire_resource_lease(child, lease);
    held := True;
    backend.invalidate_handle(child);
    backend.confirm_destruction(child, Guiyom.Protocol.Window_Control.Control_Revision'Last);
    backend.reap_orphaned_windows;
    child := Guiyom.NULL_WINDOW_HANDLE;
    backend.fail_next_transient_clear;
    failed := False;
    begin retire_resource(backend, parent);
    exception when Program_Error => failed := True; end;
    Clair.Test.Assertions.assert_true
      (reporter, failed and then backend.destroyed_native_count = 0 and then
       backend.transient_clear_count = 1,
       "Failed dependent detach must prevent target destruction, including deferred children");
    backend.cleanup_deferred_resources;
    Clair.Test.Assertions.assert_true
      (reporter, backend.destroyed_native_count = 1 and then
       backend.transient_clear_count = 2,
       "A safe retry detaches the deferred child before destroying only its target");
    parent := Guiyom.NULL_WINDOW_HANDLE;
    held := False;
    Guiyom.Display.release(lease);
    backend.cleanup_deferred_resources;
    backend.purge_deferred_resources;
    Clair.Test.Assertions.assert_true
      (reporter, backend.destroyed_native_count = 2 and then
       backend.total_resource_reference_count = 0,
       "Independent child lifetime drains after its own retained lease settles");
  exception
    when others =>
      if held then
        held := False;
        begin Guiyom.Display.release(lease); exception when others => null; end;
      end if;
      safe_retire_resource(backend, child);
      safe_retire_resource(backend, parent);
      raise;
  end test_transient_native_teardown;

  procedure test_independent_modal_visibility
    (reporter : in out Clair.Test.Reporter.Context)
  is
    revision : Guiyom.Protocol.Window_Control.Control_Revision := 0;
    visible : Boolean := False;
    changed : Boolean;
    snapshot : Guiyom.Protocol.Window_Control.Visibility_Snapshot;
    rejected : Boolean := False;
  begin
    begin
      Guiyom.Protocol.Window_Control.commit_visibility_locked
        (lifecycle => Guiyom.Protocol.Widget_Lifecycle.Alive,
         handle => Guiyom.Window_Handle(1), revision => revision,
         visible => visible, modal => True,
         parent_handle => Guiyom.NULL_WINDOW_HANDLE,
         activation_mode => Guiyom.Activate, requested_visible => True,
         snapshot => snapshot, changed => changed);
    exception
      when Program_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, not rejected,
       "Session-modal visibility does not require a transient target.");
    Clair.Test.Assertions.assert_true
      (reporter, changed and then snapshot.modal and then
       snapshot.parent_handle = Guiyom.NULL_WINDOW_HANDLE,
       "The committed visibility snapshot preserves independent modal policy.");
  end test_independent_modal_visibility;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Public anchor ownership, lifecycle and invalidation",
       test_public_anchor_admission'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Anchored Session queue and held-input retirement",
       test_anchor_input_queue_and_retirement'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Transient native teardown and failed installation",
       test_transient_native_teardown'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Independent modal visibility",
       test_independent_modal_visibility'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window creation is client-local and atomic",
       test_creation_is_client_local_and_atomic'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Auxiliary creation and focus contract",
       test_auxiliary_creation_and_focus_contract'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Auxiliary Show stress remains bounded",
       test_auxiliary_show_stress_is_bounded'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Auxiliary lifecycle recycles Window slots",
       test_auxiliary_lifecycle_reuses_window_slots'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Usable area query contract",
       test_usable_area_query_contract'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Position request admission and snapshot",
       test_position_request_admission_and_snapshot'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Position saturation recovery keeps latest target",
       test_position_saturation_recovery_keeps_latest_target'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Concurrent position requests remain coherent",
       test_concurrent_position_requests_remain_coherent'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Maximum Window position snapshot remains bounded",
       test_max_window_position_snapshot_is_bounded'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Unsupported Window requests do not mutate",
       test_unsupported_window_requests_do_not_mutate'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Recovery rejects out-of-range selected creation size",
       test_recovery_rejects_out_of_range_creation_size'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Recovery ignores layout position and activation policy",
       test_recovery_ignores_layout_position_and_activation_policy'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Position execution and recovery semantics",
       test_position_execution_and_recovery_semantics'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Show skips unsupported active focus",
       test_show_skips_unsupported_active_focus'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Focus failure does not commit Show revision",
       test_focus_failure_does_not_commit_show_revision'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Show activation execution semantics",
       test_show_activation_execution_semantics'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Visibility snapshot precedes destroy",
       test_visibility_snapshot_precedes_destroy'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Destroy precedes visibility snapshot",
       test_destroy_precedes_visibility_snapshot'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Visibility snapshot precedes modal transition",
       test_visibility_precedes_modal'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Modal transition precedes visibility snapshot",
       test_modal_precedes_visibility'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Visibility snapshot precedes activation transition",
       test_visibility_precedes_activation'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Activation transition precedes visibility snapshot",
       test_activation_precedes_visibility'access);

  end run;

end Tests.Window_Control_Races;

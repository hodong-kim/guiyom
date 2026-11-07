-- ============================================================================
-- test_xcb_server_loss.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
-- TS-09q/TS-09r: executed only with the isolated Xvfb owner/runner.
-- The runner terminates and recreates its own server, never the host display.
with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Real_Time;
with Ada.Text_IO;
with Guiyom;
with Guiyom.Display;
with Guiyom.Display_Commands;
with GNAT.OS_Lib;
with Guiyom.Display.XCB;
with Guiyom.Display.XCB.Tester;
with Guiyom.Session;
with Guiyom.Session.Tester;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.XCB_Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Label;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with System;
with Interfaces;
with Interfaces.C;
with Interfaces.C.Strings;
with System.Storage_Elements;
with Guiyom.Bindings.XCB;
with Guiyom.Events;
with TS09S_Input_Witness;

procedure Test_XCB_Server_Loss is
  use type Ada.Real_Time.Time;
  use type System.Address;
  use type Guiyom.Window_Identity;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Coord;
  use type Interfaces.C.unsigned;
  use type Interfaces.C.int;
  use type Guiyom.Bindings.XCB.Generic_Error_Access;

  session : aliased Guiyom.Session.Context;
  started : Boolean := False;
  parent : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
  child : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
  label : Guiyom.Widget.Label.Label_Access := null;
  old_parent_identity : Guiyom.Window_Identity;
  old_child_identity : Guiyom.Window_Identity;
  before_parent, before_child : Guiyom.Display.Resource_Snapshot;
  after_parent, after_child : Guiyom.Display.Resource_Snapshot;
  ready : Boolean := False;
  lost  : Boolean := False;
  recovered : Boolean := False;
  terminal : Guiyom.Display.Terminal_Failure_Snapshot;
  current : access Guiyom.Display.Context'class;
  generation : Interfaces.Unsigned_64 := 0;
  cycles : constant Positive := 128;
  constraints : constant Guiyom.Measure_Constraints :=
    (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
     vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));
  result : Guiyom.Measure_Result;
  cleanup_complete : Boolean := False;
  backpressure : constant Boolean :=
    Ada.Command_Line.Argument_Count = 1 and then
    Ada.Command_Line.Argument(1) = "--isolated-xvfb-backpressure";
  finalize_during_second_loss : constant Boolean :=
    Ada.Command_Line.Argument_Count = 1 and then
    Ada.Command_Line.Argument(1) = "--isolated-xvfb-multi-finalize";
  finalize_during_publish : constant Boolean :=
    Ada.Command_Line.Argument_Count = 1 and then
    Ada.Command_Line.Argument(1) = "--isolated-xvfb-publish-finalize";
  multi_generation : constant Boolean :=
    Ada.Command_Line.Argument_Count = 1 and then
    (Ada.Command_Line.Argument(1) = "--isolated-xvfb-multi-generation" or else
     finalize_during_second_loss or else finalize_during_publish);
  native_lineage : constant Boolean :=
    Ada.Command_Line.Argument_Count = 1 and then
    (Ada.Command_Line.Argument(1) = "--isolated-xvfb-generation" or else
     multi_generation);
  capacity_loss : constant Boolean :=
    Ada.Command_Line.Argument_Count = 1 and then
    Ada.Command_Line.Argument(1) = "--isolated-xvfb-capacity";
  capacity_window : Guiyom.Widget.Window.Handle :=
    Guiyom.Widget.Window.NULL_HANDLE;
  capacity_identity : Guiyom.Window_Identity;
  capacity_resource : Guiyom.Display.Resource_Snapshot;
  capacity_gate_held : Boolean := False;
  capacity_display : access Guiyom.Display.Context'class;
  capacity_try, capacity_ok : Natural := 0;
  witness : aliased TS09S_Input_Witness.Counts;

  package XCB_API renames Guiyom.Bindings.XCB;
  peer : XCB_API.Connection := XCB_API.NULL_CONNECTION;
  target_xid : Interfaces.C.unsigned := 0;
  raw_before : Natural := 0;
  stopped_callbacks : Natural := 0;

  procedure require (value : Boolean; description : String) is
  begin
    if not value then
      raise Program_Error with description;
    end if;
  end require;

  procedure send_real_button (detail : Interfaces.C.unsigned_char) is
    event : aliased XCB_API.Button_Press_Event_T :=
      (response_type => XCB_API.XCB_BUTTON_PRESS,
       detail        => detail,
       sequence      => 0,
       time          => 120,
       root          => 0,
       event         => target_xid,
       child         => 0,
       root_x        => 20,
       root_y        => 20,
       event_x       => 12,
       event_y       => 12,
       state         => 0,
       same_screen   => 1,
       pad0          => 0);
    error : XCB_API.Generic_Error_Access;
  begin
    require (peer /= XCB_API.NULL_CONNECTION,
             "Native input requires a connected peer");
    error := XCB_API.xcb_request_check
      (peer, XCB_API.xcb_send_event_checked
         (peer, 0, target_xid, XCB_API.XCB_EVENT_MASK_BUTTON_PRESS,
          event'address));
    if error /= null then
      XCB_API.free (error.all'address);
      raise Program_Error with "Native XCB button injection rejected";
    end if;
    require (XCB_API.xcb_flush(peer) > 0,
             "Native XCB button injection flush failed");
  end send_real_button;

  procedure close_peer is
  begin
    if peer /= XCB_API.NULL_CONNECTION then
      XCB_API.xcb_disconnect(peer);
      peer := XCB_API.NULL_CONNECTION;
    end if;
  end close_peer;

  procedure say (message : String) is
  begin
    Ada.Text_IO.Put_Line (message);
    Ada.Text_IO.Flush;
  end say;

  procedure wait_for (expected : String) is
    value : constant String := Ada.Text_IO.Get_Line;
  begin
    require (value = expected, "Unexpected supervisor phase: " & value);
  end wait_for;

  procedure release_capacity_gate is
  begin
    if capacity_gate_held then
      -- No Session opportunity has admitted replacement since this borrow.
      Guiyom.Display.XCB.Tester.release_realization_publish_barrier_for_test
        (capacity_display.all);
      capacity_gate_held := False;
      capacity_display := null;
    end if;
  end release_capacity_gate;

  procedure cleanup is
  begin
    release_capacity_gate;
    close_peer;
    if not capacity_window.is_null then
      Guiyom.Widget.Window.destroy(capacity_window);
    end if;
    if not child.is_null then
      Guiyom.Widget.Window.destroy(child);
    end if;
    if not parent.is_null then
      Guiyom.Widget.Window.destroy(parent);
    end if;
    label := null;
    if started then
      Guiyom.Session.XCB_Runtime_Fixture.finalize(session);
      started := False;
    end if;
  end cleanup;
begin
  require (Ada.Command_Line.Argument_Count = 1 and then
           (Ada.Command_Line.Argument(1) = "--isolated-xvfb" or else
            backpressure or else native_lineage or else capacity_loss),
           "Dedicated Xvfb supervisor argument required");
  Guiyom.Session.XCB_Runtime_Fixture.initialize(session);
  started := True;
  parent := Guiyom.Widget.Window.create
    (session'unchecked_access, (360, 200), "TS09q native parent");
  child := Guiyom.Widget.Window.create
    (session'unchecked_access, (240, 140), "TS09q native modal child",
     transient_for => parent);
  label := Guiyom.Widget.Label.create
    ("native live", Guiyom.Session.Widget_Bridge.get_text_layout_factory(session));
  child.add_child(Guiyom.Widget.Widget_Access(label));
  child.set_modal(True);
  parent.set_visible(True);
  child.set_visible(True);
  old_parent_identity := Guiyom.Widget.Window.Tester.identity_for_test(parent);
  old_child_identity  := Guiyom.Widget.Window.Tester.identity_for_test(child);
  declare
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (5.0);
  begin
    while Ada.Real_Time.Clock < deadline loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
      current := Guiyom.Session.Tester.get_display_for_test(session);
      if current /= null then
        ready := current.snapshot_resource(parent.get_handle, before_parent)
          and then current.snapshot_resource(child.get_handle, before_child)
          and then Guiyom.Widget.Window.Tester.is_realized(parent)
          and then Guiyom.Widget.Window.Tester.is_realized(child);
      end if;
      exit when ready;
      delay 0.01;
    end loop;
  end;
  require (ready and then before_parent.native_handle /= System.Null_Address
           and then before_child.native_handle /= System.Null_Address,
           "Initial XCB Window realization not observed");
  if native_lineage then
    child.add_listener
      (Guiyom.Events.Mouse_Button_Press,
       TS09S_Input_Witness.observe'Access, witness'Address);
    child.add_listener
      (Guiyom.Events.Input_Reset,
       TS09S_Input_Witness.observe'Access, witness'Address);
  end if;
  say ("READY");
  if native_lineage then
    target_xid := Interfaces.C.unsigned
      (System.Storage_Elements.To_Integer(before_child.native_handle));
    peer := XCB_API.xcb_connect(Interfaces.C.Strings.Null_Ptr, null);
    require (peer /= XCB_API.NULL_CONNECTION and then
             XCB_API.xcb_connection_has_error(peer) = 0,
             "TS09s: initial native input peer connect failed");
    declare
      prior : constant Natural :=
        Guiyom.Display.XCB.Tester
          .capture_native_realization_diagnostics(current.all).raw_events;
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (3.0);
    begin
      send_real_button (1);
      while Ada.Real_Time.Clock < deadline loop
        exit when Guiyom.Display.XCB.Tester
          .capture_native_realization_diagnostics(current.all).raw_events > prior;
        delay 0.005;
      end loop;
      require
        (Guiyom.Display.XCB.Tester
          .capture_native_realization_diagnostics(current.all).raw_events > prior
         and then witness.native_button_presses = 0,
         "TS09s: old-generation real native input must be held in Session FIFO");
    end;
    say ("PRIMED");
  end if;
  if backpressure then
    -- A real second XCB client sends non-coalescible input to the actual
    -- child XID. Do not call the backend's single-writer staging directly.
    target_xid := Interfaces.C.unsigned
      (System.Storage_Elements.To_Integer(before_child.native_handle));
    peer := XCB_API.xcb_connect(Interfaces.C.Strings.Null_Ptr, null);
    require (peer /= XCB_API.NULL_CONNECTION and then
             XCB_API.xcb_connection_has_error(peer) = 0,
             "Isolated XCB input peer connect failed");
    declare
      filler : constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Focus_In, others => <>);
      saturated : Boolean := False;
      diagnostics : Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span(3.0);
    begin
      Guiyom.Session.Tester.saturate_event_queue_for_test
        (session, filler, saturated);
      require (saturated, "Failed to saturate native Session event admission");
      diagnostics := Guiyom.Display.XCB.Tester
        .capture_native_realization_diagnostics(current.all);
      raw_before := diagnostics.raw_events;
      send_real_button(1);
      while Ada.Real_Time.Clock < deadline loop
        diagnostics := Guiyom.Display.XCB.Tester
          .capture_native_realization_diagnostics(current.all);
        exit when Guiyom.Display.XCB.Tester
          .native_input_ingress_blocked_for_test
            (Guiyom.Display.XCB.Context(current.all))
          and then diagnostics.raw_events > raw_before;
        delay 0.005;
      end loop;
      require (Guiyom.Display.XCB.Tester
        .native_input_ingress_blocked_for_test
          (Guiyom.Display.XCB.Context(current.all))
        and then diagnostics.raw_events > raw_before,
        "Real native button did not block input ingress under full FIFO");
      -- When suspended, the later XCB packet must remain in the native
      -- queue; a repeatedly called socket callback would busy-spin.
      stopped_callbacks := diagnostics.xcb_watch_callbacks;
      send_real_button(2);
      delay 0.08;
      diagnostics := Guiyom.Display.XCB.Tester
        .capture_native_realization_diagnostics(current.all);
      require
        (diagnostics.xcb_watch_callbacks = stopped_callbacks and then
         diagnostics.raw_events = raw_before + 1,
         "Backpressured native input watch must stay suspended and quiet");
    end;
    say ("PAUSED");
  end if;
  if capacity_loss then
    -- Hold the original executor inside one ordinary Create_Window, after
    -- all of that command's native work. No test borrows Consumer.get.
    capacity_display := current;
    Guiyom.Display.XCB.Tester.block_after_realization_publish_for_test
      (capacity_display.all);
    capacity_gate_held := True;
    capacity_window := Guiyom.Widget.Window.create
      (session'unchecked_access, (120, 80), "TS09v held consumer");
    capacity_identity :=
      Guiyom.Widget.Window.Tester.identity_for_test(capacity_window);
    Guiyom.Session.Tester.publish_control_commands_for_test(session);
    declare
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span(3.0);
      entered : Boolean := False;
      procedure publish_inert_focus is
      begin
        Guiyom.Session.Widget_Bridge.append_command
          (session, new Guiyom.Display_Commands.Command'
             (kind => Guiyom.Display_Commands.Request_Focus,
              focus => (handle => Guiyom.NULL_WINDOW_HANDLE,
                        timestamp => 0)));
      end publish_inert_focus;
    begin
      while Ada.Real_Time.Clock < deadline loop
        entered := Guiyom.Display.XCB.Tester
          .realization_publish_barrier_entered_for_test(current.all);
        exit when entered;
        delay 0.001;
      end loop;
      require(entered, "TS09v: original XCB consumer did not enter barrier");
      publish_inert_focus;
      Guiyom.Session.Tester.publish_control_commands_for_test(session);
      publish_inert_focus;
      require
        (Guiyom.Session.Tester.control_channel_has_ready_and_staged_for_test
           (session),
         "TS09v: original consumer must retain ready and staged ownership");
      capacity_try := Guiyom.Session.Tester
        .snapshot_recovery_publish_attempt_count(session);
      capacity_ok := Guiyom.Session.Tester
        .snapshot_recovery_publish_success_count(session);
      Guiyom.Session.Tester.fail_next_snapshot_recovery_publish(session);
      Guiyom.Session.Tester.trigger_control_saturation_snapshot_for_test
        (session);
      for turn in 1 .. 6 loop
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
      end loop;
      require
        (Guiyom.Session.Tester.snapshot_recovery_is_pending(session)
         and then Guiyom.Session.Tester
           .snapshot_recovery_publish_attempt_count(session) = capacity_try + 1
         and then Guiyom.Session.Tester
           .snapshot_recovery_publish_success_count(session) = capacity_ok,
         "TS09v: publication must remain pending without consumer progress");
    end;
    say("CAPACITY_HELD");
  end if;
  wait_for ("LOSS");

  if capacity_loss then
    -- LOSS is sent only after the supervisor has reaped its own Xvfb.
    -- EOF is pending while the original backend is still inside the gate;
    -- sticky classification is deliberately observed only after release.
    require
      (Guiyom.Display.XCB.Tester
         .realization_publish_barrier_entered_for_test(current.all)
       and then Guiyom.Session.Tester.snapshot_recovery_is_pending(session)
       and then not current.get_terminal_failure.valid,
       "TS09v: server exit must precede original consumer release");
    say("EOF_WHILE_HELD");
    release_capacity_gate;
  end if;

  if backpressure then
    -- Server EOF is not delivered on an intentionally removed native watch.
    -- Only a genuine Session capacity-return opportunity may resume it.
    -- This bounded negative observation covers the dead-server interval
    -- before any Session capacity is returned.
    delay 0.08;
    declare
      diagnostics : constant
        Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics :=
        Guiyom.Display.XCB.Tester
          .capture_native_realization_diagnostics(current.all);
    begin
      require
        (diagnostics.xcb_watch_callbacks = stopped_callbacks and then
         Guiyom.Display.XCB.Tester.native_input_ingress_blocked_for_test
           (Guiyom.Display.XCB.Context(current.all)),
         "XCB watch must remain disabled after server loss, before rearm");
    end;
    close_peer;
    say ("QUIET");
    -- An isolated real XCB socket may have an already-observed second
    -- native event waiting in transport. Grant many legitimate bounded
    -- Session dequeues rather than treating one dequeue as guaranteed to
    -- clear all retained input. Keep the old Display alive until its sticky
    -- failure can be classified: the injected one-shot failure prevents a
    -- concurrent replacement from invalidating the borrowed observation.
    declare
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (6.0);
      attempts : Natural := 0;
    begin
      while Ada.Real_Time.Clock < deadline and then attempts < 512 loop
        terminal := current.get_terminal_failure;
        exit when terminal.valid and then terminal.pending;
        Guiyom.Session.Tester.fail_next_display_recovery_task_allocation
          (session);
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test
          (session);
        attempts := attempts + 1;
        delay 0.004;
      end loop;
      terminal := current.get_terminal_failure;
      Ada.Text_IO.Put_Line
        ("TS09R_RESUME_TURNS=" & attempts'image);
      Ada.Text_IO.Flush;
      if not terminal.valid or else not terminal.pending then
        declare
          diag : constant
            Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics :=
            Guiyom.Display.XCB.Tester
              .capture_native_realization_diagnostics(current.all);
        begin
          Ada.Text_IO.Put_Line
            ("TS09R_RESUME_DIAG attempts=" & attempts'image &
             " raw=" & diag.raw_events'image &
             " callbacks=" & diag.xcb_watch_callbacks'image &
             " blocked=" & Boolean'image
                (Guiyom.Display.XCB.Tester
                  .native_input_ingress_blocked_for_test
                    (Guiyom.Display.XCB.Context(current.all))));
          Ada.Text_IO.Flush;
        end;
      end if;
    end;
  end if;

  -- Do not pump Session until the initial XCB Display's exact sticky
  -- terminal generation has been observed. Recovery may retire this pointer.
  declare
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (5.0);
  begin
    while Ada.Real_Time.Clock < deadline loop
      terminal := current.get_terminal_failure;
      exit when terminal.valid and then terminal.pending;
      delay 0.01;
    end loop;
  end;
  require (terminal.valid and then terminal.pending,
           "Native XCB EOF did not publish a sticky terminal generation");
  generation := terminal.generation;
  require
    (generation /= 0 and then terminal.code = 5 and then
     current.get_backend_crash_count = 0,
     "Native transport loss must be a classified external terminal failure");
  declare
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (2.0);
  begin
    while Ada.Real_Time.Clock < deadline loop
      cleanup_complete := Guiyom.Display.XCB.Tester.cleanup_finished_for_test
        (Guiyom.Display.XCB.Context(current.all));
      exit when cleanup_complete;
      delay 0.005;
    end loop;
  end;
  require
    (cleanup_complete and then
     Guiyom.Display.XCB.Tester.cleanup_finalize_ok_for_test
       (Guiyom.Display.XCB.Context(current.all)),
     "Native server loss must release XCB event watches and callback owners");
  say ("TERMINAL");

  if capacity_loss then
    -- No host opportunity or replacement has occurred since gate release.
    -- Native loop cleanup makes this read-only Consumer witness race-free.
    require
      (Guiyom.Session.Tester.control_channel_has_returned_capacity_for_test
         (session)
       and then Guiyom.Session.Tester.snapshot_recovery_is_pending(session)
       and then Guiyom.Session.Tester
         .snapshot_recovery_publish_attempt_count(session) = capacity_try + 1
       and then Guiyom.Session.Tester
         .snapshot_recovery_publish_success_count(session) = capacity_ok
       and then not Guiyom.Session.Tester
         .has_live_display_recovery_task(session),
       "TS09v: original consumer must return exact capacity " &
       "before replacement");
    say("ORIGINAL_CAPACITY_RETURNED");
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
    require
      (not Guiyom.Session.Tester.snapshot_recovery_is_pending(session)
       and then Guiyom.Session.Tester
         .snapshot_recovery_publish_attempt_count(session) = capacity_try + 2
       and then Guiyom.Session.Tester
         .snapshot_recovery_publish_success_count(session) = capacity_ok + 1,
       "TS09v: exact capacity edge must publish one pending snapshot");
    -- Transport acceptance is not native recovery: this server is still dead.
    say("CAPACITY_SNAPSHOT_PUBLISHED");
  end if;

  if backpressure then
    -- The owner was admitted by the same host, not by a synthetic timer.
    -- Fill the ordinary FIFO before the first real periodic timeout.
    for attempt in 1 .. 8 loop
      exit when Guiyom.Session.Tester.has_live_display_recovery_task(session);
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
    end loop;
    require (Guiyom.Session.Tester.has_live_display_recovery_task(session),
             "Session did not admit the native recovery owner");
    declare
      filler : constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Focus_In, others => <>);
      saturated : Boolean;
      before_tick : constant Natural :=
        Guiyom.Session.Tester.display_recovery_timeout_count_for_test(session);
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span(4.0);
    begin
      Guiyom.Session.Tester.saturate_event_queue_for_test
        (session, filler, saturated);
      require (saturated, "Failed to saturate the recovery owner FIFO");
      while Ada.Real_Time.Clock < deadline loop
        exit when
          Guiyom.Session.Tester.display_recovery_timeout_count_for_test(session)
            > before_tick;
        delay 0.01;
      end loop;
      require
        (Guiyom.Session.Tester.display_recovery_timeout_count_for_test(session)
           > before_tick,
         "Timed recovery owner did not perform its periodic attempt");
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
      require
        (Guiyom.Session.Tester.display_recovery_attempt_count(session) > 0,
         "Recovery tick must progress despite saturated ordinary event FIFO");
    end;
  end if;

  declare
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (6.0);
  begin
    while Ada.Real_Time.Clock < deadline loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
      lost := Guiyom.Session.Tester.display_instance_is_absent_for_test(session)
        and then Guiyom.Session.Tester.has_live_display_recovery_task(session)
        and then Guiyom.Session.Tester.display_recovery_attempt_count(session) >= 1;
      exit when lost;
      delay 0.01;
    end loop;
  end;
  if not lost or else
     Guiyom.Session.Tester.display_recovery_task_start_count(session) /= 1
  then
    Ada.Text_IO.Put_Line
      ("TS09R_RECOVERY_DIAG absent=" & Boolean'image
         (Guiyom.Session.Tester.display_instance_is_absent_for_test(session)) &
       " task_live=" & Boolean'image
         (Guiyom.Session.Tester.has_live_display_recovery_task(session)) &
       " transition=" & Boolean'image
         (Guiyom.Session.Tester.display_recovery_transition_is_active(session)) &
       " starts=" & Natural'image
         (Guiyom.Session.Tester.display_recovery_task_start_count(session)) &
       " attempts=" & Natural'image
         (Guiyom.Session.Tester.display_recovery_attempt_count(session)));
    Ada.Text_IO.Flush;
  end if;
  require (lost and then
           Guiyom.Session.Tester.display_recovery_task_start_count(session) = 1,
           "Native loss must detach Display and retain exactly one retry owner");
  if native_lineage then
    require (witness.native_button_presses = 0,
             "TS09s: old XCB generation delivered a native button after EOF");
    require (witness.input_resets = 1,
             "TS09s: actual input source loss must cancel held input exactly once");
  end if;

  for i in 1 .. cycles loop
    label.set_text("XCB lost" & i'image);
    label.set_font_size(Guiyom.Coord(12 + i mod 8));
    label.measure(constraints);
    result := label.get_measure_result;
    require (result.preferred.width > 0 and then
             result.preferred.height > 0,
             "Skia text measurements must remain live without native XCB");
    if i mod 16 = 0 then
      child.set_visible(False);
      require (not child.is_visible, "Hide failed during native XCB loss");
      child.set_visible(True);
      require (child.is_visible, "Show failed during native XCB loss");
    end if;
  end loop;
  require (child.is_modal and then child.is_visible
           and then parent.is_visible and then
           Guiyom.Widget.Window.Tester.identity_for_test(parent) = old_parent_identity
           and then Guiyom.Widget.Window.Tester.identity_for_test(child) = old_child_identity,
           "LCBS native loss must preserve exact live Window identities and modality");
  say ("LOST");
  wait_for ("RESTORED");

  declare
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (9.0);
  begin
    while Ada.Real_Time.Clock < deadline loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
      if not Guiyom.Session.Tester.display_instance_is_absent_for_test(session)
      then
        current := Guiyom.Session.Tester.get_display_for_test(session);
        if current /= null then
          recovered :=
            current.snapshot_resource(parent.get_handle, after_parent)
            and then current.snapshot_resource(child.get_handle, after_child)
            and then after_parent.native_handle /= System.Null_Address
            and then after_child.native_handle /= System.Null_Address
            and then after_parent.owner_identity = old_parent_identity
            and then after_child.owner_identity = old_child_identity;
          if recovered and then capacity_loss then
            recovered := current.snapshot_resource
              (capacity_window.get_handle, capacity_resource)
              and then capacity_resource.native_handle = System.Null_Address
              and then capacity_resource.owner_identity = capacity_identity;
            if recovered then
              -- Resource publication precedes applying Show/modality.
              -- Wait for the native completion facts, not just nonnull XIDs.
              declare
                native : constant
                  Guiyom.Display.XCB.Tester.Native_Modal_Relation_View :=
                    Guiyom.Display.XCB.Tester
                      .capture_native_modal_relation_for_test
                        (Guiyom.Display.XCB.Context(current.all),
                         child.get_handle, parent.get_handle);
              begin
                recovered :=
                  native.map_known and then native.mapped
                  and then native.modal_known and then native.modal_present
                  and then native.transient_known and then
                    native.transient_present
                  and then native.transient_xid = native.expected_xid
                  and then native.child_xid /= 0
                  and then Guiyom.Session.Tester
                    .snapshot_recovery_publish_success_count(session) =
                      capacity_ok + 2;
              end;
            end if;
          end if;
        end if;
      end if;
      exit when recovered;
      delay 0.015;
    end loop;
  end;
  require (recovered and then
           Guiyom.Session.Tester.display_recovery_task_start_count(session) = 1
           and then Guiyom.Session.Tester.display_recovery_attempt_count(session) >= 2
           and then not current.get_terminal_failure.valid,
           "New XCB Display must recreate Window identities with one retry owner");
  declare
    native : constant Guiyom.Display.XCB.Tester.Native_Modal_Relation_View :=
      Guiyom.Display.XCB.Tester.capture_native_modal_relation_for_test
        (Guiyom.Display.XCB.Context(current.all),
         child.get_handle, parent.get_handle);
  begin
    require
      (native.map_known and then native.mapped
       and then native.modal_known and then native.modal_present
       and then native.transient_known and then native.transient_present
       and then native.transient_xid = native.expected_xid
       and then native.child_xid /= 0,
       "Recovered modal Window must be mapped with the exact native target");
  end;
  if capacity_loss then
    require
      (current.snapshot_resource(capacity_window.get_handle, capacity_resource)
       and then capacity_resource.native_handle = System.Null_Address
       and then capacity_resource.owner_identity = capacity_identity
       and then Guiyom.Widget.Window.Tester.identity_for_test(capacity_window) =
         capacity_identity
       and then Guiyom.Session.Tester
         .snapshot_recovery_publish_success_count(session) = capacity_ok + 2
       and then Guiyom.Session.Tester
         .snapshot_recovery_publish_attempt_count(session) = capacity_try + 3
       and then not Guiyom.Session.Tester.snapshot_recovery_is_pending(session),
       "TS09v: restore visible targets and retain the exact hidden lazy owner");
    say("CAPACITY_RECOVERED");
  end if;
  if native_lineage then
    -- A new server generation may reuse the same XID number. Its input is
    -- valid only after the replacement has received a new native resource.
    require (witness.native_button_presses = 0 and then
             witness.replacement_right_presses = 0 and then
             witness.input_resets = 1,
             "TS09s: old-generation input leaked during replacement realization");
    close_peer;
    target_xid := Interfaces.C.unsigned
      (System.Storage_Elements.To_Integer(after_child.native_handle));
    peer := XCB_API.xcb_connect(Interfaces.C.Strings.Null_Ptr, null);
    require (peer /= XCB_API.NULL_CONNECTION and then
             XCB_API.xcb_connection_has_error(peer) = 0,
             "TS09s: replacement native input peer connect failed");
    -- Distinct physical button: a stale left press cannot be mistaken for the
    -- new server's right press when both share a logical Window identity.
    send_real_button (3);
    declare
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (4.0);
    begin
      while Ada.Real_Time.Clock < deadline and then
            witness.native_button_presses = 0
      loop
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
        delay 0.004;
      end loop;
    end;
    require (witness.native_button_presses = 1 and then
             witness.replacement_right_presses = 1 and then
             witness.input_resets = 1,
             "TS09s: replacement must accept its distinct right press, not the old left press");
    say ("VALID");
  end if;
  say ("RECOVERED");
  if multi_generation then
    -- The first replacement is now a live native input source. Leave the
    -- previous right-button delivery completed before materializing another
    -- old-generation left press in the shared Session FIFO.
    declare
      prior : constant Natural :=
        Guiyom.Display.XCB.Tester
          .capture_native_realization_diagnostics(current.all).raw_events;
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (3.0);
    begin
      send_real_button (1);
      while Ada.Real_Time.Clock < deadline loop
        exit when Guiyom.Display.XCB.Tester
          .capture_native_realization_diagnostics(current.all).raw_events > prior;
        delay 0.005;
      end loop;
      require
        (Guiyom.Display.XCB.Tester
          .capture_native_realization_diagnostics(current.all).raw_events > prior
         and then witness.native_button_presses = 1
         and then witness.replacement_right_presses = 1,
         "TS09t: second-generation old input did not remain in Session FIFO");
    end;
    say ("PRIMED_AGAIN");
    wait_for ("LOSS_AGAIN");

    -- The second real transport EOF belongs to a distinct XCB Display,
    -- although the LCBS Window identities remain stable.
    declare
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (5.0);
    begin
      while Ada.Real_Time.Clock < deadline loop
        terminal := current.get_terminal_failure;
        exit when terminal.valid and then terminal.pending;
        delay 0.01;
      end loop;
    end;
    require (terminal.valid and then terminal.pending and then
             terminal.code = 5 and then
             current.get_backend_crash_count = 0,
             "TS09t: second native source did not record classified EOF");
    declare
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (2.0);
    begin
      cleanup_complete := False;
      while Ada.Real_Time.Clock < deadline loop
        cleanup_complete := Guiyom.Display.XCB.Tester.cleanup_finished_for_test
          (Guiyom.Display.XCB.Context(current.all));
        exit when cleanup_complete;
        delay 0.005;
      end loop;
    end;
    require (cleanup_complete and then
             Guiyom.Display.XCB.Tester.cleanup_finalize_ok_for_test
               (Guiyom.Display.XCB.Context(current.all)),
             "TS09t: second source callback cleanup did not finish");
    close_peer;
    -- Inject a bounded, genuine Storage_Error in the next Display creation
    -- after old producer quiescence. Unlike native constructor failure,
    -- forced try_publish failure requires a separate legitimate consumer
    -- capacity-return edge. This fixture does not invent such an edge.
    Guiyom.Session.Tester.fail_display_creation_after_channels_once (session);
    declare
      attempts_before : constant Natural :=
        Guiyom.Session.Tester.display_recovery_attempt_count (session);
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (6.0);
      observed_failed_attempt : Boolean := False;
    begin
      say ("TERMINAL_AGAIN");
      while Ada.Real_Time.Clock < deadline loop
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test
          (session);
        observed_failed_attempt :=
          Guiyom.Session.Tester.display_instance_is_absent_for_test (session)
          and then Guiyom.Session.Tester.display_recovery_attempt_count
            (session) > attempts_before;
        exit when observed_failed_attempt;
        delay 0.007;
      end loop;
      require (observed_failed_attempt and then
               Guiyom.Session.Tester.has_live_display_recovery_task (session)
               and then witness.input_resets = 2 and then
               witness.native_button_presses = 1 and then
               witness.replacement_right_presses = 1,
               "TS09t: failed reconnect must retain owner and cancel only old input");
    end;
    require (child.is_modal and then child.is_visible
             and then parent.is_visible and then
             Guiyom.Widget.Window.Tester.identity_for_test(parent) =
               old_parent_identity
             and then Guiyom.Widget.Window.Tester.identity_for_test(child) =
               old_child_identity,
             "TS09t: repeated failed recovery must preserve LCBS Window state");
    if finalize_during_publish then
      -- A Session cannot be finalized with live logical Windows. Settle
      -- Window identity/lifetime while the failed replacement still owns
      -- the one periodic recovery task, before admitting finalization.
      Guiyom.Widget.Window.destroy(child);
      Guiyom.Widget.Window.destroy(parent);
      label := null;
      Guiyom.Session.Tester.pause_recovery_before_snapshot_publish (session);
    end if;
    say ("LOST_AGAIN");
    if finalize_during_second_loss then
      -- No third native connection exists. Finalize while the Session's
      -- existing recovery owner is still live and a constructor retry is
      -- due; it must stop the timer, retire Window logical authority, and
      -- release the transport bundle without a replacement Display.
      cleanup;
      require (Guiyom.Session.is_closed(session) and then
               not Guiyom.Session.Tester.has_live_display_recovery_task
                 (session),
               "TS09t: finalization must settle active native recovery ownership");
      say ("FINALIZED");
      say ("PASS");
      return;
    end if;
    wait_for ("RESTORED_AGAIN");
    if finalize_during_publish then
      -- The third native X server is now live. One host execution flow
      -- performs the genuine queued recovery transition while another
      -- publishes Session finalization. The test gate pauses only inside
      -- the Session's original display_recovery_mutex transaction.
      declare
        baseline_attempts : constant Natural :=
          Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
            (session);
        baseline_success : constant Natural :=
          Guiyom.Session.Tester.snapshot_recovery_publish_success_count
            (session);
        recovery_failed : Boolean := False with Atomic;
        finalization_failed : Boolean := False with Atomic;

        task type Recovery_Worker_Task is
          entry start;
          entry finished;
        end Recovery_Worker_Task;
        task body Recovery_Worker_Task is
        begin
          accept start;
          begin
            declare
              deadline : constant Ada.Real_Time.Time :=
                Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (7.0);
            begin
              while Ada.Real_Time.Clock < deadline loop
                Guiyom.Session.Tester.process_event_queue_opportunity_for_test
                  (session);
                exit when Guiyom.Session.Tester
                  .snapshot_recovery_publish_attempt_count(session) >
                    baseline_attempts;
                delay 0.005;
              end loop;
              if Guiyom.Session.Tester
                .snapshot_recovery_publish_attempt_count(session) =
                  baseline_attempts
              then
                recovery_failed := True;
              end if;
            end;
          exception
            when others =>
              recovery_failed := True;
          end;
          accept finished;
        end Recovery_Worker_Task;

        task type Finalize_Worker_Task is
          entry start;
          entry finished;
        end Finalize_Worker_Task;
        task body Finalize_Worker_Task is
        begin
          accept start;
          begin
            Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
          exception
            when others =>
              finalization_failed := True;
          end;
          accept finished;
        end Finalize_Worker_Task;

        recovery_worker : Recovery_Worker_Task;
        finalize_worker : Finalize_Worker_Task;
      begin
        recovery_worker.start;
        require
          (Guiyom.Session.Tester.wait_for_recovery_snapshot_publish_pause
             (session, 8.0),
           "TS09t: replacement snapshot did not reach the DR publish gate");
        require
          (Guiyom.Session.Tester.native_source_invalidated_for_test(session)
           and then witness.input_resets = 2 and then
           Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
             (session) = baseline_attempts,
           "TS09t: source must remain retired before snapshot publication");

        finalize_worker.start;
        require
          (Guiyom.Session.Tester.wait_for_display_finalization_request
             (session, 5.0),
           "TS09t: concurrent finalization did not reach its stop gate");
        require
          (not Guiyom.Session.is_closed(session) and then
           Guiyom.Session.Tester.display_recovery_transition_is_active
             (session) and then
           Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
             (session) = baseline_attempts,
           "TS09t: finalization must await the active snapshot transition");

        Guiyom.Session.Tester.resume_recovery_snapshot_publish (session);
        select
          recovery_worker.finished;
        or
          delay 8.0;
          raise Program_Error with "TS09t: recovery transition deadlocked";
        end select;
        select
          finalize_worker.finished;
        or
          delay 8.0;
          raise Program_Error with "TS09t: finalization transition deadlocked";
        end select;
        require
          (not recovery_failed and then not finalization_failed and then
           Guiyom.Session.is_closed(session) and then
           not Guiyom.Session.Tester.has_live_display_recovery_task(session)
           and then
           Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
             (session) = baseline_attempts + 1 and then
           Guiyom.Session.Tester.snapshot_recovery_publish_success_count
             (session) = baseline_success + 1 and then
           witness.input_resets = 2 and then
           witness.native_button_presses = 1,
           "TS09t: snapshot publication must settle before concurrent teardown");
        started := False;
      exception
        when others =>
          Guiyom.Session.Tester.resume_recovery_snapshot_publish (session);
          abort recovery_worker, finalize_worker;
          raise;
      end;
      say ("FINALIZED");
      say ("PASS");
      return;
    end if;

    -- A failed snapshot publication may require an exact channel capacity
    -- return. Do not mistake native resource realization for DCTR restore.
    declare
      published_before : constant Natural :=
        Guiyom.Session.Tester.snapshot_recovery_publish_success_count
          (session);
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (12.0);
    begin
      recovered := False;
      while Ada.Real_Time.Clock < deadline loop
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test
          (session);
        if not Guiyom.Session.Tester.display_instance_is_absent_for_test
          (session)
        then
          current := Guiyom.Session.Tester.get_display_for_test(session);
          if current /= null then
            recovered :=
              current.snapshot_resource(parent.get_handle, after_parent)
              and then current.snapshot_resource(child.get_handle, after_child)
              and then after_parent.native_handle /= System.Null_Address
              and then after_child.native_handle /= System.Null_Address
              and then after_parent.owner_identity = old_parent_identity
              and then after_child.owner_identity = old_child_identity
              and then not current.get_terminal_failure.valid
              and then Guiyom.Session.Tester
                .snapshot_recovery_publish_success_count(session) >
                  published_before
              and then not Guiyom.Session.Tester
                .snapshot_recovery_is_pending (session);
          end if;
        end if;
        exit when recovered;
        delay 0.01;
      end loop;
    end;
    if not recovered then
      Ada.Text_IO.Put_Line
        ("TS09T_RESTORE_DIAG display_absent=" & Boolean'Image
           (Guiyom.Session.Tester.display_instance_is_absent_for_test (session)) &
         " pending=" & Boolean'Image
           (Guiyom.Session.Tester.snapshot_recovery_is_pending (session)) &
         " active=" & Boolean'Image
           (Guiyom.Session.Tester.display_recovery_transition_is_active (session)) &
         " owner_live=" & Boolean'Image
           (Guiyom.Session.Tester.has_live_display_recovery_task (session)) &
         " attempt=" & Natural'Image
           (Guiyom.Session.Tester.display_recovery_attempt_count (session)) &
         " publish_attempt=" & Natural'Image
           (Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count (session)) &
         " publish_success=" & Natural'Image
           (Guiyom.Session.Tester.snapshot_recovery_publish_success_count (session)) &
         " reset=" & Natural'Image(witness.input_resets) &
         " press=" & Natural'Image(witness.native_button_presses) &
         " right=" & Natural'Image(witness.replacement_right_presses));
      Ada.Text_IO.Flush;
    end if;
    require (recovered and then
             witness.input_resets = 2 and then
             witness.native_button_presses = 1 and then
             witness.replacement_right_presses = 1,
             "TS09t: restored snapshot must not replay second old source input");
    target_xid := Interfaces.C.unsigned
      (System.Storage_Elements.To_Integer(after_child.native_handle));
    peer := XCB_API.xcb_connect(Interfaces.C.Strings.Null_Ptr, null);
    require (peer /= XCB_API.NULL_CONNECTION and then
             XCB_API.xcb_connection_has_error(peer) = 0,
             "TS09t: third native source peer connect failed");
    send_real_button (3);
    declare
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (4.0);
    begin
      while Ada.Real_Time.Clock < deadline and then
            witness.native_button_presses < 2
      loop
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test
          (session);
        delay 0.004;
      end loop;
    end;
    require (witness.native_button_presses = 2 and then
             witness.replacement_right_presses = 2 and then
             witness.input_resets = 2,
             "TS09t: only third-generation right input may reach the live Window");
    say ("VALID_AGAIN");
  end if;
  cleanup;
  require (Guiyom.Session.is_closed(session) and then
           not Guiyom.Session.Tester.has_live_display_recovery_task(session),
           "Native server-loss test must finalize Session and retry owners");
  say ("PASS");
exception
  when error : others =>
    begin
      Ada.Text_IO.Put_Line(Ada.Exceptions.Exception_Information(error));
      Ada.Text_IO.Flush;
    exception
      when others => null;
    end;
    if capacity_loss then
      begin
        cleanup;
      exception
        when cleanup_error : others =>
          -- Retained owners must not unwind borrowed callback storage.
          -- Preserve the primary report above and fail-stop this isolated
          -- process; the supervisor owns its external deadline and server.
          begin
            Ada.Text_IO.Put_Line
              ("TS09v cleanup: " &
               Ada.Exceptions.Exception_Information(cleanup_error));
            Ada.Text_IO.Flush;
          exception
            when others => null;
          end;
          GNAT.OS_Lib.OS_Exit(1);
      end;
      -- Even initialization can fail with partial retained ownership before
      -- started is set. Never unwind this isolated mode's owner scope.
      GNAT.OS_Lib.OS_Exit(1);
    end if;
    Ada.Command_Line.Set_Exit_Status(Ada.Command_Line.Failure);
end Test_XCB_Server_Loss;

-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- Opt-in actual ordinary Menu_View probe; owned private Xvfb supervisor only.
with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Real_Time;
with Ada.Text_IO;
with Guiyom;
with Guiyom.Actions;
with Guiyom.Display;
with Guiyom.Display.XCB;
with Guiyom.Display.XCB.Tester;
with Guiyom.Display_Channels;
with Guiyom.Display_Commands;
with Guiyom.Events;
with Guiyom.Session_Internals;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Menus;
with Guiyom.Session;
with Guiyom.Session.Tester;
with Guiyom.Session.XCB_Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Menu_View;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Button_Base;
with Guiyom.Widget.Button;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Guiyom.Window_Control;
with System;
with Interfaces;
with System.Storage_Elements;

procedure Test_Ordinary_Menu_XCB is
  use type Ada.Real_Time.Time;
  use type Guiyom.Window_Identity;
  use type Guiyom.Window_Handle;
  use type Interfaces.Unsigned_64;
  use type Ada.Real_Time.Time_Span;
  use type Guiyom.Coord;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Window_Control.Control_Revision;
  use type Guiyom.Display_Channels.Cancellation_Reason;
  use type Guiyom.Display_Channels.Presentation_Key;
  session : aliased Guiyom.Session.Context;
  initialized : Boolean := False;
  display : access Guiyom.Display.Context'Class := null;
  window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
  model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
  action : Guiyom.Actions.Action_Access := null;
  root, view, column : Guiyom.Widget.Widget_Access := null;
  rows : array (1..2) of Guiyom.Widget.Widget_Access := [others => null];
  actions, selected, witness_clicks : Natural := 0;
  witness_window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
  witness_button : Guiyom.Widget.Button.Button_Access := null;
  hidden_before_action : Boolean := False;
  witness_focus_in, witness_focus_out : Natural := 0;
  witness_key_presses, witness_key_releases, witness_other_keys : Natural := 0;
  witness_keys_valid : Boolean := True;
  expected_alt : Boolean := False;
  admission, queued_first : aliased Guiyom.Display.XCB.Tester.Ordinary_Prepare_Barrier;
  requested_refresh_revision : Guiyom.Window_Control.Control_Revision := 0;
  pressure_raw_before : Natural := 0;
  pressure_key : Guiyom.Display_Channels.Presentation_Key;
  legacy_mode : constant Boolean := Ada.Command_Line.Argument_Count = 3 and then
    Ada.Command_Line.Argument(3) = "--legacy";
  legacy_before : Natural := 0;
  loss_mode : constant Boolean := Ada.Command_Line.Argument_Count = 3 and then
    Ada.Command_Line.Argument(3) = "--loss";

  procedure require (condition : Boolean; message : String) is
  begin
    if not condition then raise Program_Error with message; end if;
  end require;
  procedure say (message : String) is
  begin Ada.Text_IO.Put_Line(message); Ada.Text_IO.Flush; end say;
  procedure wait_for (expected : String) is
    line : constant String := Ada.Text_IO.Get_Line;
  begin require(line = expected, "Unexpected phase: " & line & " wanted " & expected); end;
  procedure activate (data : System.Address) is
  begin
    actions := actions + 1;
    selected := Natural(System.Storage_Elements.To_Integer(data));
    hidden_before_action := not window.is_visible;
  end;
  procedure witness_clicked (sender : access Guiyom.Widget.Button.Object'Class;
    data : System.Address) is
    pragma Unreferenced(sender, data);
  begin witness_clicks := witness_clicks + 1; end;
  function witness_event
    (sender : access Guiyom.Widget.Object'Class;
     ev : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    use Guiyom.Events;
    pragma Unreferenced(sender, user_data);
  begin
    if ev.kind = Focus_In and then ev.source = Native_Input then
      witness_focus_in := witness_focus_in + 1;
    elsif ev.kind = Focus_Out and then ev.source = Native_Input then
      witness_focus_out := witness_focus_out + 1;
    elsif ev.kind in Key_Press | Key_Release then
      if ev.key.logical_key.value /= 16#61# then
        witness_other_keys := witness_other_keys + 1;
      else
        if ev.kind = Key_Press then
          witness_key_presses := witness_key_presses + 1;
        else
          witness_key_releases := witness_key_releases + 1;
        end if;
        witness_keys_valid := witness_keys_valid and then
          ev.source = Native_Input and then ev.window_id = witness_window.get_handle and then
          ev.key.logical_key.model_id = XKB_LOGICAL_KEY_MODEL_V1 and then
          ev.key.logical_key.coverage = Complete and then
          (ev.key.modifiers.standard_known and STANDARD_MOD_ALT) /= 0 and then
          ((ev.key.modifiers.standard_active and STANDARD_MOD_ALT) /= 0) = expected_alt;
      end if;
    end if;
    return False;
  end witness_event;
  procedure configure_legacy (ctx : in out Guiyom.Display.Context'Class) is
  begin
    require(ctx in Guiyom.Display.XCB.Context'Class, "Legacy XCB required");
    Guiyom.Display.XCB.Tester.force_legacy_autorepeat_for_test
      (Guiyom.Display.XCB.Context(ctx));
  end;
  procedure pump is
  begin Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session); end;
  procedure drop (item : in out Guiyom.Widget.Widget_Access) is
    held : constant Guiyom.Widget.Widget_Access := item;
  begin item := null; if held /= null then Guiyom.Widget.release_live(held); end if; end;
  procedure cleanup is
  begin
    witness_button := null;
    if not witness_window.is_null then Guiyom.Widget.Window.destroy(witness_window); end if;
    for row of rows loop drop(row); end loop;
    drop(column); drop(view); drop(root);
    if not window.is_null then Guiyom.Widget.Window.destroy(window); end if;
    Guiyom.Menus.destroy(model);
    Guiyom.Actions.release(action);
    if initialized then
      initialized := False;
      Guiyom.Session.XCB_Runtime_Fixture.finalize(session);
    end if;
    Guiyom.Session.Tester.set_display_startup_hook(session, null);
  end;
  procedure ready is
    deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
    s : Guiyom.Display_Channels.Presentation_Snapshot;
    current : Guiyom.Window_Control.Control_Revision := 0;
    call : Guiyom.Widget.Window.Tester.Active_Call;
    input_pending : Boolean := True;
    input_revision : Guiyom.Window_Control.Control_Revision := 0;
  begin
    loop
      pump;
      s := Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session);
      Guiyom.Display.XCB.Tester.capture_anchor_input_for_test
        (Guiyom.Display.XCB.Context(display.all), window.get_handle,
         input_pending, input_revision);
      declare acquired : Boolean := False; begin
        Guiyom.Widget.Window.Tester.acquire_call_for_test(window, call);
        acquired := True;
        current := Guiyom.Widget.Window.Tester.capture_visible_revision_for_test(call, view);
        acquired := False;
        Guiyom.Widget.Window.Tester.release_call_for_test(call);
      exception when failure : others =>
        declare primary : Ada.Exceptions.Exception_Occurrence; begin
          Ada.Exceptions.Save_Occurrence(primary, failure);
          if acquired then
            begin Guiyom.Widget.Window.Tester.release_call_for_test(call);
            exception when others => null; end;
          end if;
          Ada.Exceptions.Reraise_Occurrence(primary);
        end;
      end;
      exit when s.occupied and then s.committed and then s.native_admitted
        and then not s.logical_terminal and then not s.native_retired
        and then s.native_revision /= 0 and then s.native_revision = current
        and then not input_pending and then input_revision = current
        and then not Guiyom.Widget.Window.Tester.is_layout_pending(window)
        and then rows(2).get_geometry.width > 0 and then rows(2).get_geometry.height > 0;
      require(Ada.Real_Time.Clock < deadline, "Ordinary readiness timeout");
      delay 0.001;
    end loop;
  end;
  procedure report_geometry is
    x, y : Guiyom.Coord;
    r : Guiyom.Rect;
    resource : Guiyom.Display.Resource_Snapshot;
    function physical(value : Guiyom.Coord) return Integer is
      (Guiyom.Display.XCB.Tester.creation_physical_pixel_for_test
        (Guiyom.Display.XCB.Context(display.all), Integer(value)));
  begin
    require(display.snapshot_resource(window.get_handle, resource), "Missing native resource");
    say("XID" & System.Storage_Elements.Integer_Address'Image
      (System.Storage_Elements.To_Integer(resource.native_handle)));
    for i in rows'Range loop
      rows(i).get_absolute_position(x,y); r := rows(i).get_geometry;
      say("ROW" & Integer'Image(i) & Integer'Image(physical(x)) & Integer'Image(physical(y))
        & Integer'Image(physical(r.width)) & Integer'Image(physical(r.height)));
    end loop;
  end;
  procedure refresh_presentation (wait_native : Boolean := True) is
    before : constant Guiyom.Window_Control.Control_Revision :=
      Guiyom.Widget.Window.Tester.control_revision_for_test(window);
    result : Guiyom.Session_Internals.Window_Visibility_Commit;
    command : Guiyom.Display_Commands.Command_Access := null;
  begin
    -- Deterministic internal content-ready transaction fixture, not a new
    -- application API or an invented native Configure/negative receipt.
    result.ordinary := True;
    result.conditional := True;
    result.expected_revision := before;
    result.require_content_ready := True;
    Guiyom.Session.Widget_Bridge.commit_window_visibility
      (session, Guiyom.Widget.Window.Tester.identity_for_test(window), root, True, result);
    require(result.committed and then result.snapshot.identity.revision > before,
      "Content-ready refresh must advance actual Window presentation revision");
    command := new Guiyom.Display_Commands.Command'
      (kind => Guiyom.Display_Commands.Show_Window,
       show_window =>
         (handle => result.snapshot.identity.handle,
          revision => result.snapshot.identity.revision,
          is_modal => result.snapshot.modal,
          parent_handle => result.snapshot.parent_handle,
          activation_mode => result.snapshot.activation_mode,
          position_control => result.position_control,
          content_readiness => result.content_readiness));
    Guiyom.Session.Widget_Bridge.append_command(session, command);
    requested_refresh_revision := result.snapshot.identity.revision;
    if wait_native then
      ready;
      -- ready proves exact current Window/native/input agreement. A real WM
      -- can cause a subsequent same-attempt layout revision during this wait.
      require(Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).native_revision >=
        requested_refresh_revision, "Native refresh must reach requested revision");
    end if;
  end;
  procedure drain_fifo is
    filler : constant Guiyom.Events.Event := (kind => Guiyom.Events.Focus_In, others => <>);
    delivery : Guiyom.Events.Queue.Delivery_Id;
    deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
  begin
    Guiyom.Session.Tester.enqueue_delivered_event_for_test(session, filler, delivery);
    while not Guiyom.Session.Tester.event_delivery_completed_for_test(session, delivery) loop
      pump;
      require(Ada.Real_Time.Clock < deadline, "Fixture FIFO drain timeout");
    end loop;
  end;
  procedure saturate is
    full : Boolean := False;
    filler : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
  begin
    ready;
    -- Drain earlier filler through its actual FIFO delivery receipt.
    drain_fifo;
    -- Positioning/readiness can enqueue after ready. Drain only through the
    -- actual dispatcher; strict saturation still refuses any residual event.
    declare
      deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
      quiet_since : Ada.Real_Time.Time := Ada.Real_Time.Clock;
      prior_raw : Natural := Guiyom.Display.XCB.Tester
        .capture_native_realization_diagnostics(display.all).raw_events;
      now_raw : Natural;
    begin
      loop
        pump;
        now_raw := Guiyom.Display.XCB.Tester
          .capture_native_realization_diagnostics(display.all).raw_events;
        if now_raw /= prior_raw or else
          not Guiyom.Session.Tester.capacity_probe_quiet_for_test(session)
        then
          quiet_since := Ada.Real_Time.Clock;
        end if;
        prior_raw := now_raw;
        exit when Ada.Real_Time.Clock - quiet_since >= Ada.Real_Time.Milliseconds(50);
        require(Ada.Real_Time.Clock < deadline, "Pressure setup did not settle");
        delay 0.001;
      end loop;
    end;
    pressure_key := Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).key;
    Guiyom.Session.Tester.saturate_event_queue_for_test
      (session, filler, full, require_empty => True);
    require(full, "Pressure fixture failed to fill Session FIFO");
    pressure_raw_before := Guiyom.Display.XCB.Tester
      .capture_native_realization_diagnostics(display.all).raw_events;
  end;
  procedure reject_late_show is
    before : constant Guiyom.Window_Control.Control_Revision :=
      Guiyom.Widget.Window.Tester.control_revision_for_test(window);
    refused : Boolean := False;
  begin
    begin window.set_visible(True);
    exception when Guiyom.Widget.Window.Presentation_Unavailable => refused := True;
    end;
    require(refused and then not window.is_visible and then
      Guiyom.Widget.Window.Tester.control_revision_for_test(window) = before,
      "Held terminal debt allowed a replacement Show");
  end;
  procedure wait_pressed is
    deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
  begin
    loop
      pump;
      exit when Guiyom.Widget.Button_Base.Object(rows(1).all).is_pressed;
      require(Ada.Real_Time.Clock < deadline, "Native Space press timeout"); delay 0.001;
    end loop;
  end;
  procedure wait_retired is
    deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
  begin
    loop
      pump;
      exit when not Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).occupied;
      require(Ada.Real_Time.Clock < deadline, "Native retirement timeout"); delay 0.001;
    end loop;
  end;
  procedure wait_held_terminal (expected_actions : Natural := 1) is
    deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
    s : Guiyom.Display_Channels.Presentation_Snapshot;
  begin
    loop
      pump;
      s := Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session);
      exit when not window.is_visible and then s.occupied and then s.logical_terminal
        and then not s.native_retired;
      require(Ada.Real_Time.Clock < deadline, "Held terminal owner timeout"); delay 0.001;
    end loop;
    require(actions = expected_actions, "Cancellation executed an Action");
  end;
  procedure enable_replacement (replacement : in out Guiyom.Display.Context'Class) is
  begin
    require(replacement in Guiyom.Display.XCB.Context'Class, "Replacement must be XCB");
    Guiyom.Display.XCB.Tester.enable_ordinary_menu_for_test
      (Guiyom.Display.XCB.Context(replacement));
  end;
  procedure exercise_loss is
    old_key : constant Guiyom.Display_Channels.Presentation_Key :=
      Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).key;
    old_identity : constant Guiyom.Window_Identity :=
      Guiyom.Widget.Window.Tester.identity_for_test(window);
    starts : constant Natural := Guiyom.Session.Tester.display_recovery_task_start_count(session);
    terminal : Guiyom.Display.Terminal_Failure_Snapshot;
    resource : Guiyom.Display.Resource_Snapshot;
    release_before : Natural;
    recovered : Boolean := False;
  begin
    Guiyom.Session.Tester.set_display_startup_hook(session, enable_replacement'Unrestricted_Access);
    require(Guiyom.Widget.Menu_View.navigate(window, Guiyom.Widget.Menu_View.First_Item),
      "Loss key focus setup failed"); ready; say("LOSS_READY");
    wait_for("LOSS_PRESS"); wait_pressed; drain_fifo;
    release_before := Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics(display.all).direct_key_releases_enqueued;
    say("LOSS_RELEASE_READY");
    wait_for("LOSS_RELEASE");
    declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5); begin
      loop
        exit when Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics(display.all).direct_key_releases_enqueued > release_before;
        require(Ada.Real_Time.Clock < deadline, "Old-source native release was not admitted to FIFO"); delay 0.001;
      end loop;
    end;
    require(actions=0 and then window.is_visible and then
      Guiyom.Widget.Button_Base.Object(rows(1).all).is_pressed,
      "Old release was already dispatched before loss");
    say("LOSS_FIFO_RELEASE before=" & release_before'Image &
      " after=" & Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics(display.all)
        .direct_key_releases_enqueued'Image & " source=" & old_key.source'Image);
    say("LOSS_ARMED"); wait_for("LOSS");
    -- No Session pumping until sticky native failure/cleanup is observed;
    -- recovery can free this exact Display pointer.
    declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5); begin
      loop
        terminal := display.get_terminal_failure;
        exit when terminal.valid and then terminal.pending and then
          Guiyom.Display.XCB.Tester.cleanup_finished_for_test(Guiyom.Display.XCB.Context(display.all));
        require(Ada.Real_Time.Clock < deadline, "Native loss terminal/cleanup timeout"); delay 0.005;
      end loop;
    end;
    require(terminal.generation /= 0 and then terminal.code=5 and then
      display.get_backend_crash_count=0 and then
      Guiyom.Display.XCB.Tester.cleanup_finalize_ok_for_test(Guiyom.Display.XCB.Context(display.all)),
      "Native loss must classify EOF and settle original watches");
    display := null;
    Guiyom.Session.Tester.fail_next_display_recovery_task_allocation(session);
    pump;
    require(Guiyom.Session.Tester.native_source_invalidated_for_test(session) and then
      not window.is_visible and then actions=0 and then
      not Guiyom.Widget.Button_Base.Object(rows(1).all).is_pressed and then
      Guiyom.Session.Tester.display_recovery_task_start_count(session)=starts and then
      not Guiyom.Session.Tester.has_live_display_recovery_task(session),
      "Source loss failed to suppress old release when recovery allocation refused");
    say("LOSS_INVALIDATED");
    declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(8); begin
      loop
        pump;
        exit when Guiyom.Session.Tester.display_instance_is_absent_for_test(session) and then
          Guiyom.Session.Tester.has_live_display_recovery_task(session) and then
          Guiyom.Session.Tester.display_recovery_attempt_count(session)>=1;
        require(Ada.Real_Time.Clock < deadline, "Lost source did not detach for retry"); delay 0.01;
      end loop;
    end;
    require(not window.is_visible and then actions=0 and then
      Guiyom.Widget.Window.Tester.identity_for_test(window)=old_identity and then
      Guiyom.Session.Tester.display_recovery_task_start_count(session)=starts+1,
      "Loss replaced identity or duplicated recovery owner");
    say("LOST"); wait_for("RESTORED");
    declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(12); begin
      loop
        pump;
        if not Guiyom.Session.Tester.display_instance_is_absent_for_test(session) then
          display := Guiyom.Session.Tester.get_display_for_test(session);
          if display /= null then
            recovered := display.snapshot_resource(window.get_handle,resource) and then
              resource.owner_identity=old_identity and then not display.get_terminal_failure.valid and then
              not Guiyom.Session.Tester.snapshot_recovery_is_pending(session) and then
              Guiyom.Session.Tester.control_channel_is_empty_and_balanced_for_test(session);
          end if;
        end if;
        exit when recovered;
        -- A subsequent recovery opportunity could retire a failed replacement.
        display := null;
        require(Ada.Real_Time.Clock < deadline, "Replacement source restoration timeout"); delay 0.01;
      end loop;
    end;
    require(not window.is_visible and then actions=0 and then
      not Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).occupied and then
      Guiyom.Session.Tester.display_recovery_task_start_count(session)=starts+1,
      "Recovery automatically replayed old ordinary attempt");
    say("RESTORED_HIDDEN"); wait_for("SHOW_RESTORED");
    window.set_visible(True); ready;
    require(Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).key.source /= old_key.source,
      "New Show reused old source authority");
    say("LOSS_NEW_SOURCE old=" & old_key.source'Image & " new=" &
      Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).key.source'Image);
    report_geometry; say("RESTORED_READY"); wait_for("SELECT_RESTORED");
    declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5); begin
      while actions=0 loop pump; require(Ada.Real_Time.Clock < deadline, "Restored selection timeout"); delay 0.001; end loop;
    end;
    wait_retired;
    require(actions=1 and then selected=2 and then hidden_before_action and then not window.is_visible,
      "New source fresh pair must select once after Hide");
    say("RESTORED_SELECTED"); wait_for("QUIT");
  end;
begin
  require((Ada.Command_Line.Argument_Count = 2 or else loss_mode or else legacy_mode) and then
    Ada.Command_Line.Argument(1) = "--isolated-xvfb", "Private Xvfb supervisor required");
  if legacy_mode then
    Guiyom.Session.Tester.set_display_startup_hook(session, configure_legacy'Unrestricted_Access);
  end if;
  Guiyom.Session.XCB_Runtime_Fixture.initialize(session); initialized := True;
  display := Guiyom.Session.Tester.get_display_for_test(session);
  require(display.all in Guiyom.Display.XCB.Context'Class, "XCB required");
  if legacy_mode then
    require(not Guiyom.Display.XCB.Tester.detectable_autorepeat_for_test
      (Guiyom.Display.XCB.Context(display.all)), "Legacy mode not retained");
    say("LEGACY_CONFIRMED");
  end if;
  Guiyom.Display.XCB.Tester.enable_ordinary_menu_for_test(Guiyom.Display.XCB.Context(display.all));
  for i in 1..2 loop
    action := Guiyom.Actions.create(name => "ordinary" & Integer'Image(i),
      callback => activate'Unrestricted_Access,
      user_data => System.Storage_Elements.To_Address(System.Storage_Elements.Integer_Address(i)));
    Guiyom.Menus.append_item(model.all, "Ordinary item" & Integer'Image(i), action);
    action := null;
  end loop;
  window := Guiyom.Widget.Menu_View.create_measured_window(session'Unchecked_Access, model,
    (260,120), "Guiyom ordinary native probe", policy => (role => Guiyom.Ordinary_Menu_Window));
  Guiyom.Menus.destroy(model);
  window.set_activation_mode(Guiyom.No_Activate);
  require(window.request_position(180,160), "Absolute placement unavailable");
  root := Guiyom.Widget.Window.Tester.retain_widget_for_test(window);
  view := Guiyom.Widget.Tester.retain_child_for_test(root.all,1);
  column := Guiyom.Widget.Tester.retain_child_for_test(view.all,1);
  for i in rows'Range loop rows(i) := Guiyom.Widget.Tester.retain_child_for_test(column.all,i); end loop;
  say("BOOT"); wait_for("SHOW"); window.set_visible(True); ready; report_geometry; say("READY");
  if loss_mode then exercise_loss; cleanup; say("DONE"); return; end if;
  wait_for("SELECT");
  declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5); begin
    while actions = 0 loop pump; require(Ada.Real_Time.Clock < deadline, "Selection timeout"); delay 0.001; end loop;
  end;
  wait_retired;
  require(actions=1 and then selected=2 and then hidden_before_action and then not window.is_visible,
    "Selection must run once after Hide"); say("SELECTED");
  wait_for("SHOW_OUTSIDE"); window.set_visible(True); ready; say("OUTSIDE_READY");
  wait_for("OUTSIDE_PRESS"); wait_held_terminal; reject_late_show; say("HELD_OUTSIDE");
  wait_for("OUTSIDE_RELEASE"); wait_retired; require(actions=1, "Outside release Action"); say("OUTSIDE_RETIRED");
  wait_for("SHOW_PRESSURE"); window.set_visible(True); ready; say("PRESSURE_POSITION");
  wait_for("ARM_PRESSURE"); saturate; say("PRESSURE_READY");
  wait_for("PRESSURE_PRESS");
  declare
    deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
    d : Guiyom.Display.XCB.Tester.Native_Realization_Diagnostics;
    prior_callbacks : Natural;
    s : Guiyom.Display_Channels.Presentation_Snapshot;
  begin
    loop
      d := Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics(display.all);
      exit when Guiyom.Display.XCB.Tester.native_input_ingress_blocked_for_test
        (Guiyom.Display.XCB.Context(display.all)) and then d.raw_events > pressure_raw_before;
      require(Ada.Real_Time.Clock < deadline, "Real ordinary press did not block under full FIFO");
      delay 0.001;
    end loop;
    prior_callbacks := d.xcb_watch_callbacks;
    delay 0.08;
    require(Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics(display.all)
      .xcb_watch_callbacks = prior_callbacks, "Pressure watch busy-spun");
    s := Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session);
    require(s.occupied and then s.key = pressure_key and then s.native_admitted and then not s.logical_terminal
      and then s.cancellation = Guiyom.Display_Channels.No_Cancellation
      and then window.is_visible and then actions=1, "Healthy FIFO pressure cancelled menu");
    window.set_visible(False);
    s := Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session);
    require(not window.is_visible and then s.occupied and then s.key = pressure_key and then s.logical_terminal
      and then not s.native_retired and then actions=1, "Pressure Hide dropped held debt");
    reject_late_show;
  end;
  say("PRESSURE_HIDDEN");
  wait_for("PRESSURE_RELEASE"); wait_retired;
  require(actions=1, "Staged old press/release selected after Hide"); say("PRESSURE_RETIRED");

  wait_for("SHOW_PRESSURE_OUTSIDE"); window.set_visible(True); ready; say("PRESSURE_OUTSIDE_POSITION");
  wait_for("ARM_PRESSURE_OUTSIDE"); saturate; say("PRESSURE_OUTSIDE_READY");
  wait_for("PRESSURE_OUTSIDE_PRESS");
  declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5); begin
    loop
      exit when Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).cancellation =
        Guiyom.Display_Channels.Outside_Input;
      require(Ada.Real_Time.Clock < deadline, "Full FIFO lost native outside cancellation");
      delay 0.001;
    end loop;
  end;
  require(Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).key = pressure_key,
    "Full FIFO outside cancellation replaced source/attempt");
  wait_held_terminal; reject_late_show; say("PRESSURE_OUTSIDE_HIDDEN");
  wait_for("PRESSURE_OUTSIDE_RELEASE"); wait_retired;
  require(actions=1, "Full FIFO outside release Action"); say("PRESSURE_OUTSIDE_RETIRED");
  wait_for("SHOW_ESCAPE"); window.set_visible(True); ready; say("ESCAPE_READY");
  wait_for("ESCAPE_PRESS"); wait_held_terminal; say("HELD_ESCAPE");
  wait_for("ESCAPE_RELEASE"); wait_retired; require(actions=1, "Escape release Action"); say("ESCAPE_RETIRED");
  wait_for("SHOW_HELD"); window.set_visible(True);
  require(Guiyom.Widget.Menu_View.navigate(window, Guiyom.Widget.Menu_View.First_Item),
    "Held key focus setup failed"); ready; say("HELD_READY");
  wait_for("HIDE_HELD"); wait_pressed; window.set_visible(False);
  wait_held_terminal; say("HELD_HIDDEN");
  wait_for("RELEASE_HELD"); wait_retired;
  require(actions=1, "Explicit Hide release Action"); say("HELD_RETIRED");

  wait_for("SHOW_REFRESH"); window.set_visible(True);
  require(Guiyom.Widget.Menu_View.navigate(window, Guiyom.Widget.Menu_View.First_Item),
    "Refresh key focus setup failed"); ready; say("REFRESH_PRESS_READY");
  wait_for("REFRESH_HELD"); wait_pressed; ready;
  refresh_presentation;
  -- This internal transaction fixture does not synthesize Widget retirement. Move focus away and
  -- back explicitly, so the oracle detects a NEW press caused by old repeat,
  -- not the harmless old Widget pressed state.
  require(Guiyom.Widget.Menu_View.navigate(window, Guiyom.Widget.Menu_View.Next_Item),
    "Refresh focus-away failed");
  require(Guiyom.Widget.Menu_View.navigate(window, Guiyom.Widget.Menu_View.First_Item),
    "Refresh focus-back failed");
  require(not Guiyom.Widget.Button_Base.Object(rows(1).all).is_pressed,
    "Refresh repeat oracle did not clear old Widget press state");
  legacy_before := Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics
    (display.all).legacy_repeats_filtered;
  say("REFRESH_READY");
  wait_for("CHECK_REPEAT");
  declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Milliseconds(300); begin
    loop pump; exit when Ada.Real_Time.Clock >= deadline; delay 0.001; end loop;
  end;
  if legacy_mode then
    declare
      deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
      observed : Natural;
    begin
      loop
        pump;
        observed := Guiyom.Display.XCB.Tester.capture_native_realization_diagnostics
          (display.all).legacy_repeats_filtered;
        exit when observed > legacy_before;
        require(Ada.Real_Time.Clock < deadline, "No actual Guiyom legacy repeat filtered");
        delay 0.001;
      end loop;
      say("LEGACY_FILTERED before=" & legacy_before'Image & " after=" & observed'Image);
    end;
  end if;
  require(actions=1 and then not Guiyom.Widget.Button_Base.Object(rows(1).all).is_pressed,
    "Held pre-refresh key acquired new semantic authority");
  window.set_visible(False); wait_held_terminal; say("REFRESH_HIDDEN");
  wait_for("RELEASE_REFRESH"); wait_retired;
  require(actions=1, "Refresh key release Action"); say("REFRESH_RETIRED");

  wait_for("SHOW_PARTIAL");
  Guiyom.Display.XCB.Tester.hold_ordinary_prepare
    (Guiyom.Display.XCB.Context(display.all), admission);
  window.set_visible(True);
  declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5); begin
    while not Guiyom.Display.XCB.Tester.ordinary_prepare_entered(admission) loop
      pump;
      require(Ada.Real_Time.Clock < deadline, "Pointer admission timeout"); delay 0.001;
    end loop;
  end;
  say("PARTIAL_READY");
  wait_for("PARTIAL_PRESS");
  Guiyom.Display.XCB.Tester.release_ordinary_prepare(admission);
  wait_held_terminal;
  require(Guiyom.Display.XCB.Tester.ordinary_prepare_completed(admission),
    "Partial admission barrier did not complete");
  require(not Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).native_admitted,
    "Refused keyboard acquisition must never admit native presentation");
  say("HELD_PARTIAL");
  wait_for("PARTIAL_RELEASE"); wait_retired;
  require(actions=1, "Partial admission release Action"); say("PARTIAL_RETIRED");
  wait_for("SHOW_QUEUED"); window.set_visible(True);
  require(Guiyom.Widget.Menu_View.navigate(window, Guiyom.Widget.Menu_View.First_Item),
    "Queued-first focus setup failed"); ready;
  Guiyom.Display.XCB.Tester.hold_ordinary_prepare
    (Guiyom.Display.XCB.Context(display.all), queued_first);
  refresh_presentation(wait_native => False);
  declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5); begin
    while not Guiyom.Display.XCB.Tester.ordinary_prepare_entered(queued_first) loop
      pump; require(Ada.Real_Time.Clock < deadline, "Refresh prepare boundary timeout"); delay 0.001;
    end loop;
  end;
  say("QUEUED_READY");
  wait_for("QUEUED_PRESS");
  Guiyom.Display.XCB.Tester.release_ordinary_prepare(queued_first);
  ready;
  say("QUEUED_REVISION requested=" & requested_refresh_revision'Image &
    " admitted=" & Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).native_revision'Image &
    " completed=" & Guiyom.Display.XCB.Tester.ordinary_prepare_completed(queued_first)'Image);
  require(Guiyom.Display.XCB.Tester.ordinary_prepare_completed(queued_first) and then
    Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).native_revision >=
      requested_refresh_revision, "Queued-first current refresh did not finish");
  require(actions=1 and then window.is_visible and then
    not Guiyom.Widget.Button_Base.Object(rows(1).all).is_pressed,
    "Queued first press gained read-through semantic authority");
  say("QUEUED_OPEN");
  wait_for("CHECK_QUEUED_REPEAT");
  declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Milliseconds(300); begin
    loop pump; exit when Ada.Real_Time.Clock >= deadline; delay 0.001; end loop;
  end;
  require(actions=1 and then window.is_visible and then
    not Guiyom.Widget.Button_Base.Object(rows(1).all).is_pressed,
    "Queued first press acquired authority through later repeat");
  say("QUEUED_BLOCKED");
  wait_for("FRESH_PAIR");
  declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5); begin
    while actions < 2 loop pump; require(Ada.Real_Time.Clock < deadline, "Fresh Space activation timeout"); delay 0.001; end loop;
  end;
  wait_retired;
  require(actions=2 and then selected=1 and then hidden_before_action and then not window.is_visible,
    "Fresh post-release Space pair must activate exactly once after Hide");
  say("QUEUED_SELECTED");
  wait_for("SHOW_PREHELD"); window.set_visible(True);
  require(Guiyom.Widget.Menu_View.navigate(window, Guiyom.Widget.Menu_View.First_Item),
    "Preheld key focus setup failed"); ready; say("PREHELD_READY");
  wait_for("PREHELD_RELEASE");
  declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Milliseconds(300); begin
    loop pump; exit when Ada.Real_Time.Clock >= deadline; delay 0.001; end loop;
  end;
  require(actions=2 and then window.is_visible and then
    not Guiyom.Widget.Button_Base.Object(rows(1).all).is_pressed,
    "Pre-menu orphan release activated a row");
  say("PREHELD_BLOCKED");
  wait_for("PREHELD_FRESH");
  declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5); begin
    while actions < 3 loop pump; require(Ada.Real_Time.Clock < deadline, "Preheld fresh pair timeout"); delay 0.001; end loop;
  end;
  wait_retired;
  require(actions=3 and then selected=1 and then hidden_before_action and then not window.is_visible,
    "Fresh pair after preheld release must select once after Hide");
  say("PREHELD_SELECTED");

  wait_for("CREATE_OWN_WINDOW");
  witness_window := Guiyom.Widget.Window.create(session'Unchecked_Access,(220,100),"Guiyom own input witness");
  witness_window.set_activation_mode(Guiyom.No_Activate);
  require(witness_window.request_position(350,150), "Witness placement unavailable");
  witness_button := Guiyom.Widget.Button.create("Own-window witness");
  witness_button.set_click_handler(witness_clicked'Unrestricted_Access);
  witness_button.add_listener(Guiyom.Events.Focus_In, witness_event'Unrestricted_Access);
  witness_button.add_listener(Guiyom.Events.Focus_Out, witness_event'Unrestricted_Access);
  witness_button.add_listener(Guiyom.Events.Key_Press, witness_event'Unrestricted_Access);
  witness_button.add_listener(Guiyom.Events.Key_Release, witness_event'Unrestricted_Access);
  witness_window.add_child(Guiyom.Widget.Widget_Access(witness_button));
  witness_window.set_visible(True);
  declare
    deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
    x,y : Guiyom.Coord;
    r : Guiyom.Rect;
    function physical(value : Guiyom.Coord) return Integer is
      (Guiyom.Display.XCB.Tester.creation_physical_pixel_for_test
        (Guiyom.Display.XCB.Context(display.all),Integer(value)));
  begin
    loop
      pump;
      r := witness_button.get_geometry;
      exit when not Guiyom.Widget.Window.Tester.is_layout_pending(witness_window)
        and then r.width > 0 and then r.height > 0;
      require(Ada.Real_Time.Clock < deadline,"Witness layout timeout"); delay 0.001;
    end loop;
    witness_button.get_absolute_position(x,y);
    say("WITNESS_ROW" & Integer'Image(physical(x)) & Integer'Image(physical(y)) &
      Integer'Image(physical(r.width)) & Integer'Image(physical(r.height)));
  end;
  say("OWN_WINDOW_READY");
  wait_for("SHOW_OWN_WINDOW"); window.set_visible(True); ready; say("OWN_MENU_READY");
  wait_for("OWN_WINDOW_PRESS"); wait_held_terminal(expected_actions => 3); reject_late_show;
  require(witness_clicks=0 and then not witness_button.is_pressed,
    "Other own Window received owned press"); say("OWN_WINDOW_HELD");
  wait_for("OWN_WINDOW_RELEASE"); wait_retired; drain_fifo;
  require(actions=3 and then witness_clicks=0 and then not witness_button.is_pressed,"Other own Window received consumed release");
  say("OWN_WINDOW_RETIRED");
  wait_for("OWN_WINDOW_FRESH_PRESS");
  declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5); begin
    while not witness_button.is_pressed loop
      pump; require(Ada.Real_Time.Clock < deadline, "Own Window fresh press timeout"); delay 0.001;
    end loop;
  end;
  require(witness_clicks=0 and then actions=3, "Old own-window release masked fresh pair");
  say("OWN_WINDOW_FRESH_PRESSED");
  wait_for("OWN_WINDOW_FRESH_RELEASE");
  declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5); begin
    while witness_clicks=0 loop pump; require(Ada.Real_Time.Clock < deadline,"Own Window positive control timeout"); delay 0.001; end loop;
  end;
  drain_fifo;
  require(witness_clicks=1 and then actions=3 and then not witness_button.is_pressed,
    "Own Window positive pair must activate once");
  require(not Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).occupied,
    "Foreign grab fixture requires complete ordinary retirement");
  witness_window.request_widget_focus(Guiyom.Widget.Widget_Access(witness_button));
  say("FOREIGN_READY"); wait_for("FOREIGN_FOCUS"); drain_fifo;
  say("FOREIGN_FOCUS_ACK");
  for phase in 1..2 loop
    expected_alt := phase = 1;
    declare
      old_in : Natural;
      old_out : constant Natural := witness_focus_out;
      deadline : Ada.Real_Time.Time;
    begin
      say("FOREIGN_PHASE_READY");
      wait_for("FOREIGN_GRABBED");
      deadline := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
      while witness_focus_out = old_out loop
        pump; require(Ada.Real_Time.Clock < deadline, "Foreign Grab native Focus_Out timeout"); delay 0.001;
      end loop;
      -- The initial real focus request may still have been in native ingress
      -- when the earlier FIFO marker completed. Focus_Out is its ordered boundary.
      old_in := witness_focus_in;
      say("FOREIGN_GRAB_ACK");
      wait_for("FOREIGN_TRANSITION"); drain_fifo;
      require(witness_other_keys=0, "Foreign-grab Alt transition reached Guiyom");
      say("FOREIGN_TRANSITION_ACK");
      wait_for("FOREIGN_RETURNED");
      deadline := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
      while witness_focus_in = old_in loop
        pump; require(Ada.Real_Time.Clock < deadline, "Foreign Ungrab native Focus_In timeout"); delay 0.001;
      end loop;
      require(witness_button.is_focused, "Foreign Ungrab lost logical Widget focus");
      say("FOREIGN_RETURN_ACK");
      wait_for("FOREIGN_SENTINEL");
      deadline := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
      while witness_key_presses < phase or else witness_key_releases < phase loop
        pump; require(Ada.Real_Time.Clock < deadline, "Foreign-grab key sentinel timeout"); delay 0.001;
      end loop;
      drain_fifo;
      require(witness_key_presses=phase and then witness_key_releases=phase and then
        witness_other_keys=0 and then witness_keys_valid and then witness_clicks=1 and then actions=3,
        "Foreign-grab Alt/XKB reseed failed or duplicate key/Action");
      say("FOREIGN_RESEEDED alt=" & expected_alt'Image);
      say("FOREIGN_SENTINEL_ACK");
    end;
  end loop;
  witness_button := null; Guiyom.Widget.Window.destroy(witness_window);
  say("OWN_WINDOW_DONE");

  wait_for("SHOW_DESTROY"); window.set_visible(True); ready; say("DESTROY_READY");
  wait_for("DESTROY_PRESS"); wait_held_terminal(expected_actions => 3);
  declare
    old_handle : constant Guiyom.Window_Handle := window.get_handle;
    resource : Guiyom.Display.Resource_Snapshot;
    deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
  begin
    -- Release introspection-only test borrows before asking real destruction.
    for row of rows loop drop(row); end loop;
    drop(column); drop(view); drop(root);
    Guiyom.Widget.Window.destroy(window);
    require(window.is_null and then
      Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).occupied and then
      not Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).native_retired,
      "Window destruction discarded Context-owned release debt");
    say("HELD_DESTROYED");
    loop
      pump;
      exit when not display.snapshot_resource(old_handle, resource);
      require(Ada.Real_Time.Clock < deadline, "Native resource retirement timeout"); delay 0.001;
    end loop;
    require(Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).occupied and then
      not Guiyom.Session.Tester.ordinary_presentation_snapshot_for_test(session).native_retired,
      "Native destruction discarded held Context debt");
    say("NATIVE_DESTROY_QUEUED");
  end;
  wait_for("DESTROY_RELEASE"); wait_retired;
  require(actions=3, "Destroyed presentation release Action"); say("DESTROY_RETIRED");
  wait_for("QUIT"); cleanup; say("DONE");
exception when failure : others =>
  Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information(failure));
  begin cleanup; exception when others => null; end;
  Ada.Command_Line.Set_Exit_Status(Ada.Command_Line.Failure);
end Test_Ordinary_Menu_XCB;

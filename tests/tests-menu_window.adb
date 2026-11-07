with Guiyom.Display_Channels;
with Guiyom.Widget.Menu_View.Construction;
with Guiyom.Widget.Window.Construction;
with Guiyom.Display.Command_Execution;
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Raster_Allocation;
with Guiyom.Render_Commands;
with Guiyom.Render_Resources;
with Guiyom.Theme;
with Guiyom.Snapshot;
with Guiyom.Display_Commands;
with Ada.Exceptions;
with Ada.Containers;
with Clair.Status;
with Guiyom.Renderer;
with Guiyom.Renderer.Skia;
with Guiyom.Renderer_Factory;
with Guiyom.Widget.Scroll_Area.Prepared;
with Ada.Real_Time;
with Ada.Command_Line;
with Ada.Text_IO;
with GNAT.OS_Lib;
with Guiyom.Session.Tester;
with Guiyom.Protocol.Window_Lifecycle;
with Interfaces;
with Clair.Test.Assertions;
with Guiyom.Actions;
with Guiyom.Events;
with Guiyom.Protocol.Window_Control;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window.Tester;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Display.Reference_Provider;
with Guiyom.Menus;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Widget.Menu_View;
with Guiyom.Widget.Layout.Numeric_Admission;
with Guiyom.Widget.Layout.Box;
with Guiyom.Widget.Menu_View.Tester;
with Guiyom.Widget.Menu_Item_View;
with Guiyom.Widget.Menu_Item_View.Planning;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout.Numeric_Evidence;
with Guiyom.Widget.Label;
with Guiyom.Widget.Label.Tester;
with Guiyom.Widget.Label.Presentation;
with Guiyom.Widget.Button_Base;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Scroll_Bar;
with Guiyom.Widget.Scroll_Bar.Tester;
with Guiyom.Widget.Window;
with System;
with System.Address_To_Access_Conversions;

package body Tests.Menu_Window is
  use Guiyom.Widget.Menu_View;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Coord;
  use type Guiyom.Size;
  use type Guiyom.Rect;
  use type Guiyom.Display_Commands.Kind;
  use type Guiyom.Display_Commands.Command_Access;
  use type Guiyom.Window_Surface_Observation_Sequence;
  use type Interfaces.Unsigned_64;
  use type Interfaces.Integer_64;
  use type Guiyom.Protocol.Window_Control.Control_Revision;
  type Window_Access is access all Guiyom.Widget.Window.Handle;
  type Callback_Mode is (Count_Only, Reopen, Destroy_Window, Raise_Failure, Destroy_And_Raise);
  type Reset_Mode is (Reset_Idle, Reset_Count, Reset_Reopen, Reset_Refocus, Reset_Destroy, Reset_Raise);
  type State is record
    window : Window_Access := null;
    focus_count : Natural := 0;
    reset_count : Natural := 0;
    reset_off_lock : Boolean := False;
    reset_behavior : Reset_Mode := Reset_Idle;
    focus_a, focus_b : Guiyom.Widget.Widget_Access := null;
    count : Natural := 0;
    destroyed : Natural := 0;
    hidden_before_action : Boolean := False;
    mode : Callback_Mode := Count_Only;
  end record;
  package Convert is new System.Address_To_Access_Conversions (State);

  type Retirement_Probe is new Guiyom.Widget.Object with record
    armed : Boolean := False;
    failures : access Natural := null;
  end record;
  type Retirement_Probe_Access is access all Retirement_Probe;
  overriding procedure on_input_retired_locked
    (self : in out Retirement_Probe;
     scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean);
  overriding procedure on_input_retired_locked
    (self : in out Retirement_Probe;
     scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean) is
    pragma Unreferenced (scope, repaint_needed);
  begin
    if self.armed then
      -- Keep armed: any illicit retry must raise again, not silently pass.
      self.failures.all := self.failures.all + 1;
      raise Program_Error with "menu-window partial retirement failure";
    end if;
  end on_input_retired_locked;

  procedure execute (data : System.Address) is
    state : constant Convert.Object_Pointer := Convert.to_pointer (data);
  begin
    state.count := state.count + 1;
    state.hidden_before_action := not state.window.is_visible;
    case state.mode is
      when Count_Only => null;
      when Reopen => state.window.set_visible (True);
      when Destroy_Window => Guiyom.Widget.Window.destroy (state.window.all);
      when Raise_Failure => raise Program_Error with "menu-window Action failure";
      when Destroy_And_Raise =>
        Guiyom.Widget.Window.destroy (state.window.all);
        raise Program_Error with "menu-window primary Action failure";
    end case;
  end execute;

  function reopen_on_focus
    (sender : access Guiyom.Widget.Object'class;
     ev : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma Unreferenced (sender, ev);
    state : constant Convert.Object_Pointer := Convert.to_pointer (user_data);
  begin
    state.focus_count := state.focus_count + 1;
    if state.focus_count = 1 then
      state.window.set_visible (False);
      state.window.set_visible (True);
    end if;
    return False;
  end reopen_on_focus;

  procedure execute_detached (data : System.Address) is
    state : constant Convert.Object_Pointer := Convert.to_pointer(data);
  begin
    state.count := state.count + 1;
  end execute_detached;

  function on_content_reset
    (sender : access Guiyom.Widget.Object'class;
     ev : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma Unreferenced(ev);
    state : constant Convert.Object_Pointer := Convert.to_pointer(user_data);
    mode : constant Reset_Mode := state.reset_behavior;
  begin
    state.reset_behavior := Reset_Idle;
    if mode = Reset_Idle then return False; end if;
    state.reset_count := state.reset_count + 1;
    state.reset_off_lock := not Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(sender.all);
    case mode is
      when Reset_Idle | Reset_Count => null;
      when Reset_Reopen =>
        state.window.set_visible(False);
        state.window.set_visible(True);
        state.window.request_widget_focus(state.focus_a);
      when Reset_Refocus =>
        state.window.request_widget_focus(state.focus_b);
        state.window.request_widget_focus(state.focus_a);
      when Reset_Destroy => Guiyom.Widget.Window.destroy(state.window.all);
      when Reset_Raise => raise Program_Error with "compact visibility reset failure";
    end case;
    return False;
  end on_content_reset;

  procedure destroy_action (data : System.Address) is
    state : constant Convert.Object_Pointer := Convert.to_pointer (data);
  begin
    state.destroyed := state.destroyed + 1;
    if state.mode = Destroy_And_Raise then
      raise Constraint_Error with "menu-window secondary destroy failure";
    end if;
  end destroy_action;

  procedure run_flow
    (reporter : in out Clair.Test.Reporter.Context;
     mode : Callback_Mode)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : aliased Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    state : aliased Tests.Menu_Window.State := (mode => mode, others => <>);
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action : Guiyom.Actions.Action_Access := null;
    failed : Boolean := False;
    accepted : Boolean;
    procedure cleanup is
    begin
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      Guiyom.Menus.destroy (model);
      Guiyom.Actions.release (action);
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    state.window := window'Unchecked_Access;
    action := Guiyom.Actions.create
      (name => "standalone", callback => execute'Access, user_data => state'Address, destroy_cb => destroy_action'Access);
    Guiyom.Menus.append_item (model.all, "Action", action);
    action := null;
    Guiyom.Menus.append_separator (model.all);
    Guiyom.Menus.append_item (model.all, "Disabled", null);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported
      (Guiyom.Session.Widget_Bridge.get_display (session).all, True);
    window := create_window (session'Unchecked_Access, model, (320, 180));
    Guiyom.Menus.destroy (model);
    Clair.Test.Assertions.assert_true (reporter,
      not window.is_visible and then state.destroyed = 0,
      "Standalone construction stays hidden and retains source Actions.");
    for command in Navigation_Command loop
      Clair.Test.Assertions.assert_true (reporter, not navigate (window, command),
        "Hidden standalone Window rejects semantic commands.");
    end loop;
    window.set_visible (True);
    Clair.Test.Assertions.assert_true (reporter, navigate (window, First_Item),
      "First chooses eligible row through existing Window focus.");
    Clair.Test.Assertions.assert_true (reporter, navigate (window, Next_Item)
      and then navigate (window, Previous_Item)
      and then navigate (window, Last_Item),
      "Navigation skips separator/disabled rows and remains scoped.");
    Clair.Test.Assertions.assert_true (reporter, navigate (window, Dismiss)
      and then not window.is_visible and then state.count = 0,
      "Dismiss hides without Action.");
    window.set_visible (True);
    accepted := navigate (window, First_Item);
    Clair.Test.Assertions.assert_true (reporter, accepted, "Reopen can select again.");
    begin
      accepted := navigate (window, Activate_Current);
    exception when Program_Error =>
      if mode /= Raise_Failure then raise; end if;
      failed := True;
    end;
    Clair.Test.Assertions.assert_true (reporter,
      state.count = 1 and then state.hidden_before_action,
      "Action executes exactly once after logical Hide.");
    case mode is
      when Count_Only =>
        Clair.Test.Assertions.assert_true (reporter,
          accepted and then not window.is_visible
          and then not navigate (window, Activate_Current),
          "Repeated activation of hidden presentation does nothing.");
      when Reopen =>
        Clair.Test.Assertions.assert_true (reporter, accepted and then window.is_visible,
          "No trailing Hide closes callback's newer Show.");
      when Destroy_Window =>
        Clair.Test.Assertions.assert_true (reporter, accepted and then window.is_null,
          "Callback may destroy its Window before command unwinds.");
      when Raise_Failure =>
        Clair.Test.Assertions.assert_true (reporter, failed and then not window.is_visible,
          "Action failure propagates without resurrecting presentation.");
      when Destroy_And_Raise => raise Program_Error with "isolated probe only";
    end case;
    cleanup;
    Clair.Test.Assertions.assert_true (reporter, state.destroyed = 1,
      "Window teardown releases Action exactly once.");
  exception when others =>
    begin cleanup; exception when others => null; end;
    raise;
  end run_flow;

  procedure test_ordinary_terminal_order
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : aliased Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    state : aliased Tests.Menu_Window.State;
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action : Guiyom.Actions.Action_Access := null;
    display : access Guiyom.Display.Context'class;
    receipt : Guiyom.Display_Channels.Presentation_Snapshot;
    revision : Guiyom.Protocol.Window_Control.Control_Revision;
    accepted, rejected, injected, saturated : Boolean := False;
    procedure cancel_after_selection_precheck is
    begin
      Guiyom.Display.Reference_Provider.cancel_ordinary
        (display.all, receipt.key, revision,
         Guiyom.Display_Channels.Outside_Input, injected);
    end cancel_after_selection_precheck;
    procedure show_and_admit is
    begin
      window.set_visible (True);
      accepted := navigate (window, First_Item);
      Clair.Test.Assertions.assert_true (reporter, accepted, "Ordinary menu selects eligible row");
      receipt := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
      revision := Guiyom.Widget.Window.Tester.control_revision_for_test (window);
      Guiyom.Display.Reference_Provider.admit_ordinary
        (display.all, receipt.key, revision, accepted);
      Clair.Test.Assertions.assert_true (reporter, accepted, "Exact Reference native admission");
    end show_and_admit;
    procedure native_space (event_revision : Guiyom.Protocol.Window_Control.Control_Revision) is
      payload : constant Guiyom.Events.Key_Event :=
        (logical_key => (standard => Guiyom.Events.Standard_Space,
          coverage => Guiyom.Events.Complete, others => <>), others => <>);
    begin
      for pressed in Boolean loop
        declare
          ev : aliased constant Guiyom.Events.Event :=
            (if not pressed then
              (kind => Guiyom.Events.Key_Press, key => payload,
               source => Guiyom.Events.Native_Input,
               presentation_revision => event_revision, others => <>)
             else
              (kind => Guiyom.Events.Key_Release, key => payload,
               source => Guiyom.Events.Native_Input,
               presentation_revision => event_revision, others => <>));
        begin
          Guiyom.Widget.Window.Tester.dispatch_event_for_test(window, ev.kind, ev'Access);
        end;
      end loop;
    end native_space;
    procedure retire is
    begin
      Guiyom.Display.Reference_Provider.retire_ordinary (display.all, receipt.key);
    end retire;
    procedure cleanup is
    begin
      if not window.is_null then
        Guiyom.Widget.Window.Tester.configure_ordinary_visibility_test (window);
        Guiyom.Widget.Window.destroy (window);
      end if;
      Guiyom.Menus.destroy (model);
      Guiyom.Actions.release (action);
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    state.window := window'Unchecked_Access;
    action := Guiyom.Actions.create
      ("ordinary", execute'Access, state'Address, destroy_action'Access);
    Guiyom.Menus.append_item (model.all, "Action", action);
    action := null;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    display := Guiyom.Session.Widget_Bridge.get_display (session);
    begin
      window := create_window (session'Unchecked_Access, model, (320, 180),
        policy => (role => Guiyom.Ordinary_Menu_Window));
    exception when Guiyom.Widget.Window.Unsupported_Creation_Policy => rejected := True; end;
    Clair.Test.Assertions.assert_true (reporter, rejected and then window.is_null and then
      state.destroyed = 0, "Unsupported ordinary role leaves caller Action/model ownership intact");
    rejected := False;
    begin
      window := create_window (session'Unchecked_Access, model, (320, 180),
        policy => Guiyom.DEFAULT_WINDOW_CREATION_POLICY);
    exception when Constraint_Error => rejected := True; end;
    Clair.Test.Assertions.assert_true (reporter, rejected and then window.is_null and then
      state.destroyed = 0, "Ordinary toplevel policy cannot silently substitute for menu semantics");
    Guiyom.Display.Reference_Provider.set_ordinary_menu_creation_supported (display.all, True);
    window := create_window (session'Unchecked_Access, model, (320, 180),
      policy => (role => Guiyom.Ordinary_Menu_Window));
    Guiyom.Menus.destroy (model);
    show_and_admit;
    Guiyom.Session.Tester.saturate_event_queue_for_test
      (session, (kind => Guiyom.Events.None, others => <>), saturated);
    Guiyom.Session.Tester.enqueue_raw_event_for_test
      (session, (kind => Guiyom.Events.None, others => <>), accepted);
    Clair.Test.Assertions.assert_true (reporter, saturated and then not accepted,
      "Actual Session event FIFO is full before native cancellation publication");
    Guiyom.Widget.Window.Tester.configure_ordinary_visibility_test
      (window, before_selection => cancel_after_selection_precheck'Unrestricted_Access);
    accepted := navigate (window, Activate_Current);
    Clair.Test.Assertions.assert_true (reporter, injected and then not accepted and then
      state.count = 0 and then window.is_visible,
      "Cancel between selection precheck and commit suppresses Action without premature Hide");
    Clair.Test.Assertions.assert_true (reporter, not navigate (window, First_Item),
      "Pending cancellation closes new semantic navigation before logical Hide");
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true (reporter, not window.is_visible and then state.count = 0,
      "Retained winning cancellation hides before full FIFO progress without Action");
    for opportunity in 1 .. Guiyom.MAX_EVENTS_PER_CYCLE * 8 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    end loop;
    Clair.Test.Assertions.assert_true (reporter, state.count = 0,
      "Retained cancellation is not replayed while the bounded filler FIFO drains");
    retire;
    show_and_admit;
    native_space (0);
    Clair.Test.Assertions.assert_true (reporter, state.count = 0 and then window.is_visible,
      "Ordinary native input without presentation revision cannot activate");
    native_space (revision - 1);
    Clair.Test.Assertions.assert_true (reporter, state.count = 0 and then window.is_visible,
      "Ordinary stale native input cannot activate");
    native_space (revision);
    Clair.Test.Assertions.assert_true (reporter, state.count = 1 and then
      state.hidden_before_action and then not window.is_visible,
      "Selection terminal winner executes exactly one Action after Hide");
    Guiyom.Display.Reference_Provider.cancel_ordinary
      (display.all, receipt.key, revision, Guiyom.Display_Channels.Outside_Input, accepted);
    Clair.Test.Assertions.assert_true (reporter, not accepted and then state.count = 1,
      "Late native cancel cannot override completed selection");
    retire;
    show_and_admit;
    Guiyom.Widget.Window.Tester.configure_ordinary_visibility_test
      (window, fail_hide_allocation => True);
    rejected := False;
    begin accepted := navigate (window, Activate_Current);
    exception when Storage_Error => rejected := True; end;
    receipt := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
    Clair.Test.Assertions.assert_true (reporter, rejected and then state.count = 1 and then
      not window.is_visible and then receipt.occupied and then receipt.logical_terminal and then
      not receipt.native_retired,
      "Postcommit Hide allocation failure suppresses Action and retains native debt");
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true (reporter, state.count = 1,
      "Later opportunity never retries a failed selection Action");
    retire;
    Guiyom.Widget.Window.Tester.configure_ordinary_visibility_test
      (window, fail_show_allocation => True);
    rejected := False;
    begin window.set_visible (True);
    exception when Storage_Error => rejected := True; end;
    receipt := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
    Clair.Test.Assertions.assert_true (reporter, rejected and then window.is_visible and then
      receipt.occupied and then receipt.committed and then not receipt.native_admitted,
      "Postcommit Show publication failure retains exact not-yet-admitted attempt");
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true (reporter, not window.is_visible and then state.count = 1,
      "Failed Show is mandatorily canceled instead of replaying a new Show");
    retire;
    cleanup;
    Clair.Test.Assertions.assert_true (reporter, state.destroyed = 1,
      "All refused, canceled and failed attempts release Action exactly once");
  exception when others =>
    begin cleanup; exception when others => null; end;
    raise;
  end test_ordinary_terminal_order;

  procedure test_flows (reporter : in out Clair.Test.Reporter.Context) is
  begin
    for mode in Count_Only .. Raise_Failure loop run_flow (reporter, mode); end loop;
  end test_flows;

  procedure test_focus_reentry (reporter : in out Clair.Test.Reporter.Context) is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : aliased Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    state : aliased Tests.Menu_Window.State;
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action : Guiyom.Actions.Action_Access := null;
    root, view, column, row : Guiyom.Widget.Widget_Access := null;
    accepted : Boolean;
    procedure drop (value : in out Guiyom.Widget.Widget_Access) is
      held : constant Guiyom.Widget.Widget_Access := value;
    begin
      value := null;
      if held /= null then Guiyom.Widget.release_live (held); end if;
    end drop;
    procedure cleanup is
    begin
      drop (row); drop (column); drop (view); drop (root);
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      Guiyom.Menus.destroy (model);
      Guiyom.Actions.release (action);
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    state.window := window'Unchecked_Access;
    action := Guiyom.Actions.create
      (name => "focus-reentry", callback => execute'Access, user_data => state'Address);
    Guiyom.Menus.append_item (model.all, "Action", action);
    action := null;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported
      (Guiyom.Session.Widget_Bridge.get_display (session).all, True);
    window := create_window (session'Unchecked_Access, model, (320, 180));
    root := Guiyom.Widget.Window.Tester.retain_widget_for_test (window);
    view := Guiyom.Widget.Tester.retain_child_for_test (root.all, 1);
    column := Guiyom.Widget.Tester.retain_child_for_test (view.all, 1);
    row := Guiyom.Widget.Tester.retain_child_for_test (column.all, 1);
    row.add_listener (Guiyom.Events.Focus_In, reopen_on_focus'Access, state'Address);
    window.set_visible (True);
    accepted := navigate (window, First_Item);
    Clair.Test.Assertions.assert_true (reporter,
      not accepted and then state.focus_count = 1 and then
      window.is_visible and then state.count = 0,
      "Focus callback Hide/Show retires original command without hiding newer Window.");
    accepted := navigate (window, First_Item);
    Clair.Test.Assertions.assert_true (reporter, accepted,
      "A fresh command can select on the reopened presentation.");
    for command in Navigation_Command range Scroll_Page_Up .. Scroll_Page_Right loop
      Clair.Test.Assertions.assert_true(reporter, not navigate(window, command) and then
        row.is_focused and then state.count = 0 and then window.is_visible,
        "Default non-Scroll menu rejects viewport-page commands without changing existing behavior.");
    end loop;
    declare
      call : Guiyom.Widget.Window.Tester.Active_Call;
      old_revision, current_revision : Guiyom.Protocol.Window_Control.Control_Revision;
      settled : Boolean := False;
      procedure reject_unchanged
        (revision : Guiyom.Protocol.Window_Control.Control_Revision;
         expected_root, expected_focus : Guiyom.Widget.Widget_Access) is
      begin
        Clair.Test.Assertions.assert_true (reporter,
          not Guiyom.Widget.Window.Tester.hide_at_revision_for_test (call,
             revision, expected_root, expected_focus)
          and then window.is_visible
          and then Guiyom.Widget.Window.Tester.capture_visible_revision_for_test (call, view) =
            current_revision and then state.count = 0,
          "Conditional Hide rejects stale revision/root/focus without changing authority.");
      end reject_unchanged;
    begin
      Guiyom.Widget.Window.Tester.acquire_call_for_test (window, call);
      old_revision := Guiyom.Widget.Window.Tester.capture_visible_revision_for_test (call, view);
      window.set_visible (False);
      window.set_visible (True);
      accepted := navigate (window, First_Item);
      Clair.Test.Assertions.assert_true (reporter, accepted, "Guard fixture selects current row.");
      current_revision := Guiyom.Widget.Window.Tester.capture_visible_revision_for_test (call, view);
      reject_unchanged (old_revision, view, row);
      reject_unchanged (current_revision, column, null);
      reject_unchanged (current_revision, view, column);
      Clair.Test.Assertions.assert_true (reporter,
        Guiyom.Widget.Window.Tester.hide_at_revision_for_test (call,
           current_revision, view, row) and then not window.is_visible
        and then state.count = 0,
        "Matching current authority hides without executing an Action.");
      settled := True;
      Guiyom.Widget.Window.Tester.release_call_for_test (call);
    exception when others =>
      if not settled then
        begin Guiyom.Widget.Window.Tester.release_call_for_test (call);
        exception when others => null; end;
      end if;
      raise;
    end;
    window.set_visible (True);
    accepted := navigate (window, First_Item);
    Clair.Test.Assertions.assert_true (reporter, accepted, "Fresh activation setup after guard checks.");

    Clair.Test.Assertions.assert_true (reporter,
      navigate (window, Activate_Current) and then state.count = 1,
      "Only a fresh explicit activation invokes the Action.");
    cleanup;
  exception when others =>
    begin cleanup; exception when others => null; end;
    raise;
  end test_focus_reentry;

  procedure test_rejection (reporter : in out Clair.Test.Reporter.Context) is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    sub : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    rejected : Boolean := False;
    procedure cleanup is
    begin
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      Guiyom.Menus.destroy (model);
      Guiyom.Menus.destroy (sub);
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Guiyom.Menus.append_submenu (model.all, "Unsupported cascade", sub);
    sub := null;
    begin window := create_window (session'Unchecked_Access, model, (200, 100));
    exception when Constraint_Error => rejected := True; end;
    Clair.Test.Assertions.assert_true (reporter, rejected and then window.is_null,
      "Submenu rejects before unsupported backend Window admission.");
    Guiyom.Menus.destroy (model);
    model := Guiyom.Menus.create;
    rejected := False;
    begin window := create_window (session'Unchecked_Access, model, (200, 100));
    exception when Guiyom.Widget.Window.Unsupported_Creation_Policy => rejected := True; end;
    Clair.Test.Assertions.assert_true (reporter, rejected and then window.is_null,
      "Unsupported auxiliary role has no fallback.");
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported
      (Guiyom.Session.Widget_Bridge.get_display (session).all, True);
    window := create_window (session'Unchecked_Access, model, (200, 100));
    window.set_visible (True);
    Clair.Test.Assertions.assert_true (reporter,
      not navigate (window, First_Item) and then not navigate (window, Activate_Current)
      and then window.is_visible and then navigate (window, Dismiss),
      "Empty menu has no fabricated selection and remains dismissible.");
    cleanup;
  exception when others =>
    begin cleanup; exception when others => null; end;
    raise;
  end test_rejection;

  procedure test_hierarchy (reporter : in out Clair.Test.Reporter.Context) is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : aliased Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    state : aliased Tests.Menu_Window.State;
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    first : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    second : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    nested : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action : Guiyom.Actions.Action_Access := null;
    root, pane : Guiyom.Widget.Widget_Access := null;
    first_pane : Guiyom.Widget.Widget_Access := null;
    first_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
    retirement_hook : Retirement_Probe_Access := null;
    retirement_failures : aliased Natural := 0;
    retirement_failed : Boolean := False;
    probe_token : Guiyom.Widget.Lock_Token;
    accepted : Boolean;
    sequence : Natural := 0;
    stage : Natural := 0;
    observed_width : Guiyom.Extent := 0;
    procedure observe (width : Guiyom.Extent) is
      ev : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Window_Resize,
         resize => (observation =>
           (source_generation => 0, rejected_show_revision => 0,
            sequence => Guiyom.Window_Surface_Observation_Sequence(sequence + 1),
            display_scale_numerator => 1, display_scale_denominator => 1,
            text_scale_factor_numerator => 1, text_scale_factor_denominator => 1,
            logical_extent_available => True,
            logical_width => Interfaces.Integer_64(width), logical_height => 240,
            physical_extent_available => True,
            physical_width => Interfaces.Integer_64(width), physical_height => 240,
            presentation_available => True, applied_size_control_revision => 0)),
         others => <>);
    begin
      sequence := sequence + 1;
      observed_width := width;
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Window_Resize, ev'Access);
    end observe;
    procedure layout (width : Guiyom.Extent := 640) is
    begin
      if observed_width /= width then observe (width); end if;
      -- Bounded continuation of the existing visual preparation protocol.
      -- No direct arrange bypass: assertions below require an admitted pane.
      for pass in 1 .. 4 loop
        Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
        exit when not Guiyom.Widget.Window.Tester.is_layout_pending (window);
      end loop;
    end layout;
    held_x, held_y : Guiyom.Coord := 0;
    procedure pointer_transition (pressed : Boolean) is
      ev : aliased constant Guiyom.Events.Event :=
        (if pressed then
          (kind => Guiyom.Events.Mouse_Button_Press,
           button => (x => held_x, y => held_y, which => Guiyom.Events.Left, others => <>),
           others => <>)
         else
          (kind => Guiyom.Events.Mouse_Button_Release,
           button => (x => held_x, y => held_y, which => Guiyom.Events.Left, others => <>),
           others => <>));
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test (window, ev.kind, ev'Access);
    end pointer_transition;
    procedure add_action (target : Guiyom.Menus.Menu_Model_Access; label : String) is
    begin
      action := Guiyom.Actions.create
        (name => label, callback => execute'Access, user_data => state'Address);
      Guiyom.Menus.append_item (target.all, label, action);
      action := null;
    end add_action;
    procedure cleanup is
      unattached : Guiyom.Widget.Widget_Access;
    begin
      if retirement_hook /= null then
        if retirement_hook.get_parent = null then
          unattached := Guiyom.Widget.Widget_Access(retirement_hook);
          retirement_hook := null;
          Guiyom.Widget.destroy (unattached);
        else
          retirement_hook := null; -- attached owner, not a separate retain
        end if;
      end if;
      if first_pane /= null then Guiyom.Widget.release_live (first_pane); first_pane := null; end if;
      if pane /= null then Guiyom.Widget.release_live (pane); pane := null; end if;
      if root /= null then Guiyom.Widget.release_live (root); root := null; end if;
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      Guiyom.Menus.destroy (model); Guiyom.Menus.destroy (first);
      Guiyom.Menus.destroy (second); Guiyom.Menus.destroy (nested);
      Guiyom.Actions.release (action);
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    state.window := window'Unchecked_Access;
    add_action (first, "First action");
    add_action (nested, "Nested action");
    Guiyom.Menus.append_submenu (first.all, "Deeper", nested); nested := null;
    add_action (second, "Second action");
    Guiyom.Menus.append_submenu (model.all, "First", first); first := null;
    Guiyom.Menus.append_submenu (model.all, "Second", second); second := null;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported
      (Guiyom.Session.Widget_Bridge.get_display (session).all, True);
    window := create_window (session'Unchecked_Access, model, (640, 240), root_pane_extent => (180, 160));
    Guiyom.Menus.destroy (model);
    window.set_visible (True);
    Guiyom.Widget.Window.Tester.set_realized_for_test (window, True);
    layout;
    root := Guiyom.Widget.Window.Tester.retain_widget_for_test (window);
    pane := Guiyom.Widget.Tester.retain_child_for_test (root.all, 1);
    stage := 1;
    Clair.Test.Assertions.assert_true (reporter,
      pane.get_geometry.width = 180 and then pane.get_geometry.height = 160,
      "Hierarchical root owns only its reserved pane, not the whole client.");
    stage := 2;
    Clair.Test.Assertions.assert_true (reporter, navigate (window, First_Item),
      "Hierarchical root First selects its submenu row.");
    stage := 3;
    Clair.Test.Assertions.assert_true (reporter, not navigate (window, Leave_Submenu),
      "Back at root does not dismiss.");
    declare
      package Tester renames Guiyom.Widget.Window.Tester;
      call : Tester.Active_Call;
      active, locked : Boolean := False;
      old_scope, current_scope : Guiyom.Widget.Widget_Access := null;
      old_control, current_control : Guiyom.Protocol.Window_Control.Control_Revision;
      old_publication, current_publication :
        Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
      token : Guiyom.Widget.Lock_Token;

      procedure drop_scope (item : in out Guiyom.Widget.Widget_Access) is
        held : constant Guiyom.Widget.Widget_Access := item;
      begin
        item := null;
        if held /= null then Guiyom.Widget.release_live(held); end if;
      end drop_scope;

      function qualifies
        (scope : Guiyom.Widget.Widget_Access;
         control : Guiyom.Protocol.Window_Control.Control_Revision;
         publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision)
         return Boolean
      is
        result : Boolean;
      begin
        root.acquire(token); locked := True;
        result := Tester.menu_scope_is_current_locked_for_test
          (call, pane, scope, control, publication);
        locked := False; Guiyom.Widget.release(token);
        return result;
      end qualifies;

      procedure settle is
      begin
        if locked then locked := False; Guiyom.Widget.release(token); end if;
        drop_scope(current_scope); drop_scope(old_scope);
        if active then active := False; Tester.release_call_for_test(call); end if;
      end settle;
    begin
      Tester.acquire_call_for_test(window, call); active := True;
      Tester.capture_menu_scope_for_test
        (call, pane, old_scope, old_control, old_publication);
      Clair.Test.Assertions.assert_true(reporter,
        old_scope = pane and then qualifies(old_scope, old_control, old_publication),
        "Real Window page qualifier admits the currently arranged root pane.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Enter_Submenu),
        "Page publication fixture opens an actual child pane.");
      layout;
      Tester.capture_menu_scope_for_test
        (call, pane, current_scope, current_control, current_publication);
      Clair.Test.Assertions.assert_true(reporter,
        current_scope /= old_scope and then
        qualifies(current_scope, current_control, current_publication) and then
        not qualifies(old_scope, old_control, old_publication),
        "Real child publication rejects an older originating pane/publication.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Leave_Submenu),
        "Page publication fixture returns through the existing chain owner.");
      layout;
      drop_scope(current_scope);
      Tester.capture_menu_scope_for_test
        (call, pane, current_scope, current_control, current_publication);
      Clair.Test.Assertions.assert_true(reporter,
        current_scope = old_scope and then
        qualifies(current_scope, current_control, current_publication) and then
        not qualifies(old_scope, old_control, old_publication),
        "Returning to the same pane identity does not revive an old publication ticket.");
      old_control := current_control;
      old_publication := current_publication;
      window.set_visible(False); window.set_visible(True); layout;
      drop_scope(current_scope);
      Tester.capture_menu_scope_for_test
        (call, pane, current_scope, current_control, current_publication);
      Clair.Test.Assertions.assert_true(reporter,
        qualifies(current_scope, current_control, current_publication) and then
        not qualifies(old_scope, old_control, old_publication) and then state.count = 0,
        "Hide/Show rejects the old control ticket without Action effects.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Authority fixture restores the existing hierarchy selection.");
      settle;
    exception when primary : others =>
      begin settle;
      exception when secondary : others =>
        Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
          Ada.Exceptions.Exception_Information(primary));
        Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
          Ada.Exceptions.Exception_Information(secondary));
        GNAT.OS_Lib.OS_Exit(1);
      end;
      raise;
    end;
    stage := 4;
    Clair.Test.Assertions.assert_true (reporter, navigate (window, Enter_Submenu),
      "Root selection enters the first child.");
    stage := 5;
    Clair.Test.Assertions.assert_equal_natural (reporter, 1,
      Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window),
      "One child uses the existing Window popup chain.");
    layout;
    stage := 6;
    Clair.Test.Assertions.assert_true (reporter,
      Guiyom.Widget.Window.Tester.popup_geometry_for_test (window).x >= 180,
      "First child is adjacent and never overlaps the reserved root pane.");
    stage := 7;
    Clair.Test.Assertions.assert_true (reporter, navigate (window, Next_Item)
      and then navigate (window, Enter_Submenu),
      "External navigation follows the deepest active pane.");
    layout;
    stage := 8;
    Clair.Test.Assertions.assert_equal_natural (reporter, 2,
      Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window),
      "Nested submenu occupies a second in-client column.");
    -- A real bounded local-retirement hook failure, not a corrupted mutex or
    -- production fail flag. The extra zero-size child does not replace menu rows.
    Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
      (window, Guiyom.Widget.Window.Tester.popup_owner_for_test (window),
       first_pane, first_publication);
    Clair.Test.Assertions.assert_true (reporter,
      first_publication.is_current_owner and then first_pane /= null,
      "Failure probe uses an independently retained actual first popup.");
    retirement_hook := new Retirement_Probe;
    retirement_hook.failures := retirement_failures'Unchecked_Access;
    Guiyom.Widget.add_child (first_pane.all, Guiyom.Widget.Widget_Access(retirement_hook));
    Guiyom.Widget.release_live (first_pane); first_pane := null;
    layout;
    retirement_hook.acquire (probe_token);
    retirement_hook.armed := True;
    Guiyom.Widget.release (probe_token);
    retirement_hook := null; -- attached owner, never a second ownership token
    observe (200);
    begin
      layout (200);
    exception when error : Program_Error =>
      retirement_failed := Ada.Exceptions.Exception_Message (error) =
        "menu-window partial retirement failure";
    end;
    Clair.Test.Assertions.assert_true (reporter,
      retirement_failed and then retirement_failures = 1 and then window.is_visible,
      "Live suffix failure preserves its exact primary and visible root.");
    Clair.Test.Assertions.assert_equal_natural (reporter,
      Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window), 1,
      "Deepest child is retired before the parent hook fails.");
    layout (200);
    Clair.Test.Assertions.assert_true (reporter,
      Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 0 and then
      retirement_failures = 1 and then state.count = 0 and then window.is_visible,
      "Retry keeps the failure stamp and settles only the remaining parent; no hook replay.");
    layout;
    Clair.Test.Assertions.assert_true (reporter,
      navigate (window, Enter_Submenu), "Retry preserves root opening-row selection.");
    layout;
    Clair.Test.Assertions.assert_true (reporter,
      navigate (window, Next_Item) and then navigate (window, Enter_Submenu),
      "Fresh hierarchy remains usable after partial retirement.");
    layout;

    -- Root overflow takes conditional Hide instead of suffix-only retirement.
    Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
      (window, Guiyom.Widget.Window.Tester.popup_owner_for_test (window),
       first_pane, first_publication);
    retirement_hook := new Retirement_Probe;
    retirement_hook.failures := retirement_failures'Unchecked_Access;
    Guiyom.Widget.add_child (first_pane.all, Guiyom.Widget.Widget_Access(retirement_hook));
    Guiyom.Widget.release_live (first_pane); first_pane := null;
    layout;
    retirement_hook.acquire (probe_token);
    retirement_hook.armed := True;
    Guiyom.Widget.release (probe_token);
    retirement_hook := null;
    retirement_failed := False;
    observe (100);
    begin
      layout (100);
    exception when error : Program_Error =>
      retirement_failed := Ada.Exceptions.Exception_Message (error) =
        "menu-window partial retirement failure";
    end;
    Clair.Test.Assertions.assert_true (reporter,
      retirement_failed and then retirement_failures = 2 and then not window.is_visible
      and then Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 1,
      "Conditional Hide commits once and retains the exact partially retired chain.");
    layout (100);
    Clair.Test.Assertions.assert_true (reporter,
      not window.is_visible and then retirement_failures = 2 and then
      Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 0,
      "Hidden retry retires remaining ownership without replaying the failed hook.");
    observe (640);
    window.set_visible (True);
    layout;
    Clair.Test.Assertions.assert_true (reporter,
      navigate (window, First_Item) and then navigate (window, Enter_Submenu),
      "Explicit recovery after failed Hide opens a fresh child.");
    layout;
    Clair.Test.Assertions.assert_true (reporter,
      navigate (window, Next_Item) and then navigate (window, Enter_Submenu),
      "Recovered Hide does not retire the new hierarchy.");
    layout;

    stage := 9;
    Clair.Test.Assertions.assert_true (reporter, navigate (window, Leave_Submenu),
      "Back retires exactly the deepest pane.");
    layout;
    stage := 10;
    Clair.Test.Assertions.assert_equal_natural (reporter, 1,
      Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window),
      "Back preserves its parent.");
    stage := 11;
    Clair.Test.Assertions.assert_true (reporter, navigate (window, Leave_Submenu),
      "Back from the first child restores the base opening row.");
    layout;
    stage := 12;
    Clair.Test.Assertions.assert_true (reporter, navigate (window, Next_Item)
      and then navigate (window, Enter_Submenu),
      "A sibling can replace the previous submenu after Back.");
    layout;
    state.mode := Reopen;
    stage := 13;
    Clair.Test.Assertions.assert_true (reporter, navigate (window, Activate_Current)
      and then state.count = 1 and then state.hidden_before_action
      and then window.is_visible
      and then Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 0,
      "Nested Action retires the old chain and hides before a safe callback reopen.");
    layout;
    stage := 14;
    Clair.Test.Assertions.assert_true (reporter, navigate (window, First_Item)
      and then navigate (window, Enter_Submenu), "Reflow fixture opens a child.");
    layout;
    observe (200);
    stage := 15;
    Clair.Test.Assertions.assert_true (reporter,
      not navigate (window, Activate_Current) and then state.count = 1,
      "Unfit child reflow blocks semantic input before retirement/paint.");
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
    layout (200);
    stage := 16;
    Clair.Test.Assertions.assert_true (reporter, window.is_visible and then
      Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 0,
      "Insufficient corridor retires only the child suffix and preserves the root.");
    stage := 17;
    accepted := navigate (window, Enter_Submenu);
    stage := 18;
    Clair.Test.Assertions.assert_true (reporter, not accepted and then
      Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 0
      and then window.is_visible and then state.count = 1,
      "A child that cannot fit is rejected before publication without Action.");
    for attempt in 1 .. 32 loop
      Clair.Test.Assertions.assert_true (reporter,
        not navigate (window, Enter_Submenu) and then window.is_visible and then
        Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 0,
        "Repeated finite-space rejection preserves the parent and release ownership.");
    end loop;
    layout (640);
    Clair.Test.Assertions.assert_true (reporter,
      navigate (window, Enter_Submenu) and then navigate (window, Leave_Submenu),
      "Space rejection preserves the opening-row selection without a new First command.");
    layout (200);
    observe (100);
    stage := 19;
    Clair.Test.Assertions.assert_true (reporter, not navigate (window, First_Item),
      "Unfit root blocks input before the outside-LCBS Hide.");
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
    stage := 20;
    Clair.Test.Assertions.assert_true (reporter, not window.is_visible,
      "Root overflow hides the whole selection Window, never clipped actionable rows.");
    layout;
    window.set_visible (True);
    stage := 21;
    Clair.Test.Assertions.assert_true (reporter, navigate (window, First_Item),
      "A fresh valid layout recovers without reconstructing the menu.");
    for cycle in 1 .. 8 loop
      Clair.Test.Assertions.assert_true (reporter,
        navigate (window, First_Item) and then navigate (window, Enter_Submenu),
        "Repeated recovery opens the current child.");
      layout;
      declare rect : constant Guiyom.Rect :=
        Guiyom.Widget.Window.Tester.popup_geometry_for_test (window); begin
        held_x := rect.x + 10; held_y := rect.y + 10;
      end;
      pointer_transition (True);
      observe (200);
      Clair.Test.Assertions.assert_true (reporter, not navigate (window, Activate_Current),
        "Stale geometry rejects activation before each repaint.");
      layout (200);
      pointer_transition (False);
      Clair.Test.Assertions.assert_true (reporter,
        window.is_visible and then state.count = 1 and then
        Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 0,
        "Repeated reflow retires only the invalid suffix without Action.");
      layout (640);
    end loop;
    -- The root consumes one of the existing sixteen levels. Build a deeper
    -- finite model to verify rejection at the actual standalone boundary.
    Guiyom.Widget.release_live (pane); pane := null;
    Guiyom.Widget.release_live (root); root := null;
    Guiyom.Widget.Window.destroy (window);
    model := Guiyom.Menus.create;
    add_action (model, "Leaf");
    for level in 1 .. 17 loop
      first := Guiyom.Menus.create;
      Guiyom.Menus.append_submenu (first.all, "L", model);
      model := first; first := null;
    end loop;
    window := create_window (session'Unchecked_Access, model, (4096, 240),
      root_pane_extent => (100, 160));
    Guiyom.Menus.destroy (model);
    observed_width := 0;
    window.set_visible (True);
    Guiyom.Widget.Window.Tester.set_realized_for_test (window, True);
    layout (4096);
    Clair.Test.Assertions.assert_true (reporter, navigate (window, First_Item),
      "Deep finite model selects the root.");
    for depth in 1 .. 15 loop
      Clair.Test.Assertions.assert_true (reporter, navigate (window, Enter_Submenu),
        "Each admitted level uses one existing bounded popup slot.");
      layout (4096);
      Clair.Test.Assertions.assert_equal_natural (reporter, depth,
        Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window),
        "Deepest active pane is authoritative for external navigation.");
    end loop;
    Clair.Test.Assertions.assert_true (reporter,
      not navigate (window, Enter_Submenu) and then window.is_visible and then
      Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 15,
      "Root plus fifteen overlays exhausts admission without altering the parent.");
    for depth in reverse 1 .. 15 loop
      Clair.Test.Assertions.assert_true (reporter, navigate (window, Leave_Submenu),
        "Back retires one exact deepest level at the capacity boundary.");
      layout (4096);
    end loop;
    Clair.Test.Assertions.assert_true (reporter,
      Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 0 and then state.count = 1,
      "Deep navigation releases the complete chain without executing the leaf.");
    root := Guiyom.Widget.Window.Tester.retain_widget_for_test (window);
    Guiyom.Widget.Tester.set_layout_revision_for_test
      (root.all, Interfaces.Unsigned_64'Last - 2);
    root.invalidate_layout;
    layout (4096);
    Clair.Test.Assertions.assert_true (reporter, navigate (window, First_Item),
      "The final nonterminal root revision still admits selection.");
    Clair.Test.Assertions.assert_true (reporter, not navigate (window, Enter_Submenu),
      "Candidate attachment cannot carry a fit proof into the terminal sentinel.");
    for attempt in 1 .. 4 loop
      Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
      Clair.Test.Assertions.assert_true (reporter, not window.is_visible and then
        not navigate (window, First_Item) and then
        not Guiyom.Widget.Window.Tester.is_layout_pending(window) and then
        not Guiyom.Widget.Window.Tester.is_paint_pending(window) and then state.count = 1,
        "Terminal revision hides once and never rearms an endless layout retry.");
    end loop;
    declare rejected : Boolean := False; begin
      begin window.set_visible (True);
      exception when Program_Error => rejected := True; end;
      Clair.Test.Assertions.assert_true (reporter, rejected and then not window.is_visible,
        "Visibility commit refuses a new Show after permanent fit-proof exhaustion.");
    end;
    cleanup;
  exception when error : others =>
    begin cleanup; exception when others => null; end;
    raise Program_Error with "hierarchy stage" & Natural'Image(stage) & ": " & Ada.Exceptions.Exception_Information(error);
  end test_hierarchy;

  procedure run_attachment_receipt_probe is
    package MC renames Guiyom.Widget.Menu_View.Construction;
    package WC renames Guiyom.Widget.Window.Construction;
    package WT renames Guiyom.Widget.Tester;
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    root : aliased Menu_View_Access := null;
    original_root : Menu_View_Access := null;
    oracle_hold : Guiyom.Widget.Widget_Access := null;
    owner_oracle_hold : Guiyom.Widget.Widget_Access := null;
    probe : Guiyom.Widget.Widget_Access := null;
    finalized : aliased Natural := 0;
    references_before : Natural := 0;
    primary, consumed, preflight_preserved, entered : Boolean := False;
    exact_quarantine : Boolean := False;
    creates, shows : Natural := 0;

    procedure check (value : Boolean; message : String) is
    begin
      if not value then raise Program_Error with message; end if;
    end check;
    procedure stop (success : Boolean; message : String) with No_Return;
    procedure stop (success : Boolean; message : String) is
    begin
      Ada.Text_IO.Put_Line
        ((if success then "MENU_ATTACHMENT_RECEIPT_PASS " else
          "MENU_ATTACHMENT_RECEIPT_FAIL ") & message);
      Ada.Text_IO.Flush;
      -- The constructor owns a deliberately quarantined retain. Do not destroy
      -- a stale by-copy root, finalize the fixture, or call this reclamation.
      GNAT.OS_Lib.OS_Exit (if success then 86 else 87);
    end stop;

    procedure compose
      (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size)
    is
      pragma Unreferenced (size);
      rejected : Boolean := False;
    begin
      entered := True;
      -- A non-Window owner fails before retain/transfer. This is a real tag
      -- preflight, not a forged initial-composition flag or an injected cast.
      begin
        MC.attach_initial (probe, root);
      exception
        when error : Program_Error =>
          rejected := Ada.Exceptions.Exception_Message (error) =
            "Guiyom.Widget.Window: object is not a Window";
      end;
      preflight_preserved := rejected and then root = original_root and then
        WT.active_reference_count_for_test(root.all) = references_before;
      check (preflight_preserved, "Preflight must preserve exact caller root");
      -- Public add_child admitted this deliberately failing extra subtree.
      -- It is never measured, arranged, shown, or claimed valid Menu content.
      check (Guiyom.Widget.retain_live(owner),
        "Independent unpublished owner retain must be admitted");
      owner_oracle_hold := owner;
      WT.fail_next_boundary_publication_for_test(probe.all);
      begin
        MC.attach_initial (owner, root);
      exception
        when others =>
          consumed := root = null;
          -- The independent oracle retain keeps storage alive even if an
          -- unexpected exception happened before quarantine transfer. Neither
          -- this retain nor any possible Window retain is released here.
          exact_quarantine :=
            Guiyom.Widget.Window.Tester.initial_child_quarantine_matches_for_test
              (owner_oracle_hold, oracle_hold);
          raise;
      end;
      raise Program_Error with "Boundary publication fault was not reached";
    end compose;

    procedure drain_unpublished is
      command : Guiyom.Display_Commands.Command_Access := null;
      found : Boolean;
    begin
      for pass in 1 .. 4 loop
        Guiyom.Session.Tester.publish_control_commands_for_test(session);
        loop
          Guiyom.Session.Tester.take_control_command_for_test(session, command, found);
          exit when not found;
          if command.kind = Guiyom.Display_Commands.Create_Window then
            creates := creates + 1;
          elsif command.kind = Guiyom.Display_Commands.Show_Window then
            shows := shows + 1;
          end if;
          Guiyom.Display_Commands.release(command);
        end loop;
        exit when not Guiyom.Session.Tester.control_publication_is_pending_for_test(session);
      end loop;
      check (not Guiyom.Session.Tester.control_publication_is_pending_for_test(session),
        "Unpublished constructor command inspection must settle");
    end drain_unpublished;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session);
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported
      (Guiyom.Session.Widget_Bridge.get_display(session).all, True);
    Guiyom.Display.Reference_Provider.set_resizable_control_supported
      (Guiyom.Session.Widget_Bridge.get_display(session).all, True);
    Guiyom.Display.Reference_Provider.pause_control_processing
      (Guiyom.Session.Widget_Bridge.get_display(session).all);
    drain_unpublished;
    check (creates = 0 and then shows = 0, "Empty initial native publication");
    root := MC.create_flat_root(model);
    Guiyom.Menus.destroy(model);
    original_root := root;
    probe := WT.create_probe(finalized'Unchecked_Access);
    root.add_child(probe);
    check (Guiyom.Widget.retain_live(Guiyom.Widget.Widget_Access(root)),
      "Independent root observation retain must be admitted");
    oracle_hold := Guiyom.Widget.Widget_Access(root);
    -- Test-owned physical hold is deliberately retained through OS_Exit,
    -- including every unexpected failure path. Baseline includes this hold.
    check (oracle_hold = Guiyom.Widget.Widget_Access(original_root),
      "Independent oracle hold identifies the exact root");
    references_before := WT.active_reference_count_for_test(root.all);
    begin
      window := WC.create_measured
        (session'Unchecked_Access, "attachment receipt",
         (role => Guiyom.Non_Activating_Auxiliary_Window), compose'Access);
    exception
      when error : Program_Error =>
        primary := Ada.Exceptions.Exception_Message(error) =
          "Guiyom.Widget.Tester: injected boundary publication failure";
    end;
    check (entered and then primary, "Exact injected primary must survive construction");
    check (preflight_preserved, "Preflight root ownership must be unchanged");
    check (consumed and then root = null, "Exceptional transfer must clear caller root");
    check (finalized = 0, "Quarantined subtree must not be finalized or retried");
    check (exact_quarantine and then
      Guiyom.Widget.Window.Tester.initial_child_quarantine_matches_for_test
        (owner_oracle_hold, oracle_hold),
      "Exact initial-child quarantine receipt survives constructor return");
    check (window.is_null, "Failed unpublished Window returns no handle");
    drain_unpublished;
    check (creates = 0 and then shows = 0, "Failed construction publishes no Create/Show");
    stop (True, "primary preserved; root consumed; retained quarantine; no native publication");
  exception
    when error : others =>
      stop (False, Ada.Exceptions.Exception_Information(error));
  end run_attachment_receipt_probe;

  procedure run_cleanup_quarantine_probe is
    use type Guiyom.Protocol.Window_Lifecycle.Registry_State;
    use type Guiyom.Session.Session_Lifecycle_State;
    use type Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
    use type Clair.Status.Code;
    session : aliased Guiyom.Session.Context;
    window : aliased Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    state : aliased Tests.Menu_Window.State := (mode => Destroy_And_Raise, others => <>);
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action : Guiyom.Actions.Action_Access;
    identity : Guiyom.Window_Identity;
    registry : Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
    accepted, primary, finalize_rejected : Boolean := False;
    procedure check (value : Boolean; message : String) is
    begin
      if not value then raise Program_Error with message; end if;
    end check;
    procedure stop (success : Boolean; message : String) with No_Return;
    procedure stop (success : Boolean; message : String) is
    begin
      Ada.Text_IO.Put_Line
        ((if success then "MENU_CLEANUP_QUARANTINE_PASS " else
          "MENU_CLEANUP_QUARANTINE_FAIL ") & message);
      Ada.Text_IO.Flush;
      -- A quarantined Session deliberately retains its Runtime lease.
      -- Never pretend OS process reclamation is successful Guiyom cleanup.
      GNAT.OS_Lib.OS_Exit (if success then 86 else 1);
    end stop;
  begin
    state.window := window'Unchecked_Access;
    action := Guiyom.Actions.create
      ("failure", execute'Access, state'Address, destroy_action'Access);
    Guiyom.Menus.append_item (model.all, "Action", action);
    action := null;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported
      (Guiyom.Session.Widget_Bridge.get_display (session).all, True);
    window := create_window (session'Unchecked_Access, model, (320, 180));
    identity := Guiyom.Widget.Window.Tester.identity_for_test (window);
    Guiyom.Menus.destroy (model);
    window.set_visible (True);
    check (navigate (window, First_Item), "select before failure");
    begin
      accepted := navigate (window, Activate_Current);
    exception when error : Program_Error =>
      primary := Ada.Exceptions.Exception_Message (error) =
        "menu-window primary Action failure";
    end;
    check (primary and then not accepted and then window.is_null and then
      state.count = 1 and then state.hidden_before_action and then state.destroyed = 1,
      "primary cause, logical Hide, and exact callback consumption");
    Guiyom.Session.Tester.capture_window_registry_entry_for_test
      (session, identity, registry);
    check (registry.generation_matches and then registry.object_present and then
      registry.state = Guiyom.Protocol.Window_Lifecycle.Quarantined and then
      registry.cleanup_failed and then registry.cleanup_quarantined and then
      registry.retirement_retain_owned and then registry.active_call_count = 0 and then
      not registry.cleanup_in_progress, "exact retained terminal owner");
    for pass in 1 .. 2 loop
      begin
        Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
      exception when Program_Error => null; end;
      check (state.count = 1 and then state.destroyed = 1,
        "terminal maintenance must not replay either callback");
    end loop;
    begin
      Guiyom.Session.finalize (session);
    exception when error : Program_Error =>
      finalize_rejected := Ada.Exceptions.Exception_Message (error) in
        "Guiyom.Session: fatal Window lifetime blocker" |
        "Guiyom.Session: Session is quarantined";
    end;
    check (finalize_rejected, "terminal Session finalization must reject");
    declare
      failure_status : constant Clair.Status.Code :=
        Guiyom.Session.get_lifecycle_failure_status (session);
      registry_before, registry_after :
        Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
      retained_lease : constant Boolean :=
        Guiyom.Session.Tester.runtime_lease_is_active_for_test (session);
    begin
      Guiyom.Session.Tester.capture_window_registry_entry_for_test
        (session, identity, registry_before);
      check (Guiyom.Session.get_lifecycle_state (session) =
          Guiyom.Session.Session_Quarantined and then
        Guiyom.Session.get_lifecycle_state (session) =
          Guiyom.Session.Session_Quarantined and then
        Guiyom.Session.get_lifecycle_failure_status (session) = failure_status,
        "Fatal quarantine observations preserve the lifecycle failure status");
      Guiyom.Session.Tester.capture_window_registry_entry_for_test
        (session, identity, registry_after);
      check (registry_after = registry_before and then
        state.count = 1 and then state.destroyed = 1 and then retained_lease and then
        Guiyom.Session.Tester.runtime_lease_is_active_for_test (session) = retained_lease,
        "Fatal quarantine observations preserve callbacks, registry and Runtime lease");
    end;
    stop (True, "primary preserved; callbacks once; retained terminal owner; finalize rejected");
  exception when error : others =>
    stop (False, Ada.Exceptions.Exception_Information (error));
  end run_cleanup_quarantine_probe;

  procedure test_cleanup_quarantine (reporter : in out Clair.Test.Reporter.Context) is
    arguments : GNAT.OS_Lib.Argument_List (1 .. 1) :=
      [new String'("--menu-cleanup-quarantine-probe")];
    code : Integer;
  begin
    code := GNAT.OS_Lib.Spawn (Ada.Command_Line.Command_Name, arguments);
    for argument of arguments loop GNAT.OS_Lib.Free (argument); end loop;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Natural(Integer'Max(code, 0)), 86,
       "Isolated composite failure proves retained quarantine, not clean reclamation.");
  exception when others =>
    for argument of arguments loop GNAT.OS_Lib.Free (argument); end loop;
    raise;
  end test_cleanup_quarantine;

  procedure test_exact_scroll_construction
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package MC renames Guiyom.Widget.Menu_View.Construction;
    package WC renames Guiyom.Widget.Window.Construction;
    package WT renames Guiyom.Widget.Tester;
    package WTest renames Guiyom.Widget.Window.Tester;
    session : aliased Guiyom.Session.Context;
    display : access Guiyom.Display.Context'class := null;
    initialized, paused : Boolean := False;
    window : aliased Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    model, sub : Guiyom.Menus.Menu_Model_Access := null;
    action : Guiyom.Actions.Action_Access := null;
    state : aliased Tests.Menu_Window.State;
    root : aliased Menu_View_Access := null;
    extent : Guiyom.Size := (320, 180);
    snapshot : Guiyom.Snapshot.Window_Snapshot;
    natural_size : Guiyom.Size := (0, 0);
    creates, shows : Natural := 0;
    created_size : Guiyom.Size := (0, 0);
    entered, attached : Boolean := False;
    type Mode is (Normal, Preflight, Occupied, Raise_After_Attach,
      Smaller_Owner_Extent, Larger_Owner_Extent);
    behavior : Mode := Normal;
    Compose_Error : exception;
    type Node_Index is (Owner_Node, Menu_Node, Area_Node, Viewport_Node,
      Content_Node, First_Node, Last_Node, HBar_Node, VBar_Node);
    nodes : array (Node_Index) of Guiyom.Widget.Widget_Access := [others => null];

    procedure check (condition : Boolean; message : String) is
    begin
      Clair.Test.Assertions.assert_true(reporter, condition, message);
      -- Stop this scenario before any dependent pointer use or cleanup claim.
      if not condition then raise Program_Error with message; end if;
    end check;

    procedure destroy_detached is
      owned : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(root);
    begin
      root := null; -- consume caller cleanup right before fallible destruction
      if owned /= null then Guiyom.Widget.destroy(owned); end if;
    end destroy_detached;

    procedure drain (execute_commands : Boolean := True) is
      command : Guiyom.Display_Commands.Command_Access := null;
      found : Boolean;
    begin
      for pass in 1 .. 4 loop
        Guiyom.Session.Tester.publish_control_commands_for_test(session);
        loop
          Guiyom.Session.Tester.take_control_command_for_test(session, command, found);
          exit when not found;
          if command.kind = Guiyom.Display_Commands.Create_Window then
            creates := creates + 1;
            created_size := command.create_window.initial_client_size;
          elsif command.kind = Guiyom.Display_Commands.Show_Window then
            shows := shows + 1;
          end if;
          if execute_commands then
            Guiyom.Display.Command_Execution.execute(command, display.all);
          end if;
          Guiyom.Display_Commands.release(command);
        end loop;
        exit when not Guiyom.Session.Tester.control_publication_is_pending_for_test(session);
      end loop;
      check (not Guiyom.Session.Tester.control_publication_is_pending_for_test(session),
        "Exact Scroll command staging settles through bounded owner opportunities.");
    end drain;

    procedure settle is
    begin
      for pass in 1 .. 16 loop
        Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
        Guiyom.Session.Tester.process_widget_gc_for_test(session);
        exit when Guiyom.Session.Tester.z_order_window_count(session) = 0;
      end loop;
      check (Guiyom.Session.Tester.z_order_window_count(session) = 0,
        "Known exact-construction completion releases ordinary Registry/Z owners.");
    end settle;

    procedure close_window is
    begin
      for index in reverse Node_Index loop
        if nodes(index) /= null then
          declare owned : constant Guiyom.Widget.Widget_Access := nodes(index); begin
            nodes(index) := null; Guiyom.Widget.release_live(owned);
          end;
        end if;
      end loop;
      if not window.is_null then Guiyom.Widget.Window.destroy(window); end if;
      settle;
      drain;
    end close_window;

    procedure compose
      (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size)
    is
      saved : constant Menu_View_Access := root;
      rejected : Boolean;
    begin
      entered := True;
      size := extent;
      if behavior = Preflight then
        for attempt in 1 .. 3 loop
          rejected := False;
          begin
            MC.attach_initial_scroll(owner, root,
              (if attempt = 1 then (0, extent.height)
               elsif attempt = 2 then (Guiyom.Extent'Last, extent.height)
               else (extent.width + 1, extent.height)));
          exception
            when error : Constraint_Error =>
              rejected := attempt /= 3 and then
                Ada.Exceptions.Exception_Message(error) =
                  "Menu_View: positive finite exact client required";
            when error : Program_Error =>
              rejected := attempt = 3 and then
                Ada.Exceptions.Exception_Message(error) =
                  "Menu_View: fresh exact flat Scroll root required";
          end;
          check (rejected and then root = saved,
            "Invalid or mismatched exact extent preserves caller ownership before transfer.");
        end loop;
        declare
          wrong_task_rejected : Boolean := False;
          task Worker is entry Attempt; end Worker;
          task body Worker is
          begin
            accept Attempt do
              begin MC.attach_initial_scroll(owner, root, extent);
              exception
                when error : Program_Error =>
                  wrong_task_rejected := Ada.Exceptions.Exception_Message(error) =
                    "Window: exact initial composition required";
              end;
            end Attempt;
          end Worker;
        begin
          Worker.Attempt; -- parent is blocked; worker finishes before next attach
          check (wrong_task_rejected and then root = saved,
            "Wrong task cannot consume a root during another task's genuine initial callback.");
        end;
      elsif behavior = Occupied then
        declare child : constant Guiyom.Widget.Widget_Access := WT.create_probe(null); begin
          owner.add_child(child);
        end;
        rejected := False;
        begin MC.attach_initial_scroll(owner, root, extent);
        exception when error : Program_Error =>
          rejected := Ada.Exceptions.Exception_Message(error) =
            "Menu construction: fresh standalone root required";
        end;
        check (rejected and then root = saved,
          "Occupied initial owner rejects exact root before consuming it.");
        raise Compose_Error with "exact-scroll occupied preflight complete";
      end if;
      MC.attach_initial_scroll(owner, root, extent);
      attached := True;
      check (root = null, "Successful exact attachment returns consumed root receipt.");
      if behavior = Raise_After_Attach then
        raise Compose_Error with "exact-scroll post-attachment primary";
      elsif behavior = Smaller_Owner_Extent then
        -- Root and helper used the same valid extent. Only the final callback
        -- size changes; constructor must validate AFTER its inout copyback.
        size := (extent.width - 1, extent.height - 1);
      elsif behavior = Larger_Owner_Extent then
        size := (extent.width + 1, extent.height + 1);
      end if;
    end compose;

    procedure construct is
    begin
      entered := False; attached := False;
      creates := 0; shows := 0;
      window := WC.create_measured(session'Unchecked_Access, "exact-scroll",
        (role => Guiyom.Non_Activating_Auxiliary_Window), compose'Access);
    end construct;

    procedure make_model (rows : Positive; long_label : Boolean := False;
                          counted_action : Boolean := False) is
    begin
      Guiyom.Menus.destroy(model);
      model := Guiyom.Menus.create;
      for index in 1 .. rows loop
        if counted_action then
          action := Guiyom.Actions.create("exact", execute'Access,
            state'Address, destroy_action'Access);
        else
          action := Guiyom.Actions.create("exact", execute'Access, state'Address);
        end if;
        Guiyom.Menus.append_item(model.all,
          (if long_label then [1 .. 256 => 'W'] else "A"), action);
        action := null; -- model owns accepted Action
      end loop;
    end make_model;

    procedure layout is
    begin
      for pass in 1 .. 8 loop
        WTest.dispatch_visual_for_test(window);
        exit when not WTest.is_layout_pending(window);
      end loop;
      check (not WTest.is_layout_pending(window), "Exact finite Scroll layout settles.");
    end layout;

    function screen_rect (target : Guiyom.Widget.Widget_Access) return Guiyom.Rect is
      result : Guiyom.Rect := target.get_geometry;
      cursor : Guiyom.Widget.Widget_Access := target.get_parent;
      parent_rect : Guiyom.Rect;
    begin
      while cursor /= null and then cursor /= nodes(Owner_Node) loop
        parent_rect := cursor.get_geometry;
        result.x := result.x + parent_rect.x;
        result.y := result.y + parent_rect.y;
        cursor := cursor.get_parent;
      end loop;
      return result;
    end screen_rect;

    procedure check_revealed (index : Node_Index) is
      row : constant Guiyom.Rect := screen_rect(nodes(index));
      viewport : constant Guiyom.Rect := screen_rect(nodes(Viewport_Node));
    begin
      check (nodes(index).is_focused and then row.y >= viewport.y and then
        row.y + row.height <= viewport.y + viewport.height,
        "Semantic navigation reveals the entire selected row inside the finite viewport.");
    end check_revealed;

    procedure observe_layout (rows : Positive; expected_h, expected_v : Boolean) is
      lease : Guiyom.Display.Resource_Lease;
      sequence : Guiyom.Window_Surface_Observation_Sequence;
      observation : Guiyom.Window_Surface_Observation;
      h, v : Guiyom.Widget.Scroll.Context_Access;
      viewport : Guiyom.Rect;
    begin
      nodes(Owner_Node) := WTest.retain_widget_for_test(window);
      nodes(Menu_Node) := WT.retain_child_for_test(nodes(Owner_Node).all, 1);
      nodes(Area_Node) := WT.retain_child_for_test(nodes(Menu_Node).all, 1);
      nodes(Viewport_Node) := WT.retain_child_for_test(nodes(Area_Node).all, 1);
      nodes(Content_Node) := WT.retain_child_for_test(nodes(Viewport_Node).all, 1);
      nodes(First_Node) := WT.retain_child_for_test(nodes(Content_Node).all, 1);
      nodes(Last_Node) := WT.retain_child_for_test(nodes(Content_Node).all, rows);
      nodes(HBar_Node) := WT.retain_child_for_test(nodes(Area_Node).all, 2);
      nodes(VBar_Node) := WT.retain_child_for_test(nodes(Area_Node).all, 3);
      check (WT.child_count_for_test(nodes(Content_Node).all) = rows,
        "Exact Scroll reuses existing Viewport and complete retained row topology.");
      display.acquire_resource_lease(window.get_handle, lease);
      Guiyom.Display.set_native_handle(lease, System'To_Address(16#1000#));
      Guiyom.Display.set_native_size(lease, Integer(extent.width), Integer(extent.height));
      Guiyom.Display.release(lease);
      window.set_visible(True); drain;
      WTest.set_realized_for_test(window, True);
      display.issue_surface_observation(window.get_handle, Guiyom.UNIT_SCALE, sequence);
      observation := (sequence => sequence, logical_extent_available => True,
        logical_width => Interfaces.Integer_64(extent.width),
        logical_height => Interfaces.Integer_64(extent.height),
        physical_extent_available => True,
        physical_width => Interfaces.Integer_64(extent.width),
        physical_height => Interfaces.Integer_64(extent.height),
        text_scale_factor_numerator => 1, text_scale_factor_denominator => 1,
        presentation_available => True, others => <>);
      display.qualify_surface_observation(window.get_handle, observation);
      declare ev : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Window_Resize, source => Guiyom.Events.Native_Input,
         window_id => window.get_handle, resize => (observation => observation), others => <>);
      begin WTest.dispatch_event_for_test(window, ev.kind, ev'Access); end;
      layout;
      h := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(nodes(Viewport_Node)).
        get_horizontal_scroll_context;
      v := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(nodes(Viewport_Node)).
        get_vertical_scroll_context;
      viewport := nodes(Viewport_Node).get_geometry;
      check (viewport.width > 0 and then viewport.height > 0 and then
        viewport.width <= extent.width and then viewport.height <= extent.height and then
        (h.get_max_offset > 0) = expected_h and then
        (v.get_max_offset > 0) = expected_v and then
        nodes(HBar_Node).is_visible = expected_h and then
        nodes(VBar_Node).is_visible = expected_v,
        "Actual finite viewport and both scrollbar/range decisions match measured content.");
      if rows > 1 then
        check (navigate(window, Last_Item), "Exact long list admits semantic End.");
        layout;
        check_revealed(Last_Node);
        check (nodes(Last_Node).is_focused and then v.get_offset > 0,
          "Semantic End reveals the last eligible retained row without a native keyboard claim.");
        check (navigate(window, First_Item), "Exact long list admits semantic Home.");
        layout;
        check_revealed(First_Node);
        check (nodes(First_Node).is_focused and then v.get_offset = 0,
          "Semantic Home returns to the first retained row.");
      end if;
    end observe_layout;

    procedure cleanup is
    begin
      destroy_detached;
      if initialized then
        close_window;
        if paused then
          paused := False; Guiyom.Display.Reference_Provider.resume_control_processing(display.all);
        end if;
        initialized := False; Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
      end if;
      Guiyom.Menus.destroy(model); Guiyom.Menus.destroy(sub);
      Guiyom.Actions.release(action);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
    display := Guiyom.Session.Widget_Bridge.get_display(session);
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported(display.all, True);
    Guiyom.Display.Reference_Provider.set_resizable_control_supported(display.all, True);
    Guiyom.Display.Reference_Provider.pause_control_processing(display.all); paused := True;
    drain;
    make_model(1, counted_action => True);
    state.destroyed := 0;
    for attempt in 1 .. 4 loop
      declare rejected : Boolean := False; begin
        begin
          root := MC.create_flat_scroll_root(model,
            (case attempt is when 1 => (0, 180), when 2 => (320, 0),
             when 3 => (Guiyom.Extent'Last, 180), when others => (320, Guiyom.Extent'Last)));
        exception when error : Constraint_Error =>
          rejected := Ada.Exceptions.Exception_Message(error) =
            "Menu_View: positive finite exact client required";
        end;
        check (rejected and then root = null and then state.destroyed = 0,
          "Factory rejects zero/saturated geometry while source retains its sole Action.");
      end;
    end loop;
    sub := Guiyom.Menus.create;
    Guiyom.Menus.append_item(sub.all, "Nested", null);
    Guiyom.Menus.append_submenu(model.all, "Branch", sub); sub := null;
    for attempt in 1 .. 2 loop
      declare rejected : Boolean := False; begin
        begin root := MC.create_flat_scroll_root(model, extent);
        exception when error : Constraint_Error =>
          rejected := Ada.Exceptions.Exception_Message(error) =
            "Menu_View: standalone cascades are unsupported";
        end;
        check (rejected and then root = null and then state.destroyed = 0,
          "Repeated Submenu refusal preserves the source-owned sole Action.");
      end;
    end loop;
    Guiyom.Menus.destroy(model);
    check (state.destroyed = 1,
      "Factory refusals leave no leaked Snapshot retain after source Action destruction.");

    -- Empty direct rows exercise genuine zero-length measurement-plan arrays.
    model := Guiyom.Menus.create;
    root := MC.create_flat_scroll_root(model, extent);
    Guiyom.Menus.destroy(model);
    behavior := Normal;
    construct; drain;
    WTest.capture_recovery_snapshot_for_test(window, snapshot);
    check (entered and then attached and then root = null and then creates = 1 and then
      shows = 0 and then created_size = extent and then snapshot.initial_client_size = extent,
      "Empty exact Scroll root publishes the requested finite client without rows or Actions.");
    nodes(Owner_Node) := WTest.retain_widget_for_test(window);
    nodes(Menu_Node) := WT.retain_child_for_test(nodes(Owner_Node).all, 1);
    nodes(Area_Node) := WT.retain_child_for_test(nodes(Menu_Node).all, 1);
    nodes(Viewport_Node) := WT.retain_child_for_test(nodes(Area_Node).all, 1);
    nodes(Content_Node) := WT.retain_child_for_test(nodes(Viewport_Node).all, 1);
    check (WT.child_count_for_test(nodes(Content_Node).all) = 0,
      "Empty exact root reuses the normal owned Scroll topology with zero direct rows.");
    close_window;

    make_model(1);
    window := create_measured_window(session'Unchecked_Access, model, (2000, 1000),
      overflow => Scroll_Overflow);
    drain;
    WTest.capture_recovery_snapshot_for_test(window, snapshot);
    natural_size := snapshot.initial_client_size;
    check (natural_size.width < 2000 and then natural_size.height < 1000,
      "Public maximum-based Scroll still chooses its smaller natural client.");
    close_window;
    extent := (Guiyom.Extent'Max(320, natural_size.width + 64),
               Guiyom.Extent'Max(180, natural_size.height * 4 + 64));
    for combination in 0 .. 3 loop
      declare
        horizontal : constant Boolean := combination mod 2 = 1;
        vertical : constant Boolean := combination / 2 = 1;
        rows : constant Positive := (if vertical then 256 else 1);
      begin
        make_model(rows, horizontal);
        root := MC.create_flat_scroll_root(model, extent);
        behavior := (if combination = 0 then Preflight else Normal);
        construct; drain;
        WTest.capture_recovery_snapshot_for_test(window, snapshot);
        check (entered and then attached and then root = null and then
          creates = 1 and then shows = 0 and then created_size = extent and then
          snapshot.initial_client_size = extent,
          "Exact constructor preserves requested larger-than-natural finite client through native command.");
        observe_layout(rows, horizontal, vertical);
        close_window;
      end;
    end loop;
    -- Known failures occur after transfer, not ambiguous add/unlock injection.
    for failure_case in 1 .. 6 loop
      make_model(1, counted_action => True);
      state.destroyed := 0;
      extent := (if failure_case = 1 then (1, 1)
                 elsif failure_case = 2 then (1_000_000, 1_000_000)
                 else (320, 180));
      behavior := (if failure_case = 3 then Raise_After_Attach
                   elsif failure_case = 4 then Occupied
                   elsif failure_case = 5 then Smaller_Owner_Extent
                   elsif failure_case = 6 then Larger_Owner_Extent else Normal);
      if failure_case = 2 then
        Guiyom.Display.Reference_Provider.set_initial_typography_for_test(display.all,
          (status => Guiyom.Display.Initial_Typography_Ready, text_scale_factor => (10_000, 1)));
      end if;
      root := MC.create_flat_scroll_root(model, extent);
      Guiyom.Menus.destroy(model); -- Snapshot is sole remaining Action owner.
      declare rejected : Boolean := False; begin
        begin construct;
        exception
          when error : Constraint_Error =>
            rejected := failure_case = 1 and then Ada.Exceptions.Exception_Message(error) =
              "Menu_View: exact client is below scrolling minimum";
          when Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result =>
            rejected := failure_case = 2;
          when error : Program_Error =>
            rejected := failure_case in 5 .. 6 and then attached and then
              Ada.Exceptions.Exception_Message(error) =
                "Window: strict initial content extent differs from client size";
          when error : Compose_Error =>
            rejected := (failure_case = 3 and then Ada.Exceptions.Exception_Message(error) =
              "exact-scroll post-attachment primary") or else
              (failure_case = 4 and then Ada.Exceptions.Exception_Message(error) =
              "exact-scroll occupied preflight complete");
        end;
        drain(execute_commands => False);
        check (rejected and then entered and then window.is_null and then
          creates = 0 and then shows = 0 and then
          (if failure_case = 4 then root /= null else root = null),
          "Exact failure class/primary and pre/post-transfer receipt survive without native publication.");
      end;
      if failure_case = 4 then destroy_detached; end if;
      settle;
      -- Registry/Z removal precedes bounded recursive Widget finalization.
      -- Observe the actual Action receipt, not Z removal as a cleanup proxy.
      for pass in 1 .. 16 loop
        exit when state.destroyed = 1;
        Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
        Guiyom.Session.Tester.process_widget_gc_for_test(session);
      end loop;
      check (state.destroyed = 1,
        "Known failed exact construction destroys the sole Snapshot Action exactly once.");
      Guiyom.Display.Reference_Provider.set_initial_typography_for_test(display.all,
        (status => Guiyom.Display.Initial_Typography_Ready, text_scale_factor => (1, 1)));
    end loop;
    -- Public exact factory and the opaque default qualification exercise the
    -- new routing seam without a native borrowed-host implementation.
    declare
      qualification : aliased Guiyom.Widget.Window.Creation_Qualification;
      rejected : Boolean;
    begin
      entered := False; attached := False; creates := 0; shows := 0;
      rejected := False;
      begin
        window := WC.create_qualified(qualification, session'Unchecked_Access,
          (320, 180), "default qualification",
          (role => Guiyom.Non_Activating_Auxiliary_Window), compose'Access);
      exception when error : Program_Error =>
        rejected := Ada.Exceptions.Exception_Message(error) =
          "Window: uninitialized construction qualification";
      end;
      drain(execute_commands => False);
      check (rejected and then not entered and then not attached and then
        window.is_null and then creates = 0 and then shows = 0,
        "Default qualification rejects before composition or native publication.");
      for policy in Overflow_Policy loop
        make_model(1, counted_action => True); state.destroyed := 0;
        rejected := False; creates := 0; shows := 0;
        begin
          window := create_window(session'Unchecked_Access, model, (320, 180),
            overflow => policy, qualification => qualification'Access);
        exception when error : Program_Error =>
          rejected := Ada.Exceptions.Exception_Message(error) =
            "Window: uninitialized construction qualification";
        end;
        drain(execute_commands => False);
        check (rejected and then window.is_null and then creates = 0 and then
          shows = 0 and then state.destroyed = 0,
          "Public default qualification rejects both policies without publication or source loss.");
        Guiyom.Menus.destroy(model);
        for pass in 1 .. 16 loop
          exit when state.destroyed = 1;
          Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
          Guiyom.Session.Tester.process_widget_gc_for_test(session);
        end loop;
        check (state.destroyed = 1,
          "Rejected public qualification leaves no retained Snapshot Action after source release.");
      end loop;
    end;

    extent := (Guiyom.Extent'Max(320, natural_size.width + 64),
               Guiyom.Extent'Max(180, natural_size.height * 4 + 64));
    state.window := window'Unchecked_Access;
    for combination in 0 .. 3 loop
      declare
        horizontal : constant Boolean := combination mod 2 = 1;
        vertical : constant Boolean := combination / 2 = 1;
        rows : constant Positive := (if vertical then 256 else 1);
      begin
        make_model(rows, horizontal, counted_action => True);
        state.count := 0; state.destroyed := 0; state.hidden_before_action := False;
        creates := 0; shows := 0;
        window := create_window(session'Unchecked_Access, model, extent,
          "public exact Scroll", overflow => Scroll_Overflow);
        Guiyom.Menus.destroy(model); -- the Window Snapshot alone retains Actions
        drain;
        WTest.capture_recovery_snapshot_for_test(window, snapshot);
        check (creates = 1 and then shows = 0 and then created_size = extent and then
          snapshot.initial_client_size = extent and then state.destroyed = 0,
          "Public exact Scroll keeps requested extent and all Actions after source release.");
        observe_layout(rows, horizontal, vertical);
        check (navigate(window, First_Item),
          "Public exact Scroll exposes its first enabled item through existing navigation.");
        layout;
        if horizontal then
          check (navigate(window, Dismiss), "Public exact Scroll accepts caller dismissal.");
          check (not window.is_visible and then state.count = 0,
            "Public exact Scroll cancellation executes no Action.");
        else
          check (navigate(window, Activate_Current),
            "Public exact Scroll accepts the current retained Action.");
          check (state.count = 1 and then state.hidden_before_action and then
            not window.is_visible,
            "Public exact Scroll hides before exactly one retained Action execution.");
        end if;
        check (not navigate(window, Activate_Current) and then
          state.count = (if horizontal then 0 else 1),
          "Hidden exact menu rejects late activation after selection or cancellation.");
        close_window;
        for pass in 1 .. 16 loop
          exit when state.destroyed = rows;
          Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
          Guiyom.Session.Tester.process_widget_gc_for_test(session);
        end loop;
        check (state.destroyed = rows,
          "Public exact factory releases every sole Snapshot Action exactly once.");
      end;
    end loop;

    for failure_case in 1 .. 8 loop
      make_model(1, counted_action => True); state.destroyed := 0;
      extent := (case failure_case is
        when 1 => (0, 180), when 2 => (320, 0),
        when 3 => (Guiyom.Extent'Last, 180),
        when 4 => (320, Guiyom.Extent'Last),
        when 5 => (1, 1), when 6 => (1_000_000, 1_000_000),
        when others => (320, 180));
      if failure_case = 6 then
        Guiyom.Display.Reference_Provider.set_initial_typography_for_test(display.all,
          (status => Guiyom.Display.Initial_Typography_Ready, text_scale_factor => (10_000, 1)));
      elsif failure_case = 7 then
        sub := Guiyom.Menus.create;
        Guiyom.Menus.append_item(sub.all, "Nested", null);
        Guiyom.Menus.append_submenu(model.all, "Branch", sub); sub := null;
      elsif failure_case = 8 then
        Guiyom.Display.Reference_Provider.set_resizable_control_supported(display.all, False);
      end if;
      creates := 0; shows := 0;
      declare rejected : Boolean := False; begin
        begin
          window := create_window(session'Unchecked_Access, model, extent,
            overflow => Scroll_Overflow);
        exception
          when error : Constraint_Error =>
            rejected := (failure_case in 1 .. 4 and then
              Ada.Exceptions.Exception_Message(error) =
                "Menu_View: positive finite client extent required") or else
              (failure_case = 5 and then Ada.Exceptions.Exception_Message(error) =
                "Menu_View: exact client is below scrolling minimum") or else
              (failure_case = 7 and then Ada.Exceptions.Exception_Message(error) =
                "Menu_View: standalone cascades are unsupported");
          when error : Unsupported_Fixed_Size =>
            rejected := (failure_case = 6 and then Ada.Exceptions.Exception_Message(error) =
              "Exact Menu backend numeric geometry unsupported") or else
              (failure_case = 8 and then Ada.Exceptions.Exception_Message(error) =
                "Exact Menu fixed-size control unavailable");
        end;
        drain(execute_commands => False);
        check (rejected and then window.is_null and then creates = 0 and then shows = 0 and then
          state.destroyed = 0,
          "Public exact factory classifies geometry/numeric/hierarchy refusal without native publication.");
      end;
      Guiyom.Menus.destroy(model);
      settle;
      for pass in 1 .. 16 loop
        exit when state.destroyed = 1;
        Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
        Guiyom.Session.Tester.process_widget_gc_for_test(session);
      end loop;
      check (state.destroyed = 1,
        "Public pre/post-transfer refusal preserves exactly-once Action reclamation.");
      Guiyom.Display.Reference_Provider.set_initial_typography_for_test(display.all,
        (status => Guiyom.Display.Initial_Typography_Ready, text_scale_factor => (1, 1)));
      Guiyom.Display.Reference_Provider.set_resizable_control_supported(display.all, True);
    end loop;
    cleanup;
  exception
    when primary : others =>
      -- Unexpected failure may have consumed a release/destroy right without
      -- returning a receipt. Do not retry drain, cleanup, or fixture finalization.
      -- Expected known rollback cases above already handled their exceptions.
      Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
        Ada.Exceptions.Exception_Information(primary));
      Ada.Text_IO.Flush(Ada.Text_IO.Standard_Error);
      GNAT.OS_Lib.OS_Exit(87);
  end test_exact_scroll_construction;

  procedure test_measured_flat (reporter : in out Clair.Test.Reporter.Context) is
    session : aliased Guiyom.Session.Context;
    initialized, paused : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    sub : Guiyom.Menus.Menu_Model_Access := null;
    root, view : Guiyom.Widget.Widget_Access := null;
    snapshot : Guiyom.Snapshot.Window_Snapshot;
    creates, shows : Natural := 0;
    command_size, unit_size : Guiyom.Size := (0, 0);
    rejected : Boolean;

    procedure drain is
      command : Guiyom.Display_Commands.Command_Access := null;
      found : Boolean;
    begin
      creates := 0; shows := 0; command_size := (0, 0);
      for pass in 1 .. 4 loop
        Guiyom.Session.Tester.publish_control_commands_for_test(session);
        loop
          Guiyom.Session.Tester.take_control_command_for_test(session, command, found);
          exit when not found;
          if command.kind = Guiyom.Display_Commands.Create_Window then
            creates := creates + 1;
            command_size := command.create_window.initial_client_size;
          elsif command.kind = Guiyom.Display_Commands.Show_Window then
            shows := shows + 1;
          end if;
          Guiyom.Display_Commands.release(command);
        end loop;
        exit when not Guiyom.Session.Tester.control_publication_is_pending_for_test(session);
      end loop;
      if Guiyom.Session.Tester.control_publication_is_pending_for_test(session) then
        raise Program_Error with "Measured Menu staging did not drain";
      end if;
    exception when others => Guiyom.Display_Commands.release(command); raise;
    end drain;
    procedure close_window is
    begin
      if view /= null then Guiyom.Widget.release_live(view); view := null; end if;
      if root /= null then Guiyom.Widget.release_live(root); root := null; end if;
      if not window.is_null then Guiyom.Widget.Window.destroy(window); end if;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
      Guiyom.Session.Tester.process_widget_gc_for_test(session);
      drain;
    end close_window;
    procedure cleanup is
    begin
      if initialized then
        close_window;
        if paused then
          paused := False;
          Guiyom.Display.Reference_Provider.resume_control_processing
            (Guiyom.Session.Widget_Bridge.get_display(session).all);
        end if;
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
      end if;
      Guiyom.Menus.destroy(model); Guiyom.Menus.destroy(sub);
    end cleanup;
    procedure reject_budget (budget : Guiyom.Size) is
    begin
      rejected := False;
      begin window := create_measured_window(session'Unchecked_Access, model, budget);
      exception when Constraint_Error => rejected := True; end;
      drain;
      Clair.Test.Assertions.assert_true(reporter,
        rejected and then window.is_null and then creates = 0 and then shows = 0,
        "Rejected complete-content budget publishes no native Create/Show.");
      -- Construction_Rollback is queued on the existing finite Registry owner,
      -- not an immediately unlinked Z entry. Verify its ordinary maintenance.
      for pass in 1 .. 16 loop
        Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
        Guiyom.Session.Tester.process_widget_gc_for_test(session);
        exit when Guiyom.Session.Tester.z_order_window_count(session) = 0;
      end loop;
      Clair.Test.Assertions.assert_true(reporter,
        Guiyom.Session.Tester.z_order_window_count(session) = 0,
        "Rejected construction's ordinary maintenance releases its Z ownership.");
    end reject_budget;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session);
    initialized := True;
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported
      (Guiyom.Session.Widget_Bridge.get_display(session).all, True);
    Guiyom.Display.Reference_Provider.set_resizable_control_supported
      (Guiyom.Session.Widget_Bridge.get_display(session).all, True);
    Guiyom.Display.Reference_Provider.pause_control_processing
      (Guiyom.Session.Widget_Bridge.get_display(session).all);
    paused := True;
    drain;
    Guiyom.Menus.append_item(model.all, "日本語 — complete label", null);
    Guiyom.Menus.append_separator(model.all);
    Guiyom.Menus.append_item(model.all, "Second row", null);
    reject_budget((0, 200)); reject_budget((200, 0)); reject_budget((1, 1));
    reject_budget((Guiyom.Extent'Last, 200));
    for factor in 1 .. 2 loop
      Guiyom.Display.Reference_Provider.set_initial_typography_for_test
        (Guiyom.Session.Widget_Bridge.get_display(session).all,
         (status => Guiyom.Display.Initial_Typography_Ready,
          text_scale_factor => (numerator => Interfaces.Integer_64(factor), denominator => 1)));
      window := create_measured_window(session'Unchecked_Access, model, (2000, 1000));
      drain;
      Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test(window, snapshot);
      root := Guiyom.Widget.Window.Tester.retain_widget_for_test(window);
      view := Guiyom.Widget.Tester.retain_child_for_test(root.all, 1);
      view.measure
        ((horizontal => (0, Guiyom.finite_limit(Guiyom.Extent'Last)),
          vertical => (0, Guiyom.finite_limit(Guiyom.Extent'Last))));
      Clair.Test.Assertions.assert_true(reporter,
        creates = 1 and then shows = 0 and then not window.is_visible and then
        not window.is_resizable and then snapshot.initial_client_size = command_size and then
        command_size = view.get_measure_result.preferred,
        "One hidden fixed Create uses the same complete measured root and initial typography.");
      if factor = 1 then unit_size := command_size;
      else
        Clair.Test.Assertions.assert_true(reporter,
          command_size.width > unit_size.width and then command_size.height > unit_size.height,
          "Non-unit captured text factor changes actual natural content size, not a fixed guess.");
      end if;
      close_window;
      -- Exact fit accepts; one-less extent rejects without clipping or a second Create.
      window := create_measured_window(session'Unchecked_Access, model, snapshot.initial_client_size);
      close_window;
      reject_budget((snapshot.initial_client_size.width - 1, snapshot.initial_client_size.height));
      reject_budget((snapshot.initial_client_size.width, snapshot.initial_client_size.height - 1));
    end loop;
    for unavailable in 1 .. 3 loop
      Guiyom.Display.Reference_Provider.set_initial_typography_for_test
        (Guiyom.Session.Widget_Bridge.get_display(session).all,
         (case unavailable is
          when 1 => (status => Guiyom.Display.Initial_Typography_Not_Ready),
          when 2 => (status => Guiyom.Display.Initial_Typography_Query_Failed),
          when 3 => (status => Guiyom.Display.Initial_Typography_Unsupported)));
      rejected := False;
      begin window := create_measured_window(session'Unchecked_Access, model, (1000, 1000));
      exception when Guiyom.Session.Display_Unavailable => rejected := True; end;
      drain;
      Clair.Test.Assertions.assert_true(reporter, rejected and then creates = 0 and then shows = 0,
        "Unavailable initial typography has no default-scale fallback or native publication.");
    end loop;
    Guiyom.Display.Reference_Provider.set_initial_typography_for_test
      (Guiyom.Session.Widget_Bridge.get_display(session).all,
       (status => Guiyom.Display.Initial_Typography_Ready, text_scale_factor => Guiyom.UNIT_SCALE));
    Guiyom.Display.Reference_Provider.set_resizable_control_supported
      (Guiyom.Session.Widget_Bridge.get_display(session).all, False);
    rejected := False;
    begin window := create_measured_window(session'Unchecked_Access, model, (1000, 1000));
    exception when Unsupported_Fixed_Size => rejected := True; end;
    drain;
    Clair.Test.Assertions.assert_true(reporter, rejected and then creates = 0 and then shows = 0,
      "Unsupported fixed sizing rejects before native creation.");
    Guiyom.Display.Reference_Provider.set_resizable_control_supported
      (Guiyom.Session.Widget_Bridge.get_display(session).all, True);
    sub := Guiyom.Menus.create;
    Guiyom.Menus.append_submenu(model.all, "Not auto-sized", sub); sub := null;
    reject_budget((2000, 1000));
    Guiyom.Menus.destroy(model); model := Guiyom.Menus.create;
    window := create_measured_window(session'Unchecked_Access, model, (100, 100));
    drain;
    Clair.Test.Assertions.assert_true(reporter, creates = 1 and then command_size.width > 0
      and then command_size.height > 0, "Empty measured root remains a finite padding-only surface.");
    close_window;
    Guiyom.Menus.append_item(model.all, [1 .. 4096 => 'W'], null);
    reject_budget((2000, 1000));
    Guiyom.Menus.destroy(model); model := Guiyom.Menus.create;
    for i in 1 .. 4096 loop Guiyom.Menus.append_separator(model.all); end loop;
    reject_budget((64, 64));
    Guiyom.Menus.destroy(model); model := Guiyom.Menus.create;
    for i in 1 .. 4096 loop Guiyom.Menus.append_item(model.all, "W", null); end loop;
    reject_budget((64, 64));
    cleanup;
    Ada.Text_IO.Put_Line("MENU_MEASURED_FLAT_PASS bounds typography empty long-label max-rows");
  exception when others => begin cleanup; exception when others => null; end; raise;
  end test_measured_flat;

  procedure test_detached_activation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state : aliased Tests.Menu_Window.State;
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action : Guiyom.Actions.Action_Access := null;
    owner, column, row : Guiyom.Widget.Widget_Access := null;
    procedure release (value : in out Guiyom.Widget.Widget_Access) is
      held : constant Guiyom.Widget.Widget_Access := value;
    begin
      value := null;
      if held /= null then Guiyom.Widget.release_live(held); end if;
    end release;
    procedure cleanup is
    begin
      release(row); release(column);
      Guiyom.Widget.destroy(owner);
      Guiyom.Menus.destroy(model); Guiyom.Actions.release(action);
    end cleanup;
  begin
    action := Guiyom.Actions.create
      ("detached", execute_detached'Access, state'Address, destroy_action'Access);
    Guiyom.Menus.append_item(model.all, "Detached Action", action); action := null;
    owner := Guiyom.Widget.Widget_Access(create(model));
    Guiyom.Menus.destroy(model);
    column := Guiyom.Widget.Tester.retain_child_for_test(owner.all, 1);
    row := Guiyom.Widget.Tester.retain_child_for_test(column.all, 1);
    Clair.Test.Assertions.assert_true(reporter,
      Guiyom.Widget.Window.find_owning_window(row).is_null,
      "Detached Menu_View has no Window presentation authority.");
    Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(row).on_clicked;
    Clair.Test.Assertions.assert_true(reporter, state.count = 1 and then state.destroyed = 0,
      "Detached retained Menu_View still activates its snapshot Action without a Window.");
    cleanup;
    Clair.Test.Assertions.assert_true(reporter, state.destroyed = 1,
      "Detached menu releases its retained Action once.");
  exception
    when primary : others =>
      begin cleanup;
      exception when secondary : others =>
        Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information(primary));
        Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information(secondary));
        GNAT.OS_Lib.OS_Exit(1);
      end;
      raise;
  end test_detached_activation;


  procedure test_numeric_admission
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Admission renames Guiyom.Widget.Layout.Numeric_Admission;
    unit : constant Guiyom.Rational_Scale := (1, 1);
    tiny : constant Guiyom.Rational_Scale := (1, Interfaces.Integer_64'Last);
    huge : constant Guiyom.Rational_Scale := (Interfaces.Integer_64'Last, 1);
    thresholds : constant array(Positive range 1 .. 3) of Guiyom.Extent :=
      [246_723, 123_361, 123_361];
    scales : constant array(Positive range 1 .. 3) of Guiyom.Rational_Scale :=
      [(1, 1), (3, 2), (2, 1)];
    native_limits : constant array(Positive range 1 .. 3) of Guiyom.Coord :=
      [2 ** 21 - 1, 2 ** 20 - 1, 2 ** 20 - 1];
    rejected : Boolean := False;
    function checked
      (operands : Admission.Operand_Bounds; native_bound : Guiyom.Coord;
       scale : Guiyom.Rational_Scale) return Boolean
    is
      limits : constant Admission.Prepared_Limits := Admission.prepare(scale);
      wrapped : constant Boolean := Admission.supported(operands, native_bound, scale);
      prepared : constant Boolean := Admission.supported(operands, native_bound, limits);
    begin
      Clair.Test.Assertions.assert_true(reporter, wrapped = prepared,
        "Prepared per-call limits preserve the existing scale wrapper result.");
      return prepared;
    end checked;
  begin
    for index in scales'Range loop
      Clair.Test.Assertions.assert_true(reporter,
        checked([1 => thresholds(index)], 0, scales(index)) and then
        not checked([1 => thresholds(index) + 1], 0, scales(index)),
        "Exact integer adjacent gamma16 budget boundary is independent of floating-point evaluation.");
      Clair.Test.Assertions.assert_true(reporter,
        checked([1 => 0], native_limits(index), scales(index)) and then
        not checked([1 => 0], native_limits(index) + 1, scales(index)),
        "Native binary32 spacing uses the larger adjacent binade at the exact 1/8-pixel boundary.");
      Clair.Test.Assertions.assert_true(reporter,
        checked([1 => 1, 2 => thresholds(index) - 1], 0, scales(index)) and then
        not checked([1 => 1, 2 => thresholds(index)], 0, scales(index)),
        "Admission sums every operand rather than independently accepting small components.");
    end loop;
    Clair.Test.Assertions.assert_true(reporter,
      checked([1 .. 0 => 0], 0, unit) and then
      checked([1 .. 16 => 0], 0, unit) and then
      not checked([1 => 0], -1, unit),
      "Zero and empty known paths are supported, but unavailable native evidence is never fabricated.");
    Clair.Test.Assertions.assert_true(reporter,
      not checked([1 .. 16 => Guiyom.Extent'Last], 0, unit) and then
      checked([1 .. 16 => Guiyom.Extent'Last], Guiyom.Coord'Last, tiny),
      "Wide accumulation handles sixteen near-Coord-limit operands without overflow, including valid tiny scale.");
    Clair.Test.Assertions.assert_true(reporter,
      checked([1 => 0], 0, huge) and then
      not checked([1 => 1], 0, huge) and then
      not checked([1 => 0], 1, huge),
      "Extreme valid magnification distinguishes known zero from nonzero affine or native operands.");
    Clair.Test.Assertions.assert_true(reporter,
      checked([1 => 246_723], 0,
        (Interfaces.Integer_64'Last, Interfaces.Integer_64'Last)) and then
      checked([1 => 246_723], 0,
        (Interfaces.Integer_64'Last - 1, Interfaces.Integer_64'Last)) and then
      not checked([1 => 246_723], 0,
        (Interfaces.Integer_64'Last, Interfaces.Integer_64'Last - 1)) and then
      checked([1 => 123_361], 0,
        (Interfaces.Integer_64'Last, Interfaces.Integer_64'Last - 1)),
      "Exact wide rational comparison distinguishes infinitesimally below, equal and above unit scale.");
    -- Exact native threshold exponent 21-e crosses the signed Coord
    -- width here. These independent expected values exercise clamp boundaries.
    Clair.Test.Assertions.assert_true(reporter,
      checked([1 => 0], Guiyom.Coord'Last, (1, 2 ** 42)) and then
      checked([1 => 0], 2 ** 62 - 1, (1, 2 ** 41)) and then
      not checked([1 => 0], 2 ** 62, (1, 2 ** 41)),
      "Prepared native threshold clamps only when the exact power exceeds Coord range.");
    Clair.Test.Assertions.assert_true(reporter,
      checked([1 => 0], 1, (2 ** 20, 1)) and then
      not checked([1 => 0], 2, (2 ** 20, 1)) and then
      checked([1 => 0], 0, (2 ** 21, 1)) and then
      not checked([1 => 0], 1, (2 ** 21, 1)) and then
      checked([1 => 0], 0, (2 ** 22, 1)) and then
      not checked([1 => 0], 1, (2 ** 22, 1)),
      "Prepared native exponent-zero boundary admits zero without admitting a nonzero native coordinate.");
    Clair.Test.Assertions.assert_true(reporter,
      checked([1 => 1], 0, (2 ** 17, 1)) and then
      not checked([1 => 2], 0, (2 ** 17, 1)) and then
      not checked([1 => 1], 0, (2 ** 18, 1)) and then
      checked([1 => 0], 0, (2 ** 21, 1)) and then
      checked([1 => 0], 0, (2 ** 22, 1)) and then
      checked([1 => 0], 0, (2 ** 23, 1)) and then
      not checked([1 => 1], 0, (2 ** 21, 1)) and then
      not checked([1 => 1], 0, (2 ** 22, 1)) and then
      not checked([1 => 1], 0, (2 ** 23, 1)),
      "Prepared affine power at and below zero preserves exact zero and rejects every nonzero sum.");
    for bound in -1 .. 0 loop
      rejected := False;
      declare limits : Admission.Prepared_Limits; begin
        begin
          declare accepted : constant Boolean :=
            Admission.supported([1 .. 0 => 0], Guiyom.Coord(bound), limits);
            pragma Unreferenced(accepted);
          begin null; end;
        exception when e : Program_Error =>
          if Ada.Exceptions.Exception_Message(e) /= "Numeric admission: limits are unprepared" then raise; end if;
          rejected := True;
        end;
      end;
      Clair.Test.Assertions.assert_true(reporter, rejected,
        "Default limits reject even empty operands and unavailable native evidence before use.");
    end loop;
    rejected := False;
    begin
      declare
        limits : constant Admission.Prepared_Limits := Admission.prepare(unit);
        accepted : constant Boolean := Admission.supported([1 .. 17 => 0], 0, limits);
        pragma Unreferenced(accepted);
      begin null; end;
    exception when e : Program_Error =>
      if Ada.Exceptions.Exception_Message(e) /= "Numeric admission: fixed paint path exceeded" then raise; end if;
      rejected := True;
    end;
    Clair.Test.Assertions.assert_true(reporter, rejected,
      "Prepared overload preserves the seventeenth-operand contract rejection.");
    rejected := False;
    begin
      declare
        accepted : constant Boolean := checked([1 .. 17 => 0], 0, unit);
        pragma Unreferenced(accepted);
      begin null; end;
    exception when e : Program_Error =>
      if Ada.Exceptions.Exception_Message(e) /= "Numeric admission: fixed paint path exceeded" then raise; end if;
      rejected := True;
    end;
    Clair.Test.Assertions.assert_true(reporter, rejected,
      "A seventeenth affine operand is an explicit bounded-path contract error.");
  end test_numeric_admission;


  procedure test_scroll_numeric_reflow
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package WT renames Guiyom.Widget.Tester;
    package Windows renames Guiyom.Widget.Window;
    package Window_Tester renames Guiyom.Widget.Window.Tester;
    session : aliased Guiyom.Session.Context;
    initialized, paused, cleanup_started, window_cleanup_failed : Boolean := False;
    window : aliased Windows.Handle := Windows.NULL_HANDLE;
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action : Guiyom.Actions.Action_Access := null;
    state : aliased Tests.Menu_Window.State;
    display : access Guiyom.Display.Context'Class := null;
    root, view, area, viewport, content, row, label : Guiyom.Widget.Widget_Access := null;
    snapshot : Guiyom.Snapshot.Window_Snapshot;
    creates, shows : Natural := 0;
    rejected : Boolean := False;
    procedure drop (item : in out Guiyom.Widget.Widget_Access) is
      held : constant Guiyom.Widget.Widget_Access := item;
    begin
      item := null;
      if held /= null then Guiyom.Widget.release_live(held); end if;
    end drop;
    procedure drain (execute_commands : Boolean := True) is
      command : Guiyom.Display_Commands.Command_Access := null;
      found : Boolean;
    begin
      for pass in 1 .. 4 loop
        Guiyom.Session.Tester.publish_control_commands_for_test(session);
        loop
          Guiyom.Session.Tester.take_control_command_for_test(session, command, found);
          exit when not found;
          if command.kind = Guiyom.Display_Commands.Create_Window then creates := creates + 1;
          elsif command.kind = Guiyom.Display_Commands.Show_Window then shows := shows + 1; end if;
          if execute_commands then Guiyom.Display.Command_Execution.execute(command, display.all); end if;
          Guiyom.Display_Commands.release(command);
        end loop;
        exit when not Guiyom.Session.Tester.control_publication_is_pending_for_test(session);
      end loop;
    exception when others => Guiyom.Display_Commands.release(command); raise;
    end drain;
    procedure layout is
    begin
      for pass in 1 .. 4 loop
        Window_Tester.dispatch_visual_for_test(window);
        exit when not Window_Tester.is_layout_pending(window);
      end loop;
      drain;
    end layout;
    procedure observe (scale : Positive := 1) is
      sequence : Guiyom.Window_Surface_Observation_Sequence;
      observation : Guiyom.Window_Surface_Observation;
    begin
      display.issue_surface_observation(window.get_handle,
        (Interfaces.Integer_64(scale), 1), sequence);
      observation :=
        (sequence => sequence, display_scale_numerator => Interfaces.Integer_32(scale),
         display_scale_denominator => 1, logical_extent_available => True,
         logical_width => Interfaces.Integer_64(snapshot.initial_client_size.width),
         logical_height => Interfaces.Integer_64(snapshot.initial_client_size.height),
         physical_extent_available => True,
         physical_width => Interfaces.Integer_64(snapshot.initial_client_size.width) * Interfaces.Integer_64(scale),
         physical_height => Interfaces.Integer_64(snapshot.initial_client_size.height) * Interfaces.Integer_64(scale),
         presentation_available => True, others => <>);
      display.qualify_surface_observation(window.get_handle, observation);
      declare ev : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Window_Resize, source => Guiyom.Events.Native_Input,
         window_id => window.get_handle, resize => (observation => observation), others => <>);
      begin Window_Tester.dispatch_event_for_test(window, ev.kind, ev'Access); end;
      declare actual : constant Guiyom.Scale_Set := view.get_scales; begin
        Clair.Test.Assertions.assert_true(reporter,
          actual.display_scale.numerator = Interfaces.Integer_64(scale) and then
          actual.display_scale.denominator = 1,
          "Qualified native observation commits the exact requested display scale before numeric reflow.");
      end;
    end observe;
    procedure check_chrome_numeric_rejection is
      numeric_rejected : Boolean := False;
    begin
      begin
        view.measure
          ((horizontal => (0, Guiyom.unbounded_limit),
            vertical => (0, Guiyom.unbounded_limit)));
      exception when e : Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result =>
        if Ada.Exceptions.Exception_Message(e) /= "Menu backend numeric chrome unsupported" then raise; end if;
        numeric_rejected := True;
      end;
      Clair.Test.Assertions.assert_true(reporter, numeric_rejected,
        "Chrome-only negative control reaches the exact numeric rejection, not merely finite fit.");
    end check_chrome_numeric_rejection;
    procedure close_window is
    begin
      if window_cleanup_failed then
        raise Program_Error with "Numeric fixture Window cleanup already failed";
      end if;
      drop(label); drop(row); drop(content); drop(viewport); drop(area); drop(view); drop(root);
      if not window.is_null then Windows.destroy(window); end if;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
      Guiyom.Session.Tester.process_widget_gc_for_test(session);
      drain;
    exception when others =>
      window_cleanup_failed := True;
      raise;
    end close_window;
    procedure cleanup is
    begin
      if cleanup_started then
        raise Program_Error with "Numeric fixture cleanup already attempted";
      end if;
      cleanup_started := True;
      if initialized then
        close_window;
        if paused then
          paused := False;
          Guiyom.Display.Reference_Provider.resume_control_processing(display.all);
        end if;
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
      end if;
      Guiyom.Menus.destroy(model);
      Guiyom.Actions.release(action);
    end cleanup;
  begin
    state.window := window'Unchecked_Access;
    Guiyom.Menus.append_item(model.all, "A", null);
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
    display := Guiyom.Session.Widget_Bridge.get_display(session);
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported(display.all, True);
    Guiyom.Display.Reference_Provider.set_resizable_control_supported(display.all, True);
    Guiyom.Display.Reference_Provider.pause_control_processing(display.all); paused := True;
    drain;
    Guiyom.Display.Reference_Provider.set_initial_typography_for_test(display.all,
      (status => Guiyom.Display.Initial_Typography_Ready, text_scale_factor => (10_000, 1)));
    begin
      window := create_measured_window(session'Unchecked_Access, model, (1_000_000, 1_000_000),
        overflow => Scroll_Overflow);
    exception when e : Unsupported_Fixed_Size =>
      if Ada.Exceptions.Exception_Message(e) /= "Measured Menu backend numeric geometry unsupported" then raise; end if;
      rejected := True;
    end;
    -- Never execute an unexpected giant Create: rejection must precede publication.
    drain(execute_commands => False);
    Clair.Test.Assertions.assert_true(reporter,
      rejected and then window.is_null and then creates = 0 and then shows = 0,
      "Unsupported numeric paragraph geometry rejects before any native Create or Show.");
    for pass in 1 .. 16 loop
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
      Guiyom.Session.Tester.process_widget_gc_for_test(session);
      exit when Guiyom.Session.Tester.z_order_window_count(session) = 0;
    end loop;
    Clair.Test.Assertions.assert_true(reporter,
      Guiyom.Session.Tester.z_order_window_count(session) = 0,
      "Initial numeric rejection settles ordinary construction ownership.");
    Guiyom.Display.Reference_Provider.set_initial_typography_for_test(display.all,
      (status => Guiyom.Display.Initial_Typography_Ready, text_scale_factor => (1, 1)));
    Guiyom.Menus.destroy(model); model := Guiyom.Menus.create;
    for index in 1 .. 6 loop
      action := Guiyom.Actions.create("numeric-row" & Positive'Image(index),
        execute'Access, state'Address, destroy_action'Access);
      Guiyom.Menus.append_item(model.all, [1 .. 200 => 'W'], action); action := null;
    end loop;
    for mutation in 1 .. 7 loop
      window := create_measured_window(session'Unchecked_Access, model, (320, 180),
        overflow => Scroll_Overflow);
      drain;
      Window_Tester.capture_recovery_snapshot_for_test(window, snapshot);
      root := Window_Tester.retain_widget_for_test(window);
      view := WT.retain_child_for_test(root.all, 1);
      area := WT.retain_child_for_test(view.all, 1);
      viewport := WT.retain_child_for_test(area.all, 1);
      content := WT.retain_child_for_test(viewport.all, 1);
      row := WT.retain_child_for_test(content.all, 1);
      label := WT.retain_child_for_test(row.all, 1);
      window.set_visible(True); drain;
      Window_Tester.set_realized_for_test(window, True);
      observe; layout;
      if mutation = 2 then
        Guiyom.Widget.Label.Label_Access(label).set_font_size(64);
      elsif mutation = 3 or else mutation = 4 then
        Guiyom.Widget.Label.Label_Access(label).set_text([1 .. 4096 => 'W']);
        if mutation = 4 then Guiyom.Widget.Label.Label_Access(label).set_font_size(24); end if;
      end if;
      layout;
      Clair.Test.Assertions.assert_true(reporter,
        window.is_visible and then navigate(window, First_Item),
        "Every numeric reflow rejection starts from a positively admitted current selection.");
      case mutation is
        when 1 =>
          declare policy : Guiyom.Size_Policy := row.get_size_policy; begin
            policy.horizontal := Guiyom.fixed_size(1_000_000, 1).horizontal;
            row.set_size_policy(policy);
          end;
        when 2 =>
          Guiyom.Widget.Label.Label_Access(label).set_text([1 .. 4096 => 'W']);
        when 3 =>
          declare definition : Guiyom.Theme.Definition := view.get_theme; begin
            definition.typography.default_font.size := 64;
            window.set_theme(definition);
          end;
        when 4 => observe(2);
        when 5 =>
          Guiyom.Widget.Layout.Box.set_child_grow_weight
            (Guiyom.Widget.Layout.Box.Object(content.all), row, 1);
          declare
            policy : Guiyom.Size_Policy := content.get_size_policy;
            inflated : constant Guiyom.Size_Policy := Guiyom.fixed_size(1, 1_000_000);
          begin
            policy.vertical := inflated.vertical;
            content.set_size_policy(policy);
          end;
        when 6 =>
          declare definition : Guiyom.Theme.Definition := view.get_theme; begin
            definition.typography.default_font.size := 1;
            window.set_theme(definition);
          end;
        when 7 =>
          for index in 1 .. WT.child_count_for_test(content.all) loop
            declare item : Guiyom.Widget.Widget_Access :=
              WT.retain_child_for_test(content.all, index);
            begin
              begin item.set_visible(False);
              exception when others => drop(item); raise; end;
              drop(item);
            end;
          end loop;
          layout;
          Clair.Test.Assertions.assert_true(reporter, window.is_visible,
            "All-hidden rows retain a positively admitted ordinary chrome envelope.");
          declare definition : Guiyom.Theme.Definition := view.get_theme; begin
            definition.metrics.scroll_bar_extent := 1_000_000;
            window.set_theme(definition);
          end;
      end case;
      Clair.Test.Assertions.assert_true(reporter,
        not navigate(window, Activate_Current) and then state.count = 0,
        "Changed row/text/Theme/display inputs cannot activate old numeric admission.");
      if mutation = 7 then check_chrome_numeric_rejection; end if;
      layout;
      declare
        actual_client : constant Guiyom.Rect := root.get_geometry;
        preferred : constant Guiyom.Size := view.get_measure_result.preferred;
      begin
        Ada.Text_IO.Put_Line("NUMERIC_REFLOW mode=" & Positive'Image(mutation) &
          " visible=" & Boolean'Image(window.is_visible) &
          " pending=" & Boolean'Image(Window_Tester.is_layout_pending(window)) &
          " actions=" & Natural'Image(state.count) &
          " client=" & Guiyom.Coord'Image(actual_client.width) & "," &
            Guiyom.Coord'Image(actual_client.height) &
          " preferred=" & Guiyom.Extent'Image(preferred.width) & "," &
            Guiyom.Extent'Image(preferred.height));
      end;
      if mutation = 4 then
        declare
          token : Guiyom.Widget.Lock_Token;
          bound : Guiyom.Coord;
          paragraph : Guiyom.Text_Layout.Extents;
          alignment : Guiyom.Widget.Label.Horizontal_Alignment;
        begin
          root.acquire(token);
          begin
            Guiyom.Widget.Label.Presentation.query_numeric_bound_locked
              (Guiyom.Widget.Label.Object(label.all), bound, paragraph, alignment);
            declare
              scales : constant Guiyom.Scale_Set := view.get_scales;
              metrics : constant Guiyom.Widget.Menu_Item_View.Planning.Parameters :=
                Guiyom.Widget.Menu_Item_View.Planning.resolve(view.get_theme, scales);
              row_size : constant Guiyom.Size := row.get_measure_result.preferred;
              label_size : constant Guiyom.Size := label.get_measure_result.preferred;
              column_size : constant Guiyom.Size := content.get_measure_result.preferred;
            begin
              Ada.Text_IO.Put_Line("NUMERIC_SCALE_EVIDENCE bound=" & Guiyom.Coord'Image(bound) &
                " paragraph=" & Guiyom.Coord'Image(paragraph.width) & "," & Guiyom.Coord'Image(paragraph.height) &
                " row=" & Guiyom.Extent'Image(row_size.width) & "," & Guiyom.Extent'Image(row_size.height) &
                " label=" & Guiyom.Extent'Image(label_size.width) & "," & Guiyom.Extent'Image(label_size.height) &
                " column=" & Guiyom.Extent'Image(column_size.width) & "," & Guiyom.Extent'Image(column_size.height) &
                " pad_x=" & Guiyom.Extent'Image(metrics.pad_x) &
                " alignment=" & Guiyom.Widget.Label.Horizontal_Alignment'Image(alignment) &
                " scale=" & Interfaces.Integer_64'Image(scales.display_scale.numerator) & "/" &
                  Interfaces.Integer_64'Image(scales.display_scale.denominator));
            end;
          exception when others => Guiyom.Widget.release(token); raise; end;
          Guiyom.Widget.release(token);
        end;
      end if;
      if mutation = 6 then
        declare
          actual_client : constant Guiyom.Rect := root.get_geometry;
          preferred : constant Guiyom.Size := view.get_measure_result.preferred;
        begin
          Clair.Test.Assertions.assert_true(reporter,
            window.is_visible and then navigate(window, First_Item) and then state.count = 0 and then
            actual_client.width = Guiyom.Coord(snapshot.initial_client_size.width) and then
            actual_client.height = Guiyom.Coord(snapshot.initial_client_size.height) and then
            preferred.width < Guiyom.Extent(actual_client.width) and then
            preferred.height <= Guiyom.Extent(actual_client.height),
            "Shrinking natural font geometry preserves a materially larger fixed client and its complete admitted numeric envelope.");
        end;
      else
        Clair.Test.Assertions.assert_true(reporter,
          not window.is_visible and then state.count = 0,
          "Unsupported numeric reflow hides the fixed Scroll menu without selection or implicit resize.");
      end if;
      close_window;
    end loop;
    -- Empty roots still paint chrome and therefore require independent
    -- numeric admission even though the per-visible-row loop is empty.
    Guiyom.Menus.destroy(model); model := Guiyom.Menus.create;
    window := create_measured_window(session'Unchecked_Access, model, (320, 180),
      overflow => Scroll_Overflow);
    drain;
    Window_Tester.capture_recovery_snapshot_for_test(window, snapshot);
    root := Window_Tester.retain_widget_for_test(window);
    view := WT.retain_child_for_test(root.all, 1);
    window.set_visible(True); drain;
    Window_Tester.set_realized_for_test(window, True);
    observe; layout;
    Clair.Test.Assertions.assert_true(reporter, window.is_visible,
      "Empty Scroll menu has a positive ordinary chrome-only admission.");
    declare definition : Guiyom.Theme.Definition := view.get_theme; begin
      definition.metrics.scroll_bar_extent := 1_000_000;
      window.set_theme(definition);
    end;
    check_chrome_numeric_rejection;
    layout;
    Clair.Test.Assertions.assert_true(reporter, not window.is_visible,
      "Empty Scroll menu rejects unsupported chrome without needing a visible row.");
    close_window;
    declare prior_creates : constant Natural := creates; begin
      Guiyom.Display.Reference_Provider.set_initial_typography_for_test(display.all,
        (status => Guiyom.Display.Initial_Typography_Ready, text_scale_factor => (10_000, 1)));
      -- Text scaling affects paragraphs, not display-scaled chrome. There
      -- are no rows here: a large text factor is not an oversized operand.
      window := create_measured_window(session'Unchecked_Access, model, (1_000_000, 1_000_000),
        overflow => Scroll_Overflow);
      Window_Tester.capture_recovery_snapshot_for_test(window, snapshot);
      Ada.Text_IO.Put_Line("EMPTY_TEXT_SCALE client=" &
        Guiyom.Extent'Image(snapshot.initial_client_size.width) & "," &
        Guiyom.Extent'Image(snapshot.initial_client_size.height));
      -- Check bounded actual allocation BEFORE executing any native Create.
      Clair.Test.Assertions.assert_true(reporter, not window.is_null and then
        snapshot.initial_client_size.width > 0 and then snapshot.initial_client_size.width <= 320 and then
        snapshot.initial_client_size.height > 0 and then snapshot.initial_client_size.height <= 180 and then
        creates = prior_creates,
        "Empty initial high-text-scale admission remains finite-small before native Create.");
      drain;
      Clair.Test.Assertions.assert_true(reporter, creates = prior_creates + 1,
        "The positively bounded empty high-text-scale window publishes its ordinary Create.");
    end;
    cleanup;
    Clair.Test.Assertions.assert_true(reporter, state.destroyed = 6,
      "Numeric rejection paths release every retained semantic Action exactly once.");
  exception when primary : others =>
    begin cleanup;
    exception when secondary : others =>
      Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information(primary));
      Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information(secondary));
      GNAT.OS_Lib.OS_Exit(1);
    end;
    raise;
  end test_scroll_numeric_reflow;

  type Numeric_Probe_Mode is (Normal_Measurement, Current_Rejection, Stale_Rejection);
  type Numeric_Probe_Label is new Guiyom.Widget.Label.Object with record
    mode : Numeric_Probe_Mode := Normal_Measurement;
    rejected_count : Natural := 0;
  end record;
  type Numeric_Probe_Access is access all Numeric_Probe_Label;
  overriding function on_measure
    (self : in out Numeric_Probe_Label; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result;
  overriding function on_measure
    (self : in out Numeric_Probe_Label; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result
  is
    result : constant Guiyom.Measure_Result :=
      Guiyom.Widget.Label.on_measure(Guiyom.Widget.Label.Object(self), constraints);
    parent : Guiyom.Widget.Widget_Access;
  begin
    if self.mode /= Normal_Measurement then
      self.rejected_count := self.rejected_count + 1;
      if self.mode = Stale_Rejection then
        self.mode := Normal_Measurement;
        parent := self.get_parent;
        -- Deterministic freshness-branch injection, not a native race. Real
        -- Label shaping has completed; only the existing root revision changes.
        Guiyom.Widget.Tester.set_layout_revision_for_test(parent.all,
          Guiyom.Widget.Tester.layout_revision_for_test(parent.all) + 1);
      end if;
      raise Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result with
        "test numeric measurement result";
    end if;
    return result;
  end on_measure;

  procedure test_numeric_rejection_freshness
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Windows renames Guiyom.Widget.Window;
    package Tester renames Guiyom.Widget.Window.Tester;
    session : aliased Guiyom.Session.Context;
    window : Windows.Handle := Windows.NULL_HANDLE;
    probe : Numeric_Probe_Access := null;
    detached : Guiyom.Widget.Widget_Access := null;
    initialized, paused, cleanup_started : Boolean := False;
    display : access Guiyom.Display.Context'Class := null;
    constraints : constant Guiyom.Measure_Constraints :=
      (horizontal => (0, Guiyom.finite_limit(320)),
       vertical => (0, Guiyom.finite_limit(180)));
    procedure drain is
      command : Guiyom.Display_Commands.Command_Access := null;
      found : Boolean;
    begin
      for pass in 1 .. 4 loop
        Guiyom.Session.Tester.publish_control_commands_for_test(session);
        loop
          Guiyom.Session.Tester.take_control_command_for_test(session, command, found);
          exit when not found;
          Guiyom.Display.Command_Execution.execute(command, display.all);
          Guiyom.Display_Commands.release(command);
        end loop;
        exit when not Guiyom.Session.Tester.control_publication_is_pending_for_test(session);
      end loop;
    exception when others => Guiyom.Display_Commands.release(command); raise;
    end drain;
    procedure observe is
      sequence : Guiyom.Window_Surface_Observation_Sequence;
      observation : Guiyom.Window_Surface_Observation;
    begin
      display.issue_surface_observation(window.get_handle, (1, 1), sequence);
      observation :=
        (sequence => sequence, display_scale_numerator => 1, display_scale_denominator => 1,
         logical_extent_available => True, logical_width => 320, logical_height => 180,
         physical_extent_available => True, physical_width => 320, physical_height => 180,
         presentation_available => True, others => <>);
      display.qualify_surface_observation(window.get_handle, observation);
      declare ev : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Window_Resize, source => Guiyom.Events.Native_Input,
         window_id => window.get_handle, resize => (observation => observation), others => <>);
      begin Tester.dispatch_event_for_test(window, ev.kind, ev'Access); end;
    end observe;
    procedure cleanup is
    begin
      if cleanup_started then raise Program_Error with "Numeric branch cleanup already attempted"; end if;
      cleanup_started := True;
      if detached /= null then
        Guiyom.Widget.destroy(detached);
        if detached /= null then
          raise Program_Error with "Numeric branch detached cleanup remains Pending";
        end if;
      end if;
      if not window.is_null then Windows.destroy(window); end if;
      if initialized then
        drain;
        if paused then
          paused := False;
          Guiyom.Display.Reference_Provider.resume_control_processing(display.all);
        end if;
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
      end if;
    end cleanup;
    procedure settle is
    begin
      for pass in 1 .. 4 loop
        Tester.dispatch_visual_for_test(window);
        exit when not Tester.is_layout_pending(window);
      end loop;
      drain;
    end settle;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
    display := Guiyom.Session.Widget_Bridge.get_display(session);
    Guiyom.Display.Reference_Provider.set_resizable_control_supported(display.all, True);
    Guiyom.Display.Reference_Provider.pause_control_processing(display.all); paused := True;
    drain;
    window := Windows.create(session'Unchecked_Access, (320, 180), "Numeric freshness");
    probe := new Numeric_Probe_Label;
    detached := Guiyom.Widget.Widget_Access(probe);
    Guiyom.Widget.Label.set_text(Guiyom.Widget.Label.Object(probe.all), "Actual shaped Label");
    window.add_child(detached); detached := null;
    declare call : Tester.Active_Call; accepted : Boolean; begin
      Tester.acquire_call_for_test(window, call);
      begin
        accepted := Tester.configure_strict_root_for_test
          (call, Guiyom.Widget.Widget_Access(probe), (320, 180));
      exception when others => Tester.release_call_for_test(call); raise; end;
      Tester.release_call_for_test(call);
      Clair.Test.Assertions.assert_true(reporter, accepted and then
        probe.get_measure_result.preferred.width > 0 and then
        probe.get_measure_result.preferred.height > 0,
        "Freshness fixture admits a real shaped Label as the exact strict root.");
    end;
    drain;
    Tester.set_realized_for_test(window, True);
    observe;
    window.set_visible(True); drain;
    probe.repaint;
    settle;
    Ada.Text_IO.Put_Line("NUMERIC_FRESHNESS baseline visible=" & Boolean'Image(window.is_visible) &
      " pending=" & Boolean'Image(Tester.is_layout_pending(window)) &
      " rejected=" & Natural'Image(probe.rejected_count));
    Clair.Test.Assertions.assert_true(reporter,
      window.is_visible and then not Tester.is_layout_pending(window),
      "Current strict Label has positive visible admission before rejection injection.");
    probe.mode := Stale_Rejection;
    Tester.measure_for_test(window, constraints);
    Clair.Test.Assertions.assert_true(reporter,
      probe.rejected_count = 1 and then window.is_visible and then Tester.is_layout_pending(window),
      "Stale numeric rejection preserves newer root revision and leaves layout pending.");
    probe.repaint;
    settle;
    Ada.Text_IO.Put_Line("NUMERIC_FRESHNESS recovery visible=" & Boolean'Image(window.is_visible) &
      " pending=" & Boolean'Image(Tester.is_layout_pending(window)) &
      " rejected=" & Natural'Image(probe.rejected_count));
    Clair.Test.Assertions.assert_true(reporter,
      window.is_visible and then not Tester.is_layout_pending(window) and then
      probe.get_measure_result.preferred.width > 0,
      "Newer ordinary Label measurement recovers without stale rejection hiding it.");
    probe.mode := Current_Rejection;
    Tester.measure_for_test(window, constraints);
    probe.repaint;
    settle;
    Clair.Test.Assertions.assert_true(reporter,
      probe.rejected_count >= 2 and then not window.is_visible,
      "Current typed numeric rejection settles Hide instead of reusing old strict geometry.");
    probe.mode := Normal_Measurement;
    cleanup;
  exception when primary : others =>
    begin cleanup;
    exception when secondary : others =>
      Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information(primary));
      Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information(secondary));
      GNAT.OS_Lib.OS_Exit(1);
    end;
    raise;
  end test_numeric_rejection_freshness;

  procedure test_owned_color_measurement_revision
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Label renames Guiyom.Widget.Label;
    package Presentation renames Guiyom.Widget.Label.Presentation;
    package LT renames Guiyom.Widget.Label.Tester;
    package WT renames Guiyom.Widget.Tester;
    item : constant Label.Label_Access := Label.create("initial");
    owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(item);
    raw, stamp, original_raw, original_stamp, mutation_raw : Interfaces.Unsigned_64;
    rejected : Boolean := False;
  begin
    LT.capture_measurement_revision_for_test(item.all, original_raw, original_stamp);
    Presentation.set_owned_text_color(item.all, (10, 20, 30, 255));
    Presentation.set_owned_text_color(item.all, (30, 20, 10, 255));
    LT.capture_measurement_revision_for_test(item.all, raw, stamp);
    Clair.Test.Assertions.assert_true(reporter,
      raw = original_raw + 2 and then stamp = original_stamp,
      "Consecutive owned color projections advance raw freshness but preserve measurement continuity.");
    for mutation in 1 .. 4 loop
      original_stamp := stamp;
      case mutation is
        when 1 => item.set_text("changed text");
        when 2 => item.set_font_size(19);
        when 3 => item.set_size_policy(Guiyom.fixed_size(17, 23));
        when 4 => item.set_text_color((1, 2, 3, 255));
      end case;
      mutation_raw := WT.layout_revision_for_test(item.all);
      Presentation.set_owned_text_color(item.all, (40, 50, 60, 255));
      LT.capture_measurement_revision_for_test(item.all, raw, stamp);
      Clair.Test.Assertions.assert_true(reporter,
        raw = mutation_raw + 1 and then stamp = mutation_raw and then stamp > original_stamp,
        "Text/font/base Widget/public color mutation breaks the owned-only revision suffix.");
      Presentation.set_owned_text_color(item.all, (60, 50, 40, 255));
      LT.capture_measurement_revision_for_test(item.all, raw, original_stamp);
      Clair.Test.Assertions.assert_true(reporter, original_stamp = stamp,
        "A subsequent owned color resumes only the new proven measurement base.");
    end loop;
    WT.set_layout_revision_for_test(item.all, Interfaces.Unsigned_64'Last);
    Presentation.set_owned_text_color(item.all, (70, 80, 90, 255));
    LT.capture_measurement_revision_for_test(item.all, raw, stamp);
    Clair.Test.Assertions.assert_true(reporter,
      raw = Interfaces.Unsigned_64'Last and then stamp = Interfaces.Unsigned_64'Last,
      "Saturated raw revision never becomes an eligible measurement stamp.");
    -- Finalize leaves caller-owned storage alive but closes Label admission.
    item.finalize;
    original_raw := WT.layout_revision_for_test(item.all);
    begin
      Presentation.set_owned_text_color(item.all, (90, 80, 70, 255));
    exception when e : Program_Error =>
      if Ada.Exceptions.Exception_Message(e) /=
        "Guiyom.Widget.Label: access requires a live Label"
      then raise; end if;
      rejected := True;
    end;
    Clair.Test.Assertions.assert_true(reporter,
      rejected and then WT.layout_revision_for_test(item.all) = original_raw,
      "Real retired-Label preflight rejects owned projection before any revision mutation.");
    Guiyom.Widget.destroy(owner);
  exception
    when primary : others =>
      begin Guiyom.Widget.destroy(owner);
      exception when secondary : others =>
        Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
          Ada.Exceptions.Exception_Information(primary));
        Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
          Ada.Exceptions.Exception_Information(secondary));
        GNAT.OS_Lib.OS_Exit(1);
      end;
      raise;
  end test_owned_color_measurement_revision;


  type Throwing_Projected_Child is new Guiyom.Widget.Object with null record;
  overriding procedure on_draw
    (self : in out Throwing_Projected_Child; batch : in out Guiyom.Render_Commands.Batch);
  overriding procedure on_draw
    (self : in out Throwing_Projected_Child; batch : in out Guiyom.Render_Commands.Batch) is
    pragma Unreferenced(self, batch);
  begin
    raise Program_Error with "projected child draw failure";
  end on_draw;


  procedure test_scroll_integer_projection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package WT renames Guiyom.Widget.Tester;
    package MT renames Guiyom.Widget.Menu_View.Tester;
    package RC renames Guiyom.Render_Commands;
    package RR renames Guiyom.Render_Resources;
    use type Ada.Containers.Count_Type;
    use type RC.Command_Vectors.Vector;
    use type RC.Action;
    use type RR.Paragraph_Resource_View;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    root, view, area, viewport, content, first_row : Guiyom.Widget.Widget_Access := null;
    original, base, working : MT.Projection_Geometry;
    geometry_saved : Boolean := False;
    detached_content_owner : Guiyom.Widget.Widget_Access := null;
    detached_destroy_attempted, detached_destroy_failed, detached_content_pending : Boolean := False;
    expected, actual, neighbor : RC.Batch;
    type Shift is record x, y : Guiyom.Coord; end record;
    shifts : constant array (Positive range 1 .. 4) of Shift :=
      [(2 ** 24 - 1, 2 ** 24 + 1), (2 ** 24, 2 ** 24),
       (2 ** 24 + 1, 2 ** 24 - 1),
       (Guiyom.Coord'Last - 4_096, Guiyom.Coord'Last - 8_192)];
    rejected : Boolean := False;

    use type Clair.Status.Code;
    use type Guiyom.Renderer.Renderer_Access;
    use type Guiyom.Renderer.Render_Target_Generation;
    use type System.Address;
    use type Interfaces.Unsigned_32;
    raster_width : constant := 384;
    raster_height : constant := 256;
    type Pixel_Buffer is array (0 .. raster_width * raster_height - 1)
      of Interfaces.Unsigned_32;
    package Pixel_Views is new System.Address_To_Access_Conversions(Pixel_Buffer);
    raster_factory : Guiyom.Renderer_Factory.Factory_Access := null;
    raster : Guiyom.Renderer.Renderer_Access := null;
    raster_cleanup_attempted, raster_cleanup_failed : Boolean := False;
    expected_pixels, actual_pixels, neighbor_pixels : Pixel_Buffer;
    factors : constant array (Positive range 1 .. 3) of Guiyom.Rational_Scale :=
      [(1, 1), (3, 2), (2, 1)];
    factor : Guiyom.Rational_Scale := (1, 1);

    procedure initialize_raster is
      status : Clair.Status.Code;
    begin
      raster_factory := Guiyom.Session.Tester.get_renderer_factory_for_test(session);
      status := raster_factory.create_renderer(raster_width, raster_height, raster);
      if status /= Clair.Status.OK or else raster = null then
        raise Program_Error with "Projection raster creation failed";
      end if;
      if raster.all not in Guiyom.Renderer.Skia.Object'Class then
        raise Program_Error with "Projection fixture requires actual Skia renderer";
      end if;
    end initialize_raster;
    function raster_pixels (batch : RC.Batch) return Pixel_Buffer is
      address : System.Address;
    begin
      raster.draw_batch(batch, 0);
      if raster.frame_target_generation(0) /= raster.current_target_generation or else
         raster.get_buffer_width(0) /= raster_width or else
         raster.get_buffer_height(0) /= raster_height
      then raise Program_Error with "Projection raster frame was not published"; end if;
      address := raster.get_pixels(0);
      if address = System.Null_Address then
        raise Program_Error with "Projection raster pixels unavailable";
      end if;
      return Pixel_Views.To_Pointer(address).all;
    end raster_pixels;
    function has_ink (pixels : Pixel_Buffer) return Boolean is
    begin
      for pixel of pixels loop
        if pixel /= 16#FFFF_FFFF# then return True; end if;
      end loop;
      return False;
    end has_ink;
    procedure cleanup_raster is
      status : Clair.Status.Code;
    begin
      if raster_cleanup_attempted then
        if raster_cleanup_failed then
          raise Program_Error with "Projection raster cleanup already failed; provider retained";
        end if;
        return;
      end if;
      raster_cleanup_attempted := True;
      if raster /= null then
        status := raster_factory.destroy_renderer(raster);
        if status /= Clair.Status.OK then
          raise Program_Error with "Projection raster destruction failed";
        end if;
      end if;
      raster_factory := null;
    exception when others =>
      raster_cleanup_failed := True;
      raise;
    end cleanup_raster;

    procedure drop (value : in out Guiyom.Widget.Widget_Access) is
      held : constant Guiyom.Widget.Widget_Access := value;
    begin
      value := null;
      if held /= null then Guiyom.Widget.release_live(held); end if;
    end drop;
    procedure restore_geometry is
      saved : MT.Projection_Geometry := original;
    begin
      if geometry_saved then
        geometry_saved := False;
        MT.projection_geometry_for_test
          (Guiyom.Widget.Menu_View.Object'Class(view.all), saved, install => True);
      end if;
    end restore_geometry;
    procedure retire_detached_content is
    begin
      if detached_destroy_attempted then
        if detached_destroy_failed then
          raise Program_Error with "Detached projection content cleanup already failed";
        end if;
        return;
      end if;
      if content /= null and then content.get_parent = null then
        detached_content_owner := content;
      end if;
      if detached_content_owner /= null then
        detached_destroy_attempted := True;
        Guiyom.Widget.destroy(detached_content_owner);
        detached_content_pending := detached_content_owner /= null;
      end if;
    exception when others =>
      detached_destroy_failed := True;
      raise;
    end retire_detached_content;

    procedure cleanup is
      first : Ada.Exceptions.Exception_Occurrence;
      failed : Boolean := False;
      procedure remember (e : Ada.Exceptions.Exception_Occurrence) is
      begin
        if not failed then Ada.Exceptions.Save_Occurrence(first, e); failed := True; end if;
      end remember;
    begin
      begin restore_geometry; exception when e : others => remember(e); end;
      begin RC.clear(actual); exception when e : others => remember(e); end;
      begin RC.clear(expected); exception when e : others => remember(e); end;
      begin RC.clear(neighbor); exception when e : others => remember(e); end;
      begin cleanup_raster; exception when e : others => remember(e); end;
      if raster_cleanup_failed then
        -- Dependency stop: never release Widgets or the Runtime lease under an
        -- uncertain renderer. Outer fixture failure prints both occurrences
        -- and stops the test process without retrying destruction.
        Ada.Exceptions.Reraise_Occurrence(first);
      end if;
      begin retire_detached_content; exception when e : others => remember(e); end;
      if detached_destroy_failed then Ada.Exceptions.Reraise_Occurrence(first); end if;
      begin drop(first_row); exception when e : others => remember(e); end;
      begin drop(content); exception when e : others => remember(e); end;
      if detached_content_pending then
        detached_content_pending := False;
        begin Guiyom.Widget.destroy(detached_content_owner);
        exception when e : others =>
          detached_destroy_failed := True; remember(e);
        end;
        if detached_destroy_failed then Ada.Exceptions.Reraise_Occurrence(first); end if;
      end if;
      if detached_content_owner /= null then
        detached_destroy_failed := True;
        raise Program_Error with "Detached projection content did not reach terminal ownership";
      end if;
      begin drop(viewport); exception when e : others => remember(e); end;
      begin drop(area); exception when e : others => remember(e); end;
      begin drop(view); exception when e : others => remember(e); end;
      begin drop(root); exception when e : others => remember(e); end;
      begin
        if not window.is_null then Guiyom.Widget.Window.destroy(window); end if;
      exception when e : others => remember(e); end;
      begin Guiyom.Menus.destroy(model); exception when e : others => remember(e); end;
      if initialized and then not raster_cleanup_failed then
        initialized := False;
        begin Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
        exception when e : others => remember(e); end;
      end if;
      if failed then Ada.Exceptions.Reraise_Occurrence(first); end if;
    end cleanup;

    procedure install (horizontal, vertical, local_delta : Guiyom.Coord) is
    begin
      working := base;
      working.content.x := -horizontal;
      working.content.y := -vertical;
      working.content.width := base.content.width + horizontal;
      working.content.height := base.content.height + vertical;
      for index in working.rows'Range loop
        working.rows(index).x := base.rows(index).x + horizontal + local_delta;
        working.rows(index).y := base.rows(index).y + vertical + local_delta;
      end loop;
      MT.projection_geometry_for_test
        (Guiyom.Widget.Menu_View.Object'Class(view.all), working, install => True);
    end install;


    procedure check_unpublished_retirement is
      spare : Guiyom.Widget.Scroll_Area.Scroll_Area_Access := null;
      spare_owner, child, detached_owner : Guiyom.Widget.Widget_Access := null;
      spare_viewport : Guiyom.Widget.Widget_Access := null;
      owned_child : Guiyom.Widget.Widget_Access := null;
      refused, settlement_started, detached_pending : Boolean := False;
      procedure settle is
      begin
        if settlement_started then
          raise Program_Error with "Projection spare cleanup already attempted";
        end if;
        settlement_started := True;
        if child /= null then Guiyom.Widget.destroy(child); end if;
        -- Exact retained child may be detached only if attachment itself failed.
        if owned_child /= null and then owned_child.get_parent = null then
          detached_owner := owned_child;
          Guiyom.Widget.destroy(detached_owner);
          -- Only a successful return with a nonnull owner is a Pending
          -- receipt. An exception cannot authorize the completion below.
          detached_pending := detached_owner /= null;
          drop(owned_child);
          if detached_pending then
            Guiyom.Widget.destroy(detached_owner);
          end if;
        else
          drop(owned_child);
        end if;
        drop(spare_viewport);
        Guiyom.Widget.destroy(spare_owner);
      end settle;
    begin
      spare := Guiyom.Widget.Scroll_Area.create;
      spare_owner := Guiyom.Widget.Widget_Access(spare);
      child := new Throwing_Projected_Child;
      child.set_visible(True);
      child.set_size_policy(Guiyom.fixed_size(16, 16));
      spare.set_content(child); child := null;
      spare_viewport := WT.retain_child_for_test(spare.all, 1);
      owned_child := WT.retain_child_for_test(spare_viewport.all, 1);
      Guiyom.Widget.Scroll_Area.Prepared.configure_content_projection(spare.all, owned_child);
      Clair.Test.Assertions.assert_true(reporter,
        spare_owner.get_parent = null and then owned_child.get_parent = spare_viewport,
        "Detached complete Area positively admits initial projection before any Window publication.");
      spare.measure((horizontal => (0, Guiyom.finite_limit(100)),
                     vertical => (0, Guiyom.finite_limit(100))));
      spare.arrange((0, 0, 100, 100));
      declare
        child_holds : constant Natural := WT.active_reference_count_for_test(owned_child.all);
        viewport_holds : constant Natural := WT.active_reference_count_for_test(spare_viewport.all);
        original_failure : Boolean := False;
      begin
        begin spare.draw(actual);
        exception when e : Program_Error =>
          if Ada.Exceptions.Exception_Message(e) /= "projected child draw failure" then raise; end if;
          original_failure := True;
        end;
        Clair.Test.Assertions.assert_true(reporter,
          original_failure and then
          WT.active_reference_count_for_test(owned_child.all) = child_holds and then
          WT.active_reference_count_for_test(spare_viewport.all) = viewport_holds,
          "Ordinary projected child draw failure preserves its original exception and settles exact retained holds.");
        RC.clear(actual);
      end;
      spare_viewport.remove_child(owned_child);
      spare_viewport.add_child(owned_child);
      begin spare_viewport.draw(actual);
      exception when e : Program_Error =>
        refused := Ada.Exceptions.Exception_Message(e) =
          "Viewport content projection retired after topology change";
      end;
      Clair.Test.Assertions.assert_true(reporter,
        refused and then actual.commands.is_empty,
        "Retired unpublished Viewport rejects before emitting Save, Clip or child draw.");
      RC.clear(actual);
      refused := False;
      begin
        Guiyom.Widget.Scroll_Area.Prepared.configure_content_projection(spare.all, owned_child);
      exception when e : Program_Error =>
        refused := Ada.Exceptions.Exception_Message(e) =
          "Viewport projection requires unpublished sole content";
      end;
      Clair.Test.Assertions.assert_true(reporter,
        refused and then spare_owner.get_parent = null and then
        owned_child.get_parent = spare_viewport and then
        WT.child_count_for_test(spare_viewport.all) = 1,
        "Same unpublished sole-child composition rejects reconfiguration after terminal projection retirement.");
      settle;
    exception when primary : others =>
      begin settle;
      exception when secondary : others =>
        Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information(primary));
        Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information(secondary));
        GNAT.OS_Lib.OS_Exit(1);
      end;
      raise;
    end check_unpublished_retirement;

    procedure draw (batch : in out RC.Batch) is
    begin
      RC.clear(batch);
      batch.commands.append(RC.Command'(action => RC.Clear, clear_color => Guiyom.COLOR_WHITE));
      batch.commands.append(RC.Command'(action => RC.Scale,
        scales => (display_scale => factor, text_scale_factor => (1, 1), font_scale => factor)));
      area.draw(batch);
    end draw;

    function same_paragraphs (left, right : RC.Batch) return Boolean is
      count : Natural := 0;
    begin
      if left.commands.length /= right.commands.length then return False; end if;
      for index in left.commands.first_index .. left.commands.last_index loop
        if left.commands(index).action = RC.Draw_Paragraph then
          if right.commands(index).action /= RC.Draw_Paragraph or else
             RR.snapshot(left.paragraph_resources, left.commands(index).paragraph_resource_index) /=
             RR.snapshot(right.paragraph_resources, right.commands(index).paragraph_resource_index)
          then return False; end if;
          count := count + 1;
        end if;
      end loop;
      return count = 3;
    end same_paragraphs;
  begin
    for index in 1 .. 3 loop
      Guiyom.Menus.append_item(model.all, "Projection row" & Positive'Image(index), null);
    end loop;
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported
      (Guiyom.Session.Widget_Bridge.get_display(session).all, True);
    Guiyom.Display.Reference_Provider.set_resizable_control_supported
      (Guiyom.Session.Widget_Bridge.get_display(session).all, True);
    window := create_measured_window(session'Unchecked_Access, model, (320, 180),
      overflow => Scroll_Overflow);
    root := Guiyom.Widget.Window.Tester.retain_widget_for_test(window);
    view := WT.retain_child_for_test(root.all, 1);
    area := WT.retain_child_for_test(view.all, 1);
    viewport := WT.retain_child_for_test(area.all, 1);
    content := WT.retain_child_for_test(viewport.all, 1);
    first_row := WT.retain_child_for_test(content.all, 1);
    -- This is a command-projection fixture, not native Window admission.
    -- Normal finite layout creates real ordinary row/paragraph resources first.
    view.measure((horizontal => (0, Guiyom.finite_limit(320)),
                  vertical => (0, Guiyom.finite_limit(180))));
    view.arrange((0, 0, 320, 180));
    MT.projection_geometry_for_test
      (Guiyom.Widget.Menu_View.Object'Class(view.all), original);
    geometry_saved := True;
    base := original;
    base.viewport.x := 11; base.viewport.y := 13;
    base.content.x := 0; base.content.y := 0;
    base.content.width := base.content.width + 8;
    base.content.height := base.content.height + 9;
    for index in base.rows'Range loop
      base.rows(index).x := base.rows(index).x + 8;
      base.rows(index).y := base.rows(index).y + 9;
    end loop;
    Clair.Test.Assertions.assert_true(reporter,
      base.viewport.width > 0 and then base.viewport.height > 0 and then
      base.content.width < 4_096 and then base.content.height < 4_096,
      "Projection fixture starts with finite ordinary rows, not giant paragraph geometry.");
    initialize_raster;
    for selected_factor of factors loop
      factor := selected_factor;
    install(0, 0, 0);
    draw(actual); -- Publish ordinary draw-owned foreground before comparison.
    draw(neighbor);
    neighbor_pixels := raster_pixels(neighbor);
    for local_step in -1 .. 1 loop
      install(0, 0, Guiyom.Coord(local_step));
      draw(expected);
      expected_pixels := raster_pixels(expected);
      Clair.Test.Assertions.assert_true(reporter, same_paragraphs(expected, expected),
        "Small-coordinate projection emits all three retained ordinary paragraphs.");
      if local_step /= 0 then
        Clair.Test.Assertions.assert_true(reporter, expected.commands /= neighbor.commands and then
          has_ink(expected_pixels) and then expected_pixels /= neighbor_pixels,
          "Adjacent small-coordinate references have distinct commands.");
      end if;
      for shift of shifts loop
        install(shift.x, shift.y, Guiyom.Coord(local_step));
        draw(actual);
        actual_pixels := raster_pixels(actual);
        Clair.Test.Assertions.assert_true(reporter,
          actual.commands = expected.commands and then same_paragraphs(actual, expected) and then
          has_ink(expected_pixels) and then actual_pixels = expected_pixels,
          "Actual Area/Viewport/content draw rebases cumulative origins before emitting identical small integer commands and paragraph identities.");
        Clair.Test.Assertions.assert_true(reporter,
          viewport.find_child_at(10, 11) = content and then
          content.find_child_at(shift.x + 10, shift.y + 11) = first_row,
          "The same finite viewport point retains exact first-row hit identity after cumulative translation.");
      end loop;
    end loop;
    end loop;
    Ada.Text_IO.Put_Line("MENU_PROJECTION_STAGE numeric_pixels_pass");
    restore_geometry;
    Ada.Text_IO.Put_Line("MENU_PROJECTION_STAGE geometry_restored");
    RC.clear(actual); RC.clear(expected); RC.clear(neighbor);
    -- Projection is one-time construction authority, not a transferable flag.
    -- Sacrifice this fixture only after all positive command comparisons.
    Ada.Text_IO.Put_Line("MENU_PROJECTION_STAGE before_live_remove");
    begin viewport.remove_child(content);
    exception when e : Program_Error =>
      if Ada.Exceptions.Exception_Message(e) /=
        "Menu_View: invalid scrolling content provenance" then raise; end if;
      rejected := True;
    end;
    if content.get_parent = null then detached_content_owner := content; end if;
    Clair.Test.Assertions.assert_true(reporter,
      rejected and then detached_content_owner = content and then
      WT.child_count_for_test(viewport.all) = 0,
      "Live Window removal commits detach then rejects invalid strict content; fixture owns detached lifecycle cleanup.");
    Ada.Text_IO.Put_Line("MENU_PROJECTION_STAGE live_remove_rejected_owned");
    check_unpublished_retirement;
    cleanup;
  exception
    when primary : others =>
      begin cleanup;
      exception when secondary : others =>
        Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information(primary));
        Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information(secondary));
        GNAT.OS_Lib.OS_Exit(1);
      end;
      raise;
  end test_scroll_integer_projection;

  procedure test_flat_scroll (reporter : in out Clair.Test.Reporter.Context) is
    package WT renames Guiyom.Widget.Tester;
    package Windows renames Guiyom.Widget.Window;
    package Window_Tester renames Guiyom.Widget.Window.Tester;
    package Scroll renames Guiyom.Widget.Scroll;
    session : aliased Guiyom.Session.Context;
    initialized, paused : Boolean := False;
    window : aliased Windows.Handle := Windows.NULL_HANDLE;
    state : aliased Tests.Menu_Window.State;
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action : Guiyom.Actions.Action_Access := null;
    display : access Guiyom.Display.Context'class := null;
    type Held_Index is
      (Root_Node, View_Node, Area_Node, Viewport_Node, Column_Node,
       First_Row, Last_Row, Horizontal_Bar, Vertical_Bar);
    nodes : array (Held_Index) of Guiyom.Widget.Widget_Access := [others => null];
    h, v : Scroll.Context_Access;
    snapshot : Guiyom.Snapshot.Window_Snapshot;
    creates, shows, reveal_checks : Natural := 0;
    native_shows_before_fresh : Natural := 0;
    before, after : Guiyom.Coord := 0;
    row_rect, viewport_rect, bar_rect : Guiyom.Rect;
    repeat_active, repeat_pointer : Boolean := False;
    minimum_client : Guiyom.Size := (0, 0);
    use type Ada.Real_Time.Time;
    type Phase is (Construction, Initial_Visual, Navigation_Admission,
      Navigation_Layout, Wheel_Admission, Wheel_Layout, Repaint_Opportunity,
      Sequential_Wheel_Admission, Sequential_Wheel_Layout,
      Hover_Admission, Hover_Paint, Hover_Wheel_Layout);
    type Timing is record
      count : Natural := 0;
      total : Duration := 0.0;
      minimum : Duration := Duration'Last;
      maximum : Duration := 0.0;
    end record;
    timings : array (Phase) of Timing;
    started : Ada.Real_Time.Time;
    procedure sample (kind : Phase; start : Ada.Real_Time.Time) is
      elapsed : constant Duration := Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - start);
    begin
      timings(kind).count := timings(kind).count + 1;
      timings(kind).total := timings(kind).total + elapsed;
      timings(kind).minimum := Duration'min(timings(kind).minimum, elapsed);
      timings(kind).maximum := Duration'max(timings(kind).maximum, elapsed);
    end sample;


    procedure check_scroll_cache (expected_current : Boolean; bytes : out Natural) is
      measurement_current, arrangement_current : Boolean;
    begin
      Guiyom.Widget.Menu_View.Tester.query_scroll_cache_for_test
        (Guiyom.Widget.Menu_View.Menu_View_Access(nodes(View_Node)).all,
         measurement_current, arrangement_current, bytes);
      Clair.Test.Assertions.assert_true(reporter,
        measurement_current = expected_current and then
        arrangement_current = expected_current,
        "Scroll cache witness qualification matches the current real content inputs.");
    end check_scroll_cache;

    procedure drain is
      command : Guiyom.Display_Commands.Command_Access := null;
      found : Boolean;
    begin
      for pass in 1 .. 4 loop
        Guiyom.Session.Tester.publish_control_commands_for_test(session);
        loop
          Guiyom.Session.Tester.take_control_command_for_test(session, command, found);
          exit when not found;
          if command.kind = Guiyom.Display_Commands.Create_Window then
            creates := creates + 1;
          elsif command.kind = Guiyom.Display_Commands.Show_Window then
            shows := shows + 1;
          end if;
          Guiyom.Display.Command_Execution.execute(command, display.all);
          Guiyom.Display_Commands.release(command);
        end loop;
        exit when not Guiyom.Session.Tester.control_publication_is_pending_for_test(session);
      end loop;
      if Guiyom.Session.Tester.control_publication_is_pending_for_test(session) then
        raise Program_Error with "Scroll menu control publication did not drain";
      end if;
    exception when others => Guiyom.Display_Commands.release(command); raise;
    end drain;

    procedure layout is
    begin
      for pass in 1 .. 8 loop
        Window_Tester.dispatch_visual_for_test(window);
        exit when not Window_Tester.is_layout_pending(window);
      end loop;
      if Window_Tester.is_layout_pending(window) then
        Ada.Text_IO.Put_Line("MENU_SCROLL_LAYOUT_UNSETTLED offset=" &
          Guiyom.Coord'Image(v.get_offset) & " first_height=" &
          Guiyom.Coord'Image(nodes(First_Row).get_geometry.height) &
          " last_height=" & Guiyom.Coord'Image(nodes(Last_Row).get_geometry.height) &
          " viewport_height=" & Guiyom.Coord'Image(nodes(Viewport_Node).get_geometry.height));
      end if;
      Clair.Test.Assertions.assert_true(reporter,
        not Window_Tester.is_layout_pending(window),
        "Scroll menu layout settles through existing bounded visual opportunities.");
    end layout;

    function screen_rect (target : Guiyom.Widget.Widget_Access) return Guiyom.Rect is
      result : Guiyom.Rect := target.get_geometry;
      cursor : Guiyom.Widget.Widget_Access := target.get_parent;
      parent_rect : Guiyom.Rect;
    begin
      while cursor /= null and then cursor /= nodes(Root_Node) loop
        parent_rect := cursor.get_geometry;
        result.x := result.x + parent_rect.x;
        result.y := result.y + parent_rect.y;
        cursor := cursor.get_parent;
      end loop;
      return result;
    end screen_rect;

    procedure check_visible_row (index : Held_Index) is
    begin
      reveal_checks := reveal_checks + 1;
      Ada.Text_IO.Put_Line("MENU_SCROLL_REVEAL_CHECK sequence=" &
        Natural'Image(reveal_checks) & " index=" & Held_Index'Image(index));
      row_rect := screen_rect(nodes(index));
      viewport_rect := screen_rect(nodes(Viewport_Node));
      if not (nodes(index).is_focused and then
        row_rect.y >= viewport_rect.y and then
        row_rect.y + row_rect.height <= viewport_rect.y + viewport_rect.height)
      then
        Ada.Text_IO.Put_Line("MENU_SCROLL_REVEAL_FAIL index=" & Held_Index'Image(index) &
          " focused=" & Boolean'Image(nodes(index).is_focused) &
          " row_x=" & Guiyom.Coord'Image(row_rect.x) & " row_y=" & Guiyom.Coord'Image(row_rect.y) &
          " row_w=" & Guiyom.Coord'Image(row_rect.width) & " row_h=" & Guiyom.Coord'Image(row_rect.height) &
          " view_x=" & Guiyom.Coord'Image(viewport_rect.x) & " view_y=" & Guiyom.Coord'Image(viewport_rect.y) &
          " view_w=" & Guiyom.Coord'Image(viewport_rect.width) & " view_h=" & Guiyom.Coord'Image(viewport_rect.height) &
          " h_offset=" & Guiyom.Coord'Image(h.get_offset) & " v_offset=" & Guiyom.Coord'Image(v.get_offset) &
          " layout_pending=" & Boolean'Image(Window_Tester.is_layout_pending(window)));
      end if;
      Clair.Test.Assertions.assert_true(reporter,
        nodes(index).is_focused and then
        row_rect.y >= viewport_rect.y and then
        row_rect.y + row_rect.height <= viewport_rect.y + viewport_rect.height,
        "Semantic navigation reveals the complete focused row in the finite viewport.");
    end check_visible_row;

    procedure wheel (x, y, dx, dy : Guiyom.Coord) is
      ev : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Wheel,
         wheel => (x => x, y => y, delta_x => dx, delta_y => dy,
                   unit => Guiyom.Events.Logical_Distance), others => <>);
    begin
      Window_Tester.dispatch_event_for_test(window, ev.kind, ev'Access);
    end wheel;

    procedure button (pressed : Boolean; x, y : Guiyom.Coord) is
      ev : aliased constant Guiyom.Events.Event :=
        (if pressed then
          (kind => Guiyom.Events.Mouse_Button_Press,
           button => (x => x, y => y, which => Guiyom.Events.Left, others => <>),
           others => <>)
         else
          (kind => Guiyom.Events.Mouse_Button_Release,
           button => (x => x, y => y, which => Guiyom.Events.Left, others => <>),
           others => <>));
    begin
      Window_Tester.dispatch_event_for_test(window, ev.kind, ev'Access);
    end button;

    procedure key (pressed : Boolean) is
      payload : constant Guiyom.Events.Key_Event :=
        (logical_key => (standard => Guiyom.Events.Standard_Space,
          coverage => Guiyom.Events.Complete, others => <>), others => <>);
      ev : aliased constant Guiyom.Events.Event :=
        (if pressed then
          (kind => Guiyom.Events.Key_Press, key => payload, others => <>)
         else
          (kind => Guiyom.Events.Key_Release, key => payload, others => <>));
    begin
      Window_Tester.dispatch_event_for_test(window, ev.kind, ev'Access);
    end key;

    procedure motion (x, y : Guiyom.Coord) is
      ev : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Motion,
         motion => (x => x, y => y), others => <>);
    begin
      Window_Tester.dispatch_event_for_test(window, ev.kind, ev'Access);
    end motion;

    procedure force_repeat_tick is
    begin
      Guiyom.Widget.Scroll_Bar.Tester.set_repeat_deadline_offset_for_test
        (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(nodes(Vertical_Bar)).all, -0.001);
      Guiyom.Session.Tester.dispatch_window_temporal_for_test
        (session, Window_Tester.identity_for_test(window));
    end force_repeat_tick;

    procedure check_no_repeat (reason : String) is
    begin
      Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
        (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(nodes(Vertical_Bar)).all,
         repeat_active, repeat_pointer);
      Clair.Test.Assertions.assert_true(reporter,
        not repeat_active and then not repeat_pointer, reason);
    end check_no_repeat;

    procedure capture_structure is
    begin
    nodes(Root_Node) := Window_Tester.retain_widget_for_test(window);
      nodes(View_Node) := WT.retain_child_for_test(nodes(Root_Node).all, 1);
      nodes(Area_Node) := WT.retain_child_for_test(nodes(View_Node).all, 1);
      nodes(Viewport_Node) := WT.retain_child_for_test(nodes(Area_Node).all, 1);
      nodes(Column_Node) := WT.retain_child_for_test(nodes(Viewport_Node).all, 1);
      nodes(Column_Node).add_listener(Guiyom.Events.Input_Reset, on_content_reset'Access, state'Address);
      nodes(First_Row) := WT.retain_child_for_test(nodes(Column_Node).all, 1);
      nodes(Last_Row) := WT.retain_child_for_test(nodes(Column_Node).all, 4096);
      state.focus_a := nodes(First_Row); state.focus_b := nodes(Last_Row);
      nodes(Horizontal_Bar) := WT.retain_child_for_test(nodes(Area_Node).all, 2);
      nodes(Vertical_Bar) := WT.retain_child_for_test(nodes(Area_Node).all, 3);
      h := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(nodes(Viewport_Node)).
        get_horizontal_scroll_context;
      v := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(nodes(Viewport_Node)).
        get_vertical_scroll_context;
    end capture_structure;

    procedure realize (factor : Positive) is
    begin
      declare
        lease : Guiyom.Display.Resource_Lease;
        sequence : Guiyom.Window_Surface_Observation_Sequence;
        observation : Guiyom.Window_Surface_Observation;
      begin
        display.acquire_resource_lease(window.get_handle, lease);
        Guiyom.Display.set_native_handle(lease, System'To_Address(16#1000#));
        Guiyom.Display.set_native_size(lease,
          Integer(snapshot.initial_client_size.width), Integer(snapshot.initial_client_size.height));
        Guiyom.Display.release(lease);
        window.set_visible(True); drain;
        Window_Tester.set_realized_for_test(window, True);
        display.issue_surface_observation(window.get_handle, Guiyom.UNIT_SCALE, sequence);
        observation :=
          (sequence => sequence, logical_extent_available => True,
           logical_width => Interfaces.Integer_64(snapshot.initial_client_size.width),
           logical_height => Interfaces.Integer_64(snapshot.initial_client_size.height),
           physical_extent_available => True,
           physical_width => Interfaces.Integer_64(snapshot.initial_client_size.width),
           physical_height => Interfaces.Integer_64(snapshot.initial_client_size.height),
           text_scale_factor_numerator => Interfaces.Integer_32(factor),
           text_scale_factor_denominator => 1, presentation_available => True, others => <>);
        display.qualify_surface_observation(window.get_handle, observation);
        declare
          ev : aliased constant Guiyom.Events.Event :=
            (kind => Guiyom.Events.Window_Resize, source => Guiyom.Events.Native_Input,
             window_id => window.get_handle, resize => (observation => observation), others => <>);
        begin
          Window_Tester.dispatch_event_for_test(window, ev.kind, ev'Access);
        end;
      end;
    end realize;

    procedure set_row_height
      (index : Held_Index; height : Guiyom.Extent)
    is
      policy : Guiyom.Size_Policy := Guiyom.fixed_size(1, height);
    begin
      policy.horizontal := Guiyom.DEFAULT_SIZE_POLICY.horizontal;
      nodes(index).set_size_policy(policy);
    end set_row_height;

    procedure close_window is
    begin
      state.focus_a := null; state.focus_b := null;
      for i in reverse Held_Index loop
        if nodes(i) /= null then
          declare held : constant Guiyom.Widget.Widget_Access := nodes(i); begin
            nodes(i) := null;
            Guiyom.Widget.release_live(held);
          end;
        end if;
      end loop;
      if not window.is_null then Windows.destroy(window); end if;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
      Guiyom.Session.Tester.process_widget_gc_for_test(session);
      drain;
    end close_window;

    procedure reject_scroll_budget (budget : Guiyom.Size) is
      rejected : Boolean := False;
    begin
      creates := 0; shows := 0;
      begin
        window := create_measured_window(session'Unchecked_Access, model, budget,
          overflow => Scroll_Overflow);
      exception when Constraint_Error => rejected := True; end;
      drain;
      Clair.Test.Assertions.assert_true(reporter,
        rejected and then window.is_null and then creates = 0 and then shows = 0,
        "One-below complete row/bar viewport minimum rejects before native publication.");
      for pass in 1 .. 16 loop
        Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
        Guiyom.Session.Tester.process_widget_gc_for_test(session);
        exit when Guiyom.Session.Tester.z_order_window_count(session) = 0;
      end loop;
      Clair.Test.Assertions.assert_true(reporter,
        Guiyom.Session.Tester.z_order_window_count(session) = 0,
        "Rejected Scroll construction releases its ordinary Registry/Z ownership.");
    end reject_scroll_budget;

    procedure cleanup is
    begin
      state.reset_behavior := Reset_Idle;
      if initialized then
        close_window;
        if paused then
          paused := False;
          Guiyom.Display.Reference_Provider.resume_control_processing(display.all);
        end if;
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
      end if;
      Guiyom.Menus.destroy(model); Guiyom.Actions.release(action);
    end cleanup;
  begin
    state.window := window'Unchecked_Access;
    for i in 1 .. 4096 loop
      action := Guiyom.Actions.create
        ("scroll-row", execute'Access, state'Address);
      Guiyom.Menus.append_item(model.all,
        (if i = 1 then [1 .. 4096 => 'W'] else "Row" & Positive'Image(i)),
        action);
      action := null;
    end loop;
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
    display := Guiyom.Session.Widget_Bridge.get_display(session);
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported(display.all, True);
    Guiyom.Display.Reference_Provider.set_resizable_control_supported(display.all, True);
    Guiyom.Display.Reference_Provider.pause_control_processing(display.all); paused := True;
    drain;

    for factor in 1 .. 2 loop
      state.count := 0; creates := 0; shows := 0;
      Guiyom.Display.Reference_Provider.set_initial_typography_for_test
        (display.all, (status => Guiyom.Display.Initial_Typography_Ready,
          text_scale_factor => (numerator => Interfaces.Integer_64(factor), denominator => 1)));
      timings := [others => <>];
      started := Ada.Real_Time.Clock;
      window := create_measured_window(session'Unchecked_Access, model, (320, 180),
        overflow => Scroll_Overflow);
      sample(Construction, started);
      drain;
      Window_Tester.capture_recovery_snapshot_for_test(window, snapshot);
      Clair.Test.Assertions.assert_true(reporter,
        creates = 1 and then shows = 0 and then not window.is_visible and then
        not window.is_resizable and then snapshot.initial_client_size.width <= 320 and then
        snapshot.initial_client_size.height <= 180,
        "Explicit Scroll creates one hidden finite fixed client for 4096 rows and a long label.");
      capture_structure;
      started := Ada.Real_Time.Clock;
      realize(factor);
      layout;
      sample(Initial_Visual, started);
      drain;
      declare
        h_intrinsic : constant Guiyom.Measure_Result :=
          nodes(Horizontal_Bar).on_measure
            ((horizontal => (0, Guiyom.unbounded_limit),
              vertical => (0, Guiyom.unbounded_limit)));
        v_intrinsic : constant Guiyom.Measure_Result :=
          nodes(Vertical_Bar).on_measure
            ((horizontal => (0, Guiyom.unbounded_limit),
              vertical => (0, Guiyom.unbounded_limit)));
        definition : constant Guiyom.Theme.Definition := nodes(First_Row).get_theme;
        -- This fixture uses unit display scale and varies text scale only;
        -- Theme padding and arranged viewport geometry share logical units.
        row_floor_width : constant Guiyom.Extent :=
          1 + 2 * definition.metrics.control_padding_horizontal;
        tallest : constant Guiyom.Extent := Guiyom.Extent'max
          (nodes(First_Row).get_geometry.height, nodes(Last_Row).get_geometry.height);
        viewport_size : constant Guiyom.Rect := nodes(Viewport_Node).get_geometry;
      begin
        minimum_client :=
          (width => Guiyom.Extent'max(row_floor_width, h_intrinsic.minimum.width) +
             snapshot.initial_client_size.width - viewport_size.width,
           height => Guiyom.Extent'max(tallest, v_intrinsic.minimum.height) +
             snapshot.initial_client_size.height - viewport_size.height);
      end;
      Clair.Test.Assertions.assert_true(reporter,
        window.is_visible and then h.get_max_offset > 0 and then v.get_max_offset > 0,
        "Both overflow axes retain a reachable range at unit and 200-percent typography.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Last_Item),
        "End selects the last eligible row of a large retained snapshot.");
      layout; check_visible_row(Last_Row);
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Home selects the first eligible row.");
      layout; check_visible_row(First_Row);
      viewport_rect := screen_rect(nodes(Viewport_Node));
      wheel(viewport_rect.x + 4, viewport_rect.y + 4, 0, 40);
      after := v.get_offset;
      Clair.Test.Assertions.assert_true(reporter, after > 0,
        "Window-routed wheel moves the menu viewport.");
      layout; layout;
      Clair.Test.Assertions.assert_true(reporter, v.get_offset = after,
        "Passive relayout does not snap scrolling back to the old focused row.");
      Clair.Test.Assertions.assert_true(reporter,
        nodes(First_Row).is_focused and then navigate(window, First_Item),
        "Home is admitted when the first row is already focused but manually scrolled away.");
      layout; check_visible_row(First_Row);
      Clair.Test.Assertions.assert_true(reporter, v.get_offset = 0,
        "Explicit unchanged-focus Home reveals the first row instead of reusing a stale witness.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Last_Item),
        "End setup selects the final row.");
      layout; check_visible_row(Last_Row);
      before := v.get_offset;
      bar_rect := screen_rect(nodes(Vertical_Bar));
      wheel(bar_rect.x + bar_rect.width / 2, bar_rect.y + bar_rect.height / 2, 0, -40);
      after := v.get_offset;
      layout; layout;
      Clair.Test.Assertions.assert_true(reporter,
        after < before and then v.get_offset = after and then nodes(Last_Row).is_focused,
        "Manual upward wheel keeps the existing last-row focus without passive snapback.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Last_Item),
        "End is admitted even when the last row remains focused.");
      layout; check_visible_row(Last_Row);
      Clair.Test.Assertions.assert_true(reporter, v.get_offset > after,
        "Explicit unchanged-focus End re-reveals the final row.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Home restores the first row before horizontal navigation.");
      layout; check_visible_row(First_Row);
      wheel(viewport_rect.x + 4, viewport_rect.y + 4, Guiyom.Coord'Last, 0);
      layout;
      Clair.Test.Assertions.assert_true(reporter, h.get_offset = h.get_max_offset,
        "The far end of a long label is reachable by the existing horizontal Scroll owner.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Explicit navigation re-admits the focused row after manual scroll.");
      layout; check_visible_row(First_Row);
      Clair.Test.Assertions.assert_true(reporter, h.get_offset = 0,
        "Explicit navigation leading-aligns an oversized selected row after horizontal scrolling.");

      declare
        type Counts is array (Held_Index) of Natural;
        references, children : Counts;
        stable : Boolean := True;
        admitted : Boolean;
        witness_before, witness_after : Natural;
        measure_current, arrange_current : Boolean;
        peak_bytes : Guiyom.Raster_Allocation_Byte_Count := 0;
        outstanding, reserved, frames, waiting : Natural := 0;
        peak_outstanding, peak_reserved, peak_frames, peak_waiting : Natural := 0;
        procedure sample_resources (label : String) is
          budget : constant Guiyom.Raster_Allocation.Budget_Snapshot :=
            Guiyom.Display.Resource_Pool.Tester.raster_budget_snapshot_for_test(display.all);
        begin
          peak_bytes := Guiyom.Raster_Allocation_Byte_Count'max
            (peak_bytes, budget.reserved_bytes);
          Guiyom.Session.Tester.blocking_credit_counts_for_test
            (session, outstanding, reserved, frames, waiting);
          peak_outstanding := Natural'max(peak_outstanding, outstanding);
          peak_reserved := Natural'max(peak_reserved, reserved);
          peak_frames := Natural'max(peak_frames, frames);
          peak_waiting := Natural'max(peak_waiting, waiting);
          Clair.Test.Assertions.assert_true(reporter,
            (not budget.active) or else budget.reserved_bytes <= budget.capacity_bytes,
            "Observed active raster reservation remains within its actual owner capacity.");
          Ada.Text_IO.Put_Line("MENU_SCROLL_OWNER_RESOURCE sample=" & label &
            " factor=" & Integer'Image(factor) & " budget_active=" & Boolean'Image(budget.active) &
            " capacity=" & Guiyom.Raster_Allocation_Byte_Count'Image(budget.capacity_bytes) &
            " current=" & Guiyom.Raster_Allocation_Byte_Count'Image(budget.reserved_bytes) &
            " sampled_peak=" & Guiyom.Raster_Allocation_Byte_Count'Image(peak_bytes) &
            " rejections=" & Interfaces.Unsigned_64'Image(budget.rejection_count) &
            " waiters=" & Natural'Image(budget.waiter_count) &
            " granted=" & Natural'Image(budget.granted_waiter_count) &
            " outstanding=" & Natural'Image(outstanding) &
            " reserved=" & Natural'Image(reserved) &
            " frames=" & Natural'Image(frames) & " waiting=" & Natural'Image(waiting));
        end sample_resources;
      begin
        sample_resources("before");
        Guiyom.Widget.Menu_View.Tester.query_scroll_cache_for_test
          (Guiyom.Widget.Menu_View.Menu_View_Access(nodes(View_Node)).all,
           measure_current, arrange_current, witness_before);
        -- Home above has settled focus/reveal ownership. Compare the same
        -- state after each cycle; these are exact graph/hold bounds, not heap
        -- allocation statistics or a native/GPU throughput benchmark.
        for index in Held_Index loop
          references(index) := WT.active_reference_count_for_test(nodes(index).all);
          children(index) := WT.child_count_for_test(nodes(index).all);
        end loop;
        for iteration in 1 .. 8 loop
          started := Ada.Real_Time.Clock;
          admitted := navigate(window, Last_Item);
          sample(Navigation_Admission, started);
          Clair.Test.Assertions.assert_true(reporter, admitted,
            "Performance sample admits navigation on the real retained menu.");
          started := Ada.Real_Time.Clock;
          layout;
          sample(Navigation_Layout, started);
          bar_rect := screen_rect(nodes(Vertical_Bar));
          started := Ada.Real_Time.Clock;
          wheel(bar_rect.x + bar_rect.width / 2, bar_rect.y + bar_rect.height / 2, 0, -40);
          sample(Wheel_Admission, started);
          started := Ada.Real_Time.Clock;
          layout;
          sample(Wheel_Layout, started);
          nodes(View_Node).repaint;
          started := Ada.Real_Time.Clock;
          Window_Tester.dispatch_visual_for_test(window);
          sample(Repaint_Opportunity, started);
          Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
            "Performance sample restores the identical focused-row state.");
          layout; drain;
          sample_resources("cycle" & Integer'Image(iteration));
          Guiyom.Widget.Menu_View.Tester.query_scroll_cache_for_test
            (Guiyom.Widget.Menu_View.Menu_View_Access(nodes(View_Node)).all,
             measure_current, arrange_current, witness_after);
          Ada.Text_IO.Put_Line("MENU_SCROLL_CACHE sample=" & Integer'Image(iteration) &
            " measurement_current=" & Boolean'Image(measure_current) &
            " arrangement_current=" & Boolean'Image(arrange_current) &
            " witness_bytes=" & Natural'Image(witness_after));
          stable := stable and then witness_after = witness_before;
          for index in Held_Index loop
            stable := stable and then
              WT.active_reference_count_for_test(nodes(index).all) = references(index) and then
              WT.child_count_for_test(nodes(index).all) = children(index);
          end loop;
        end loop;
        sample_resources("after");
        Ada.Text_IO.Put_Line("MENU_SCROLL_CREDIT_SAMPLED_PEAK factor=" & Integer'Image(factor) &
          " outstanding=" & Natural'Image(peak_outstanding) &
          " reserved=" & Natural'Image(peak_reserved) &
          " frames=" & Natural'Image(peak_frames) & " waiting=" & Natural'Image(peak_waiting));
        Clair.Test.Assertions.assert_true(reporter,
          stable and then children(Column_Node) = 4096,
          "Repeated real-menu navigation/scroll keeps exact retained graph and sampled reference bounds.");
        Ada.Text_IO.Put_Line("MENU_SCROLL_RESOURCE rows=" &
          Natural'Image(children(Column_Node)) & " sampled_nodes=" &
          Natural'Image(Held_Index'Pos(Held_Index'Last) + 1) &
          " stable=" & Boolean'Image(stable));
        for index in Held_Index loop
          Ada.Text_IO.Put_Line("MENU_SCROLL_RESOURCE_NODE " & Held_Index'Image(index) &
            " children=" & Natural'Image(children(index)) &
            " references=" & Natural'Image(references(index)));
        end loop;
        -- Separate continuation samples expose previously unseen middle rows.
        -- Keep the preceding eight Home/End phase samples unchanged.
        bar_rect := screen_rect(nodes(Vertical_Bar));
        sample_resources("sequential-before");
        for iteration in 1 .. 8 loop
          Guiyom.Widget.Menu_View.Tester.query_scroll_cache_for_test
            (Guiyom.Widget.Menu_View.Menu_View_Access(nodes(View_Node)).all,
             measure_current, arrange_current, witness_after);
          Ada.Text_IO.Put_Line("MENU_SCROLL_SEQUENTIAL_BEFORE sample=" &
            Integer'Image(iteration) & " measurement_current=" &
            Boolean'Image(measure_current) & " arrangement_current=" &
            Boolean'Image(arrange_current) & " offset=" & Guiyom.Coord'Image(v.get_offset));
          before := v.get_offset;
          started := Ada.Real_Time.Clock;
          wheel(bar_rect.x + bar_rect.width / 2, bar_rect.y + bar_rect.height / 2,
            0, nodes(Viewport_Node).get_geometry.height);
          sample(Sequential_Wheel_Admission, started);
          started := Ada.Real_Time.Clock;
          layout;
          sample(Sequential_Wheel_Layout, started);
          Clair.Test.Assertions.assert_true(reporter, v.get_offset > before,
            "Continuous wheel sample exposes new middle rows rather than replaying endpoints.");
          Guiyom.Widget.Menu_View.Tester.query_scroll_cache_for_test
            (Guiyom.Widget.Menu_View.Menu_View_Access(nodes(View_Node)).all,
             measure_current, arrange_current, witness_after);
          Ada.Text_IO.Put_Line("MENU_SCROLL_SEQUENTIAL_AFTER sample=" &
            Integer'Image(iteration) & " measurement_current=" &
            Boolean'Image(measure_current) & " arrangement_current=" &
            Boolean'Image(arrange_current) & " offset=" & Guiyom.Coord'Image(v.get_offset));
        end loop;
        Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
          "Continuous wheel sampling restores the original focused row.");
        layout; drain;
        sample_resources("sequential-after");
        for index in Held_Index loop
          stable := stable and then
            WT.active_reference_count_for_test(nodes(index).all) = references(index) and then
            WT.child_count_for_test(nodes(index).all) = children(index);
        end loop;
        Clair.Test.Assertions.assert_true(reporter, stable,
          "Continuous wheel sampling retains the same sampled graph and reference bounds.");
        declare
          original : constant Guiyom.Theme.Definition := nodes(First_Row).get_theme;
          varied : Guiyom.Theme.Definition := original;
          hovered : Guiyom.Widget.Widget_Access := null;
          procedure release_hovered is
            held : constant Guiyom.Widget.Widget_Access := hovered;
          begin
            hovered := null;
            if held /= null then Guiyom.Widget.release_live(held); end if;
          end release_hovered;
        begin
          varied.palette.item_fg(Guiyom.Theme.Normal) := (0, 0, 0, 255);
          varied.palette.item_fg(Guiyom.Theme.Hovered) := (255, 0, 255, 255);
          window.set_theme(varied); layout;
          for iteration in 1 .. 8 loop
            viewport_rect := screen_rect(nodes(Viewport_Node));
            hovered := WT.retain_child_for_test(nodes(Column_Node).all,
              Positive((v.get_offset + viewport_rect.height / 2) /
                nodes(First_Row).get_geometry.height + 1));
            row_rect := screen_rect(hovered);
            started := Ada.Real_Time.Clock;
            motion(viewport_rect.x + 4, row_rect.y + row_rect.height / 2);
            sample(Hover_Admission, started);
            Clair.Test.Assertions.assert_true(reporter,
              Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(hovered).is_hovered,
              "State-color performance sample enters an actual newly exposed menu row.");
            started := Ada.Real_Time.Clock;
            Window_Tester.dispatch_visual_for_test(window);
            sample(Hover_Paint, started);
            Guiyom.Widget.Menu_View.Tester.query_scroll_cache_for_test
              (Guiyom.Widget.Menu_View.Menu_View_Access(nodes(View_Node)).all,
               measure_current, arrange_current, witness_after);
            Ada.Text_IO.Put_Line("MENU_SCROLL_HOVER_AFTER_PAINT sample=" &
              Integer'Image(iteration) & " measurement_current=" &
              Boolean'Image(measure_current) & " arrangement_current=" &
              Boolean'Image(arrange_current));
            release_hovered;
            before := v.get_offset;
            started := Ada.Real_Time.Clock;
            wheel(bar_rect.x + bar_rect.width / 2, bar_rect.y + bar_rect.height / 2,
              0, viewport_rect.height);
            layout;
            sample(Hover_Wheel_Layout, started);
            Clair.Test.Assertions.assert_true(reporter, v.get_offset > before,
              "State-color performance sample scrolls on to new rows.");
          end loop;
          window.set_theme(original); layout;
          Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
            "State-color performance samples restore the original focused row.");
          layout; drain;
          sample_resources("hover-after");
        exception
          when primary : others =>
            begin release_hovered;
            exception when secondary : others =>
              Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
                Ada.Exceptions.Exception_Information(primary));
              Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
                Ada.Exceptions.Exception_Information(secondary));
              GNAT.OS_Lib.OS_Exit(1);
            end;
            raise;
        end;
        for kind in Phase loop
          Ada.Text_IO.Put_Line("MENU_SCROLL_PERF factor=" & Integer'Image(factor) &
            " phase=" & Phase'Image(kind) & " samples=" & Natural'Image(timings(kind).count) &
            " min_seconds=" & Duration'Image(timings(kind).minimum) &
            " mean_seconds=" & Duration'Image
              (timings(kind).total / timings(kind).count) &
            " max_seconds=" & Duration'Image(timings(kind).maximum));
        end loop;
        -- Restore the coordinates consumed by the following held-key oracle.
        row_rect := screen_rect(nodes(First_Row));
        viewport_rect := screen_rect(nodes(Viewport_Node));
      end;

      declare
        width : constant Guiyom.Coord := h.get_snapshot.viewport_extent;
        height : constant Guiyom.Coord := v.get_snapshot.viewport_extent;
      begin
        Clair.Test.Assertions.assert_true(reporter,
          nodes(First_Row).is_focused and then h.get_offset = 0 and then v.get_offset = 0,
          "Page commands start with the existing first-row Focus and origin offsets.");
        Clair.Test.Assertions.assert_true(reporter,
          not navigate(window, Scroll_Page_Up) and then not navigate(window, Scroll_Page_Left),
          "Page commands report False at the top/left clamp.");
        Clair.Test.Assertions.assert_true(reporter, navigate(window, Scroll_Page_Down) and then
          v.get_offset = height and then h.get_offset = 0 and then nodes(First_Row).is_focused,
          "Page Down moves one actual viewport without moving menu selection.");
        after := v.get_offset; layout; layout;
        Clair.Test.Assertions.assert_true(reporter,
          v.get_offset = after and then nodes(First_Row).is_focused and then state.count = 0,
          "Ordinary visual work does not reveal-snap a page-scrolled focused row.");
        Clair.Test.Assertions.assert_true(reporter, navigate(window, Scroll_Page_Up) and then
          v.get_offset = 0, "Page Up reverses one viewport page.");
        layout;
        Clair.Test.Assertions.assert_true(reporter, navigate(window, Scroll_Page_Right) and then
          h.get_offset = width and then v.get_offset = 0 and then nodes(First_Row).is_focused,
          "Page Right exposes long-label content without changing selection.");
        layout;
        Clair.Test.Assertions.assert_true(reporter, navigate(window, Scroll_Page_Left) and then
          h.get_offset = 0, "Page Left reverses one horizontal viewport page.");
        layout;
        viewport_rect := screen_rect(nodes(Viewport_Node));
        wheel(viewport_rect.x + 4, viewport_rect.y + 4, Guiyom.Coord'Last, Guiyom.Coord'Last);
        layout;
        Clair.Test.Assertions.assert_true(reporter,
          h.get_offset = h.get_max_offset and then v.get_offset = v.get_max_offset and then
          not navigate(window, Scroll_Page_Down) and then not navigate(window, Scroll_Page_Right),
          "Page commands report False at both far range clamps.");
        wheel(viewport_rect.x + 4, viewport_rect.y + 4, -3, -3);
        layout;
        Clair.Test.Assertions.assert_true(reporter,
          navigate(window, Scroll_Page_Down) and then v.get_offset = v.get_max_offset,
          "Near-bottom page clamps to the remaining three units.");
        layout;
        Clair.Test.Assertions.assert_true(reporter,
          navigate(window, Scroll_Page_Right) and then h.get_offset = h.get_max_offset and then
          nodes(First_Row).is_focused and then state.count = 0,
          "Near-right page clamps without selection or Action effects.");
        layout;
        Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
          "Explicit Home remains available after independent page movement.");
        Ada.Text_IO.Put_Line("MENU_SCROLL_STAGE home_after_page");
        layout; check_visible_row(First_Row);
        Clair.Test.Assertions.assert_true(reporter, h.get_offset = 0 and then v.get_offset = 0,
          "Explicit Home re-reveals the unchanged focused item after page movement.");
        row_rect := screen_rect(nodes(First_Row));
        viewport_rect := screen_rect(nodes(Viewport_Node));
      end;

      -- Session scheduling permits an ordinary input turn before a pending
      -- visual turn. Use the real Window dispatch entry to fix that ordering,
      -- rather than pumping away the reveal before the viewport command.
      viewport_rect := screen_rect(nodes(Viewport_Node));
      wheel(viewport_rect.x + 4, viewport_rect.y + 4, 0, 40); layout;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Pending-reveal wheel fixture admits First without a visual pump.");
      wheel(viewport_rect.x + 4, viewport_rect.y + 4, 0, 40);
      after := v.get_offset;
      Clair.Test.Assertions.assert_true(reporter, after = 80 and then nodes(First_Row).is_focused,
        "A later actual wheel movement commits before the pending First reveal.");
      layout; layout;
      Clair.Test.Assertions.assert_true(reporter, v.get_offset = after and then state.count = 0,
        "Later accepted wheel movement supersedes an older pending focus reveal.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Explicit First after wheel still requests a fresh reveal.");
      layout;
      wheel(viewport_rect.x + 4, viewport_rect.y + 4, 0, 40); layout;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Pending-reveal Bar wheel fixture admits First without pumping.");
      bar_rect := screen_rect(nodes(Vertical_Bar));
      wheel(bar_rect.x + bar_rect.width / 2, bar_rect.y + bar_rect.height / 2, 0, 40);
      after := v.get_offset;
      Clair.Test.Assertions.assert_true(reporter, after = 80 and then nodes(First_Row).is_focused,
        "Actual Bar wheel commits later viewport intent while First is pending.");
      layout; layout;
      Clair.Test.Assertions.assert_true(reporter, v.get_offset = after,
        "Bar wheel commit supersedes the older pending reveal.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Bar press ordering fixture restores first-row reveal.");
      layout;
      wheel(viewport_rect.x + 4, viewport_rect.y + 4, 0, 40); layout;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Pending-reveal Bar press fixture admits First without pumping.");
      bar_rect := screen_rect(nodes(Vertical_Bar));
      button(True, bar_rect.x + bar_rect.width / 2, bar_rect.y + bar_rect.height - 3);
      after := v.get_offset;
      Clair.Test.Assertions.assert_true(reporter, after = 80 and then nodes(First_Row).is_focused,
        "Actual Bar arrow press commits its line step after the pending First intent.");
      button(False, bar_rect.x + bar_rect.width / 2, bar_rect.y + bar_rect.height - 3);
      layout; layout;
      Clair.Test.Assertions.assert_true(reporter, v.get_offset = after,
        "Bar press movement survives terminal release and older reveal settlement.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Page ordering fixture restores first-row reveal.");
      layout;
      wheel(viewport_rect.x + 4, viewport_rect.y + 4, 0, 40); layout;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Pending-reveal page fixture admits First without a visual pump.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Scroll_Page_Down),
        "Page movement is admitted after First before either visual opportunity.");
      after := v.get_offset;
      Clair.Test.Assertions.assert_true(reporter,
        after = 40 + v.get_snapshot.viewport_extent and then nodes(First_Row).is_focused,
        "The later Page commits from current arranged offsets, not the pending reveal target.");
      layout; layout;
      Clair.Test.Assertions.assert_true(reporter, v.get_offset = after,
        "Later accepted Page movement supersedes an older pending First reveal.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Next_Item),
        "A subsequent focus navigation still supersedes viewport intent.");
      layout;
      declare
        selected : Guiyom.Widget.Widget_Access := WT.retain_child_for_test(nodes(Column_Node).all, 2);
      begin
        row_rect := screen_rect(selected);
        Clair.Test.Assertions.assert_true(reporter, selected.is_focused and then
          row_rect.y >= viewport_rect.y and then
          row_rect.y + row_rect.height <= viewport_rect.y + viewport_rect.height,
          "New focus after Page is revealed normally.");
        declare held : constant Guiyom.Widget.Widget_Access := selected; begin
          selected := null; Guiyom.Widget.release_live(held);
        end;
      exception when others =>
        if selected /= null then Guiyom.Widget.release_live(selected); end if;
        raise;
      end;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "No-op ordering fixture restores first-row focus.");
      layout;
      wheel(viewport_rect.x + 4, viewport_rect.y + 4, 0, Guiyom.Coord'Last); layout;
      Clair.Test.Assertions.assert_true(reporter,
        navigate(window, First_Item) and then not navigate(window, Scroll_Page_Down),
        "Clamped Page reports False while an older First reveal is pending.");
      layout;
      Clair.Test.Assertions.assert_true(reporter, v.get_offset = 0,
        "A clamped no-op Page does not consume the older pending reveal.");
      wheel(viewport_rect.x + 4, viewport_rect.y + 4, 0, 40); layout;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Zero-wheel fixture requests a fresh reveal without pumping.");
      wheel(viewport_rect.x + 4, viewport_rect.y + 4, 0, 0);
      layout;
      Clair.Test.Assertions.assert_true(reporter, v.get_offset = 0,
        "Zero wheel movement does not consume a pending focus reveal.");

      declare
        type Observer_Mode is (Idle, New_Focus, Reopen, Focus_ABA);
        mode : Observer_Mode := Idle;
        observer : Guiyom.Widget.Widget_Access := null;
        attached : Boolean := False;
        calls : Natural := 0;
        off_lock : Boolean := False;
        procedure observe_page is
          selected : constant Observer_Mode := mode;
        begin
          mode := Idle;
          if selected = Idle then return; end if;
          calls := calls + 1;
          off_lock := not WT.boundary_owned_by_current_task_for_test(nodes(Root_Node).all);
          case selected is
            when Idle => null;
            when New_Focus => window.request_widget_focus(nodes(Last_Row));
            when Reopen =>
              window.set_visible(False); window.set_visible(True);
              -- A same-target focus request is not a reveal intent.
              window.request_widget_focus(nodes(Last_Row));
            when Focus_ABA =>
              window.request_widget_focus(nodes(Last_Row));
              window.request_widget_focus(nodes(First_Row));
          end case;
        end observe_page;
        procedure cleanup_observer is
        begin
          mode := Idle;
          if attached then Scroll.detach(v.all, observer); attached := False; end if;
          Guiyom.Widget.destroy(observer);
        end cleanup_observer;
      begin
        observer := WT.create_root_endpoint_probe(layout_callback => observe_page'Unrestricted_Access);
        Scroll.attach(v.all, observer); attached := True;
        for selected in New_Focus .. Focus_ABA loop
          Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
            "Page reentry fixture selects the original focused row.");
          layout;
          calls := 0; off_lock := False; mode := selected;
          Clair.Test.Assertions.assert_true(reporter, navigate(window, Scroll_Page_Down),
            "Page commit survives its off-lock observer's newer intent.");
          Clair.Test.Assertions.assert_true(reporter, calls = 1 and then off_lock,
            "Actual Scroll notification reenters Menu exactly once outside LCBS.");
          layout; layout;
          Ada.Text_IO.Put_Line("MENU_SCROLL_STAGE observer_" & Observer_Mode'Image(selected));
          if selected in New_Focus | Reopen then
            Clair.Test.Assertions.assert_true(reporter, nodes(Last_Row).is_focused,
              "Observer explicitly admitted a different current focus target.");
            check_visible_row(Last_Row);
          else
            check_visible_row(First_Row);
            Clair.Test.Assertions.assert_true(reporter, v.get_offset = 0,
              "Post-commit Focus ABA retains its newer reveal authority.");
          end if;
          Clair.Test.Assertions.assert_true(reporter, state.count = 0 and then window.is_visible,
            "Page observer reentry never selects an Action or hides the newer presentation.");
        end loop;
        cleanup_observer;
      exception when primary : others =>
        begin cleanup_observer;
        exception when secondary : others =>
          Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
            Ada.Exceptions.Exception_Information(primary));
          Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
            Ada.Exceptions.Exception_Information(secondary));
          GNAT.OS_Lib.OS_Exit(1);
        end;
        raise;
      end;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Ordering fixtures restore the ordinary first-row reveal.");
      Ada.Text_IO.Put_Line("MENU_SCROLL_STAGE reflow_restore_focus");
      layout;
      declare
        original : constant Guiyom.Size_Policy := nodes(First_Row).get_size_policy;
        height : constant Guiyom.Coord := nodes(First_Row).get_geometry.height;
      begin
        Clair.Test.Assertions.assert_true(reporter, navigate(window, Scroll_Page_Down),
          "Reflow fixture starts with a later accepted page movement.");
        Ada.Text_IO.Put_Line("MENU_SCROLL_STAGE reflow_page");
        layout;
        set_row_height(First_Row, Guiyom.Extent(height + 8));
        Ada.Text_IO.Put_Line("MENU_SCROLL_STAGE reflow_grow old_height=" &
          Guiyom.Coord'Image(height));
        layout;
        Clair.Test.Assertions.assert_true(reporter, v.get_offset = 0 and then
          nodes(First_Row).is_focused,
          "New focused-row geometry after Page still requires a fresh reveal.");
        nodes(First_Row).set_size_policy(original);
        Ada.Text_IO.Put_Line("MENU_SCROLL_STAGE reflow_restore_policy");
        layout;
      end;
      row_rect := screen_rect(nodes(First_Row));
      viewport_rect := screen_rect(nodes(Viewport_Node));

      key(True);
      Clair.Test.Assertions.assert_true(reporter,
        Guiyom.Widget.Button_Base.Button_Base_Access(nodes(First_Row)).is_pressed and then
        nodes(First_Row).is_focused,
        "A focused menu row admits the held keyboard press before scrolling.");
      wheel(viewport_rect.x + 4, viewport_rect.y + 4, 0, row_rect.height * 2);
      layout;
      key(False);
      Clair.Test.Assertions.assert_true(reporter,
        state.count = 0 and then nodes(First_Row).is_focused and then
        not Guiyom.Widget.Button_Base.Button_Base_Access(nodes(First_Row)).is_pressed,
        "Scroll layout retires held keyboard activation while preserving focused selection.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Explicit Home restores the selected row after keyboard cancellation.");
      layout;

      declare
        held_label : Guiyom.Widget.Widget_Access :=
          WT.retain_child_for_test(nodes(First_Row).all, 1);
        label : constant Guiyom.Widget.Label.Label_Access :=
          Guiyom.Widget.Label.Label_Access(held_label);
        original_theme : constant Guiyom.Theme.Definition := nodes(First_Row).get_theme;
        changed_theme : Guiyom.Theme.Definition := original_theme;
        original_width : constant Guiyom.Extent := h.get_snapshot.content_extent;
        original_height : constant Guiyom.Extent := v.get_snapshot.content_extent;
        original_font : constant Guiyom.Coord := label.get_resolved_font_size;
        font_probe_width : Guiyom.Coord;
        witness_bytes : Natural;
        target_paragraph : Guiyom.Render_Resources.Paragraph_Reference;
        target_settled : Boolean := False;
        function count_paragraphs
          (target : Guiyom.Widget.Widget_Access;
           matching : Boolean := False; capture_target : Boolean := False)
          return Natural is
          use type Guiyom.Render_Resources.Paragraph_Resource_View;
          use type Guiyom.Render_Commands.Action;
          batch : Guiyom.Render_Commands.Batch;
          count : Natural := 0;
          clearing : Boolean := False;
        begin
          target.draw(batch);
          for command of batch.commands loop
            if command.action = Guiyom.Render_Commands.Draw_Paragraph then
              if not matching or else
                Guiyom.Render_Resources.snapshot
                  (batch.paragraph_resources, command.paragraph_resource_index) =
                Guiyom.Render_Resources.snapshot(target_paragraph)
              then
                count := count + 1;
              end if;
              if capture_target and then
                Guiyom.Render_Resources.is_null(target_paragraph)
              then
                Guiyom.Render_Resources.acquire
                  (batch.paragraph_resources, command.paragraph_resource_index,
                   target_paragraph);
              end if;
            end if;
          end loop;
          clearing := True;
          Guiyom.Render_Commands.clear(batch);
          return count;
        exception
          when primary : others =>
            if not clearing then
              begin Guiyom.Render_Commands.clear(batch);
              exception when secondary : others =>
                Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
                  Ada.Exceptions.Exception_Information(primary));
                Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
                  Ada.Exceptions.Exception_Information(secondary));
                GNAT.OS_Lib.OS_Exit(1);
              end;
            end if;
            raise;
        end count_paragraphs;
        procedure release_label is
          held : constant Guiyom.Widget.Widget_Access := held_label;
          failure : Ada.Exceptions.Exception_Occurrence;
          failed : Boolean := False;
        begin
          held_label := null;
          if not target_settled then
            target_settled := True;
            begin Guiyom.Render_Resources.clear(target_paragraph);
            exception when e : others =>
              Ada.Exceptions.Save_Occurrence(failure, e); failed := True;
            end;
          end if;
          begin
            if held /= null then Guiyom.Widget.release_live(held); end if;
          exception when e : others =>
            if not failed then Ada.Exceptions.Save_Occurrence(failure, e); failed := True; end if;
          end;
          if failed then Ada.Exceptions.Reraise_Occurrence(failure); end if;
        end release_label;
      begin
        -- Equal-length strings are not equal measurement inputs.
        label.set_text([1 .. 4096 => 'i']);
        check_scroll_cache(False, witness_bytes);
        Clair.Test.Assertions.assert_true(reporter, witness_bytes > 0,
          "Mutation rejects an existing nonempty retained cache witness.");
        layout;
        Clair.Test.Assertions.assert_true(reporter,
          h.get_snapshot.content_extent < original_width and then window.is_visible,
          "Same-length changed Label text invalidates the actual natural-width cache.");
        label.set_text([1 .. 4096 => 'W']);
        layout;
        Clair.Test.Assertions.assert_true(reporter,
          h.get_snapshot.content_extent = original_width,
          "Restored text restores the complete horizontal content extent.");
        -- Keep the positive font-cache mutation separate from the numeric
        -- rejection tests. Growing a 4096-character paragraph at 200-percent
        -- text scale can correctly exceed the backend's affine error budget.
        -- The large-list/long-label fixture is restored immediately afterward.
        label.set_text([1 .. 512 => 'W']);
        layout;
        font_probe_width := h.get_snapshot.content_extent;
        label.set_font_size(original_font + 2);
        check_scroll_cache(False, witness_bytes);
        Clair.Test.Assertions.assert_true(reporter, witness_bytes > 0,
          "Mutation rejects an existing nonempty retained cache witness.");
        layout;
        Clair.Test.Assertions.assert_true(reporter,
          h.get_snapshot.content_extent > font_probe_width and then window.is_visible,
          "Retained Label font-size mutation invalidates content measurement.");
        Ada.Text_IO.Put_Line("MENU_SCROLL_FONT_MEASURE factor=" & Integer'Image(factor) &
          " baseline_width=" & Guiyom.Coord'Image(font_probe_width) &
          " grown_width=" & Guiyom.Coord'Image(h.get_snapshot.content_extent) &
          " original_width=" & Guiyom.Extent'Image(original_width));
        label.reset_font_size;
        layout;
        Clair.Test.Assertions.assert_true(reporter,
          h.get_snapshot.content_extent = font_probe_width,
          "Resetting the font request restores Theme-derived text measurement.");
        label.set_text([1 .. 4096 => 'W']);
        layout;
        Clair.Test.Assertions.assert_true(reporter,
          h.get_snapshot.content_extent = original_width and then window.is_visible,
          "The font probe restores the complete original long-label extent.");
        check_visible_row(First_Row);
        Clair.Test.Assertions.assert_true(reporter,
          count_paragraphs(nodes(First_Row), capture_target => True) = 1,
          "Visible retained first row emits exactly one actual paragraph.");
        Clair.Test.Assertions.assert_true(reporter,
          count_paragraphs(nodes(View_Node), matching => True) = 1,
          "Actual Scroll culling path emits the retained target paragraph exactly once.");
        label.set_visible(False);
        layout;
        check_visible_row(First_Row);
        Clair.Test.Assertions.assert_true(reporter, count_paragraphs(nodes(First_Row)) = 0,
          "Hidden retained Label emits no paragraph in the actual first-row batch.");
        Clair.Test.Assertions.assert_true(reporter,
          count_paragraphs(nodes(View_Node), matching => True) = 0,
          "Actual Scroll culling path emits no retained target paragraph while hidden.");
        label.set_visible(True);
        layout;
        check_visible_row(First_Row);
        Clair.Test.Assertions.assert_true(reporter, count_paragraphs(nodes(First_Row)) = 1,
          "Restored Label visibility emits exactly one actual paragraph again.");
        Clair.Test.Assertions.assert_true(reporter,
          count_paragraphs(nodes(View_Node), matching => True) = 1,
          "Actual Scroll culling path restores the same owned target paragraph without address ABA.");
        declare
          scales : constant Guiyom.Scale_Set := nodes(First_Row).get_scales;
          old_row_height : constant Guiyom.Extent :=
            nodes(First_Row).get_measure_result.preferred.height;
          label_height : constant Guiyom.Extent :=
            label.get_measure_result.preferred.height;
        begin
          Clair.Test.Assertions.assert_true(reporter,
            scales.display_scale.numerator = 1 and then
            scales.display_scale.denominator = 1,
            "Theme padding fixture uses positively verified unit display scale.");
          -- A one-unit padding change can remain below the row minimum for
          -- shorter platform fonts. Cross the settled row height deliberately,
          -- rather than depending on a particular font's line metrics.
          changed_theme.metrics.control_padding_vertical :=
            original_theme.metrics.control_padding_vertical + old_row_height / 2 + 1;
          Ada.Text_IO.Put_Line("MENU_SCROLL_THEME_MEASURE old_row=" &
            Guiyom.Extent'Image(old_row_height) & " label=" &
            Guiyom.Extent'Image(label_height) & " old_padding=" &
            Guiyom.Extent'Image(original_theme.metrics.control_padding_vertical) &
            " new_padding=" &
            Guiyom.Extent'Image(changed_theme.metrics.control_padding_vertical) &
            " scale=" & Interfaces.Integer_64'Image(scales.display_scale.numerator) &
            "/" & Interfaces.Integer_64'Image(scales.display_scale.denominator));
        end;
        window.set_theme(changed_theme);
        check_scroll_cache(False, witness_bytes);
        Clair.Test.Assertions.assert_true(reporter, witness_bytes > 0,
          "Ancestor Theme mutation rejects a retained nonempty measurement witness.");
        layout;
        Clair.Test.Assertions.assert_true(reporter,
          v.get_snapshot.content_extent > original_height and then window.is_visible,
          "Ancestor Theme padding invalidates every affected row measurement.");
        window.set_theme(original_theme);
        layout;
        Clair.Test.Assertions.assert_true(reporter,
          v.get_snapshot.content_extent = original_height,
          "Restored Theme returns to the exact original retained content extent.");
        declare
          replacement : Guiyom.Widget.Widget_Access := null;
          rejected : Boolean;
          procedure restore_identity is
          begin
            if replacement /= null and then replacement.get_parent /= null then
              nodes(First_Row).remove_child(replacement);
            end if;
            if held_label.get_parent = null then
              nodes(First_Row).add_child(held_label);
            end if;
            Guiyom.Widget.destroy(replacement);
          end restore_identity;
        begin
          for shape in 1 .. 2 loop
            -- Each malformed relation starts from a separately verified
            -- supported composition, not the previous rejected shape.
            layout;
            nodes(Column_Node).measure
              ((horizontal => (0, Guiyom.unbounded_limit),
                vertical => (0, Guiyom.unbounded_limit)));
            check_scroll_cache(True, witness_bytes);
            Clair.Test.Assertions.assert_true(reporter,
              witness_bytes > 0 and then held_label.get_parent = nodes(First_Row) and then
              nodes(Column_Node).get_measure_result.preferred.width = original_width,
              "Each identity mutation starts from valid current measured/arranged owned content.");
            nodes(First_Row).remove_child(held_label);
            if shape = 2 then
              replacement :=
                Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create("replacement"));
              nodes(First_Row).add_child(replacement);
            end if;
            Ada.Text_IO.Put_Line("MENU_SCROLL_IDENTITY shape=" &
              Integer'Image(shape) & " stage=query");
            -- A stale enclosing witness can reject before the row check;
            -- otherwise the exact owned-label contract rejects replacement.
            begin
              check_scroll_cache(False, witness_bytes);
            exception when e : Program_Error =>
              if shape /= 2 or else Ada.Exceptions.Exception_Message(e) /=
                "Menu_Item_View: owned Label topology changed"
              then raise; end if;
            end;
            Ada.Text_IO.Put_Line("MENU_SCROLL_IDENTITY shape=" &
              Integer'Image(shape) & " stage=measure");
            rejected := False;
            begin
              nodes(Column_Node).measure
                ((horizontal => (0, Guiyom.unbounded_limit),
                  vertical => (0, Guiyom.unbounded_limit)));
            exception when e : Program_Error =>
              if Ada.Exceptions.Exception_Message(e) /=
                (if shape = 1 then
                   "Menu_View: unsupported scrolling row topology or revision"
                 else "Menu_Item_View: owned Label topology changed")
              then raise; end if;
              rejected := True;
            end;
            Clair.Test.Assertions.assert_true(reporter,
              rejected and then nodes(Column_Node).get_measure_result.preferred.width = original_width,
              "Detached/replacement Label rejects cache reuse and actual measurement before changing measured content.");
            Ada.Text_IO.Put_Line("MENU_SCROLL_IDENTITY stage=restore");
            restore_identity;
            layout;
          end loop;
          Clair.Test.Assertions.assert_true(reporter,
            window.is_visible and then h.get_snapshot.content_extent = original_width,
            "Restoring the exact owned Label identity permits normal qualified layout.");
        exception
          when primary : others =>
            begin restore_identity;
            exception when secondary : others =>
              Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
                Ada.Exceptions.Exception_Information(primary));
              Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
                Ada.Exceptions.Exception_Information(secondary));
              GNAT.OS_Lib.OS_Exit(1);
            end;
            raise;
        end;
        release_label;
      exception
        when primary : others =>
          begin release_label;
          exception when secondary : others =>
            Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
              Ada.Exceptions.Exception_Information(primary));
            Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
              Ada.Exceptions.Exception_Information(secondary));
            GNAT.OS_Lib.OS_Exit(1);
          end;
          raise;
      end;

      -- Keep the column extent identical while changing row geometry.
      -- A whole-content-rectangle witness alone cannot retire this press.
      declare
        base_first : constant Guiyom.Extent := nodes(First_Row).get_geometry.height;
        base_last : constant Guiyom.Extent := nodes(Last_Row).get_geometry.height;
        original_column : Guiyom.Rect;
        original_extent : Guiyom.Coord;
        revision : Interfaces.Unsigned_64;
        resets : Natural;
      begin
        set_row_height(First_Row, base_first + 20);
        set_row_height(Last_Row, base_last + 40);
        layout;
        row_rect := screen_rect(nodes(First_Row));
        viewport_rect := screen_rect(nodes(Viewport_Node));
        original_column := nodes(Column_Node).get_geometry;
        original_extent := v.get_content_extent;
        revision := WT.layout_revision_for_test(nodes(Root_Node).all);
        resets := state.reset_count;
        button(True, viewport_rect.x + 4, row_rect.y + row_rect.height / 2);
        state.reset_behavior := Reset_Count;
        set_row_height(First_Row, base_first + 40);
        set_row_height(Last_Row, base_last + 20);
        layout;
        button(False, viewport_rect.x + 4, row_rect.y + row_rect.height / 2);
        Clair.Test.Assertions.assert_true(reporter,
          nodes(Column_Node).get_geometry = original_column and then
          v.get_content_extent = original_extent and then
          WT.layout_revision_for_test(nodes(Root_Node).all) /= revision and then
          state.reset_count = resets + 1 and then state.count = 0,
          "Equal total extent but changed row geometry retires held input through the root layout revision.");
        nodes(First_Row).clear_size_policy;
        nodes(Last_Row).clear_size_policy;
        layout;
      end;

      -- A reset listener may create a new Show while the old after-layout
      -- callback is outside LCBS; it must not reveal the old focused row.
      declare
        expected_offset : Guiyom.Coord;
        resets : constant Natural := state.reset_count;
      begin
        -- Leave a new focus generation awaiting reveal, so stale admission
        -- would observably reset the manual offset rather than be a no-op.
        window.request_widget_focus(nodes(Last_Row));
        window.request_widget_focus(nodes(First_Row));
        row_rect := screen_rect(nodes(First_Row));
        viewport_rect := screen_rect(nodes(Viewport_Node));
        button(True, viewport_rect.x + 4, row_rect.y + row_rect.height / 2);
        state.reset_behavior := Reset_Reopen;
        wheel(viewport_rect.x + 4, viewport_rect.y + 4, 0, row_rect.height * 2);
        expected_offset := v.get_offset;
        Window_Tester.dispatch_visual_for_test(window);
        button(False, viewport_rect.x + 4, row_rect.y + row_rect.height / 2);
        Clair.Test.Assertions.assert_true(reporter,
          state.reset_count = resets + 1 and then window.is_visible and then
          v.get_offset = expected_offset and then state.count = 0,
          "Reset Hide/Show retires the old reveal authority and stale held click.");
        layout;
        Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
          "A fresh semantic request is admitted after reset-listener reopen.");
        layout;
      end;

      declare
        expected_offset : Guiyom.Coord;
        focus_revision : Interfaces.Unsigned_64;
        resets : constant Natural := state.reset_count;
      begin
        -- Leave a new focus generation awaiting reveal, so stale admission
        -- would observably reset the manual offset rather than be a no-op.
        window.request_widget_focus(nodes(Last_Row));
        window.request_widget_focus(nodes(First_Row));
        row_rect := screen_rect(nodes(First_Row));
        viewport_rect := screen_rect(nodes(Viewport_Node));
        button(True, viewport_rect.x + 4, row_rect.y + row_rect.height / 2);
        focus_revision := WT.focus_revision_for_test(nodes(First_Row).all);
        state.reset_behavior := Reset_Refocus;
        wheel(viewport_rect.x + 4, viewport_rect.y + 4, 0, row_rect.height * 2);
        expected_offset := v.get_offset;
        Window_Tester.dispatch_visual_for_test(window);
        button(False, viewport_rect.x + 4, row_rect.y + row_rect.height / 2);
        Clair.Test.Assertions.assert_true(reporter,
          state.reset_count = resets + 1 and then nodes(First_Row).is_focused and then
          WT.focus_revision_for_test(nodes(First_Row).all) > focus_revision and then
          v.get_offset = expected_offset and then state.count = 0,
          "Focus A-B-A inside reset cannot restore an old after-layout reveal ticket.");
        layout;
        Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
          "A fresh request remains valid after focus generation replacement.");
        layout;
      end;

      -- Menu-content movement must retire its held click, not a scrollbar's
      -- independent captured press/repeat interaction.
      row_rect := screen_rect(nodes(First_Row));
      viewport_rect := screen_rect(nodes(Viewport_Node));
      declare
        x : constant Guiyom.Coord := viewport_rect.x + 4;
        y : constant Guiyom.Coord := row_rect.y + row_rect.height / 2;
      begin
        button(True, x, y);
        wheel(x, y, 0, row_rect.height * 3);
        layout;
        button(False, x, y);
        Clair.Test.Assertions.assert_true(reporter, state.count = 0 and then window.is_visible,
          "Press-scroll-release cannot activate a moved menu row.");
      end;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Fresh keyboard navigation restores a known row before bar input.");
      layout;
      bar_rect := screen_rect(nodes(Vertical_Bar));
      before := v.get_offset;
      Ada.Text_IO.Put_Line("MENU_SCROLL_BAR_BEFORE root_capture=" &
        Boolean'Image(WT.has_captured_widget_for_test(nodes(Root_Node).all)) &
        " area_capture=" & Boolean'Image(WT.has_captured_widget_for_test(nodes(Area_Node).all)) &
        " layout_pending=" & Boolean'Image(Window_Tester.is_layout_pending(window)));
      button(True, bar_rect.x + bar_rect.width / 2, bar_rect.y + bar_rect.height - 5);
      Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
        (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(nodes(Vertical_Bar)).all,
         repeat_active, repeat_pointer);
      Ada.Text_IO.Put_Line("MENU_SCROLL_BAR_PRESS factor=" & Positive'Image(factor) &
        " before=" & Guiyom.Coord'Image(before) & " offset=" & Guiyom.Coord'Image(v.get_offset) &
        " repeat=" & Boolean'Image(repeat_active) & " pointer=" & Boolean'Image(repeat_pointer) &
        " root_capture=" & Boolean'Image(WT.has_captured_widget_for_test(nodes(Root_Node).all)) &
        " area_capture=" & Boolean'Image(WT.has_captured_widget_for_test(nodes(Area_Node).all)) &
        " bar_visible=" & Boolean'Image(nodes(Vertical_Bar).is_visible) &
        " bar_x=" & Guiyom.Coord'Image(bar_rect.x) & " bar_y=" & Guiyom.Coord'Image(bar_rect.y) &
        " bar_w=" & Guiyom.Coord'Image(bar_rect.width) & " bar_h=" & Guiyom.Coord'Image(bar_rect.height));
      Clair.Test.Assertions.assert_true(reporter,
        v.get_offset > before and then repeat_active and then repeat_pointer,
        "Scrollbar press must first admit movement and repeat before relayout is tested.");
      declare dirty_offset : constant Guiyom.Coord := v.get_offset; begin
        force_repeat_tick;
        Clair.Test.Assertions.assert_true(reporter, v.get_offset = dirty_offset,
          "Actual Window temporal dispatch defers a consumed opportunity while strict geometry is dirty.");
        layout;
        Clair.Test.Assertions.assert_true(reporter, v.get_offset > dirty_offset,
          "Committed layout retries the one deferred Window repeat opportunity.");
      end;
      Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
        (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(nodes(Vertical_Bar)).all,
         repeat_active, repeat_pointer);
      Ada.Text_IO.Put_Line("MENU_SCROLL_BAR_LAYOUT offset=" & Guiyom.Coord'Image(v.get_offset) &
        " repeat=" & Boolean'Image(repeat_active) & " pointer=" & Boolean'Image(repeat_pointer) &
        " root_capture=" & Boolean'Image(WT.has_captured_widget_for_test(nodes(Root_Node).all)) &
        " area_capture=" & Boolean'Image(WT.has_captured_widget_for_test(nodes(Area_Node).all)) &
        " geometry_unchanged=" & Boolean'Image(screen_rect(nodes(Vertical_Bar)) = bar_rect));
      Clair.Test.Assertions.assert_true(reporter,
        v.get_offset > before and then repeat_active and then repeat_pointer,
        "Menu scroll relayout preserves the scrollbar's own captured repeat.");
      before := v.get_offset;
      force_repeat_tick;
      Clair.Test.Assertions.assert_true(reporter, v.get_offset > before,
        "A held repeat survives offset-only layout and moves on the next admitted tick.");
      button(False, bar_rect.x + bar_rect.width / 2, bar_rect.y + bar_rect.height - 5);
      check_no_repeat("Dirty release terminates a repeat before visual settlement.");
      after := v.get_offset;
      layout;
      force_repeat_tick;
      Clair.Test.Assertions.assert_true(reporter, v.get_offset = after,
        "Post-release layout and a late repeat ticket cannot resurrect scrolling.");

      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Immediate dirty-release setup selects the first row.");
      layout;
      bar_rect := screen_rect(nodes(Vertical_Bar));
      button(True, bar_rect.x + bar_rect.width / 2, bar_rect.y + bar_rect.height - 5);
      after := v.get_offset;
      force_repeat_tick;
      Clair.Test.Assertions.assert_true(reporter, v.get_offset = after,
        "Dirty temporal work stays deferred before immediate terminal release.");
      button(False, bar_rect.x + bar_rect.width / 2, bar_rect.y + bar_rect.height - 5);
      check_no_repeat("Press-offset-dirty-release terminates without an intervening visual opportunity.");
      layout; force_repeat_tick;
      Clair.Test.Assertions.assert_true(reporter, v.get_offset = after,
        "An immediately released arrow cannot restart after pending layout.");

      -- Drag coordinates come from the current visible bar and its captured
      -- Theme minimum thumb. At offset zero the thumb starts after the arrow.
      declare
        start_y, x, first_offset : Guiyom.Coord;
        definition : constant Guiyom.Theme.Definition := nodes(Vertical_Bar).get_theme;
      begin
        Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
          "Thumb setup restores the leading viewport.");
        layout;
        bar_rect := screen_rect(nodes(Vertical_Bar));
        x := bar_rect.x + bar_rect.width / 2;
        start_y := bar_rect.y + bar_rect.width +
          Guiyom.Coord'max(1, definition.metrics.scroll_bar_minimum_thumb_extent / 2);
        button(True, x, start_y);
        motion(x, start_y + 8);
        first_offset := v.get_offset;
        Clair.Test.Assertions.assert_true(reporter, first_offset > 0,
          "A fresh thumb press admits captured drag movement.");
        layout;
        motion(x, start_y + 16);
        Clair.Test.Assertions.assert_true(reporter, v.get_offset > first_offset,
          "Thumb drag survives an offset-only committed layout.");
        after := v.get_offset;
        button(False, x, start_y + 16);
        layout;
        motion(x, start_y + 24);
        force_repeat_tick;
        Clair.Test.Assertions.assert_true(reporter, v.get_offset = after,
          "Dirty thumb release is terminal; late motion and repeat cannot move the viewport.");

        Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
          "Range-change drag setup restores the leading viewport.");
        layout;
        button(True, x, start_y);
        motion(x, start_y + 8);
        layout;
        before := v.get_content_extent;
        set_row_height(Last_Row, nodes(Last_Row).get_geometry.height + 10);
        layout;
        after := v.get_offset;
        Clair.Test.Assertions.assert_true(reporter,
          v.get_content_extent /= before and then screen_rect(nodes(Vertical_Bar)) = bar_rect,
          "Range-only fixture changes content extent while bar rectangle stays unchanged.");
        motion(x, start_y + 24);
        force_repeat_tick;
        button(False, x, start_y + 24);
        Clair.Test.Assertions.assert_true(reporter, v.get_offset = after,
          "Changed Scroll range retires the old drag even with an unchanged bar rectangle.");
        nodes(Last_Row).clear_size_policy;
        layout;
      end;

      declare
        original : constant Guiyom.Theme.Definition := nodes(View_Node).get_theme;
        changed : Guiyom.Theme.Definition := original;
        old_bar : Guiyom.Rect;
      begin
        Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
          "Theme retirement setup restores the leading viewport.");
        layout;
        old_bar := screen_rect(nodes(Vertical_Bar));
        button(True, old_bar.x + old_bar.width / 2, old_bar.y + old_bar.height - 5);
        layout;
        changed.metrics.scroll_bar_extent := changed.metrics.scroll_bar_extent + 2;
        window.set_theme(changed);
        layout;
        check_no_repeat("Theme/bar geometry replacement retires an old held repeat.");
        Clair.Test.Assertions.assert_true(reporter,
          screen_rect(nodes(Vertical_Bar)) /= old_bar,
          "Theme fixture changes the actual bar rectangle.");
        after := v.get_offset;
        force_repeat_tick;
        button(False, old_bar.x + old_bar.width / 2, old_bar.y + old_bar.height - 5);
        Clair.Test.Assertions.assert_true(reporter, v.get_offset = after,
          "A late tick cannot revive the old bar geometry/range authority.");

        Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
          "Theme-dirty release setup selects a valid row.");
        layout;
        bar_rect := screen_rect(nodes(Vertical_Bar));
        button(True, bar_rect.x + bar_rect.width / 2, bar_rect.y + bar_rect.height - 5);
        window.set_theme(original);
        button(False, bar_rect.x + bar_rect.width / 2, bar_rect.y + bar_rect.height - 5);
        check_no_repeat("Press-theme-dirty-release cancels before visual settlement.");
        layout;
        after := v.get_offset;
        force_repeat_tick;
        motion(bar_rect.x + bar_rect.width / 2, bar_rect.y + bar_rect.height / 2);
        Clair.Test.Assertions.assert_true(reporter, v.get_offset = after and then state.count = 0,
          "Theme-dirty terminal release permits neither repeat resurrection nor Action.");
      end;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Fresh click setup selects the first row.");
      layout; check_visible_row(First_Row);
      row_rect := screen_rect(nodes(First_Row));
      viewport_rect := screen_rect(nodes(Viewport_Node));
      button(True, viewport_rect.x + 4, row_rect.y + row_rect.height / 2);
      button(False, viewport_rect.x + 4, row_rect.y + row_rect.height / 2);
      Clair.Test.Assertions.assert_true(reporter,
        state.count = 1 and then not window.is_visible and then state.hidden_before_action,
        "A fresh click still hides and activates exactly once after scroll cancellation.");
      drain;
      declare
        shown_before : constant Natural :=
           Guiyom.Display.Reference_Provider.shown_window_count(display.all);
        h_before : constant Guiyom.Coord := h.get_offset;
        v_before : constant Guiyom.Coord := v.get_offset;
      begin
        Clair.Test.Assertions.assert_true(reporter, shown_before > 0,
          "Saturation rejection starts after a successful native presentation.");
        Clair.Test.Assertions.assert_true(reporter,
          not navigate(window, First_Item) and then h.get_offset = h_before and then
          v.get_offset = v_before,
          "Rejected hidden navigation does not move either Scroll owner.");
        for command in Navigation_Command range Scroll_Page_Up .. Scroll_Page_Right loop
          Clair.Test.Assertions.assert_true(reporter,
            not navigate(window, command) and then h.get_offset = h_before and then
            v.get_offset = v_before,
            "Hidden page command rejects without changing Scroll state.");
        end loop;
        set_row_height(First_Row, Guiyom.Extent'Last);
        window.set_visible(True);
        Clair.Test.Assertions.assert_true(reporter,
          not navigate(window, First_Item) and then h.get_offset = h_before and then
          v.get_offset = v_before,
          "Rejected stale-fit navigation does not move either Scroll owner.");
        for command in Navigation_Command range Scroll_Page_Up .. Scroll_Page_Right loop
          Clair.Test.Assertions.assert_true(reporter,
            not navigate(window, command) and then h.get_offset = h_before and then
            v.get_offset = v_before,
            "Unready page command rejects without changing Scroll state.");
        end loop;
        for pass in 1 .. 8 loop
          Window_Tester.dispatch_visual_for_test(window);
          exit when not window.is_visible;
        end loop;
        drain;
        Ada.Text_IO.Put_Line("MENU_SCROLL_SATURATION visible=" &
          Boolean'Image(window.is_visible) & " actions=" & Natural'Image(state.count) &
          " show_commands=" & Natural'Image(shows) &
          " native_shows=" & Natural'Image
            (Guiyom.Display.Reference_Provider.shown_window_count(display.all)) &
          " prior_native_shows=" & Natural'Image(shown_before) &
          " pending=" & Boolean'Image(Window_Tester.is_layout_pending(window)) &
          " requested_row_height=" & Guiyom.Extent'Image(Guiyom.Extent'Last));
        for index in Held_Index loop
          if index = Root_Node or else index = View_Node or else
             index = Column_Node or else index = First_Row
          then
            declare
              measured : constant Guiyom.Measure_Result := nodes(index).get_measure_result;
              rect : constant Guiyom.Rect := nodes(index).get_geometry;
            begin
              Ada.Text_IO.Put_Line("MENU_SCROLL_SATURATION_NODE " & Held_Index'Image(index) &
                " min_w=" & Guiyom.Extent'Image(measured.minimum.width) &
                " min_h=" & Guiyom.Extent'Image(measured.minimum.height) &
                " pref_w=" & Guiyom.Extent'Image(measured.preferred.width) &
                " pref_h=" & Guiyom.Extent'Image(measured.preferred.height) &
                " width=" & Guiyom.Extent'Image(rect.width) &
                " height=" & Guiyom.Extent'Image(rect.height));
            end;
          end if;
        end loop;
        Clair.Test.Assertions.assert_true(reporter,
          not window.is_visible and then state.count = 1 and then
          Guiyom.Display.Reference_Provider.shown_window_count(display.all) = shown_before,
          "Saturated natural row extent rejects before viewport clamping or a new native Show.");
      end;
      close_window;
      creates := 0; shows := 0;
      native_shows_before_fresh :=
        Guiyom.Display.Reference_Provider.shown_window_count(display.all);
      window := create_measured_window(session'Unchecked_Access, model, minimum_client,
        overflow => Scroll_Overflow);
      drain;
      Window_Tester.capture_recovery_snapshot_for_test(window, snapshot);
      Clair.Test.Assertions.assert_true(reporter, creates = 1 and then shows = 0,
        "Exact measured row/bar/chrome minimum admits one hidden Scroll client.");
      capture_structure; realize(factor); layout; drain;
      Clair.Test.Assertions.assert_true(reporter,
        Guiyom.Display.Reference_Provider.shown_window_count(display.all) >
          native_shows_before_fresh,
        "Fresh finite Scroll content reaches native presentation after rejection.");
      Clair.Test.Assertions.assert_true(reporter,
        window.is_visible and then
        nodes(Viewport_Node).get_geometry.height >= nodes(First_Row).get_geometry.height,
        "Exact minimum admits a complete actual row after qualified Window layout.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Destroy-listener setup selects the first row in the minimum viewport.");
      layout;
      row_rect := screen_rect(nodes(First_Row));
      viewport_rect := screen_rect(nodes(Viewport_Node));
      declare resets : constant Natural := state.reset_count; begin
        button(True, viewport_rect.x + 4, row_rect.y + row_rect.height / 2);
        state.reset_behavior := Reset_Destroy;
        wheel(viewport_rect.x + 4, viewport_rect.y + 4, 0, row_rect.height);
        Window_Tester.dispatch_visual_for_test(window);
        Clair.Test.Assertions.assert_true(reporter,
          window.is_null and then state.reset_count = resets + 1 and then state.count = 1,
          "Reset listener can destroy the Window without a stale reveal or second Action.");
      end;
      close_window;
      reject_scroll_budget((minimum_client.width - 1, minimum_client.height));
      reject_scroll_budget((minimum_client.width, minimum_client.height - 1));
    end loop;
    cleanup;
    Ada.Text_IO.Put_Line("MENU_FLAT_SCROLL_PASS finite large typography navigation wheel capture");
  exception
    when primary : others =>
      begin cleanup;
      exception when secondary : others =>
        Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information(primary));
        Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information(secondary));
        GNAT.OS_Lib.OS_Exit(1);
      end;
      raise;
  end test_flat_scroll;

  procedure test_measured_reflow (reporter : in out Clair.Test.Reporter.Context) is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : aliased Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    state : aliased Tests.Menu_Window.State;
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action : Guiyom.Actions.Action_Access := null;
    snapshot : Guiyom.Snapshot.Window_Snapshot;
    root, view : Guiyom.Widget.Widget_Access := null;
    definition : Guiyom.Theme.Definition;
    procedure layout is
    begin
      for pass in 1 .. 4 loop
        Guiyom.Widget.Window.Tester.dispatch_visual_for_test(window);
        exit when not Guiyom.Widget.Window.Tester.is_layout_pending(window);
      end loop;
    end layout;
    procedure cleanup is
    begin
      if view /= null then Guiyom.Widget.release_live(view); view := null; end if;
      if root /= null then Guiyom.Widget.release_live(root); root := null; end if;
      if not window.is_null then Guiyom.Widget.Window.destroy(window); end if;
      Guiyom.Menus.destroy(model); Guiyom.Actions.release(action);
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
      end if;
    end cleanup;
  begin
    state.window := window'Unchecked_Access;
    action := Guiyom.Actions.create("measured", execute'Access, state'Address, destroy_action'Access);
    Guiyom.Menus.append_item(model.all, "Measured content", action); action := null;
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported
      (Guiyom.Session.Widget_Bridge.get_display(session).all, True);
    Guiyom.Display.Reference_Provider.set_resizable_control_supported
      (Guiyom.Session.Widget_Bridge.get_display(session).all, True);
    window := create_measured_window(session'Unchecked_Access, model, (1000, 1000));
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test(window, snapshot);
    root := Guiyom.Widget.Window.Tester.retain_widget_for_test(window);
    view := Guiyom.Widget.Tester.retain_child_for_test(root.all, 1);
    definition := view.get_theme;
    window.set_visible(True);
    Guiyom.Widget.Window.Tester.set_realized_for_test(window, True);
    declare
      ev : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Window_Resize,
         resize => (observation =>
           (source_generation => 0, rejected_show_revision => 0,
            sequence => 1, display_scale_numerator => 1, display_scale_denominator => 1,
            text_scale_factor_numerator => 1, text_scale_factor_denominator => 1,
            logical_extent_available => True,
            logical_width => Interfaces.Integer_64(snapshot.initial_client_size.width),
            logical_height => Interfaces.Integer_64(snapshot.initial_client_size.height),
            physical_extent_available => True,
            physical_width => Interfaces.Integer_64(snapshot.initial_client_size.width),
            physical_height => Interfaces.Integer_64(snapshot.initial_client_size.height),
            presentation_available => True, applied_size_control_revision => 0)), others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Window_Resize, ev'Access);
    end;
    layout;
    Clair.Test.Assertions.assert_true(reporter,
      window.is_visible and then view.get_geometry.width = Guiyom.Coord(snapshot.initial_client_size.width)
      and then view.get_geometry.height = Guiyom.Coord(snapshot.initial_client_size.height)
      and then navigate(window, First_Item),
      "Measured root is actually admitted and arranged at the single natural client extent.");
    definition.typography.default_font.size := definition.typography.default_font.size * 2;
    window.set_theme(definition);
    Clair.Test.Assertions.assert_true(reporter, not navigate(window, Activate_Current) and then state.count = 0,
      "Larger Theme typography invalidates measured selection before activation.");
    layout;
    Clair.Test.Assertions.assert_true(reporter, not window.is_visible and then state.count = 0,
      "Unfit measured content hides rather than clipping, resizing, or committing.");
    cleanup;
    Clair.Test.Assertions.assert_true(reporter, state.destroyed = 1,
      "Measured root releases its retained Action exactly once after reflow rejection.");
    Ada.Text_IO.Put_Line("MENU_MEASURED_REFLOW_PASS natural-layout theme-hide no-action");
  exception when others => begin cleanup; exception when others => null; end; raise;
  end test_measured_reflow;

  procedure prepare_content_replacement
    (display : in out Guiyom.Display.Context'class) is
  begin
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported
      (display, True);
    Guiyom.Display.Reference_Provider.pause_control_processing (display);
  end prepare_content_replacement;

  procedure test_content_admission (reporter : in out Clair.Test.Reporter.Context) is
    session : aliased Guiyom.Session.Context;
    initialized, paused : Boolean := False;
    window : aliased Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    state : aliased Tests.Menu_Window.State;
    action : Guiyom.Actions.Action_Access := null;
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    display : access Guiyom.Display.Context'class := null;
    held : Guiyom.Display_Commands.Command_Access := null;
    snapshot : Guiyom.Snapshot.Window_Snapshot;
    observation : Guiyom.Window_Surface_Observation;
    shown : Natural;
    procedure drain (hold_show : Boolean := False) is
      command : Guiyom.Display_Commands.Command_Access := null;
      found : Boolean;
    begin
      for pass in 1 .. 4 loop
        Guiyom.Session.Tester.publish_control_commands_for_test (session);
        loop
          Guiyom.Session.Tester.take_control_command_for_test (session, command, found);
          exit when not found;
          if hold_show and then command.kind = Guiyom.Display_Commands.Show_Window then
            if held /= null then raise Program_Error with "Multiple held content Shows"; end if;
            held := command; command := null;
          else
            Guiyom.Display.Command_Execution.execute (command, display.all);
            Guiyom.Display_Commands.release (command);
          end if;
        end loop;
        exit when not Guiyom.Session.Tester.control_publication_is_pending_for_test (session);
      end loop;
    exception when others => Guiyom.Display_Commands.release (command); raise;
    end drain;
    procedure dispatch (value : Guiyom.Window_Surface_Observation) is
      ev : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Window_Resize, source => Guiyom.Events.Native_Input,
         window_id => window.get_handle, resize => (observation => value), others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Window_Resize, ev'Access);
    end dispatch;
    procedure observe (deliver : Boolean := True) is
      sequence : Guiyom.Window_Surface_Observation_Sequence;
    begin
      display.issue_surface_observation (window.get_handle, Guiyom.UNIT_SCALE, sequence);
      observation :=
        (sequence => sequence, logical_extent_available => True,
         logical_width => 320, logical_height => 180,
         physical_extent_available => True, physical_width => 320,
         physical_height => 180, presentation_available => True, others => <>);
      display.qualify_surface_observation (window.get_handle, observation);
      if deliver then dispatch (observation); end if;
    end observe;
    procedure layout is
    begin
      for pass in 1 .. 4 loop
        Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
        exit when not Guiyom.Widget.Window.Tester.is_layout_pending (window);
      end loop;
    end layout;
    procedure cleanup is
    begin
      Guiyom.Display_Commands.release (held);
      if initialized then Guiyom.Session.Tester.set_display_startup_hook (session, null); end if;
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      Guiyom.Menus.destroy (model); Guiyom.Actions.release (action);
      if paused then
        paused := False;
        Guiyom.Display.Reference_Provider.resume_control_processing (display.all);
      end if;
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session); initialized := True;
    display := Guiyom.Session.Widget_Bridge.get_display (session);
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported
      (display.all, True);
    Guiyom.Display.Reference_Provider.pause_control_processing (display.all); paused := True;
    state.window := window'Unchecked_Access;
    action := Guiyom.Actions.create
      ("content", execute'Access, state'Address, destroy_action'Access);
    Guiyom.Menus.append_item (model.all, "Complete content", action); action := null;
    window := create_window
      (session'Unchecked_Access, model, (320, 180), root_pane_extent => (320, 180));
    drain;
    declare lease : Guiyom.Display.Resource_Lease; begin
      display.acquire_resource_lease (window.get_handle, lease);
      Guiyom.Display.set_native_handle (lease, System'To_Address (16#1000#));
      Guiyom.Display.set_native_size (lease, 320, 180);
      Guiyom.Display.release (lease);
    end;
    window.set_visible (True); drain;
    Clair.Test.Assertions.assert_true (reporter,
      window.is_visible and then
      Guiyom.Display.Reference_Provider.shown_window_count (display.all) = 0,
      "Desired Show realizes hidden; no native Show before actual content readiness.");
    Guiyom.Widget.Window.Tester.set_realized_for_test (window, True);
    observe; layout; drain;
    Clair.Test.Assertions.assert_equal_natural (reporter,
      Guiyom.Display.Reference_Provider.shown_window_count (display.all), 1,
      "Qualified actual Surface layout releases exactly one ready Show.");
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test (window, snapshot);
    Clair.Test.Assertions.assert_true (reporter,
      snapshot.content_readiness.ready and then snapshot.content_readiness.source_generation /= 0,
      "Recovery retains desired visibility plus qualified immutable readiness.");

    for iteration in 1 .. 32 loop observe; layout; drain; end loop;
    Clair.Test.Assertions.assert_equal_natural (reporter,
      Guiyom.Display.Reference_Provider.shown_window_count (display.all), 1,
      "Equal-metrics observations rebind proof without a Show/configure loop.");

    window.set_visible (False); drain;
    window.set_visible (True); drain (hold_show => True);
    Clair.Test.Assertions.assert_true (reporter,
      held /= null and then held.show_window.content_readiness.ready,
      "The test holds an actual ready command before EBRA admission.");
    observe (deliver => False); -- issued, but Window has not accepted it yet
    Guiyom.Display.Command_Execution.execute (held, display.all);
    for repetition in 1 .. 32 loop
      Clair.Test.Assertions.assert_true (reporter,
        not display.admit_content_presentation
          (window.get_handle, held.show_window.revision,
           held.show_window.content_readiness),
        "Repeated reconciliation rejects the same stale immutable proof.");
    end loop;
    display.clear_content_rejection (window.get_handle);
    Clair.Test.Assertions.assert_true (reporter,
      not display.admit_content_presentation
        (window.get_handle, held.show_window.revision,
         held.show_window.content_readiness),
      "Cleared receipt permits a new rejection obligation at the same revision.");
    Guiyom.Display_Commands.release (held);
    Clair.Test.Assertions.assert_equal_natural (reporter,
      Guiyom.Display.Reference_Provider.shown_window_count (display.all), 1,
      "Latest-issued native observation rejects an older queued ready Show.");
    display.flush_pending_events;
    for pass in 1 .. 16 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      layout; drain;
      exit when Guiyom.Display.Reference_Provider.shown_window_count (display.all) = 2;
    end loop;
    Clair.Test.Assertions.assert_equal_natural (reporter,
      Guiyom.Display.Reference_Provider.shown_window_count (display.all), 2,
      "Sticky negative receipt wakes one qualified ready retry after observation delivery.");

    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test (window, snapshot);
    Clair.Test.Assertions.assert_true (reporter,
      snapshot.content_readiness.observation_sequence = observation.sequence + 2,
      "Repeated rejection coalesces; clear then reject adds exactly one fresh receipt.");
    observe;
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test (window, snapshot);
    declare invalid : Guiyom.Window_Surface_Observation := observation; begin
      invalid.source_generation := invalid.source_generation + 1;
      invalid.sequence := 1;
      invalid.logical_width := 1;
      dispatch (invalid);
    end;
    layout; drain;
    declare current : Guiyom.Snapshot.Window_Snapshot; begin
      Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test (window, current);
      Clair.Test.Assertions.assert_true (reporter,
        current.content_readiness.source_generation = snapshot.content_readiness.source_generation
        and then current.content_readiness.observation_sequence = snapshot.content_readiness.observation_sequence,
        "A foreign generation cannot reset the Window observation sequence domain.");
    end;

    -- Replace the actual Display owner, not just a synthetic source tag.
    declare
      old_observation : constant Guiyom.Window_Surface_Observation := observation;
      successes : constant Natural :=
        Guiyom.Session.Tester.snapshot_recovery_publish_success_count (session);
    begin
      Guiyom.Session.Tester.set_display_startup_hook
        (session, prepare_content_replacement'Access);
      Guiyom.Display.Reference_Provider.crash_backend_for_test (display.all);
      display := null; paused := False;
      for attempt in 1 .. 500 loop
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
        exit when Guiyom.Session.Tester.snapshot_recovery_publish_success_count
          (session) > successes;
        delay 0.01;
      end loop;
      Clair.Test.Assertions.assert_true (reporter,
        Guiyom.Session.Tester.snapshot_recovery_publish_success_count (session) > successes,
        "Actual Display replacement publishes a recovery snapshot within the fixture deadline.");
      if Guiyom.Session.Tester.snapshot_recovery_publish_success_count (session) <= successes then
        raise Program_Error with "Content fixture replacement deadline expired";
      end if;
      display := Guiyom.Session.Widget_Bridge.get_display (session); paused := True;
      drain;
      Clair.Test.Assertions.assert_equal_natural (reporter,
        Guiyom.Display.Reference_Provider.shown_window_count (display.all), 0,
        "Recovery cannot map using the old Display's readiness proof.");
      declare lease : Guiyom.Display.Resource_Lease; begin
        display.acquire_resource_lease (window.get_handle, lease);
        Guiyom.Display.set_native_handle (lease, System'To_Address (16#3000#));
        Guiyom.Display.set_native_size (lease, 320, 180);
        Guiyom.Display.release (lease);
      end;
      observe;
      Clair.Test.Assertions.assert_true (reporter,
        observation.source_generation > old_observation.source_generation and then
        observation.sequence = 1,
        "New native source legitimately restarts its observation sequence at one.");
      layout; drain;
      Clair.Test.Assertions.assert_equal_natural (reporter,
        Guiyom.Display.Reference_Provider.shown_window_count (display.all), 1,
        "Fresh replacement-source layout releases the desired-visible recovery.");
      dispatch (old_observation); layout; drain;
      Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test (window, snapshot);
      Clair.Test.Assertions.assert_true (reporter,
        snapshot.content_readiness.source_generation = observation.source_generation and then
        snapshot.content_readiness.observation_sequence = 1,
        "Late old-source observation cannot move the accepted domain backwards.");
    end;

    -- A later logical mutation is ordered, not a shared synchronous native gate.
    -- It must still block actions immediately and settle a conditional Hide.
    window.set_visible (False); drain;
    window.set_visible (True); drain (hold_show => True);
    Clair.Test.Assertions.assert_true (reporter, navigate (window, First_Item),
      "A real enabled Action is selected before later Theme invalidation.");
    declare
      root : constant Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Window.Tester.retain_widget_for_test (window);
      definition : Guiyom.Theme.Definition := root.get_theme;
    begin
      Guiyom.Widget.release_live (root);
      definition.typography.default_font.size := definition.typography.default_font.size * 20;
      window.set_theme (definition);
    end;
    Clair.Test.Assertions.assert_true (reporter,
      not navigate (window, Activate_Current) and then state.count = 0,
      "Later invalid Theme cannot activate stale strict content.");
    Guiyom.Display.Command_Execution.execute (held, display.all);
    Guiyom.Display_Commands.release (held);
    layout; drain;
    Clair.Test.Assertions.assert_true (reporter, not window.is_visible and then state.count = 0,
      "A later unfit logical mutation settles Hide after an earlier valid Show.");

    shown := Guiyom.Display.Reference_Provider.shown_window_count (display.all);
    window.set_visible (False); drain;
    observe; -- a hidden observation cannot resurrect desired visibility
    observation.rejected_show_revision := Interfaces.Unsigned_64(snapshot.control_revision);
    dispatch (observation);
    layout; drain;
    Clair.Test.Assertions.assert_true (reporter,
      not window.is_visible and then
      Guiyom.Display.Reference_Provider.shown_window_count (display.all) = shown,
      "Hide wins over delayed observation/negative receipt; no implicit reopen.");
    cleanup;
    Ada.Text_IO.Put_Line ("MENU_CONTENT_READY_PASS initial stale-show equal-metrics receipt hide source");
  exception when others => begin cleanup; exception when others => null; end; raise;
  end test_content_admission;

  function compact_focus_reentry
    (sender : access Guiyom.Widget.Object'Class;
     ev : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma Unreferenced(sender, ev);
    state : constant Convert.Object_Pointer := Convert.to_pointer(user_data);
  begin
    state.focus_count := state.focus_count + 1;
    Ada.Text_IO.Put_Line("COMPACT_FOCUS callback mode=" & Callback_Mode'Image(state.mode) &
      " count=" & Natural'Image(state.focus_count));
    if state.focus_count = 1 then
      if state.mode = Reopen then
        -- Generic Hide preserves popup ownership. This case deliberately
        -- replaces the menu presentation through its qualified Dismiss path.
        if not navigate(state.window.all, Dismiss) then
          raise Program_Error with "Compact Focus_In Dismiss was not admitted";
        end if;
        if Guiyom.Widget.Window.Tester.popup_chain_depth_for_test(state.window.all) /= 0 then
          raise Program_Error with "Compact Focus_In Dismiss did not retire its chain";
        end if;
        Ada.Text_IO.Put_Line("COMPACT_FOCUS dismissed accepted=TRUE depth=0");
        state.window.set_visible(True);
        state.window.request_widget_focus(state.focus_a);
        Ada.Text_IO.Put_Line("COMPACT_FOCUS callback_reopened control=" &
          Guiyom.Protocol.Window_Control.Control_Revision'Image(
            Guiyom.Widget.Window.Tester.control_revision_for_test(state.window.all)) &
          " root_focused=" & Boolean'Image(state.focus_a.is_focused) &
          " visible=" & Boolean'Image(state.window.is_visible));
      else
        state.window.request_widget_focus(state.focus_b);
      end if;
    end if;
    return False;
  end compact_focus_reentry;

  procedure run_ordinary_precommit_probe is
    use type Ada.Real_Time.Time;
    package WT renames Guiyom.Widget.Tester;
    package WTest renames Guiyom.Widget.Window.Tester;
    session : aliased Guiyom.Session.Context;
    window : aliased Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    state : aliased Tests.Menu_Window.State;
    model, next_model : Guiyom.Menus.Menu_Model_Access := null;
    action : Guiyom.Actions.Action_Access := null;
    display : access Guiyom.Display.Context'Class;
    root, view, pane, back : Guiyom.Widget.Widget_Access := null;
    snapshot : Guiyom.Snapshot.Window_Snapshot;
    creates : Natural := 0;
    focused_row : Guiyom.Widget.Widget_Access := null;
    failures : aliased Natural := 0;
    observed, current : Guiyom.Display_Channels.Presentation_Snapshot;
    revision : Guiyom.Protocol.Window_Control.Control_Revision;
    accepted, primary : Boolean := False;
    timeout_before, captures_before, attempts_before : Natural;
    deadline : Ada.Real_Time.Time;
    procedure check (value : Boolean; message : String) is
    begin
      if not value then raise Program_Error with message; end if;
    end check;
    procedure stop (success : Boolean; message : String) with No_Return;
    procedure stop (success : Boolean; message : String) is
    begin
      Ada.Text_IO.Put_Line
        ((if success then "ORDINARY_PRECOMMIT_PASS " else "ORDINARY_PRECOMMIT_FAIL ") & message);
      Ada.Text_IO.Flush;
      -- Partial input retirement is deliberately retained; OS reclamation is
      -- not a successful Window/Session finalization claim.
      GNAT.OS_Lib.OS_Exit (if success then 86 else 1);
    end stop;
    procedure drop (item : in out Guiyom.Widget.Widget_Access) is
      held : constant Guiyom.Widget.Widget_Access := item;
    begin
      item := null;
      if held /= null then Guiyom.Widget.release_live(held); end if;
    end drop;

    procedure drain is
      command : Guiyom.Display_Commands.Command_Access := null;
      found : Boolean;
    begin
      for pass in 1 .. 4 loop
        Guiyom.Session.Tester.publish_control_commands_for_test(session);
        loop
          Guiyom.Session.Tester.take_control_command_for_test(session, command, found);
          exit when not found;
          if command.kind = Guiyom.Display_Commands.Create_Window then
            creates := creates + 1;
          end if;
          Guiyom.Display.Command_Execution.execute(command, display.all);
          Guiyom.Display_Commands.release(command);
        end loop;
        exit when not Guiyom.Session.Tester.control_publication_is_pending_for_test(session);
      end loop;
      if Guiyom.Session.Tester.control_publication_is_pending_for_test(session) then
        raise Program_Error with "Compact controls did not settle";
      end if;
    exception when others => Guiyom.Display_Commands.release(command); raise;
    end drain;

    procedure layout is
    begin
      for pass in 1 .. 8 loop
        WTest.dispatch_visual_for_test(window);
        exit when not WTest.is_layout_pending(window);
      end loop;
      check(
        window.is_visible and then not WTest.is_layout_pending(window),
        "Compact pane has actual settled visible geometry.");
    end layout;

    procedure realize is
      lease : Guiyom.Display.Resource_Lease;
      sequence : Guiyom.Window_Surface_Observation_Sequence;
      observation : Guiyom.Window_Surface_Observation;
    begin
      drain;
      WTest.capture_recovery_snapshot_for_test(window, snapshot);
      display.acquire_resource_lease(window.get_handle, lease);
      Guiyom.Display.set_native_handle(lease, System'To_Address(16#1000#));
      Guiyom.Display.set_native_size(lease,
        Integer(snapshot.initial_client_size.width), Integer(snapshot.initial_client_size.height));
      Guiyom.Display.release(lease);
      window.set_visible(True); drain;
      WTest.set_realized_for_test(window, True);
      display.issue_surface_observation(window.get_handle, Guiyom.UNIT_SCALE, sequence);
      observation :=
        (sequence => sequence, logical_extent_available => True,
         logical_width => Interfaces.Integer_64(snapshot.initial_client_size.width),
         logical_height => Interfaces.Integer_64(snapshot.initial_client_size.height),
         physical_extent_available => True,
         physical_width => Interfaces.Integer_64(snapshot.initial_client_size.width),
         physical_height => Interfaces.Integer_64(snapshot.initial_client_size.height),
         presentation_available => True, others => <>);
      display.qualify_surface_observation(window.get_handle, observation);
      declare
        ev : aliased constant Guiyom.Events.Event :=
          (kind => Guiyom.Events.Window_Resize, source => Guiyom.Events.Native_Input,
           window_id => window.get_handle, resize => (observation => observation), others => <>);
      begin
        WTest.dispatch_event_for_test(window, ev.kind, ev'Access);
      end;
      layout; drain;
    end realize;

    procedure capture_tip is
      call : WTest.Active_Call;
      active : Boolean := False;
      control : Guiyom.Protocol.Window_Control.Control_Revision;
      publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
    begin
      drop(back); drop(pane);
      WTest.acquire_call_for_test(window, call); active := True;
      WTest.capture_menu_scope_for_test(call, view, pane, control, publication);
      active := False; WTest.release_call_for_test(call);
      back := WT.retain_child_for_test(pane.all, 2);
    exception when others =>
      if active then WTest.release_call_for_test(call); end if;
      raise;
    end capture_tip;

    procedure make_chain (panes : Positive; leaf_action : Boolean) is
    begin
      model := Guiyom.Menus.create;
      if leaf_action then
        action := Guiyom.Actions.create("compact-leaf", execute'Access, state'Address);
        Guiyom.Menus.append_item(model.all, "Leaf", action); action := null;
      end if;
      for level in 2 .. panes loop
        next_model := Guiyom.Menus.create;
        Guiyom.Menus.append_submenu(next_model.all, "Branch", model);
        model := next_model; next_model := null;
      end loop;
    end make_chain;
  begin
    state.window := window'Unchecked_Access;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    display := Guiyom.Session.Widget_Bridge.get_display (session);
    Guiyom.Display.Reference_Provider.set_ordinary_menu_creation_supported (display.all, True);
    Guiyom.Display.Reference_Provider.set_resizable_control_supported (display.all, True);
    Guiyom.Display.Reference_Provider.pause_control_processing (display.all);
    drain;
    make_chain (2, True);
    window := create_measured_window
      (session'Unchecked_Access, model, (320, 240), overflow => Scroll_Overflow,
       policy => (role => Guiyom.Ordinary_Menu_Window));
    Guiyom.Menus.destroy (model);
    root := WTest.retain_widget_for_test (window);
    view := WT.retain_child_for_test (root.all, 1);
    realize;
    observed := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
    Guiyom.Display.Reference_Provider.admit_ordinary
      (display.all, observed.key, WTest.control_revision_for_test (window), accepted);
    check (accepted and then creates = 1, "Actual ordinary attempt and one native resource admitted");
    check (navigate (window, First_Item) and then navigate (window, Enter_Submenu),
      "Actual compact child entered");
    layout;
    capture_tip;
    check (pane /= view and then back /= null and then back.is_visible and then
      WTest.popup_chain_depth_for_test (window) = 1, "Positive compact child identity");
    check (navigate (window, First_Item), "Supported child row selected before fault");
    declare
      area : Guiyom.Widget.Widget_Access := WT.retain_child_for_test (pane.all, 1);
      viewport, column : Guiyom.Widget.Widget_Access := null;
    begin
      viewport := WT.retain_child_for_test (area.all, 1);
      column := WT.retain_child_for_test (viewport.all, 1);
      focused_row := WT.retain_child_for_test (column.all, 1);
      check (focused_row.is_focused and then focused_row.get_parent = column,
        "Actual focused supported row in current compact child");
      drop (column); drop (viewport); drop (area);
    end;
    WTest.configure_ordinary_visibility_test
      (window, compact_failures => failures'Unchecked_Access);
    revision := WTest.control_revision_for_test (window);
    observed := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
    Guiyom.Display.Reference_Provider.cancel_ordinary
      (display.all, observed.key, observed.native_revision,
       Guiyom.Display_Channels.Outside_Input, accepted);
    check (accepted, "Exact native cancellation retained before partial retirement");
    begin
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    exception when error : Program_Error =>
      primary := Ada.Exceptions.Exception_Message (error) = "ordinary compact precommit fault after input retirement";
    end;
    current := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
    check (primary and then failures = 1 and then window.is_visible and then
      WTest.control_revision_for_test (window) = revision and then current.failed_unsettled and then
      current.occupied and then not current.logical_terminal and then not current.native_retired,
      "Exact precommit failure retains visible revision and both terminal obligations");
    check (not navigate (window, Activate_Current) and then state.count = 0,
      "Failed cancellation rejects semantic selection without Action");
    for pass in 1 .. 3 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      current := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
      check (failures = 1 and then current.failed_unsettled and then window.is_visible and then
        WTest.control_revision_for_test (window) = revision and then state.count = 0,
        "Later host opportunities cannot replay partial cancellation or restore selection");
    end loop;
    Guiyom.Session.Tester.drain_control_commands_for_test (session);
    Guiyom.Display.Reference_Provider.resume_control_processing (display.all);
    attempts_before := Guiyom.Session.Tester.display_recovery_attempt_count (session);
    timeout_before := Guiyom.Session.Tester.display_recovery_timeout_count_for_test (session);
    captures_before := Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count (session);
    Guiyom.Session.Tester.process_system_error_for_test (session);
    check (Guiyom.Session.Tester.has_live_display_recovery_task (session),
      "Actual full-reconnect owner admitted while cancellation remains unsettled");
    deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (3.0);
    while Guiyom.Session.Tester.display_recovery_timeout_count_for_test (session) = timeout_before
      and then Ada.Real_Time.Clock < deadline
    loop delay 0.001; end loop;
    check (Guiyom.Session.Tester.display_recovery_timeout_count_for_test (session) > timeout_before,
      "Positive due recovery opportunity before blocked restoration check");
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    current := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
    check (Guiyom.Session.Tester.get_display_for_test (session) = display and then
      Guiyom.Session.Tester.native_source_invalidated_for_test (session) and then
      Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count (session) = captures_before and then
      Guiyom.Session.Tester.display_recovery_attempt_count (session) = attempts_before and then
      current.failed_unsettled and then failures = 1 and then window.is_visible and then state.count = 0,
      "Failed exact cancellation blocks due reconnect and replacement capture without replay");
    WTest.configure_ordinary_visibility_test (window);
    window.set_visible (False);
    current := Guiyom.Display.Reference_Provider.ordinary_snapshot (display.all);
    check (not window.is_visible and then WTest.control_revision_for_test (window) > revision and then
      current.occupied and then current.logical_terminal and then not current.native_retired and then
      failures = 1 and then state.count = 0,
      "Explicit Window Hide settles exact failed attempt without erasing native debt or executing Action");
    stop (True, "compact focused partial-fault=1 unchanged-visible-revision failed-unsettled native-debt attempts=0 no-auto-replay due-reconnect-blocked explicit-hide-settled");
  exception when error : others =>
    stop (False, Ada.Exceptions.Exception_Information (error));
  end run_ordinary_precommit_probe;

  procedure test_ordinary_precommit_failure (reporter : in out Clair.Test.Reporter.Context) is
    arguments : GNAT.OS_Lib.Argument_List (1 .. 1) :=
      [new String'("--ordinary-precommit-probe")];
    code : Integer;
  begin
    code := GNAT.OS_Lib.Spawn (Ada.Command_Line.Command_Name, arguments);
    for argument of arguments loop GNAT.OS_Lib.Free (argument); end loop;
    Clair.Test.Assertions.assert_equal_natural (reporter, Natural(Integer'Max(code, 0)), 86,
      "Real partial compact cancellation retains blocked owner without callback retry or cleanup claim");
  exception when others =>
    for argument of arguments loop GNAT.OS_Lib.Free (argument); end loop;
    raise;
  end test_ordinary_precommit_failure;

  procedure exercise_compact_hierarchy
    (reporter : in out Clair.Test.Reporter.Context; duration_probe : Boolean)
  is
    use type System.Address;
    package WT renames Guiyom.Widget.Tester;
    package Windows renames Guiyom.Widget.Window;
    package WTest renames Guiyom.Widget.Window.Tester;
    session : aliased Guiyom.Session.Context;
    initialized, paused, cleanup_started : Boolean := False;
    window : aliased Windows.Handle := Windows.NULL_HANDLE;
    state : aliased Tests.Menu_Window.State;
    model, next_model : Guiyom.Menus.Menu_Model_Access := null;
    action : Guiyom.Actions.Action_Access := null;
    display : access Guiyom.Display.Context'Class := null;
    root, view, pane, back, opening : Guiyom.Widget.Widget_Access := null;
    snapshot : Guiyom.Snapshot.Window_Snapshot;
    creates : Natural := 0;

    procedure drop (item : in out Guiyom.Widget.Widget_Access) is
      held : constant Guiyom.Widget.Widget_Access := item;
    begin
      item := null;
      if held /= null then Guiyom.Widget.release_live(held); end if;
    end drop;

    procedure drain is
      command : Guiyom.Display_Commands.Command_Access := null;
      found : Boolean;
    begin
      for pass in 1 .. 4 loop
        Guiyom.Session.Tester.publish_control_commands_for_test(session);
        loop
          Guiyom.Session.Tester.take_control_command_for_test(session, command, found);
          exit when not found;
          if command.kind = Guiyom.Display_Commands.Create_Window then
            creates := creates + 1;
          end if;
          Guiyom.Display.Command_Execution.execute(command, display.all);
          Guiyom.Display_Commands.release(command);
        end loop;
        exit when not Guiyom.Session.Tester.control_publication_is_pending_for_test(session);
      end loop;
      if Guiyom.Session.Tester.control_publication_is_pending_for_test(session) then
        raise Program_Error with "Compact controls did not settle";
      end if;
    exception when others => Guiyom.Display_Commands.release(command); raise;
    end drain;

    procedure layout is
    begin
      for pass in 1 .. 8 loop
        WTest.dispatch_visual_for_test(window);
        exit when not WTest.is_layout_pending(window);
      end loop;
      Clair.Test.Assertions.assert_true(reporter,
        window.is_visible and then not WTest.is_layout_pending(window),
        "Compact pane has actual settled visible geometry.");
    end layout;

    procedure realize is
      lease : Guiyom.Display.Resource_Lease;
      sequence : Guiyom.Window_Surface_Observation_Sequence;
      observation : Guiyom.Window_Surface_Observation;
    begin
      drain;
      WTest.capture_recovery_snapshot_for_test(window, snapshot);
      display.acquire_resource_lease(window.get_handle, lease);
      Guiyom.Display.set_native_handle(lease, System'To_Address(16#1000#));
      Guiyom.Display.set_native_size(lease,
        Integer(snapshot.initial_client_size.width), Integer(snapshot.initial_client_size.height));
      Guiyom.Display.release(lease);
      window.set_visible(True); drain;
      WTest.set_realized_for_test(window, True);
      display.issue_surface_observation(window.get_handle, Guiyom.UNIT_SCALE, sequence);
      observation :=
        (sequence => sequence, logical_extent_available => True,
         logical_width => Interfaces.Integer_64(snapshot.initial_client_size.width),
         logical_height => Interfaces.Integer_64(snapshot.initial_client_size.height),
         physical_extent_available => True,
         physical_width => Interfaces.Integer_64(snapshot.initial_client_size.width),
         physical_height => Interfaces.Integer_64(snapshot.initial_client_size.height),
         presentation_available => True, others => <>);
      display.qualify_surface_observation(window.get_handle, observation);
      declare
        ev : aliased constant Guiyom.Events.Event :=
          (kind => Guiyom.Events.Window_Resize, source => Guiyom.Events.Native_Input,
           window_id => window.get_handle, resize => (observation => observation), others => <>);
      begin
        WTest.dispatch_event_for_test(window, ev.kind, ev'Access);
      end;
      layout; drain;
    end realize;

    procedure capture_tip is
      call : WTest.Active_Call;
      active : Boolean := False;
      control : Guiyom.Protocol.Window_Control.Control_Revision;
      publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
    begin
      drop(back); drop(pane);
      WTest.acquire_call_for_test(window, call); active := True;
      WTest.capture_menu_scope_for_test(call, view, pane, control, publication);
      active := False; WTest.release_call_for_test(call);
      back := WT.retain_child_for_test(pane.all, 2);
    exception when others =>
      if active then WTest.release_call_for_test(call); end if;
      raise;
    end capture_tip;

    function screen_rect (item : Guiyom.Widget.Widget_Access) return Guiyom.Rect is
      result : Guiyom.Rect := item.get_geometry;
      cursor : Guiyom.Widget.Widget_Access := item.get_parent;
      parent_rect : Guiyom.Rect;
    begin
      while cursor /= null and then cursor /= root loop
        parent_rect := cursor.get_geometry;
        result.x := result.x + parent_rect.x;
        result.y := result.y + parent_rect.y;
        cursor := cursor.get_parent;
      end loop;
      return result;
    end screen_rect;

    procedure pointer (pressed : Boolean; rect : Guiyom.Rect) is
      ev : aliased constant Guiyom.Events.Event :=
        (if pressed then
          (kind => Guiyom.Events.Mouse_Button_Press,
           button => (x => rect.x + rect.width / 2, y => rect.y + rect.height / 2,
                      which => Guiyom.Events.Left, others => <>), others => <>)
         else
          (kind => Guiyom.Events.Mouse_Button_Release,
           button => (x => rect.x + rect.width / 2, y => rect.y + rect.height / 2,
                      which => Guiyom.Events.Left, others => <>), others => <>));
    begin
      WTest.dispatch_event_for_test(window, ev.kind, ev'Access);
    end pointer;

    procedure make_chain (panes : Positive; leaf_action : Boolean) is
    begin
      model := Guiyom.Menus.create;
      if leaf_action then
        action := Guiyom.Actions.create("compact-leaf", execute'Access, state'Address);
        Guiyom.Menus.append_item(model.all, "Leaf", action); action := null;
      end if;
      for level in 2 .. panes loop
        next_model := Guiyom.Menus.create;
        Guiyom.Menus.append_submenu(next_model.all, "Branch", model);
        model := next_model; next_model := null;
      end loop;
    end make_chain;

    function empty_generation return Interfaces.Unsigned_64 is
      token : Guiyom.Widget.Lock_Token;
      call : WTest.Active_Call;
      active, locked : Boolean := False;
      value : Interfaces.Unsigned_64;
      valid : Boolean;
    begin
      WTest.acquire_call_for_test(window, call); active := True;
      root.acquire(token); locked := True;
      valid := WTest.empty_menu_focus_locked_for_test(call, pane, value);
      if not valid then
        raise Program_Error with "Inert compact pane did not converge to valid empty Focus";
      end if;
      locked := False; Guiyom.Widget.release(token);
      active := False; WTest.release_call_for_test(call);
      return value;
    exception when others =>
      if locked then locked := False; Guiyom.Widget.release(token); end if;
      if active then active := False; WTest.release_call_for_test(call); end if;
      raise;
    end empty_generation;

    procedure close_window is
    begin
      drop(back); drop(pane); drop(opening); drop(view); drop(root);
      if not window.is_null then Windows.destroy(window); end if;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
      Guiyom.Session.Tester.process_widget_gc_for_test(session);
      drain;
    end close_window;

    procedure cleanup is
    begin
      if cleanup_started then return; end if;
      cleanup_started := True;
      if initialized then
        close_window;
        if paused then
          paused := False;
          Guiyom.Display.Reference_Provider.resume_control_processing(display.all);
        end if;
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
      end if;
      Guiyom.Menus.destroy(model); Guiyom.Menus.destroy(next_model);
      Guiyom.Actions.release(action);
    end cleanup;
    -- Combined lifecycle cycles, using ordinary Session opportunities
    -- for reclamation; no direct maintenance/GC drain occurs inside the loop.
    -- Initial Reference realization retains the existing direct visual helper;
    -- subsequent transitions and retirement use ordinary Session opportunities.
    -- Peak fields below are sampled maxima, not transient owner high-water marks.
    procedure lifecycle_cycles is
      use type Ada.Real_Time.Time;
      baseline_bytes : Guiyom.Raster_Allocation_Byte_Count;
      started, destroyed_at, phase_started : Ada.Real_Time.Time;
      cycles : Natural := 0;
      destroy_total, destroy_max, retirement_total, retirement_max : Duration := 0.0;
      elapsed : Duration;
      peak_gc, peak_processing, peak_targeted, peak_terminal : Natural := 0;
      peak_outstanding, peak_reserved, peak_frames, peak_waiting : Natural := 0;
      peak_bytes : Guiyom.Raster_Allocation_Byte_Count := 0;
      procedure ordinary_progress is
      begin
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
        -- Reference native processing is deliberately paused by this fixture;
        -- execute its actual published commands, not lifecycle/GC internals.
        drain;
        -- The paused Reference task omits production native-owner reclamation.
        -- Mirror XCB/Wayland's command-wakeup tail as the sole native consumer;
        -- busy leases remain deferred. This is not Session Widget GC or purge.
        if display.has_deferred_resources then
          begin
            display.cleanup_deferred_resources;
          exception when primary : others =>
            -- Native destruction is fallible; do not retry an uncertain owner
            -- through outer fixture cleanup or tear its Runtime down beneath it.
            Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
              Ada.Exceptions.Exception_Information(primary));
            GNAT.OS_Lib.OS_Exit(1);
          end;
        end if;
      end ordinary_progress;
      procedure sample (cycle : Natural; terminal : out Boolean) is
        gc : Guiyom.Session.Tester.GC_Batch_Snapshot;
        outstanding, reserved, frames, waiting, targeted, destroys : Natural;
        native_deferred : constant Boolean := display.has_deferred_resources;
        budget : constant Guiyom.Raster_Allocation.Budget_Snapshot :=
          Guiyom.Display.Resource_Pool.Tester.raster_budget_snapshot_for_test(display.all);
      begin
        Guiyom.Session.Tester.capture_widget_gc_batch_for_test(session, gc);
        Guiyom.Session.Tester.blocking_credit_counts_for_test
          (session, outstanding, reserved, frames, waiting);
        targeted := Guiyom.Session.Tester.window_targeted_pending_count_for_test(session);
        destroys := Guiyom.Session.Tester.pending_terminal_destroy_count(session);
        peak_gc := Natural'Max(peak_gc, gc.pending_count);
        peak_processing := Natural'Max(peak_processing, gc.processing_count);
        peak_targeted := Natural'Max(peak_targeted, targeted);
        peak_terminal := Natural'Max(peak_terminal, destroys);
        peak_outstanding := Natural'Max(peak_outstanding, outstanding);
        peak_reserved := Natural'Max(peak_reserved, reserved);
        peak_frames := Natural'Max(peak_frames, frames);
        peak_waiting := Natural'Max(peak_waiting, waiting);
        peak_bytes := Guiyom.Raster_Allocation_Byte_Count'Max(peak_bytes, budget.reserved_bytes);
        if gc.faulted or else (budget.active and then budget.reserved_bytes > budget.capacity_bytes) then
          raise Program_Error with "Combined compact lifecycle GC/raster owner invariant failed";
        end if;
        terminal := window.is_null and then not native_deferred and then
          Guiyom.Session.Tester.z_order_window_count(session) = 0 and then
          gc.pending_count = 0 and then gc.processing_count = 0 and then
          gc.current_target = null and then not gc.drain_active and then
          targeted = 0 and then destroys = 0 and then
          outstanding = 0 and then reserved = 0 and then frames = 0 and then waiting = 0 and then
          not Guiyom.Session.Tester.maintenance_wakeup_is_pending_for_test(session) and then
          not Guiyom.Session.Tester.control_publication_is_pending_for_test(session);
        if terminal and then
          (not duration_probe or else cycle mod 100 = 0)
        then
          Ada.Text_IO.Put_Line("MENU_COMPACT_CYCLE cycle=" & Natural'Image(cycle) &
            " native_deferred=" & Boolean'Image(native_deferred) &
            " gc_pending=" & Natural'Image(gc.pending_count) &
            " gc_processing=" & Natural'Image(gc.processing_count) &
            " targeted=" & Natural'Image(targeted) & " terminal_destroy=" & Natural'Image(destroys) &
            " outstanding=" & Natural'Image(outstanding) & " reserved=" & Natural'Image(reserved) &
            " frames=" & Natural'Image(frames) & " waiting=" & Natural'Image(waiting) &
            " raster_bytes=" & Guiyom.Raster_Allocation_Byte_Count'Image(budget.reserved_bytes));
        end if;
      end sample;
      procedure settle_terminal (cycle : Natural) is
        deadline : constant Ada.Real_Time.Time :=
          Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span(2.0);
        done : Boolean;
      begin
        loop
          sample(cycle, done);
          exit when done;
          if Ada.Real_Time.Clock >= deadline then
            raise Program_Error with "Combined compact lifecycle backlog did not converge";
          end if;
          ordinary_progress;
        end loop;
      end settle_terminal;
      procedure settle_visible (stage : String) is
        deadline : constant Ada.Real_Time.Time :=
          Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span(2.0);
        ignored_terminal : Boolean;
      begin
        loop
          sample(0, ignored_terminal);
          exit when not WTest.is_layout_pending(window) and then not WTest.is_paint_pending(window);
          if Ada.Real_Time.Clock >= deadline then
            Ada.Text_IO.Put_Line("MENU_COMPACT_CYCLE_TIMEOUT stage=" & stage &
              " visible=" & Boolean'Image(window.is_visible) &
              " layout=" & Boolean'Image(WTest.is_layout_pending(window)) &
              " paint=" & Boolean'Image(WTest.is_paint_pending(window)) &
              " targeted=" & Natural'Image(
                Guiyom.Session.Tester.window_targeted_pending_count_for_test(session)) &
              " visual_scheduled=" & Boolean'Image(
                Guiyom.Session.Tester.window_visual_pending_for_test(session)));
            raise Program_Error with "Combined compact lifecycle visual work did not converge";
          end if;
          ordinary_progress;
        end loop;
        Clair.Test.Assertions.assert_true(reporter, window.is_visible,
          "Combined compact lifecycle has a settled visible presentation.");
      end settle_visible;
    begin
      settle_terminal(0);
      baseline_bytes := Guiyom.Display.Resource_Pool.Tester.raster_budget_snapshot_for_test
        (display.all).reserved_bytes;
      started := Ada.Real_Time.Clock;
      for cycle in 1 .. (if duration_probe then 100_000 else 8) loop
        state.count := 0;
        model := Guiyom.Menus.create;
        for row in 1 .. 32 loop
          action := Guiyom.Actions.create("compact-cycle", execute'Access, state'Address);
          Guiyom.Menus.append_item(model.all, "Cycle row" & Positive'Image(row), action);
          action := null;
        end loop;
        next_model := Guiyom.Menus.create;
        Guiyom.Menus.append_submenu(next_model.all, "Branch", model);
        model := next_model; next_model := null;
        window := create_measured_window(session'Unchecked_Access, model, (320, 240),
          overflow => Scroll_Overflow);
        Guiyom.Menus.destroy(model);
        root := WTest.retain_widget_for_test(window);
        view := WT.retain_child_for_test(root.all, 1);
        realize;
        Clair.Test.Assertions.assert_true(reporter,
          navigate(window, First_Item) and then navigate(window, Enter_Submenu),
          "Combined lifecycle opens the current child.");
        settle_visible("first_enter");
        window.set_visible(False); ordinary_progress;
        window.set_visible(True); settle_visible("show");
        Clair.Test.Assertions.assert_true(reporter, navigate(window, Leave_Submenu),
          "Combined lifecycle returns through Back after Hide/Show.");
        settle_visible("back");
        Clair.Test.Assertions.assert_true(reporter, navigate(window, Enter_Submenu),
          "Combined lifecycle opens a fresh child before destruction.");
        settle_visible("second_enter");
        drop(back); drop(pane); drop(opening); drop(view); drop(root);
        phase_started := Ada.Real_Time.Clock;
        begin
          window.destroy;
          if not window.is_null then
            raise Program_Error with "Combined lifecycle retained nonterminal Window owner";
          end if;
        exception when primary : others =>
          -- No uncertain retry or dependent Session teardown after this boundary.
          Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
            Ada.Exceptions.Exception_Information(primary));
          GNAT.OS_Lib.OS_Exit(1);
        end;
        destroyed_at := Ada.Real_Time.Clock;
        elapsed := Ada.Real_Time.To_Duration(destroyed_at - phase_started);
        destroy_total := destroy_total + elapsed;
        destroy_max := Duration'Max(destroy_max, elapsed);
        settle_terminal(cycle);
        elapsed := Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - destroyed_at);
        retirement_total := retirement_total + elapsed;
        retirement_max := Duration'Max(retirement_max, elapsed);
        Clair.Test.Assertions.assert_true(reporter,
          state.count = 0 and then
          Guiyom.Display.Resource_Pool.Tester.raster_budget_snapshot_for_test
            (display.all).reserved_bytes <= baseline_bytes,
          "Each combined lifecycle reaches its original resource baseline without forced GC.");
        cycles := cycle;
        exit when duration_probe and then
          Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - started) >= 300.0;
      end loop;
      elapsed := Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - started);
      if duration_probe and then elapsed < 300.0 then
        raise Program_Error with "Hierarchy cycle ceiling reached before declared duration";
      end if;
      Ada.Text_IO.Put_Line("MENU_COMPACT_DURATION cycles=" & Natural'Image(cycles) &
        " elapsed_s=" & Duration'Image(elapsed) &
        " duration_probe=" & Boolean'Image(duration_probe) &
        " destroy_mean_s=" & Duration'Image(destroy_total / cycles) &
        " destroy_max_s=" & Duration'Image(destroy_max) &
        " retirement_mean_s=" & Duration'Image(retirement_total / cycles) &
        " retirement_max_s=" & Duration'Image(retirement_max));
      Ada.Text_IO.Put_Line("MENU_COMPACT_CYCLE_SAMPLED_MAX cycles=" &
        Natural'Image(cycles) & " rows=32" &
        " gc_pending=" & Natural'Image(peak_gc) &
        " gc_processing=" & Natural'Image(peak_processing) &
        " targeted=" & Natural'Image(peak_targeted) &
        " terminal_destroy=" & Natural'Image(peak_terminal) &
        " outstanding=" & Natural'Image(peak_outstanding) &
        " reserved=" & Natural'Image(peak_reserved) &
        " frames=" & Natural'Image(peak_frames) &
        " waiting=" & Natural'Image(peak_waiting) &
        " raster_bytes=" & Guiyom.Raster_Allocation_Byte_Count'Image(peak_bytes));
    end lifecycle_cycles;
  begin
    state.window := window'Unchecked_Access;
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
    display := Guiyom.Session.Widget_Bridge.get_display(session);
    Guiyom.Display.Reference_Provider.set_non_activating_auxiliary_creation_supported(display.all, True);
    Guiyom.Display.Reference_Provider.set_resizable_control_supported(display.all, True);
    Clair.Test.Assertions.assert_true(reporter,
      display.get_native_window_capabilities.resizable_control,
      "Compact fixture positively supports fixed-size native control.");
    Guiyom.Display.Reference_Provider.pause_control_processing(display.all); paused := True;
    drain;
    if duration_probe then
      lifecycle_cycles;
      cleanup;
      return;
    end if;
    make_chain(16, True);
    window := create_measured_window(session'Unchecked_Access, model, (320, 240),
      overflow => Scroll_Overflow);
    Guiyom.Menus.destroy(model);
    root := WTest.retain_widget_for_test(window);
    view := WT.retain_child_for_test(root.all, 1);
    realize;
    capture_tip;
    Clair.Test.Assertions.assert_true(reporter,
      pane = view and then back.is_visible and then not back.is_focusable and then
      not back.is_enabled,
      "Compact root reserves visible nonfocusable Back chrome.");
    declare rect : constant Guiyom.Rect := screen_rect(back); begin
      pointer(True, rect); pointer(False, rect); layout;
    end;
    Clair.Test.Assertions.assert_true(reporter,
      WTest.popup_chain_depth_for_test(window) = 0 and then state.count = 0,
      "Root Back does not dismiss or execute a semantic Action.");
    Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
      "Compact root selects its actual opening row.");
    declare
      area : Guiyom.Widget.Widget_Access := WT.retain_child_for_test(view.all, 1);
      viewport, column : Guiyom.Widget.Widget_Access := null;
    begin
      viewport := WT.retain_child_for_test(area.all, 1);
      column := WT.retain_child_for_test(viewport.all, 1);
      opening := WT.retain_child_for_test(column.all, 1);
      drop(column); drop(viewport); drop(area);
    exception when others => drop(column); drop(viewport); drop(area); raise;
    end;
    declare
      use type Guiyom.Widget.Window.Presentation.Overlay_Id;
      invalidations, measures, arrangements, draws, observations : aliased Natural := 0;
      candidate : Guiyom.Widget.Widget_Access := null;
      id : Guiyom.Widget.Window.Presentation.Overlay_Id;
      before_refs : Natural;
      attempted_cleanup : Boolean := False;
      procedure retire_candidate is
      begin
        if attempted_cleanup then return; end if;
        attempted_cleanup := True;
        Guiyom.Widget.destroy(candidate);
        if candidate /= null then raise Program_Error with "Rejected overlay cleanup remained pending"; end if;
      end retire_candidate;
    begin
      candidate := WT.create_theme_activity_probe
        (invalidations'Unchecked_Access, measures'Unchecked_Access,
         arrangements'Unchecked_Access, draws'Unchecked_Access, observations'Unchecked_Access);
      candidate.set_visible(True);
      before_refs := WT.active_reference_count_for_test(candidate.all);
      WTest.set_next_overlay_id_for_test(window, 500);
      id := Guiyom.Widget.Window.Presentation.add_overlay(window, candidate, 0, 0);
      Clair.Test.Assertions.assert_true(reporter,
        id = Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID and then
        candidate.get_parent = null and then
        WT.active_reference_count_for_test(candidate.all) = before_refs and then
        WTest.overlay_count_for_test(window) = 0 and then
        invalidations = 0 and then measures = 0 and then arrangements = 0 and then
        draws = 0 and then observations = 0,
        "Compact rejects unrelated overlay before transfer or candidate callbacks.");
      retire_candidate;
    exception when others => retire_candidate; raise;
    end;
    opening.set_tooltip_text("Not an independent compact presentation");
    declare
      rect : constant Guiyom.Rect := screen_rect(opening);
      ev : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Motion,
         motion => (x => rect.x + rect.width / 2, y => rect.y + rect.height / 2),
         others => <>);
    begin
      WTest.dispatch_event_for_test(window, ev.kind, ev'Access);
      WTest.reconcile_tooltip_for_test(window);
      opening.set_tooltip_text("Changed before delayed reconciliation");
      WTest.reconcile_tooltip_for_test(window);
      Clair.Test.Assertions.assert_true(reporter,
        Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(opening).is_hovered and then
        not WTest.tooltip_active_for_test(window) and then
        WTest.tooltip_view_address_for_test(window) = System.NULL_ADDRESS and then
        WTest.overlay_count_for_test(window) = 0,
        "Real compact hover and delayed Tooltip reconciliation allocate no unrelated overlay.");
    end;
    Clair.Test.Assertions.assert_true(reporter, navigate(window, Enter_Submenu),
      "Compact Enter uses the existing popup chain.");
    layout; capture_tip;
    declare use type Guiyom.Widget.Window.Presentation.Overlay_Id; begin
      Clair.Test.Assertions.assert_true(reporter,
        WTest.popup_overlay_id_for_test(window) = 500,
        "Rejected unrelated overlay and Tooltip did not consume an overlay identity.");
    end;

    Clair.Test.Assertions.assert_true(reporter,
      pane /= view and then back.is_visible and then not back.is_focusable and then
      pane.get_geometry.width = view.get_geometry.width and then
      pane.get_geometry.height = view.get_geometry.height,
      "Compact child reuses the finite parent allocation, not an adjacent cascade.");
    declare
      use type Guiyom.Widget.Window.Presentation.Overlay_Id;
      candidate, area, viewport, column, child_row : Guiyom.Widget.Widget_Access := null;
      ordinary_model : Guiyom.Menus.Menu_Model_Access := null;
      finalized : aliased Natural := 0;
      prior_id : constant Guiyom.Widget.Window.Presentation.Overlay_Id :=
        WTest.popup_overlay_id_for_test(window);
      cleanup_started, candidate_cleanup_attempted : Boolean := False;
      procedure settle_candidates is
      begin
        if cleanup_started then return; end if;
        cleanup_started := True;
        drop(child_row); drop(column); drop(viewport); drop(area);
        if not candidate_cleanup_attempted then
          candidate_cleanup_attempted := True;
          Guiyom.Widget.destroy(candidate);
        end if;
        if candidate /= null then raise Program_Error with "Rejected popup cleanup remained pending"; end if;
        Guiyom.Menus.destroy(ordinary_model);
      end settle_candidates;
    begin
      area := WT.retain_child_for_test(pane.all, 1);
      viewport := WT.retain_child_for_test(area.all, 1);
      column := WT.retain_child_for_test(viewport.all, 1);
      child_row := WT.retain_child_for_test(column.all, 1);
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Candidate rejection fixture selects a valid opening row in the current pane.");
      layout;
      for kind in 1 .. 2 loop
        candidate_cleanup_attempted := False;
        if kind = 1 then
          candidate := WT.create_probe(finalized'Unchecked_Access);
        else
          ordinary_model := Guiyom.Menus.create;
          candidate := Guiyom.Widget.Widget_Access(Guiyom.Widget.Menu_View.create(ordinary_model));
          Guiyom.Menus.destroy(ordinary_model);
        end if;
        candidate.set_visible(True);
        candidate.set_size_policy(Guiyom.fixed_size(20, 20));
        declare rejected : Boolean := False; begin
          begin
            Guiyom.Widget.Window.Presentation.show_child_popup
              (window, pane, candidate, 0, 0, opening_row => child_row);
          exception when Guiyom.Widget.Window.Presentation.Popup_Not_Admitted =>
            rejected := True;
          end;
          Clair.Test.Assertions.assert_true(reporter,
            rejected and then candidate.get_parent = null and then
            WTest.popup_chain_depth_for_test(window) = 1 and then
            WTest.popup_overlay_id_for_test(window) = prior_id and then
            child_row.is_focused and then state.count = 0,
            "Compact candidate kind rejection preserves current pane and returns detached ownership.");
        end;
        candidate_cleanup_attempted := True;
        Guiyom.Widget.destroy(candidate);
        if candidate /= null then raise Program_Error with "Rejected candidate did not retire"; end if;
      end loop;
      Clair.Test.Assertions.assert_true(reporter, finalized = 1,
        "Rejected ordinary Widget candidate is finalized exactly once by its caller.");
      settle_candidates;
    exception when others => settle_candidates; raise;
    end;
    declare rect : constant Guiyom.Rect := screen_rect(back); begin
      pointer(True, rect); pointer(False, rect); layout;
    end;
    Clair.Test.Assertions.assert_true(reporter,
      WTest.popup_chain_depth_for_test(window) = 0 and then opening.is_focused and then
      state.count = 0,
      "Pointer Back restores the exact opening row without semantic Action.");
    Clair.Test.Assertions.assert_true(reporter, navigate(window, Enter_Submenu),
      "Fresh compact child reopens after pointer Back.");
    layout; capture_tip;
    declare
      rect : constant Guiyom.Rect := screen_rect(back);
      allocation : constant Guiyom.Rect := pane.get_geometry;
    begin
      pointer(True, rect);
      Clair.Test.Assertions.assert_true(reporter,
        Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(back).is_pressed,
        "Back dirty-layout fixture first admits a real held press.");
      -- Palette changes are paint-only. Change a real sizing input while
      -- preserving the exact currently admitted client allocation instead.
      pane.set_size_policy(Guiyom.fixed_size
        (Guiyom.Extent(allocation.width), Guiyom.Extent(allocation.height)));
      Clair.Test.Assertions.assert_true(reporter,
        WTest.is_layout_pending(window) and then
        WTest.popup_chain_depth_for_test(window) = 1,
        "Same-allocation sizing policy dirties layout without retiring the compact pane.");
      pointer(False, rect);
      layout;
      Clair.Test.Assertions.assert_true(reporter,
        WTest.popup_chain_depth_for_test(window) = 1 and then state.count = 0,
        "Back release after layout invalidation cannot close the current suffix.");
    end;
    -- A distinct ABA: the pressed pane survives underneath a grandchild.
    Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
      "Retained Back ABA selects the current child's submenu row.");
    layout;
    declare
      rect : constant Guiyom.Rect := screen_rect(back);
      returned : Guiyom.Widget.Widget_Access := null;
      call : WTest.Active_Call;
      active : Boolean := False;
      control : Guiyom.Protocol.Window_Control.Control_Revision;
      publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
    begin
      pointer(True, rect);
      Clair.Test.Assertions.assert_true(reporter,
        Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(back).is_pressed,
        "Retained-pane ABA starts with an admitted Back press.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Enter_Submenu),
        "Retained-pane ABA publishes a grandchild without destroying its parent.");
      layout;
      Clair.Test.Assertions.assert_true(reporter,
        pane.get_parent = root and then back.get_parent = pane and then
        WTest.popup_chain_depth_for_test(window) = 2,
        "Pressed ancestor Back remains storage-owned while its pane is suppressed.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Leave_Submenu),
        "Retained-pane ABA returns from the grandchild.");
      layout;
      WTest.acquire_call_for_test(window, call); active := True;
      WTest.capture_menu_scope_for_test(call, view, returned, control, publication);
      active := False; WTest.release_call_for_test(call);
      Clair.Test.Assertions.assert_true(reporter,
        returned = pane and then back.get_parent = pane,
        "Return republishes the exact retained parent and Back identities.");
      drop(returned);
      pointer(False, rect); layout;
      Clair.Test.Assertions.assert_true(reporter,
        WTest.popup_chain_depth_for_test(window) = 1 and then state.count = 0,
        "Old Back release cannot close the same retained pane under a new publication.");
    exception when others =>
      if active then active := False; WTest.release_call_for_test(call); end if;
      drop(returned); raise;
    end;
    declare rect : constant Guiyom.Rect := screen_rect(back); begin
      pointer(True, rect);
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Leave_Submenu),
        "Held Back fixture retires its original pane.");
      layout;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Enter_Submenu),
        "Held Back fixture publishes a replacement child.");
      layout;
      pointer(False, rect); layout;
    end;
    Clair.Test.Assertions.assert_true(reporter,
      WTest.popup_chain_depth_for_test(window) = 1 and then state.count = 0,
      "Old Back release cannot close a newly published child at the same coordinates.");
    drop(back); drop(pane);
    for depth in 2 .. 15 loop
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item) and then
        navigate(window, Enter_Submenu), "All admitted compact hierarchy branches are reachable.");
      layout;
      Clair.Test.Assertions.assert_equal_natural(reporter, depth,
        WTest.popup_chain_depth_for_test(window), "Compact depth counts root plus existing overlay slots.");
    end loop;
    Clair.Test.Assertions.assert_true(reporter,
      navigate(window, First_Item) and then navigate(window, Activate_Current) and then
      state.count = 1 and then state.hidden_before_action and then not window.is_visible,
      "Deepest admitted compact Action executes once after Hide.");
    close_window;
    -- Sparse root must reserve enough fixed chrome for a later oversized row.
    declare
      text : String(1 .. 1_224) := [others => 'W'];
    begin
      for index in 201 .. text'Last loop
        if (index - 201) mod 16 = 0 then text(index) := Character'Val(10);
        else text(index) := 'x'; end if;
      end loop;
      model := Guiyom.Menus.create;
      action := Guiyom.Actions.create("oversized-leaf", execute'Access, state'Address);
      Guiyom.Menus.append_item(model.all, text, action); action := null;
      next_model := Guiyom.Menus.create;
      Guiyom.Menus.append_submenu(next_model.all, "Branch", model);
      model := next_model; next_model := null;
    end;
    state.count := 0;
    window := create_measured_window(session'Unchecked_Access, model, (320, 240),
      overflow => Scroll_Overflow);
    Guiyom.Menus.destroy(model);
    root := WTest.retain_widget_for_test(window);
    view := WT.retain_child_for_test(root.all, 1);
    realize;
    capture_tip;
    Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
      "Sparse compact root positively focuses its actual opening row before Enter.");
    declare
      entered : Boolean;
      area, viewport, column, row : Guiyom.Widget.Widget_Access := null;
      procedure geometry (name : String; item : Guiyom.Widget.Widget_Access) is
        rect : constant Guiyom.Rect := item.get_geometry;
        measured : constant Guiyom.Measure_Result := item.get_measure_result;
      begin
        Ada.Text_IO.Put_Line("COMPACT_OVERSIZED " & name &
          " xy=" & Guiyom.Coord'Image(rect.x) & "," & Guiyom.Coord'Image(rect.y) &
          " size=" & Guiyom.Coord'Image(rect.width) & "," & Guiyom.Coord'Image(rect.height) &
          " min=" & Guiyom.Extent'Image(measured.minimum.width) & "," &
          Guiyom.Extent'Image(measured.minimum.height) & " pref=" &
          Guiyom.Extent'Image(measured.preferred.width) & "," &
          Guiyom.Extent'Image(measured.preferred.height));
      end geometry;
    begin
      area := WT.retain_child_for_test(view.all, 1);
      viewport := WT.retain_child_for_test(area.all, 1);
      column := WT.retain_child_for_test(viewport.all, 1);
      row := WT.retain_child_for_test(column.all, 1);
      geometry("view", view); geometry("Back", back); geometry("Area", area);
      geometry("viewport", viewport); geometry("opening", row);
      Ada.Text_IO.Put_Line("COMPACT_OVERSIZED before focused=" & Boolean'Image(row.is_focused) &
        " pending=" & Boolean'Image(WTest.is_layout_pending(window)) &
        " client=" & Guiyom.Extent'Image(snapshot.initial_client_size.width) & "," &
        Guiyom.Extent'Image(snapshot.initial_client_size.height));
      entered := navigate(window, Enter_Submenu);
      Ada.Text_IO.Put_Line("COMPACT_OVERSIZED entered=" & Boolean'Image(entered) &
        " depth=" & Natural'Image(WTest.popup_chain_depth_for_test(window)) &
        " visible=" & Boolean'Image(window.is_visible) &
        " pending=" & Boolean'Image(WTest.is_layout_pending(window)) &
        " actions=" & Natural'Image(state.count));
      drop(row); drop(column); drop(viewport); drop(area);
      Clair.Test.Assertions.assert_true(reporter, entered,
        "Sparse compact root admits its oversized child using reserved Back/control floor.");
    exception when others => drop(row); drop(column); drop(viewport); drop(area); raise;
    end;
    layout; capture_tip;
    declare
      area, viewport, column, row : Guiyom.Widget.Widget_Access := null;
      h, v : Guiyom.Widget.Scroll.Context_Access;
      back_rect : constant Guiyom.Rect := screen_rect(back);
      steps : Natural := 0;
      procedure release_rows is
      begin
        drop(row); drop(column); drop(viewport); drop(area);
      end release_rows;
    begin
      area := WT.retain_child_for_test(pane.all, 1);
      viewport := WT.retain_child_for_test(area.all, 1);
      column := WT.retain_child_for_test(viewport.all, 1);
      row := WT.retain_child_for_test(column.all, 1);
      h := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).get_horizontal_scroll_context;
      v := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).get_vertical_scroll_context;
      Clair.Test.Assertions.assert_true(reporter,
        navigate(window, First_Item), "Oversized Action receives the ordinary semantic focus.");
      layout;
      Clair.Test.Assertions.assert_true(reporter,
        row.is_focused and then viewport.get_geometry.width > 0 and then
        viewport.get_geometry.height > 0 and then
        row.get_geometry.width > viewport.get_geometry.width and then
        row.get_geometry.height > viewport.get_geometry.height and then
        pane.get_geometry = view.get_geometry,
        "Child keeps real oversized row geometry inside the inherited finite compact allocation.");
      loop
        exit when not navigate(window, Scroll_Page_Down);
        steps := steps + 1; layout;
        if steps > 128 then raise Program_Error with "Compact vertical page bound exceeded"; end if;
      end loop;
      Clair.Test.Assertions.assert_true(reporter,
        steps > 0 and then v.get_offset = v.get_max_offset and then v.get_offset > 0 and then
        not navigate(window, Scroll_Page_Down) and then row.is_focused and then state.count = 0,
        "Vertical pages reach the multiline trailing edge then clamp without changing Action focus.");
      steps := 0;
      loop
        exit when not navigate(window, Scroll_Page_Right);
        steps := steps + 1; layout;
        if steps > 128 then raise Program_Error with "Compact horizontal page bound exceeded"; end if;
      end loop;
      Clair.Test.Assertions.assert_true(reporter,
        steps > 0 and then h.get_offset = h.get_max_offset and then h.get_offset > 0 and then
        not navigate(window, Scroll_Page_Right) and then row.is_focused and then state.count = 0 and then
        screen_rect(back) = back_rect,
        "Horizontal pages reach the long-line trailing edge while Back chrome remains fixed.");
      layout;
      Clair.Test.Assertions.assert_true(reporter,
        h.get_offset = h.get_max_offset and then v.get_offset = v.get_max_offset,
        "Ordinary visual settlement does not snap the oversized selected row back.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Explicit Home issues a fresh reveal for the same oversized Action.");
      layout;
      Clair.Test.Assertions.assert_true(reporter,
        h.get_offset = 0 and then v.get_offset = 0 and then row.is_focused and then state.count = 0,
        "Explicit Home restores both leading edges without activation.");
      Clair.Test.Assertions.assert_true(reporter,
        navigate(window, Scroll_Page_Down),
        "Oversized fixture moves vertically away from Home before pointer Back.");
      layout;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Scroll_Page_Right),
        "Oversized fixture moves horizontally before its pointer Back control.");
      layout;
      pointer(True, back_rect); pointer(False, back_rect); layout;
      Clair.Test.Assertions.assert_true(reporter,
        WTest.popup_chain_depth_for_test(window) = 0 and then state.count = 0,
        "Fixed pointer Back remains accessible while selected content is scrolled on both axes.");
      release_rows;
    exception when others => release_rows; raise;
    end;
    -- Chrome is private composition, not a second freely mutable model.
    -- Exercise its explicit access contract, restoring valid state between
    -- cases; paint-only changes need not autonomously schedule a Hide.
    for mode in 1 .. 4 loop
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Enter_Submenu),
        "Back policy fixture opens a fresh valid compact child.");
      layout; capture_tip;
      begin
        case mode is
          when 1 => back.set_visible(False);
          when 2 => back.set_enabled(False);
          when 3 => back.set_focusable(True);
          when 4 => back.set_hit_test_enabled(False);
        end case;
      exception when error : Program_Error =>
        -- A layout-invalidating setter may reach the composition guard after
        -- committing its field; recognize only that exact contract failure.
        if Ada.Exceptions.Exception_Message(error) /=
          "Menu_View: mandatory compact Back policy changed"
        then raise; end if;
      end;
      Clair.Test.Assertions.assert_true(reporter,
        (case mode is
           when 1 => not back.is_visible,
           when 2 => not back.is_enabled,
           when 3 => back.is_focusable,
           when 4 => not back.is_hit_test_enabled),
        "Malformed Back fixture changed the actual field before qualified access.");
      declare rejected : Boolean := False; begin
        begin
          pane.measure
            ((horizontal => (0, Guiyom.unbounded_limit),
              vertical => (0, Guiyom.unbounded_limit)));
        exception when error : Program_Error =>
          rejected := Ada.Exceptions.Exception_Message(error) =
            "Menu_View: mandatory compact Back policy changed";
        end;
        Clair.Test.Assertions.assert_true(reporter, rejected and then state.count = 0,
          "Malformed private Back policy is rejected by exact composition access.");
      end;
      case mode is
        when 1 => back.set_visible(True);
        when 2 => back.set_enabled(True);
        when 3 => back.set_focusable(False);
        when 4 => back.set_hit_test_enabled(True);
      end case;
      layout;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Leave_Submenu),
        "Restored valid Back policy leaves the ordinary chain usable.");
      layout;
    end loop;
    Clair.Test.Assertions.assert_true(reporter, navigate(window, Enter_Submenu),
      "Zero Back geometry fixture begins with a freshly admitted child.");
    layout; capture_tip;
    back.set_size_policy(Guiyom.fixed_size(0, 0));
    layout;
    Clair.Test.Assertions.assert_true(reporter,
      WTest.popup_chain_depth_for_test(window) = 0 and then state.count = 0,
      "Unrepresentable zero Back geometry retires only the invalid child suffix.");
    capture_tip;
    Clair.Test.Assertions.assert_true(reporter, pane = view and then back.get_geometry.height > 0,
      "Parent Back remains positive after child geometry rejection.");
    back.set_size_policy(Guiyom.fixed_size(0, 0));
    for pass in 1 .. 8 loop
      WTest.dispatch_visual_for_test(window);
      exit when not WTest.is_layout_pending(window);
    end loop;
    Clair.Test.Assertions.assert_true(reporter,
      not window.is_visible and then state.count = 0,
      "Zero Back geometry in the root rejects current presentation rather than stranding navigation.");
    close_window;
    for inert in 0 .. 1 loop
      model := Guiyom.Menus.create;
      if inert = 1 then
        action := Guiyom.Actions.create("disabled-leaf", execute'Access, state'Address);
        Guiyom.Actions.set_enabled(action.all, False);
        Guiyom.Menus.append_item(model.all, "Disabled", action); action := null;
      end if;
      next_model := Guiyom.Menus.create;
      Guiyom.Menus.append_submenu(next_model.all, "Inert child", model);
      model := next_model; next_model := null;
      window := create_measured_window(session'Unchecked_Access, model, (320, 240),
        overflow => Scroll_Overflow);
      Guiyom.Menus.destroy(model);
      root := WTest.retain_widget_for_test(window);
      view := WT.retain_child_for_test(root.all, 1);
      realize;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Inert child fixture starts with an eligible root opening row.");
      declare
        area : Guiyom.Widget.Widget_Access := WT.retain_child_for_test(view.all, 1);
        viewport, column : Guiyom.Widget.Widget_Access := null;
      begin
        viewport := WT.retain_child_for_test(area.all, 1);
        column := WT.retain_child_for_test(viewport.all, 1);
        opening := WT.retain_child_for_test(column.all, 1);
        drop(column); drop(viewport); drop(area);
      exception when others => drop(column); drop(viewport); drop(area); raise;
      end;
      Clair.Test.Assertions.assert_true(reporter, opening.is_focused and then
        navigate(window, Enter_Submenu),
        "Empty or all-disabled child still admits Back-accessible navigation.");
      layout; capture_tip;
      declare
        generation : Interfaces.Unsigned_64;

      begin
        generation := empty_generation;
        Clair.Test.Assertions.assert_true(reporter,
          not opening.is_focused and then not navigate(window, Activate_Current) and then
          state.count = 0 and then back.is_visible and then back.is_enabled,
          "Inert child retires obsolete ancestor focus but retains pointer Back.");
        pane.repaint; WTest.dispatch_visual_for_test(window);
        Clair.Test.Assertions.assert_true(reporter,
          empty_generation = generation and then not WTest.is_layout_pending(window),
          "Another visual opportunity preserves valid empty Focus generation without a repair loop.");
      end;
      declare rect : constant Guiyom.Rect := screen_rect(back); begin
        Ada.Text_IO.Put_Line("COMPACT_INERT before kind=" & Integer'Image(inert) &
          " depth=" & Natural'Image(WTest.popup_chain_depth_for_test(window)) &
          " opening_focused=" & Boolean'Image(opening.is_focused) &
          " Back_xywh=" & Guiyom.Coord'Image(rect.x) & "," & Guiyom.Coord'Image(rect.y) & "," &
          Guiyom.Coord'Image(rect.width) & "," & Guiyom.Coord'Image(rect.height) &
          " pending=" & Boolean'Image(WTest.is_layout_pending(window)));
        pointer(True, rect);
        Ada.Text_IO.Put_Line("COMPACT_INERT pressed kind=" & Integer'Image(inert) &
          " held=" & Boolean'Image(
            Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(back).is_pressed));
        pointer(False, rect); layout;
      end;
      Ada.Text_IO.Put_Line("COMPACT_INERT after kind=" & Integer'Image(inert) &
        " depth=" & Natural'Image(WTest.popup_chain_depth_for_test(window)) &
        " opening_focused=" & Boolean'Image(opening.is_focused) &
        " opening_parented=" & Boolean'Image(opening.get_parent /= null) &
        " actions=" & Natural'Image(state.count) &
        " visible=" & Boolean'Image(window.is_visible) &
        " pending=" & Boolean'Image(WTest.is_layout_pending(window)));
      Clair.Test.Assertions.assert_true(reporter,
        WTest.popup_chain_depth_for_test(window) = 0 and then opening.is_focused and then state.count = 0,
        "Pointer Back from an inert child restores the exact opening row.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Enter_Submenu),
        "Empty receipt ABA fixture publishes another valid inert child.");
      layout; capture_tip;
      declare
        original_generation : constant Interfaces.Unsigned_64 := empty_generation;
        newer_generation : Interfaces.Unsigned_64;
        rect : constant Guiyom.Rect := screen_rect(back);
      begin
        -- Public Focus accepts this retained same-Window target. No visual
        -- delivery intervenes: this is a real focus -> empty generation ABA,
        -- not the compact owner's later convergence clearing an ancestor.
        window.request_widget_focus(opening);
        Clair.Test.Assertions.assert_true(reporter, opening.is_focused,
          "Empty receipt ABA positively admits an intervening public Focus target.");
        window.request_widget_focus(null);
        newer_generation := empty_generation;
        Clair.Test.Assertions.assert_true(reporter,
          newer_generation > original_generation and then not opening.is_focused,
          "Public clear produces a newer valid empty Focus generation.");
        pointer(True, rect); pointer(False, rect); layout;
        capture_tip;
        Clair.Test.Assertions.assert_true(reporter,
          WTest.popup_chain_depth_for_test(window) = 0 and then pane = view and then
          not opening.is_focused and then empty_generation = newer_generation and then state.count = 0,
          "Back closes the inert child without stealing a newer external empty Focus generation.");
      end;
      close_window;
    end loop;
    for reentry in 1 .. 2 loop
      state.focus_count := 0; state.count := 0;
      state.mode := (if reentry = 1 then Count_Only else Reopen);
      model := Guiyom.Menus.create;
      for index in 1 .. 64 loop
        action := Guiyom.Actions.create("focus-child", execute'Access, state'Address);
        Guiyom.Menus.append_item(model.all, "Row" & Positive'Image(index), action);
        action := null;
      end loop;
      next_model := Guiyom.Menus.create;
      Guiyom.Menus.append_submenu(next_model.all, "Focus child", model);
      model := next_model; next_model := null;
      window := create_measured_window(session'Unchecked_Access, model, (320, 240),
        overflow => Scroll_Overflow);
      Guiyom.Menus.destroy(model);
      root := WTest.retain_widget_for_test(window);
      view := WT.retain_child_for_test(root.all, 1);
      realize;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Compact reentry fixture begins with actual root focus.");
      declare
        area, viewport, column, first, last : Guiyom.Widget.Widget_Access := null;
        first_rect, viewport_rect : Guiyom.Rect;
        publication : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
        procedure release_rows is
        begin
          state.focus_a := null; state.focus_b := null;
          drop(last); drop(first); drop(column); drop(viewport); drop(area);
        end release_rows;
      begin
        area := WT.retain_child_for_test(view.all, 1);
        viewport := WT.retain_child_for_test(area.all, 1);
        column := WT.retain_child_for_test(viewport.all, 1);
        opening := WT.retain_child_for_test(column.all, 1);
        drop(column); drop(viewport); drop(area);
        Ada.Text_IO.Put_Line("COMPACT_FOCUS before_enter mode=" & Integer'Image(reentry));
        Clair.Test.Assertions.assert_true(reporter, opening.is_focused and then
          navigate(window, Enter_Submenu),
          "Compact child publication precedes first visual focus convergence.");
        Ada.Text_IO.Put_Line("COMPACT_FOCUS entered mode=" & Integer'Image(reentry) &
          " depth=" & Natural'Image(WTest.popup_chain_depth_for_test(window)));
        -- The strict root is not itself an overlay-chain node. Its first popup
        -- is owned by the opening row; lookup must use that actual authority.
        -- No visual opportunity between publication and listener attachment.
        Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
          (window, opening, pane, publication);
        Clair.Test.Assertions.assert_true(reporter,
          publication.is_current_owner and then pane /= null,
          "Pre-pump focus fixture retains the exact popup owned by its opening row.");
        area := WT.retain_child_for_test(pane.all, 1);
        viewport := WT.retain_child_for_test(area.all, 1);
        column := WT.retain_child_for_test(viewport.all, 1);
        first := WT.retain_child_for_test(column.all, 1);
        last := WT.retain_child_for_test(column.all, 64);
        Clair.Test.Assertions.assert_true(reporter,
          not first.is_focused and then state.focus_count = 0 and then
          WTest.popup_chain_depth_for_test(window) = 1,
          "Listener is installed before the actual deferred child Focus_In.");
        state.focus_a := opening; state.focus_b := last;
        first.add_listener(Guiyom.Events.Focus_In, compact_focus_reentry'Access, state'Address);
        layout;
        Clair.Test.Assertions.assert_true(reporter, state.focus_count = 1 and then state.count = 0,
          "Actual compact first-focus callback executes once without Action.");
        if reentry = 1 then
          declare
            use type Ada.Real_Time.Time;
            call : WTest.Active_Call;
            active : Boolean := False;
            paint_pending : Boolean;
            opportunities : Natural := 0;
            control : constant Guiyom.Protocol.Window_Control.Control_Revision :=
              WTest.control_revision_for_test(window);
            deadline : constant Ada.Real_Time.Time :=
              Ada.Real_Time.Clock + Ada.Real_Time.Seconds(2);
            function contained return Boolean is
            begin
              first_rect := screen_rect(last);
              viewport_rect := screen_rect(viewport);
              return first_rect.y >= viewport_rect.y and then
                first_rect.y + first_rect.height <= viewport_rect.y + viewport_rect.height;
            end contained;
            procedure diagnose (stage : String) is
              visible_row : constant Boolean := contained;
            begin
              WTest.acquire_call_for_test(window, call); active := True;
              paint_pending := WTest.is_paint_pending_with_call_for_test(call);
              active := False; WTest.release_call_for_test(call);
              Ada.Text_IO.Put_Line("COMPACT_FOCUS " & stage &
                " last_focused=" & Boolean'Image(last.is_focused) &
                " depth=" & Natural'Image(WTest.popup_chain_depth_for_test(window)) &
                " row_yh=" & Guiyom.Coord'Image(first_rect.y) & "," &
                Guiyom.Coord'Image(first_rect.height) &
                " viewport_yh=" & Guiyom.Coord'Image(viewport_rect.y) & "," &
                Guiyom.Coord'Image(viewport_rect.height) &
                " contained=" & Boolean'Image(visible_row) &
                " layout_pending=" & Boolean'Image(WTest.is_layout_pending(window)) &
                " paint_pending=" & Boolean'Image(paint_pending) &
                " opportunities=" & Natural'Image(opportunities));
            end diagnose;
          begin
            diagnose("after_first_layout");
            -- A callback can publish a newer paint/reveal opportunity without
            -- dirtying layout. Settle through normal owner delivery, never a
            -- direct Focus/offset/reveal repair by the fixture.
            while last.is_focused and then
              WTest.popup_chain_depth_for_test(window) = 1 and then
              WTest.control_revision_for_test(window) = control and then
              not contained and then Ada.Real_Time.Clock < deadline
            loop
              WTest.acquire_call_for_test(window, call); active := True;
              paint_pending := WTest.is_paint_pending_with_call_for_test(call);
              active := False; WTest.release_call_for_test(call);
              exit when not paint_pending and then not WTest.is_layout_pending(window);
              WTest.dispatch_visual_for_test(window);
              Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
              opportunities := opportunities + 1;
            end loop;
            diagnose("after_visual_convergence");
          exception when others =>
            if active then active := False; WTest.release_call_for_test(call); end if;
            raise;
          end;
          first_rect := screen_rect(last);
          viewport_rect := screen_rect(viewport);
          Clair.Test.Assertions.assert_true(reporter,
            WTest.popup_chain_depth_for_test(window) = 1 and then last.is_focused and then
            first_rect.y >= viewport_rect.y and then
            first_rect.y + first_rect.height <= viewport_rect.y + viewport_rect.height,
            "Newer Focus_In-selected Last survives old convergence and receives current reveal.");
        else
          declare
            use type Ada.Real_Time.Time;
            call : WTest.Active_Call;
            active, paint_pending : Boolean := False;
            opportunities : Natural := 0;
            control : constant Guiyom.Protocol.Window_Control.Control_Revision :=
              WTest.control_revision_for_test(window);
            deadline : constant Ada.Real_Time.Time :=
              Ada.Real_Time.Clock + Ada.Real_Time.Seconds(2);
            procedure observe (stage : String) is
            begin
              WTest.acquire_call_for_test(window, call); active := True;
              paint_pending := WTest.is_paint_pending_with_call_for_test(call);
              active := False; WTest.release_call_for_test(call);
              Ada.Text_IO.Put_Line("COMPACT_FOCUS " & stage &
                " control=" & Guiyom.Protocol.Window_Control.Control_Revision'Image(
                  WTest.control_revision_for_test(window)) &
                " depth=" & Natural'Image(WTest.popup_chain_depth_for_test(window)) &
                " opening_focused=" & Boolean'Image(opening.is_focused) &
                " visible=" & Boolean'Image(window.is_visible) &
                " layout_pending=" & Boolean'Image(WTest.is_layout_pending(window)) &
                " paint_pending=" & Boolean'Image(paint_pending) &
                " control_pending=" & Boolean'Image(
                  Guiyom.Session.Tester.control_publication_is_pending_for_test(session)) &
                " opportunities=" & Natural'Image(opportunities));
            end observe;
          begin
            observe("reopened_after_layout");
            while window.is_visible and then
              WTest.control_revision_for_test(window) = control and then
              not (WTest.popup_chain_depth_for_test(window) = 0 and then opening.is_focused) and then
              Ada.Real_Time.Clock < deadline
            loop
              WTest.acquire_call_for_test(window, call); active := True;
              paint_pending := WTest.is_paint_pending_with_call_for_test(call);
              active := False; WTest.release_call_for_test(call);
              exit when not paint_pending and then not WTest.is_layout_pending(window);
              WTest.dispatch_visual_for_test(window);
              Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
              opportunities := opportunities + 1;
            end loop;
            observe("reopened_after_convergence");
          exception when others =>
            if active then active := False; WTest.release_call_for_test(call); end if;
            raise;
          end;
          Clair.Test.Assertions.assert_true(reporter,
            WTest.popup_chain_depth_for_test(window) = 0 and then opening.is_focused and then
            window.is_visible,
            "Focus_In qualified Dismiss/Show preserves new control and root focus instead of reviving the old child.");
        end if;
        release_rows;
      exception when others => release_rows; raise;
      end;
      state.mode := Count_Only;
      close_window;
    end loop;
    state.count := 0;
    make_chain(4, True);
    window := create_measured_window(session'Unchecked_Access, model, (320, 240),
      overflow => Scroll_Overflow);
    Guiyom.Menus.destroy(model);
    root := WTest.retain_widget_for_test(window);
    view := WT.retain_child_for_test(root.all, 1);
    realize;
    for depth in 1 .. 3 loop
      Clair.Test.Assertions.assert_true(reporter,
        navigate(window, First_Item) and then navigate(window, Enter_Submenu),
        "Global reflow fixture admits every initial compact pane.");
      layout;
    end loop;
    Clair.Test.Assertions.assert_true(reporter,
      navigate(window, First_Item) and then WTest.popup_chain_depth_for_test(window) = 3,
      "Global reflow begins with a real focused deepest Action.");
    declare
      use type Ada.Real_Time.Time;
      definition : Guiyom.Theme.Definition := root.get_theme;
      deadline : Ada.Real_Time.Time;
      opportunities : Natural := 0;
    begin
      definition.typography.default_font.size := definition.typography.default_font.size * 4;
      window.set_theme(definition);
      deadline := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(2);
      loop
        Clair.Test.Assertions.assert_true(reporter,
          not navigate(window, Activate_Current) and then state.count = 0,
          "Global unfit reflow grants no stale intermediate Action or submenu activation.");
        WTest.dispatch_visual_for_test(window);
        Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
        opportunities := opportunities + 1;
        exit when not window.is_visible and then
          WTest.popup_chain_depth_for_test(window) = 0;
        if Ada.Real_Time.Clock >= deadline then
          raise Program_Error with "Compact global reflow did not converge before fixture deadline";
        end if;
      end loop;
      Ada.Text_IO.Put_Line("COMPACT_GLOBAL_REFLOW hidden=" & Boolean'Image(not window.is_visible) &
        " depth=" & Natural'Image(WTest.popup_chain_depth_for_test(window)) &
        " retained_layout_dirty=" & Boolean'Image(WTest.is_layout_pending(window)) &
        " opportunities=" & Natural'Image(opportunities));
      Clair.Test.Assertions.assert_true(reporter,
        opportunities > 0 and then state.count = 0 and then not navigate(window, Activate_Current),
        "Unsupported shared Back floor settles qualified suffixes then root Hide without Action.");
    end;
    close_window;
    -- Prove suppression on retained ancestor owners, not only Back receipts.
    state.count := 0;
    model := Guiyom.Menus.create;
    action := Guiyom.Actions.create("tip-action", execute'Access, state'Address);
    Guiyom.Menus.append_item(model.all, "Child Action", action); action := null;
    next_model := Guiyom.Menus.create;
    Guiyom.Menus.append_submenu(next_model.all, "Branch", model);
    model := next_model; next_model := null;
    for index in 1 .. 64 loop
      action := Guiyom.Actions.create("ancestor-action", execute'Access, state'Address);
      Guiyom.Menus.append_item(model.all, "Ancestor" & Positive'Image(index), action);
      action := null;
    end loop;
    window := create_measured_window(session'Unchecked_Access, model, (320, 240),
      overflow => Scroll_Overflow);
    Guiyom.Menus.destroy(model);
    root := WTest.retain_widget_for_test(window);
    view := WT.retain_child_for_test(root.all, 1);
    realize;
    declare
      area, viewport, column, row, bar : Guiyom.Widget.Widget_Access := null;
      v : Guiyom.Widget.Scroll.Context_Access;
      active, claimed : Boolean;
      before, held_offset : Guiyom.Coord;
      bar_rect : Guiyom.Rect;
      procedure space (pressed : Boolean) is
        payload : constant Guiyom.Events.Key_Event :=
          (logical_key => (standard => Guiyom.Events.Standard_Space,
            coverage => Guiyom.Events.Complete, others => <>), others => <>);
        ev : aliased constant Guiyom.Events.Event :=
          (if pressed then (kind => Guiyom.Events.Key_Press, key => payload, others => <>)
           else (kind => Guiyom.Events.Key_Release, key => payload, others => <>));
      begin
        WTest.dispatch_event_for_test(window, ev.kind, ev'Access);
      end space;
      procedure arrow (pressed : Boolean) is
        ev : aliased constant Guiyom.Events.Event :=
          (if pressed then
            (kind => Guiyom.Events.Mouse_Button_Press,
             button => (x => bar_rect.x + bar_rect.width / 2,
                        y => bar_rect.y + bar_rect.height - 5,
                        which => Guiyom.Events.Left, others => <>), others => <>)
           else
            (kind => Guiyom.Events.Mouse_Button_Release,
             button => (x => bar_rect.x + bar_rect.width / 2,
                        y => bar_rect.y + bar_rect.height - 5,
                        which => Guiyom.Events.Left, others => <>), others => <>));
      begin
        WTest.dispatch_event_for_test(window, ev.kind, ev'Access);
      end arrow;
      procedure tick is
      begin
        Guiyom.Widget.Scroll_Bar.Tester.set_repeat_deadline_offset_for_test
          (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, -0.001);
        Guiyom.Session.Tester.dispatch_window_temporal_for_test
          (session, WTest.identity_for_test(window));
      end tick;
      procedure release_rows is
      begin
        drop(bar); drop(row); drop(column); drop(viewport); drop(area);
      end release_rows;
    begin
      area := WT.retain_child_for_test(view.all, 1);
      viewport := WT.retain_child_for_test(area.all, 1);
      column := WT.retain_child_for_test(viewport.all, 1);
      row := WT.retain_child_for_test(column.all, 1);
      bar := WT.retain_child_for_test(area.all, 3);
      v := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).get_vertical_scroll_context;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Ancestor key fixture selects its actual submenu row.");
      layout; space(True);
      Clair.Test.Assertions.assert_true(reporter,
        Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(row).is_pressed,
        "Ancestor keyboard suppression begins with a real held Space press.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Enter_Submenu),
        "Child publication supersedes the held ancestor key owner.");
      layout; space(False);
      Clair.Test.Assertions.assert_true(reporter,
        WTest.popup_chain_depth_for_test(window) = 1 and then state.count = 0 and then
        not Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(row).is_pressed,
        "Old ancestor Space release neither activates the child Action nor reopens an ancestor.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Leave_Submenu),
        "Back restores the retained ancestor after key retirement.");
      layout;
      Clair.Test.Assertions.assert_true(reporter, row.is_focused and then bar.is_visible,
        "Returned ancestor has fresh focus and an actual visible scrollbar.");
      bar_rect := screen_rect(bar); before := v.get_offset;
      arrow(True);
      Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
        (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, active, claimed);
      Clair.Test.Assertions.assert_true(reporter,
        active and then claimed and then v.get_offset > before,
        "Ancestor repeat suppression starts with admitted pointer repeat and immediate movement.");
      layout;
      held_offset := v.get_offset;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Enter_Submenu),
        "Child publication supersedes the retained ancestor scrollbar.");
      layout; tick; arrow(False); layout;
      Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
        (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, active, claimed);
      Clair.Test.Assertions.assert_true(reporter,
        not active and then not claimed and then v.get_offset = held_offset and then
        WTest.popup_chain_depth_for_test(window) = 1 and then state.count = 0,
        "Actual Window temporal delivery and late release cannot move a suppressed ancestor bar.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, Leave_Submenu),
        "Back returns from the child after ancestor repeat cancellation.");
      layout; bar_rect := screen_rect(bar); before := v.get_offset;
      arrow(True); layout; tick; arrow(False); layout;
      Clair.Test.Assertions.assert_true(reporter, v.get_offset > before and then state.count = 0,
        "Fresh scrollbar input remains usable after the ancestor is presented again.");
      release_rows;
    exception when others => release_rows; raise;
    end;
    close_window;
    state.count := 0;
    model := Guiyom.Menus.create;
    for index in 1 .. 64 loop
      action := Guiyom.Actions.create("retained-tip", execute'Access, state'Address);
      Guiyom.Menus.append_item(model.all, "Child" & Positive'Image(index), action);
      action := null;
    end loop;
    next_model := Guiyom.Menus.create;
    Guiyom.Menus.append_submenu(next_model.all, "Branch", model);
    model := next_model; next_model := null;
    window := create_measured_window(session'Unchecked_Access, model, (320, 240),
      overflow => Scroll_Overflow);
    Guiyom.Menus.destroy(model);
    root := WTest.retain_widget_for_test(window);
    view := WT.retain_child_for_test(root.all, 1);
    realize;
    Clair.Test.Assertions.assert_true(reporter,
      navigate(window, First_Item) and then navigate(window, Enter_Submenu),
      "Retained-tip control fixture opens a real scrollable child.");
    layout; capture_tip;
    declare
      use type Guiyom.Widget.Window.Presentation.Overlay_Id;
      area, viewport, column, row, last_row, bar : Guiyom.Widget.Widget_Access := null;
      v : Guiyom.Widget.Scroll.Context_Access;
      active, claimed, hidden_active, hidden_claimed : Boolean;
      type Probe_Index is (Window_Node, Pane_Node, Area_Node, Viewport_Node, Bar_Node);
      type Ref_Counts is array (Probe_Index) of Natural;
      nodes : array (Probe_Index) of Guiyom.Widget.Widget_Access;
      baseline_refs, pressed_refs, hidden_refs, settled_refs : Ref_Counts;
      baseline_capture, pressed_capture, hidden_capture, settled_capture : Boolean;
      before, after_show, hidden_offset : Guiyom.Coord;
      bar_rect : Guiyom.Rect;
      control : Guiyom.Protocol.Window_Control.Control_Revision;
      overlay : constant Guiyom.Widget.Window.Presentation.Overlay_Id :=
        WTest.popup_overlay_id_for_test(window);
      procedure sample (label : String; counts : out Ref_Counts; captured : out Boolean) is
        local_capture : Boolean;
      begin
        captured := False;
        for index in Probe_Index loop
          counts(index) := WT.active_reference_count_for_test(nodes(index).all);
          local_capture := WT.has_captured_widget_for_test(nodes(index).all);
          captured := captured or local_capture;
          Ada.Text_IO.Put_Line("COMPACT_TIP_OWNER stage=" & label &
            " node=" & Probe_Index'Image(index) &
            " refs=" & Natural'Image(counts(index)) &
            " captured=" & Boolean'Image(local_capture));
        end loop;
      end sample;
      procedure arrow (pressed : Boolean) is
        ev : aliased constant Guiyom.Events.Event :=
          (if pressed then
            (kind => Guiyom.Events.Mouse_Button_Press,
             button => (x => bar_rect.x + bar_rect.width / 2,
                        y => bar_rect.y + bar_rect.height - 5,
                        which => Guiyom.Events.Left, others => <>), others => <>)
           else
            (kind => Guiyom.Events.Mouse_Button_Release,
             button => (x => bar_rect.x + bar_rect.width / 2,
                        y => bar_rect.y + bar_rect.height - 5,
                        which => Guiyom.Events.Left, others => <>), others => <>));
      begin
        WTest.dispatch_event_for_test(window, ev.kind, ev'Access);
      end arrow;
      procedure space (pressed : Boolean) is
        payload : constant Guiyom.Events.Key_Event :=
          (logical_key => (standard => Guiyom.Events.Standard_Space,
            coverage => Guiyom.Events.Complete, others => <>), others => <>);
        ev : aliased constant Guiyom.Events.Event :=
          (if pressed then (kind => Guiyom.Events.Key_Press, key => payload, others => <>)
           else (kind => Guiyom.Events.Key_Release, key => payload, others => <>));
      begin
        WTest.dispatch_event_for_test(window, ev.kind, ev'Access);
      end space;
      procedure tick is
      begin
        Guiyom.Widget.Scroll_Bar.Tester.set_repeat_deadline_offset_for_test
          (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, -0.001);
        Guiyom.Session.Tester.dispatch_window_temporal_for_test
          (session, WTest.identity_for_test(window));
      end tick;
      procedure release_rows is
      begin
        state.focus_a := null; state.reset_behavior := Reset_Idle;
        drop(bar); drop(last_row); drop(row); drop(column); drop(viewport); drop(area);
      end release_rows;
    begin
      area := WT.retain_child_for_test(pane.all, 1);
      viewport := WT.retain_child_for_test(area.all, 1);
      column := WT.retain_child_for_test(viewport.all, 1);
      row := WT.retain_child_for_test(column.all, 1);
      last_row := WT.retain_child_for_test(column.all, 64);
      bar := WT.retain_child_for_test(area.all, 3);
      v := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).get_vertical_scroll_context;
      Clair.Test.Assertions.assert_true(reporter, bar.is_visible,
        "Retained-tip cancellation begins with an actual visible scrollbar.");
      nodes := [Window_Node => root, Pane_Node => pane, Area_Node => area,
        Viewport_Node => viewport, Bar_Node => bar];
      bar_rect := screen_rect(bar);
      declare
        ev : aliased constant Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Motion,
           motion => (x => bar_rect.x + bar_rect.width / 2,
                      y => bar_rect.y + bar_rect.height - 5), others => <>);
      begin WTest.dispatch_event_for_test(window, ev.kind, ev'Access); end;
      sample("baseline_hovered", baseline_refs, baseline_capture);
      Clair.Test.Assertions.assert_true(reporter, not baseline_capture,
        "Retained-tip ownership baseline has genuine bar hover but no captured-child links.");
      before := v.get_offset;
      arrow(True);
      Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
        (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, active, claimed);
      Clair.Test.Assertions.assert_true(reporter,
        active and then claimed and then v.get_offset > before,
        "Retained-tip control change starts after genuine admitted press and immediate movement.");
      sample("pressed", pressed_refs, pressed_capture);
      Clair.Test.Assertions.assert_true(reporter, pressed_capture and then pressed_refs /= baseline_refs,
        "Genuine pointer press publishes physical capture and its storage holds.");
      layout;
      control := WTest.control_revision_for_test(window);
      before := v.get_offset;
      window.set_visible(False);
      Clair.Test.Assertions.assert_true(reporter, not window.is_visible and then
        WTest.control_revision_for_test(window) > control and then
        WTest.popup_chain_depth_for_test(window) = 1,
        "Generic Hide changes control but retains the actual child chain.");
      tick;
      declare
        ev : aliased constant Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Motion,
           motion => (x => bar_rect.x + bar_rect.width / 2,
                      y => bar_rect.y + bar_rect.height / 2), others => <>);
      begin
        WTest.dispatch_event_for_test(window, ev.kind, ev'Access);
      end;
      hidden_offset := v.get_offset;
      sample("hidden", hidden_refs, hidden_capture);
      Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
        (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, hidden_active, hidden_claimed);
      Ada.Text_IO.Put_Line("COMPACT_TIP_HIDDEN repeat=" & Boolean'Image(hidden_active) &
        " pointer=" & Boolean'Image(hidden_claimed) & " before=" & Guiyom.Coord'Image(before) &
        " after=" & Guiyom.Coord'Image(hidden_offset));
      window.set_visible(True);
      layout;
      Clair.Test.Assertions.assert_true(reporter,
        WTest.control_revision_for_test(window) > control and then
        WTest.popup_chain_depth_for_test(window) = 1 and then
        WTest.popup_overlay_id_for_test(window) = overlay and then pane.get_parent = root,
        "Generic Hide/Show changes control while retaining the same child publication.");
      -- A legitimate new-control layout may change offsets; the old claim may
      -- not resume from the newly settled value on a delayed tick or release.
      after_show := v.get_offset;
      -- Re-enter the old held arrow without a new press. Mouse_Leave can
      -- legitimately suspend repeat_pointer_valid while retaining repeat_active;
      -- only this motion+tick distinguishes suspension from control retirement.
      declare
        ev : aliased constant Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Motion,
           motion => (x => bar_rect.x + bar_rect.width / 2,
                      y => bar_rect.y + bar_rect.height - 5), others => <>);
      begin
        WTest.dispatch_event_for_test(window, ev.kind, ev'Access);
      end;
      Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
        (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, active, claimed);
      Ada.Text_IO.Put_Line("COMPACT_TIP_REENTERED repeat=" & Boolean'Image(active) &
        " pointer=" & Boolean'Image(claimed) & " offset=" & Guiyom.Coord'Image(v.get_offset));
      tick; arrow(False); layout;
      Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
        (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, active, claimed);
      -- Mouse_Leave clears local hover presentation, not Window hover ownership.
      -- The actual re-entry Motion above resolves the same bar as our prepress
      -- baseline; reference equality therefore compares equivalent owner states.
      declare
        ev : aliased constant Guiyom.Events.Event := (kind => Guiyom.Events.Mouse_Leave, others => <>);
      begin WTest.dispatch_event_for_test(window, ev.kind, ev'Access); end;
      sample("settled", settled_refs, settled_capture);
      Ada.Text_IO.Put_Line("COMPACT_TIP_REOPENED repeat=" & Boolean'Image(active) &
        " pointer=" & Boolean'Image(claimed) & " before_tick=" & Guiyom.Coord'Image(after_show) &
        " after_tick=" & Guiyom.Coord'Image(v.get_offset));
      Clair.Test.Assertions.assert_true(reporter,
        not hidden_claimed and then hidden_offset = before and then
        not active and then not claimed and then v.get_offset = after_show and then state.count = 0,
        "Hidden input has no current pointer effect and old repeat/release does not resume after Show.");
      before := v.get_offset; bar_rect := screen_rect(bar);
      arrow(True); layout; tick; arrow(False); layout;
      Clair.Test.Assertions.assert_true(reporter, v.get_offset > before and then state.count = 0,
        "Fresh retained-tip input remains usable under the new control revision.");
      Clair.Test.Assertions.assert_true(reporter,
        not hidden_capture and then not settled_capture and then
        (for all index in Probe_Index => hidden_refs(index) <= baseline_refs(index)) and then
        settled_refs = baseline_refs,
        "Hide releases capture/hover holds; equivalent post-Show bar hover restores exactly the sampled baseline.");
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Immediate-fresh-press fixture restores a known leading viewport.");
      layout; bar_rect := screen_rect(bar); arrow(True); layout;
      Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
        (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, active, claimed);
      Clair.Test.Assertions.assert_true(reporter, active and then claimed,
        "Immediate-fresh-press fixture has a genuine old held claim.");
      window.set_visible(False); window.set_visible(True); layout;
      before := v.get_offset;
      -- No synthetic cleanup tick, motion, or old release precedes this press.
      arrow(True);
      Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
        (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, active, claimed);
      Clair.Test.Assertions.assert_true(reporter,
        active and then claimed and then v.get_offset > before,
        "A fresh press immediately after Show does not depend on a stale cleanup tick.");
      arrow(False); layout;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Retained-tip keyboard cancellation starts with the real first Action selected.");
      layout; space(True);
      Clair.Test.Assertions.assert_true(reporter,
        Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(row).is_pressed,
        "Retained child has a genuine held keyboard Space before generic Hide.");
      control := WTest.control_revision_for_test(window);
      window.set_visible(False); window.set_visible(True);
      layout;
      Clair.Test.Assertions.assert_true(reporter,
        WTest.control_revision_for_test(window) > control and then
        WTest.popup_overlay_id_for_test(window) = overlay,
        "Keyboard control change retains the same child publication.");
      space(False); layout;
      Clair.Test.Assertions.assert_true(reporter, state.count = 0 and then window.is_visible and then
        not Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(row).is_pressed,
        "Old retained-child key release cannot activate after generic Hide/Show.");
      -- The actual prepared tip Input_Reset dispatch reaches this existing
      -- listener off LCBS, before old focused/hover cleanup finishes.
      pane.add_listener(Guiyom.Events.Input_Reset, on_content_reset'Access, state'Address);
      state.focus_a := last_row;
      state.reset_count := 0; state.reset_off_lock := False;
      state.reset_behavior := Reset_Reopen;
      control := WTest.control_revision_for_test(window);
      window.set_visible(False);
      Clair.Test.Assertions.assert_true(reporter,
        state.reset_count = 1 and then state.reset_off_lock and then window.is_visible and then
        WTest.control_revision_for_test(window) > control and then last_row.is_focused,
        "Tip Input_Reset reentry publishes newer Show/Last focus before old cleanup returns.");
      layout;
      Clair.Test.Assertions.assert_true(reporter, last_row.is_focused and then window.is_visible,
        "Old visibility cleanup cannot overwrite the newer retained-tip focus/control.");
      declare
        fault_refs, after_fault_refs : Ref_Counts;
        fault_capture, after_fault_capture : Boolean;
        hidden_count : constant Natural :=
          Guiyom.Display.Reference_Provider.hidden_window_count(display.all);
        rejected : Boolean := False;
        ev : aliased constant Guiyom.Events.Event := (kind => Guiyom.Events.Mouse_Leave, others => <>);
      begin
        WTest.dispatch_event_for_test(window, ev.kind, ev'Access);
        sample("before_reset_fault", fault_refs, fault_capture);
        state.reset_count := 0; state.reset_off_lock := False;
        state.reset_behavior := Reset_Raise;
        begin window.set_visible(False);
        exception when error : Program_Error =>
          rejected := Ada.Exceptions.Exception_Message(error) = "compact visibility reset failure";
        end;
        sample("after_reset_fault", after_fault_refs, after_fault_capture);
        drain;
        Clair.Test.Assertions.assert_true(reporter,
          rejected and then state.reset_count = 1 and then state.reset_off_lock and then
          not window.is_visible and then state.count = 0 and then
          Guiyom.Display.Reference_Provider.hidden_window_count(display.all) > hidden_count,
          "Off-lock reset failure preserves its primary after committed/enqueued native Hide.");
        Clair.Test.Assertions.assert_true(reporter,
          not fault_capture and then not after_fault_capture and then
          (for all index in Probe_Index => after_fault_refs(index) <= fault_refs(index)),
          "Throwing reset notification releases capture/hover and sampled retirement holds without retry.");
      end;
      window.set_visible(True); layout;
      Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
        "Fresh Show and semantic input recover after the reset callback failure.");
      layout;
      space(True);
      Clair.Test.Assertions.assert_true(reporter,
        Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(row).is_pressed,
        "A fresh keyboard press is admitted after old retained-child input retirement.");
      space(False);
      Clair.Test.Assertions.assert_true(reporter,
        state.count = 1 and then state.hidden_before_action and then not window.is_visible,
        "Fresh retained-child keyboard activation selects exactly once after Hide.");
      release_rows;
    exception when others => release_rows; raise;
    end;
    close_window;

    -- Separate lifetime control: no cleanup tick/Show occurs between Hide and
    -- destruction. Retained Widget storage is not a second lifecycle owner.
    state.count := 0;
    model := Guiyom.Menus.create;
    for index in 1 .. 64 loop
      action := Guiyom.Actions.create("hidden-destroy", execute'Access, state'Address);
      Guiyom.Menus.append_item(model.all, "Child" & Positive'Image(index), action);
      action := null;
    end loop;
    next_model := Guiyom.Menus.create;
    Guiyom.Menus.append_submenu(next_model.all, "Branch", model);
    model := next_model; next_model := null;
    window := create_measured_window(session'Unchecked_Access, model, (320, 240),
      overflow => Scroll_Overflow);
    Guiyom.Menus.destroy(model);
    root := WTest.retain_widget_for_test(window);
    view := WT.retain_child_for_test(root.all, 1);
    realize;
    Clair.Test.Assertions.assert_true(reporter,
      navigate(window, First_Item) and then navigate(window, Enter_Submenu),
      "Hidden-destroy control opens a genuine compact child.");
    layout; capture_tip;
    declare
      area, bar : Guiyom.Widget.Widget_Access := null;
      identity : constant Guiyom.Window_Identity := WTest.identity_for_test(window);
      active, claimed, admitted : Boolean;
      destruction_started, destruction_completed : Boolean := False;
      procedure release_rows is
      begin drop(bar); drop(area); end release_rows;
    begin
      area := WT.retain_child_for_test(pane.all, 1);
      bar := WT.retain_child_for_test(area.all, 3);
      declare
        r : constant Guiyom.Rect := screen_rect(bar);
        ev : aliased constant Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Button_Press,
           button => (x => r.x + r.width / 2, y => r.y + r.height - 5,
                      which => Guiyom.Events.Left, others => <>), others => <>);
      begin WTest.dispatch_event_for_test(window, ev.kind, ev'Access); end;
      Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
        (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, active, claimed);
      Clair.Test.Assertions.assert_true(reporter, active and then claimed,
        "Hidden destruction begins with a positively admitted scrollbar repeat.");
      window.set_visible(False);
      Clair.Test.Assertions.assert_true(reporter,
        not window.is_visible and then WTest.popup_chain_depth_for_test(window) = 1,
        "Hidden destruction retains the exact child until lifecycle retirement.");
      -- No due tick, release, motion, or Show is used to clean the old claim.
      destruction_started := True;
      window.destroy;
      if not window.is_null then
        raise Program_Error with "Hidden-destroy fixture retained a nonterminal Window owner";
      end if;
      destruction_completed := True;
      Clair.Test.Assertions.assert_true(reporter, window.is_null,
        "Hidden Window destruction consumes its lifecycle handle once.");
      admitted := Guiyom.Widget.retain_live(bar);
      if admitted then Guiyom.Widget.release_live(bar); end if;
      Clair.Test.Assertions.assert_true(reporter, not admitted,
        "Retained hidden child storage rejects new Alive admission after destruction.");
      Guiyom.Session.Tester.dispatch_window_temporal_for_test(session, identity);
      Clair.Test.Assertions.assert_true(reporter, state.count = 0,
        "Late old-identity temporal delivery after hidden destruction has no Action.");
      release_rows;
    exception when primary : others =>
      if destruction_started and then not destruction_completed then
        -- An ambiguous destruction failure must not be retried by outer cleanup
        -- or followed by Session/provider teardown under the uncertain owner.
        Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
          Ada.Exceptions.Exception_Information(primary));
        GNAT.OS_Lib.OS_Exit(1);
      end if;
      release_rows;
      raise;
    end;
    close_window;

    -- Keep this phase separate from the existing flat-menu benchmark:
    -- Enter is synchronous Session work, not deferred visual preparation.
    declare
      use type Guiyom.Theme.Typography;
      reference_client : Guiyom.Size := (0, 0);
      reference_typography : Guiyom.Theme.Typography := Guiyom.Theme.default_definition.typography;
    begin
    for depth_case in 1 .. 2 loop
    declare
      total_panes : constant Positive := (if depth_case = 1 then 2 else 16);
    begin
    state.count := 0;
    model := Guiyom.Menus.create;
    for index in 1 .. 4096 loop
      action := Guiyom.Actions.create("compact-large", execute'Access, state'Address);
      Guiyom.Menus.append_item(model.all, "Row" & Positive'Image(index), action);
      action := null;
    end loop;
    for ancestor in 1 .. total_panes - 1 loop
      next_model := Guiyom.Menus.create;
      Guiyom.Menus.append_submenu(next_model.all, "Large child", model);
      model := next_model; next_model := null;
    end loop;
    declare
      use type Ada.Real_Time.Time;
      started : Ada.Real_Time.Time;
      pane_refs, back_refs : Natural := 0;
      procedure resources (sample : Natural) is
        budget : constant Guiyom.Raster_Allocation.Budget_Snapshot :=
          Guiyom.Display.Resource_Pool.Tester.raster_budget_snapshot_for_test(display.all);
        outstanding, reserved, frames, waiting : Natural;
      begin
        Guiyom.Session.Tester.blocking_credit_counts_for_test
          (session, outstanding, reserved, frames, waiting);
        Clair.Test.Assertions.assert_true(reporter,
          (not budget.active) or else budget.reserved_bytes <= budget.capacity_bytes,
          "Compact sampled raster reservation remains within its real owner capacity.");
        Ada.Text_IO.Put_Line("MENU_COMPACT_RESOURCE total_panes=" & Positive'Image(total_panes) &
          " sample=" & Natural'Image(sample) & " active=" & Boolean'Image(budget.active) &
          " capacity=" & Guiyom.Raster_Allocation_Byte_Count'Image(budget.capacity_bytes) &
          " reserved_bytes=" & Guiyom.Raster_Allocation_Byte_Count'Image(budget.reserved_bytes) &
          " rejections=" & Interfaces.Unsigned_64'Image(budget.rejection_count) &
          " waiters=" & Natural'Image(budget.waiter_count) &
          " granted=" & Natural'Image(budget.granted_waiter_count) &
          " outstanding=" & Natural'Image(outstanding) & " reserved=" & Natural'Image(reserved) &
          " frames=" & Natural'Image(frames) & " waiting=" & Natural'Image(waiting));
      end resources;
      procedure timing (phase : String; sample : Positive; start : Ada.Real_Time.Time) is
        elapsed : constant Duration := Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - start);
      begin
        Ada.Text_IO.Put_Line("MENU_COMPACT_COST total_panes=" & Positive'Image(total_panes) &
          " overlay_depth=" & Natural'Image(total_panes - 1) & " phase=" & phase &
          " sample=" & Positive'Image(sample) & " seconds=" & Duration'Image(elapsed));
      end timing;
    begin
      started := Ada.Real_Time.Clock;
      window := create_measured_window(session'Unchecked_Access, model, (320, 240),
        overflow => Scroll_Overflow);
      timing("root_construction", 1, started);
      Guiyom.Menus.destroy(model);
      root := WTest.retain_widget_for_test(window);
      view := WT.retain_child_for_test(root.all, 1);
      started := Ada.Real_Time.Clock; realize;
      timing("root_realize_visual", 1, started);
      if depth_case = 1 then
        reference_client := snapshot.initial_client_size;
        reference_typography := root.get_theme.typography;
      else
        Clair.Test.Assertions.assert_true(reporter,
          snapshot.initial_client_size = reference_client and then
          root.get_theme.typography = reference_typography,
          "Depth cost comparison uses the same actual fixed client and typography.");
      end if;
      started := Ada.Real_Time.Clock;
      for ancestor in 1 .. total_panes - 2 loop
        Clair.Test.Assertions.assert_true(reporter,
          navigate(window, First_Item) and then navigate(window, Enter_Submenu),
          "Depth control constructs one fixed simple ancestor pane.");
        layout;
      end loop;
      timing("ancestor_setup", 1, started);
      for sample in 1 .. 3 loop
        Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
          "Compact cost fixture selects its real 4096-row child.");
        started := Ada.Real_Time.Clock;
        Clair.Test.Assertions.assert_true(reporter, navigate(window, Enter_Submenu),
          "Compact cost sample synchronously admits the complete child.");
        timing((if sample = 1 then "cold_enter_admission" else "rebuilt_enter_admission"), sample, started);
        started := Ada.Real_Time.Clock; layout;
        timing((if sample = 1 then "cold_child_visual" else "rebuilt_child_visual"), sample, started);
        if sample < 3 then
          started := Ada.Real_Time.Clock;
          Clair.Test.Assertions.assert_true(reporter, navigate(window, Leave_Submenu),
            "Compact cost sample returns through ordinary Back authority.");
          timing("back_admission", sample, started);
          started := Ada.Real_Time.Clock; layout;
          timing("back_visual", sample, started);
        end if;
      end loop;
      capture_tip;
      pane_refs := WT.active_reference_count_for_test(pane.all);
      back_refs := WT.active_reference_count_for_test(back.all);
      resources(0);
      for sample in 1 .. 8 loop
        started := Ada.Real_Time.Clock;
        Clair.Test.Assertions.assert_true(reporter, navigate(window, Scroll_Page_Down),
          "Compact cost steady page advances into a new real row range.");
        timing("steady_page_admission", sample, started);
        started := Ada.Real_Time.Clock; layout;
        timing("steady_page_visual", sample, started);
        started := Ada.Real_Time.Clock;
        pane.repaint; WTest.dispatch_visual_for_test(window);
        timing("steady_repaint", sample, started);
        resources(sample);
      end loop;
      Clair.Test.Assertions.assert_true(reporter,
        WT.active_reference_count_for_test(pane.all) = pane_refs and then
        WT.active_reference_count_for_test(back.all) = back_refs,
        "The two sampled compact pane/chrome holds remain stable across steady paging.");
      Ada.Text_IO.Put_Line("MENU_COMPACT_HOLDS total_panes=" & Positive'Image(total_panes) &
        " sampled_nodes=2 pane_refs=" & Natural'Image(pane_refs) &
        " back_refs=" & Natural'Image(back_refs));
      Clair.Test.Assertions.assert_true(reporter, state.count = 0,
        "Compact entry, Back and page cost sampling executes no semantic Action.");
      Ada.Text_IO.Put_Line("MENU_COMPACT_COST total_panes=" & Positive'Image(total_panes) &
        " samples=cold1,rebuilt2,back2,steady8 rows=4096");
    end;
    close_window;
    end;
    end loop;
    end;

    -- Separate row-count scaling experiment; keep the original 4096-row
    -- two-versus-sixteen-pane comparison and all its phase composition intact.
    declare
      use type Ada.Real_Time.Time;
      use type Guiyom.Theme.Typography;
      counts : constant array (Positive range 1 .. 4) of Positive := [512, 1024, 2048, 4096];
      reference_client : Guiyom.Size := (0, 0);
      reference_typography : Guiyom.Theme.Typography :=
        Guiyom.Theme.default_definition.typography;
      started : Ada.Real_Time.Time;
      procedure timing (rows : Positive; phase : String; sample : Positive;
                        start : Ada.Real_Time.Time) is
        elapsed : constant Duration := Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - start);
      begin
        Ada.Text_IO.Put_Line("MENU_COMPACT_SCALING rows=" & Positive'Image(rows) &
          " total_panes=2 phase=" & phase & " sample=" & Positive'Image(sample) &
          " seconds=" & Duration'Image(elapsed));
      end timing;
    begin
      for index in counts'Range loop
        state.count := 0;
        model := Guiyom.Menus.create;
        for row in 1 .. counts(index) loop
          action := Guiyom.Actions.create("compact-large", execute'Access, state'Address);
          Guiyom.Menus.append_item(model.all, "Row" & Positive'Image(row), action);
          action := null;
        end loop;
        next_model := Guiyom.Menus.create;
        Guiyom.Menus.append_submenu(next_model.all, "Large child", model);
        model := next_model; next_model := null;
        started := Ada.Real_Time.Clock;
        window := create_measured_window(session'Unchecked_Access, model, (320, 240),
          overflow => Scroll_Overflow);
        timing(counts(index), "root_construction", 1, started);
        Guiyom.Menus.destroy(model);
        root := WTest.retain_widget_for_test(window);
        view := WT.retain_child_for_test(root.all, 1);
        started := Ada.Real_Time.Clock; realize;
        timing(counts(index), "root_realize_visual", 1, started);
        if index = counts'First then
          reference_client := snapshot.initial_client_size;
          reference_typography := root.get_theme.typography;
        else
          Clair.Test.Assertions.assert_true(reporter,
            snapshot.initial_client_size = reference_client and then
            root.get_theme.typography = reference_typography,
            "Row-count scaling preserves actual fixed client and typography.");
        end if;
        for sample in 1 .. 2 loop
          Clair.Test.Assertions.assert_true(reporter, navigate(window, First_Item),
            "Row-count scaling selects the genuine lazy child.");
          started := Ada.Real_Time.Clock;
          Clair.Test.Assertions.assert_true(reporter, navigate(window, Enter_Submenu),
            "Row-count scaling admits every real row before publication.");
          timing(counts(index),
            (if sample = 1 then "cold_enter_admission" else "rebuilt_enter_admission"),
            sample, started);
          started := Ada.Real_Time.Clock; layout;
          timing(counts(index), "child_visual", sample, started);
          started := Ada.Real_Time.Clock;
          Clair.Test.Assertions.assert_true(reporter, navigate(window, Leave_Submenu),
            "Row-count scaling returns through ordinary Back authority.");
          timing(counts(index), "back_admission", sample, started);
          started := Ada.Real_Time.Clock; layout;
          timing(counts(index), "back_visual", sample, started);
        end loop;
        Clair.Test.Assertions.assert_true(reporter, state.count = 0,
          "Row-count scaling performs no semantic Action.");
        close_window;
      end loop;
    end;


    lifecycle_cycles;

    make_chain(17, False);
    creates := 0;
    declare rejected : Boolean := False; begin
      begin
        window := create_measured_window(session'Unchecked_Access, model, (320, 240),
          overflow => Scroll_Overflow);
      exception when error : Constraint_Error =>
        rejected := Ada.Exceptions.Exception_Message(error) =
          "Menu_View: compact hierarchy exceeds 16 panes";
      end;
      drain;
      Clair.Test.Assertions.assert_true(reporter,
        rejected and then window.is_null and then creates = 0,
        "Seventeenth pane is rejected before native Create even when its terminal child is empty.");
    end;
    cleanup;
  exception when primary : others =>
    begin cleanup;
    exception when secondary : others =>
      Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information(primary));
      Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Information(secondary));
      GNAT.OS_Lib.OS_Exit(1);
    end;
    raise;
  end exercise_compact_hierarchy;

  procedure test_compact_hierarchy (reporter : in out Clair.Test.Reporter.Context) is
  begin
    exercise_compact_hierarchy(reporter, duration_probe => False);
  end test_compact_hierarchy;

  procedure test_hierarchy_duration
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    exercise_compact_hierarchy(reporter, duration_probe => True);
  end test_hierarchy_duration;

  procedure run_hierarchy_duration_probe
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Single Session compact hierarchy declared duration",
       test_hierarchy_duration'Access);
  end run_hierarchy_duration_probe;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario (reporter, "Ordinary partial precommit cancellation retention",
      test_ordinary_precommit_failure'Access);
    Clair.Test.Reporter.run_scenario (reporter, "Ordinary menu terminal race and publication faults",
      test_ordinary_terminal_order'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Compact hierarchy Back and bounded depth", test_compact_hierarchy'Access);
    Clair.Test.Reporter.run_scenario (reporter, "Strict content-ready native admission", test_content_admission'Access);
    Clair.Test.Reporter.run_scenario (reporter, "Exact finite Scroll construction", test_exact_scroll_construction'Access);
    Clair.Test.Reporter.run_scenario (reporter, "Flat measured construction", test_measured_flat'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Exact finite numeric admission", test_numeric_admission'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Scroll numeric initial and reflow admission", test_scroll_numeric_reflow'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Typed numeric rejection freshness",
      test_numeric_rejection_freshness'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Owned Label color measurement continuity",
      test_owned_color_measurement_revision'Access);
    Clair.Test.Reporter.run_scenario (reporter, "Detached menu activation", test_detached_activation'Access);
    Clair.Test.Reporter.run_scenario (reporter, "Scroll cumulative integer projection", test_scroll_integer_projection'Access);
    Clair.Test.Reporter.run_scenario (reporter, "Flat explicit Scroll menu", test_flat_scroll'Access);
    Clair.Test.Reporter.run_scenario (reporter, "Measured menu Theme reflow", test_measured_reflow'Access);
    Clair.Test.Reporter.run_scenario (reporter, "Standalone menu semantic lifetime", test_flows'Access);
    Clair.Test.Reporter.run_scenario (reporter, "Composite menu cleanup terminal ownership", test_cleanup_quarantine'Access);
    Clair.Test.Reporter.run_scenario (reporter, "Standalone menu focus reentry", test_focus_reentry'Access);
    Clair.Test.Reporter.run_scenario (reporter, "Standalone menu capability rejection", test_rejection'Access);
    Clair.Test.Reporter.run_scenario (reporter, "Hierarchical menu finite panes and reflow", test_hierarchy'Access);
  end run;
end Tests.Menu_Window;

with Ada.Exceptions;
with Guiyom.Event_Loop_Test_Support;
with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Clair.Test.Assertions;
with Clair.Event_Loop;
with Clair.Status;
with run_standalone;
with Guiyom.Diagnostics;
with Guiyom.Session;
with Guiyom.Display.Cocoa;
with Guiyom.Display.Cocoa.Tester;
with Guiyom.Display.Channel_Binding;
with Guiyom.Display_Channels;
with Guiyom.Display_Commands.Channel;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Runtime.Default_Generic;
with Guiyom.Session.Owned_Runtime_Fixture;
with Guiyom.Session.Tester;
with Guiyom.Session.Event_Source;
with Guiyom.Events;
with Guiyom.Widget.About_Dialog;
with Guiyom.Widget.Button;
with Guiyom.Widget.Label;
with Guiyom.Widget.Layout.Flow;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Scroll_Bar;
with Guiyom.Widget.Scroll_Bar.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Guiyom.Widget.Text_Editor;
with Guiyom.Widget.Text_Field;
with Guiyom.Widget.Text_Editor.Tester;
with Guiyom.Text_Document;
with Guiyom.Text_Document.Tester;
with Guiyom.Text_Input;
with Interfaces.C;
with System.Address_To_Access_Conversions;

package body Tests.Cocoa_Execution is

  package Cocoa_Runtime is new Guiyom.Runtime.Default_Generic
    (Backend_Provider_Owner => Guiyom.Display.Cocoa.Provider_Owner,
     create_provider => Guiyom.Display.Cocoa.create_provider,
     get_provider => Guiyom.Display.Cocoa.get_provider,
     destroy_provider => Guiyom.Display.Cocoa.destroy_provider,
     Rendering_Profile_Owner => Guiyom.Rendering_Profile.Skia.Owner,
     create_rendering_profile => Guiyom.Rendering_Profile.Skia.create_profile,
     get_rendering_profile => Guiyom.Rendering_Profile.Skia.get_profile,
     destroy_rendering_profile => Guiyom.Rendering_Profile.Skia.destroy_profile,
     rendering_profile_is_empty => Guiyom.Rendering_Profile.Skia.is_empty);

  package Fixture is new Guiyom.Session.Owned_Runtime_Fixture
    (Owner_Type => Cocoa_Runtime.Owner,
     Runtime_Access_Type => Cocoa_Runtime.Runtime_Access,
     initialize_owner => Cocoa_Runtime.initialize,
     get_owned_runtime => Cocoa_Runtime.get_runtime,
     finalize_owner => Cocoa_Runtime.finalize,
     owner_is_empty => Cocoa_Runtime.is_empty);

  use type Ada.Real_Time.Time;
  use type Guiyom.Diagnostics.Counter;
  use type Interfaces.C.int;
  use type Interfaces.C.double;
  use type Clair.Status.Code;
  use type Guiyom.Coord;
  use type Guiyom.Events.Mouse_Button_Kind;
  use type Guiyom.Events.Input_Model_Id;
  use type Guiyom.Events.Input_Model_Value;
  use type Guiyom.Events.Standard_Modifier_Mask;
  use type Guiyom.Events.Observation_Coverage;
  use type Guiyom.Events.Standard_Key;
  use type Interfaces.Unsigned_64;
  use type System.Address;

  function is_main_thread return Interfaces.C.int
    with Import, Convention => C,
         External_Name => "guiyom_cocoa_is_main_thread";
  type Callback is access function (data : System.Address) return Interfaces.C.int
    with Convention => C;
  function invoke (data : System.Address; operation : Callback)
    return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_cocoa_invoke";

  type Text_Probe is record
    display : access Guiyom.Display.Context'class;
    window : Guiyom.Window_Handle;
    capture_status : Guiyom.Text_Input.Status := Guiyom.Text_Input.External_Failure;
    apply_status : Guiyom.Text_Input.Status := Guiyom.Text_Input.External_Failure;
    stale_status : Guiyom.Text_Input.Status := Guiyom.Text_Input.External_Failure;
  end record;
  package Text_Probe_Conversions is new System.Address_To_Access_Conversions (Text_Probe);

  function exercise_native_text (data : System.Address) return Interfaces.C.int
    with Convention => C;
  function exercise_native_text (data : System.Address) return Interfaces.C.int
  is
    use type Guiyom.Text_Input.Status;
    probe : constant Text_Probe_Conversions.Object_Pointer :=
      Text_Probe_Conversions.To_Pointer (data);
    target : Guiyom.Display.Native_Text_Target_Token;
    snapshot : Guiyom.Text_Input.Snapshot;
    transaction : Guiyom.Text_Input.Transaction;
  begin
    probe.capture_status := Guiyom.Display.capture_native_text_target
      (probe.display.all, probe.window, target, snapshot);
    if probe.capture_status /= Guiyom.Text_Input.Applied then return 1; end if;
    transaction.expected_revision := snapshot.revision;
    transaction.activation_epoch := snapshot.activation_epoch;
    transaction.edits.append (Guiyom.Text_Input.Edit'
      (target => (0, 0), replacement => Ada.Strings.Unbounded.to_unbounded_string ("!")));
    transaction.selection := (1, 1);
    probe.apply_status := Guiyom.Display.submit_native_text_transaction
      (probe.display.all, probe.window, target, transaction);
    probe.stale_status := Guiyom.Display.submit_native_text_transaction
      (probe.display.all, probe.window, target, transaction);
    return 0;
  exception
    when others => return 1;
  end exercise_native_text;

  type Observation is record
    session : Guiyom.Session.Context_Access;
    on_main : Boolean := False;
    rejected : Boolean := False;
  end record;
  package Probe_Conversions is new System.Address_To_Access_Conversions (Observation);

  function try_main_finalize (data : System.Address) return Interfaces.C.int
    with Convention => C;
  function try_main_finalize (data : System.Address) return Interfaces.C.int
  is
    probe : constant Probe_Conversions.Object_Pointer :=
      Probe_Conversions.To_Pointer (data);
  begin
    probe.on_main := is_main_thread /= 0;
    begin
      Guiyom.Session.finalize (probe.session.all);
    exception
      when Program_Error => probe.rejected := True;
    end;
    return 0;
  exception
    when others => return 1;
  end try_main_finalize;

  procedure test_teardown_context (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    probe   : aliased Observation := (session => session'unchecked_access, others => <>);
    status  : Interfaces.C.int;
    window  : Guiyom.Widget.Window.Handle;
    nested_rejected : Boolean := False;
    procedure unused_main is null;
  begin
    Clair.Test.Assertions.assert_true
      (reporter, is_main_thread = 0,
       "Standalone application work must leave AppKit on the process main thread.");
    begin
      run_standalone (unused_main'access);
    exception
      when Program_Error => nested_rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, nested_rejected, "A worker must not take over the AppKit main loop.");

    Fixture.initialize (session);
    status := invoke (probe'address, try_main_finalize'access);
    Clair.Test.Assertions.assert_true
      (reporter, status = 0 and then probe.on_main and then probe.rejected,
       "Main-thread teardown must reject before waiting for its own native executor.");
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (32, 32), "Cocoa teardown admission");
    Clair.Test.Assertions.assert_false
      (reporter, window.is_null,
       "Rejected main-thread teardown must leave Session Window admission open.");
    Guiyom.Widget.Window.destroy (window);
    Fixture.finalize (session);
  exception
    when others =>
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if not Guiyom.Session.is_closed (session) then
        Fixture.finalize (session);
      end if;
      raise;
  end test_teardown_context;

  procedure test_native_lifetimes (reporter : in out Clair.Test.Reporter.Context)
  is
    left, right : aliased Guiyom.Session.Context;
    type Windows is array (1 .. 12) of Guiyom.Widget.Window.Handle;
    first, second : Windows;
    left_ready, right_ready : Boolean := False;

    procedure cleanup is
    begin
      for i in first'range loop
        if not first(i).is_null then Guiyom.Widget.Window.destroy (first(i)); end if;
        if not second(i).is_null then Guiyom.Widget.Window.destroy (second(i)); end if;
      end loop;
      if left_ready then
        Fixture.finalize (left);
        left_ready := False;
      end if;
      if right_ready then
        Fixture.finalize (right);
        right_ready := False;
      end if;
    end cleanup;
  begin
    for cycle in 1 .. 8 loop
      Fixture.initialize (left);
      left_ready := True;
      Fixture.initialize (right);
      right_ready := True;
      for i in first'range loop
        first(i) := Guiyom.Widget.Window.create
          (left'unchecked_access, (32, 48), "Cocoa first owner");
        second(i) := Guiyom.Widget.Window.create
          (right'unchecked_access, (48, 32), "Cocoa second owner");
      end loop;
      declare
        deadline : constant Ada.Real_Time.Time :=
          Ada.Real_Time.Clock + Ada.Real_Time.seconds (3);
        ready : Boolean;
      begin
        loop
          Guiyom.Session.Tester.process_event_queue_opportunity_for_test (left);
          Guiyom.Session.Tester.process_event_queue_opportunity_for_test (right);
          ready := True;
          for i in first'range loop
            ready := ready and then
              Guiyom.Widget.Window.Tester.has_native_size (first(i)) and then
              Guiyom.Widget.Window.Tester.has_native_size (second(i));
          end loop;
          exit when ready or else Ada.Real_Time.Clock >= deadline;
          delay 0.001;
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter, ready,
           "Independent Cocoa Displays must deliver native metrics for every Window.");
      end;
      cleanup;
      declare
        a : constant Guiyom.Diagnostics.Snapshot := left.get_diagnostics_snapshot;
        b : constant Guiyom.Diagnostics.Snapshot := right.get_diagnostics_snapshot;
      begin
        Clair.Test.Assertions.assert_true
          (reporter,
           a.display_backend_crash_count = 0 and then
           b.display_backend_crash_count = 0 and then
           not a.display_terminal_failure.pending and then
           not b.display_terminal_failure.pending,
           "Repeated attachment/retirement must not leave native callback failures.");
      end;
    end loop;
  exception
    when others => cleanup; raise;
  end test_native_lifetimes;

  type Input_Results is record
    clicks, closes : Natural := 0;
    resizes : Natural := 0;
    key_presses, key_releases, key_cancels : Natural := 0;
    key : Guiyom.Events.Key_Event;
    button : Guiyom.Events.Mouse_Button_Event := (0, 0, Guiyom.Events.Left, others => <>);
    motion : Guiyom.Events.Mouse_Motion_Event := (0, 0);
    wheel : Guiyom.Events.Mouse_Wheel_Event := (0, 0, 0, 0, Guiyom.Events.Scroll_Lines);
  end record;
  package Input_Conversions is new System.Address_To_Access_Conversions (Input_Results);

  procedure clicked
    (sender : access Guiyom.Widget.Button.Object'class; user_data : System.Address)
  is
    pragma Unreferenced (sender);
    result : constant Input_Conversions.Object_Pointer := Input_Conversions.To_Pointer (user_data);
  begin
    result.clicks := result.clicks + 1;
  end clicked;

  function observed
    (sender : access Guiyom.Widget.Object'class;
     ev : access constant Guiyom.Events.Event; user_data : System.Address)
    return Boolean
  is
    pragma Unreferenced (sender);
    result : constant Input_Conversions.Object_Pointer := Input_Conversions.To_Pointer (user_data);
  begin
    case ev.kind is
      when Guiyom.Events.Mouse_Button_Press => result.button := ev.button;
      when Guiyom.Events.Mouse_Motion => result.motion := ev.motion;
      when Guiyom.Events.Mouse_Wheel => result.wheel := ev.wheel;
      when Guiyom.Events.Window_Close =>
        result.closes := result.closes + 1;
        return True; -- This input-observation fixture deliberately cancels close.
      when Guiyom.Events.Window_Resize => result.resizes := result.resizes + 1;
      when Guiyom.Events.Key_Press =>
        result.key_presses := result.key_presses + 1;
        result.key := ev.key;
      when Guiyom.Events.Key_Release =>
        result.key_releases := result.key_releases + 1;
        result.key := ev.key;
      when Guiyom.Events.Key_Cancel => result.key_cancels := result.key_cancels + 1;
      when others => null;
    end case;
    return False;
  end observed;

  function send_input
    (window : System.Address; action : Interfaces.C.int;
     x, y, dx, dy : Interfaces.C.double;
     modifiers : Interfaces.Unsigned_64 := 0) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_test_cocoa_input";
  function retain_native (window : System.Address; retain : Interfaces.C.int)
    return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_test_cocoa_retain";
  function send_native_resize_notification (window : System.Address)
    return Interfaces.C.int
    with Import, Convention => C,
         External_Name => "guiyom_test_cocoa_resize_notification";

  procedure test_native_input (reporter : in out Clair.Test.Reporter.Context) is
    session : aliased Guiyom.Session.Context;
    host : aliased Clair.Event_Loop.Context;
    source : Guiyom.Session.Event_Source.Context;
    session_ready, host_ready, registered : Boolean := False;
    windows : array (1 .. 2) of Guiyom.Widget.Window.Handle;
    native : array (1 .. 2) of System.Address := [others => System.Null_Address];
    results : aliased Input_Results;
    button : Guiyom.Widget.Button.Button_Access;
    flow : Guiyom.Widget.Layout.Flow.Flow_Access;
    row : Guiyom.Widget.Layout.Row.Row_Access;
    viewport : Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access;
    bar : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access;
    scroll : Guiyom.Widget.Scroll.Context_Access;
    x, y, bx, by : Guiyom.Coord;
    geometry : Guiyom.Rect;
    saturated, active, pointer_valid : Boolean;
    before : Guiyom.Coord;
    retained : Boolean := False;

    procedure check (status : Clair.Status.Code) is
    begin
      if status /= Clair.Status.OK then
        raise Program_Error with "Cocoa input host status:" & status'image;
      end if;
    end check;

    procedure pump (turns : Positive := 64) is
      dispatched : Boolean;
    begin
      for turn in 1 .. turns loop
        check (Clair.Event_Loop.iterate (host, 1, dispatched));
      end loop;
    end pump;

    procedure send
      (index : Positive; action : Interfaces.C.int;
       px, py : Guiyom.Coord := 0; dx, dy : Interfaces.C.double := 0.0;
       modifiers : Interfaces.Unsigned_64 := 0)
    is
      size : constant Guiyom.Rect :=
        Guiyom.Widget.Window.Tester.geometry_for_test (windows(index));
    begin
      -- Test input is in native bottom-left points; expected Widget geometry
      -- remains top-left logical coordinates, including Retina backing stores.
      if send_input (native(index), action, Interfaces.C.double(px),
                    Interfaces.C.double(size.height - py), dx, dy, modifiers) /= 0
      then
        raise Program_Error with "AppKit input injection failed";
      end if;
    end send;

    procedure cleanup is
    begin
      if registered then check (Guiyom.Event_Loop_Test_Support.unregister_or_fail_stop (source)); registered := False; end if;
      for window of windows loop
        if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      end loop;
      if session_ready then Fixture.finalize (session); session_ready := False; end if;
      if retained then
        if retain_native (native(1), 0) /= 0 then raise Program_Error; end if;
        retained := False;
      end if;
      if host_ready then check (Clair.Event_Loop.finalize (host)); host_ready := False; end if;
    end cleanup;
  begin
    Fixture.initialize (session);
    session_ready := True;
    check (Clair.Event_Loop.initialize (host));
    host_ready := True;
    registered := True; -- Cleanup obligation includes failed registration.
    check (Guiyom.Session.Event_Source.register
      (source, host'unchecked_access, session'unchecked_access));
    windows(2) := Guiyom.Widget.Window.create
      (session'unchecked_access, (320, 200), "Cocoa scroll input");
    windows(1) := Guiyom.Widget.Window.create
      (session'unchecked_access, (320, 200), "Cocoa pointer input",
       transient_for => windows(2));
    flow := Guiyom.Widget.Layout.Flow.create;
    flow.set_padding ((left => 23, top => 41, right => 0, bottom => 0));
    button := Guiyom.Widget.Button.create ("Native click");
    button.set_click_handler (clicked'access, results'address);
    flow.add_child (Guiyom.Widget.Widget_Access(button));
    windows(1).add_child (Guiyom.Widget.Widget_Access(flow));

    row := Guiyom.Widget.Layout.Row.create;
    viewport := Guiyom.Widget.Scroll_Viewport.create
      (horizontal => Guiyom.Widget.Scroll_Viewport.Constrained);
    declare
      text : String (1 .. 800);
    begin
      for i in 0 .. 99 loop text(i * 8 + 1 .. i * 8 + 8) := "content" & ASCII.LF; end loop;
      viewport.add_child (Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create (text)));
    end;
    scroll := viewport.get_vertical_scroll_context;
    bar := Guiyom.Widget.Scroll_Bar.create (Guiyom.Widget.Scroll_Bar.Vertical, scroll);
    row.add_child (Guiyom.Widget.Widget_Access(viewport));
    row.set_child_grow_weight (Guiyom.Widget.Widget_Access(viewport), 1);
    row.add_child (Guiyom.Widget.Widget_Access(bar));
    windows(2).add_child (Guiyom.Widget.Widget_Access(row));
    for window of windows loop
      window.add_listener (Guiyom.Events.Mouse_Button_Press, observed'access, results'address);
      window.add_listener (Guiyom.Events.Mouse_Motion, observed'access, results'address);
      window.add_listener (Guiyom.Events.Mouse_Wheel, observed'access, results'address);
      window.add_listener (Guiyom.Events.Window_Close, observed'access, results'address);
      window.set_visible (True);
    end loop;
    pump (256);
    for i in windows'range loop
      declare
        snapshot : Guiyom.Display.Resource_Snapshot;
      begin
        if not Guiyom.Session.Tester.get_display_for_test (session).snapshot_resource
          (windows(i).get_handle, snapshot)
        then
          raise Program_Error with "Cocoa input Window did not realize";
        end if;
        native(i) := snapshot.native_handle;
      end;
    end loop;
    button.get_absolute_position (x, y);
    x := x + button.get_width / 2;
    y := y + button.get_height / 2;
    send (1, 3, x, y);
    send (1, 1, x, y);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, button.is_pressed and then button.is_hovered and then results.clicks = 0,
       "AppKit motion/press must reach a nested Button through the registered Session source.");
    send (1, 2, x, y);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, results.clicks = 1 and then not button.is_pressed,
       "A native release must activate the Button exactly once.");
    send (1, 10, 17, 73, modifiers => 16#00120000#);
    send (1, 11, 17, 73);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, results.button.which = Guiyom.Events.Right and then
       results.button.x = 17 and then results.button.y = 73,
       "AppKit right-button identity and logical top-left coordinates must be preserved: " &
       results.button.which'image & results.button.x'image & results.button.y'image);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Events.is_standard_modifier_active
         (results.button.modifiers, Guiyom.Events.STANDARD_MOD_SHIFT) and then
       results.button.modifiers.model_active = 16#00120000#,
       "Queued AppKit press retains event-attached Shift/Command after an unmodified release.");
    send (1, 1, x, y);
    send (1, 4, -13, -19);
    send (1, 2, -13, -19);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, results.clicks = 1 and then not button.is_pressed and then
       results.motion.x = -13 and then results.motion.y = -19,
       "Outside drag/release must preserve signed coordinates and cancel activation.");

    send (1, 1, x, y);
    pump;
    send (1, 7);
    pump;
    Clair.Test.Assertions.assert_false
      (reporter, button.is_pressed, "Focus loss must cancel the entire nested capture chain.");
    send (1, 2, x, y);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, results.clicks = 1, "Cancelled input must not activate on a late release.");

    send (2, 5, 30, 60, dy => -1.0);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, scroll.get_offset = Guiyom.DEFAULT_SCROLL_STEP,
       "Native wheel routing must advance the actual Scroll_Viewport model by one line.");
    send (2, 6, 30, 60, dy => -0.25);
    send (2, 6, 30, 60, dy => -0.25);
    send (2, 6, 30, 60, dy => -0.25);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, scroll.get_offset = Guiyom.DEFAULT_SCROLL_STEP,
       "Sub-coordinate trackpad deltas must retain a bounded fractional remainder.");
    send (2, 6, 30, 60, dy => -0.25);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, scroll.get_offset = Guiyom.DEFAULT_SCROLL_STEP + 1,
       "Precise deltas must retain logical distance, independent of line size and scale.");
    bar.get_absolute_position (bx, by);
    geometry := bar.get_geometry;
    before := scroll.get_offset;
    send (2, 1, bx + geometry.width / 2, by + 4);
    send (2, 2, bx + geometry.width / 2, by + 4);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, scroll.get_offset < before, "Native Scroll_Bar arrow clicks must change its bound model.");
    scroll.set_offset (0);
    pump;
    send (2, 1, bx + geometry.width / 2, by + geometry.width + 4);
    send (2, 4, bx + geometry.width + 60, by + geometry.height - 30);
    send (2, 2, bx + geometry.width + 60, by + geometry.height - 30);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, scroll.get_offset > 0, "Native thumb dragging must retain capture outside the Scroll_Bar.");
    send (2, 1, bx + geometry.width / 2, by + 4);
    pump;
    send (2, 7);
    pump;
    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test (bar.all, active, pointer_valid);
    Clair.Test.Assertions.assert_false
      (reporter, active or pointer_valid, "Focus loss must stop captured Scroll_Bar repeat.");

    send (1, 1, x, y);
    pump;
    Guiyom.Session.Tester.saturate_event_queue_for_test
      (session, (kind => Guiyom.Events.None, others => <>), saturated);
    Clair.Test.Assertions.assert_true (reporter, saturated, "Input pressure fixture must fill the Session FIFO.");
    send (1, 2, x, y);
    for i in 1 .. 512 loop send (1, 3, x, y); end loop;
    send (2, 7);
    send (2, 9);
    pump (1_024);
    Clair.Test.Assertions.assert_true
      (reporter, not button.is_pressed and then results.clicks = 2 and then results.closes = 1,
       "Queue pressure must preserve release/activation and close exactly once, coalescing only motion.");
    send (1, 1, x, y);
    send (1, 2, x, y);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, results.clicks = 3, "Fresh input must follow the retained native observations.");

    windows(1).set_visible (False);
    pump;
    scroll.set_offset (200);
    send (2, 1, bx + geometry.width / 2, by + 4);
    pump;
    windows(1).set_modal (True);
    windows(1).set_visible (True);
    send (2, 7);
    pump;
    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test (bar.all, active, pointer_valid);
    Clair.Test.Assertions.assert_false
      (reporter, active or pointer_valid,
       "A new modal gate must still admit cancellation of the old Window's capture.");
    before := scroll.get_offset;
    send (2, 5, 30, 60, dy => -1.0);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, scroll.get_offset = before,
       "A modal Window must block native wheel input to its underlying parent.");
    send (1, 1, x, y);
    send (1, 2, x, y);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, results.clicks = 4,
       "The exact modal Window must accept input even when it was created before its parent.");

    if retain_native (native(1), 1) /= 0 then raise Program_Error; end if;
    retained := True;
    Guiyom.Widget.Window.destroy (windows(1));
    pump (256);
    if send_input (native(1), 7, 0.0, 0.0, 0.0, 0.0) /= 0 then raise Program_Error; end if;
    cleanup;
    declare
      diagnostics : constant Guiyom.Diagnostics.Snapshot := session.get_diagnostics_snapshot;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, diagnostics.display_backend_crash_count = 0 and then
         not diagnostics.display_terminal_failure.pending,
         "Native input and detached callback retirement must leave zero backend failures.");
    end;
  exception
    when others => cleanup; raise;
  end test_native_input;

  procedure test_native_input_bound (reporter : in out Clair.Test.Reporter.Context) is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle;
    snapshot : Guiyom.Display.Resource_Snapshot;
    ready, saturated : Boolean := False;
  begin
    Fixture.initialize (session);
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (80, 80), "Cocoa bounded input");
    window.set_visible (True);
    declare
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.seconds (3);
    begin
      loop
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
        ready := Guiyom.Widget.Window.Tester.has_native_size (window);
        exit when ready or else Ada.Real_Time.Clock >= deadline;
        delay 0.001;
      end loop;
    end;
    if not ready or else not Guiyom.Session.Tester.get_display_for_test (session).snapshot_resource
      (window.get_handle, snapshot)
    then
      raise Program_Error with "Cocoa input bound fixture did not realize";
    end if;
    Guiyom.Session.Tester.saturate_event_queue_for_test
      (session, (kind => Guiyom.Events.None, others => <>), saturated);
    if not saturated then raise Program_Error; end if;
    -- Wheel observations cannot be replaced by a latest-value shortcut.
    for i in 1 .. 300 loop
      if send_input (snapshot.native_handle, 5, 10.0, 10.0, 0.0, -1.0) /= 0 then
        raise Program_Error with "Cocoa bound injection failed";
      end if;
    end loop;
    declare
      display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Tester.get_display_for_test (session);
      failure : constant Guiyom.Display.Terminal_Failure_Snapshot :=
        display.get_terminal_failure;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, failure.pending and then display.get_backend_crash_count = 1,
         "Exhausted callback staging must publish one sticky terminal failure, never reset/drop silently.");
    end;
    -- Teardown must remain possible while the failed native input source is disabled.
    Guiyom.Widget.Window.destroy (window);
    Fixture.finalize (session);
  exception
    when others =>
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if not Guiyom.Session.is_closed (session) then Fixture.finalize (session); end if;
      raise;
  end test_native_input_bound;

  function send_key
    (window : System.Address; action : Interfaces.C.int;
     code : Interfaces.C.unsigned_short; modifiers : Interfaces.Unsigned_64;
     bytes : System.Address; length : Interfaces.C.size_t) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_test_cocoa_key";

  procedure test_native_keys (reporter : in out Clair.Test.Reporter.Context) is
    use Guiyom.Events;
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle;
    resource : Guiyom.Display.Resource_Snapshot;
    button : Guiyom.Widget.Button.Button_Access;
    result : aliased Input_Results;
    saturated : Boolean;

    procedure pump (turns : Positive := 128) is
    begin
      for turn in 1 .. turns loop
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
        delay 0.001;
      end loop;
    end pump;

    procedure send (action : Interfaces.C.int; text : String;
                    code : Interfaces.C.unsigned_short := 0;
                    modifiers : Interfaces.Unsigned_64 := 0) is
    begin
      if send_key (resource.native_handle, action, code, modifiers,
                   text'address, Interfaces.C.size_t(text'length)) /= 0
      then
        raise Program_Error with "AppKit key injection failed";
      end if;
    end send;

    procedure cleanup is
    begin
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if not Guiyom.Session.is_closed (session) then Fixture.finalize (session); end if;
    end cleanup;
  begin
    Fixture.initialize (session);
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (180, 80), "Cocoa keyboard input");
    button := Guiyom.Widget.Button.create ("Keyboard activation");
    button.set_click_handler (clicked'access, result'address);
    button.add_listener (Key_Press, observed'access, result'address);
    button.add_listener (Key_Release, observed'access, result'address);
    button.add_listener (Key_Cancel, observed'access, result'address);
    window.add_child (Guiyom.Widget.Widget_Access(button));
    window.set_visible (True);
    pump;
    if not Guiyom.Session.Tester.get_display_for_test (session).snapshot_resource
      (window.get_handle, resource) or else resource.native_handle = System.Null_Address
    then
      raise Program_Error with "Cocoa keyboard Window did not realize";
    end if;
    window.request_widget_focus (Guiyom.Widget.Widget_Access(button));
    send (1, " ", 49);
    for repeat in 1 .. 32 loop send (4, " ", 49); end loop;
    send (2, " ", 49);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, result.key_presses = 33 and then result.key_releases = 1 and then
       result.clicks = 1 and then not button.is_pressed,
       "Native key repeats preserve observations and activate a focused Button once on release.");

    send (1, "A", 0, 16#001E0000#);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, is_valid (result.key) and then
       result.key.source_key.model_id = COCOA_SOURCE_KEY_MODEL_V1 and then
       result.key.source_key.value = 0 and then
       result.key.logical_key.model_id = COCOA_LOGICAL_KEY_MODEL_V1 and then
       result.key.logical_key.value = Character'pos('A') and then
       result.key.modifiers.standard_known = STANDARD_MOD_ALL and then
       result.key.modifiers.standard_active = STANDARD_MOD_ALL and then
       result.key.modifiers.model_active = 16#001E0000#,
       "KeyCode zero, shifted logical scalar and Command/Option/Ctrl/Shift facts remain distinct.");
    send (2, "a", 0, 16#00100000#);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, result.key.source_key.value = 0 and then
       result.key.modifiers.standard_active = 0 and then
       result.key.modifiers.model_active = 16#00100000#,
       "Release preserves source identity despite changed logical/modifier observations; Command is not Ctrl.");

    for pass in 1 .. 2 loop
      send (1, (if pass = 1 then "" else "ab"));
      pump;
      Clair.Test.Assertions.assert_true
        (reporter, result.key.logical_key.coverage = Unavailable and then
         result.key.logical_key.standard = No_Standard_Key,
         "Empty/multi-scalar native character observations are not truncated to a logical key.");
    end loop;
    send (1, "😀");
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, result.key.logical_key.value = 16#1F600#,
       "One supplementary scalar survives the native UTF-16 observation.");
    send (1, String'(1 => ASCII.NUL));
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, result.key.logical_key.coverage = Complete and then
       result.key.logical_key.value = 0,
       "U+0000 is an available logical scalar, distinct from an empty observation.");
    declare
      presses : constant Natural := result.key_presses;
    begin
      send (3, "", 56, 16#00020000#);
      pump;
      Clair.Test.Assertions.assert_true
        (reporter, result.key_presses = presses and then result.key_cancels = 0,
         "flagsChanged does not fabricate an individual modifier transition.");
    end;

    Guiyom.Session.Tester.saturate_event_queue_for_test
      (session, (kind => None, others => <>), saturated);
    if not saturated then raise Program_Error; end if;
    send (1, " ", 49);
    send (2, " ", 49);
    pump (512);
    Clair.Test.Assertions.assert_true
      (reporter, result.clicks = 2 and then not button.is_pressed,
       "Session queue pressure retains discrete native key pairs exactly once.");
    send (1, " ", 49);
    pump;
    if send_input (resource.native_handle, 7, 0.0, 0.0, 0.0, 0.0) /= 0 then
      raise Program_Error;
    end if;
    pump;
    send (2, " ", 49);
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, result.clicks = 2 and then result.key_cancels = 0,
       "Focus loss retires activation without synthesizing Key_Cancel or a late click.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_native_keys;

  procedure test_native_keys_wait_for_caret
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package TE renames Guiyom.Widget.Text_Editor;
    package Tester renames Guiyom.Widget.Text_Editor.Tester;
    use type TE.Viewport_Status;
    use type TE.Text_Editor_Access;
    use type Guiyom.Text_Document.Status;
    use type Guiyom.Text_Input.Status;
    session : aliased Guiyom.Session.Context;
    host : aliased Clair.Event_Loop.Context;
    source : Guiyom.Session.Event_Source.Context;
    host_ready, registered : Boolean := False;
    window : Guiyom.Widget.Window.Handle;
    resource : Guiyom.Display.Resource_Snapshot;
    document : Guiyom.Text_Document.Context;
    document_status : Guiyom.Text_Document.Status;
    editor : TE.Text_Editor_Access := null;
    viewport_status : TE.Viewport_Status;
    snapshot : Guiyom.Text_Input.Snapshot;
    text_status : Guiyom.Text_Input.Status;
    result : aliased Input_Results;
    right : constant String := ""; -- AppKit NSRightArrowFunctionKey U+F703

    procedure check (status : Clair.Status.Code) is
    begin
      if status /= Clair.Status.OK then
        raise Program_Error with "Cocoa caret host status:" & status'image;
      end if;
    end check;

    procedure pump (turns : Positive := 64) is
      dispatched : Boolean;
    begin
      for turn in 1 .. turns loop
        check (Clair.Event_Loop.iterate (host, 1, dispatched));
      end loop;
    end pump;

    procedure cleanup is
    begin
      if editor /= null then
        Tester.resume_caret_staging_for_test (editor.all);
        for attempt in 1 .. 10_000 loop
          exit when Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
          pump (1);
        end loop;
      end if;
      if registered then
        check (Guiyom.Event_Loop_Test_Support.unregister_or_fail_stop (source));
        registered := False;
      end if;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
        editor := null;
      end if;
      if not Guiyom.Session.is_closed (session) then Fixture.finalize (session); end if;
      Guiyom.Text_Document.close (document);
      if host_ready then
        check (Clair.Event_Loop.finalize (host));
        host_ready := False;
      end if;
    end cleanup;
  begin
    Fixture.initialize (session);
    check (Clair.Event_Loop.initialize (host));
    host_ready := True;
    registered := True; -- Cleanup obligation includes failed registration.
    check (Guiyom.Session.Event_Source.register
      (source, host'unchecked_access, session'unchecked_access));
    Guiyom.Text_Document.Tester.open_synthetic
      (document, 6, "abcdef", False, document_status);
    if document_status /= Guiyom.Text_Document.Success then raise Program_Error; end if;
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (320, 100), "Cocoa ordered caret input");
    editor := TE.create (document);
    editor.set_visible (True);
    editor.add_listener (Guiyom.Events.Key_Press, observed'access, result'address);
    editor.add_listener (Guiyom.Events.Key_Release, observed'access, result'address);
    window.add_child (Guiyom.Widget.Widget_Access(editor));
    window.set_visible (True);
    pump;
    window.request_widget_focus (Guiyom.Widget.Widget_Access(editor));
    editor.set_viewport_anchor (0, 0, viewport_status);
    if viewport_status /= TE.Presented then
      raise Program_Error with "Cocoa caret setup: " & viewport_status'image;
    end if;
    editor.place_caret_at (0, 0, viewport_status);
    if viewport_status /= TE.Presented then
      raise Program_Error with "Cocoa caret setup: " & viewport_status'image;
    end if;
    if not Guiyom.Session.Tester.get_display_for_test (session).snapshot_resource
      (window.get_handle, resource)
    then
      raise Program_Error;
    end if;
    if send_input (resource.native_handle, 8, 0.0, 0.0, 0.0, 0.0) /= 0 then
      raise Program_Error;
    end if;
    pump;
    Tester.pause_next_caret_staging_for_test (editor.all);
    if send_key (resource.native_handle, 1, 124, 0, right'address, right'length) /= 0 then
      raise Program_Error;
    end if;
    pump;
    if not Tester.wait_for_caret_staging_pause_for_test (editor.all) then
      raise Program_Error with "Native caret worker did not reach the staging barrier";
    end if;
    if send_key (resource.native_handle, 2, 124, 0, right'address, right'length) /= 0 then
      raise Program_Error;
    end if;
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, result.key_releases = 1,
       "Unrelated dispatch must continue while a semantic caret worker is paused.");
    for repeat in 1 .. 2 loop
      if send_key (resource.native_handle, 1, 124, 0, right'address, right'length) /= 0 then
        raise Program_Error;
      end if;
    end loop;
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, Tester.wait_for_caret_staging_pause_for_test (editor.all) and then
       result.key_presses = 1,
       "Later native keys must remain staged while the first dispatched caret operation is unfinished; presses=" & result.key_presses'Image);
    Tester.resume_caret_staging_for_test (editor.all);
    pump (256);
    Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, result.key_presses = 3 and then text_status = Guiyom.Text_Input.Applied and then
       snapshot.selection.focus_offset = 3,
       "Worker completion must resume all retained native keys in order without losing rapid caret moves.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_native_keys_wait_for_caret;

  procedure test_native_text_recovery_independence
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Text_Input.Status;
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle;
    field : Guiyom.Widget.Text_Field.Text_Field_Access;
    resource : Guiyom.Display.Resource_Snapshot;
    probe : aliased Text_Probe;
    expired : Boolean := False with Atomic;
    status : Interfaces.C.int;
    procedure cleanup is
    begin
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if not Guiyom.Session.is_closed (session) then Fixture.finalize (session); end if;
    end cleanup;
  begin
    Fixture.initialize (session);
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (160, 80), "Cocoa native text lifetime");
    field := Guiyom.Widget.Text_Field.create ("abc");
    field.set_visible (True);
    window.add_child (Guiyom.Widget.Widget_Access(field));
    window.set_visible (True);
    for attempt in 1 .. 128 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      delay 0.001;
    end loop;
    window.request_widget_focus (Guiyom.Widget.Widget_Access(field));
    probe.display := Guiyom.Session.Tester.get_display_for_test (session);
    probe.window := window.get_handle;
    if not probe.display.snapshot_resource (probe.window, resource) or else
       send_input (resource.native_handle, 8, 0.0, 0.0, 0.0, 0.0) /= 0
    then
      raise Program_Error with "Native text fixture did not realize";
    end if;
    for attempt in 1 .. 128 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      delay 0.001;
    end loop;
    declare
      task blocker is
        entry hold;
        entry release;
      end blocker;
      task body blocker is
      begin
        accept hold do
          Guiyom.Session.Tester.lock_display_recovery_for_test (session);
        end hold;
        select
          accept release;
        or
          delay 2.0;
          expired := True;
        end select;
        Guiyom.Session.Tester.unlock_display_recovery_for_test (session);
      end blocker;
    begin
      blocker.hold;
      status := invoke (probe'address, exercise_native_text'access);
      begin
        blocker.release;
      exception
        when Tasking_Error => null; -- watchdog released a regressed blocking path
      end;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, not expired and then status = 0 and then
       probe.capture_status = Guiyom.Text_Input.Applied and then
       probe.apply_status = Guiyom.Text_Input.Applied,
       "Native main-thread text capture/commit must not wait for recovery's native join lock.");
    Clair.Test.Assertions.assert_true
      (reporter, field.get_text = "!abc" and then
       probe.stale_status = Guiyom.Text_Input.Stale_Revision,
       "Native transactions must edit once and preserve exact stale-revision rejection.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_native_text_recovery_independence;

  procedure test_native_composition (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Text_Input.Status;
    function keyboard_capture (window : System.Address; install : Interfaces.C.int)
      return Interfaces.C.int
      with Import, Convention => C, External_Name => "guiyom_test_cocoa_keyboard_capture";
    function roman_keys (window : System.Address) return Interfaces.C.int
      with Import, Convention => C, External_Name => "guiyom_test_cocoa_roman_keys";
    function text_client
      (window : System.Address; status : out Interfaces.C.int) return System.Address
      with Import, Convention => C, External_Name => "guiyom_test_cocoa_text_client";
    function text_input
      (client : System.Address; action : Interfaces.C.int;
       bytes : System.Address; length : Interfaces.C.size_t;
       start, count, anchor, selected : Interfaces.Unsigned_64) return Interfaces.C.int
      with Import, Convention => C, External_Name => "guiyom_test_cocoa_text";
    function text_ranges
      (client : System.Address; mark, marked, selection, selected : out Interfaces.Unsigned_64)
      return Interfaces.C.int
      with Import, Convention => C, External_Name => "guiyom_test_cocoa_text_ranges";
    session : aliased Guiyom.Session.Context;
    host : aliased Clair.Event_Loop.Context;
    source : Guiyom.Session.Event_Source.Context;
    host_ready, registered : Boolean := False;
    window : Guiyom.Widget.Window.Handle;
    field, other : Guiyom.Widget.Text_Field.Text_Field_Access;
    resource : Guiyom.Display.Resource_Snapshot;
    client, replacement : System.Address := System.Null_Address;
    native_status : Interfaces.C.int;
    snapshot : Guiyom.Text_Input.Snapshot;
    text_status : Guiyom.Text_Input.Status;
    before : Guiyom.Text_Input.Revision;
    mark, marked, selection, selected : Interfaces.Unsigned_64 := Interfaces.Unsigned_64'Last;
    results : aliased Input_Results;
    hangul : constant String := Character'Val (16#ED#) & Character'Val (16#95#) & Character'Val (16#9C#);
    emoji : constant String := Character'Val (16#F0#) & Character'Val (16#9F#) &
      Character'Val (16#98#) & Character'Val (16#80#);
    procedure check (status : Clair.Status.Code) is
    begin
      if status /= Clair.Status.OK then raise Program_Error with status'Image; end if;
    end check;
    procedure pump (attempts : Positive := 128) is
      dispatched : Boolean;
    begin
      for attempt in 1 .. attempts loop
        check (Clair.Event_Loop.iterate (host, 1, dispatched));
      end loop;
    end pump;
    procedure edit
      (target : System.Address; action : Interfaces.C.int; text : String := "";
       start : Interfaces.Unsigned_64 := Interfaces.Unsigned_64'Last;
       count, anchor, selected : Interfaces.Unsigned_64 := 0) is
    begin
      if text_input (target, action, text'Address, text'Length, start, count, anchor, selected) /= 0 then
        raise Program_Error with "Native text probe failed";
      end if;
    end edit;
    procedure cleanup is
    begin
      if client /= System.Null_Address then
        if retain_native (client, 0) /= 0 then raise Program_Error; end if;
        client := System.Null_Address;
      end if;
      if replacement /= System.Null_Address then
        if retain_native (replacement, 0) /= 0 then raise Program_Error; end if;
        replacement := System.Null_Address;
      end if;
      if registered then check (Guiyom.Event_Loop_Test_Support.unregister_or_fail_stop (source)); registered := False; end if;
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if not Guiyom.Session.is_closed (session) then Fixture.finalize (session); end if;
      if host_ready then check (Clair.Event_Loop.finalize (host)); host_ready := False; end if;
    end cleanup;
  begin
    Fixture.initialize (session);
    check (Clair.Event_Loop.initialize (host)); host_ready := True;
    registered := True; -- Cleanup obligation includes failed registration.
    check (Guiyom.Session.Event_Source.register
      (source, host'Unchecked_Access, session'Unchecked_Access));
    window := Guiyom.Widget.Window.create
      (session'Unchecked_Access, (320, 100), "Cocoa composition transactions");
    field := Guiyom.Widget.Text_Field.create ("ab"); field.set_visible (True);
    other := Guiyom.Widget.Text_Field.create ("other"); other.set_visible (True);
    field.add_listener (Guiyom.Events.Key_Press, observed'Access, results'Address);
    field.add_listener (Guiyom.Events.Key_Release, observed'Access, results'Address);
    window.add_child (Guiyom.Widget.Widget_Access (field));
    window.add_child (Guiyom.Widget.Widget_Access (other));
    window.set_visible (True);
    pump;
    window.request_widget_focus (Guiyom.Widget.Widget_Access (field));
    if not Guiyom.Session.Tester.get_display_for_test (session).snapshot_resource
      (window.get_handle, resource) or else
       send_input (resource.native_handle, 8, 0.0, 0.0, 0.0, 0.0) /= 0
    then raise Program_Error with "Native text fixture did not realize"; end if;
    pump;
    client := text_client (resource.native_handle, native_status);
    if client = System.Null_Address or else native_status /= 0 then
      raise Program_Error with "Native input context unavailable; status=" & native_status'Image;
    end if;
    edit (client, 2, hangul & emoji, anchor => 3);
    edit (client, 2, hangul & emoji, start => 2, count => 3, anchor => 3);
    field.capture_text_snapshot (snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied and then
       field.get_text = "ab" and then snapshot.composition.active and then
       snapshot.composition.selection.focus_offset = 7,
       "Cocoa marked text must stay separate and convert non-BMP selection to exact UTF-8 bytes.");
    native_status := text_ranges (client, mark, marked, selection, selected);
    Clair.Test.Assertions.assert_true
      (reporter, mark = 2 and then marked = 3 and then
       selection = 5 and then selected = 0,
       "Native marked/selected ranges must immediately use the bounded UTF-16 projection.");
    -- The native caret rectangle is derived from current layout publication,
    -- which can follow an already committed synchronous text transaction.
    -- Keep the same input client and bound the existing event-loop progress.
    if native_status /= 0 then
      for attempt in 1 .. 256 loop
        pump (1);
        native_status := text_ranges (client, mark, marked, selection, selected);
        exit when native_status = 0;
      end loop;
    end if;
    Clair.Test.Assertions.assert_true
      (reporter, native_status = 0 and then
       mark = 2 and then marked = 3 and then
       selection = 5 and then selected = 0,
       "Native candidate geometry must become valid after bounded layout publication.");
    before := snapshot.revision;
    edit (client, 1, "Z", start => 3, count => 2);
    field.capture_text_snapshot (snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, field.get_text = "ab" & hangul & "Z" and then
       not snapshot.composition.active and then snapshot.revision = before + 1,
       "Replacing part of marked text must preserve its prefix and commit one revision.");
    edit (client, 2, "xy", start => 0, count => 1, anchor => 2);
    edit (client, 1, "!", start => 3, count => 1);
    Clair.Test.Assertions.assert_true
      (reporter, field.get_text = "xyb!Z",
       "A disjoint native replacement must preserve the previously marked text atomically.");
    edit (client, 2, "q", anchor => 1);
    edit (client, 2, "UV", start => 0, count => 1, anchor => 2);
    field.capture_text_snapshot (snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, field.get_text = "xyb!qZ" and then snapshot.composition.active and then
       snapshot.composition.replacement_range.start_offset = 0 and then
       snapshot.composition.replacement_range.end_offset = 1,
       "Relocating the marked range must commit the prior mark and retain a separate new replacement.");
    edit (client, 3);
    edit (client, 2, hangul, anchor => 1);
    edit (client, 4);
    Clair.Test.Assertions.assert_true
      (reporter, field.get_text = "UVyb!qZ",
       "Unmark commits; explicit cancellation preserves the committed document.");
    window.request_widget_focus (Guiyom.Widget.Widget_Access (other));
    replacement := text_client (resource.native_handle, native_status);
    if replacement = System.Null_Address or else native_status /= 0 then
      raise Program_Error with "Native replacement input context unavailable; status=" & native_status'Image;
    end if;
    edit (client, 1, "late");
    Clair.Test.Assertions.assert_true
      (reporter, other.get_text = "other" and then field.get_text = "UVyb!qZ",
       "An old native client must not retarget after editor focus changes.");
    edit (replacement, 2, emoji, start => 0, count => 1, anchor => 2);
    edit (replacement, 2);
    other.capture_text_snapshot (snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, other.get_text = "ther" and then not snapshot.composition.active,
       "An empty marked replacement must delete the replaced selection and unmark, as AppKit does.");
    other.set_text ("changed");
    edit (replacement, 1, "stale");
    Clair.Test.Assertions.assert_true
      (reporter, other.get_text = "changed",
       "A native operation derived from an old revision must reject a programmatic edit race.");
    window.request_widget_focus (Guiyom.Widget.Widget_Access (field));
    pump;
    declare
      key : constant String := "k";
    begin
      if roman_keys (resource.native_handle) /= 0 or else
         send_key (resource.native_handle, 1, 40, 0, key'Address, key'Length) /= 0
      then raise Program_Error; end if;
    end;
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, field.get_text = "UVkyb!qZ" and then results.key_presses = 1,
       "AppKit key interpretation must insert exactly once while preserving the low-level observation.");
    declare
      key : constant String := "a";
    begin
      if send_key (resource.native_handle, 1, 0, 16#100000#, key'Address, key'Length) /= 0 then
        raise Program_Error;
      end if;
    end;
    pump;
    field.capture_text_snapshot (snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, snapshot.selection.anchor_offset = 0 and then snapshot.selection.focus_offset = 8,
       "Cocoa Command+A must select the editor document without pretending Command is Control.");
    declare
      key : constant String := [Character'Val (127)];
    begin
      if send_key (resource.native_handle, 1, 51, 0, key'Address, key'Length) /= 0 then
        raise Program_Error;
      end if;
    end;
    pump;
    Clair.Test.Assertions.assert_true
      (reporter, field.get_text = "" and then results.key_presses = 3,
       "An unconsumed native deletion command must reach the Widget default action once.");
    declare
      saturated : Boolean;
      key : constant String := " ";
      modifiers : constant Interfaces.Unsigned_64 := 16#040000#;
      presses : constant Natural := results.key_presses;
      releases : constant Natural := results.key_releases;
    begin
      if keyboard_capture (resource.native_handle, 1) /= 0 then raise Program_Error; end if;
      Guiyom.Session.Tester.saturate_event_queue_for_test
        (session, (kind => Guiyom.Events.None, others => <>), saturated);
      if not saturated or else
         send_key (resource.native_handle, 3, 59, modifiers, key'Address, 0) /= 0 or else
         send_key (resource.native_handle, 1, 49, modifiers, key'Address, key'Length) /= 0 or else
         send_key (resource.native_handle, 2, 49, modifiers, key'Address, key'Length) /= 0 or else
         send_key (resource.native_handle, 3, 59, 0, key'Address, 0) /= 0
      then raise Program_Error; end if;
      pump (512);
      Clair.Test.Assertions.assert_true
        (reporter, keyboard_capture (resource.native_handle, 0) = 0,
         "AppKit must receive Control press, Space down and Control release in order after queue pressure.");
      Clair.Test.Assertions.assert_true
        (reporter, results.key_presses = presses + 1 and then
         results.key_releases = releases + 1 and then field.get_text = "",
         "Native modifier delivery must not fabricate public keys or duplicate consumed text.");
    end;
    Guiyom.Widget.Window.destroy (window);
    edit (client, 1, "retired");
    edit (replacement, 1, "retired");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_native_composition;

  procedure test_native_projection (reporter : in out Clair.Test.Reporter.Context) is
    function probe return Interfaces.C.int
      with Import, Convention => C, External_Name => "guiyom_test_cocoa_projection";
    result : constant Interfaces.C.int := probe;
  begin
    Clair.Test.Assertions.assert_true
      (reporter, result = 0,
       "Asynchronous surrounding restaging must not rebase exposed UTF-16 ranges or committed callbacks above 4 GiB; probe=" & result'Image);
  end test_native_projection;

  procedure test_native_context_lifecycle (reporter : in out Clair.Test.Reporter.Context) is
    function probe return Interfaces.C.int
      with Import, Convention => C, External_Name => "guiyom_test_cocoa_context_lifecycle";
    result : constant Interfaces.C.int := probe;
  begin
    Clair.Test.Assertions.assert_true
      (reporter, result = 0,
       "Native context replacement must pass through AppKit responder lifetime without stable-context churn:" & result'Image);
  end test_native_context_lifecycle;

  procedure test_native_text_rejection (reporter : in out Clair.Test.Reporter.Context)
  is
    function text_client
      (window : System.Address; status : out Interfaces.C.int) return System.Address
      with Import, Convention => C, External_Name => "guiyom_test_cocoa_text_client";
    function invalid_text (client : System.Address; action : Interfaces.C.int) return Interfaces.C.int
      with Import, Convention => C, External_Name => "guiyom_test_cocoa_invalid_text";
  begin
    for rejection in 1 .. 3 loop
      declare
        session : aliased Guiyom.Session.Context;
        window : Guiyom.Widget.Window.Handle;
        field : Guiyom.Widget.Text_Field.Text_Field_Access;
        resource : Guiyom.Display.Resource_Snapshot;
        client : System.Address := System.Null_Address;
        native_status : Interfaces.C.int;
        procedure cleanup is
        begin
          if client /= System.Null_Address then
            if retain_native (client, 0) /= 0 then raise Program_Error; end if;
            client := System.Null_Address;
          end if;
          if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
          if not Guiyom.Session.is_closed (session) then Fixture.finalize (session); end if;
        end cleanup;
      begin
        Fixture.initialize (session);
        window := Guiyom.Widget.Window.create
          (session'Unchecked_Access, (160, 80), "Cocoa text rejection");
        field := Guiyom.Widget.Text_Field.create ("safe"); field.set_visible (True);
        window.add_child (Guiyom.Widget.Widget_Access (field));
        -- Payload rejection needs an exact logical editor, not a desktop focus
        -- grant. Keep the native Window hidden so asynchronous AppKit key-window
        -- notifications cannot invalidate the fixture between setup and use.
        declare
          deadline : constant Ada.Real_Time.Time :=
            Ada.Real_Time.Clock + Ada.Real_Time.Seconds (3);
          ready : Boolean := False;
        begin
          loop
            Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
            ready := Guiyom.Widget.Window.Tester.is_realized (window) and then
              Guiyom.Session.Tester.get_display_for_test (session).snapshot_resource
                (window.get_handle, resource);
            exit when ready or else Ada.Real_Time.Clock >= deadline;
            delay 0.001;
          end loop;
          if not ready then
            raise Program_Error with "Cocoa rejection Window did not realize; action=" & rejection'Image;
          end if;
        end;
        window.request_widget_focus (Guiyom.Widget.Widget_Access (field));
        declare
          focus : aliased Guiyom.Events.Event :=
            (kind => Guiyom.Events.Focus_Out, others => <>);
        begin
          Guiyom.Widget.Window.Tester.dispatch_event_for_test
            (window, focus.kind, focus'Access);
          client := text_client (resource.native_handle, native_status);
          Clair.Test.Assertions.assert_true
            (reporter, client = System.Null_Address and then
             native_status = Guiyom.Text_Input.Status'Pos (Guiyom.Text_Input.Stale_Activation) and then
             not Guiyom.Session.Tester.get_display_for_test (session).get_terminal_failure.pending,
             "An unfocused editor must reject native client admission without a backend failure.");
          if client /= System.Null_Address then
            if retain_native (client, 0) /= 0 then raise Program_Error; end if;
            client := System.Null_Address;
          end if;
          focus := (kind => Guiyom.Events.Focus_In, others => <>);
          Guiyom.Widget.Window.Tester.dispatch_event_for_test
            (window, focus.kind, focus'Access);
        end;
        client := text_client (resource.native_handle, native_status);
        if client = System.Null_Address or else native_status /= 0 then
          raise Program_Error with "Cocoa rejection fixture has no input client; action=" &
            rejection'Image & "; status=" & native_status'Image;
        end if;
        if invalid_text (client, Interfaces.C.int (rejection)) /= 0 then
          raise Program_Error with "Cocoa rejection probe failed; action=" & rejection'Image;
        end if;
        declare
          display : constant access Guiyom.Display.Context'Class :=
            Guiyom.Session.Tester.get_display_for_test (session);
        begin
          Clair.Test.Assertions.assert_true
            (reporter, field.get_text = "safe" and then
             display.get_terminal_failure.pending and then display.get_backend_crash_count = 1,
             "Invalid scalar boundary or text/attribute exhaustion must reject atomically and publish one explicit failure.");
        end;
        cleanup;
      exception
        when others => cleanup; raise;
      end;
    end loop;
  end test_native_text_rejection;

  procedure test_native_window_retirement (reporter : in out Clair.Test.Reporter.Context)
  is
    function window_visible (window : System.Address) return Interfaces.C.int
      with Import, Convention => C, External_Name => "guiyom_test_cocoa_window_visible";
    function visible_windows return Interfaces.C.int
      with Import, Convention => C, External_Name => "guiyom_test_cocoa_visible_windows";
    session : aliased Guiyom.Session.Context;
    host : aliased Clair.Event_Loop.Context;
    source : Guiyom.Session.Event_Source.Context;
    host_ready, registered : Boolean := False;
    dispatched : Boolean;
    window : Guiyom.Widget.Window.Handle;
    resource : Guiyom.Display.Resource_Snapshot;
    visible : Boolean := False;
    procedure check (status : Clair.Status.Code) is
    begin
      if status /= Clair.Status.OK then
        raise Program_Error with "Cocoa activation host status:" & status'image;
      end if;
    end check;

    procedure cleanup is
    begin
      if registered then
        check (Guiyom.Event_Loop_Test_Support.unregister_or_fail_stop (source)); registered := False;
      end if;
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if not Guiyom.Session.is_closed (session) then Fixture.finalize (session); end if;
      if host_ready then check (Clair.Event_Loop.finalize (host)); host_ready := False; end if;
    end cleanup;
  begin
    Clair.Test.Assertions.assert_true
      (reporter, visible_windows = 0,
       "Earlier Cocoa scenarios must retire every visible native Window.");
    Fixture.initialize (session);
    check (Clair.Event_Loop.initialize (host)); host_ready := True;
    registered := True; -- Cleanup obligation includes failed registration.
    check (Guiyom.Session.Event_Source.register
      (source, host'unchecked_access, session'unchecked_access));
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (160, 80), "Cocoa activation");
    window.set_visible (True);
    for attempt in 1 .. 2_000 loop
      check (Clair.Event_Loop.iterate (host, 1, dispatched));
      if Guiyom.Session.Tester.get_display_for_test (session).snapshot_resource
        (window.get_handle, resource)
      then
        visible := window_visible (resource.native_handle) /= 0;
        exit when visible;
      end if;
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, visible,
       "Show must realize a visible native Window eligible for key focus.");
    cleanup;
    Clair.Test.Assertions.assert_true
      (reporter, visible_windows = 0,
       "Native teardown must leave no test Window visible.");
  exception
    when others =>
      cleanup; raise;
  end test_native_window_retirement;

  procedure test_native_about_fixed_size
    (reporter : in out Clair.Test.Reporter.Context)
  is
    function resize_state (window : System.Address) return Interfaces.C.int
      with Import, Convention => C,
           External_Name => "guiyom_test_cocoa_resize_state";
    session : aliased Guiyom.Session.Context;
    host : aliased Clair.Event_Loop.Context;
    source : Guiyom.Session.Event_Source.Context;
    host_ready, registered : Boolean := False;
    dispatched : Boolean;
    ordinary, about : Guiyom.Widget.Window.Handle;
    ordinary_resource, about_resource : Guiyom.Display.Resource_Snapshot;
    ordinary_state, about_state : Interfaces.C.int := -1;
    expected : Interfaces.C.int;
    accepted : Boolean;

    procedure check (status : Clair.Status.Code) is
    begin
      if status /= Clair.Status.OK then
        raise Program_Error with "Cocoa fixed About host status:" & status'image;
      end if;
    end check;

    procedure cleanup is
    begin
      if registered then
        check (Guiyom.Event_Loop_Test_Support.unregister_or_fail_stop (source));
        registered := False;
      end if;
      if not about.is_null then Guiyom.Widget.Window.destroy (about); end if;
      if not ordinary.is_null then Guiyom.Widget.Window.destroy (ordinary); end if;
      if not Guiyom.Session.is_closed (session) then Fixture.finalize (session); end if;
      if host_ready then check (Clair.Event_Loop.finalize (host)); host_ready := False; end if;
    end cleanup;
  begin
    Fixture.initialize (session);
    check (Clair.Event_Loop.initialize (host)); host_ready := True;
    registered := True; -- Cleanup obligation includes failed registration.
    check (Guiyom.Session.Event_Source.register
      (source, host'unchecked_access, session'unchecked_access));
    ordinary := Guiyom.Widget.Window.create
      (session'unchecked_access, (320, 240), "Ordinary Cocoa resize");
    ordinary.set_visible (True);
    about := Guiyom.Widget.About_Dialog.create
      (context => session'unchecked_access,
       application_name => "Guiyom native fixed-size");
    Clair.Test.Assertions.assert_true
      (reporter, ordinary.is_resizable and then not about.is_resizable,
       "Ordinary Window and About must retain their distinct LCBS resize policies.");

    for phase in 1 .. 3 loop
      case phase is
        when 1 => expected := 3;
        when 2 =>
          accepted := ordinary.set_resizable (False);
          Clair.Test.Assertions.assert_true
            (reporter, accepted, "Cocoa must accept disabling ordinary Window resizing.");
          expected := 0;
        when 3 =>
          accepted := ordinary.set_resizable (True);
          Clair.Test.Assertions.assert_true
            (reporter, accepted, "Cocoa must accept restoring ordinary Window resizing.");
          expected := 3;
      end case;

      ordinary_state := -1;
      about_state := -1;
      for attempt in 1 .. 2_000 loop
        check (Clair.Event_Loop.iterate (host, 1, dispatched));
        if Guiyom.Session.Tester.get_display_for_test (session).snapshot_resource
          (ordinary.get_handle, ordinary_resource) and then
           Guiyom.Session.Tester.get_display_for_test (session).snapshot_resource
          (about.get_handle, about_resource) and then
           ordinary_resource.native_handle /= System.Null_Address and then
           about_resource.native_handle /= System.Null_Address
        then
          ordinary_state := resize_state (ordinary_resource.native_handle);
          about_state := resize_state (about_resource.native_handle);
          exit when ordinary_state = expected and then about_state = 0;
        end if;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, ordinary_state = expected and then about_state = 0,
         "Native Cocoa resize style and zoom button must honor fixed About " &
         "and an independent ordinary Window across policy transitions.");
    end loop;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_about_fixed_size;

  procedure test_native_restart (reporter : in out Clair.Test.Reporter.Context) is
    queue : aliased Guiyom.Events.Queue.Context;
    relay : aliased Guiyom.Display_Commands.Channel.Relay;
    producer : aliased Guiyom.Display_Commands.Channel.Producer;
    consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels : aliased Guiyom.Display_Channels.Bundle :=
      (consumer'Unchecked_Access, queue'Unchecked_Access, ordinary_presentation => null);
    display : Guiyom.Display.Cocoa.Context;
    bound : Boolean := False;
    status : Clair.Status.Code;
    procedure cleanup is
    begin
      if bound then display.shutdown; end if;
      Guiyom.Display_Commands.Channel.finalize (relay'Unchecked_Access, producer, consumer);
      status := Guiyom.Events.Queue.finalize (queue);
      if status /= Clair.Status.OK then raise Program_Error; end if;
    end cleanup;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 16);
    if status /= Clair.Status.OK then raise Program_Error; end if;
    Guiyom.Display_Commands.Channel.initialize (relay'Unchecked_Access, producer, consumer);
    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (display));
    Guiyom.Display.Channel_Binding.bind (display, channels'Unchecked_Access);
    bound := True;
    display.startup;
    Guiyom.Display.Cocoa.Tester.stage_unfinished_dispatch (display);
    display.shutdown;
    display.startup;
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Display.Cocoa.Tester.input_is_idle (display),
       "A restarted native executor must not await an abandoned delivery from its prior lifetime.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_native_restart;

  procedure test_native_service_fault_and_detach_borrow
    (reporter : in out Clair.Test.Reporter.Context) is
    queue : aliased Guiyom.Events.Queue.Context;
    relay : aliased Guiyom.Display_Commands.Channel.Relay;
    producer : aliased Guiyom.Display_Commands.Channel.Producer;
    consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels : aliased Guiyom.Display_Channels.Bundle :=
      (consumer'Unchecked_Access, queue'Unchecked_Access, ordinary_presentation => null);
    display : Guiyom.Display.Cocoa.Context;
    bound : Boolean := False;
    queue_ready : Boolean := False;
    channels_ready : Boolean := False;
    held : Boolean := False;
    worker_started : Boolean := False with Atomic;
    worker_finished : Boolean := False with Atomic;
    worker_failed : Boolean := False with Atomic;
    status : Clair.Status.Code;
    failure : Guiyom.Display.Terminal_Failure_Snapshot;

    procedure release_hold is
    begin
      if held then
        Guiyom.Display.Cocoa.Tester.release_native_service_for_test (display);
        held := False;
      end if;
    end release_hold;

    procedure cleanup is
    begin
      release_hold;
      if bound then
        display.shutdown;
        bound := False;
      end if;
      if channels_ready then
        Guiyom.Display_Commands.Channel.finalize
          (relay'Unchecked_Access, producer, consumer);
        channels_ready := False;
      end if;
      if queue_ready then
        status := Guiyom.Events.Queue.finalize (queue);
        if status /= Clair.Status.OK then
          raise Program_Error with "Cocoa native fault queue teardown failed";
        end if;
        queue_ready := False;
      end if;
    end cleanup;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 16);
    if status /= Clair.Status.OK then
      raise Program_Error with "Cocoa native fault queue initialize failed";
    end if;
    queue_ready := True;
    Guiyom.Display_Commands.Channel.initialize
      (relay'Unchecked_Access, producer, consumer);
    channels_ready := True;
    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (display));
    Guiyom.Display.Channel_Binding.bind (display, channels'Unchecked_Access);
    bound := True;
    display.startup;
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Display.Cocoa.Tester.native_source_attached_for_test (display),
       "Cocoa fault probe requires a real CFFileDescriptor main-run-loop source.");

    Guiyom.Display.Cocoa.Tester.hold_next_native_service_for_test (display);
    held := True;
    for attempt in 1 .. 2_000 loop
      exit when Guiyom.Display.Cocoa.Tester.native_service_is_held_for_test (display);
      delay 0.001;
    end loop;
    if not Guiyom.Display.Cocoa.Tester.native_service_is_held_for_test (display)
    then
      raise Program_Error with "Native Cocoa callback did not enter hold gate";
    end if;

    declare
      task Shutdown_Worker is
        entry start;
      end Shutdown_Worker;

      task body Shutdown_Worker is
      begin
        accept start;
        worker_started := True;
        begin
          display.shutdown;
        exception
          when others => worker_failed := True;
        end;
        worker_finished := True;
      end Shutdown_Worker;
    begin
      Shutdown_Worker.start;
      for attempt in 1 .. 2_000 loop
        exit when Guiyom.Display.Cocoa.Tester.shutdown_requested_for_test (display)
          or else worker_finished;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter,
         worker_started and then
         Guiyom.Display.Cocoa.Tester.shutdown_requested_for_test (display)
         and then not worker_finished and then
         Guiyom.Display.Cocoa.Tester.native_service_is_held_for_test (display),
         "Cocoa owner shutdown must wait behind its in-flight main "
         & "CFRunLoop source callback before native attachment retirement.");

      -- This is a real AppKit/CFFileDescriptor service exception, caught
      -- inside the Ada callback and classified as a typed resource failure.
      -- A failed source must not be rearmed before main-thread detach.
      Guiyom.Display.Cocoa.Tester.fail_native_service_resource_for_test (display);
      release_hold;
      for attempt in 1 .. 3_000 loop
        exit when worker_finished;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, worker_finished and then not worker_failed,
         "Cocoa callback must return and detach before shutdown completes.");
    exception
      when others =>
        release_hold;
        raise;
    end;

    failure := display.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       failure.valid and then failure.pending and then
       failure.generation = 1 and then
       failure.code = Integer (Clair.Status.OUT_OF_MEMORY) and then
       display.get_backend_crash_count = 1 and then
       display.get_callback_boundary_failure_count = 0,
       "Cocoa main-run-loop service resource failure must publish one "
       & "sticky, explicitly typed terminal generation.");
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Display.Cocoa.Tester.native_source_attached_for_test (display),
       "Cocoa shutdown must invalidate its CFRunLoop source after callback "
       & "return, before releasing the Display's borrowed transport.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_service_fault_and_detach_borrow;

  procedure test_session_owned_native_callback_retirement
    (reporter : in out Clair.Test.Reporter.Context) is
    session : aliased Guiyom.Session.Context;
    session_ready : Boolean := False;
    display : access Guiyom.Display.Context'class := null;
    hold_armed : Boolean := False;
    finalizer_started : Boolean := False with Atomic;
    finalizer_finished : Boolean := False with Atomic;
    finalizer_succeeded : Boolean := False with Atomic;
    finalizer_failed : Boolean := False with Atomic;

    procedure release_hold is
    begin
      if hold_armed then
        -- The finalizer may physically release the Display on success:
        -- never dereference a possibly reclaimed native callback owner.
        if not finalizer_succeeded and then display /= null then
          Guiyom.Display.Cocoa.Tester.release_native_service_for_test
            (Guiyom.Display.Cocoa.Context (display.all));
        end if;
        hold_armed := False;
      end if;
    end release_hold;

    procedure cleanup is
    begin
      release_hold;
      if session_ready then
        Fixture.finalize (session);
        session_ready := False;
      end if;
    end cleanup;
  begin
    Fixture.initialize (session);
    session_ready := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);
    if display = null or else
       not (display.all in Guiyom.Display.Cocoa.Context'class)
    then
      raise Program_Error with "Cocoa callback retirement requires native Display";
    end if;

    Guiyom.Display.Cocoa.Tester.hold_next_native_service_for_test
      (Guiyom.Display.Cocoa.Context (display.all));
    hold_armed := True;
    declare
      entered : Boolean := False;
    begin
      for attempt in 1 .. 2_000 loop
        entered := Guiyom.Display.Cocoa.Tester.native_service_is_held_for_test
          (Guiyom.Display.Cocoa.Context (display.all));
        exit when entered;
        delay 0.001;
      end loop;
      if not entered then
        raise Program_Error with "Cocoa Session CFRunLoop source did not enter";
      end if;
    end;

    declare
      task Finalizer is
        entry start;
      end Finalizer;

      task body Finalizer is
      begin
        accept start;
        finalizer_started := True;
        begin
          Fixture.finalize (session);
          finalizer_succeeded := True;
        exception
          when others => finalizer_failed := True;
        end;
        finalizer_finished := True;
      end Finalizer;
    begin
      Finalizer.start;
      declare
        shutdown_entered : Boolean := False;
      begin
        for attempt in 1 .. 2_000 loop
          exit when finalizer_finished;
          shutdown_entered :=
            Guiyom.Display.Cocoa.Tester.shutdown_requested_for_test
              (Guiyom.Display.Cocoa.Context (display.all));
          exit when shutdown_entered;
          delay 0.001;
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter,
           finalizer_started and then shutdown_entered and then
           not finalizer_finished and then
           Guiyom.Display.Cocoa.Tester.native_service_is_held_for_test
             (Guiyom.Display.Cocoa.Context (display.all)),
           "Session teardown must enter Cocoa shutdown while its real "
           & "CFRunLoop callback still borrows the Display.");
      end;

      Guiyom.Display.Cocoa.Tester.fail_native_service_resource_for_test
        (Guiyom.Display.Cocoa.Context (display.all));
      release_hold;
      for attempt in 1 .. 3_000 loop
        exit when finalizer_finished;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, finalizer_finished and then finalizer_succeeded
         and then not finalizer_failed,
         "Cocoa Session must not release its Display and Runtime owner "
         & "until the native callback has returned and detached.");
    exception
      when others =>
        release_hold;
        raise;
    end;

    -- The borrowed Display storage was physically released by Fixture.
    -- Inspect only the Session-owned retained diagnostic from this point.
    session_ready := False;
    declare
      report : constant Guiyom.Diagnostics.Snapshot :=
        session.get_diagnostics_snapshot;
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Session.is_closed (session) and then
         report.display_backend_crash_count = 1 and then
         report.display_terminal_failure.valid and then
         report.display_terminal_failure.pending and then
         report.display_terminal_failure.code =
           Integer (Clair.Status.OUT_OF_MEMORY),
         "Session-owned Cocoa source failure must survive physical Display "
         & "reclamation as one typed terminal diagnostic.");
    end;
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_session_owned_native_callback_retirement;

  procedure reject_live_cocoa_reconnect_startup
    (display : in out Guiyom.Display.Context'class) is
    pragma Unreferenced (display);
  begin
    raise Storage_Error with "Injected Cocoa reconnect resource exhaustion";
  end reject_live_cocoa_reconnect_startup;

  procedure test_live_cocoa_executor_failure_recovery
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first, peer : aliased Guiyom.Session.Context;
    first_owner : aliased Cocoa_Runtime.Owner;
    first_runtime : Cocoa_Runtime.Runtime_Access := null;
    first_owner_ready : Boolean := False;
    first_ready, peer_ready : Boolean := False;
    status : Clair.Status.Code;
    win : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    peer_win : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    label : Guiyom.Widget.Label.Label_Access := null;
    display : access Guiyom.Display.Context'class := null;
    fault : Guiyom.Display.Terminal_Failure_Snapshot;
    resource : Guiyom.Display.Resource_Snapshot;
    retired_native : System.Address := System.Null_Address;
    retired_native_retained : Boolean := False;
    first_events, peer_events : aliased Input_Results;
    before_first, before_peer, before_resize : Natural;
    detached, restored, callback_held : Boolean := False;
    hold_armed : Boolean := False;
    constraints : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
       vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));

    procedure release_hold is
    begin
      if hold_armed then
        -- No Session recovery opportunity has run while this pointer is
        -- borrowed. After recovery begins it is never touched again.
        Guiyom.Display.Cocoa.Tester.release_native_service_for_test
          (Guiyom.Display.Cocoa.Context (display.all));
        hold_armed := False;
      end if;
    end release_hold;

    procedure cleanup is
    begin
      release_hold;
      if first_ready then
        Guiyom.Session.Tester.set_display_startup_hook (first, null);
      end if;
      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
        label := null;
      end if;
      if not peer_win.is_null then
        Guiyom.Widget.Window.destroy (peer_win);
      end if;
      if first_ready then
        Guiyom.Session.finalize (first);
        first_ready := False;
      end if;
      if first_owner_ready then
        status := Cocoa_Runtime.finalize (first_owner);
        if status /= Clair.Status.OK then
          raise Program_Error with
            "Cocoa recovered Runtime cannot release its Providers:" &
            status'image;
        end if;
        first_owner_ready := False;
      end if;
      if peer_ready then
        Fixture.finalize (peer);
        peer_ready := False;
      end if;
      if retired_native_retained then
        if retain_native (retired_native, 0) /= 0 then
          raise Program_Error with "Cocoa retained old native Window release failed";
        end if;
        retired_native_retained := False;
        retired_native := System.Null_Address;
      end if;
    end cleanup;
  begin
    status := Cocoa_Runtime.initialize (first_owner);
    if status /= Clair.Status.OK then
      raise Program_Error with "TS09m Runtime owner initialization failed";
    end if;
    first_owner_ready := True;
    first_runtime := Cocoa_Runtime.get_runtime (first_owner);
    Guiyom.Session.initialize (first, first_runtime.all);
    first_ready := True;
    Fixture.initialize (peer);
    peer_ready := True;
    display := Guiyom.Session.Tester.get_display_for_test (first);
    if display = null or else
      not (display.all in Guiyom.Display.Cocoa.Context'class)
    then
      raise Program_Error with "Live recovery requires a concrete Cocoa Display";
    end if;

    win := Guiyom.Widget.Window.create
      (first'unchecked_access, (320, 240), "Cocoa live executor recovery");
    label := Guiyom.Widget.Label.create ("before");
    win.add_child (Guiyom.Widget.Widget_Access (label));
    win.add_listener (Guiyom.Events.Window_Close, observed'access, first_events'address);
    win.add_listener (Guiyom.Events.Window_Resize, observed'access, first_events'address);
    win.set_visible (True);
    peer_win := Guiyom.Widget.Window.create
      (peer'unchecked_access, (180, 100), "Independent Cocoa live owner");
    peer_win.add_listener (Guiyom.Events.Window_Close, observed'access, peer_events'address);
    peer_win.add_listener (Guiyom.Events.Window_Resize, observed'access, peer_events'address);
    peer_win.set_visible (True);

    for attempt in 1 .. 2_000 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (peer);
      exit when Guiyom.Widget.Window.Tester.is_realized (win) and then
        Guiyom.Widget.Window.Tester.is_realized (peer_win);
      delay 0.001;
    end loop;
    if not Guiyom.Widget.Window.Tester.is_realized (win) or else
       not Guiyom.Widget.Window.Tester.is_realized (peer_win)
    then
      raise Program_Error with "Cocoa live recovery Window did not realize";
    end if;

    if not display.snapshot_resource (win.get_handle, resource) or else
       resource.native_handle = System.Null_Address
    then
      raise Program_Error with "Cocoa recovery stale-source fixture has no Window";
    end if;
    retired_native := resource.native_handle;
    if retain_native (retired_native, 1) /= 0 then
      raise Program_Error with "Cannot retain old Cocoa NSWindow across recovery";
    end if;
    retired_native_retained := True;

    Guiyom.Session.Tester.set_display_startup_hook
      (first, reject_live_cocoa_reconnect_startup'access);
    Guiyom.Display.Cocoa.Tester.hold_next_native_service_for_test
      (Guiyom.Display.Cocoa.Context (display.all));
    hold_armed := True;
    for attempt in 1 .. 2_000 loop
      callback_held :=
        Guiyom.Display.Cocoa.Tester.native_service_is_held_for_test
          (Guiyom.Display.Cocoa.Context (display.all));
      exit when callback_held;
      delay 0.001;
    end loop;
    if not callback_held then
      raise Program_Error with "Cocoa native CFRunLoop service did not enter";
    end if;
    Guiyom.Display.Cocoa.Tester.fail_native_service_resource_for_test
      (Guiyom.Display.Cocoa.Context (display.all));
    release_hold;

    -- First observe the native fault before any Session recovery may free
    -- the borrowed Display. This is the real CFFileDescriptor callback.
    for attempt in 1 .. 2_000 loop
      fault := display.get_terminal_failure;
      exit when fault.pending;
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       fault.valid and then fault.pending and then fault.generation = 1
       and then fault.code = Integer (Clair.Status.OUT_OF_MEMORY)
       and then display.get_backend_crash_count = 1
       and then display.get_callback_boundary_failure_count = 0,
       "Native Cocoa CFRunLoop resource failure must publish exactly one "
       & "typed terminal generation without escaping through AppKit.");

    -- This consumes the terminal generation and hands responsibility to
    -- the existing Session recovery task. Never dereference display again.
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.has_live_display_recovery_task (first),
       "A running Cocoa Session must acquire a real Display recovery owner.");

    for attempt in 1 .. 600 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
      detached :=
        Guiyom.Session.Tester.display_recovery_attempt_count (first) > 0
        and then
        Guiyom.Session.Tester.display_instance_is_absent_for_test (first);
      exit when detached;
      delay 0.005;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       detached and then
       Guiyom.Session.Tester.has_live_display_recovery_task (first),
       "Cocoa failed reconnect must detach the retired source/Display and "
       & "keep one bounded retry owner.");

    for revision in 1 .. 8 loop
      label.set_text ("Cocoa native executor absent" & revision'image);
      label.measure (constraints);
      Clair.Test.Assertions.assert_true
        (reporter, label.get_measure_result.preferred.width > 0,
         "A retained Cocoa Widget must measure and update its cached LCBS "
         & "state while the native Display is absent.");
    end loop;
    win.set_visible (False);
    win.set_modal (True);
    win.set_visible (True);
    Clair.Test.Assertions.assert_true
      (reporter, win.is_visible and then win.is_modal,
       "Cocoa Window logical modality/show must progress during reconnect.");

    -- A healthy peer still owns independent native execution throughout.
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (peer);
    Clair.Test.Assertions.assert_true
      (reporter,
       not peer_win.is_null and then
       Guiyom.Widget.Window.Tester.is_realized (peer_win) and then
       not Guiyom.Session.is_closed (peer),
       "A lost Cocoa Display may not block a second Session.");

    -- Stop injecting startup exhaustion. One existing recovery tick must
    -- recreate the concrete Display and reconcile *current* logical state.
    Guiyom.Session.Tester.set_display_startup_hook (first, null);
    for attempt in 1 .. 1_400 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
      if not Guiyom.Session.Tester.display_instance_is_absent_for_test (first)
      then
        declare
          replacement : constant access Guiyom.Display.Context'class :=
            Guiyom.Session.Tester.get_display_for_test (first);
        begin
          restored := replacement /= null and then
            replacement.snapshot_resource (win.get_handle, resource) and then
            resource.native_handle /= System.Null_Address;
        end;
      end if;
      exit when restored;
      delay 0.005;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       restored and then not Guiyom.Session.is_closed (first)
       and then Guiyom.Widget.Window.Tester.is_realized (win)
       and then resource.native_handle /= retired_native,
       "Recovered Cocoa Display must restore a distinct native Window "
       & "while the original NSWindow remains retained for stale callbacks.");

    -- A native event from the replacement must reach exactly the current
    -- logical Window. The retained old NSWindow is physically detached:
    -- its focus and resize observers may not retarget the new generation,
    -- mutate a peer Session, or publish into either Session's input queue.
    before_first := first_events.closes;
    if send_input (resource.native_handle, 9, 0.0, 0.0, 0.0, 0.0) /= 0 then
      raise Program_Error with "Cocoa replacement native close probe failed";
    end if;
    for attempt in 1 .. 256 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
      exit when first_events.closes > before_first;
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, first_events.closes = before_first + 1,
       "Fresh Cocoa native Window must route a cancellable close callback "
       & "to the recovered logical Window exactly once.");

    before_first := first_events.closes;
    before_peer := peer_events.closes;
    before_resize := first_events.resizes;
    if send_input (retired_native, 9, 0.0, 0.0, 0.0, 0.0) /= 0 or else
       send_native_resize_notification (retired_native) /= 0
    then
      raise Program_Error with "Retained old Cocoa callback probe failed";
    end if;
    for attempt in 1 .. 32 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (peer);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       first_events.closes = before_first and then
       first_events.resizes = before_resize and then
       peer_events.closes = before_peer,
       "A retained retired Cocoa NSWindow cannot publish close or resize "
       & "callbacks into the replacement Display or independent Session.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Cocoa.Tester.provider_instance_count_for_test
         (Guiyom.Runtime.get_display_provider (first_runtime.all)) = 1,
       "Cocoa Provider must own exactly one recovered Display instance.");

    -- The recovered Window owns a paragraph batch independent of its Label.
    -- Retiring the Window must release both kinds of token *before* the
    -- Runtime releases its exact Text Layout Provider.
    Guiyom.Widget.Window.destroy (win);
    label := null;
    Guiyom.Session.finalize (first);
    first_ready := False;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Cocoa.Tester.provider_instance_count_for_test
         (Guiyom.Runtime.get_display_provider (first_runtime.all)) = 0
         and then Guiyom.Runtime.get_active_session_count (first_runtime.all) = 0,
       "Session teardown must retire both Cocoa Display generations and "
       & "release its Runtime lease.");

    status := Cocoa_Runtime.finalize (first_owner);
    Clair.Test.Assertions.assert_true
      (reporter, status = Clair.Status.OK and then
       Cocoa_Runtime.is_empty (first_owner),
       "Window cached batch tokens must not pin Text Layout Provider "
       & "after Session and Window retirement.");
    first_owner_ready := False;
    cleanup;
  exception
    when error : others =>
      declare
        primary : constant String :=
          Ada.Exceptions.Exception_Information (error);
      begin
        cleanup;
      exception
        when cleanup_error : others =>
          raise Program_Error with "Cocoa live recovery primary: " &
            primary & "; cleanup: " &
            Ada.Exceptions.Exception_Information (cleanup_error);
      end;
      raise;
  end test_live_cocoa_executor_failure_recovery;

  procedure test_native_input_callback_survives_recovery
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first, peer : aliased Guiyom.Session.Context;
    first_ready, peer_ready : Boolean := False;
    win : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    peer_win : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    display : access Guiyom.Display.Context'class := null;
    retired_native : System.Address := System.Null_Address;
    native_retained : Boolean := False;
    hold_armed : Boolean := False;
    first_events, peer_events : aliased Input_Results;
    event_finished : Boolean := False with Atomic;
    event_failed : Boolean := False with Atomic;
    admission_started : Boolean := False with Atomic;
    admission_finished : Boolean := False with Atomic;
    admission_failed : Boolean := False with Atomic;
    entered, detached, restored : Boolean := False;
    old_close_count, peer_close_count : Natural;
    resource : Guiyom.Display.Resource_Snapshot;

    procedure release_hold is
    begin
      if hold_armed then
        -- No borrowed Display dereference is valid after this release.
        Guiyom.Display.Cocoa.Tester.release_native_input_for_test
          (Guiyom.Display.Cocoa.Context (display.all));
        hold_armed := False;
      end if;
    end release_hold;

    procedure cleanup is
    begin
      release_hold;
      if not win.is_null then Guiyom.Widget.Window.destroy (win); end if;
      if not peer_win.is_null then Guiyom.Widget.Window.destroy (peer_win); end if;
      if first_ready then
        Guiyom.Session.Tester.set_display_startup_hook (first, null);
        Fixture.finalize (first);
        first_ready := False;
      end if;
      if peer_ready then
        Fixture.finalize (peer);
        peer_ready := False;
      end if;
      if native_retained then
        if retain_native (retired_native, 0) /= 0 then
          raise Program_Error with "Cocoa in-flight native Window retain release failed";
        end if;
        native_retained := False;
      end if;
    end cleanup;
  begin
    Fixture.initialize (first);
    first_ready := True;
    Fixture.initialize (peer);
    peer_ready := True;
    display := Guiyom.Session.Tester.get_display_for_test (first);
    if display = null or else
       not (display.all in Guiyom.Display.Cocoa.Context'class)
    then
      raise Program_Error with "AppKit callback recovery needs an owned Cocoa Display";
    end if;
    win := Guiyom.Widget.Window.create
      (first'unchecked_access, (260, 150), "Cocoa native callback provenance");
    win.add_listener
      (Guiyom.Events.Window_Close, observed'access, first_events'address);
    win.set_visible (True);
    peer_win := Guiyom.Widget.Window.create
      (peer'unchecked_access, (200, 110), "Independent AppKit callback peer");
    peer_win.add_listener
      (Guiyom.Events.Window_Close, observed'access, peer_events'address);
    peer_win.set_visible (True);
    for attempt in 1 .. 2_000 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (peer);
      exit when Guiyom.Widget.Window.Tester.is_realized (win) and then
        Guiyom.Widget.Window.Tester.is_realized (peer_win);
      delay 0.001;
    end loop;
    if not Guiyom.Widget.Window.Tester.is_realized (win) or else
       not Guiyom.Widget.Window.Tester.is_realized (peer_win) or else
       not display.snapshot_resource (win.get_handle, resource)
    then
      raise Program_Error with "Cocoa in-flight native Window was not realized";
    end if;
    retired_native := resource.native_handle;
    if retired_native = System.Null_Address or else
       retain_native (retired_native, 1) /= 0
    then
      raise Program_Error with "Cocoa native callback source retain failed";
    end if;
    native_retained := True;

    Guiyom.Session.Tester.set_display_startup_hook
      (first, reject_live_cocoa_reconnect_startup'access);
    Guiyom.Display.Cocoa.Tester.hold_next_native_input_for_test
      (Guiyom.Display.Cocoa.Context (display.all));
    hold_armed := True;
    declare
      task Native_Producer is
        entry start;
      end Native_Producer;

      task body Native_Producer is
      begin
        select
          accept start;
        or
          terminate;
        end select;
        begin
          if send_input (retired_native, 9, 0.0, 0.0, 0.0, 0.0) /= 0 then
            event_failed := True;
          end if;
        exception
          when others => event_failed := True;
        end;
        event_finished := True;
      end Native_Producer;

      task Recovery_Request is
        entry start;
      end Recovery_Request;

      task body Recovery_Request is
      begin
        select
          accept start;
        or
          terminate;
        end select;
        admission_started := True;
        begin
          Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
        exception
          when others => admission_failed := True;
        end;
        admission_finished := True;
      end Recovery_Request;
    begin
      Native_Producer.start;
      for attempt in 1 .. 2_000 loop
        entered :=
          Guiyom.Display.Cocoa.Tester.native_input_is_held_for_test
            (Guiyom.Display.Cocoa.Context (display.all));
        exit when entered;
        delay 0.001;
      end loop;
      if not entered then
        raise Program_Error with "Real AppKit NSWindow input callback did not enter";
      end if;

      -- The typed terminal generation here is synthetic; the separate
      -- TS-09m native CFRunLoop test proves real callback-originated failure.
      -- Publication on another thread permits DCTR recovery to overlap the
      -- already-entered AppKit input callback on the native main run loop.
      Guiyom.Display.Cocoa.Tester.publish_terminal_during_native_input_for_test
        (Guiyom.Display.Cocoa.Context (display.all),
         Clair.Status.OUT_OF_MEMORY);
      -- Session opportunities may themselves require dispatch on AppKit's
      -- main thread. Admit the recovery request from another Ada task so
      -- the test does not synchronously block while holding that callback.
      Recovery_Request.start;
      for attempt in 1 .. 2_000 loop
        exit when admission_started;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter,
         admission_started and then not event_finished and then
         Guiyom.Display.Cocoa.Tester.native_input_is_held_for_test
           (Guiyom.Display.Cocoa.Context (display.all)) and then
         not Guiyom.Session.is_closed (peer),
         "A terminal recovery request may run concurrently, but AppKit "
         & "cannot retire the borrowed Display while a native input "
         & "callback is still executing on the main thread.");

      release_hold;
      for attempt in 1 .. 2_000 loop
        exit when event_finished and then admission_finished;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter,
         event_finished and then not event_failed and then
         admission_finished and then not admission_failed,
         "AppKit's in-flight callback must return and the recovery "
         & "opportunity must complete without accessing reclaimed storage.");
    exception
      when others =>
        release_hold;
        raise;
    end;
    -- The old Display may already be physically reclaimed: do not touch it.
    old_close_count := first_events.closes;
    for attempt in 1 .. 600 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
      detached :=
        Guiyom.Session.Tester.display_recovery_attempt_count (first) > 0
        and then
        Guiyom.Session.Tester.display_instance_is_absent_for_test (first);
      exit when detached;
      delay 0.005;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       detached and then
       Guiyom.Session.Tester.has_live_display_recovery_task (first)
       and then first_events.closes = 0,
       "An already-entered native close from the terminal Cocoa Display "
       & "must be rejected before it reaches the logical Window.");

    Guiyom.Session.Tester.set_display_startup_hook (first, null);
    for attempt in 1 .. 1_400 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
      if not Guiyom.Session.Tester.display_instance_is_absent_for_test (first)
      then
        declare
          replacement : constant access Guiyom.Display.Context'class :=
            Guiyom.Session.Tester.get_display_for_test (first);
        begin
          restored := replacement /= null and then
            replacement.snapshot_resource (win.get_handle, resource) and then
            resource.native_handle /= System.Null_Address;
        end;
      end if;
      exit when restored;
      delay 0.005;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       restored and then resource.native_handle /= retired_native
       and then not Guiyom.Session.is_closed (first),
       "A real Cocoa Window must be recreated with a different native "
       & "source after an in-flight AppKit callback outlives its Display.");

    old_close_count := first_events.closes;
    peer_close_count := peer_events.closes;
    if send_input (retired_native, 9, 0.0, 0.0, 0.0, 0.0) /= 0 or else
       send_native_resize_notification (retired_native) /= 0
    then
      raise Program_Error with "Retired Cocoa in-flight source callback probe failed";
    end if;
    for attempt in 1 .. 32 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (peer);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       first_events.closes = old_close_count and then
       peer_events.closes = peer_close_count
       and then Guiyom.Widget.Window.Tester.is_realized (peer_win),
       "Detached old native Window may not deliver input into a new "
       & "Display generation or an independent Cocoa Session.");

    if send_input (resource.native_handle, 9, 0.0, 0.0, 0.0, 0.0) /= 0 then
      raise Program_Error with "Recovered Cocoa callback admission probe failed";
    end if;
    for attempt in 1 .. 256 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
      exit when first_events.closes > old_close_count;
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, first_events.closes = old_close_count + 1,
       "Only the recovered native Cocoa source delivers exactly one "
       & "close observation to the current logical Window.");

    -- The peer belongs to another Session/Display generation; its native
    -- event must still be independently routable after the first recovery.
    declare
      peer_resource : Guiyom.Display.Resource_Snapshot;
      peer_display : constant access Guiyom.Display.Context'class :=
        Guiyom.Session.Tester.get_display_for_test (peer);
    begin
      if peer_display = null or else
         not peer_display.snapshot_resource (peer_win.get_handle, peer_resource)
         or else
         send_input (peer_resource.native_handle, 9, 0.0, 0.0, 0.0, 0.0) /= 0
      then
        raise Program_Error with "Independent Cocoa peer native source unavailable";
      end if;
    end;
    for attempt in 1 .. 256 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (peer);
      exit when peer_events.closes > peer_close_count;
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       peer_events.closes = peer_close_count + 1 and then
       first_events.closes = old_close_count + 1,
       "The independent Cocoa Session must deliver its native close once "
       & "without contaminating the recovered logical Window.");

    cleanup;
  exception
    when failure : others =>
      declare
        primary : constant String :=
          Ada.Exceptions.Exception_Information (failure);
      begin
        begin
          cleanup;
        exception
          when cleanup_error : others =>
            raise Program_Error with primary & "; cleanup: " &
              Ada.Exceptions.Exception_Information (cleanup_error);
        end;
        raise;
      end;
  end test_native_input_callback_survives_recovery;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa live native executor loss retries and restores Window",
       test_live_cocoa_executor_failure_recovery'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa in-flight AppKit input borrow survives Display replacement",
       test_native_input_callback_survives_recovery'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa native CFRunLoop fault waits for callback quiescence",
       test_native_service_fault_and_detach_borrow'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa Session-owned callback cannot outlive Display storage",
       test_session_owned_native_callback_retirement'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa execution restart retires unfinished input", test_native_restart'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa native input context follows responder lifetime", test_native_context_lifecycle'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa exact-target composition and bounded UTF-16 ranges",
       test_native_composition'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa native text range and resource rejection",
       test_native_text_rejection'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa bounded native projection across surrounding restaging",
       test_native_projection'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa native text callback independent of recovery joins",
       test_native_text_recovery_independence'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa native keys wait for semantic caret completion",
       test_native_keys_wait_for_caret'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa canonical key observations and Widget dispatch", test_native_keys'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa AppKit to Session to Widget input, saturation and retirement",
       test_native_input'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa main-thread teardown admission", test_teardown_context'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa independent Displays and repeated Window retirement",
       test_native_lifetimes'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa callback staging capacity and controlled teardown",
       test_native_input_bound'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa visible Window eligibility and native retirement",
       test_native_window_retirement'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Cocoa About fixed size and native zoom policy",
       test_native_about_fixed_size'access);
  end run;

end Tests.Cocoa_Execution;

-- ============================================================================
-- tests-tooltip_xcb.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Environment_Variables;
with Clair.Test.Assertions;
with Guiyom.Display;
with Guiyom.Display.XCB;
with Guiyom.Display.XCB.Tester;
with Guiyom.Display_Commands;
with Guiyom.Session;
with Guiyom.Session.Tester;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.XCB_Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Interfaces.C;
with System;

package body Tests.Tooltip_XCB is

  use type Guiyom.Coord;
  use type Guiyom.Widget.Button.Button_Access;
  use type Guiyom.Window_Identity;
  use type System.Address;

  POLL_DELAY              : constant Duration := 0.001;
  ROUTING_WAIT_LIMIT      : constant Positive := 500;
  OWNER_WAIT_LIMIT        : constant Positive := 2_000;
  COMMAND_WAIT_LIMIT      : constant Positive := 250;
  ADMISSION_RETRY_LIMIT   : constant Positive := 16;

  procedure test_native_motion_projection_and_transparency
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source  : Guiyom.Widget.Button.Button_Access := null;
    under   : Guiyom.Widget.Button.Button_Access := null;
    source_widget : Guiyom.Widget.Widget_Access := null;
    under_widget  : Guiyom.Widget.Widget_Access := null;
    display : access Guiyom.Display.Context'class := null;
    initialized : Boolean := False;
    xid_registered : Boolean := False;
    active : Boolean := False;
    rect : Guiyom.Rect := (0, 0, 0, 0);
    pointer_x : Guiyom.Coord := 0;
    pointer_y : Guiyom.Coord := 0;
    fake_xid : constant Interfaces.C.unsigned := 16#7F10_0001#;
    low_level_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    surface_width    : Interfaces.C.unsigned_short := 0;
    surface_height   : Interfaces.C.unsigned_short := 0;

    procedure process_until_source
      (expected : Guiyom.Widget.Widget_Access;
       message  : String)
    is
    begin
      for attempt in 1 .. ROUTING_WAIT_LIMIT loop
        pragma unreferenced (attempt);
        exit when Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
          Guiyom.Widget.Window.Tester.tooltip_source_address_for_test (window) =
            expected.all'address;
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
        delay POLL_DELAY;
      end loop;

      if not Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) then
        raise Program_Error with message & ": Tooltip became inactive";
      elsif Guiyom.Widget.Window.Tester.tooltip_source_address_for_test (window) /=
            expected.all'address
      then
        if source /= null and then
           Guiyom.Widget.Window.Tester.tooltip_source_address_for_test (window) =
             source.all'address
        then
          declare
            under_rect : constant Guiyom.Rect := under.get_geometry;
          begin
            raise Program_Error with
              message & ": old source remained active" &
              " pointer=(" & Guiyom.Coord'Image(pointer_x) & "," &
              Guiyom.Coord'Image(pointer_y) & ")" &
              " tooltip=(" & Guiyom.Coord'Image(rect.x) & "," &
              Guiyom.Coord'Image(rect.y) & "," &
              Guiyom.Coord'Image(rect.width) & "," &
              Guiyom.Coord'Image(rect.height) & ")" &
              " under=(" & Guiyom.Coord'Image(under_rect.x) & "," &
              Guiyom.Coord'Image(under_rect.y) & "," &
              Guiyom.Coord'Image(under_rect.width) & "," &
              Guiyom.Coord'Image(under_rect.height) & ")";
          end;
        elsif under /= null and then
              Guiyom.Widget.Window.Tester.tooltip_source_address_for_test (window) =
                under.all'address
        then
          raise Program_Error with message & ": underlying source is active but identity check disagreed";
        else
          raise Program_Error with message & ": unexpected Tooltip source";
        end if;
      end if;
    end process_until_source;

    procedure process_until_inactive (message : String) is
    begin
      for attempt in 1 .. ROUTING_WAIT_LIMIT loop
        pragma unreferenced (attempt);
        exit when not Guiyom.Widget.Window.Tester.tooltip_active_for_test (window);
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
        delay POLL_DELAY;
      end loop;

      if Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) then
        raise Program_Error with message;
      end if;
    end process_until_inactive;

    procedure wait_until_native_owner_ready
      (handle  : Guiyom.Window_Handle;
       message : String)
    is
      ready : Boolean := False;
    begin
      for attempt in 1 .. OWNER_WAIT_LIMIT loop
        pragma unreferenced (attempt);

        Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
        ready :=
          display.get_owner_identity (handle) /= Guiyom.NULL_WINDOW_IDENTITY;
        exit when ready;
        delay POLL_DELAY;
      end loop;

      if not ready then
        raise Program_Error with message;
      end if;
    end wait_until_native_owner_ready;

    procedure project_pointer
      (kind          : Guiyom.Display.XCB.Tester.Pointer_Projection_Kind;
       x             : Guiyom.Coord;
       y             : Guiyom.Coord;
       message       : String;
       prime_surface : Boolean := False)
    is
      completed : Boolean := False;
      admitted  : Boolean := False;
    begin
      for admission_attempt in 1 .. ADMISSION_RETRY_LIMIT loop
        pragma unreferenced (admission_attempt);

        declare
          xcb_display : Guiyom.Display.XCB.Context renames
            Guiyom.Display.XCB.Context(display.all);
        begin
          Guiyom.Display.XCB.Tester.reset_pointer_projection_probe_for_test
            (xcb_display);
        end;

        declare
          accepted : Boolean := False;
          xcb_display : Guiyom.Display.XCB.Context renames
            Guiyom.Display.XCB.Context(display.all);
        begin
          Guiyom.Display.XCB.Tester.submit_pointer_projection_for_test
            (self           => xcb_display,
             kind           => kind,
             xid            => fake_xid,
             handle         => low_level_handle,
             logical_x      => x,
             logical_y      => y,
             prime_surface  => prime_surface,
             surface_width  => (if prime_surface then surface_width else 0),
             surface_height => (if prime_surface then surface_height else 0),
             accepted       => accepted);
          if not accepted then
            raise Program_Error with
              "XCB pointer projection fixture already has pending work";
          end if;
        end;

        -- Wake the ordinary command watch without adding a test command kind.
        -- The XCB backend task consumes the pending probe before returning from
        -- the same command-event callback.
        Guiyom.Session.Widget_Bridge.append_command
          (session,
           new Guiyom.Display_Commands.Command'
             (kind  => Guiyom.Display_Commands.Request_Focus,
              focus =>
                (handle    => Guiyom.NULL_WINDOW_HANDLE,
                 timestamp => 0)));
        Guiyom.Session.Tester.publish_control_commands_for_test (session);

        for completion_attempt in 1 .. COMMAND_WAIT_LIMIT loop
          pragma unreferenced (completion_attempt);
          declare
            xcb_display : Guiyom.Display.XCB.Context renames
              Guiyom.Display.XCB.Context(display.all);
          begin
            Guiyom.Display.XCB.Tester.capture_pointer_projection_probe_for_test
              (xcb_display, completed, admitted);
          end;
          exit when completed;

          -- Earlier create/show work may still own the ready command buffer.
          -- Give the Session its ordinary bounded processing/flush opportunity
          -- so this already-staged command can publish after that buffer drains.
          Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
          delay POLL_DELAY;
        end loop;

        if not completed then
          raise Program_Error with
            "XCB pointer projection command did not complete";
        elsif admitted then
          return;
        end if;

        -- A prior native observation still owned the bounded staging slot.
        -- Return one Session processing opportunity, then let the backend
        -- retry its retained delivery before attempting another projection.
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
        delay POLL_DELAY;
      end loop;

      raise Program_Error with message;
    end project_pointer;

    procedure cleanup is
    begin
      if xid_registered and then display /= null and then
         display.all in Guiyom.Display.XCB.Context'class
      then
        Guiyom.Display.XCB.Tester.unregister_xid_for_test
          (Guiyom.Display.XCB.Context(display.all), fake_xid);
        xid_registered := False;
      end if;

      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      elsif source /= null then
        Guiyom.Widget.Button.destroy (source);
        if under /= null then
          Guiyom.Widget.Button.destroy (under);
        end if;
      end if;
      source := null;
      under := null;
      source_widget := null;
      under_widget := null;

      if initialized then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    if not Ada.Environment_Variables.Exists ("DISPLAY") or else
       Ada.Environment_Variables.Value ("DISPLAY")'length = 0
    then
      Clair.Test.Assertions.assert_true
        (reporter, True,
         "XCB Tooltip native projection requires an X11 display.");
      return;
    end if;

    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    initialized := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);
    if display = null or else display.all not in Guiyom.Display.XCB.Context'class then
      raise Program_Error with
        "XCB Tooltip regression requires the XCB Display instance";
    end if;

    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "Tooltip XCB projection");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 240));
    window.set_visible (True);

    under := Guiyom.Widget.Button.create ("Underlying");
    under_widget := Guiyom.Widget.Widget_Access(under);
    under.set_tooltip_text ("Underlying native target");
    window.add_child (under_widget);
    under.arrange ((x => 250, y => 180, width => 50, height => 30));

    source := Guiyom.Widget.Button.create ("Disabled native source");
    source_widget := Guiyom.Widget.Widget_Access(source);
    source.set_tooltip_text ("Disabled native explanation");
    source.set_enabled (False);
    window.add_child (source_widget);
    source.arrange ((x => 20, y => 20, width => 120, height => 30));

    low_level_handle := window.get_handle;
    declare
      xcb_display : Guiyom.Display.XCB.Context renames
        Guiyom.Display.XCB.Context(display.all);
    begin
      wait_until_native_owner_ready
        (low_level_handle,
         "XCB Tooltip fixture did not reach native resource ownership");

      declare
        physical_width : constant Integer :=
          Guiyom.Display.XCB.Tester.creation_physical_pixel_for_test
            (xcb_display, 320);
        physical_height : constant Integer :=
          Guiyom.Display.XCB.Tester.creation_physical_pixel_for_test
            (xcb_display, 240);
      begin
        if physical_width <= 0 or else physical_height <= 0 or else
           physical_width > Integer(Interfaces.C.unsigned_short'last) or else
           physical_height > Integer(Interfaces.C.unsigned_short'last)
        then
          raise Program_Error with
            "XCB Tooltip fixture creation size exceeds ConfigureNotify bounds";
        end if;
        surface_width  := Interfaces.C.unsigned_short(physical_width);
        surface_height := Interfaces.C.unsigned_short(physical_height);
      end;

      Guiyom.Display.XCB.Tester.register_xid_for_test
        (xcb_display, fake_xid, low_level_handle);
      xid_registered := True;
    end;

    project_pointer
      (Guiyom.Display.XCB.Tester.Motion_Then_Enter,
       30, 30,
       "XCB native motion could not enter the bounded staging path",
       prime_surface => True);
    process_until_source
      (source_widget,
       "XCB native motion did not reach the disabled Tooltip source");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_source_address_for_test (window) =
         source.all'address and then
       Guiyom.Widget.Window.Tester.tooltip_text_for_test (window) =
         "Disabled native explanation",
       "XCB-projected motion must reach Window hit testing and explain a disabled pointer-opaque source.");

    -- Consume the crossing event left behind by the flush before the next
    -- native projection.
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);

    Guiyom.Widget.Window.Tester.capture_tooltip_geometry_for_test
      (window, active, rect);
    if not active or else rect.width <= 0 or else rect.height <= 0 then
      raise Program_Error with "XCB Tooltip geometry was not published";
    end if;

    -- The first stage proves that a disabled ordinary Widget remains pointer
    -- opaque and can explain itself with a Tooltip.  Separate that completed
    -- layout/paint stage from the pointer-transparency probe, then place an
    -- ordinary Widget exactly underneath the active Tooltip rectangle.  The
    -- old source is removed only from hit testing so it cannot win the root
    -- child scan after the overlay correctly declines the pointer.
    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (window);
    source.set_hit_test_enabled (False);
    under.arrange (rect);
    pointer_x := rect.x + Guiyom.Coord'min (1, rect.width - 1);
    pointer_y := rect.y + Guiyom.Coord'min (1, rect.height - 1);

    project_pointer
      (Guiyom.Display.XCB.Tester.Motion_Then_Enter,
       pointer_x, pointer_y,
       "XCB overlay pass-through motion could not enter staging");
    process_until_source
      (under_widget,
       "XCB native motion did not pass through the Tooltip overlay");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_source_address_for_test (window) =
         under.all'address and then
       Guiyom.Widget.Window.Tester.tooltip_text_for_test (window) =
         "Underlying native target" and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 1,
       "Hit-test-disabled Tooltip overlay must be pointer-transparent to XCB-projected motion and reuse one view.");

    -- Drain the crossing and verify native button press retirement through the
    -- same Session dispatch path.
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    project_pointer
      (Guiyom.Display.XCB.Tester.Left_Button_Press,
       pointer_x, pointer_y,
       "XCB native button press could not enter staging");
    process_until_inactive
      ("XCB native button press did not retire Tooltip presentation");
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.tooltip_active_for_test (window),
       "XCB-projected pointer press must retire Tooltip before ordinary interaction continues.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_native_motion_projection_and_transparency;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip XCB native motion projection and pointer transparency",
       test_native_motion_projection_and_transparency'access);
  end run;

end Tests.Tooltip_XCB;

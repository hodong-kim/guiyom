-- ============================================================================
-- tests-theme_interaction_states.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Interfaces;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Theme;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Check_Box;
with Guiyom.Widget.Combo_Box;
with Guiyom.Widget.Expander;
with Guiyom.Widget.Radio_Button;
with Guiyom.Widget.Switch;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;

package body Tests.Theme_Interaction_States is

  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Coord;
  use type Guiyom.Rational_Scale;
  use type Guiyom.Widget.Widget_Access;

  UNBOUNDED_CONSTRAINTS : constant Guiyom.Measure_Constraints :=
    (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
     vertical   => (minimum => 0, maximum => Guiyom.unbounded_limit));

  type Test_Fixture is limited record
    session             : aliased Guiyom.Session.Context;
    window              : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
  end record;

  procedure finalize (fixture : in out Test_Fixture);

  procedure initialize (fixture : in out Test_Fixture) is
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (fixture.session);
    fixture.session_initialized := True;
    fixture.window := Guiyom.Widget.Window.create
                        (context             => fixture.session'unchecked_access,
                         initial_client_size =>
                           (width  => Guiyom.Extent(320),
                            height => Guiyom.Extent(240)),
                         title               => "Theme interaction states");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (fixture.window, (x => 0, y => 0, width => 320, height => 240));
  exception
    when others =>
      finalize (fixture);
      raise;
  end initialize;

  procedure finalize (fixture : in out Test_Fixture) is
  begin
    if not fixture.window.is_null then
      Guiyom.Widget.Window.destroy (fixture.window);
    end if;

    if fixture.session_initialized then
      Guiyom.Session.Reference_Runtime_Fixture.finalize (fixture.session);
      fixture.session_initialized := False;
    end if;
  end finalize;

  procedure measure_and_arrange
    (widget : not null Guiyom.Widget.Widget_Access)
  is
    result : Guiyom.Measure_Result;
  begin
    widget.all.measure (UNBOUNDED_CONSTRAINTS);
    result := widget.all.get_measure_result;
    widget.all.arrange
      ((x      => 0,
        y      => 0,
        width  => result.preferred.width,
        height => result.preferred.height));
  end measure_and_arrange;

  function round_rect_count
    (batch : Guiyom.Render_Commands.Batch) return Natural
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action in Guiyom.Render_Commands.Round_Rect |
                           Guiyom.Render_Commands.Inset_Round_Rect then
        count := count + 1;
      end if;
    end loop;
    return count;
  end round_rect_count;

  function line_count
    (batch : Guiyom.Render_Commands.Batch) return Natural
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Line then
        count := count + 1;
      end if;
    end loop;
    return count;
  end line_count;

  function nth_line
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive) return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Line then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;

    raise Program_Error with "missing expected Line command";
  end nth_line;

  function nth_triangle
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive) return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Filled_Triangle then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;

    raise Program_Error with "missing expected triangle command";
  end nth_triangle;

  function nth_round_rect
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive) return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action in Guiyom.Render_Commands.Round_Rect |
                           Guiyom.Render_Commands.Inset_Round_Rect then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;

    raise Program_Error with "missing expected Round_Rect command";
  end nth_round_rect;

  function nth_focus_round_rect
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive) return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action in Guiyom.Render_Commands.Round_Rect |
                           Guiyom.Render_Commands.Inset_Round_Rect and then
         command.rr_fill_color = Guiyom.COLOR_TRANSPARENT
      then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;

    raise Program_Error with "missing expected solid focus Round_Rect command";
  end nth_focus_round_rect;

  function has_header_fill
    (batch : Guiyom.Render_Commands.Batch;
     color : Guiyom.Color_RGBA) return Boolean is
  begin
    for command of batch.commands loop
      if command.action in Guiyom.Render_Commands.Round_Rect |
                           Guiyom.Render_Commands.Inset_Round_Rect and then
         command.rr_fill_color = color and then
         command.rr_border_width = 0
      then
        return True;
      end if;
    end loop;
    return False;
  end has_header_fill;

  function has_focus_ring
    (batch : Guiyom.Render_Commands.Batch) return Boolean
  is
    expected : constant Guiyom.Color_RGBA := Guiyom.Theme.default_definition.palette.focus_ring;
  begin
    for command of batch.commands loop
      if command.action in Guiyom.Render_Commands.Round_Rect |
                           Guiyom.Render_Commands.Inset_Round_Rect and then
         command.rr_fill_color = Guiyom.COLOR_TRANSPARENT and then
         command.rr_border_color = expected and then
         command.rr_border_width > 0
      then
        return True;
      end if;
    end loop;
    return False;
  end has_focus_ring;

  procedure test_toggle_focus_is_visible_and_retires
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    check_box : Guiyom.Widget.Check_Box.Check_Box_Access := null;
    radio     : Guiyom.Widget.Radio_Button.Radio_Button_Access := null;
    switch    : Guiyom.Widget.Switch.Switch_Access := null;
    check_widget  : Guiyom.Widget.Widget_Access := null;
    radio_widget  : Guiyom.Widget.Widget_Access := null;
    switch_widget : Guiyom.Widget.Widget_Access := null;
    batch : Guiyom.Render_Commands.Batch;
    check_body  : Guiyom.Render_Commands.Command;
    check_focus : Guiyom.Render_Commands.Command;
    left_press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>),
       others => <>);
    input_reset : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Input_Reset, others => <>);
  begin
    initialize (fixture);

    check_box := Guiyom.Widget.Check_Box.create ("Checked state");
    radio     := Guiyom.Widget.Radio_Button.create ("Radio state");
    switch    := Guiyom.Widget.Switch.create ("Switch state");
    check_widget  := Guiyom.Widget.Widget_Access(check_box);
    radio_widget  := Guiyom.Widget.Widget_Access(radio);
    switch_widget := Guiyom.Widget.Widget_Access(switch);
    fixture.window.add_child (check_widget);
    fixture.window.add_child (radio_widget);
    fixture.window.add_child (switch_widget);
    measure_and_arrange (check_widget);
    measure_and_arrange (radio_widget);
    measure_and_arrange (switch_widget);

    Clair.Test.Assertions.assert_true
      (reporter,
       check_widget.all.is_focusable and then
       radio_widget.all.is_focusable and then
       switch_widget.all.is_focusable,
       "Theme Review toggles must remain keyboard-focusable.");

    fixture.window.request_widget_focus (check_widget);
    check_widget.all.draw (batch);
    check_body  := nth_round_rect (batch, 1);
    check_focus := nth_focus_round_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       round_rect_count (batch) = 2 and then has_focus_ring (batch) and then
       check_focus.rrx = check_body.rrx - 2 and then
       check_focus.rry = check_body.rry - 2 and then
       check_focus.rrw = check_body.rrw + 4 and then
       check_focus.rrh = check_body.rrh + 4 and then
       check_focus.rr_radius = check_body.rr_radius + 2,
       "Focused Check Box must publish an attached focus ring outside its " &
       "ordinary border.");
    Guiyom.Render_Commands.clear (batch);

    check_widget.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, left_press'access);
    check_widget.all.dispatch_event
      (Guiyom.Events.Input_Reset, input_reset'access);
    check_widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       check_widget.all.is_focused and then
       not check_widget.all.is_focus_visible and then
       round_rect_count (batch) = 1 and then
       not has_focus_ring (batch),
       "Pointer press on the same Check Box must preserve semantic focus while retiring only the keyboard focus ring.");
    Guiyom.Render_Commands.clear (batch);

    fixture.window.request_widget_focus
      (check_widget, show_indicator => True);
    check_widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       check_widget.all.is_focused and then
       check_widget.all.is_focus_visible and then
       has_focus_ring (batch),
       "Keyboard-visible focus on the same Check Box must restore the external focus ring without a focus handoff.");
    Guiyom.Render_Commands.clear (batch);

    fixture.window.request_widget_focus (radio_widget);
    check_widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       round_rect_count (batch) = 1 and then not has_focus_ring (batch),
       "Focus handoff must retire the previous Check Box focus ring.");
    Guiyom.Render_Commands.clear (batch);
    radio_widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       round_rect_count (batch) = 2 and then has_focus_ring (batch),
       "Focused Radio Button must publish its Theme focus ring.");
    Guiyom.Render_Commands.clear (batch);

    fixture.window.request_widget_focus (switch_widget);
    switch_widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       round_rect_count (batch) = 3 and then has_focus_ring (batch),
       "Focused Switch must publish its Theme focus ring.");

    Guiyom.Render_Commands.clear (batch);
    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      raise;
  end test_toggle_focus_is_visible_and_retires;

  procedure test_toggle_selection_visuals
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    check_box : Guiyom.Widget.Check_Box.Check_Box_Access := null;
    radio     : Guiyom.Widget.Radio_Button.Radio_Button_Access := null;
    check_widget : Guiyom.Widget.Widget_Access := null;
    radio_widget : Guiyom.Widget.Widget_Access := null;
    batch : Guiyom.Render_Commands.Batch;
    check_outer : Guiyom.Render_Commands.Command;
    mark_first  : Guiyom.Render_Commands.Command;
    mark_second : Guiyom.Render_Commands.Command;
    radio_outer : Guiyom.Render_Commands.Command;
    radio_inner : Guiyom.Render_Commands.Command;
    palette : constant Guiyom.Theme.Palette :=
      Guiyom.Theme.default_definition.palette;
    expected_control_bg : constant Guiyom.Color_RGBA :=
      palette.control_bg(Guiyom.Theme.Normal);
    expected_hover_bg : constant Guiyom.Color_RGBA :=
      palette.control_bg(Guiyom.Theme.Hovered);
    expected_border : constant Guiyom.Color_RGBA := palette.border;
    expected_neutral_fg : constant Guiyom.Color_RGBA :=
      palette.control_fg(Guiyom.Theme.Normal);
    expected_hover_fg : constant Guiyom.Color_RGBA :=
      palette.control_fg(Guiyom.Theme.Hovered);
    expected_accent : constant Guiyom.Color_RGBA :=
      palette.primary_bg(Guiyom.Theme.Normal);
    expected_hover_accent : constant Guiyom.Color_RGBA :=
      palette.primary_bg(Guiyom.Theme.Hovered);
    enter_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Enter, others => <>);
  begin
    initialize (fixture);

    check_box := Guiyom.Widget.Check_Box.create ("Checked state");
    radio     := Guiyom.Widget.Radio_Button.create ("Selected state");
    check_widget := Guiyom.Widget.Widget_Access(check_box);
    radio_widget := Guiyom.Widget.Widget_Access(radio);
    fixture.window.add_child (check_widget);
    fixture.window.add_child (radio_widget);
    measure_and_arrange (check_widget);
    measure_and_arrange (radio_widget);

    check_box.set_checked (True);
    radio.set_checked (True);

    check_widget.all.draw (batch);
    check_outer := nth_round_rect (batch, 1);
    mark_first  := nth_line (batch, 1);
    mark_second := nth_line (batch, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       round_rect_count (batch) = 1 and then
       line_count (batch) = 2 and then
       check_outer.rr_fill_color = expected_control_bg and then
       check_outer.rr_border_color = expected_border and then
       check_outer.rr_border_width > 0 and then
       mark_first.line_color = expected_neutral_fg and then
       mark_second.line_color = expected_neutral_fg and then
       mark_first.line_width > 0 and then
       mark_first.line_width = mark_second.line_width and then
       mark_first.line_x2 = mark_second.line_x1 and then
       mark_first.line_y2 = mark_second.line_y1 and then
       mark_first.line_x1 < mark_first.line_x2 and then
       mark_first.line_y1 < mark_first.line_y2 and then
       mark_second.line_x1 < mark_second.line_x2 and then
       mark_second.line_y1 > mark_second.line_y2 and then
       mark_second.line_x2 - mark_second.line_x1 >
         mark_first.line_x2 - mark_first.line_x1,
       "Checked Check Box must retain the rounded square and draw one " &
       "asymmetric neutral checkmark with a short downstroke and longer rise.");
    Guiyom.Render_Commands.clear (batch);

    check_widget.all.dispatch_event
      (Guiyom.Events.Mouse_Enter, enter_event'access);
    check_widget.all.draw (batch);
    check_outer := nth_round_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       round_rect_count (batch) = 1 and then
       line_count (batch) = 2 and then
       check_outer.rr_fill_color = expected_hover_bg and then
       check_outer.rr_fill_color /= expected_control_bg and then
       check_outer.rr_border_color = expected_border,
       "Hovered Check Box must use the neutral hover fill without replacing " &
       "its ordinary border with the primary accent.");
    Guiyom.Render_Commands.clear (batch);

    radio_widget.all.draw (batch);
    radio_outer := nth_round_rect (batch, 1);
    radio_inner := nth_round_rect (batch, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       round_rect_count (batch) = 2 and then
       radio_outer.rr_fill_color = expected_control_bg and then
       radio_outer.rr_border_color = expected_border and then
       radio_outer.rr_border_width > 0 and then
       radio_inner.rr_fill_color = expected_neutral_fg and then
       radio_inner.rr_fill_color /= expected_accent and then
       radio_inner.rr_border_width = 0,
       "Selected Radio Button must use the same neutral control body and " &
       "foreground semantics as the other compact toggles.");

    Guiyom.Render_Commands.clear (batch);

    radio_widget.all.dispatch_event
      (Guiyom.Events.Mouse_Enter, enter_event'access);
    radio_widget.all.draw (batch);
    radio_outer := nth_round_rect (batch, 1);
    radio_inner := nth_round_rect (batch, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       round_rect_count (batch) = 2 and then
       radio_outer.rr_fill_color = expected_hover_bg and then
       radio_outer.rr_fill_color /= expected_control_bg and then
       radio_outer.rr_border_color = expected_border and then
       radio_inner.rr_fill_color = expected_hover_fg and then
       radio_inner.rr_fill_color /= expected_hover_accent,
       "Hovered selected Radio Button must express hover through the neutral " &
       "control state instead of the primary accent family.");
    Guiyom.Render_Commands.clear (batch);

    radio.set_checked (False);
    radio_widget.all.draw (batch);
    radio_outer := nth_round_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       round_rect_count (batch) = 1 and then
       radio_outer.rr_fill_color = expected_hover_bg and then
       radio_outer.rr_border_color = expected_border,
       "Hovered unselected Radio Button must retain the same neutral hover " &
       "body and ordinary border.");

    Guiyom.Render_Commands.clear (batch);
    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      raise;
  end test_toggle_selection_visuals;

  procedure test_expander_keyboard_focus_and_transient_reset
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    expander : Guiyom.Widget.Expander.Expander_Access := null;
    widget   : Guiyom.Widget.Widget_Access := null;
    batch    : Guiyom.Render_Commands.Batch;
    space_press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Space, others => <>),
          others => <>),
       others => <>);
    space_release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Release,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Space, others => <>),
          others => <>),
       others => <>);
    enter_press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Enter, others => <>),
          others => <>),
       others => <>);
    enter_release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Release,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Enter, others => <>),
          others => <>),
       others => <>);
    cancel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Cancel, others => <>);
    motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       motion => (x => 1, y => 1),
       others => <>);
    outside_motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       motion => (x => -1, y => 1),
       others => <>);
    right_press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Right, others => <>),
       others => <>);
    right_release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 1, y => 1, which => Guiyom.Events.Right, others => <>),
       others => <>);
    left_press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>),
       others => <>);
    left_release_outside : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => -1, y => 1, which => Guiyom.Events.Left, others => <>),
       others => <>);
    routed_outside_motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       motion => (x => 0, y => 1),
       others => <>);
    leave : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Leave, others => <>);
    palette : constant Guiyom.Theme.Palette :=
      Guiyom.Theme.default_definition.palette;
    pressed_bg : constant Guiyom.Color_RGBA :=
      palette.control_bg(Guiyom.Theme.Pressed);
    hover_bg : constant Guiyom.Color_RGBA :=
      palette.control_bg(Guiyom.Theme.Hovered);
    pressed_fg : constant Guiyom.Color_RGBA :=
      palette.control_fg(Guiyom.Theme.Pressed);
    normal_indicator : constant Guiyom.Color_RGBA := palette.text_muted;
    primary : constant Guiyom.Color_RGBA :=
      palette.primary_bg(Guiyom.Theme.Normal);
    mark                  : Guiyom.Render_Commands.Command;
    header_feedback       : Guiyom.Render_Commands.Command;
  begin
    initialize (fixture);
    expander := Guiyom.Widget.Expander.create ("Keyboard Expander");
    widget   := Guiyom.Widget.Widget_Access(expander);
    fixture.window.add_child (widget);
    measure_and_arrange (widget);

    Clair.Test.Assertions.assert_true
      (reporter,
       widget.all.is_focusable,
       "Expander must remain keyboard-focusable.");

    fixture.window.request_widget_focus (widget);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       has_focus_ring (batch),
       "Focused Expander must publish a non-color-only Theme focus boundary.");
    Guiyom.Render_Commands.clear (batch);

    widget.all.dispatch_event (Guiyom.Events.Key_Press, space_press'access);
    widget.all.draw (batch);
    mark := nth_triangle (batch, 1);
    header_feedback       := nth_round_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       not expander.is_expanded and then
       line_count (batch) = 0 and then
       has_header_fill (batch, pressed_bg) and then
       header_feedback.rr_fill_color = pressed_bg and then
       header_feedback.rr_radius > 0 and then
       header_feedback.rr_border_width = 0 and then
       mark.triangle_color = pressed_fg and then
       mark.triangle_points(1).x > mark.triangle_points(2).x and then
       mark.triangle_points(2).x = mark.triangle_points(3).x and then
       mark.triangle_points(1).y =
         (mark.triangle_points(2).y + mark.triangle_points(3).y) / 2.0 and then
       has_focus_ring (batch),
       "Space press must show neutral pressed feedback and one smooth " &
       "filled right-facing disclosure triangle while preserving focus visibility.");
    Guiyom.Render_Commands.clear (batch);

    widget.all.dispatch_event
      (Guiyom.Events.Mouse_Motion, outside_motion'access);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       has_header_fill (batch, pressed_bg),
       "Pointer motion outside the header must not cancel an independent " &
       "keyboard activation.");
    Guiyom.Render_Commands.clear (batch);

    widget.all.dispatch_event
      (Guiyom.Events.Key_Release, space_release'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       expander.is_expanded,
       "Space release must activate the focused Expander exactly once.");
    widget.all.draw (batch);
    mark := nth_triangle (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       line_count (batch) = 0 and then
       mark.triangle_color = normal_indicator and then
       mark.triangle_points(1).y > mark.triangle_points(2).y and then
       mark.triangle_points(2).y = mark.triangle_points(3).y and then
       mark.triangle_points(1).x =
         (mark.triangle_points(2).x + mark.triangle_points(3).x) / 2.0,
       "Expanded Expander must render one symmetric filled downward triangle.");
    Guiyom.Render_Commands.clear (batch);

    widget.all.dispatch_event (Guiyom.Events.Key_Press, enter_press'access);
    widget.all.dispatch_event (Guiyom.Events.Key_Cancel, cancel'access);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       not has_header_fill (batch, pressed_bg),
       "Key cancellation must clear Expander pressed feedback.");
    Guiyom.Render_Commands.clear (batch);
    widget.all.dispatch_event
      (Guiyom.Events.Key_Release, enter_release'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       expander.is_expanded,
       "A cancelled Enter activation must not toggle the Expander.");

    widget.all.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
    widget.all.draw (batch);
    mark := nth_triangle (batch, 1);
    header_feedback       := nth_round_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       has_header_fill (batch, hover_bg) and then
       header_feedback.rr_fill_color = hover_bg and then
       header_feedback.rr_radius > 0 and then
       header_feedback.rr_border_width = 0 and then
       mark.triangle_color = normal_indicator and then
       mark.triangle_color /= primary and then
       has_focus_ring (batch),
       "Pointer motion inside the Expander header must keep the disclosure " &
       "foreground stable while publishing neutral surface hover feedback.");
    Guiyom.Render_Commands.clear (batch);

    widget.all.dispatch_event
      (Guiyom.Events.Mouse_Motion, outside_motion'access);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       not has_header_fill (batch, hover_bg) and then
       not has_header_fill (batch, pressed_bg),
       "Pointer motion outside the full Expander header bounds must retire " &
       "header hover instead of treating Y-only overlap as a hit.");
    Guiyom.Render_Commands.clear (batch);

    widget.all.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
    widget.all.dispatch_event (Guiyom.Events.Mouse_Leave, leave'access);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       not has_header_fill (batch, hover_bg) and then
       not has_header_fill (batch, pressed_bg),
       "Mouse leave must retire Expander hover and pressed feedback.");
    Guiyom.Render_Commands.clear (batch);

    widget.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, right_press'access);
    widget.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Release, right_release'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       expander.is_expanded,
       "Non-left pointer buttons must not toggle or arm the Expander header.");

    widget.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, left_press'access);
    widget.all.dispatch_event
      (Guiyom.Events.Mouse_Motion, outside_motion'access);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       widget.all.is_focused and then
       not widget.all.is_focus_visible and then
       not has_focus_ring (batch) and then
       not has_header_fill (batch, pressed_bg),
       "A pointer-armed Expander must keep semantic focus without the keyboard " &
       "focus ring and retire pressed visuals while the pointer is outside.");
    Guiyom.Render_Commands.clear (batch);

    widget.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Release, left_release_outside'access);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       expander.is_expanded and then
       not has_header_fill (batch, pressed_bg),
       "A header press released outside its full bounds must cancel activation " &
       "and retire pressed feedback.");
    Guiyom.Render_Commands.clear (batch);

    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.window, Guiyom.Events.Mouse_Motion, motion'access);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       has_header_fill (batch, hover_bg),
       "Window-routed header motion must reach the Expander through its passive " &
       "title Label.");
    Guiyom.Render_Commands.clear (batch);

    routed_outside_motion.motion.x := widget.all.get_width + 1;
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.window,
       Guiyom.Events.Mouse_Motion,
       routed_outside_motion'access);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       not has_header_fill (batch, hover_bg),
       "Window hover-target transition away from the Expander must deliver " &
       "Mouse_Leave and retire header hover.");
    Guiyom.Render_Commands.clear (batch);

    fixture.window.request_widget_focus (null);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       not has_focus_ring (batch),
       "Expander Focus_Out must retire the focus boundary.");

    Guiyom.Render_Commands.clear (batch);
    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      raise;
  end test_expander_keyboard_focus_and_transient_reset;

  procedure test_expander_scale_two_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    scale_two : constant Guiyom.Scale_Set :=
      (display_scale     => (numerator => 2, denominator => 1),
       text_scale_factor => Guiyom.UNIT_SCALE,
       font_scale        => (numerator => 2, denominator => 1));
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe (scales => scale_two);
    expander : Guiyom.Widget.Expander.Expander_Access := null;
    widget   : Guiyom.Widget.Widget_Access := null;
    batch    : Guiyom.Render_Commands.Batch;
    result   : Guiyom.Measure_Result;
    root_scales  : Guiyom.Scale_Set;
    child_scales : Guiyom.Scale_Set;
    focus_command : Guiyom.Render_Commands.Command;
    mark          : Guiyom.Render_Commands.Command;
    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);
      if root /= null then
        Guiyom.Widget.destroy (root);
        widget   := null;
        expander := null;
      elsif widget /= null then
        Guiyom.Widget.destroy (widget);
        expander := null;
      end if;
    end cleanup;
  begin
    expander := Guiyom.Widget.Expander.create ("");
    widget   := Guiyom.Widget.Widget_Access(expander);
    root.all.add_child (widget);
    root_scales  := root.all.get_scales;
    child_scales := widget.all.get_scales;
    widget.all.measure (UNBOUNDED_CONSTRAINTS);
    result := widget.all.get_measure_result;
    widget.all.arrange
      ((x      => 0,
        y      => 0,
        width  => result.preferred.width,
        height => result.preferred.height));
    Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, widget);
    widget.all.draw (batch);

    focus_command := nth_focus_round_rect (batch, 1);
    mark := nth_triangle (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       root_scales.display_scale = scale_two.display_scale and then
       child_scales.display_scale = scale_two.display_scale and then
       result.preferred.height = 24 and then
       line_count (batch) = 0 and then
       mark.triangle_points(1).x - mark.triangle_points(2).x = 8.0 and then
       mark.triangle_color =
         Guiyom.Theme.default_definition.palette.text_muted and then
       focus_command.rrx = -2 and then focus_command.rry = -2 and then
       focus_command.rr_fill_color = Guiyom.COLOR_TRANSPARENT and then
       focus_command.rr_border_width = 2,
       "Scale-2 Expander must keep one filled disclosure triangle and the " &
       "solid focus boundary outside the header while scale reports 2x.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_expander_scale_two_geometry;

  procedure test_combo_focus_remains_visible_while_expanded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    combo  : Guiyom.Widget.Combo_Box.Combo_Box_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    batch  : Guiyom.Render_Commands.Batch;
  begin
    initialize (fixture);
    combo := Guiyom.Widget.Combo_Box.create;
    combo.add_item ("First option");
    combo.add_item ("Second option");
    widget := Guiyom.Widget.Widget_Access(combo);
    fixture.window.add_child (widget);
    measure_and_arrange (widget);

    fixture.window.request_widget_focus (widget);
    combo.on_clicked;
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       combo.is_expanded and then has_focus_ring (batch),
       "Expanded Combo Box must retain its focus ring while it owns focus.");

    Guiyom.Render_Commands.clear (batch);
    combo.set_enabled (False);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       not combo.is_expanded and then
       not combo.is_focused and then
       not has_focus_ring (batch),
       "Disabling an expanded Combo Box must retire popup and focus state.");

    Guiyom.Render_Commands.clear (batch);
    combo.set_enabled (True);
    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      raise;
  end test_combo_focus_remains_visible_while_expanded;

  procedure test_disabled_focus_admission
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    first : Guiyom.Widget.Button.Button_Access := null;
    disabled : Guiyom.Widget.Button.Button_Access := null;
    first_widget : Guiyom.Widget.Widget_Access := null;
    disabled_widget : Guiyom.Widget.Widget_Access := null;
  begin
    initialize (fixture);
    first := Guiyom.Widget.Button.create ("Focused first");
    disabled := Guiyom.Widget.Button.create ("Disabled target");
    first_widget := Guiyom.Widget.Widget_Access(first);
    disabled_widget := Guiyom.Widget.Widget_Access(disabled);
    fixture.window.add_child (first_widget);
    fixture.window.add_child (disabled_widget);
    measure_and_arrange (first_widget);
    measure_and_arrange (disabled_widget);

    disabled.set_enabled (False);
    fixture.window.request_widget_focus (first_widget);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_widget.all.is_focused and then
       not disabled_widget.all.is_focused,
       "An enabled Button must accept an explicit focus request.");

    fixture.window.request_widget_focus (disabled_widget);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_widget.all.is_focused and then
       not disabled_widget.all.is_focused,
       "A disabled focus target must be rejected without stealing current focus.");

    disabled.set_enabled (True);
    disabled.set_focusable (False);
    fixture.window.request_widget_focus (disabled_widget);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_widget.all.is_focused and then
       not disabled_widget.all.is_focused,
       "An enabled but non-focusable target must not steal programmatic keyboard focus.");

    first.set_focusable (False);
    Clair.Test.Assertions.assert_true
      (reporter,
       not first_widget.all.is_focused and then
       not disabled_widget.all.is_focused,
       "Demoting a focused Widget to non-focusable must retire its keyboard focus.");

    first.set_focusable (True);
    fixture.window.request_widget_focus (first_widget);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_widget.all.is_focused,
       "Restoring focusability must allow explicit focus admission again.");

    first.set_enabled (False);
    Clair.Test.Assertions.assert_true
      (reporter,
       not first_widget.all.is_focused and then
       not disabled_widget.all.is_focused,
       "Disabling the focused control must retire its keyboard focus.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_disabled_focus_admission;

  procedure test_activation_keys_reveal_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Interfaces.Unsigned_64;
    root : Guiyom.Widget.Widget_Access := null;
    widget : Guiyom.Widget.Widget_Access;
    revision : Interfaces.Unsigned_64;
    other : Guiyom.Widget.Widget_Access;
    key : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key =>
                 (standard => Guiyom.Events.Standard_Left, others => <>),
               others => <>), others => <>);
    reset : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Input_Reset, others => <>);
  begin
    for expander in reverse Boolean loop
      root := Guiyom.Widget.Tester.create_root_endpoint_probe;
      widget := (if expander then Guiyom.Widget.Widget_Access(
                   Guiyom.Widget.Expander.create ("Header"))
                 else Guiyom.Widget.Widget_Access(
                   Guiyom.Widget.Button.create ("Button")));
      root.add_child (widget);
      for enter_key in Boolean loop
        Guiyom.Widget.Tester.request_root_probe_focus_for_test
          (root, widget, show_indicator => False);
        revision := Guiyom.Widget.Tester.focus_revision_for_test (widget.all);
        key.key.logical_key.standard := Guiyom.Events.Standard_Left;
        widget.dispatch_event (Guiyom.Events.Key_Press, key'access);
        Clair.Test.Assertions.assert_true
          (reporter, not widget.is_focus_visible,
           "Unhandled activation-control key must not promote focus.");
        key.key.logical_key.standard :=
          (if enter_key then Guiyom.Events.Standard_Enter
           else Guiyom.Events.Standard_Space);
        key.text_service_consumed := True;
        widget.dispatch_event (Guiyom.Events.Key_Press, key'access);
        Clair.Test.Assertions.assert_true
          (reporter, not widget.is_focus_visible,
           "IME-consumed activation key must not promote focus.");
        key.text_service_consumed := False;
        widget.dispatch_event (Guiyom.Events.Key_Press, key'access);
        Clair.Test.Assertions.assert_true
          (reporter, widget.is_focus_visible and then
           Guiyom.Widget.Tester.focus_revision_for_test (widget.all) = revision,
           "Accepted activation must reveal without a semantic focus handoff.");
        widget.dispatch_event (Guiyom.Events.Input_Reset, reset'access);
      end loop;
      other := Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Button.create ("New focus owner"));
      root.add_child (other);
      Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, other);
      widget.on_key_press (key'access);
      Clair.Test.Assertions.assert_true
        (reporter, other.is_focused and then not widget.is_focus_visible,
         "Late direct activation delivery must not reacquire old focus.");
      Guiyom.Widget.destroy (root);
    end loop;
  exception
    when others =>
      if root /= null then Guiyom.Widget.destroy (root); end if;
      raise;
  end test_activation_keys_reveal_focus;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Activation keys reveal existing focus",
       test_activation_keys_reveal_focus'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme toggles publish and retire keyboard focus",
       test_toggle_focus_is_visible_and_retires'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme toggles selection visuals",
       test_toggle_selection_visuals'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Expander keyboard focus and transient reset",
       test_expander_keyboard_focus_and_transient_reset'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Expander scale-two logical geometry",
       test_expander_scale_two_geometry'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Combo Box keeps focus while expanded",
       test_combo_focus_remains_visible_while_expanded'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Disabled controls reject and retire keyboard focus",
       test_disabled_focus_admission'access);
  end run;

end Tests.Theme_Interaction_States;

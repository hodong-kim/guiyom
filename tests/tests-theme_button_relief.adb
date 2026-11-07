-- ============================================================================
-- tests-theme_button_relief.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Clair.Status;
with Guiyom.Renderer;
with Guiyom.Renderer_Factory;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Render_Commands;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Theme;
with Guiyom.Theme.Guiyom;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Image_Button;
with Guiyom.Widget.Check_Box;
with Guiyom.Widget.Tester;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Guiyom.Widget.Combo_Box;
with Interfaces;
with System;
with System.Address_To_Access_Conversions;

package body Tests.Theme_Button_Relief is

  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Render_Commands.Command;
  use type Guiyom.Coord;
  use type Clair.Status.Code;
  use type Guiyom.Renderer.Renderer_Access;
  use type Interfaces.Unsigned_32;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Button.Button_Access;
  use type Guiyom.Widget.Combo_Box.Combo_Box_Access;

  package Counter_Conversions is new
    System.Address_To_Access_Conversions (Natural);
  use type Counter_Conversions.Object_Pointer;

  procedure record_click
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma unreferenced (sender);
    counter : constant Counter_Conversions.Object_Pointer :=
      Counter_Conversions.to_pointer (user_data);
  begin
    if counter = null then
      raise Program_Error with "Button click test requires a counter";
    end if;
    counter.all := counter.all + 1;
  end record_click;

  function nth_round_rect
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive)
  return Guiyom.Render_Commands.Command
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

    raise Program_Error with "missing expected Button Round_Rect";
  end nth_round_rect;

  function focus_ring (batch : Guiyom.Render_Commands.Batch)
  return Guiyom.Render_Commands.Command is
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Round_Rect_Corners then
        return command;
      end if;
    end loop;
    raise Program_Error with "missing expected symmetric focus ring";
  end focus_ring;

  function nth_rect
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive)
  return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Rect then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;

    raise Program_Error with "missing expected Button Rect";
  end nth_rect;

  function count_action
    (batch  : Guiyom.Render_Commands.Batch;
     action : Guiyom.Render_Commands.Action)
  return Natural
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = action or else
         (action = Guiyom.Render_Commands.Round_Rect and then
          command.action = Guiyom.Render_Commands.Inset_Round_Rect)
      then
        count := count + 1;
      end if;
    end loop;

    return count;
  end count_action;

  function first_translate
    (batch : Guiyom.Render_Commands.Batch)
  return Guiyom.Render_Commands.Command
  is
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Translate then
        return command;
      end if;
    end loop;

    raise Program_Error with "missing expected Button Translate";
  end first_translate;

  function expected_shadow (color : Guiyom.Color_RGBA) return Guiyom.Color_RGBA
  is
    function darken (channel : Interfaces.Unsigned_8)
    return Interfaces.Unsigned_8 is
    begin
      return Interfaces.Unsigned_8(Natural(channel) * 4 / 5);
    end darken;
  begin
    return
      (red   => darken (color.red),
       green => darken (color.green),
       blue  => darken (color.blue),
       alpha => color.alpha);
  end expected_shadow;

  function expected_blend_half
    (left  : Guiyom.Color_RGBA;
     right : Guiyom.Color_RGBA) return Guiyom.Color_RGBA
  is
    function midpoint
      (a : Interfaces.Unsigned_8;
       b : Interfaces.Unsigned_8) return Interfaces.Unsigned_8 is
    begin
      return Interfaces.Unsigned_8 ((Natural(a) + Natural(b)) / 2);
    end midpoint;
  begin
    return
      (red   => midpoint (left.red, right.red),
       green => midpoint (left.green, right.green),
       blue  => midpoint (left.blue, right.blue),
       alpha => midpoint (left.alpha, right.alpha));
  end expected_blend_half;

  procedure test_default_guiyom_button_relief
    (reporter : in out Clair.Test.Reporter.Context)
  is
    button : Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Relief");
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(button);
    definition : constant Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    batch : Guiyom.Render_Commands.Batch;
    underlay : Guiyom.Render_Commands.Command;
    body_command : Guiyom.Render_Commands.Command;
    translation : Guiyom.Render_Commands.Command;
    press_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    relief : constant Guiyom.Coord :=
      Guiyom.Coord(definition.metrics.control_relief_extent);
    press_offset : constant Guiyom.Coord := Guiyom.Coord'min (relief, 1);
    radius : constant Guiyom.Coord :=
      Guiyom.Coord(definition.metrics.control_corner_radius);
    border_width : constant Guiyom.Coord :=
      Guiyom.Coord(definition.metrics.control_border_width);
    border_color : constant Guiyom.Color_RGBA := definition.palette.border;
    normal_shadow : constant Guiyom.Color_RGBA :=

        (expected_shadow
           (definition.palette.control_bg(Guiyom.Theme.Normal)));
    normal_fill : constant Guiyom.Color_RGBA :=

        (definition.palette.control_bg(Guiyom.Theme.Normal));
    pressed_fill : constant Guiyom.Color_RGBA :=

        (definition.palette.control_bg(Guiyom.Theme.Pressed));
  begin
    widget.all.arrange ((x => 0, y => 0, width => 96, height => 36));
    widget.all.draw (batch);

    underlay := nth_round_rect (batch, 1);
    body_command := nth_round_rect (batch, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       count_action (batch, Guiyom.Render_Commands.Rect) = 0 and then
       count_action (batch, Guiyom.Render_Commands.Round_Rect) = 2 and then
       underlay.rrx = 0 and then
       underlay.rry = relief and then
       underlay.rrw = 96 and then
       underlay.rrh = 36 - relief and then
       underlay.rr_fill_color = normal_shadow and then
       underlay.rr_radius = radius and then
       underlay.rr_border_color = Guiyom.COLOR_TRANSPARENT and then
       underlay.rr_border_width = 0 and then
       body_command.rrx = 0 and then body_command.rry = 0 and then
       body_command.rrw = 96 and then
       body_command.rrh = 36 - relief and then
       body_command.rr_radius = radius and then
       body_command.rr_fill_color = normal_fill and then
       body_command.rr_border_color = border_color and then
       body_command.rr_border_width = border_width,
       "Canonical Button relief must use one borderless bottom underlay.");
    Guiyom.Render_Commands.clear (batch);

    button.all.on_button_press (press_event'access);
    widget.all.draw (batch);
    underlay := nth_round_rect (batch, 1);
    body_command := nth_round_rect (batch, 2);
    translation := first_translate (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       count_action (batch, Guiyom.Render_Commands.Rect) = 0 and then
       count_action (batch, Guiyom.Render_Commands.Round_Rect) = 2 and then
       underlay.rrx = 0 and then underlay.rry = relief and then
       underlay.rr_fill_color = normal_shadow and then
       underlay.rr_border_width = 0 and then
       body_command.rrx = 0 and then
       body_command.rry = press_offset and then
       body_command.rr_fill_color = pressed_fill and then
       translation.tx = 0 and then translation.ty = press_offset,
       "Pressed Button must move down one logical pixel while retaining " &
       "one bounded depth step.");
    Guiyom.Render_Commands.clear (batch);

    widget.all.arrange ((x => 0, y => 0, width => 1, height => 1));
    widget.all.draw (batch);
    body_command := nth_round_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       count_action (batch, Guiyom.Render_Commands.Rect) = 0 and then
       count_action (batch, Guiyom.Render_Commands.Round_Rect) = 1 and then
       body_command.rrx = 0 and then body_command.rry = 0 and then
       body_command.rrw = 1 and then body_command.rrh = 1,
       "Tiny Button allocations must clamp the offset relief to zero.");
    Guiyom.Render_Commands.clear (batch);

    Guiyom.Widget.Button.destroy (button);
    widget := null;
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      if button /= null then
        Guiyom.Widget.Button.destroy (button);
      end if;
      raise;
  end test_default_guiyom_button_relief;

  procedure test_focused_button_relief_boundary
    (reporter : in out Clair.Test.Reporter.Context)
  is
    button : Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Focused relief");
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(button);
    definition : constant Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    batch : Guiyom.Render_Commands.Batch;
    normal_ring  : Guiyom.Render_Commands.Command;
    pressed_ring : Guiyom.Render_Commands.Command;
    body_command : Guiyom.Render_Commands.Command;
    focus_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    press_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    relief : constant Guiyom.Coord :=
      Guiyom.Coord(definition.metrics.control_relief_extent);
    press_offset : constant Guiyom.Coord := Guiyom.Coord'min (relief, 1);
    ring_offset : constant Guiyom.Coord :=
      Guiyom.Coord(definition.metrics.focus_ring_offset);
    ring_stroke : constant Guiyom.Coord :=
      Guiyom.Coord(definition.metrics.focus_ring_width);
    ring_outset : constant Guiyom.Coord := relief + ring_offset;
    ring_expansion : constant Guiyom.Coord := ring_outset * 2;
    ring_width : constant Guiyom.Coord := 96 + ring_expansion;
    ring_height : constant Guiyom.Coord := 36 - relief + ring_expansion;
    ring_radius : constant Guiyom.Coord := Guiyom.Coord'min
      (Guiyom.Coord(definition.metrics.control_corner_radius) + ring_outset,
       Guiyom.Coord'min (ring_width, ring_height) / 2);
  begin
    widget.all.arrange ((x => 0, y => 0, width => 96, height => 36));
    button.all.on_focus_in (focus_event'access);
    Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
    widget.all.draw (batch);

    normal_ring := focus_ring (batch);
    body_command := nth_round_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       count_action (batch, Guiyom.Render_Commands.Round_Rect) = 1 and then
       count_action (batch, Guiyom.Render_Commands.Round_Rect_Corners) = 1 and then
       normal_ring.rrc_fill_color = Guiyom.COLOR_TRANSPARENT and then
       normal_ring.rrc_border_color = definition.palette.focus_ring and then
       normal_ring.rrc_border_width = ring_stroke and then
       normal_ring.rrcx = -ring_outset and then
       normal_ring.rrcy = -ring_outset and then
       normal_ring.rrcw = ring_width and then
       normal_ring.rrch = ring_height and then
       normal_ring.rrc_radii.top_left = Float(ring_radius) and then
       body_command.rry = 0,
       "Keyboard-visible Button focus must render one solid external ring " &
       "symmetrically around the normal front, with shadow omitted.");
    Guiyom.Render_Commands.clear (batch);

    button.all.on_button_press (press_event'access);
    widget.all.draw (batch);
    pressed_ring := focus_ring (batch);
    body_command := nth_round_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       count_action (batch, Guiyom.Render_Commands.Round_Rect) = 1 and then
       count_action (batch, Guiyom.Render_Commands.Round_Rect_Corners) = 1 and then
       body_command.rry = press_offset and then
       pressed_ring.rrcx = normal_ring.rrcx and then
       pressed_ring.rrcy = normal_ring.rrcy and then
       pressed_ring.rrcw = normal_ring.rrcw and then
       pressed_ring.rrch = normal_ring.rrch and then
       pressed_ring.rrc_radii.top_left = normal_ring.rrc_radii.top_left and then
       pressed_ring.rrc_border_color = normal_ring.rrc_border_color and then
       pressed_ring.rrc_border_width = normal_ring.rrc_border_width,
       "Pressed Button feedback must move only the body while the external " &
       "focus ring remains centered on the normal front.");
    Guiyom.Render_Commands.clear (batch);

    Guiyom.Widget.Button.destroy (button);
    widget := null;
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      if button /= null then
        Guiyom.Widget.Button.destroy (button);
      end if;
      raise;
  end test_focused_button_relief_boundary;

  procedure test_semantic_click_handler
    (reporter : in out Clair.Test.Reporter.Context)
  is
    button : Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Semantic click");
    click_count : aliased Natural := 0;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    leave : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Leave, others => <>);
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
  begin
    button.set_click_handler (record_click'access, click_count'address);

    button.on_button_press (press'access);
    button.on_button_release (release'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, click_count, 1,
       "A complete mouse activation must invoke the semantic handler once.");

    button.on_button_press (press'access);
    button.dispatch_event (Guiyom.Events.Mouse_Leave, leave'access);
    button.on_button_release (release'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, click_count, 1,
       "A cancelled mouse activation must not invoke the semantic handler.");

    button.on_key_press (enter_press'access);
    button.on_key_release (enter_release'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, click_count, 2,
       "Enter activation must share the same semantic click handler.");

    button.on_key_press (space_press'access);
    button.on_key_release (space_release'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, click_count, 3,
       "Space activation must share the same semantic click handler.");

    Guiyom.Widget.Button.destroy (button);
  exception
    when others =>
      if button /= null then
        Guiyom.Widget.Button.destroy (button);
      end if;
      raise;
  end test_semantic_click_handler;

  procedure test_disabled_button_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    button : Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Disabled");
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(button);
    label_widget : Guiyom.Widget.Widget_Access := null;
    click_count : aliased Natural := 0;
    definition : constant Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    batch : Guiyom.Render_Commands.Batch;
    body_command : Guiyom.Render_Commands.Command;
    text_mask : Guiyom.Render_Commands.Command;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    enter_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Enter, others => <>);
    key_press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Space, others => <>),
          others => <>),
       others => <>);
    key_release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Release,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Space, others => <>),
          others => <>),
       others => <>);
    disabled_bg : constant Guiyom.Color_RGBA :=
      definition.palette.control_bg(Guiyom.Theme.Disabled);
    disabled_fill : constant Guiyom.Color_RGBA := disabled_bg;
    disabled_border : constant Guiyom.Color_RGBA :=

        (expected_blend_half (definition.palette.border, disabled_bg));
    disabled_text_mask : constant Guiyom.Color_RGBA :=

        ((red   => disabled_bg.red,
          green => disabled_bg.green,
          blue  => disabled_bg.blue,
          alpha => 128));
  begin
    button.set_click_handler (record_click'access, click_count'address);
    label_widget := Guiyom.Widget.Tester.retain_child_for_test (button.all, 1);
    label_widget.all.set_size_policy (Guiyom.preferred_size (40, 14));
    Guiyom.Widget.release_live (label_widget);
    label_widget := null;
    widget.all.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
        vertical   => (minimum => 0, maximum => Guiyom.unbounded_limit)));
    widget.all.arrange ((x => 0, y => 0, width => 96, height => 36));

    Clair.Test.Assertions.assert_true
      (reporter,
       button.is_enabled and then button.is_hit_test_enabled,
       "A new Button must be enabled and pointer-opaque by default.");

    button.set_enabled (False);
    Clair.Test.Assertions.assert_true
      (reporter,
       not button.is_enabled and then
       button.is_hit_test_enabled and then
       button.is_focusable,
       "Disabling a Button must preserve hit-test opacity and intrinsic " &
       "focusability while closing effective interaction admission.");

    button.dispatch_event (Guiyom.Events.Mouse_Enter, enter_event'access);
    button.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    button.dispatch_event (Guiyom.Events.Mouse_Button_Release, release'access);
    button.dispatch_event (Guiyom.Events.Key_Press, key_press'access);
    button.dispatch_event (Guiyom.Events.Key_Release, key_release'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       click_count = 0 and then
       not button.is_hovered and then
       not button.is_pressed,
       "Disabled Button input must not publish hover/press state or activate.");

    widget.all.draw (batch);
    body_command := nth_round_rect (batch, 1);
    text_mask := nth_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       count_action (batch, Guiyom.Render_Commands.Round_Rect) = 1 and then
       body_command.rry = 0 and then
       body_command.rrh = 36 and then
       body_command.rr_fill_color = disabled_fill and then
       body_command.rr_border_color = disabled_border and then
       text_mask.r_fill_color = disabled_text_mask and then
       count_action (batch, Guiyom.Render_Commands.Dashed_Round_Rect) = 0,
       "Disabled Button drawing must remove relief, soften its border and " &
       "text contrast, and omit the focus boundary.");
    Guiyom.Render_Commands.clear (batch);

    button.set_enabled (True);
    button.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    button.dispatch_event (Guiyom.Events.Mouse_Button_Release, release'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       button.is_enabled and then click_count = 1,
       "Re-enabled Button input must resume semantic activation.");

    Guiyom.Widget.Button.destroy (button);
    widget := null;
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      if label_widget /= null then
        Guiyom.Widget.release_live (label_widget);
        label_widget := null;
      end if;
      if button /= null then
        Guiyom.Widget.Button.destroy (button);
      end if;
      raise;
  end test_disabled_button_contract;

  procedure test_default_guiyom_check_box_rounding
    (reporter : in out Clair.Test.Reporter.Context)
  is
    check_box : constant Guiyom.Widget.Check_Box.Check_Box_Access :=
      Guiyom.Widget.Check_Box.create ("");
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(check_box);
    definition : constant Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    batch : Guiyom.Render_Commands.Batch;
    command : Guiyom.Render_Commands.Command;
    indicator : constant Guiyom.Coord :=
      Guiyom.Coord(definition.metrics.indicator_extent);
    expected_radius : constant Guiyom.Coord := Guiyom.Coord'min
      (Guiyom.Coord(definition.metrics.control_corner_radius), indicator / 4);
  begin
    widget.all.arrange ((x => 0, y => 0, width => 48, height => 24));
    widget.all.draw (batch);
    command := nth_round_rect (batch, 1);

    Clair.Test.Assertions.assert_true
      (reporter,
       command.rrw = indicator and then command.rrh = indicator and then
       command.rr_radius = expected_radius and then
       command.rr_radius < indicator / 2,
       "Canonical Check Box must remain a rounded square, not a circle.");

    Guiyom.Render_Commands.clear (batch);
    Guiyom.Widget.destroy (widget);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      if widget /= null then
        Guiyom.Widget.destroy (widget);
      end if;
      raise;
  end test_default_guiyom_check_box_rounding;

  type Cleanup_Combo is new Guiyom.Widget.Combo_Box.Object with record
    settle_calls : Natural := 0;
    fail_settle : Boolean := False;
    fail_local : Boolean := False;
  end record;

  overriding procedure settle_input_cleanup
    (self : in out Cleanup_Combo; cleanup : Guiyom.Widget.Input_Retirement_Cleanup);
  overriding procedure on_input_retired_locked
    (self : in out Cleanup_Combo; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean);

  overriding procedure settle_input_cleanup
    (self : in out Cleanup_Combo; cleanup : Guiyom.Widget.Input_Retirement_Cleanup) is
  begin
    self.settle_calls := self.settle_calls + 1;
    Guiyom.Widget.Combo_Box.settle_input_cleanup
      (Guiyom.Widget.Combo_Box.Object(self), cleanup);
    if self.fail_settle then
      raise Program_Error with "cleanup settlement fixture";
    end if;
  end settle_input_cleanup;

  overriding procedure on_input_retired_locked
    (self : in out Cleanup_Combo; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean) is
  begin
    Guiyom.Widget.Combo_Box.on_input_retired_locked
      (Guiyom.Widget.Combo_Box.Object(self), scope, repaint_needed);
    if self.fail_local then
      raise Program_Error with "local retirement fixture";
    end if;
  end on_input_retired_locked;

  type Reset_Reentry_State is record
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    target : Guiyom.Widget.Widget_Access := null;
    open_popup : Boolean := False;
    calls : Natural := 0;
  end record;
  package Reset_Reentry_Conversions is new
    System.Address_To_Access_Conversions (Reset_Reentry_State);

  function create_input_during_reset
    (sender : access Guiyom.Widget.Object'class;
     ev : access constant Guiyom.Events.Event; user_data : System.Address)
    return Boolean
  is
    pragma Unreferenced (sender, ev);
    state : constant Reset_Reentry_Conversions.Object_Pointer :=
      Reset_Reentry_Conversions.to_pointer (user_data);
    key : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key => (standard => Guiyom.Events.Standard_Space, others => <>),
               others => <>), others => <>);
  begin
    state.calls := state.calls + 1;
    state.window.request_widget_focus (state.target);
    if state.open_popup then
      Guiyom.Widget.Combo_Box.Object(state.target.all).on_clicked;
    else
      state.target.on_key_press (key'access);
    end if;
    return False;
  end create_input_during_reset;

  procedure test_reset_cross_owner_reentry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    second_window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    first, second : Guiyom.Widget.Button.Button_Access := null;
    combo : Guiyom.Widget.Combo_Box.Combo_Box_Access := null;
    state : aliased Reset_Reentry_State;
    listener : Guiyom.Widget.Listener_Id;
    sender : Guiyom.Widget.Widget_Access;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 121, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
    reset : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Input_Reset, others => <>);
    key_release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Release,
       key => (logical_key => (standard => Guiyom.Events.Standard_Space, others => <>),
               others => <>), others => <>);
    procedure cleanup is
    begin
      state.window := Guiyom.Widget.Window.NULL_HANDLE;
      first := null;
      second := null;
      if combo /= null then
        Cleanup_Combo(combo.all).fail_settle := False;
        Cleanup_Combo(combo.all).fail_local := False;
      end if;
      combo := null;
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if not second_window.is_null then Guiyom.Widget.Window.destroy (second_window); end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'unchecked_access,
       initial_client_size => (width => 360, height => 160), title => "Reset owner reentry");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (0, 0, 360, 160));
    first := Guiyom.Widget.Button.create ("Focused");
    second := Guiyom.Widget.Button.create ("Captured");
    combo := new Cleanup_Combo;
    combo.initialize;
    combo.add_item ("New popup");
    window.add_child (Guiyom.Widget.Widget_Access(first));
    window.add_child (Guiyom.Widget.Widget_Access(second));
    window.add_child (Guiyom.Widget.Widget_Access(combo));
    first.arrange ((0, 0, 100, 40));
    second.arrange ((120, 0, 100, 40));
    combo.arrange ((0, 60, 100, 40));
    state.window := window;

    for focus_notifies_first in Boolean loop
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Mouse_Button_Press, press'access);
      window.request_widget_focus (Guiyom.Widget.Widget_Access(first));
      sender := (if focus_notifies_first then Guiyom.Widget.Widget_Access(first)
                 else Guiyom.Widget.Widget_Access(second));
      state.target := (if focus_notifies_first then Guiyom.Widget.Widget_Access(second)
                       else Guiyom.Widget.Widget_Access(first));
      state.calls := 0;
      listener := sender.add_listener
        (Guiyom.Events.Input_Reset, create_input_during_reset'access, state'address);
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Input_Reset, reset'access);
      Clair.Test.Assertions.assert_true (reporter,
        state.calls = 1 and then
        (if focus_notifies_first then second.is_pressed else first.is_pressed),
        "Both original input owners must retire before either reset observer creates keyboard input on the other.");
      sender.remove_listener (Guiyom.Events.Input_Reset, listener);
      state.target.on_key_release (key_release'access);
    end loop;

    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Button_Press, press'access);
    window.request_widget_focus (Guiyom.Widget.Widget_Access(combo));
    state.target := Guiyom.Widget.Widget_Access(combo);
    state.open_popup := True;
    state.calls := 0;
    listener := second.add_listener
      (Guiyom.Events.Input_Reset, create_input_during_reset'access, state'address);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Input_Reset, reset'access);
    Clair.Test.Assertions.assert_true (reporter,
      state.calls = 1 and then combo.is_expanded,
      "Prepared popup cleanup must retain its old publication identity and preserve a callback-created popup.");
    second.remove_listener (Guiyom.Events.Input_Reset, listener);
    combo.on_clicked;
    Guiyom.Widget.Tester.set_pointer_epoch_while_idle_for_test
      (combo.all, Interfaces.Unsigned_64'Pred (Interfaces.Unsigned_64'Last));
    declare
      local_press : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Press,
         button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
      local_release : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Release,
         button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
    begin
      combo.on_button_press (local_press'access);
      combo.on_button_release (local_release'access);
      Clair.Test.Assertions.assert_true (reporter, combo.is_expanded,
        "The final pointer epoch must be able to publish its normal Combo_Box popup.");
      combo.on_input_reset (reset'access);
      Clair.Test.Assertions.assert_true (reporter, not combo.is_expanded,
        "Exhausted pointer notification authority must not suppress exact popup cleanup.");
      combo.on_clicked;
      combo.on_input_reset (reset'access);
      Clair.Test.Assertions.assert_true (reporter, not combo.is_expanded,
        "Keyboard/programmatic popup publication remains exactly cleanable after pointer exhaustion.");
    end;

    -- A retained capability belongs to its captured Window, even when another
    -- Window later assigns the same numeric publication revision.
    combo.on_clicked;
    declare
      old_cleanup : Guiyom.Widget.Input_Retirement_Cleanup;
      token : Guiyom.Widget.Lock_Token;
    begin
      combo.acquire (token);
      combo.capture_input_cleanup_locked (old_cleanup);
      Guiyom.Widget.release (token);
      second_window := Guiyom.Widget.Window.create
        (context => session'unchecked_access,
         initial_client_size => (width => 360, height => 160), title => "Replacement popup owner");
      window.remove_child (Guiyom.Widget.Widget_Access(combo));
      second_window.add_child (Guiyom.Widget.Widget_Access(combo));
      combo.arrange ((0, 0, 100, 40));
      if combo.is_expanded then combo.on_clicked; end if;
      combo.on_clicked;
      Clair.Test.Assertions.assert_true (reporter,
        Guiyom.Widget.Window.Presentation.get_popup_publication_state
          (second_window, Guiyom.Widget.Widget_Access(combo)).is_current_owner,
        "Reparent fixture must publish a new popup in the replacement Window before stale cleanup.");
      combo.settle_input_cleanup (old_cleanup);
      Clair.Test.Assertions.assert_true (reporter,
        combo.is_expanded and then
        Guiyom.Widget.Window.Presentation.get_popup_publication_state
          (second_window, Guiyom.Widget.Widget_Access(combo)).is_current_owner and then
        not Guiyom.Widget.Window.Presentation.get_popup_publication_state
          (window, Guiyom.Widget.Widget_Access(combo)).is_current_owner,
        "Late old-Window cleanup must preserve the replacement popup and its current mirror.");
    end;

    for local_failure in Boolean loop
      declare
        before : constant Natural := Cleanup_Combo(combo.all).settle_calls;
        raised : Boolean := False;
      begin
        if not combo.is_expanded then combo.on_clicked; end if;
        Cleanup_Combo(combo.all).fail_settle := True;
        Cleanup_Combo(combo.all).fail_local := local_failure;
        begin
          combo.on_input_reset (reset'access);
        exception
          when failure : Program_Error =>
            raised := Ada.Exceptions.Exception_Message (failure) =
              (if local_failure then "local retirement fixture" else "cleanup settlement fixture");
        end;
        Cleanup_Combo(combo.all).fail_settle := False;
        Cleanup_Combo(combo.all).fail_local := False;
        Clair.Test.Assertions.assert_true (reporter,
          raised and then Cleanup_Combo(combo.all).settle_calls = before + 1 and then
          not combo.is_expanded,
          "Ambiguous cleanup settlement must run once, preserve the first error, and not strand the old popup.");
      end;
    end loop;
    cleanup;
  exception
    when others => cleanup; raise;
  end test_reset_cross_owner_reentry;

  function retire_pointer_during_focus
    (sender : access Guiyom.Widget.Object'class;
     ev : access constant Guiyom.Events.Event; user_data : System.Address)
    return Boolean
  is
    pragma Unreferenced (ev);
    mode : constant Counter_Conversions.Object_Pointer :=
      Counter_Conversions.to_pointer (user_data);
    cancel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Cancel, others => <>);
  begin
    if mode.all = 0 then
      sender.on_input_reset (cancel'access);
    else
      sender.set_enabled (False);
      sender.set_enabled (True);
    end if;
    return False;
  end retire_pointer_during_focus;

  procedure test_focus_reentry_and_independent_pressed_state
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    button : Guiyom.Widget.Button.Button_Access := null;
    listener : Guiyom.Widget.Listener_Id;
    mode : aliased Natural := 0;
    clicks : aliased Natural := 0;
    expected_clicks : Natural := 0;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
    release_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
    mouse_cancel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Cancel, others => <>);
    key_cancel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Cancel, others => <>);
    key_press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key => (standard => Guiyom.Events.Standard_Space, others => <>),
               others => <>), others => <>);
    key_release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Release,
       key => (logical_key => (standard => Guiyom.Events.Standard_Space, others => <>),
               others => <>), others => <>);
    procedure cleanup is
    begin
      button := null;
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'unchecked_access,
       initial_client_size => (width => 200, height => 100), title => "Pointer focus reentry");
    button := Guiyom.Widget.Button.create ("Focus");
    window.add_child (Guiyom.Widget.Widget_Access(button));
    button.arrange ((0, 0, 100, 40));
    button.set_click_handler (record_click'access, clicks'address);
    for test_mode in 0 .. 1 loop
      mode := test_mode;
      window.request_widget_focus (null);
      listener := button.add_listener
        (Guiyom.Events.Focus_In, retire_pointer_during_focus'access, mode'address);
      button.on_button_press (press'access);
      Clair.Test.Assertions.assert_true (reporter, not button.is_pressed,
        "A focus callback cancellation or enable cycle must prevent the old press from rearming.");
      button.remove_listener (Guiyom.Events.Focus_In, listener);
      button.on_button_release (release_event'access);
      Clair.Test.Assertions.assert_equal_natural (reporter, clicks, expected_clicks,
        "An invalidated focus-time press must not emit a later semantic click.");

      button.on_button_press (press'access);
      Clair.Test.Assertions.assert_true (reporter, button.is_pressed,
        "Fresh pointer admission remains usable after focus callback retirement.");
      button.on_key_press (key_press'access);
      button.on_input_reset (mouse_cancel'access);
      Clair.Test.Assertions.assert_true (reporter, button.is_pressed,
        "Pointer cancellation must preserve an independently held keyboard press.");
      button.on_key_release (key_release'access);
      expected_clicks := expected_clicks + 1;
      Clair.Test.Assertions.assert_equal_natural (reporter, clicks, expected_clicks,
        "Preserved keyboard release must deliver its own semantic click once.");

      button.on_key_press (key_press'access);
      button.on_button_press (press'access);
      button.on_input_reset (key_cancel'access);
      Clair.Test.Assertions.assert_true (reporter, button.is_pressed,
        "Keyboard cancellation must preserve an independently held pointer press.");
      button.on_button_release (release_event'access);
      expected_clicks := expected_clicks + 1;
      Clair.Test.Assertions.assert_equal_natural (reporter, clicks, expected_clicks,
        "Preserved pointer release must deliver its own semantic click once.");
    end loop;
    cleanup;
  exception
    when others => cleanup; raise;
  end test_focus_reentry_and_independent_pressed_state;

  procedure test_symmetric_focus_matrix
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : Guiyom.Widget.Widget_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    batch : Guiyom.Render_Commands.Batch;
    type Sizes is array (Positive range <>) of Guiyom.Size;
    allocations : constant Sizes :=
      [(48, 50), (49, 51), (100, 71), (1, 1), (0, 0), (0, 12), (12, 0)];
    type Extents is array (Positive range <>) of Guiyom.Extent;
    depths : constant Extents := [0, 1, 2, 8];
    borders : constant Extents := [0, 1, 2, 5];
    scales : constant array (Positive range 1 .. 5) of Guiyom.Rational_Scale :=
      [(1, 1), (5, 4), (3, 2), (7, 4), (2, 1)];
    strokes : constant Extents := [0, 1, 2, 7];
    focus_in : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    focus_out : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_Out, others => <>);
    hover : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Enter, others => <>);
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key => (standard => Guiyom.Events.Standard_Space, others => <>),
               others => <>), others => <>);
    cancel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Cancel, others => <>);
    ring, next_ring : Guiyom.Render_Commands.Command;
  begin
    for scale of scales loop
    for circular in Boolean loop
      root := Guiyom.Widget.Tester.create_root_endpoint_probe
        (scales => (display_scale => scale, text_scale_factor => Guiyom.UNIT_SCALE,
                    font_scale => scale));
      widget := (if circular then
        Guiyom.Widget.Widget_Access(Guiyom.Widget.Image_Button.create ("unbound.svg", 24))
        else Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("")));
      root.add_child (widget);
      for allocation of allocations loop
        for depth of depths loop
          for requested_border of borders loop
          for requested_stroke of strokes loop
            for requested_offset in 0 .. 2 loop
              definition.metrics.control_relief_extent := depth;
              definition.metrics.focus_ring_width := requested_stroke;
              definition.metrics.focus_ring_offset := Guiyom.Extent(requested_offset);
              definition.metrics.control_border_width := requested_border;
              Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
              widget.arrange ((0, 0, allocation.width, allocation.height));
              widget.on_focus_in (focus_in'access);
              Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
              widget.draw (batch);
              declare
                relief : constant Guiyom.Extent :=
                  Guiyom.Extent'min (depth, allocation.height / 2);
                front_h : constant Guiyom.Extent := allocation.height - relief;
                diameter : constant Guiyom.Extent :=
                  Guiyom.Extent'min (allocation.width, front_h);
                fw : constant Guiyom.Extent := (if circular then diameter else allocation.width);
                fh : constant Guiyom.Extent := (if circular then diameter else front_h);
                fx : constant Guiyom.Coord := (if circular then (allocation.width - diameter) / 2 else 0);
                fy : constant Guiyom.Coord := (if circular then (front_h - diameter) / 2 else 0);
                stroke : constant Guiyom.Extent := Guiyom.Extent'min
                  (requested_stroke, Guiyom.Extent'min (fw, fh) / 2 + relief + Guiyom.Extent(requested_offset));
                border : constant Guiyom.Extent := Guiyom.Extent'min (requested_border, Guiyom.Extent'min (fw, fh) / 2);
                present : constant Boolean := fw > 0 and then fh > 0 and then stroke > 0;
              begin
                Clair.Test.Assertions.assert_true (reporter,
                  count_action (batch, Guiyom.Render_Commands.Round_Rect_Corners) =
                    (if present then 1 else 0),
                  "Focus emission is bounded and empty/zero-stroke geometry stays empty.");
                if present then
                  ring := focus_ring (batch);
                  Clair.Test.Assertions.assert_true (reporter,
                    2 * ring.rrcx + ring.rrcw = 2 * fx + fw and then
                    2 * ring.rrcy + ring.rrch = 2 * fy + fh and then
                    fw - ring.rrcw = fh - ring.rrch and then
                    2 * (ring.rrcy + ring.rrch - (fy + fh + relief)) >= ring.rrc_border_width and then
                    2 * (fx - ring.rrcx) >= ring.rrc_border_width + border and then
                    ring.rrc_radii.top_left = ring.rrc_radii.top_right and then
                    ring.rrc_radii.top_left = ring.rrc_radii.bottom_left and then
                    ring.rrc_radii.top_left = ring.rrc_radii.bottom_right and then
                    (if circular then ring.rrcw = ring.rrch and then
                       ring.rrc_radii.top_left = Float(ring.rrcw) / 2.0),
                    "Ring center, all four outsets, stroke clearance and exact odd/even circular radii agree.");
                  if circular and then diameter mod 2 = 1 then
                    -- Integer-radius odd fronts are rounded squares, slightly
                    -- outside the ideal circle near their corners. Strict
                    -- integer half-sums reserve that fractional contour excess.
                    Clair.Test.Assertions.assert_true (reporter,
                      2 * (fx - ring.rrcx - relief) > ring.rrc_border_width and then
                      2 * (fx - ring.rrcx - Guiyom.Extent'min (1, relief)) >
                        ring.rrc_border_width + border,
                      "Odd circular focus clears integer-radius front and relief contours, including even strokes.");
                  end if;
                  Guiyom.Render_Commands.clear (batch);
                  widget.on_mouse_enter (hover'access);
                  widget.draw (batch);
                  next_ring := focus_ring (batch);
                  Clair.Test.Assertions.assert_true (reporter, next_ring = ring,
                    "Hover does not move or reshape the normal-front ring.");
                  Guiyom.Render_Commands.clear (batch);
                  widget.on_key_press (press'access);
                  widget.draw (batch);
                  next_ring := focus_ring (batch);
                  Clair.Test.Assertions.assert_true (reporter,
                    next_ring = ring and then
                    2 * (ring.rrcy + ring.rrch -
                      (fy + fh + Guiyom.Extent'min (1, relief))) >=
                        ring.rrc_border_width + border,
                    "Keyboard press keeps the ring fixed and outside the displaced front border.");
                  Guiyom.Render_Commands.clear (batch);
                  widget.on_input_reset (cancel'access);
                end if;
                Guiyom.Render_Commands.clear (batch);
                widget.on_focus_out (focus_out'access);
                widget.draw (batch);
                Clair.Test.Assertions.assert_true (reporter,
                  count_action (batch, Guiyom.Render_Commands.Round_Rect_Corners) = 0,
                  "Focus loss removes the old external ring.");
                Guiyom.Render_Commands.clear (batch);
                widget.set_enabled (False);
                Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
                widget.draw (batch);
                Clair.Test.Assertions.assert_true (reporter,
                  count_action (batch, Guiyom.Render_Commands.Round_Rect_Corners) = 0,
                  "Disabled chrome never emits a stale keyboard-focus ring.");
                Guiyom.Render_Commands.clear (batch);
                widget.set_enabled (True);
              end;
            end loop;
          end loop;
          end loop;
        end loop;
      end loop;
      Guiyom.Widget.destroy (root);
      widget := null;
    end loop;
    end loop;
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      if root /= null then Guiyom.Widget.destroy (root); end if;
      raise;
  end test_symmetric_focus_matrix;

  procedure test_native_focus_pixels
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease : Guiyom.Rendering_Profile.Profile_Lease;
    renderer : Guiyom.Renderer.Renderer_Access := null;
    factory : Guiyom.Renderer_Factory.Factory_Access;
    ready : Boolean := False;
    root, widget : Guiyom.Widget.Widget_Access := null;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    batch : Guiyom.Render_Commands.Batch;
    type Chrome_Style is (Canonical, Thick_Border, Flat_Even_Border);
    type Pixel_Buffer is array (0 .. 96 * 96 - 1) of Interfaces.Unsigned_32;
    package Pixels is new System.Address_To_Access_Conversions (Pixel_Buffer);
    focus_in : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    focus_out : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_Out, others => <>);
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key => (standard => Guiyom.Events.Standard_Space, others => <>),
               others => <>), others => <>);
    cancel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Cancel, others => <>);
    procedure require_ok (status : Clair.Status.Code) is
    begin
      if status /= Clair.Status.OK then
        raise Program_Error with "Focus raster fixture provider operation failed";
      end if;
    end require_ok;
    procedure paint (clipped : Boolean := False) is
    begin
      Guiyom.Render_Commands.clear (batch);
      batch.commands.Append
        (Guiyom.Render_Commands.Command'
           (action => Guiyom.Render_Commands.Clear, clear_color => Guiyom.COLOR_BLACK));
      batch.commands.Append
        (Guiyom.Render_Commands.Command'
           (action => Guiyom.Render_Commands.Save));
      if clipped then
        batch.commands.Append
          (Guiyom.Render_Commands.Command'
             (action => Guiyom.Render_Commands.Clip_Rect,
              cx => 20, cy => 20, cw => 48, ch => 50));
      end if;
      batch.commands.Append
        (Guiyom.Render_Commands.Command'
           (action => Guiyom.Render_Commands.Translate, tx => 20, ty => 20));
      widget.draw (batch);
      batch.commands.Append
        (Guiyom.Render_Commands.Command'
           (action => Guiyom.Render_Commands.Restore));
      renderer.draw_batch (batch, 0);
    end paint;
    procedure check_support
      (diameter : Positive; circular : Boolean; style : Chrome_Style)
    is
          pixels_ptr : constant Pixels.Object_Pointer := Pixels.To_Pointer (renderer.get_pixels(0));
          ring : constant Guiyom.Render_Commands.Command := focus_ring (batch);
          outside_ink : Natural := 0;
          left_ink, right_ink, top_ink, bottom_ink : Boolean := False;
          min_x, min_y : Natural := 96;
          max_x, max_y : Natural := 0;
          max_difference : Natural := 0;
          function ink (x, y : Natural) return Integer is
            (Integer(pixels_ptr(y * 96 + x) and 255));
          mirror : constant Natural := 40 + diameter - 1;
          half_stroke : constant Integer := Integer(ring.rrc_border_width) / 2;
          expected_left : constant Integer := 20 + Integer(ring.rrcx) - half_stroke;
          expected_top : constant Integer := 20 + Integer(ring.rrcy) - half_stroke;
          expected_right : constant Integer :=
            20 + Integer(ring.rrcx + ring.rrcw) + half_stroke - 1;
          expected_bottom : constant Integer :=
            20 + Integer(ring.rrcy + ring.rrch) + half_stroke - 1;
        begin
          -- These native fixtures use the canonical even-width stroke. Exact
          -- contour symmetry is checked by the geometry matrix; HiDPI 5.3
          -- leaves antialiasing coverage precision to the backend. Check the
          -- actual painted support, not identical mirrored sample intensities.
          Clair.Test.Assertions.assert_true (reporter,
            ring.rrc_border_width = 2,
            "Native support fixture uses a two-pixel centered stroke.");
          for y in 0 .. 95 loop
            for x in 0 .. 95 loop
              if ink (x, y) > 0 then
                min_x := Natural'min (min_x, x);
                min_y := Natural'min (min_y, y);
                max_x := Natural'max (max_x, x);
                max_y := Natural'max (max_y, y);
                left_ink := left_ink or else x < 20;
                right_ink := right_ink or else x >= diameter + 20;
                top_ink := top_ink or else y < 20;
                bottom_ink := bottom_ink or else y >= diameter + 20 + Natural(definition.metrics.control_relief_extent);
                if x < 20 or else y < 20 or else
                   x >= diameter + 20 or else y >= diameter + 20 + Natural(definition.metrics.control_relief_extent)
                then
                  outside_ink := outside_ink + 1;
                end if;
              end if;
            end loop;
          end loop;
          for y in 12 .. diameter + 27 loop
            for x in 12 .. diameter + 27 loop
              max_difference := Natural'max
                (max_difference, Natural'max
                  (abs (ink(x, y) - ink(mirror - x, y)),
                   abs (ink(x, y) - ink(x, mirror - y))));
              if circular then
                max_difference := Natural'max
                  (max_difference, abs (ink(x, y) - ink(x => y, y => x)));
              end if;
            end loop;
          end loop;
          Clair.Test.Reporter.info (reporter,
            "Focus raster: circular=" & Boolean'Image(circular) &
            " style=" & Chrome_Style'Image(style) &
            " diameter=" & Integer'Image(diameter) &
            " outside=" & Natural'Image(outside_ink) &
            " max_difference=" & Natural'Image(max_difference));
          Clair.Test.Assertions.assert_true (reporter,
            left_ink and then right_ink and then top_ink and then bottom_ink and then
            min_x = expected_left and then min_y = expected_top and then
            max_x = expected_right and then max_y = expected_bottom,
            "Native ring support reaches the symmetric stroke bounds outside all four allocation edges.");
    end check_support;
    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);
      if root /= null then Guiyom.Widget.destroy (root); end if;
      widget := null;
      if renderer /= null then
        require_ok (Guiyom.Renderer_Factory.destroy_renderer (factory.all, renderer));
      end if;
      if Guiyom.Rendering_Profile.is_active (lease) then
        require_ok (Guiyom.Rendering_Profile.release (lease));
      end if;
      if ready then
        require_ok (Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize (fixture));
        ready := False;
      end if;
    end cleanup;
  begin
    require_ok (Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize (fixture));
    ready := True;
    require_ok (Guiyom.Rendering_Profile.acquire
      (Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile(fixture).all, lease));
    factory := Guiyom.Renderer_Factory.from_provider
      (Guiyom.Rendering_Profile.get_graphics_provider(lease));
    require_ok (Guiyom.Renderer_Factory.create_renderer (factory.all, 96, 96, renderer));
    definition.palette.focus_ring := Guiyom.COLOR_WHITE;
    definition.palette.control_bg := [others => Guiyom.COLOR_BLACK];
    definition.palette.border := Guiyom.COLOR_BLACK;
    root := Guiyom.Widget.Tester.create_root_endpoint_probe (theme => definition);
    for circular in Boolean loop
      widget := (if circular then
        Guiyom.Widget.Widget_Access(Guiyom.Widget.Image_Button.create ("unbound.svg", 24))
        else Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("")));
      root.add_child (widget);
      for style in Chrome_Style loop
        definition.metrics.control_border_width :=
          (case style is when Canonical => 1, when Thick_Border => 5,
           when Flat_Even_Border => 2);
        definition.metrics.control_relief_extent :=
          (if style = Flat_Even_Border then 0 else 2);
        definition.metrics.focus_ring_offset :=
          (if style = Flat_Even_Border then 0 else 2);
        Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
      for diameter in 48 .. 49 loop
        widget.arrange ((0, 0, Guiyom.Coord(diameter), Guiyom.Coord(diameter) + definition.metrics.control_relief_extent));
        widget.on_focus_in (focus_in'access);
        Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
        paint;
        check_support (diameter, circular, style);
        declare
          full_pixels : constant Pixel_Buffer := Pixels.To_Pointer (renderer.get_pixels(0)).all;
          ring : constant Guiyom.Render_Commands.Command := focus_ring (batch);
          standalone : Guiyom.Render_Commands.Batch;
          differing_pixels : Natural := 0;
          first_difference : Natural := 0;
          max_difference : Natural := 0;
        begin
          standalone.commands.Append
            (Guiyom.Render_Commands.Command'
               (action => Guiyom.Render_Commands.Clear, clear_color => Guiyom.COLOR_BLACK));
          standalone.commands.Append
            (Guiyom.Render_Commands.Command'
               (action => Guiyom.Render_Commands.Translate, tx => 20, ty => 20));
          standalone.commands.Append (ring);
          renderer.draw_batch (standalone, 0);
          for index in full_pixels'Range loop
            declare
              difference : constant Natural := abs
                (Integer(full_pixels(index) and 255) -
                 Integer(Pixels.To_Pointer (renderer.get_pixels(0))(index) and 255));
            begin
              if difference > 0 then
                if differing_pixels = 0 then first_difference := index; end if;
                differing_pixels := differing_pixels + 1;
                max_difference := Natural'max (max_difference, difference);
              end if;
            end;
          end loop;
          Guiyom.Render_Commands.clear (standalone);
          -- Adjacent disjoint contours may share fringe samples (including
          -- one-count coverage in the canonical circular case). That is not
          -- contour overlap or ring movement; record it without an invented
          -- backend-independent intensity threshold.
          Clair.Test.Reporter.info (reporter,
            "Chrome/ring fringe samples: circular=" & Boolean'Image(circular) &
            " style=" & Chrome_Style'Image(style) & " diameter=" & Integer'Image(diameter) &
            " differences=" & Natural'Image(differing_pixels) &
            " first=" & Natural'Image(first_difference) &
            " max=" & Natural'Image(max_difference));
        end;
        declare
          normal : constant Pixel_Buffer := Pixels.To_Pointer (renderer.get_pixels(0)).all;
          normal_ring : constant Guiyom.Render_Commands.Command := focus_ring (batch);
          stable : Boolean := True;
        begin
          widget.on_key_press (press'access);
          paint;
          check_support (diameter, circular, style);
          Clair.Test.Assertions.assert_true (reporter, focus_ring (batch) = normal_ring,
            "Press keeps the exact committed ring geometry and style stationary.");
          declare
            standalone : Guiyom.Render_Commands.Batch;
          begin
            standalone.commands.Append
              (Guiyom.Render_Commands.Command'
                 (action => Guiyom.Render_Commands.Clear, clear_color => Guiyom.COLOR_BLACK));
            standalone.commands.Append
              (Guiyom.Render_Commands.Command'
                 (action => Guiyom.Render_Commands.Translate, tx => 20, ty => 20));
            standalone.commands.Append (focus_ring (batch));
            renderer.draw_batch (standalone, 0);
            Guiyom.Render_Commands.clear (standalone);
          end;
          declare
            pressed : constant Pixels.Object_Pointer := Pixels.To_Pointer (renderer.get_pixels(0));
          begin
            for index in normal'Range loop
              stable := stable and then (normal(index) and 255) = (pressed(index) and 255);
            end loop;
          end;
          Clair.Test.Assertions.assert_true (reporter, stable,
            "Isolated ring raster remains identical during press feedback.");
          widget.on_input_reset (cancel'access);
        end;
        widget.on_focus_out (focus_out'access);
        paint;
        declare
          pixels_ptr : constant Pixels.Object_Pointer := Pixels.To_Pointer (renderer.get_pixels(0));
          clear : Boolean := True;
        begin
          for pixel of pixels_ptr.all loop
            clear := clear and then (pixel and 255) = 0;
          end loop;
          Clair.Test.Assertions.assert_true (reporter, clear,
            "Full-frame repaint after focus loss clears every old overflow ring pixel.");
        end;
      end loop;
      widget.arrange ((0, 0, 48, 50));
      widget.on_focus_in (focus_in'access);
      Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
      paint (clipped => True);
      declare
        pixels_ptr : constant Pixels.Object_Pointer := Pixels.To_Pointer (renderer.get_pixels(0));
        contained : Boolean := True;
      begin
        for y in 0 .. 95 loop
          for x in 0 .. 95 loop
            if x < 20 or else x >= 68 or else y < 20 or else y >= 70 then
              contained := contained and then (pixels_ptr(y * 96 + x) and 255) = 0;
            end if;
          end loop;
        end loop;
        Clair.Test.Assertions.assert_true (reporter, contained,
          "Focus overflow honors an explicit ancestor viewport clip.");
      end;
      end loop;
      root.remove_child (widget);
      Guiyom.Widget.destroy (widget);
    end loop;
    cleanup;
  exception
    when others => cleanup; raise;
  end test_native_focus_pixels;

  procedure test_focus_geometry_limits
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root, widget : Guiyom.Widget.Widget_Access := null;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    batch : Guiyom.Render_Commands.Batch;
    focus_in : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
  begin
    for circular in Boolean loop
      root := Guiyom.Widget.Tester.create_root_endpoint_probe;
      widget := (if circular then
        Guiyom.Widget.Widget_Access(Guiyom.Widget.Image_Button.create ("unbound.svg", 24))
        else Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("")));
      root.add_child (widget);
      widget.arrange ((0, 0, 49, 51));
      definition.metrics.focus_ring_offset := Guiyom.Extent'last;
      Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
      for attempt in 1 .. 16 loop
        widget.on_focus_in (focus_in'access);
        Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
        batch.commands.Append
          (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Save));
        declare
          rejected : Boolean := False;
        begin
          begin
            widget.draw (batch);
          exception
            when Constraint_Error => rejected := True;
          end;
          Clair.Test.Assertions.assert_true (reporter,
            rejected and then Natural(batch.commands.Length) = 1 and then
            batch.commands.First_Element.action = Guiyom.Render_Commands.Save,
            "Repeated unrepresentable focus geometry preserves the caller batch before chrome publication.");
        end;
        Guiyom.Render_Commands.clear (batch);
      end loop;
      Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, False);
      widget.draw (batch);
      Clair.Test.Assertions.assert_true (reporter,
        count_action (batch, Guiyom.Render_Commands.Round_Rect_Corners) = 0,
        "Hidden focus does not evaluate unusable ring geometry.");
      Clair.Test.Assertions.assert_true
        (reporter,
         count_action (batch, Guiyom.Render_Commands.Round_Rect) = 2,
         "A rejected ring leaves no sticky suppression on later hidden paint.");
      Guiyom.Render_Commands.clear (batch);
      widget.set_enabled (False);
      Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
      widget.draw (batch);
      Clair.Test.Assertions.assert_true (reporter,
        count_action (batch, Guiyom.Render_Commands.Round_Rect_Corners) = 0,
        "Disabled focus does not evaluate unusable ring geometry.");
      Guiyom.Render_Commands.clear (batch);
      widget.set_enabled (True);
      definition.metrics.focus_ring_width := 0;
      Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
      Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
      widget.draw (batch);
      Clair.Test.Assertions.assert_true (reporter,
        count_action (batch, Guiyom.Render_Commands.Round_Rect_Corners) = 0,
        "Zero-width focus does not evaluate unusable ring geometry.");
      Clair.Test.Assertions.assert_true
        (reporter,
         count_action (batch, Guiyom.Render_Commands.Round_Rect) = 2,
         "A zero-width ring preserves the enabled shadow underlay.");
      Guiyom.Render_Commands.clear (batch);
      definition := Guiyom.Theme.default_definition;
      Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
      Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
      widget.draw (batch);
      Clair.Test.Assertions.assert_true (reporter,
        count_action (batch, Guiyom.Render_Commands.Round_Rect_Corners) = 1,
        "A representable theme resumes ordinary focus after repeated rejected draws.");
      Guiyom.Render_Commands.clear (batch);
      if circular then
        definition.metrics.focus_ring_offset := 3;
        Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
        widget.arrange ((0, 0, 16_777_217, 16_777_219));
        widget.draw (batch);
        declare
          ring : constant Guiyom.Render_Commands.Command := focus_ring (batch);
        begin
          Clair.Test.Assertions.assert_true (reporter,
            ring.rrcw = 16_777_227 and then ring.rrch = ring.rrcw and then
            ring.rrc_radii.top_left = Float(ring.rrcw) / 2.0 and then
            ring.rrc_radii.top_right = ring.rrc_radii.top_left and then
            ring.rrc_radii.bottom_left = ring.rrc_radii.top_left and then
            ring.rrc_radii.bottom_right = ring.rrc_radii.top_left,
            "Large odd circular rings derive radius from the final extent without float-addition distortion.");
        end;
        Guiyom.Render_Commands.clear (batch);
      end if;
      Guiyom.Widget.destroy (root);
      widget := null;
    end loop;
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      if root /= null then Guiyom.Widget.destroy (root); end if;
      raise;
  end test_focus_geometry_limits;

  procedure test_emitted_focus_suppresses_only_underlay
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Rect;
    root, widget : Guiyom.Widget.Widget_Access := null;
    definition : Guiyom.Theme.Definition;
    baseline, focused, restored : Guiyom.Render_Commands.Batch;
    allocation : Guiyom.Rect;
    ring : Guiyom.Render_Commands.Command;
    scales : constant array (1 .. 5) of Guiyom.Rational_Scale :=
      [(1, 1), (5, 4), (3, 2), (7, 4), (2, 1)];
    press : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key =>
                 (standard => Guiyom.Events.Standard_Space, others => <>),
               others => <>), others => <>);
    reset : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Input_Reset, others => <>);

    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (baseline);
      Guiyom.Render_Commands.clear (focused);
      Guiyom.Render_Commands.clear (restored);
      if root /= null then Guiyom.Widget.destroy (root); end if;
      widget := null;
    end cleanup;

    function same_commands
      (left, right : Guiyom.Render_Commands.Batch) return Boolean is
    begin
      if Natural(left.commands.length) /= Natural(right.commands.length) then
        return False;
      end if;
      for index in 1 .. Natural(left.commands.length) loop
        if left.commands.element (index) /= right.commands.element (index) then
          return False;
        end if;
      end loop;
      return True;
    end same_commands;
  begin
    for dark in Boolean loop
      for scale of scales loop
        for circular in Boolean loop
          definition := (if dark then Guiyom.Theme.Guiyom.dark
                         else Guiyom.Theme.Guiyom.light);
          definition.metrics.control_relief_extent := 2;
          definition.metrics.focus_ring_width := 2;
          definition.metrics.focus_ring_offset := 2;
          root := Guiyom.Widget.Tester.create_root_endpoint_probe
            (theme => definition,
             scales => (display_scale => scale,
                        text_scale_factor => Guiyom.UNIT_SCALE,
                        font_scale => scale));
          widget := (if circular then Guiyom.Widget.Widget_Access
                       (Guiyom.Widget.Image_Button.create ("unbound.svg", 24))
                     else Guiyom.Widget.Widget_Access
                       (Guiyom.Widget.Button.create ("")));
          root.add_child (widget);
          widget.arrange ((0, 0, 49, 51));
          allocation := widget.get_geometry;
          for pressed in Boolean loop
            widget.dispatch_event (Guiyom.Events.Input_Reset, reset'access);
            Guiyom.Widget.Tester.request_root_probe_focus_for_test
              (root, widget, show_indicator => False);
            if pressed then
              widget.dispatch_event (Guiyom.Events.Key_Press, press'access);
              Guiyom.Widget.Tester.request_root_probe_focus_for_test
                (root, widget, show_indicator => False);
            end if;
            widget.draw (baseline);
            Clair.Test.Assertions.assert_true
              (reporter, widget.is_focused and then
               count_action (baseline, Guiyom.Render_Commands.Round_Rect) = 2
               and then count_action
                 (baseline, Guiyom.Render_Commands.Round_Rect_Corners) = 0,
               "Pointer-hidden indication retains the existing shadow.");

            Guiyom.Widget.Tester.request_root_probe_focus_for_test
              (root, widget);
            widget.draw (focused);
            Clair.Test.Assertions.assert_true
              (reporter,
               count_action (focused, Guiyom.Render_Commands.Round_Rect) = 1
               and then count_action
                 (focused, Guiyom.Render_Commands.Round_Rect_Corners) = 1,
               "An emitted focus ring suppresses exactly the shadow underlay.");
            declare
              index : Positive := 2;
            begin
              for command of focused.commands loop
                if command.action /=
                  Guiyom.Render_Commands.Round_Rect_Corners
                then
                  Clair.Test.Assertions.assert_true
                    (reporter, index <= Natural(baseline.commands.length)
                     and then command = baseline.commands.element (index),
                     "Focus preserves every front/content command.");
                  index := index + 1;
                end if;
              end loop;
              Clair.Test.Assertions.assert_true
                (reporter, index = Natural(baseline.commands.length) + 1 and
                 widget.get_geometry = allocation,
                 "Focus suppression changes neither allocation nor content.");
            end;
            if pressed then
              Clair.Test.Assertions.assert_true
                (reporter, focus_ring (focused) = ring,
                 "Press feedback retains the exact stationary focus ring.");
            else
              ring := focus_ring (focused);
            end if;

            Guiyom.Widget.Tester.request_root_probe_focus_for_test
              (root, widget, show_indicator => False);
            widget.draw (restored);
            Clair.Test.Assertions.assert_true
              (reporter, same_commands (baseline, restored),
               "Hiding the ring restores the exact prior shadowed paint.");
            Guiyom.Render_Commands.clear (restored);

            definition.metrics.focus_ring_width := 0;
            Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
            Guiyom.Widget.Tester.request_root_probe_focus_for_test
              (root, widget);
            widget.draw (restored);
            Clair.Test.Assertions.assert_true
              (reporter, same_commands (baseline, restored),
               "Visible focus with zero ring width must retain its shadow.");
            Guiyom.Render_Commands.clear (baseline);
            Guiyom.Render_Commands.clear (focused);
            Guiyom.Render_Commands.clear (restored);
            definition.metrics.focus_ring_width := 2;
            Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
          end loop;
          widget.dispatch_event (Guiyom.Events.Input_Reset, reset'access);
          definition.metrics.control_relief_extent := 0;
          definition.metrics.focus_ring_offset := 0;
          Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
          widget.arrange ((0, 0, 1, 1));
          Guiyom.Widget.Tester.request_root_probe_focus_for_test
            (root, widget, show_indicator => False);
          widget.draw (baseline);
          Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, widget);
          widget.draw (focused);
          Clair.Test.Assertions.assert_true
            (reporter, same_commands (baseline, focused) and then
             count_action
               (focused, Guiyom.Render_Commands.Round_Rect_Corners) = 0,
             "Positive requested stroke resolving to zero changes no paint.");
          Guiyom.Render_Commands.clear (baseline);
          Guiyom.Render_Commands.clear (focused);
          definition.metrics.control_relief_extent := 2;
          definition.metrics.focus_ring_offset := 2;
          Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
          widget.arrange (allocation);
          widget.set_enabled (False);
          Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
          widget.draw (focused);
          Clair.Test.Assertions.assert_true
            (reporter,
             count_action (focused, Guiyom.Render_Commands.Round_Rect) = 1
             and then count_action
               (focused, Guiyom.Render_Commands.Round_Rect_Corners) = 0,
             "Disabled chrome keeps its existing no-shadow/no-ring behavior.");
          cleanup;
        end loop;
      end loop;
    end loop;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin cleanup;
        exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_emitted_focus_suppresses_only_underlay;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Emitted Button focus suppresses only the shadow command",
       test_emitted_focus_suppresses_only_underlay'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Checked focus geometry limits", test_focus_geometry_limits'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Symmetric Button focus matrix", test_symmetric_focus_matrix'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Input reset cross-owner reentry", test_reset_cross_owner_reentry'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Pointer focus reentry and independent pressed state",
       test_focus_reentry_and_independent_pressed_state'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Canonical Guiyom Button offset relief",
       test_default_guiyom_button_relief'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Button focus encloses raised relief",
       test_focused_button_relief_boundary'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Button semantic click handler",
       test_semantic_click_handler'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Button disabled interaction and Theme state",
       test_disabled_button_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Canonical Guiyom Check Box rounded-square geometry",
       test_default_guiyom_check_box_rounding'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Native symmetric focus pixels", test_native_focus_pixels'access);
  end run;

end Tests.Theme_Button_Relief;

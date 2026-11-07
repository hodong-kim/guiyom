-- ============================================================================
-- tests-theme_control_metrics.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with GNAT.OS_Lib;
with Ada.Text_IO;
with Ada.Exceptions;
with Guiyom.Widget.Hyperlink;
with Guiyom.Render_Commands;
with Ada.Unchecked_Deallocation;
with Ada.Unchecked_Conversion;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Menus;
with Guiyom.Widget.Menu_Bar;
with Guiyom.Widget.Label;
with Guiyom.Session;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Theme.Guiyom;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Expander;
with Guiyom.Widget.Expander.Tester;
with Guiyom.Widget.Tab_View;
with Guiyom.Widget.Combo_Box;
with Guiyom.Widget.Text_Field;
with Guiyom.Widget.Check_Box;
with Guiyom.Widget.Radio_Button;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Scroll_Bar;
with Guiyom.Widget.Switch;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;

package body Tests.Theme_Control_Metrics is

  procedure stop_failed_fixture
    (primary, secondary : Ada.Exceptions.Exception_Occurrence) is
  begin
    begin
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
        Ada.Exceptions.Exception_Information(primary));
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
        Ada.Exceptions.Exception_Information(secondary));
    exception
      when others => null;
    end;
    GNAT.OS_Lib.OS_Exit (1);
  end stop_failed_fixture;


  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Coord;
  use type Guiyom.Rational_Scale;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Size;
  use type Guiyom.Theme.Revision;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Scroll.Context_Access;

  procedure deallocate_scroll_context is new Ada.Unchecked_Deallocation
    (Object => Guiyom.Widget.Scroll.Context,
     Name   => Guiyom.Widget.Scroll.Context_Access);

  procedure free_scroll_context (context : in out Guiyom.Widget.Scroll.Context_Access) is
  begin
    deallocate_scroll_context (context);
  exception
    when error : others =>
      -- Unchecked_Deallocation gives no retryable consumption receipt.
      stop_failed_fixture (error, error);
  end free_scroll_context;

  type Test_Fixture is limited record
    session             : aliased Guiyom.Session.Context;
    first_window        : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    second_window       : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
  end record;

  procedure finalize (fixture : in out Test_Fixture);

  procedure initialize
    (fixture       : in out Test_Fixture;
     second_window : Boolean := False) is
  begin
    Guiyom.Session.Runtime_Fixture.initialize (fixture.session);
    fixture.session_initialized := True;

    fixture.first_window := Guiyom.Widget.Window.create
                              (context             => fixture.session'unchecked_access,
                               initial_client_size =>
                                 (width  => Guiyom.Extent(640),
                                  height => Guiyom.Extent(480)),
                               title               => "Metrics first");

    if second_window then
      fixture.second_window := Guiyom.Widget.Window.create
                                 (context             => fixture.session'unchecked_access,
                                  initial_client_size =>
                                    (width  => Guiyom.Extent(640),
                                     height => Guiyom.Extent(480)),
                                  title               => "Metrics second");
    end if;
  exception
    when others =>
      finalize (fixture);
      raise;
  end initialize;

  procedure finalize (fixture : in out Test_Fixture) is
  begin
    if not fixture.second_window.is_null then
      Guiyom.Widget.Window.destroy (fixture.second_window);
    end if;

    if not fixture.first_window.is_null then
      Guiyom.Widget.Window.destroy (fixture.first_window);
    end if;

    if fixture.session_initialized then
      Guiyom.Session.Runtime_Fixture.finalize (fixture.session);
      fixture.session_initialized := False;
    end if;
  end finalize;

  function unbounded_constraints return Guiyom.Measure_Constraints is
  begin
    return
      (horizontal =>
         (minimum => 0, maximum => Guiyom.unbounded_limit),
       vertical =>
         (minimum => 0, maximum => Guiyom.unbounded_limit));
  end unbounded_constraints;

  procedure measure_and_arrange (widget : Guiyom.Widget.Widget_Access)
  is
    result : Guiyom.Measure_Result;
  begin
    widget.all.measure (unbounded_constraints);
    result := widget.all.get_measure_result;
    widget.all.arrange
      ((x      => 0,
        y      => 0,
        width  => result.preferred.width,
        height => result.preferred.height));
  end measure_and_arrange;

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

    raise Program_Error with "missing expected Round_Rect command";
  end nth_round_rect;

  function nth_rect_as_float
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive)
  return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Rect_As_Float then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;

    raise Program_Error with "missing expected Rect_As_Float command";
  end nth_rect_as_float;

  function nth_round_rect_corners
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive)
  return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action in Guiyom.Render_Commands.Round_Rect_Corners |
                           Guiyom.Render_Commands.Inset_Round_Rect_Corners then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;

    raise Program_Error with "missing expected Round_Rect_Corners command";
  end nth_round_rect_corners;

  function count_action
    (batch  : Guiyom.Render_Commands.Batch;
     action : Guiyom.Render_Commands.Action) return Natural
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = action or else
         (action = Guiyom.Render_Commands.Round_Rect and then
          command.action = Guiyom.Render_Commands.Inset_Round_Rect) or else
         (action = Guiyom.Render_Commands.Round_Rect_Corners and then
          command.action = Guiyom.Render_Commands.Inset_Round_Rect_Corners)
      then
        count := count + 1;
      end if;
    end loop;
    return count;
  end count_action;

  function physical
    (widget : Guiyom.Widget.Widget_Access;
     value  : Guiyom.Extent)
  return Guiyom.Coord
  is
    pragma unreferenced (widget);
  begin
    return Guiyom.Coord(value);
  end physical;

  function physical_extent
    (widget : Guiyom.Widget.Widget_Access;
     value  : Guiyom.Extent)
  return Guiyom.Extent
  is
    pragma unreferenced (widget);
  begin
    return value;
  end physical_extent;

  function saturating_add
    (left  : Guiyom.Extent;
     right : Guiyom.Extent) return Guiyom.Extent is
  begin
    if right > Guiyom.Extent'last - left then
      return Guiyom.Extent'last;
    end if;

    return left + right;
  end saturating_add;

  function saturating_double (value : Guiyom.Extent) return Guiyom.Extent is
  begin
    return saturating_add (value, value);
  end saturating_double;

  function command_coord (value : Guiyom.Extent) return Guiyom.Coord is
  begin
    return Guiyom.Coord(value);
  end command_coord;

  procedure clear_pending (window : in out Guiyom.Widget.Window.Handle) is
  begin
    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (window);
  end clear_pending;

  procedure test_button_metrics_and_invalidation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    button  : Guiyom.Widget.Button.Button_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    theme   : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    changed : Guiyom.Theme.Definition;
    palette : Guiyom.Theme.Definition;
    first_size  : Guiyom.Size;
    second_size : Guiyom.Size;
    palette_size : Guiyom.Size;
    batch : Guiyom.Render_Commands.Batch;
    base_command : Guiyom.Render_Commands.Command;
    focus_ring : Guiyom.Render_Commands.Command;
    focus_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    padding_delta_x : Guiyom.Extent;
    padding_delta_y : Guiyom.Extent;
  begin
    initialize (fixture);
    button := Guiyom.Widget.Button.create ("Metrics");
    widget := Guiyom.Widget.Widget_Access(button);
    fixture.first_window.add_child (widget);

    theme.metrics.control_padding_horizontal := 3;
    theme.metrics.control_padding_vertical   := 2;
    theme.metrics.control_border_width       := 2;
    theme.metrics.control_corner_radius      := 5;
    theme.metrics.focus_ring_width           := 4;
    theme.metrics.focus_ring_offset          := 3;

    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (theme);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window) and then
       Guiyom.Widget.Window.Tester.is_paint_pending
         (fixture.first_window),
       "A Metrics change must schedule layout and paint work.");

    measure_and_arrange (widget);
    first_size := widget.all.get_measure_result.preferred;
    button.all.on_focus_in (focus_event'access);
    Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
    widget.all.draw (batch);
    focus_ring  := nth_round_rect_corners (batch, 1);
    base_command := nth_round_rect (batch, 1);

    declare
      body_width : constant Guiyom.Extent :=
        Guiyom.Extent(widget.all.get_width);
      body_height : constant Guiyom.Extent :=
        Guiyom.Extent(widget.all.get_height);
      body_radius : constant Guiyom.Extent := physical_extent
        (widget, theme.metrics.control_corner_radius);
      body_border : constant Guiyom.Extent := physical_extent
        (widget, theme.metrics.control_border_width);
      ring_offset : constant Guiyom.Extent := physical_extent
        (widget, theme.metrics.focus_ring_offset);
      relief : constant Guiyom.Extent := Guiyom.Extent'min
        (theme.metrics.control_relief_extent, body_height / 2);
      ring_outset : constant Guiyom.Extent := relief + ring_offset;
      ring_expansion : constant Guiyom.Extent :=
        saturating_double (ring_outset);
      ring_width : constant Guiyom.Extent :=
        saturating_add (body_width, ring_expansion);
      ring_height : constant Guiyom.Extent :=
        saturating_add (body_height - relief, ring_expansion);
      ring_radius : constant Guiyom.Extent :=
        saturating_add (body_radius, ring_outset);
      ring_stroke : constant Guiyom.Extent := physical_extent
        (widget, theme.metrics.focus_ring_width);
      bounded_ring_radius : constant Guiyom.Extent := Guiyom.Extent'min
        (ring_radius, Guiyom.Extent'min (ring_width, ring_height) / 2);
      bounded_ring_stroke : constant Guiyom.Extent := Guiyom.Extent'min
        (ring_stroke, Guiyom.Extent'min (ring_width, ring_height) / 2);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         base_command.rr_radius = command_coord (body_radius) and then
         base_command.rr_border_width = command_coord (body_border),
         "Button border and corner metrics must reach the render batch.");
      Clair.Test.Assertions.assert_true
        (reporter,
         focus_ring.rrcx = -command_coord (ring_outset) and then
         focus_ring.rrcy = -command_coord (ring_outset) and then
         focus_ring.rrcw = command_coord (ring_width) and then
         focus_ring.rrch = command_coord (ring_height) and then
         focus_ring.rrc_radii.top_left = Float(bounded_ring_radius) and then
         focus_ring.rrc_fill_color = Guiyom.COLOR_TRANSPARENT and then
         focus_ring.rrc_border_color = theme.palette.focus_ring and then
         focus_ring.rrc_border_width = command_coord (bounded_ring_stroke),
         "Button focus metrics must define one bounded solid ring outside " &
         "the control footprint.");
    end;
    Guiyom.Render_Commands.clear (batch);

    changed                                    := theme;
    changed.metrics.control_padding_horizontal := 7;
    changed.metrics.control_padding_vertical   := 5;
    padding_delta_x                            := saturating_double
      (physical_extent
         (widget, changed.metrics.control_padding_horizontal) -
       physical_extent
         (widget, theme.metrics.control_padding_horizontal));
    padding_delta_y := saturating_double
      (physical_extent
         (widget, changed.metrics.control_padding_vertical) -
       physical_extent
         (widget, theme.metrics.control_padding_vertical));

    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (changed);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window),
       "Changed Button padding must invalidate layout.");
    measure_and_arrange (widget);
    second_size := widget.all.get_measure_result.preferred;

    Clair.Test.Assertions.assert_true
      (reporter,
       second_size.width = saturating_add
         (first_size.width, padding_delta_x) and then
       second_size.height = saturating_add
         (first_size.height, padding_delta_y),
       "Button measurement must use both sides of Theme padding.");

    palette                                         := changed;
    palette.palette.control_bg(Guiyom.Theme.Normal) := Guiyom.COLOR_BLACK;
    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (palette);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window) and then
       Guiyom.Widget.Window.Tester.is_paint_pending
         (fixture.first_window),
       "A Palette-only change must schedule paint without layout.");
    widget.all.measure (unbounded_constraints);
    palette_size := widget.all.get_measure_result.preferred;
    Clair.Test.Assertions.assert_true
      (reporter,
       palette_size = second_size,
       "A Palette-only change must preserve intrinsic measurement.");

    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (palette);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window) and then
       not Guiyom.Widget.Window.Tester.is_paint_pending
         (fixture.first_window),
       "Setting an equal Theme must schedule no additional work.");

    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      raise;
  end test_button_metrics_and_invalidation;

  procedure test_button_render_geometry_hardening
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    button : Guiyom.Widget.Button.Button_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    zero_offset_theme : Guiyom.Theme.Definition;
    batch : Guiyom.Render_Commands.Batch;
    body_command : Guiyom.Render_Commands.Command;
    focus_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);

    type Allocation_Array is array (Positive range <>) of Guiyom.Size;
    allocations : constant Allocation_Array :=
      [(width => 0, height => 0),
       (width => 1, height => 1),
       (width => 1, height => 37),
       (width => 37, height => 1)];

    procedure assert_valid_geometry
      (allocation    : Guiyom.Size;
       relief_extent : Guiyom.Extent;
       commands      : Guiyom.Render_Commands.Batch)
    is
      visual_height : constant Guiyom.Extent :=
        allocation.height - relief_extent;
      body_half_minor : constant Guiyom.Extent :=
        Guiyom.Extent'min (allocation.width, visual_height) / 2;
      round_rect_count : constant Natural :=
        count_action (commands, Guiyom.Render_Commands.Round_Rect);
    begin
      if allocation.width = 0 or else allocation.height = 0 then
        Clair.Test.Assertions.assert_true
          (reporter,
           round_rect_count = 0,
           "Zero Button allocation must emit no degenerate Round_Rect geometry.");
        return;
      end if;

      Clair.Test.Assertions.assert_true
        (reporter,
         round_rect_count > 0,
         "Positive Button allocation must retain nondegenerate body geometry.");
      if round_rect_count = 0 then
        return;
      end if;

      body_command := nth_round_rect (commands, round_rect_count);
      Clair.Test.Assertions.assert_true
        (reporter,
         body_command.rrw = command_coord (allocation.width) and then
         body_command.rrh = command_coord (visual_height) and then
         body_command.rrw > 0 and then body_command.rrh > 0 and then
         body_command.rr_radius = command_coord (body_half_minor) and then
         body_command.rr_border_width = command_coord (body_half_minor),
         "Tiny Button body geometry must remain positive and clamped.");

      for ordinal in 1 .. round_rect_count loop
        declare
          command : constant Guiyom.Render_Commands.Command :=
            nth_round_rect (commands, ordinal);
          half_minor : constant Guiyom.Coord :=
            Guiyom.Coord'min (command.rrw, command.rrh) / 2;
        begin
          Clair.Test.Assertions.assert_true
            (reporter,
             command.rrw > 0 and then command.rrh > 0 and then
             command.rr_radius >= 0 and then
             command.rr_radius <= half_minor and then
             command.rr_border_width >= 0 and then
             command.rr_border_width <= half_minor,
             "Tiny Button rendering must omit degenerate Round_Rect commands " &
             "and clamp every emitted radius and stroke.");
        end;
      end loop;
    end assert_valid_geometry;
  begin
    initialize (fixture);
    button := Guiyom.Widget.Button.create ("Geometry");
    widget := Guiyom.Widget.Widget_Access(button);
    fixture.first_window.add_child (widget);
    widget.all.measure (unbounded_constraints);
    button.all.on_focus_in (focus_event'access);
    Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);

    theme.metrics.control_corner_radius := Guiyom.Extent'last / 2;
    theme.metrics.control_border_width  := Guiyom.Extent'last / 2;
    theme.metrics.focus_ring_width      := Guiyom.Extent'last / 2;
    theme.metrics.focus_ring_offset     := Guiyom.Extent'last / 2;
    fixture.first_window.set_theme (theme);

    for allocation of allocations loop
      declare
        relief_extent : constant Guiyom.Extent := Guiyom.Extent'min
          (physical_extent (widget, theme.metrics.control_relief_extent),
           allocation.height / 2);
      begin
        widget.all.arrange
          ((x      => 0,
            y      => 0,
            width  => allocation.width,
            height => allocation.height));
        declare
          rejected : Boolean := False;
        begin
          begin
            widget.all.draw (batch);
          exception
            when Constraint_Error => rejected := True;
          end;
          Clair.Test.Assertions.assert_true
            (reporter,
             (if allocation.width = 0 or else allocation.height = 0 or else
                 (allocation.width = 1 and then allocation.height = 1)
              then not rejected
              else rejected and then batch.commands.Is_Empty),
             "Unrepresentable symmetric focus geometry fails before chrome publication; empty controls remain empty.");
          if allocation.width = 1 and then allocation.height = 1 then
            declare
              ring : constant Guiyom.Render_Commands.Command :=
                nth_round_rect_corners (batch, 1);
            begin
              Clair.Test.Assertions.assert_true (reporter,
                ring.rrcw = Guiyom.Coord'last and then
                ring.rrch = Guiyom.Coord'last and then
                ring.rrcx = -(Guiyom.Coord'last / 2) and then
                ring.rrcy = ring.rrcx and then
                ring.rrc_radii.top_left >= 0.0 and then
                ring.rrc_radii.top_left <= Float(ring.rrcw) / 2.0,
                "Exactly representable maximum ring dimensions preserve both axes and the half-unit center.");
            end;
          end if;
          Guiyom.Render_Commands.clear (batch);
          Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, False);
          widget.all.draw (batch);
          assert_valid_geometry (allocation, relief_extent, batch);
          Guiyom.Render_Commands.clear (batch);
          Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
        end;
      end;
    end loop;

    zero_offset_theme                           := theme;
    zero_offset_theme.metrics.focus_ring_offset := 0;
    fixture.first_window.set_theme (zero_offset_theme);
    widget.all.arrange ((x => 0, y => 0, width => 0, height => 0));
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       count_action (batch, Guiyom.Render_Commands.Round_Rect) = 0,
       "Zero Button extents must suppress focus and body Round_Rect geometry " &
       "instead of emitting degenerate render commands.");
    Guiyom.Render_Commands.clear (batch);

    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      raise;
  end test_button_render_geometry_hardening;

  procedure test_toggle_indicator_metrics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    check_box : Guiyom.Widget.Check_Box.Check_Box_Access := null;
    radio : Guiyom.Widget.Radio_Button.Radio_Button_Access := null;
    switch : Guiyom.Widget.Switch.Switch_Access := null;
    check_widget : Guiyom.Widget.Widget_Access := null;
    radio_widget : Guiyom.Widget.Widget_Access := null;
    switch_widget : Guiyom.Widget.Widget_Access := null;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    changed : Guiyom.Theme.Definition;
    check_before : Guiyom.Size;
    radio_before : Guiyom.Size;
    switch_before : Guiyom.Size;
    check_after : Guiyom.Size;
    radio_after : Guiyom.Size;
    switch_after : Guiyom.Size;
    check_batch : Guiyom.Render_Commands.Batch;
    radio_batch : Guiyom.Render_Commands.Batch;
    switch_batch : Guiyom.Render_Commands.Batch;
    check_command : Guiyom.Render_Commands.Command;
    radio_command : Guiyom.Render_Commands.Command;
    switch_command : Guiyom.Render_Commands.Command;
    indicator_before : Guiyom.Coord;
    indicator_after  : Guiyom.Coord;
    switch_width_before : Guiyom.Coord;
    switch_width_after  : Guiyom.Coord;
  begin
    initialize (fixture);
    theme.metrics.indicator_extent           := 11;
    theme.metrics.control_spacing            := 3;
    theme.metrics.control_padding_horizontal := 2;
    theme.metrics.control_padding_vertical   := 1;
    theme.metrics.control_border_width       := 2;
    fixture.first_window.set_theme (theme);

    check_box     := Guiyom.Widget.Check_Box.create ("");
    radio         := Guiyom.Widget.Radio_Button.create ("");
    switch        := Guiyom.Widget.Switch.create ("");
    check_widget  := Guiyom.Widget.Widget_Access(check_box);
    radio_widget  := Guiyom.Widget.Widget_Access(radio);
    switch_widget := Guiyom.Widget.Widget_Access(switch);
    fixture.first_window.add_child (check_widget);
    fixture.first_window.add_child (radio_widget);
    fixture.first_window.add_child (switch_widget);

    measure_and_arrange (check_widget);
    measure_and_arrange (radio_widget);
    measure_and_arrange (switch_widget);
    check_before  := check_widget.all.get_measure_result.preferred;
    radio_before  := radio_widget.all.get_measure_result.preferred;
    switch_before := switch_widget.all.get_measure_result.preferred;
    check_widget.all.draw (check_batch);
    radio_widget.all.draw (radio_batch);
    switch_widget.all.draw (switch_batch);
    check_command       := nth_round_rect (check_batch, 1);
    radio_command       := nth_round_rect (radio_batch, 1);
    switch_command      := nth_round_rect (switch_batch, 1);
    indicator_before    :=
      physical (check_widget, theme.metrics.indicator_extent);
    switch_width_before := physical
      (switch_widget, 2 * theme.metrics.indicator_extent);

    Clair.Test.Assertions.assert_true
      (reporter,
       check_command.rrw = indicator_before and then
       check_command.rrh = indicator_before and then
       check_command.rr_radius = Guiyom.Coord'min
         (physical (check_widget, theme.metrics.control_corner_radius),
          indicator_before / 4) and then
       radio_command.rrw = indicator_before and then
       radio_command.rrh = indicator_before,
       "Check Box must retain a rounded-square indicator while Radio Button " &
       "uses the Theme indicator extent.");
    Clair.Test.Assertions.assert_true
      (reporter,
       switch_command.rrh = indicator_before and then
       switch_command.rrw = switch_width_before,
       "Switch track geometry must derive from Theme indicator_extent.");

    Guiyom.Render_Commands.clear (check_batch);
    Guiyom.Render_Commands.clear (radio_batch);
    Guiyom.Render_Commands.clear (switch_batch);

    changed                          := theme;
    changed.metrics.indicator_extent := 16;
    fixture.first_window.set_theme (changed);
    measure_and_arrange (check_widget);
    measure_and_arrange (radio_widget);
    measure_and_arrange (switch_widget);
    check_after     := check_widget.all.get_measure_result.preferred;
    radio_after     := radio_widget.all.get_measure_result.preferred;
    switch_after    := switch_widget.all.get_measure_result.preferred;
    indicator_after := physical
      (check_widget, changed.metrics.indicator_extent);
    switch_width_after := physical
      (switch_widget, 2 * changed.metrics.indicator_extent);

    Clair.Test.Assertions.assert_true
      (reporter,
       check_after.width - check_before.width =
         indicator_after - indicator_before and then
       radio_after.width - radio_before.width =
         indicator_after - indicator_before and then
       switch_after.width - switch_before.width =
         switch_width_after - switch_width_before,
       "Indicator metric changes must affect measure and draw consistently.");

    check_widget.all.draw (check_batch);
    radio_widget.all.draw (radio_batch);
    switch_widget.all.draw (switch_batch);
    check_command  := nth_round_rect (check_batch, 1);
    radio_command  := nth_round_rect (radio_batch, 1);
    switch_command := nth_round_rect (switch_batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       check_command.rrw = indicator_after and then
       radio_command.rrw = indicator_after and then
       switch_command.rrh = indicator_after and then
       switch_command.rrw = switch_width_after,
       "Each Toggle draw must observe the latest Theme Metrics snapshot.");

    Guiyom.Render_Commands.clear (check_batch);
    Guiyom.Render_Commands.clear (radio_batch);
    Guiyom.Render_Commands.clear (switch_batch);
    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (check_batch);
      Guiyom.Render_Commands.clear (radio_batch);
      Guiyom.Render_Commands.clear (switch_batch);
      finalize (fixture);
      raise;
  end test_toggle_indicator_metrics;

  procedure test_switch_palette_roles
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    switch : Guiyom.Widget.Switch.Switch_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    batch : Guiyom.Render_Commands.Batch;
    track_command : Guiyom.Render_Commands.Command;
    thumb_command : Guiyom.Render_Commands.Command;

    procedure assert_definition
      (value : Guiyom.Theme.Definition;
       name  : String)
    is
      definition : Guiyom.Theme.Definition       := value;
      palette    : constant Guiyom.Theme.Palette := value.palette;
    begin
      definition.palette := palette;
      fixture.first_window.set_theme (definition);

      switch.all.set_checked (False);
      widget.all.draw (batch);
      track_command := nth_round_rect (batch, 1);
      thumb_command := nth_round_rect (batch, 2);
      Clair.Test.Assertions.assert_true
        (reporter,
         track_command.rr_fill_color =
           (palette.control_bg(Guiyom.Theme.Normal)) and then
         thumb_command.rr_fill_color =
           (palette.control_fg(Guiyom.Theme.Normal)),
         name & " unchecked Switch must pair Control background and " &
           "foreground roles.");
      Guiyom.Render_Commands.clear (batch);

      switch.all.set_checked (True);
      widget.all.draw (batch);
      track_command := nth_round_rect (batch, 1);
      thumb_command := nth_round_rect (batch, 2);
      Clair.Test.Assertions.assert_true
        (reporter,
         track_command.rr_fill_color =
           (palette.primary_bg(Guiyom.Theme.Normal)) and then
         thumb_command.rr_fill_color =
           (palette.primary_fg(Guiyom.Theme.Normal)),
         name & " checked Switch must pair Primary background and " &
           "foreground roles.");
      Guiyom.Render_Commands.clear (batch);
    end assert_definition;
  begin
    initialize (fixture);
    switch := Guiyom.Widget.Switch.create ("");
    widget := Guiyom.Widget.Widget_Access(switch);
    fixture.first_window.add_child (widget);
    measure_and_arrange (widget);

    assert_definition (Guiyom.Theme.Guiyom.light, "Light Theme");
    assert_definition (Guiyom.Theme.Guiyom.dark,  "Dark Theme");

    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      raise;
  end test_switch_palette_roles;

  procedure test_distinct_window_metrics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    first_check : Guiyom.Widget.Check_Box.Check_Box_Access := null;
    second_check : Guiyom.Widget.Check_Box.Check_Box_Access := null;
    first_widget : Guiyom.Widget.Widget_Access := null;
    second_widget : Guiyom.Widget.Widget_Access := null;
    first_theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    second_theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    first_batch : Guiyom.Render_Commands.Batch;
    second_batch : Guiyom.Render_Commands.Batch;
    first_command : Guiyom.Render_Commands.Command;
    second_command : Guiyom.Render_Commands.Command;
  begin
    initialize (fixture, second_window => True);
    first_theme.metrics.indicator_extent  := 8;
    second_theme.metrics.indicator_extent := 20;
    fixture.first_window.set_theme (first_theme);
    fixture.second_window.set_theme (second_theme);

    first_check   := Guiyom.Widget.Check_Box.create ("");
    second_check  := Guiyom.Widget.Check_Box.create ("");
    first_widget  := Guiyom.Widget.Widget_Access(first_check);
    second_widget := Guiyom.Widget.Widget_Access(second_check);
    fixture.first_window.add_child (first_widget);
    fixture.second_window.add_child (second_widget);
    measure_and_arrange (first_widget);
    measure_and_arrange (second_widget);
    first_widget.all.draw (first_batch);
    second_widget.all.draw (second_batch);
    first_command  := nth_round_rect (first_batch, 1);
    second_command := nth_round_rect (second_batch, 1);

    Clair.Test.Assertions.assert_true
      (reporter,
       first_command.rrw = physical
         (first_widget, first_theme.metrics.indicator_extent) and then
       second_command.rrw = physical
         (second_widget, second_theme.metrics.indicator_extent) and then
       first_command.rrw /= second_command.rrw,
       "Controls in distinct Windows must observe independent Metrics.");

    Guiyom.Render_Commands.clear (first_batch);
    Guiyom.Render_Commands.clear (second_batch);
    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (first_batch);
      Guiyom.Render_Commands.clear (second_batch);
      finalize (fixture);
      raise;
  end test_distinct_window_metrics;

  procedure test_unattached_and_large_metrics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    detached : Guiyom.Widget.Check_Box.Check_Box_Access := null;
    detached_widget : Guiyom.Widget.Widget_Access := null;
    button : Guiyom.Widget.Button.Button_Access := null;
    button_widget : Guiyom.Widget.Widget_Access := null;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    batch : Guiyom.Render_Commands.Batch;
    command : Guiyom.Render_Commands.Command;
    result : Guiyom.Measure_Result;
  begin
    detached        := Guiyom.Widget.Check_Box.create ("");
    detached_widget := Guiyom.Widget.Widget_Access(detached);
    measure_and_arrange (detached_widget);
    detached_widget.all.draw (batch);
    command := nth_round_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       command.rrw = physical
         (detached_widget,
          Guiyom.Theme.default_definition.metrics.indicator_extent),
       "An unattached control must use canonical default Theme Metrics.");
    Guiyom.Render_Commands.clear (batch);
    Guiyom.Widget.destroy (detached_widget);

    initialize (fixture);
    theme.metrics.control_padding_horizontal := Guiyom.Extent'last / 2;
    theme.metrics.control_padding_vertical   := Guiyom.Extent'last / 2;
    fixture.first_window.set_theme (theme);
    button        := Guiyom.Widget.Button.create ("Large");
    button_widget := Guiyom.Widget.Widget_Access(button);
    fixture.first_window.add_child (button_widget);
    button_widget.all.measure (unbounded_constraints);
    result := button_widget.all.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       result.minimum.width = Guiyom.Extent'last and then
       result.preferred.width = Guiyom.Extent'last and then
       result.minimum.height = Guiyom.Extent'last and then
       result.preferred.height = Guiyom.Extent'last,
       "Large conversion-safe Metrics must saturate layout without wrapping.");

    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      if detached_widget /= null then
        Guiyom.Widget.destroy (detached_widget);
      end if;
      finalize (fixture);
      raise;
  end test_unattached_and_large_metrics;

  procedure test_scroll_bar_metrics_and_invalidation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    vertical_context : Guiyom.Widget.Scroll.Context_Access :=
      new Guiyom.Widget.Scroll.Context;
    horizontal_context : Guiyom.Widget.Scroll.Context_Access :=
      new Guiyom.Widget.Scroll.Context;
    second_context : Guiyom.Widget.Scroll.Context_Access :=
      new Guiyom.Widget.Scroll.Context;
    detached_context : Guiyom.Widget.Scroll.Context_Access :=
      new Guiyom.Widget.Scroll.Context;
    vertical : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    horizontal : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    second_vertical : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    detached : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    vertical_widget : Guiyom.Widget.Widget_Access := null;
    horizontal_widget : Guiyom.Widget.Widget_Access := null;
    second_widget : Guiyom.Widget.Widget_Access := null;
    detached_widget : Guiyom.Widget.Widget_Access := null;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    changed : Guiyom.Theme.Definition;
    palette : Guiyom.Theme.Definition;
    second_theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    vertical_size : Guiyom.Size;
    horizontal_size : Guiyom.Size;
    changed_vertical_size : Guiyom.Size;
    palette_vertical_size : Guiyom.Size;

    scroll_cleanup_started : Boolean := False;
    scroll_cleanup_finished : Boolean := False;
    procedure cleanup is
    begin
      if scroll_cleanup_finished then
        return;
      elsif scroll_cleanup_started then
        raise Program_Error with "Scroll fixture cleanup already failed";
      end if;
      scroll_cleanup_started := True;
      if detached_widget /= null then
        Guiyom.Widget.destroy (detached_widget);
      end if;
      detached := null;
      finalize (fixture);
      free_scroll_context (detached_context);
      free_scroll_context (second_context);
      free_scroll_context (horizontal_context);
      free_scroll_context (vertical_context);
      scroll_cleanup_finished := True;
    end cleanup;
  begin
    initialize (fixture, second_window => True);

    theme.metrics.scroll_bar_extent               := 7;
    theme.metrics.scroll_bar_minimum_thumb_extent := 9;
    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (theme);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window) and then
       Guiyom.Widget.Window.Tester.is_paint_pending
         (fixture.first_window),
       "Scroll Bar Metrics changes must schedule layout and paint work.");

    vertical := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical,
       vertical_context);
    horizontal := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Horizontal,
       horizontal_context);
    vertical_widget   := Guiyom.Widget.Widget_Access(vertical);
    horizontal_widget := Guiyom.Widget.Widget_Access(horizontal);
    fixture.first_window.add_child (vertical_widget);
    fixture.first_window.add_child (horizontal_widget);

    vertical_widget.all.measure (unbounded_constraints);
    horizontal_widget.all.measure (unbounded_constraints);
    vertical_size   := vertical_widget.all.get_measure_result.preferred;
    horizontal_size := horizontal_widget.all.get_measure_result.preferred;

    Clair.Test.Assertions.assert_true
      (reporter,
       vertical_size.width = Guiyom.Extent
         (physical (vertical_widget, theme.metrics.scroll_bar_extent)) and then
       vertical_size.height = 23 and then
       horizontal_size.width = 23 and then
       horizontal_size.height = Guiyom.Extent
         (physical (horizontal_widget, theme.metrics.scroll_bar_extent)),
       "Scroll Bar measurement must use scroll_bar_extent as W and reserve " &
       "two square endpoint regions plus the minimum thumb.");

    changed                           := theme;
    changed.metrics.scroll_bar_extent := 11;
    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (changed);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window) and then
       Guiyom.Widget.Window.Tester.is_paint_pending
         (fixture.first_window),
       "Changed Scroll Bar Metrics must invalidate layout and paint.");

    vertical_widget.all.measure (unbounded_constraints);
    changed_vertical_size := vertical_widget.all.get_measure_result.preferred;
    Clair.Test.Assertions.assert_true
      (reporter,
       changed_vertical_size.width = Guiyom.Extent
         (physical
            (vertical_widget, changed.metrics.scroll_bar_extent)) and then
       changed_vertical_size.height = 31 and then
       changed_vertical_size.width /= vertical_size.width,
       "Updated scroll_bar_extent must change both thickness and the " &
       "derived endpoint-button major extent.");

    palette := changed;
    palette.palette.scroll_bar_track(Guiyom.Theme.Normal) := Guiyom.COLOR_BLACK;
    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (palette);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window) and then
       Guiyom.Widget.Window.Tester.is_paint_pending
         (fixture.first_window),
       "A Palette-only Scroll Bar track Theme change must not " &
       "invalidate layout.");

    vertical_widget.all.measure (unbounded_constraints);
    palette_vertical_size := vertical_widget.all.get_measure_result.preferred;
    Clair.Test.Assertions.assert_true
      (reporter,
       palette_vertical_size = changed_vertical_size,
       "A Palette-only change must preserve Scroll Bar measurement.");

    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (palette);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window) and then
       not Guiyom.Widget.Window.Tester.is_paint_pending
         (fixture.first_window),
       "Resetting an equal Scroll Bar Theme must schedule no work.");

    second_theme.metrics.scroll_bar_extent := 4;
    fixture.second_window.set_theme (second_theme);
    second_vertical := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical,
       second_context);
    second_widget := Guiyom.Widget.Widget_Access(second_vertical);
    fixture.second_window.add_child (second_widget);
    second_widget.all.measure (unbounded_constraints);
    Clair.Test.Assertions.assert_true
      (reporter,
       second_widget.all.get_measure_result.preferred.width = Guiyom.Extent
         (physical
            (second_widget, second_theme.metrics.scroll_bar_extent)) and then
       second_widget.all.get_measure_result.preferred.width /=
         changed_vertical_size.width,
       "Scroll Bars in distinct Windows must observe independent Metrics.");

    detached := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical,
       detached_context);
    detached_widget := Guiyom.Widget.Widget_Access(detached);
    detached_widget.all.measure (unbounded_constraints);
    Clair.Test.Assertions.assert_true
      (reporter,
       detached_widget.all.get_measure_result.preferred.width = Guiyom.Extent
         (physical
            (detached_widget,
             Guiyom.Theme.default_definition.metrics.scroll_bar_extent)),
       "An unattached Scroll Bar must use default Theme Metrics.");

    cleanup;
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          cleanup;
        exception
          when secondary : others => stop_failed_fixture(primary, secondary);
        end;
        begin
          declare
            use type Guiyom.Widget.Scroll.Close_Result;
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            if vertical_context /= null then
              vertical_context.close_observers (closed);
            end if;
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            use type Guiyom.Widget.Scroll.Close_Result;
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            if horizontal_context /= null then
              horizontal_context.close_observers (closed);
            end if;
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            use type Guiyom.Widget.Scroll.Close_Result;
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            if second_context /= null then
              second_context.close_observers (closed);
            end if;
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            use type Guiyom.Widget.Scroll.Close_Result;
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            if detached_context /= null then
              detached_context.close_observers (closed);
            end if;
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_scroll_bar_metrics_and_invalidation;

  procedure test_scroll_bar_thumb_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    context : Guiyom.Widget.Scroll.Context_Access :=
      new Guiyom.Widget.Scroll.Context;
    scroll_bar : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    clamped_theme : Guiyom.Theme.Definition;
    batch : Guiyom.Render_Commands.Batch;
    command : Guiyom.Render_Commands.Command;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 0, y => 10, which => Guiyom.Events.Left, others => <>),
       others => <>);
    motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       motion => (x => 0, y => 40),
       others => <>);
    track_extent : constant Guiyom.Coord := 100;
    viewport_extent    : constant Guiyom.Coord := 10;
    content_extent : constant Guiyom.Coord := 100;
    button_major_extent : Guiyom.Coord;
    inner_track_extent : Guiyom.Coord;
    expected_thumb : Guiyom.Coord;
    expected_travel : Guiyom.Coord;
    expected_value : Guiyom.Coord;
    expected_position : Guiyom.Coord;
    major_inset : Float;

    scroll_cleanup_started : Boolean := False;
    scroll_cleanup_finished : Boolean := False;
    procedure cleanup is
    begin
      if scroll_cleanup_finished then
        return;
      elsif scroll_cleanup_started then
        raise Program_Error with "Scroll fixture cleanup already failed";
      end if;
      scroll_cleanup_started := True;
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      free_scroll_context (context);
      scroll_cleanup_finished := True;
    end cleanup;
  begin
    initialize (fixture);
    theme.metrics.scroll_bar_extent               := 17;
    theme.metrics.scroll_bar_minimum_thumb_extent := 20;
    theme.metrics.control_corner_radius           := 100;
    fixture.first_window.set_theme (theme);

    context.all.set_geometry
      (viewport_extent => viewport_extent, content_extent => content_extent);
    scroll_bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical, context);
    widget := Guiyom.Widget.Widget_Access(scroll_bar);
    fixture.first_window.add_child (widget);
    widget.all.measure (unbounded_constraints);
    widget.all.arrange
      ((x      => 0,
        y      => 0,
        width  => widget.all.get_measure_result.preferred.width,
        height => track_extent));

    button_major_extent := physical (widget, theme.metrics.scroll_bar_extent);
    inner_track_extent := track_extent - 2 * button_major_extent;
    expected_thumb := Guiyom.Coord'min
      (inner_track_extent,
       Guiyom.Coord'max
         ((viewport_extent * inner_track_extent) / content_extent,
          physical
            (widget, theme.metrics.scroll_bar_minimum_thumb_extent)));
    expected_travel := inner_track_extent - expected_thumb;
    major_inset := 0.0; -- The separators are wholly inside the end buttons.

    widget.all.draw (batch);
    declare
      leading_button : constant Guiyom.Render_Commands.Command :=
        nth_round_rect_corners (batch, 1);
      logical_width : constant Guiyom.Coord :=
        physical (widget, theme.metrics.scroll_bar_extent);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         leading_button.rrcw = logical_width and then
         nth_round_rect (batch, 1).rrw = logical_width and then
         nth_rect_as_float (batch, 1).rw_f = Float(logical_width - 2) and then
         leading_button.rrc_radii.top_left =
           Float(logical_width) / 2.0 and then
         Float(leading_button.rrch) -
           leading_button.rrc_radii.top_left > 0.0 and then
         leading_button.rrc_radii.bottom_left = 0.0 and then
         leading_button.rrc_radii.bottom_right = 0.0,
         "Themed widths must resize buttons, track, and inset thumb together " &
         "while preserving the odd-width cap and square extension corners.");
    end;
    command := nth_rect_as_float (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       command.ry_f = Float(button_major_extent) + major_inset and then
       command.rh_f = Float(expected_thumb) - 2.0 * major_inset,
       "Scroll Bar draw geometry must place the Theme minimum thumb inside the arrow-bounded inner track.");
    Clair.Test.Assertions.assert_true
      (reporter,
       command.action = Guiyom.Render_Commands.Rect_As_Float,
       "Scroll Bar thumb must remain rectangular regardless of the Theme control corner radius.");
    Guiyom.Render_Commands.clear (batch);

    press.button.y := button_major_extent + expected_thumb / 2;
    motion.motion.y := press.button.y + 30;
    scroll_bar.all.on_button_press (press'access);
    scroll_bar.all.on_mouse_motion (motion'access);
    expected_value :=
      ((motion.motion.y - press.button.y) *
       (content_extent - viewport_extent)) / expected_travel;
    Clair.Test.Assertions.assert_true
      (reporter,
       context.all.get_offset = expected_value,
       "Scroll Bar drag mapping must use the same effective thumb travel.");

    expected_position := button_major_extent +
      (expected_value * expected_travel) / (content_extent - viewport_extent);
    widget.all.draw (batch);
    command := nth_rect_as_float (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       command.ry_f = Float(expected_position) + major_inset,
       "Draw and drag mapping must agree on thumb position and travel.");
    Guiyom.Render_Commands.clear (batch);

    clamped_theme                                         := theme;
    clamped_theme.metrics.scroll_bar_minimum_thumb_extent := 100;
    fixture.first_window.set_theme (clamped_theme);
    context.all.set_geometry (viewport_extent => 1, content_extent => 100);
    context.all.set_offset (0);
    widget.all.arrange ((x => 0, y => 0, width => 3, height => 2));
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       count_action
         (batch, Guiyom.Render_Commands.Round_Rect_Corners) = 2 and then
       count_action (batch, Guiyom.Render_Commands.Round_Rect) = 0 and then
       count_action (batch, Guiyom.Render_Commands.Rect_As_Float) = 0 and then
       nth_round_rect_corners (batch, 1).rrcy = 0 and then
       nth_round_rect_corners (batch, 1).rrch = 1 and then
       nth_round_rect_corners (batch, 2).rrcy = 1 and then
       nth_round_rect_corners (batch, 2).rrch = 1,
       "When proportional buttons consume a tiny major axis, both buttons must remain bounded and no thumb may escape the zero residual track.");
    Clair.Test.Assertions.assert_true
      (reporter,
       nth_round_rect_corners (batch, 1).rrc_radii.top_left = 1.0 and then
       nth_round_rect_corners (batch, 1).rrc_radii.bottom_left = 0.0 and then
       nth_round_rect_corners (batch, 2).rrc_radii.top_left = 0.0 and then
       nth_round_rect_corners (batch, 2).rrc_radii.bottom_left = 1.0,
       "Tiny proportional arrow buttons must retain bounded outward " &
       "cap radii " &
       "without fabricating an inner-corner extension.");
    Guiyom.Render_Commands.clear (batch);

    press.button.y := 0;
    motion.motion.y := 9;
    scroll_bar.all.on_button_press (press'access);
    scroll_bar.all.on_mouse_motion (motion'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.all.get_offset = 0,
       "A zero residual inner track must not start a thumb drag.");

    widget.all.arrange ((x => 0, y => 0, width => 0, height => 0));
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       batch.commands.is_empty,
       "A zero Scroll_Bar allocation must emit no degenerate arrow or thumb geometry.");
    Guiyom.Render_Commands.clear (batch);

    cleanup;
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          cleanup;
        exception
          when secondary : others => stop_failed_fixture(primary, secondary);
        end;
        begin
          declare
            use type Guiyom.Widget.Scroll.Close_Result;
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            if context /= null then
              context.close_observers (closed);
            end if;
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_scroll_bar_thumb_geometry;

  procedure test_window_batch_captures_display_scale
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture        : Test_Fixture;
    window_widget  : Guiyom.Widget.Widget_Access := null;
    batch          : Guiyom.Render_Commands.Batch;
    scale_count    : Natural := 0;
    captured_scale : Guiyom.Rational_Scale := Guiyom.UNIT_SCALE;

    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);

      if window_widget /= null then
        Guiyom.Widget.release_live (window_widget);
        window_widget := null;
      end if;

      finalize (fixture);
    end cleanup;
  begin
    initialize (fixture);
    window_widget :=
      Guiyom.Widget.Window.Tester.retain_widget_for_test (fixture.first_window);
    window_widget.all.draw (batch);

    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Scale then
        scale_count    := scale_count + 1;
        captured_scale := command.scales.display_scale;
      end if;
    end loop;

    declare
      expected : constant Guiyom.Rational_Scale :=
        window_widget.all.get_scales.display_scale;
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         scale_count = 1 and then captured_scale = expected,
         "Window drawing must capture exactly one logical-to-physical scale.");
    end;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_window_batch_captures_display_scale;

  procedure test_invalid_metrics_validation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Raw_Metrics is record
      control_padding_horizontal      : Guiyom.Coord;
      control_padding_vertical        : Guiyom.Coord;
      check_radio_padding_vertical    : Guiyom.Coord;
      image_button_padding            : Guiyom.Coord;
      image_button_minimum_diameter   : Guiyom.Coord;
      expander_header_minimum_height   : Guiyom.Coord;
      expander_header_padding_vertical : Guiyom.Coord;
      control_spacing                 : Guiyom.Coord;
      control_border_width            : Guiyom.Coord;
      control_relief_extent           : Guiyom.Coord;
      control_corner_radius           : Guiyom.Coord;
      drag_surface_minimum_width : Guiyom.Coord;
      drag_surface_minimum_height : Guiyom.Coord;
      drag_surface_preferred_width : Guiyom.Coord;
      drag_surface_preferred_height : Guiyom.Coord;
      drag_surface_padding_horizontal : Guiyom.Coord;
      drag_surface_padding_vertical : Guiyom.Coord;
      drag_surface_corner_radius : Guiyom.Coord;
      drag_surface_border_width : Guiyom.Coord;
      drag_surface_drag_over_border_width : Guiyom.Coord;
      item_inset_horizontal           : Guiyom.Coord;
      item_inset_vertical             : Guiyom.Coord;
      list_row_padding_vertical       : Guiyom.Coord;
      focus_ring_width                : Guiyom.Coord;
      focus_ring_offset               : Guiyom.Coord;
      indicator_extent                : Guiyom.Coord;
      scroll_bar_extent               : Guiyom.Coord;
      scroll_bar_minimum_thumb_extent : Guiyom.Coord;
    end record;

    function to_metrics is new Ada.Unchecked_Conversion
      (Source => Raw_Metrics,
       Target => Guiyom.Theme.Metrics);

    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    raw : Raw_Metrics :=
      (control_padding_horizontal      => 12,
       control_padding_vertical        => 6,
       check_radio_padding_vertical    => 4,
       image_button_padding            => 8,
       image_button_minimum_diameter   => 32,
       expander_header_minimum_height   => 24,
       expander_header_padding_vertical => 2,
       control_spacing                 => 6,
       control_border_width            => 1,
       control_relief_extent           => 0,
       control_corner_radius           => 4,
       drag_surface_minimum_width => 80,
       drag_surface_minimum_height => 32,
       drag_surface_preferred_width => 160,
       drag_surface_preferred_height => 48,
       drag_surface_padding_horizontal => 12,
       drag_surface_padding_vertical => 8,
       drag_surface_corner_radius => 6,
       drag_surface_border_width => 1,
       drag_surface_drag_over_border_width => 3,
       focus_ring_width                => 3,
       focus_ring_offset               => 1,
       indicator_extent                => 16,
       scroll_bar_extent               => 12,
       scroll_bar_minimum_thumb_extent => 24,
       item_inset_horizontal => 4, item_inset_vertical => 2,
        list_row_padding_vertical => 2);
    rejected : Boolean := False;
  begin
    definition.metrics := to_metrics (raw);
    Guiyom.Theme.validate (definition);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Theme.is_valid (definition) and then
       definition.metrics.drag_surface_minimum_width = 80 and then
       definition.metrics.drag_surface_minimum_height = 32 and then
       definition.metrics.drag_surface_preferred_width = 160 and then
       definition.metrics.drag_surface_preferred_height = 48 and then
       definition.metrics.drag_surface_padding_horizontal = 12 and then
       definition.metrics.drag_surface_padding_vertical = 8 and then
       definition.metrics.drag_surface_corner_radius = 6 and then
       definition.metrics.drag_surface_border_width = 1 and then
       definition.metrics.drag_surface_drag_over_border_width = 3,
       "Coherent raw Metrics conversion preserves every Drag_Surface field.");
    for field in 1 .. 18 loop
      raw.control_padding_horizontal := (if field = 1 then -1 else 12);
      raw.image_button_padding := (if field = 2 then -1 else 8);
      raw.image_button_minimum_diameter := (if field = 3 then -1 else 32);
      raw.expander_header_minimum_height := (if field = 4 then -1 else 24);
      raw.expander_header_padding_vertical := (if field = 5 then -1 else 2);
      raw.check_radio_padding_vertical := (if field = 6 then -1 else 4);
      raw.item_inset_horizontal := (if field = 7 then -1 else 4);
      raw.item_inset_vertical := (if field = 8 then -1 else 2);
      raw.list_row_padding_vertical := (if field = 9 then -1 else 2);
      raw.drag_surface_minimum_width := (if field = 10 then -1 else 80);
      raw.drag_surface_minimum_height := (if field = 11 then -1 else 32);
      raw.drag_surface_preferred_width := (if field = 12 then -1 else 160);
      raw.drag_surface_preferred_height := (if field = 13 then -1 else 48);
      raw.drag_surface_padding_horizontal := (if field = 14 then -1 else 12);
      raw.drag_surface_padding_vertical := (if field = 15 then -1 else 8);
      raw.drag_surface_corner_radius := (if field = 16 then -1 else 6);
      raw.drag_surface_border_width := (if field = 17 then -1 else 1);
      raw.drag_surface_drag_over_border_width := (if field = 18 then -1 else 3);
      definition.metrics := to_metrics (raw);
      rejected := False;
      begin
        Guiyom.Theme.validate (definition);
      exception
        when Constraint_Error =>
          rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter,
         rejected and then not Guiyom.Theme.is_valid (definition),
         "Theme validation must reject each invalid Metrics representation.");
    end loop;
  end test_invalid_metrics_validation;

  procedure test_check_radio_density
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    observed : Guiyom.Theme.Definition;
    before_revision, after_revision : Guiyom.Theme.Revision;
    type Widget_Array is array (Positive range <>) of Guiyom.Widget.Widget_Access;
    widgets : Widget_Array (1 .. 9) := [others => null];
    model : Guiyom.Menus.Menu_Model_Access := null;
    type Size_Array is array (Positive range <>) of Guiyom.Size;
    baseline : Size_Array (widgets'range);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Theme.Guiyom.light.metrics.check_radio_padding_vertical = 4 and then
       Guiyom.Theme.Guiyom.dark.metrics.check_radio_padding_vertical = 4 and then
       theme.metrics.control_padding_vertical = 6 and then
       theme.metrics.expander_header_minimum_height = 24 and then
       theme.metrics.expander_header_padding_vertical = 2,
       "Canonical choice padding is 4; generic and Expander metrics stay unchanged.");
    initialize (fixture);
    model := Guiyom.Menus.create;
    Guiyom.Menus.append_item (model.all, "Density", null);
    widgets :=
      [Guiyom.Widget.Widget_Access(Guiyom.Widget.Check_Box.create ("Density")),
       Guiyom.Widget.Widget_Access(Guiyom.Widget.Radio_Button.create ("Density")),
       Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("Density")),
       Guiyom.Widget.Widget_Access(Guiyom.Widget.Switch.create ("Density")),
       Guiyom.Widget.Widget_Access(Guiyom.Widget.Text_Field.create ("Density")),
       Guiyom.Widget.Widget_Access(Guiyom.Widget.Combo_Box.create),
       Guiyom.Widget.Widget_Access(Guiyom.Widget.Tab_View.create),
       Guiyom.Widget.Widget_Access(Guiyom.Widget.Expander.create ("Density")),
       Guiyom.Widget.Widget_Access(Guiyom.Widget.Menu_Bar.create (model))];
    Guiyom.Widget.Combo_Box.Object(widgets(6).all).add_item ("Density");
    Guiyom.Widget.Tab_View.Object(widgets(7).all).add_page
      ("Density", Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create ("Page")));
    Guiyom.Widget.Expander.Object(widgets(8).all).set_content
      (Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create ("Body")));
    Guiyom.Widget.Expander.Object(widgets(8).all).set_expanded (True);
    Guiyom.Widget.Expander.Tester.set_animation_elapsed_for_test
      (Guiyom.Widget.Expander.Object(widgets(8).all), 1.0);
    for i in widgets'range loop
      fixture.first_window.add_child (widgets(i));
      measure_and_arrange (widgets(i));
      baseline(i) := widgets(i).get_measure_result.preferred;
    end loop;
    Guiyom.Widget.Window.Tester.capture_theme_for_test
      (fixture.first_window, observed, before_revision);
    theme.metrics.check_radio_padding_vertical := 1;
    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (theme);
    Guiyom.Widget.Window.Tester.capture_theme_for_test
      (fixture.first_window, observed, after_revision);
    Clair.Test.Assertions.assert_true
      (reporter, after_revision = before_revision + 1 and then
       observed.metrics.check_radio_padding_vertical = 1 and then
       Guiyom.Widget.Window.Tester.is_layout_pending (fixture.first_window) and then
       Guiyom.Widget.Window.Tester.is_paint_pending (fixture.first_window),
       "Choice padding publishes one Theme revision and schedules measurement/paint.");
    for i in widgets'range loop
      measure_and_arrange (widgets(i));
      Clair.Test.Assertions.assert_true
        (reporter,
         widgets(i).get_measure_result.preferred.width = baseline(i).width and then
         widgets(i).get_measure_result.preferred.height =
           baseline(i).height - (if i <= 2 then 6 else 0),
         "Choice padding changes only Check/Radio height, leaving other controls unchanged.");
    end loop;
    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (theme);
    Guiyom.Widget.Window.Tester.capture_theme_for_test
      (fixture.first_window, observed, before_revision);
    Clair.Test.Assertions.assert_true
      (reporter, before_revision = after_revision and then
       not Guiyom.Widget.Window.Tester.is_layout_pending (fixture.first_window) and then
       not Guiyom.Widget.Window.Tester.is_paint_pending (fixture.first_window),
       "Equal choice padding is a strict no-op.");
    theme.metrics.control_padding_vertical := 20;
    fixture.first_window.set_theme (theme);
    for i in 1 .. 2 loop
      measure_and_arrange (widgets(i));
      Clair.Test.Assertions.assert_true
        (reporter, widgets(i).get_measure_result.preferred.height = baseline(i).height - 6,
         "Generic control padding no longer changes Check/Radio measurement.");
    end loop;
    finalize (fixture);
    Guiyom.Menus.destroy (model);
  exception
    when others =>
      finalize (fixture);
      Guiyom.Menus.destroy (model);
      raise;
  end test_check_radio_density;

  procedure test_check_radio_density_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    root, window_widget, label_widget : Guiyom.Widget.Widget_Access := null;
    check_box : Guiyom.Widget.Check_Box.Check_Box_Access;
    radio : Guiyom.Widget.Radio_Button.Radio_Button_Access;
    type Widget_Array is array (Positive range <>) of Guiyom.Widget.Widget_Access;
    widgets : Widget_Array (1 .. 2);
    type Scale_Array is array (Positive range <>) of Guiyom.Rational_Scale;
    scales : constant Scale_Array := [(1, 1), (5, 4), (3, 2), (7, 4), (2, 1)];
    type Extent_Array is array (Positive range <>) of Guiyom.Extent;
    paddings : constant Extent_Array := [4, 2, 1, 0];
    fonts : constant Extent_Array := [14, 28, 56];
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    batch : Guiyom.Render_Commands.Batch;
    indicator, focus : Guiyom.Render_Commands.Command;
    expected, label_height, normal_text_height : Guiyom.Extent;
    geometry : Guiyom.Rect;
    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);
      if label_widget /= null then
        Guiyom.Widget.release_live (label_widget); label_widget := null;
      end if;
      if window_widget /= null then
        Guiyom.Widget.release_live (window_widget); window_widget := null;
      end if;
      if root /= null then Guiyom.Widget.destroy (root); end if;
      finalize (fixture);
    end cleanup;
  begin
    initialize (fixture);
    root := Guiyom.Widget.Tester.create_root_endpoint_probe;
    window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test
      (fixture.first_window);
    root.bind_text_layout_factory (window_widget.get_text_layout_factory);
    Guiyom.Widget.release_live (window_widget); window_widget := null;
    check_box := Guiyom.Widget.Check_Box.create
      ("Long choice label, accents and fallback: 한글" & ASCII.LF & "Second line");
    radio := Guiyom.Widget.Radio_Button.create
      ("Long choice label, accents and fallback: 한글" & ASCII.LF & "Second line");
    widgets := [Guiyom.Widget.Widget_Access(check_box),
                Guiyom.Widget.Widget_Access(radio)];
    for widget of widgets loop root.add_child (widget); end loop;
    check_box.set_checked (True);
    radio.set_checked (True);
    for scale of scales loop
      Guiyom.Widget.Tester.set_root_scales_for_test
        (root, (display_scale => scale, text_scale_factor => (1, 1),
                font_scale => scale));
      for font_size of fonts loop
        theme.palette := (if font_size = 28 then Guiyom.Theme.Guiyom.dark.palette
                          else Guiyom.Theme.Guiyom.light.palette);
        theme.typography.default_font.size := font_size;
        for padding of paddings loop
          theme.metrics.check_radio_padding_vertical := padding;
          Guiyom.Widget.Tester.set_root_theme_for_test (root, theme);
          for i in widgets'range loop
            measure_and_arrange (widgets(i));
            label_widget := Guiyom.Widget.Tester.retain_child_for_test (widgets(i).all, 1);
            label_height := label_widget.get_measure_result.preferred.height;
            expected := Guiyom.Extent'max (label_height, theme.metrics.indicator_extent)
              + 2 * padding;
            geometry := widgets(i).get_geometry;
            geometry.x := Guiyom.Coord((i - 1) * 10000);
            widgets(i).arrange (geometry);
            Clair.Test.Assertions.assert_true
              (reporter, geometry.height = expected and then
               label_widget.get_geometry.y = (expected - label_height) / 2 and then
               label_widget.get_geometry.height = label_height,
               "Choice row preserves measured multiline content and centers label at every scale/padding.");
            Guiyom.Widget.release_live (label_widget); label_widget := null;
            Clair.Test.Assertions.assert_true
              (reporter,
               root.find_child_at (geometry.x, 0) = widgets(i) and then
               root.find_child_at (geometry.x + geometry.width - 1, expected - 1) = widgets(i) and then
               root.find_child_at (geometry.x, expected) = null,
               "Full choice allocation is the stable hit target; bottom edge is excluded.");
            Guiyom.Widget.Tester.set_focus_visible_for_test (widgets(i).all, True);
            widgets(i).draw (batch);
            indicator := nth_round_rect (batch, 1);
            focus := nth_round_rect (batch, (if i = 1 then 2 else 3));
            Clair.Test.Assertions.assert_true
              (reporter, indicator.rrh = 16 and then
               indicator.rry = (expected - 16) / 2 and then
               focus.rry = (expected - 20) / 2 and then
               focus.rrh = 20,
               "Selected indicator and independent focus remain centered in the same row.");
            Guiyom.Render_Commands.clear (batch);
            widgets(i).set_enabled (False);
            widgets(i).draw (batch);
            indicator := nth_round_rect (batch, 1);
            Clair.Test.Assertions.assert_true
              (reporter, indicator.rr_fill_color = theme.palette.control_bg(Guiyom.Theme.Disabled) and then
               indicator.rry = (expected - 16) / 2 and then
               count_action (batch, Guiyom.Render_Commands.Round_Rect) = (if i = 1 then 1 else 2),
               "Disabled selected choice preserves geometry and suppresses focus.");
            Guiyom.Render_Commands.clear (batch);
            widgets(i).set_enabled (True);
          end loop;
        end loop;
      end loop;
    end loop;
    theme := Guiyom.Theme.default_definition;
    theme.metrics.check_radio_padding_vertical := 1;
    Guiyom.Widget.Tester.set_root_theme_for_test (root, theme);
    for text_scale in 1 .. 2 loop
      Guiyom.Widget.Tester.set_root_scales_for_test
        (root, (display_scale => (5, 4), text_scale_factor => (if text_scale = 1 then (1, 1) else (2, 1)),
                font_scale => (if text_scale = 1 then (5, 4) else (5, 2))));
      for widget of widgets loop
        measure_and_arrange (widget);
        label_widget := Guiyom.Widget.Tester.retain_child_for_test (widget.all, 1);
        label_height := label_widget.get_measure_result.preferred.height;
        if text_scale = 1 then normal_text_height := label_height; end if;
        Clair.Test.Assertions.assert_true
          (reporter, widget.get_measure_result.preferred.height =
             Guiyom.Extent'max (16, label_height) + 2 and then
           (text_scale = 1 or else label_height > normal_text_height),
           "Independent 200% text scale increases content while display scale stays fractional.");
        Guiyom.Widget.release_live (label_widget); label_widget := null;
      end loop;
    end loop;
    theme := Guiyom.Theme.default_definition;
    theme.typography.default_font.size := 1;
    Guiyom.Widget.Tester.set_root_scales_for_test
      (root, Guiyom.DEFAULT_SCALE);
    for widget of widgets loop
      label_widget := Guiyom.Widget.Tester.retain_child_for_test (widget.all, 1);
      Guiyom.Widget.Label.Object(label_widget.all).set_text ("");
      Guiyom.Widget.release_live (label_widget); label_widget := null;
    end loop;
    for padding of paddings loop
      theme.metrics.check_radio_padding_vertical := padding;
      Guiyom.Widget.Tester.set_root_theme_for_test (root, theme);
      for widget of widgets loop
        measure_and_arrange (widget);
        Clair.Test.Assertions.assert_true
          (reporter, widget.get_measure_result.preferred.height = 16 + 2 * padding,
           "Indicator-dominated empty labels retain their floor, including zero padding.");
        widget.measure
          ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (1)),
            vertical => (minimum => 0, maximum => Guiyom.finite_limit (1))));
        Clair.Test.Assertions.assert_true
          (reporter, widget.get_measure_result.preferred.height = 1,
           "Parent-forced tiny constraints remain final authority.");
      end loop;
    end loop;
    theme.metrics.check_radio_padding_vertical := Guiyom.Extent'last;
    Guiyom.Widget.Tester.set_root_theme_for_test (root, theme);
    for widget of widgets loop
      widget.measure (unbounded_constraints);
      Clair.Test.Assertions.assert_true
        (reporter, widget.get_measure_result.preferred.height = Guiyom.Extent'last,
         "Extreme valid choice padding saturates measurement without overflow.");
    end loop;
    cleanup;
  exception
    when others => cleanup; raise;
  end test_check_radio_density_geometry;

  function create_focus_geometry_toggle (kind : Positive)
  return Guiyom.Widget.Widget_Access is
  begin
    case kind is
      when 1 =>
        return Guiyom.Widget.Widget_Access
          (Guiyom.Widget.Check_Box.create (""));
      when 2 =>
        return Guiyom.Widget.Widget_Access
          (Guiyom.Widget.Radio_Button.create (""));
      when 3 =>
        return Guiyom.Widget.Widget_Access
          (Guiyom.Widget.Switch.create (""));
      when others =>
        raise Program_Error with "Unknown focus geometry fixture";
    end case;
  end create_focus_geometry_toggle;

  function capture_focus_geometry
    (batch : Guiyom.Render_Commands.Batch;
     color : Guiyom.Color_RGBA) return Guiyom.Render_Commands.Command
  is
    result : Guiyom.Render_Commands.Command :=
      (action => Guiyom.Render_Commands.None);
  begin
    for command of batch.commands loop
      if command.action in Guiyom.Render_Commands.Round_Rect |
                           Guiyom.Render_Commands.Inset_Round_Rect and then
         command.rr_fill_color = Guiyom.COLOR_TRANSPARENT and then
         command.rr_border_color = color
      then
        if result.action /= Guiyom.Render_Commands.None then
          raise Program_Error with "Duplicate focus command";
        end if;
        result := command;
      end if;
    end loop;
    return result;
  end capture_focus_geometry;

  procedure cleanup_focus_geometry_fixture
    (root     : in out Guiyom.Widget.Widget_Access;
     widget   : in out Guiyom.Widget.Widget_Access;
     attached : in out Boolean;
     batch    : in out Guiyom.Render_Commands.Batch)
  is
    owned_root : Guiyom.Widget.Widget_Access := root;
    owned_widget : Guiyom.Widget.Widget_Access :=
      (if attached then null else widget);
    failed : Boolean := False;
    primary : Ada.Exceptions.Exception_Occurrence;

    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (primary, failure);
        failed := True;
      end if;
    end remember;
  begin
    -- Detach caller cleanup capabilities before one attempt at each release.
    root := null;
    widget := null;
    attached := False;
    begin
      Guiyom.Render_Commands.clear (batch);
    exception
      when failure : others => remember (failure);
    end;
    if owned_widget /= null then
      begin
        Guiyom.Widget.destroy (owned_widget);
      exception
        when failure : others => remember (failure);
      end;
    end if;
    if owned_root /= null then
      begin
        Guiyom.Widget.destroy (owned_root);
      exception
        when failure : others => remember (failure);
      end;
    end if;
    if failed then
      Ada.Exceptions.Reraise_Occurrence (primary);
    end if;
  end cleanup_focus_geometry_fixture;

  procedure test_toggle_focus_exact_outsets
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root, widget : Guiyom.Widget.Widget_Access := null;
    attached : Boolean := False;
    definition : Guiyom.Theme.Definition;
    batch : Guiyom.Render_Commands.Batch;
    body_shape, ring : Guiyom.Render_Commands.Command;
    scales : constant array (1 .. 5) of Guiyom.Rational_Scale :=
      [(1, 1), (5, 4), (3, 2), (7, 4), (2, 1)];
  begin
    for dark in Boolean loop
      for scale of scales loop
        for kind in 1 .. 3 loop
          definition := (if dark then Guiyom.Theme.Guiyom.dark
                         else Guiyom.Theme.Guiyom.light);
          definition.metrics.indicator_extent := 16;
          definition.metrics.focus_ring_width := 2;
          root := Guiyom.Widget.Tester.create_root_endpoint_probe
            (theme => definition,
             scales => (display_scale => scale,
                        text_scale_factor => Guiyom.UNIT_SCALE,
                        font_scale => scale));
          widget := create_focus_geometry_toggle (kind);
          root.add_child (widget);
          attached := True;
          Guiyom.Widget.Tester.request_root_probe_focus_for_test
            (root, widget);
          for height in 15 .. 21 loop
            for offset in 0 .. 3 loop
              definition.metrics.focus_ring_offset := Guiyom.Extent(offset);
              Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
              widget.arrange ((0, 0, 100, Guiyom.Coord(height)));
              widget.draw (batch);
              body_shape := nth_round_rect (batch, 1);
              ring := capture_focus_geometry
                (batch, definition.palette.focus_ring);
              Clair.Test.Assertions.assert_true
                (reporter,
                 ring.action = Guiyom.Render_Commands.Round_Rect and then
                 ring.rrx = body_shape.rrx - Guiyom.Coord(offset) and then
                 ring.rry = body_shape.rry - Guiyom.Coord(offset) and then
                 ring.rrw = body_shape.rrw + 2 * Guiyom.Coord(offset) and then
                 ring.rrh = body_shape.rrh + 2 * Guiyom.Coord(offset) and then
                 ring.rr_radius =
                   body_shape.rr_radius + Guiyom.Coord(offset) and then
                 ring.rr_border_width = 2,
                 "Toggle focus expands the captured indicator or track " &
                 "equally, including odd allocations across zero.");
              Guiyom.Render_Commands.clear (batch);
            end loop;
          end loop;
          cleanup_focus_geometry_fixture (root, widget, attached, batch);
        end loop;
      end loop;
    end loop;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin
          cleanup_focus_geometry_fixture (root, widget, attached, batch);
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_toggle_focus_exact_outsets;

  procedure test_external_focus_rejection_and_bypass
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root, widget : Guiyom.Widget.Widget_Access := null;
    attached : Boolean := False;
    definition : Guiyom.Theme.Definition;
    batch : Guiyom.Render_Commands.Batch;
    ring : Guiyom.Render_Commands.Command;

    procedure expect_no_focus is
    begin
      Guiyom.Render_Commands.clear (batch);
      widget.draw (batch);
      ring := capture_focus_geometry (batch, definition.palette.focus_ring);
      Clair.Test.Assertions.assert_true
        (reporter, ring.action = Guiyom.Render_Commands.None,
         "Suppressed or empty focus emits no command and bypasses " &
         "unusable offset geometry.");
      Guiyom.Render_Commands.clear (batch);
    end expect_no_focus;
  begin
    for kind in 1 .. 3 loop
      definition := Guiyom.Theme.Guiyom.light;
      definition.metrics.indicator_extent := 16;
      definition.metrics.focus_ring_width := 2;
      definition.metrics.focus_ring_offset := Guiyom.Extent'Last / 2;
      root := Guiyom.Widget.Tester.create_root_endpoint_probe
        (theme => definition);
      widget := create_focus_geometry_toggle (kind);
      root.add_child (widget);
      attached := True;
      widget.arrange ((0, 0, 100, 17));
      Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, widget);
      declare
        rejected : Boolean := False;
      begin
        begin
          widget.draw (batch);
        exception
          when Constraint_Error => rejected := True;
        end;
        ring := capture_focus_geometry (batch, definition.palette.focus_ring);
        Clair.Test.Assertions.assert_true
          (reporter, rejected and then
           ring.action = Guiyom.Render_Commands.None,
           "Unrepresentable external focus fails before a focus command, " &
           "rather than saturating its axes independently.");
      end;
      Guiyom.Render_Commands.clear (batch);

      Guiyom.Widget.Tester.request_root_probe_focus_for_test
        (root, widget, show_indicator => False);
      expect_no_focus;
      widget.set_enabled (False);
      Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
      expect_no_focus;
      widget.set_enabled (True);
      Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, widget);
      widget.set_visible (False);
      expect_no_focus;
      widget.set_visible (True);
      Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, widget);
      definition.metrics.focus_ring_width := 0;
      Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
      expect_no_focus;

      definition.metrics.focus_ring_width := Guiyom.Extent'Last;
      definition.metrics.focus_ring_offset := 2;
      Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
      widget.draw (batch);
      ring := capture_focus_geometry (batch, definition.palette.focus_ring);
      Clair.Test.Assertions.assert_true
        (reporter, ring.action = Guiyom.Render_Commands.Round_Rect and then
         ring.rr_border_width = Guiyom.Coord'min (ring.rrw, ring.rrh) / 2,
         "Extreme focus stroke is bounded by the exact ring minor extent.");
      Guiyom.Render_Commands.clear (batch);

      definition.metrics.indicator_extent := 0;
      definition.metrics.focus_ring_width := 2;
      Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
      widget.arrange ((0, 0, 0, 0));
      expect_no_focus;
      cleanup_focus_geometry_fixture (root, widget, attached, batch);
    end loop;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin
          cleanup_focus_geometry_fixture (root, widget, attached, batch);
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_external_focus_rejection_and_bypass;

  procedure test_other_external_focus_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Control_Kind is (Field, Combo, Link, Disclosure, Tabs);
    fixture : Test_Fixture;
    current_kind : Control_Kind := Field;
    bypass_case : Natural := 0;
    root, widget, page, window_widget : Guiyom.Widget.Widget_Access := null;
    attached : Boolean := False;
    definition : Guiyom.Theme.Definition;
    batch : Guiyom.Render_Commands.Batch;
    ring : Guiyom.Render_Commands.Command;
    tab : Guiyom.Widget.Tab_View.Tab_View_Access;
    expander : Guiyom.Widget.Expander.Expander_Access;
    scales : constant array (1 .. 5) of Guiyom.Rational_Scale :=
      [(1, 1), (5, 4), (3, 2), (7, 4), (2, 1)];

    procedure expect_no_focus is
    begin
      bypass_case := bypass_case + 1;
      Guiyom.Render_Commands.clear (batch);
      widget.draw (batch);
      if not widget.is_visible then
        Clair.Test.Assertions.assert_true
          (reporter, batch.commands.is_empty,
           "Hidden direct drawing emits no body or focus commands.");
      end if;
      ring := capture_focus_geometry (batch, definition.palette.focus_ring);
      Clair.Test.Assertions.assert_true
        (reporter, ring.action = Guiyom.Render_Commands.None,
         "Other external focus bypasses hidden, disabled, zero-stroke " &
         "or empty-target geometry.");
      Guiyom.Render_Commands.clear (batch);
    exception
      when failure : others =>
        raise Program_Error with Control_Kind'image (current_kind) &
          " bypass" & Natural'image (bypass_case) & ": " &
          Ada.Exceptions.Exception_Message (failure);
    end expect_no_focus;

    procedure check_normal (kind : Control_Kind) is
      target : Guiyom.Rect := (0, 0, 100, 60);
      body_shape : Guiyom.Render_Commands.Command;
      header_height : Guiyom.Coord;
      title_label : Guiyom.Widget.Label.Label_Access;
      content : Guiyom.Widget.Widget_Access;
      index, focus_index, first_clip, focus_depth, depth : Natural := 0;
      base_radius : Guiyom.Extent;
    begin
      Guiyom.Render_Commands.clear (batch);
      widget.draw (batch);
      ring := capture_focus_geometry (batch, definition.palette.focus_ring);
      if kind = Disclosure then
        Guiyom.Widget.Expander.Tester.capture_children_for_test
          (expander.all, header_height, title_label, content);
        target.height := header_height;
      elsif kind = Tabs then
        body_shape := nth_round_rect (batch, 1);
        target := (body_shape.rrx, body_shape.rry,
                   body_shape.rrw, body_shape.rrh);
      end if;
      base_radius := Guiyom.Extent'min
        (definition.metrics.control_corner_radius,
         Guiyom.Extent'min (target.width, target.height) / 2);
      Clair.Test.Assertions.assert_true
        (reporter, ring.action = Guiyom.Render_Commands.Round_Rect and then
         ring.rrx = target.x - 2 and then ring.rry = target.y - 2 and then
         ring.rrw = target.width + 4 and then
         ring.rrh = target.height + 4 and then
         ring.rr_radius = base_radius + 2 and then
         ring.rr_border_width = 2,
         "Other controls preserve their exact normal target, radius " &
         "and outward offset at each logical display scale.");

      for command of batch.commands loop
        index := index + 1;
        case command.action is
          when Guiyom.Render_Commands.Save => depth := depth + 1;
          when Guiyom.Render_Commands.Restore =>
            if depth = 0 then
              raise Program_Error with "Unbalanced draw restore in fixture";
            end if;
            depth := depth - 1;
          when Guiyom.Render_Commands.Clip_Rect =>
            if first_clip = 0 then first_clip := index; end if;
          when Guiyom.Render_Commands.Round_Rect =>
            if command.rr_fill_color = Guiyom.COLOR_TRANSPARENT and then
               command.rr_border_color = definition.palette.focus_ring
            then
              focus_index := index;
              focus_depth := depth;
            end if;
          when others => null;
        end case;
      end loop;
      if kind = Tabs then
        Clair.Test.Assertions.assert_true
          (reporter, first_clip > 0 and then first_clip < focus_index and then
           focus_depth = 0,
           "Tab focus is still emitted after its header viewport restore.");
      elsif kind in Field | Disclosure then
        Clair.Test.Assertions.assert_true
          (reporter, focus_index > 0 and then first_clip > focus_index,
           "Field and Expander focus precedes text or content clipping.");
      elsif kind = Link then
        Clair.Test.Assertions.assert_true
          (reporter, focus_index = 1,
           "Hyperlink focus remains before its label drawing.");
      else
        Clair.Test.Assertions.assert_true
          (reporter, focus_index = 3,
           "Combo focus remains after body/indicator and before its label.");
      end if;
      Guiyom.Render_Commands.clear (batch);
    end check_normal;
  begin
    initialize (fixture);
    window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test
      (fixture.first_window);
    for dark in Boolean loop
      for scale of scales loop
        for kind in Control_Kind loop
          current_kind := kind;
          bypass_case := 0;
          definition := (if dark then Guiyom.Theme.Guiyom.dark
                         else Guiyom.Theme.Guiyom.light);
          definition.metrics.control_corner_radius := 8;
          definition.metrics.focus_ring_width := 2;
          definition.metrics.focus_ring_offset := 2;
          root := Guiyom.Widget.Tester.create_root_endpoint_probe
            (theme => definition,
             scales => (display_scale => scale,
                        text_scale_factor => Guiyom.UNIT_SCALE,
                        font_scale => scale));
          root.bind_text_layout_factory
            (window_widget.get_text_layout_factory);
          case kind is
            when Field =>
              widget := Guiyom.Widget.Widget_Access
                (Guiyom.Widget.Text_Field.create ("x"));
            when Combo =>
              widget := Guiyom.Widget.Widget_Access
                (Guiyom.Widget.Combo_Box.create);
            when Link =>
              widget := Guiyom.Widget.Widget_Access
                (Guiyom.Widget.Hyperlink.create ("Link"));
            when Disclosure =>
              expander := Guiyom.Widget.Expander.create ("Header");
              widget := Guiyom.Widget.Widget_Access(expander);
            when Tabs =>
              tab := Guiyom.Widget.Tab_View.create;
              widget := Guiyom.Widget.Widget_Access(tab);
          end case;
          root.add_child (widget);
          attached := True;
          if kind in Disclosure | Tabs then
            page := Guiyom.Widget.Widget_Access
              (Guiyom.Widget.Label.create ("Content"));
            if kind = Disclosure then
              expander.set_content (page);
            else
              tab.add_page ("A", page);
            end if;
            page := null;
          end if;
          if kind = Disclosure then expander.set_expanded (True); end if;
          widget.measure (unbounded_constraints);
          widget.arrange ((0, 0, 100, 60));
          Guiyom.Widget.Tester.request_root_probe_focus_for_test
            (root, widget);
          check_normal (kind);

          definition.metrics.focus_ring_offset := Guiyom.Extent'Last / 2;
          Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
          declare
            rejected : Boolean := False;
          begin
            begin
              widget.draw (batch);
            exception
              when Constraint_Error => rejected := True;
            end;
            ring := capture_focus_geometry
              (batch, definition.palette.focus_ring);
            Clair.Test.Assertions.assert_true
              (reporter, rejected and then
               ring.action = Guiyom.Render_Commands.None,
               "Every other external path rejects an impossible offset " &
               "before publishing its focus command.");
          end;
          Guiyom.Render_Commands.clear (batch);
          Guiyom.Widget.Tester.request_root_probe_focus_for_test
            (root, widget, show_indicator => False);
          expect_no_focus;
          widget.set_enabled (False);
          Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
          expect_no_focus;
          widget.set_enabled (True);
          Guiyom.Widget.Tester.request_root_probe_focus_for_test
            (root, widget);
          widget.set_visible (False);
          expect_no_focus;
          widget.set_visible (True);
          Guiyom.Widget.Tester.request_root_probe_focus_for_test
            (root, widget);
          definition.metrics.focus_ring_width := 0;
          Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
          expect_no_focus;

          definition.metrics.focus_ring_offset := 2;
          definition.metrics.focus_ring_width := 2;
          Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
          widget.arrange ((0, 0, 0, 0));
          expect_no_focus;
          widget.measure (unbounded_constraints);
          widget.arrange ((0, 0, 100, 60));
          check_normal (kind);
          cleanup_focus_geometry_fixture (root, widget, attached, batch);
        end loop;
      end loop;
    end loop;
    Guiyom.Widget.release_live (window_widget);
    window_widget := null;
    finalize (fixture);
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin
          cleanup_focus_geometry_fixture (root, widget, attached, batch);
        exception
          when others => null;
        end;
        if page /= null then
          begin Guiyom.Widget.destroy (page);
          exception when others => null; end;
        end if;
        if window_widget /= null then
          begin Guiyom.Widget.release_live (window_widget);
          exception when others => null; end;
          window_widget := null;
        end if;
        begin finalize (fixture);
        exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_other_external_focus_geometry;

  procedure test_focus_rectangle_boundaries
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Rect;
    maximum : constant Guiyom.Extent := Guiyom.Extent'Last;

    procedure expect
      (target   : Guiyom.Rect;
       offset   : Guiyom.Extent;
       expected : Guiyom.Rect;
       message  : String)
    is
      actual : constant Guiyom.Rect :=
        Guiyom.Widget.Tester.expand_focus_rectangle_for_test
          (target, offset);
    begin
      Clair.Test.Assertions.assert_true (reporter, actual = expected, message);
    end expect;

    procedure expect_rejection
      (target  : Guiyom.Rect;
       offset  : Guiyom.Extent;
       message : String)
    is
      rejected : Boolean := False;
    begin
      begin
        declare
          ignored : constant Guiyom.Rect :=
            Guiyom.Widget.Tester.expand_focus_rectangle_for_test
              (target, offset);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      exception
        when Constraint_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true (reporter, rejected, message);
    end expect_rejection;
  begin
    expect ((-7, 11, 100, 20), 0, (-7, 11, 100, 20),
            "Zero offset preserves an ordinary nonempty rectangle exactly.");
    expect ((-7, 11, 100, 20), 2, (-9, 9, 104, 24),
            "Negative ordinary origins retain exact equal outward offsets.");

    expect_rejection ((Guiyom.Coord'First, 0, 1, 1), 1,
                      "Focus expansion rejects x-origin underflow.");
    expect_rejection ((0, Guiyom.Coord'First, 1, 1), 1,
                      "Focus expansion rejects y-origin underflow.");
    expect_rejection ((Guiyom.Coord'Last - 1, 0, 1, 1), 1,
                      "Focus expansion rejects right-endpoint overflow.");
    expect_rejection ((0, Guiyom.Coord'Last - 1, 1, 1), 1,
                      "Focus expansion rejects bottom-endpoint overflow.");
    expect_rejection ((Guiyom.Coord'Last, 0, 1, 1), 0,
                      "Zero offset cannot validate an overflowing endpoint.");

    expect
      ((Guiyom.Coord'First + 1, Guiyom.Coord'Last - 2, 1, 1), 1,
       (Guiyom.Coord'First, Guiyom.Coord'Last - 3, 3, 3),
       "Exact lower-origin and upper-endpoint boundaries remain admitted.");
    expect
      ((0, 0, 1, 1), maximum / 2,
       (-(maximum / 2), -(maximum / 2), maximum, maximum),
       "Exactly representable maximum expanded extents remain symmetric.");
    expect_rejection ((0, 0, 2, 1), maximum / 2,
                      "One-past maximum expanded width is rejected.");
    expect_rejection ((0, 0, 1, 2), maximum / 2,
                      "One-past maximum expanded height is rejected.");

    expect ((Guiyom.Coord'First, Guiyom.Coord'Last, 0, 1), maximum,
            (0, 0, 0, 0),
            "An empty width bypasses otherwise unusable origin/offset work.");
    expect ((Guiyom.Coord'Last, Guiyom.Coord'First, 1, 0), maximum,
            (0, 0, 0, 0),
            "An empty height bypasses otherwise unusable origin/offset work.");
    expect ((0, 0, 0, 0), maximum, (0, 0, 0, 0),
            "A fully empty focus target produces one canonical empty value.");
    expect_rejection ((0, 0, -1, 0), 0,
                      "Negative width is invalid even with an empty height.");
    expect_rejection ((0, 0, 0, -1), 0,
                      "Negative height is invalid even with an empty width.");
    expect ((-7, 11, 100, 20), 2, (-9, 9, 104, 24),
            "Rejected requests leave no mutable state in the value helper.");
  end test_focus_rectangle_boundaries;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Exact external focus rectangle boundary values",
       test_focus_rectangle_boundaries'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Other controls preserve bounded external focus geometry",
       test_other_external_focus_geometry'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Toggle focus has exact odd-allocation outsets",
       test_toggle_focus_exact_outsets'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "External focus rejects overflow and bypasses empty paint",
       test_external_focus_rejection_and_bypass'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Check Box and Radio Button density geometry",
       test_check_radio_density_geometry'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Check Box and Radio Button density",
       test_check_radio_density'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Button Metrics and invalidation",
       test_button_metrics_and_invalidation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Button render geometry hardening",
       test_button_render_geometry_hardening'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Toggle indicator Metrics",
       test_toggle_indicator_metrics'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Switch Palette roles",
       test_switch_palette_roles'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Scroll Bar Metrics and invalidation",
       test_scroll_bar_metrics_and_invalidation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Scroll Bar thumb geometry",
       test_scroll_bar_thumb_geometry'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme control Metrics per Window",
       test_distinct_window_metrics'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme control default and large Metrics",
       test_unattached_and_large_metrics'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window render batch captures display scale",
       test_window_batch_captures_display_scale'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme invalid Metrics validation",
       test_invalid_metrics_validation'access);
  end run;

end Tests.Theme_Control_Metrics;

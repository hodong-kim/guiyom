-- ============================================================================
-- tests-theme_combo_box_metrics.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Fonts;
with Guiyom.Render_Commands;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Theme;
with Guiyom.Widget;
with Guiyom.Widget.Combo_Box;
with Guiyom.Widget.Combo_Box.Tester;
with Guiyom.Widget.Label;
with Guiyom.Widget.Label.Tester;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;

package body Tests.Theme_Combo_Box_Metrics is

  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Coord;
  use type Guiyom.Size;
  use type Guiyom.Theme.Revision;
  use type Guiyom.Fonts.Description;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Color_RGBA;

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
                               title               => "Combo first");

    if second_window then
      fixture.second_window := Guiyom.Widget.Window.create
                                 (context             => fixture.session'unchecked_access,
                                  initial_client_size =>
                                    (width  => Guiyom.Extent(640),
                                     height => Guiyom.Extent(480)),
                                  title               => "Combo second");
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

  function physical
    (widget : Guiyom.Widget.Widget_Access;
     value  : Guiyom.Extent) return Guiyom.Extent
  is
    pragma unreferenced (widget);
  begin
    return value;
  end physical;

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

  procedure clear_pending (window : in out Guiyom.Widget.Window.Handle) is
  begin
    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (window);
  end clear_pending;

  procedure capture_label
    (combo : Guiyom.Widget.Combo_Box.Combo_Box_Access;
     label : out Guiyom.Widget.Label.Label_Access) is
  begin
    Guiyom.Widget.Combo_Box.Tester.capture_label_for_test (combo.all, label);
  end capture_label;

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

  procedure test_measure_arrange_invalidation_and_label_cache
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    combo   : Guiyom.Widget.Combo_Box.Combo_Box_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    label   : Guiyom.Widget.Label.Label_Access := null;
    theme   : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    changed : Guiyom.Theme.Definition;
    palette : Guiyom.Theme.Definition;
    first_result   : Guiyom.Measure_Result;
    changed_result : Guiyom.Measure_Result;
    palette_result : Guiyom.Measure_Result;
    label_result   : Guiyom.Measure_Result;
    label_geometry : Guiyom.Rect;
    pad_x          : Guiyom.Extent;
    pad_y          : Guiyom.Extent;
    arrow_area     : Guiyom.Extent;
    horizontal_inset : Guiyom.Extent;
    expected_width   : Guiyom.Extent;
    expected_height  : Guiyom.Extent;
    cache_valid_before : Boolean;
    cache_valid_after  : Boolean;
    revision_before : Guiyom.Theme.Revision;
    revision_after  : Guiyom.Theme.Revision;
    color_before : Guiyom.Color_RGBA;
    color_after  : Guiyom.Color_RGBA;
    font_before  : Guiyom.Fonts.Description;
    font_after   : Guiyom.Fonts.Description;
    layout_ready_before : Boolean;
    layout_ready_after  : Boolean;
  begin
    initialize (fixture);

    theme.metrics.control_padding_horizontal := 3;
    theme.metrics.control_padding_vertical   := 20;
    fixture.first_window.set_theme (theme);

    combo := Guiyom.Widget.Combo_Box.create;
    combo.add_item ("Theme metrics");
    widget := Guiyom.Widget.Widget_Access(combo);
    fixture.first_window.add_child (widget);
    measure_and_arrange (widget);
    first_result := widget.all.get_measure_result;
    capture_label (combo, label);
    label_result   := label.all.get_measure_result;
    label_geometry := label.all.get_geometry;

    pad_x            :=
      physical (widget, theme.metrics.control_padding_horizontal);
    pad_y            :=
      physical (widget, theme.metrics.control_padding_vertical);
    arrow_area       := physical (widget, 24);
    horizontal_inset := arrow_area + (2 * pad_x);
    expected_width   := label_result.preferred.width + horizontal_inset;
    expected_height  := Guiyom.Extent'max
      (physical (widget, 32),
       label_result.preferred.height + (2 * pad_y));

    Clair.Test.Assertions.assert_true
      (reporter,
       first_result.preferred.width = expected_width and then
       first_result.preferred.height = expected_height and then
       label_geometry.x = Guiyom.Coord(pad_x) and then
       label_geometry.width =
         Guiyom.Coord(label_result.preferred.width) and then
       label_geometry.y = Guiyom.Coord
         ((expected_height - label_result.preferred.height) / 2),
       "Combo Box Measure and Arrange must use Theme padding coherently.");

    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (label.all, cache_valid_before, revision_before);
    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (label.all,
       color_before,
       font_before,
       layout_ready_before);

    changed                                    := theme;
    changed.metrics.control_padding_horizontal := 9;
    changed.metrics.control_padding_vertical   := 14;
    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window) and then
       Guiyom.Widget.Window.Tester.is_paint_pending
         (fixture.first_window),
       "Combo Box Metrics changes must schedule layout and paint.");

    measure_and_arrange (widget);
    changed_result := widget.all.get_measure_result;
    capture_label (combo, label);
    label_result     := label.all.get_measure_result;
    label_geometry   := label.all.get_geometry;
    pad_x            :=
      physical (widget, changed.metrics.control_padding_horizontal);
    pad_y            :=
      physical (widget, changed.metrics.control_padding_vertical);
    horizontal_inset := arrow_area + (2 * pad_x);
    expected_width   := label_result.preferred.width + horizontal_inset;
    expected_height  := Guiyom.Extent'max
      (physical (widget, 32),
       label_result.preferred.height + (2 * pad_y));

    Clair.Test.Assertions.assert_true
      (reporter,
       changed_result.preferred.width = expected_width and then
       changed_result.preferred.height = expected_height and then
       label_geometry.x = Guiyom.Coord(pad_x) and then
       label_geometry.width = Guiyom.Coord(label_result.preferred.width),
       "Changed Combo Box Metrics must remain coherent across layout.");

    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (label.all, cache_valid_after, revision_after);
    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (label.all,
       color_after,
       font_after,
       layout_ready_after);
    Clair.Test.Assertions.assert_true
      (reporter,
       cache_valid_before and then cache_valid_after and then
       revision_after /= revision_before and then
       layout_ready_before and then layout_ready_after and then
       color_after = color_before and then
       font_after = font_before,
       "Combo Box Metrics must preserve the Label Typography cache contract.");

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
       "A Palette-only Combo Box change must schedule paint only.");
    widget.all.measure (unbounded_constraints);
    palette_result := widget.all.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       palette_result.preferred = changed_result.preferred,
       "A Palette-only change must preserve Combo Box measurement.");

    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (palette);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window) and then
       not Guiyom.Widget.Window.Tester.is_paint_pending
         (fixture.first_window),
       "Setting an equal Theme must schedule no additional work.");

    widget.all.arrange ((0, 0, 1, 1));
    label_geometry := label.all.get_geometry;
    Clair.Test.Assertions.assert_true
      (reporter,
       label_geometry.width = 0 and then label_geometry.y = 0,
       "A tiny Combo Box allocation must not create negative Label geometry.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_measure_arrange_invalidation_and_label_cache;

  procedure test_draw_metrics_and_clamps
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    combo   : Guiyom.Widget.Combo_Box.Combo_Box_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    theme   : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    batch   : Guiyom.Render_Commands.Batch;
    body_command      : Guiyom.Render_Commands.Command;
    arrow_command     : Guiyom.Render_Commands.Command;
    focus_command     : Guiyom.Render_Commands.Command;
    width  : constant Guiyom.Extent := 80;
    height : constant Guiyom.Extent := 32;
    requested_radius : Guiyom.Extent;
    expected_radius  : Guiyom.Extent;
    border_width     : Guiyom.Extent;
    arrow_area       : Guiyom.Extent;
    indicator_size   : Guiyom.Extent;
    indicator_radius : Guiyom.Extent;
    focus_width      : Guiyom.Extent;
    focus_offset     : Guiyom.Extent;
    ring_expansion   : Guiyom.Extent;
    ring_width       : Guiyom.Extent;
    ring_height      : Guiyom.Extent;
    ring_radius      : Guiyom.Extent;
    ring_stroke_width : Guiyom.Extent;
    focus_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
  begin
    initialize (fixture);

    theme.metrics.control_border_width  := 5;
    theme.metrics.control_corner_radius := 40;
    theme.metrics.focus_ring_width      := 7;
    theme.metrics.focus_ring_offset     := 3;
    fixture.first_window.set_theme (theme);

    combo := Guiyom.Widget.Combo_Box.create;
    combo.add_item ("Draw metrics");
    widget := Guiyom.Widget.Widget_Access(combo);
    fixture.first_window.add_child (widget);
    widget.all.measure (unbounded_constraints);
    widget.all.arrange ((0, 0, width, height));
    combo.on_focus_in (focus_event'access);
    Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
    widget.all.draw (batch);

    body_command     := nth_round_rect (batch, 1);
    arrow_command    := nth_round_rect (batch, 2);
    focus_command    := nth_focus_round_rect (batch, 1);
    requested_radius := physical (widget, theme.metrics.control_corner_radius);
    expected_radius  := Guiyom.Extent'min
      (requested_radius, Guiyom.Extent'min (width, height) / 2);
    border_width     := physical (widget, theme.metrics.control_border_width);
    arrow_area       := physical (widget, 24);
    indicator_size   := physical (widget, 8);
    indicator_radius := physical (widget, 2);
    focus_width      := physical (widget, theme.metrics.focus_ring_width);
    focus_offset     := physical (widget, theme.metrics.focus_ring_offset);
    ring_expansion := 2 * focus_offset;
    ring_width  := width + ring_expansion;
    ring_height := height + ring_expansion;
    ring_radius := Guiyom.Extent'min
      (requested_radius + focus_offset,
       Guiyom.Extent'min (ring_width, ring_height) / 2);
    ring_stroke_width := Guiyom.Extent'min
      (focus_width, Guiyom.Extent'min (ring_width, ring_height) / 2);

    Clair.Test.Assertions.assert_true
      (reporter,
       body_command.rrw = Guiyom.Coord(width) and then
       body_command.rrh = Guiyom.Coord(height) and then
       body_command.rr_radius = Guiyom.Coord(expected_radius) and then
       body_command.rr_border_color =
         (theme.palette.Border) and then
       body_command.rr_border_width = Guiyom.Coord(border_width),
       "Combo Box body draw must use Theme border and clamped radius.");
    Clair.Test.Assertions.assert_true
      (reporter,
       arrow_command.rrw = Guiyom.Coord(indicator_size) and then
       arrow_command.rrh = Guiyom.Coord(indicator_size) and then
       arrow_command.rr_radius = Guiyom.Coord(indicator_radius) and then
       arrow_command.rrx = Guiyom.Coord
         (width - arrow_area + (arrow_area - indicator_size) / 2) and then
       arrow_command.rry = Guiyom.Coord((height - indicator_size) / 2),
       "Combo Box arrow must retain its 24/8/2 geometry contract.");
    Clair.Test.Assertions.assert_true
      (reporter,
       focus_command.rrx = -Guiyom.Coord(focus_offset) and then
       focus_command.rry = -Guiyom.Coord(focus_offset) and then
       focus_command.rrw = Guiyom.Coord(ring_width) and then
       focus_command.rrh = Guiyom.Coord(ring_height) and then
       focus_command.rr_radius = Guiyom.Coord(ring_radius) and then
       focus_command.rr_fill_color = Guiyom.COLOR_TRANSPARENT and then
       focus_command.rr_border_color =
         (theme.palette.Focus_Ring) and then
       focus_command.rr_border_width = Guiyom.Coord(ring_stroke_width),
       "Combo Box focus ring must stay outside the body border using the " &
       "Theme width and outward offset geometry.");

    Guiyom.Render_Commands.clear (batch);
    widget.all.arrange ((0, 0, 1, 1));
    widget.all.draw (batch);
    body_command  := nth_round_rect (batch, 1);
    arrow_command := nth_round_rect (batch, 2);
    focus_command := nth_focus_round_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       body_command.rrx >= 0 and then body_command.rry >= 0 and then
       body_command.rrw >= 0 and then body_command.rrh >= 0 and then
       body_command.rr_radius <=
         Guiyom.Coord'min (body_command.rrw, body_command.rrh) / 2 and then
       arrow_command.rrx >= 0 and then arrow_command.rry >= 0 and then
       arrow_command.rrw >= 0 and then arrow_command.rrh >= 0 and then
       arrow_command.rr_radius <=
         Guiyom.Coord'min (arrow_command.rrw, arrow_command.rrh) / 2 and then
       focus_command.rrx = -Guiyom.Coord(focus_offset) and then
       focus_command.rry = -Guiyom.Coord(focus_offset) and then
       focus_command.rrw = Guiyom.Coord(1 + 2 * focus_offset) and then
       focus_command.rrh = Guiyom.Coord(1 + 2 * focus_offset) and then
       focus_command.rr_radius <=
         Guiyom.Coord'min (focus_command.rrw, focus_command.rrh) / 2,
       "Tiny Combo Box draw geometry must keep the focus ring externally " &
       "bounded and internally clamped.");

    Guiyom.Render_Commands.clear (batch);
    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      raise;
  end test_draw_metrics_and_clamps;

  procedure test_window_binding_and_detached_defaults
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    first_combo  : Guiyom.Widget.Combo_Box.Combo_Box_Access := null;
    second_combo : Guiyom.Widget.Combo_Box.Combo_Box_Access := null;
    detached_combo : Guiyom.Widget.Combo_Box.Combo_Box_Access := null;
    first_widget  : Guiyom.Widget.Widget_Access := null;
    second_widget : Guiyom.Widget.Widget_Access := null;
    detached_widget : Guiyom.Widget.Widget_Access := null;
    first_label  : Guiyom.Widget.Label.Label_Access := null;
    second_label : Guiyom.Widget.Label.Label_Access := null;
    detached_label : Guiyom.Widget.Label.Label_Access := null;
    first_theme  : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    second_theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    default_theme : constant Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    first_result  : Guiyom.Measure_Result;
    second_result : Guiyom.Measure_Result;
  begin
    initialize (fixture, second_window => True);

    first_theme.metrics.control_padding_horizontal  := 2;
    first_theme.metrics.control_padding_vertical    := 1;
    second_theme.metrics.control_padding_horizontal := 11;
    second_theme.metrics.control_padding_vertical   := 18;
    fixture.first_window.set_theme (first_theme);
    fixture.second_window.set_theme (second_theme);

    first_combo  := Guiyom.Widget.Combo_Box.create;
    second_combo := Guiyom.Widget.Combo_Box.create;
    first_combo.add_item ("Same selected text");
    second_combo.add_item ("Same selected text");
    first_widget  := Guiyom.Widget.Widget_Access(first_combo);
    second_widget := Guiyom.Widget.Widget_Access(second_combo);
    fixture.first_window.add_child (first_widget);
    fixture.second_window.add_child (second_widget);
    measure_and_arrange (first_widget);
    measure_and_arrange (second_widget);
    capture_label (first_combo, first_label);
    capture_label (second_combo, second_label);
    first_result  := first_widget.all.get_measure_result;
    second_result := second_widget.all.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       first_label.all.get_geometry.x = Guiyom.Coord
         (physical
            (first_widget,
             first_theme.metrics.control_padding_horizontal)) and then
       second_label.all.get_geometry.x = Guiyom.Coord
         (physical
            (second_widget,
             second_theme.metrics.control_padding_horizontal)) and then
       first_label.all.get_geometry.x /=
         second_label.all.get_geometry.x and then
       first_result.preferred /= second_result.preferred,
       "Combo Boxes in different Windows must observe independent Metrics.");

    detached_combo := Guiyom.Widget.Combo_Box.create;
    detached_combo.add_item ("Detached");
    detached_widget := Guiyom.Widget.Widget_Access(detached_combo);
    measure_and_arrange (detached_widget);
    capture_label (detached_combo, detached_label);
    Clair.Test.Assertions.assert_true
      (reporter,
       detached_label.all.get_geometry.x = Guiyom.Coord
         (physical
            (detached_widget,
             default_theme.metrics.control_padding_horizontal)) and then
       detached_widget.all.get_measure_result.preferred.height >=
         physical (detached_widget, 32),
       "An unattached Combo Box must use default Theme Metrics.");

    Guiyom.Widget.destroy (detached_widget);
    finalize (fixture);
  exception
    when others =>
      if detached_widget /= null then
        Guiyom.Widget.destroy (detached_widget);
      end if;
      finalize (fixture);
      raise;
  end test_window_binding_and_detached_defaults;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Combo Box Measure, Arrange, invalidation, and Label cache",
       test_measure_arrange_invalidation_and_label_cache'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Combo Box draw geometry and clamps",
       test_draw_metrics_and_clamps'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Combo Box Window binding and detached defaults",
       test_window_binding_and_detached_defaults'access);
  end run;

end Tests.Theme_Combo_Box_Metrics;

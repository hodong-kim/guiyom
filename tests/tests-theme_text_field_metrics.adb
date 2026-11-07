-- ============================================================================
-- tests-theme_text_field_metrics.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Ada.Strings.Unbounded;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Theme;
with Guiyom.Text_Input;
with Guiyom.Widget;
with Guiyom.Widget.Text_Field;
with Guiyom.Widget.Text_Field.Tester;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with System;

package body Tests.Theme_Text_Field_Metrics is

  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Coord;
  use type Guiyom.Size;
  use type Guiyom.Theme.Revision;
  use type Guiyom.Text_Input.Status;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Color_RGBA;
  use type System.Address;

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
                               title               => "Text Field metrics first");

    if second_window then
      fixture.second_window := Guiyom.Widget.Window.create
                                 (context             => fixture.session'unchecked_access,
                                  initial_client_size =>
                                    (width  => Guiyom.Extent(640),
                                     height => Guiyom.Extent(480)),
                                  title               => "Text Field metrics second");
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

  procedure clear_pending (window : in out Guiyom.Widget.Window.Handle) is
  begin
    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (window);
  end clear_pending;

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

  function nth_clip_rect
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive) return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Clip_Rect then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;

    raise Program_Error with "missing expected Clip_Rect command";
  end nth_clip_rect;

  function nth_draw_paragraph
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive) return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Draw_Paragraph then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;

    raise Program_Error with "missing expected Draw_Paragraph command";
  end nth_draw_paragraph;

  function nth_float_rect
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive) return Guiyom.Render_Commands.Command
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
  end nth_float_rect;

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

  procedure test_measure_invalidation_and_layout_identity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    field   : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    theme   : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    changed : Guiyom.Theme.Definition;
    palette : Guiyom.Theme.Definition;
    first_size   : Guiyom.Size;
    changed_size : Guiyom.Size;
    palette_size : Guiyom.Size;
    first_layout : System.Address;
    first_placeholder : System.Address;
    changed_layout : System.Address;
    changed_placeholder : System.Address;
    palette_layout : System.Address;
    palette_placeholder : System.Address;
    layouts_ready : Boolean;
    cache_valid : Boolean;
    first_revision : Guiyom.Theme.Revision;
    changed_revision : Guiyom.Theme.Revision;
    expected_delta : Guiyom.Extent;
  begin
    initialize (fixture);

    theme.metrics.control_padding_horizontal := 3;
    theme.metrics.control_padding_vertical   := 2;
    fixture.first_window.set_theme (theme);

    field := Guiyom.Widget.Text_Field.create ("Metrics");
    field.set_placeholder_text ("Placeholder");
    widget := Guiyom.Widget.Widget_Access(field);
    fixture.first_window.add_child (widget);
    widget.all.measure (unbounded_constraints);
    first_size := widget.all.get_measure_result.preferred;

    Guiyom.Widget.Text_Field.Tester.capture_layout_identity_for_test
      (field.all,
       first_layout,
       first_placeholder,
       layouts_ready);
    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, first_revision);

    Clair.Test.Assertions.assert_true
      (reporter,
       layouts_ready and then cache_valid and then
       first_layout /= System.NULL_ADDRESS and then
       first_placeholder /= System.NULL_ADDRESS and then
       first_size.width = physical (widget, 160),
       "Text Field must retain layouts and preferred width 160.");

    changed                                    := theme;
    changed.metrics.control_padding_horizontal := 11;
    changed.metrics.control_padding_vertical   := 9;
    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window) and then
       Guiyom.Widget.Window.Tester.is_paint_pending
         (fixture.first_window),
       "Text Field Metrics changes must schedule layout and paint.");

    widget.all.measure (unbounded_constraints);
    changed_size := widget.all.get_measure_result.preferred;
    Guiyom.Widget.Text_Field.Tester.capture_layout_identity_for_test
      (field.all,
       changed_layout,
       changed_placeholder,
       layouts_ready);
    Guiyom.Widget.Text_Field.Tester.capture_theme_cache_for_test
      (field.all, cache_valid, changed_revision);

    expected_delta := 2 *
      (physical (widget, changed.metrics.control_padding_vertical) -
       physical (widget, theme.metrics.control_padding_vertical));

    Clair.Test.Assertions.assert_true
      (reporter,
       changed_size.width = physical (widget, 160) and then
       changed_size.height = first_size.height + expected_delta and then
       changed_layout = first_layout and then
       changed_placeholder = first_placeholder and then
       layouts_ready and then cache_valid and then
       changed_revision /= first_revision,
       "Vertical Metrics must change height without rebuilding layouts.");

    palette                    := changed;
    palette.palette.text       := Guiyom.COLOR_WHITE;
    palette.palette.text_muted := Guiyom.COLOR_TRANSPARENT;
    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (palette);

    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window) and then
       Guiyom.Widget.Window.Tester.is_paint_pending
         (fixture.first_window),
       "A Palette-only Text Field change must schedule paint only.");

    widget.all.measure (unbounded_constraints);
    palette_size := widget.all.get_measure_result.preferred;
    Guiyom.Widget.Text_Field.Tester.capture_layout_identity_for_test
      (field.all,
       palette_layout,
       palette_placeholder,
       layouts_ready);

    Clair.Test.Assertions.assert_true
      (reporter,
       palette_size = changed_size and then
       palette_layout = changed_layout and then
       palette_placeholder = changed_placeholder and then
       layouts_ready,
       "Palette-only changes must preserve measurement and layout identity.");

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
      finalize (fixture);
      raise;
  end test_measure_invalidation_and_layout_identity;

  procedure test_draw_origins_focus_and_tiny_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    placeholder : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    placeholder_widget : Guiyom.Widget.Widget_Access := null;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    batch : Guiyom.Render_Commands.Batch;
    placeholder_batch : Guiyom.Render_Commands.Batch;
    body_command : Guiyom.Render_Commands.Command;
    focus_command : Guiyom.Render_Commands.Command;
    clip_command : Guiyom.Render_Commands.Command;
    paragraph_command : Guiyom.Render_Commands.Command;
    caret_command : Guiyom.Render_Commands.Command;
    selection_command : Guiyom.Render_Commands.Command;
    pad_x : Guiyom.Extent;
    total_padding : Guiyom.Extent;
    expected_clip_width : Guiyom.Extent;
    requested_radius : Guiyom.Extent;
    expected_radius : Guiyom.Extent;
    border_width : Guiyom.Extent;
    focus_width : Guiyom.Extent;
    focus_offset : Guiyom.Extent;
    ring_expansion : Guiyom.Extent;
    ring_width : Guiyom.Extent;
    ring_height : Guiyom.Extent;
    requested_ring_radius : Guiyom.Extent;
    ring_radius : Guiyom.Extent;
    ring_stroke : Guiyom.Extent;
    cursor_index : Natural;
    selection_anchor : Natural;
    cursor_offset : Guiyom.Coord;
    scroll_offset : Guiyom.Coord;
    origin_x : Guiyom.Coord;
    width : constant Guiyom.Extent := 160;
    height : constant Guiyom.Extent := 32;
    focus_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
  begin
    initialize (fixture);

    theme.palette.background := (99, 98, 97, 255);
    theme.metrics.control_padding_horizontal := 13;
    theme.metrics.control_padding_vertical   := 4;
    theme.metrics.control_border_width       := 5;
    theme.metrics.control_corner_radius      := 40;
    theme.metrics.focus_ring_width           := 7;
    theme.metrics.focus_ring_offset          := 3;
    fixture.first_window.set_theme (theme);

    field  := Guiyom.Widget.Text_Field.create ("Draw metrics");
    widget := Guiyom.Widget.Widget_Access(field);
    fixture.first_window.add_child (widget);
    widget.all.measure (unbounded_constraints);
    widget.all.arrange ((0, 0, width, height));
    field.on_focus_in (focus_event'access);
    Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
    widget.all.draw (batch);

    body_command      := nth_round_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter, body_command.rr_fill_color =
         theme.palette.view_background and then
       body_command.rr_fill_color /= theme.palette.background,
       "Focused Text_Field retains its independent content background.");
    focus_command     := nth_focus_round_rect (batch, 1);
    clip_command      := nth_clip_rect (batch, 1);
    paragraph_command := nth_draw_paragraph (batch, 1);
    caret_command     := nth_float_rect (batch, 1);

    pad_x               :=
      physical (widget, theme.metrics.control_padding_horizontal);
    total_padding       := 2 * pad_x;
    expected_clip_width :=
      width - Guiyom.Extent'min (width, total_padding);
    requested_radius := physical (widget, theme.metrics.control_corner_radius);
    expected_radius  := Guiyom.Extent'min
      (requested_radius, Guiyom.Extent'min (width, height) / 2);
    border_width := physical (widget, theme.metrics.control_border_width);
    focus_width  := physical (widget, theme.metrics.focus_ring_width);
    focus_offset := physical (widget, theme.metrics.focus_ring_offset);
    ring_expansion       := 2 * focus_offset;
    ring_width            := width + ring_expansion;
    ring_height           := height + ring_expansion;
    requested_ring_radius := requested_radius + focus_offset;
    ring_radius := Guiyom.Extent'min
      (requested_ring_radius,
       Guiyom.Extent'min (ring_width, ring_height) / 2);
    ring_stroke := Guiyom.Extent'min
      (focus_width, Guiyom.Extent'min (ring_width, ring_height) / 2);

    Guiyom.Widget.Text_Field.Tester.capture_cursor_state_for_test
      (field.all,
       cursor_index,
       selection_anchor,
       cursor_offset,
       scroll_offset);
    origin_x := Guiyom.Coord(pad_x) - scroll_offset;

    Clair.Test.Assertions.assert_true
      (reporter,
       body_command.rrw = Guiyom.Coord(width) and then
       body_command.rrh = Guiyom.Coord(height) and then
       body_command.rr_radius = Guiyom.Coord(expected_radius) and then
       body_command.rr_border_color =
         (theme.palette.Border) and then
       body_command.rr_border_width = Guiyom.Coord(border_width),
       "Text Field body must use Theme border and clamped radius.");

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
       focus_command.rr_border_width = Guiyom.Coord(ring_stroke),
       "Text Field focus ring must stay outside the body border using the " &
       "Theme width and outward offset.");

    Clair.Test.Assertions.assert_true
      (reporter,
       clip_command.cx = Guiyom.Coord
         (Guiyom.Extent'min (pad_x, width)) and then
       clip_command.cw = Guiyom.Coord(expected_clip_width) and then
       paragraph_command.para_x = origin_x and then
       caret_command.rx_f = Float(origin_x) + Float(cursor_offset) and then
       caret_command.rw_f >= 1.0 and then
       cursor_index = selection_anchor,
       "Text, clip, and caret must share Theme padding.");

    Guiyom.Render_Commands.clear (batch);
    Guiyom.Widget.Text_Field.Tester.select_all_for_test (field.all);
    widget.all.draw (batch);
    paragraph_command := nth_draw_paragraph (batch, 1);
    selection_command := nth_float_rect (batch, 1);
    Guiyom.Widget.Text_Field.Tester.capture_cursor_state_for_test
      (field.all,
       cursor_index,
       selection_anchor,
       cursor_offset,
       scroll_offset);
    origin_x := Guiyom.Coord(pad_x) - scroll_offset;

    Clair.Test.Assertions.assert_true
      (reporter,
       cursor_index /= selection_anchor and then cursor_offset >= 0 and then
       paragraph_command.para_x = origin_x and then
       selection_command.rx_f = Float(origin_x),
       "Selection highlight and paragraph must share the text origin.");

    placeholder := Guiyom.Widget.Text_Field.create ("");
    placeholder.set_placeholder_text ("Placeholder");
    placeholder_widget := Guiyom.Widget.Widget_Access(placeholder);
    fixture.first_window.add_child (placeholder_widget);
    placeholder_widget.all.measure (unbounded_constraints);
    placeholder_widget.all.arrange ((0, 0, width, height));
    placeholder_widget.all.draw (placeholder_batch);
    Clair.Test.Assertions.assert_true
      (reporter, nth_round_rect (placeholder_batch, 1).rr_fill_color =
         theme.palette.view_background,
       "Unfocused Text_Field shares the same editable view background.");
    paragraph_command := nth_draw_paragraph (placeholder_batch, 1);

    Clair.Test.Assertions.assert_true
      (reporter,
       paragraph_command.para_x = Guiyom.Coord(pad_x) and then
       count_action (placeholder_batch, Guiyom.Render_Commands.Round_Rect) = 1 and then
       count_action
         (placeholder_batch, Guiyom.Render_Commands.Dashed_Round_Rect) = 0,
       "Placeholder origin must use Theme padding without a focus ring.");

    Guiyom.Render_Commands.clear (batch);
    widget.all.arrange ((0, 0, 1, 1));
    widget.all.draw (batch);
    body_command  := nth_round_rect (batch, 1);
    focus_command := nth_focus_round_rect (batch, 1);
    clip_command  := nth_clip_rect (batch, 1);

    Clair.Test.Assertions.assert_true
      (reporter,
       body_command.rrw >= 0 and then body_command.rrh >= 0 and then
       body_command.rr_radius <=
         Guiyom.Coord'min (body_command.rrw, body_command.rrh) / 2 and then
       focus_command.rrx = -Guiyom.Coord(focus_offset) and then
       focus_command.rry = -Guiyom.Coord(focus_offset) and then
       focus_command.rrw = Guiyom.Coord(1 + 2 * focus_offset) and then
       focus_command.rrh = Guiyom.Coord(1 + 2 * focus_offset) and then
       focus_command.rr_radius <=
         Guiyom.Coord'min (focus_command.rrw, focus_command.rrh) / 2 and then
       focus_command.rr_border_width <=
         Guiyom.Coord'min (focus_command.rrw, focus_command.rrh) / 2 and then
       clip_command.cx >= 0 and then clip_command.cw >= 0 and then
       clip_command.cx + clip_command.cw <= 1,
       "Tiny Text Field geometry must keep the focus ring externally " &
       "bounded and internally clamped.");

    Guiyom.Render_Commands.clear (batch);
    Guiyom.Render_Commands.clear (placeholder_batch);
    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      Guiyom.Render_Commands.clear (placeholder_batch);
      finalize (fixture);
      raise;
  end test_draw_origins_focus_and_tiny_geometry;

  procedure test_preedit_presentation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    batch : Guiyom.Render_Commands.Batch;
    snapshot : Guiyom.Text_Input.Snapshot;
    transaction : Guiyom.Text_Input.Transaction;
    text_status : Guiyom.Text_Input.Status;
    caret_command : Guiyom.Render_Commands.Command;
    float_rect_count : Natural := 0;
    underline_valid : Boolean := True;
    underline_right : Float := 0.0;
    caret_x : Float := 0.0;
    first_rect : Guiyom.Rect;
    changed_theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    focus_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
  begin
    initialize (fixture);

    field  := Guiyom.Widget.Text_Field.create ("");
    widget := Guiyom.Widget.Widget_Access(field);
    fixture.first_window.add_child (widget);
    widget.all.measure (unbounded_constraints);
    widget.all.arrange ((0, 0, 160, 32));
    field.on_focus_in (focus_event'access);
    Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);

    Guiyom.Widget.Text_Field.Tester.capture_native_text_snapshot_for_test
      (field.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied,
       "Focused Text Field must admit native preedit setup.");

    transaction.expected_revision             := snapshot.revision;
    transaction.activation_epoch              := snapshot.activation_epoch;
    transaction.selection                     := snapshot.selection;
    transaction.composition.active            := True;
    transaction.composition.replacement_range :=
      (snapshot.selection.focus_offset, snapshot.selection.focus_offset);
    transaction.composition.text :=
      Ada.Strings.Unbounded.to_unbounded_string ("xy");
    transaction.composition.selection :=
      (anchor_offset => 2, focus_offset => 2);
    transaction.composition.attributes.append
      (Guiyom.Text_Input.Presentation'
         (kind         => Guiyom.Text_Input.Underline,
          start_offset => 0,
          end_offset   => 2));

    Guiyom.Widget.Text_Field.Tester.apply_native_text_transaction_for_test
      (field.all, transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied,
       "Native preedit transaction must apply before drawing.");

    widget.all.draw (batch);
    float_rect_count := count_action (batch, Guiyom.Render_Commands.Rect_As_Float);

    if float_rect_count >= 2 then
      for ordinal in 1 .. float_rect_count - 1 loop
        declare
          underline_command : constant Guiyom.Render_Commands.Command :=
            nth_float_rect (batch, ordinal);
        begin
          underline_valid :=
            underline_valid and then
            underline_command.rw_f > 0.0 and then
            underline_command.rh_f >= 1.0;
          underline_right := Float'max
            (underline_right,
             underline_command.rx_f + underline_command.rw_f);
        end;
      end loop;

      caret_command := nth_float_rect (batch, float_rect_count);
      caret_x       := caret_command.rx_f;
    end if;

    Clair.Test.Assertions.assert_true
      (reporter,
       float_rect_count >= 2 and then
       underline_valid and then
       caret_x >= underline_right,
       "Preedit must draw one or more underline boxes and place its caret " &
       "at their logical end; rects=" & Natural'image (float_rect_count) &
       ", underline_right=" & Float'image (underline_right) &
       ", caret_x=" & Float'image (caret_x) & ".");

    field.capture_text_snapshot (snapshot, text_status);
    first_rect := snapshot.caret.rectangle;
    Clair.Test.Assertions.assert_true
      (reporter, snapshot.caret.available and then
       abs (Float (first_rect.x) - caret_x) <= 1.0,
       "Native candidate and painted composition caret must agree.");
    widget.all.arrange ((21, 37, 160, 32));
    field.capture_text_snapshot (snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, snapshot.caret.available and then
       snapshot.caret.rectangle.x = first_rect.x + 21 and then
       snapshot.caret.rectangle.y = first_rect.y + 37,
       "Native geometry must reflect current placement without text mutation.");
    changed_theme.metrics.control_padding_horizontal :=
      changed_theme.metrics.control_padding_horizontal + 5;
    fixture.first_window.set_theme (changed_theme);
    field.capture_text_snapshot (snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, not snapshot.caret.available,
       "A new Theme must not expose geometry from the old layout.");
    widget.all.arrange ((21, 37, 160, 32));
    field.capture_text_snapshot (snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, snapshot.caret.available and then
       snapshot.caret.rectangle.x = first_rect.x + 26,
       "Ordinary layout must refresh geometry under the current Theme.");

    Guiyom.Render_Commands.clear (batch);
    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      raise;
  end test_preedit_presentation;

  procedure test_scroll_pointer_and_window_metrics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    scroll_field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    pointer_field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    first_field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    second_field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    detached_field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    scroll_widget : Guiyom.Widget.Widget_Access := null;
    pointer_widget : Guiyom.Widget.Widget_Access := null;
    first_widget : Guiyom.Widget.Widget_Access := null;
    second_widget : Guiyom.Widget.Widget_Access := null;
    detached_widget : Guiyom.Widget.Widget_Access := null;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    pointer_theme : Guiyom.Theme.Definition;
    first_theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    second_theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    default_theme : constant Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    cursor_index : Natural;
    selection_anchor : Natural;
    cursor_offset : Guiyom.Coord;
    scroll_offset : Guiyom.Coord;
    pad_x : Guiyom.Extent;
    margin : Guiyom.Extent;
    visible_width : Guiyom.Extent;
    visible_without_margin : Guiyom.Extent;
    expected_scroll : Guiyom.Extent;
    first_size : Guiyom.Size;
    second_size : Guiyom.Size;
    detached_size : Guiyom.Size;
    attached_size : Guiyom.Size;
    detached_padding : Guiyom.Extent;
    attached_padding : Guiyom.Extent;
    first_batch : Guiyom.Render_Commands.Batch;
    second_batch : Guiyom.Render_Commands.Batch;
    first_paragraph : Guiyom.Render_Commands.Command;
    second_paragraph : Guiyom.Render_Commands.Command;
    pointer_event : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       button => (x => 0, y => 10, which => Guiyom.Events.Left, others => <>),
       others => <>);
    scroll_width : constant Guiyom.Extent := 240;
  begin
    initialize (fixture, second_window => True);

    detached_field := Guiyom.Widget.Text_Field.create
      ("Detached metrics",
       Guiyom.Session.Widget_Bridge.get_text_layout_factory (fixture.session));
    detached_widget := Guiyom.Widget.Widget_Access(detached_field);
    detached_widget.all.measure (unbounded_constraints);
    detached_size    := detached_widget.all.get_measure_result.preferred;
    detached_padding := physical
      (detached_widget, default_theme.metrics.control_padding_vertical);
    Clair.Test.Assertions.assert_true
      (reporter,
       detached_size.width = physical (detached_widget, 160),
       "Detached Text Field preferred width must remain 160.");

    theme.metrics.control_padding_horizontal := 20;
    fixture.first_window.set_theme (theme);
    scroll_field := Guiyom.Widget.Text_Field.create
      ("WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW");
    scroll_widget := Guiyom.Widget.Widget_Access(scroll_field);
    fixture.first_window.add_child (scroll_widget);
    scroll_widget.all.measure (unbounded_constraints);
    scroll_widget.all.arrange
      ((0,
        0,
        scroll_width,
        scroll_widget.all.get_measure_result.preferred.height));

    Guiyom.Widget.Text_Field.Tester.capture_cursor_state_for_test
      (scroll_field.all,
       cursor_index,
       selection_anchor,
       cursor_offset,
       scroll_offset);
    pad_x := physical (scroll_widget,
                       theme.metrics.control_padding_horizontal);
    margin        := physical (scroll_widget, 2);
    visible_width := scroll_width -
      Guiyom.Extent'min (scroll_width, 2 * pad_x);
    margin                 := Guiyom.Extent'min (margin, visible_width / 2);
    visible_without_margin := visible_width - margin;
    expected_scroll        :=
      (if cursor_offset > Guiyom.Coord(visible_without_margin)
       then Guiyom.Extent(cursor_offset) - visible_without_margin
       else 0);

    Clair.Test.Assertions.assert_true
      (reporter,
       cursor_index = selection_anchor and then
       scroll_offset = Guiyom.Coord(expected_scroll) and then
       scroll_offset > 0,
       "Scrolling must exclude Theme padding and retain margin 2.");

    pointer_theme                                    := theme;
    pointer_theme.metrics.control_padding_horizontal := 80;
    fixture.first_window.set_theme (pointer_theme);
    pointer_field  := Guiyom.Widget.Text_Field.create ("abcdef");
    pointer_widget := Guiyom.Widget.Widget_Access(pointer_field);
    fixture.first_window.add_child (pointer_widget);
    pointer_widget.all.measure (unbounded_constraints);
    pointer_widget.all.arrange
      ((0,
        0,
        1_000,
        pointer_widget.all.get_measure_result.preferred.height));
    pad_x := physical
      (pointer_widget, pointer_theme.metrics.control_padding_horizontal);
    pointer_event.button.x := Guiyom.Coord(pad_x);
    pointer_field.on_button_press (pointer_event'access);
    Guiyom.Widget.Text_Field.Tester.capture_cursor_state_for_test
      (pointer_field.all,
       cursor_index,
       selection_anchor,
       cursor_offset,
       scroll_offset);

    Clair.Test.Assertions.assert_true
      (reporter,
       cursor_index = 0 and then selection_anchor = 0 and then
       cursor_offset >= 0 and then scroll_offset = 0,
       "Pointer hit testing must subtract the Theme text padding.");

    pointer_widget.all.arrange
      ((0,
        0,
        1,
        pointer_widget.all.get_measure_result.preferred.height));
    Guiyom.Widget.Text_Field.Tester.capture_cursor_state_for_test
      (pointer_field.all,
       cursor_index,
       selection_anchor,
       cursor_offset,
       scroll_offset);
    Clair.Test.Assertions.assert_true
      (reporter,
       cursor_index = selection_anchor and then cursor_offset >= 0 and then
       scroll_offset = 0,
       "Padding wider than the control must reset scrolling safely.");

    first_theme.metrics.control_padding_horizontal  := 2;
    first_theme.metrics.control_padding_vertical    := 12;
    second_theme.metrics.control_padding_horizontal := 21;
    second_theme.metrics.control_padding_vertical   := 18;
    fixture.first_window.set_theme (first_theme);
    fixture.second_window.set_theme (second_theme);

    fixture.first_window.add_child (detached_widget);
    detached_widget.all.measure (unbounded_constraints);
    attached_size    := detached_widget.all.get_measure_result.preferred;
    attached_padding := physical
      (detached_widget, first_theme.metrics.control_padding_vertical);

    Clair.Test.Assertions.assert_true
      (reporter,
       detached_size.height - 2 * detached_padding =
         attached_size.height - 2 * attached_padding,
       "An unattached Text Field must use default Theme Metrics.");

    first_field   := Guiyom.Widget.Text_Field.create ("Same text");
    second_field  := Guiyom.Widget.Text_Field.create ("Same text");
    first_widget  := Guiyom.Widget.Widget_Access(first_field);
    second_widget := Guiyom.Widget.Widget_Access(second_field);
    fixture.first_window.add_child (first_widget);
    fixture.second_window.add_child (second_widget);
    first_widget.all.measure (unbounded_constraints);
    second_widget.all.measure (unbounded_constraints);
    first_size  := first_widget.all.get_measure_result.preferred;
    second_size := second_widget.all.get_measure_result.preferred;
    first_widget.all.arrange ((0, 0, 400, first_size.height));
    second_widget.all.arrange ((0, 0, 400, second_size.height));
    first_widget.all.draw (first_batch);
    second_widget.all.draw (second_batch);
    first_paragraph  := nth_draw_paragraph (first_batch, 1);
    second_paragraph := nth_draw_paragraph (second_batch, 1);

    Clair.Test.Assertions.assert_true
      (reporter,
       first_size.width = second_size.width and then
       first_size.height /= second_size.height and then
       first_paragraph.para_x = Guiyom.Coord
         (physical
            (first_widget,
             first_theme.metrics.control_padding_horizontal)) and then
       second_paragraph.para_x = Guiyom.Coord
         (physical
            (second_widget,
             second_theme.metrics.control_padding_horizontal)) and then
       first_paragraph.para_x /= second_paragraph.para_x,
       "Text Fields in separate Windows must observe independent Metrics.");

    Guiyom.Render_Commands.clear (first_batch);
    Guiyom.Render_Commands.clear (second_batch);
    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (first_batch);
      Guiyom.Render_Commands.clear (second_batch);
      if detached_widget /= null and then
         detached_widget.all.get_parent = null
      then
        Guiyom.Widget.destroy (detached_widget);
      end if;
      finalize (fixture);
      raise;
  end test_scroll_pointer_and_window_metrics;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Text Field Measure, invalidation, and layout identity",
       test_measure_invalidation_and_layout_identity'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Text Field draw origins, focus, and tiny geometry",
       test_draw_origins_focus_and_tiny_geometry'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Text Field preedit presentation",
       test_preedit_presentation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Text Field scroll, pointer, and Window Metrics",
       test_scroll_pointer_and_window_metrics'access);
  end run;

end Tests.Theme_Text_Field_Metrics;

-- ============================================================================
-- tests-theme_menu_metrics.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Fonts;
with Ada.Exceptions;
with Guiyom.Render_Commands;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Menus;
with Guiyom.Session;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Theme;
with Guiyom.Theme.Guiyom;
with Guiyom.Widget.Tester;
with Guiyom.Widget;
with Guiyom.Widget.Label;
with Guiyom.Widget.Label.Tester;
with Guiyom.Widget.Menu_Bar;
with Guiyom.Widget.Menu_Item_View;
with Guiyom.Widget.Menu_Item_View.Planning;
with Guiyom.Widget.Menu_Bar.Planning;
with Guiyom.Widget.Layout.Box.Planning;
with Guiyom.Widget.Menu_Metrics_Tester;
with Guiyom.Widget.Menu_View;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;

package body Tests.Theme_Menu_Metrics is

  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Coord;
  use type Guiyom.Menus.Menu_Model_Access;
  use type Guiyom.Size;
  use type Guiyom.Rect;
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
                               title               => "Menu first");

    if second_window then
      fixture.second_window := Guiyom.Widget.Window.create
                                 (context             => fixture.session'unchecked_access,
                                  initial_client_size =>
                                    (width  => Guiyom.Extent(640),
                                     height => Guiyom.Extent(480)),
                                  title               => "Menu second");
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
     value  : Guiyom.Extent)
  return Guiyom.Extent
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

  function direct_child
    (parent : Guiyom.Widget.Widget_Access;
     index  : Positive) return Guiyom.Widget.Widget_Access is
  begin
    return Guiyom.Widget.Menu_Metrics_Tester.direct_child_for_test
      (parent.all, index);
  end direct_child;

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

    raise Program_Error with "missing expected Rect command";
  end nth_rect;

  function nth_inset_border
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive)
  return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Inset_Rect_Border then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;

    raise Program_Error with "missing expected Rect command";
  end nth_inset_border;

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


  function command_count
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
  end command_count;



  procedure test_menu_item_metrics_and_state
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    item : Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    label_widget : Guiyom.Widget.Widget_Access := null;
    label : Guiyom.Widget.Label.Label_Access := null;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    changed : Guiyom.Theme.Definition;
    palette : Guiyom.Theme.Definition;
    first_result : Guiyom.Measure_Result;
    changed_result : Guiyom.Measure_Result;
    palette_result : Guiyom.Measure_Result;
    label_result : Guiyom.Measure_Result;
    label_geometry : Guiyom.Rect;
    pad_x : Guiyom.Extent;
    pad_y : Guiyom.Extent;
    expected_width : Guiyom.Extent;
    expected_height : Guiyom.Extent;
    cache_valid_before : Boolean;
    cache_valid_after : Boolean;
    revision_before : Guiyom.Theme.Revision;
    revision_after : Guiyom.Theme.Revision;
    color_before : Guiyom.Color_RGBA;
    color_after : Guiyom.Color_RGBA;
    font_before : Guiyom.Fonts.Description;
    font_after : Guiyom.Fonts.Description;
    layout_ready_before : Boolean;
    layout_ready_after : Boolean;
    batch : Guiyom.Render_Commands.Batch;
    command : Guiyom.Render_Commands.Command;
    width : Guiyom.Extent;
    height : Guiyom.Extent;
    width_inset : Guiyom.Extent;
    hover_width : Guiyom.Extent;
    hover_x : Guiyom.Extent;
    vertical_inset : Guiyom.Extent;
    state_height : Guiyom.Extent;
    radius : Guiyom.Extent;
    enter_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Enter, others => <>);
    leave_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Leave, others => <>);
    press_event : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release_event : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Release,
       button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
       others => <>);
  begin
    initialize (fixture);

    theme.metrics.control_padding_horizontal := 3;
    theme.metrics.control_padding_vertical   := 20;
    theme.metrics.control_corner_radius      := 20;
    fixture.first_window.set_theme (theme);

    item   := Guiyom.Widget.Menu_Item_View.create ("Menu metrics");
    widget := Guiyom.Widget.Widget_Access(item);
    fixture.first_window.add_child (widget);
    measure_and_arrange (widget);
    first_result := widget.all.get_measure_result;

    label_widget    := direct_child (widget, 1);
    label           := Guiyom.Widget.Label.Label_Access(label_widget);
    label_result    := label_widget.all.get_measure_result;
    label_geometry  := label_widget.all.get_geometry;
    pad_x           :=
      physical (widget, theme.metrics.control_padding_horizontal);
    pad_y           :=
      physical (widget, theme.metrics.control_padding_vertical);
    expected_width  := label_result.preferred.width + (2 * pad_x);
    expected_height := Guiyom.Extent'max
      (physical (widget, 32), label_result.preferred.height + (2 * pad_y));

    Clair.Test.Assertions.assert_true
      (reporter,
       first_result.preferred.width = expected_width and then
       first_result.preferred.height = expected_height and then
       label_geometry.x = Guiyom.Coord(pad_x) and then
       label_geometry.y = Guiyom.Coord
         ((expected_height - label_result.preferred.height) / 2),
       "Menu Item Measure and Arrange must use the same Theme padding.");

    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (label.all, cache_valid_before, revision_before);
    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (label.all,
       color_before,
       font_before,
       layout_ready_before);

    changed                                    := theme;
    changed.metrics.control_padding_horizontal := 7;
    changed.metrics.control_padding_vertical   := 24;
    changed.metrics.control_corner_radius      := 9;
    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window) and then
       Guiyom.Widget.Window.Tester.is_paint_pending
         (fixture.first_window),
       "Menu Metrics changes must schedule layout and paint.");

    measure_and_arrange (widget);
    changed_result  := widget.all.get_measure_result;
    label_result    := label_widget.all.get_measure_result;
    label_geometry  := label_widget.all.get_geometry;
    pad_x           :=
      physical (widget, changed.metrics.control_padding_horizontal);
    pad_y           :=
      physical (widget, changed.metrics.control_padding_vertical);
    expected_width  := label_result.preferred.width + (2 * pad_x);
    expected_height := Guiyom.Extent'max
      (physical (widget, 32), label_result.preferred.height + (2 * pad_y));

    Clair.Test.Assertions.assert_true
      (reporter,
       changed_result.preferred.width = expected_width and then
       changed_result.preferred.height = expected_height and then
       label_geometry.x = Guiyom.Coord(pad_x),
       "Changed Menu Item Metrics must remain coherent across layout.");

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
       "Menu Metrics must preserve the Label Typography cache contract.");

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
       "A Palette-only Menu change must schedule paint only.");
    widget.all.measure (unbounded_constraints);
    palette_result := widget.all.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       palette_result.preferred = changed_result.preferred,
       "A Palette-only Menu change must preserve measurement.");

    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (palette);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window) and then
       not Guiyom.Widget.Window.Tester.is_paint_pending
         (fixture.first_window),
       "Setting an equal Menu Theme must schedule no additional work.");

    item.all.dispatch_event (Guiyom.Events.Mouse_Enter, enter_event'access);
    widget.all.draw (batch);
    command     := nth_round_rect (batch, 1);
    width       := Guiyom.Extent(widget.all.get_width);
    height      := Guiyom.Extent(widget.all.get_height);
    width_inset := Guiyom.Extent'min (physical (widget, 8), width);
    hover_width := width - width_inset;
    hover_x     :=
      Guiyom.Extent'min (physical (widget, 4), width - hover_width);
    vertical_inset := Guiyom.Extent'min
      (physical (widget, 2), (height - 1) / 2);
    state_height := height - (2 * vertical_inset);
    radius      := Guiyom.Extent'min
      (physical (widget, palette.metrics.control_corner_radius),
       Guiyom.Extent'min (hover_width, state_height) / 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       item.is_hovered and then
       command.rrx = Guiyom.Coord(hover_x) and then
       command.rry = Guiyom.Coord(vertical_inset) and then
       command.rrw = Guiyom.Coord(hover_width) and then
       command.rrh = Guiyom.Coord(state_height) and then
       command.rry + command.rrh <= Guiyom.Coord(height) and then
       command.rr_radius = Guiyom.Coord(radius) and then
       command.rr_fill_color =
         palette.palette.item_bg(Guiyom.Theme.Hovered),
       "Menu Item hover must keep the full interaction row while using a " &
       "distinct neutral fill between Normal and Pressed.");
    Guiyom.Render_Commands.clear (batch);

    item.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press_event'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       item.is_pressed,
       "Menu Item press state must remain operational.");
    widget.all.draw (batch);
    command := nth_round_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       command.rr_fill_color =
         (palette.palette.item_bg(Guiyom.Theme.Pressed)),
       "Pressed Menu Item drawing must keep its existing Palette state.");
    Guiyom.Render_Commands.clear (batch);

    item.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release_event'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       not item.is_pressed and then item.is_hovered,
       "Menu Item release must clear pressed state without losing hover.");

    Guiyom.Widget.Menu_Item_View.set_open_state (item.all, True);
    item.all.dispatch_event (Guiyom.Events.Mouse_Leave, leave_event'access);
    widget.all.draw (batch);
    command := nth_round_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       not item.is_hovered and then
       not item.is_pressed and then
       command.rr_fill_color =
         palette.palette.item_bg(Guiyom.Theme.Pressed),
       "An open Menu_Bar header must retain its Pressed-role state fill after pointer hover leaves the header.");
    Guiyom.Render_Commands.clear (batch);

    Guiyom.Widget.Menu_Item_View.set_open_state (item.all, False);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       command_count (batch, Guiyom.Render_Commands.Round_Rect) = 0,
       "Clearing Menu_Bar open state must return an unhovered header to the flat menu surface.");
    Guiyom.Render_Commands.clear (batch);

    item.set_enabled (False);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       not item.is_enabled and then item.is_hit_test_enabled and then
       command_count (batch, Guiyom.Render_Commands.Round_Rect) = 0 and then
       command_count (batch, Guiyom.Render_Commands.Rect) = 0,
       "Disabled Menu text uses paired foreground without a masking surface.");
    Guiyom.Render_Commands.clear (batch);

    item.set_enabled (True);
    item.all.dispatch_event (Guiyom.Events.Mouse_Enter, enter_event'access);
    widget.all.arrange ((x => 0, y => 0, width => 1, height => 1));
    widget.all.draw (batch);
    command := nth_round_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       command.rrx >= 0 and then
       command.rry >= 0 and then
       command.rrw >= 0 and then
       command.rrh >= 0 and then
       command.rrx + command.rrw <= 1 and then
       command.rr_radius <=
         Guiyom.Coord'min (command.rrw, command.rrh) / 2,
       "A tiny Menu Item must not emit negative or oversized geometry.");

    Guiyom.Render_Commands.clear (batch);
    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      raise;
  end test_menu_item_metrics_and_state;

  procedure test_menu_container_metrics_and_policies
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    bar_model : Guiyom.Menus.Menu_Model_Access := null;
    first_submenu : Guiyom.Menus.Menu_Model_Access := null;
    second_submenu : Guiyom.Menus.Menu_Model_Access := null;
    view_model : Guiyom.Menus.Menu_Model_Access := null;
    bar : Guiyom.Widget.Menu_Bar.Menu_Bar_Access := null;
    view : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    bar_widget : Guiyom.Widget.Widget_Access := null;
    view_widget : Guiyom.Widget.Widget_Access := null;
    row_widget : Guiyom.Widget.Widget_Access := null;
    col_widget : Guiyom.Widget.Widget_Access := null;
    row_first : Guiyom.Widget.Widget_Access := null;
    row_second : Guiyom.Widget.Widget_Access := null;
    col_first : Guiyom.Widget.Widget_Access := null;
    col_second : Guiyom.Widget.Widget_Access := null;
    bar_result : Guiyom.Measure_Result;
    row_result : Guiyom.Measure_Result;
    col_result : Guiyom.Measure_Result;
    row_first_result : Guiyom.Measure_Result;
    row_second_result : Guiyom.Measure_Result;
    col_first_result : Guiyom.Measure_Result;
    col_second_result : Guiyom.Measure_Result;
    view_result : Guiyom.Measure_Result;
    row_geometry : Guiyom.Rect;
    col_geometry : Guiyom.Rect;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    outer_pad : Guiyom.Extent;
    outer_inset : Guiyom.Extent;
    bar_border : Guiyom.Extent;
    bar_batch : Guiyom.Render_Commands.Batch;
    view_batch : Guiyom.Render_Commands.Batch;
    bar_command : Guiyom.Render_Commands.Command;
    view_command : Guiyom.Render_Commands.Command;
    expected_radius : Guiyom.Extent;

    procedure destroy_models is
    begin
      if bar_model /= null then
        Guiyom.Menus.destroy (bar_model);
        first_submenu  := null;
        second_submenu := null;
      else
        if first_submenu /= null then
          Guiyom.Menus.destroy (first_submenu);
        end if;
        if second_submenu /= null then
          Guiyom.Menus.destroy (second_submenu);
        end if;
      end if;

      if view_model /= null then
        Guiyom.Menus.destroy (view_model);
      end if;
    end destroy_models;
  begin
    first_submenu  := Guiyom.Menus.create;
    second_submenu := Guiyom.Menus.create;
    bar_model      := Guiyom.Menus.create;
    Guiyom.Menus.append_submenu (bar_model.all, "First", first_submenu);
    Guiyom.Menus.append_submenu (bar_model.all, "Second", second_submenu);

    view_model := Guiyom.Menus.create;
    Guiyom.Menus.append_item (view_model.all, "First", null);
    Guiyom.Menus.append_item (view_model.all, "Second", null);

    initialize (fixture);
    theme.metrics.control_padding_horizontal := 4;
    theme.metrics.control_padding_vertical   := 3;
    theme.metrics.control_border_width       := 3;
    theme.metrics.control_corner_radius      := 50;
    fixture.first_window.set_theme (theme);

    bar         := Guiyom.Widget.Menu_Bar.create (bar_model);
    view        := Guiyom.Widget.Menu_View.create (view_model);
    bar_widget  := Guiyom.Widget.Widget_Access(bar);
    view_widget := Guiyom.Widget.Widget_Access(view);
    fixture.first_window.add_child (bar_widget);
    fixture.first_window.add_child (view_widget);
    measure_and_arrange (bar_widget);
    measure_and_arrange (view_widget);

    row_widget        := direct_child (bar_widget, 1);
    col_widget        := direct_child (view_widget, 1);
    row_first         := direct_child (row_widget, 1);
    row_second        := direct_child (row_widget, 2);
    col_first         := direct_child (col_widget, 1);
    col_second        := direct_child (col_widget, 2);
    bar_result        := bar_widget.all.get_measure_result;
    row_result        := row_widget.all.get_measure_result;
    col_result        := col_widget.all.get_measure_result;
    row_first_result  := row_first.all.get_measure_result;
    row_second_result := row_second.all.get_measure_result;
    col_first_result  := col_first.all.get_measure_result;
    col_second_result := col_second.all.get_measure_result;
    view_result       := view_widget.all.get_measure_result;
    row_geometry      := row_widget.all.get_geometry;
    col_geometry      := col_widget.all.get_geometry;
    bar_border        := physical
      (bar_widget,
       Guiyom.Extent'min (theme.metrics.control_border_width, 1));
    outer_pad         := physical (view_widget, 4);
    outer_inset       := 2 * outer_pad;

    Clair.Test.Assertions.assert_true
      (reporter,
       row_result.preferred.width =
         row_first_result.preferred.width +
         row_second_result.preferred.width and then
       row_result.preferred.height = Guiyom.Extent'max
         (row_first_result.preferred.height,
          row_second_result.preferred.height) and then
       bar_result.preferred.height =
         row_result.preferred.height + (2 * bar_border) and then
       row_geometry.x = Guiyom.Coord(bar_border) and then
       row_geometry.y = Guiyom.Coord(bar_border) and then
       row_geometry.width =
         Guiyom.Coord(bar_result.preferred.width - (2 * bar_border)) and then
       row_geometry.height = Guiyom.Coord(row_result.preferred.height),
       "Menu Bar must reserve its border outside contiguous menu item state fill.");
    Clair.Test.Assertions.assert_true
      (reporter,
       col_result.preferred.height =
         col_first_result.preferred.height +
         col_second_result.preferred.height and then
       col_first_result.preferred.height >= physical (col_first, 32) and then
       col_second_result.preferred.height >= physical (col_second, 32),
       "Menu View must use contiguous rows and preserve item minimum height 32.");
    Clair.Test.Assertions.assert_true
      (reporter,
       view_result.preferred.width =
         col_result.preferred.width + outer_inset and then
       view_result.preferred.height =
         col_result.preferred.height + outer_inset and then
       col_geometry.x = Guiyom.Coord(outer_pad) and then
       col_geometry.y = Guiyom.Coord(outer_pad) and then
       col_geometry.width =
         Guiyom.Coord(view_result.preferred.width - outer_inset) and then
       col_geometry.height =
         Guiyom.Coord(view_result.preferred.height - outer_inset),
       "Menu View must preserve its fixed outer panel padding.");

    bar_widget.all.draw (bar_batch);
    view_widget.all.draw (view_batch);
    bar_command     := nth_inset_border (bar_batch, 1);
    view_command    := nth_round_rect (view_batch, 1);
    expected_radius := Guiyom.Extent'min
      (physical (view_widget, theme.metrics.control_corner_radius),
       Guiyom.Extent'min
         (Guiyom.Extent(view_widget.all.get_width),
          Guiyom.Extent(view_widget.all.get_height)) / 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       bar_command.border_width = Guiyom.Coord
         (physical
            (bar_widget,
             Guiyom.Extent'min
               (theme.metrics.control_border_width, 1))) and then
       bar_command.border_color =
         (theme.palette.border),
       "Menu Bar must use the shared Theme border color and a one-pixel cap.");
    Clair.Test.Assertions.assert_true
      (reporter,
       view_command.rr_border_width = Guiyom.Coord
         (physical
            (view_widget,
             Guiyom.Extent'min
               (theme.metrics.control_border_width, 1))) and then
       view_command.rr_border_color =
         (theme.palette.border) and then
       view_command.rr_radius = Guiyom.Coord(expected_radius),
       "Menu View must share the Theme border color, cap it at one logical " &
       "pixel, and use clamped Theme radius.");
    Guiyom.Render_Commands.clear (bar_batch);
    Guiyom.Render_Commands.clear (view_batch);

    view_widget.all.arrange ((x => 0, y => 0, width => 1, height => 1));
    view_widget.all.draw (view_batch);
    view_command := nth_round_rect (view_batch, 1);
    col_geometry := col_widget.all.get_geometry;
    Clair.Test.Assertions.assert_true
      (reporter,
       view_command.rrw = 1 and then view_command.rrh = 1 and then
       view_command.rr_radius <=
         Guiyom.Coord'min (view_command.rrw, view_command.rrh) / 2 and then
       col_geometry.x >= 0 and then col_geometry.x <= 1 and then
       col_geometry.y >= 0 and then col_geometry.y <= 1 and then
       col_geometry.width >= 0 and then col_geometry.height >= 0,
       "A tiny Menu View must clamp radius and outer padding geometry.");

    Guiyom.Render_Commands.clear (view_batch);
    finalize (fixture);
    destroy_models;
  exception
    when others =>
      Guiyom.Render_Commands.clear (bar_batch);
      Guiyom.Render_Commands.clear (view_batch);
      finalize (fixture);
      destroy_models;
      raise;
  end test_menu_container_metrics_and_policies;

  procedure test_menu_separator_metrics_and_rendering
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture   : Test_Fixture;
    model     : Guiyom.Menus.Menu_Model_Access := null;
    view      : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    view_widget : Guiyom.Widget.Widget_Access := null;
    column    : Guiyom.Widget.Widget_Access := null;
    separator : Guiyom.Widget.Widget_Access := null;
    result    : Guiyom.Measure_Result;
    geometry  : Guiyom.Rect;
    batch     : Guiyom.Render_Commands.Batch;
    command   : Guiyom.Render_Commands.Command;
    inset     : Guiyom.Extent;
    line_height : Guiyom.Extent;
  begin
    model := Guiyom.Menus.create;
    Guiyom.Menus.append_item (model.all, "First", null);
    Guiyom.Menus.append_separator (model.all);
    Guiyom.Menus.append_item (model.all, "Second", null);

    initialize (fixture);
    view := Guiyom.Widget.Menu_View.create (model);
    view_widget := Guiyom.Widget.Widget_Access(view);
    fixture.first_window.add_child (view_widget);
    measure_and_arrange (view_widget);

    column    := direct_child (view_widget, 1);
    separator := direct_child (column, 2);
    result    := separator.all.get_measure_result;
    geometry  := separator.all.get_geometry;
    inset     := physical (separator, 4);
    line_height := physical (separator, 1);

    separator.all.draw (batch);
    command := nth_rect (batch, 1);

    Clair.Test.Assertions.assert_true
      (reporter,
       result.minimum.height = physical (separator, 9) and then
       result.preferred.height = physical (separator, 9) and then
       geometry.width > Guiyom.Coord(inset * 2) and then
       command.rx = Guiyom.Coord(inset) and then
       command.rw = geometry.width - Guiyom.Coord(inset * 2) and then
       command.rh = Guiyom.Coord(line_height) and then
       command.ry = (geometry.height - Guiyom.Coord(line_height)) / 2 and then
       command.r_fill_color =
         (Guiyom.Theme.default_definition.palette.divider) and then
       command.r_fill_color /=
         (Guiyom.Theme.default_definition.palette.border),
       "Menu separator must reserve bounded height and draw one inset Theme divider line.");

    Guiyom.Render_Commands.clear (batch);
    finalize (fixture);
    Guiyom.Menus.destroy (model);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      Guiyom.Menus.destroy (model);
      raise;
  end test_menu_separator_metrics_and_rendering;

  procedure test_window_binding_and_detached_defaults
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    first_item : Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access := null;
    second_item : Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access := null;
    detached_item : Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access := null;
    first_widget : Guiyom.Widget.Widget_Access := null;
    second_widget : Guiyom.Widget.Widget_Access := null;
    detached_widget : Guiyom.Widget.Widget_Access := null;
    first_label : Guiyom.Widget.Widget_Access := null;
    second_label : Guiyom.Widget.Widget_Access := null;
    detached_label : Guiyom.Widget.Widget_Access := null;
    first_theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    second_theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    first_size : Guiyom.Size;
    second_size : Guiyom.Size;
    detached_size : Guiyom.Size;
    detached_label_result : Guiyom.Measure_Result;
    default_pad_x : Guiyom.Extent;
    default_pad_y : Guiyom.Extent;
    expected_detached_height : Guiyom.Extent;
  begin
    initialize (fixture, second_window => True);
    first_theme.metrics.control_padding_horizontal  := 2;
    first_theme.metrics.control_padding_vertical    := 18;
    second_theme.metrics.control_padding_horizontal := 9;
    second_theme.metrics.control_padding_vertical   := 25;
    fixture.first_window.set_theme (first_theme);
    fixture.second_window.set_theme (second_theme);

    first_item    := Guiyom.Widget.Menu_Item_View.create ("Same item");
    second_item   := Guiyom.Widget.Menu_Item_View.create ("Same item");
    first_widget  := Guiyom.Widget.Widget_Access(first_item);
    second_widget := Guiyom.Widget.Widget_Access(second_item);
    fixture.first_window.add_child (first_widget);
    fixture.second_window.add_child (second_widget);
    measure_and_arrange (first_widget);
    measure_and_arrange (second_widget);
    first_label  := direct_child (first_widget, 1);
    second_label := direct_child (second_widget, 1);
    first_size   := first_widget.all.get_measure_result.preferred;
    second_size  := second_widget.all.get_measure_result.preferred;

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
       first_size /= second_size,
       "Menus in different Windows must observe independent Theme Metrics.");

    detached_item   := Guiyom.Widget.Menu_Item_View.create ("Detached");
    detached_widget := Guiyom.Widget.Widget_Access(detached_item);
    measure_and_arrange (detached_widget);
    detached_label        := direct_child (detached_widget, 1);
    detached_size         := detached_widget.all.get_measure_result.preferred;
    detached_label_result := detached_label.all.get_measure_result;
    default_pad_x         := physical
      (detached_widget,
       Guiyom.Theme.default_definition.metrics.control_padding_horizontal);
    default_pad_y := physical
      (detached_widget,
       Guiyom.Theme.default_definition.metrics.control_padding_vertical);
    expected_detached_height := Guiyom.Extent'max
      (physical (detached_widget, 32),
       detached_label_result.preferred.height + (2 * default_pad_y));

    Clair.Test.Assertions.assert_true
      (reporter,
       detached_label.all.get_geometry.x = Guiyom.Coord(default_pad_x) and then
       detached_size.width =
         detached_label_result.preferred.width + (2 * default_pad_x) and then
       detached_size.height = expected_detached_height,
       "An unattached Menu Item must use canonical default Theme Metrics.");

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

  procedure test_menu_keyboard_focus_cue
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : Guiyom.Widget.Widget_Access := null;
    item : Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access;
    widget : Guiyom.Widget.Widget_Access;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.light;
    batch : Guiyom.Render_Commands.Batch;
    geometry : Guiyom.Rect := (0, 0, 100, 32);
    scale_values : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    scales : constant array (1 .. 5) of Guiyom.Rational_Scale :=
      [(1, 1), (5, 4), (3, 2), (7, 4), (2, 1)];
    widths : constant array (1 .. 5) of Guiyom.Extent :=
      [0, 1, 2, 7, Guiyom.Extent'Last];
    sizes : constant array (1 .. 4) of Guiyom.Rect :=
      [(0, 0, 0, 0), (0, 0, 8, 4), (0, 0, 17, 9), (0, 0, 100, 32)];
    procedure check
      (expected : Natural;
       exact : Boolean := False)
    is
      count : Natural := 0;
    begin
      Guiyom.Render_Commands.clear (batch);
      widget.draw (batch);
      for command of batch.commands loop
        if command.action in Guiyom.Render_Commands.Round_Rect |
                           Guiyom.Render_Commands.Inset_Round_Rect and then
           command.rr_fill_color = Guiyom.COLOR_TRANSPARENT and then
           command.rr_border_color = definition.palette.focus_ring and then
           command.rr_border_width > 0
        then
          count := count + 1;
          Clair.Test.Assertions.assert_true
            (reporter, command.rrw > 0 and then command.rrh > 0 and then
             2 * command.rrx >= command.rr_border_width and then
             2 * command.rry >= command.rr_border_width and then
             2 * (command.rrx + command.rrw) + command.rr_border_width <=
               2 * geometry.width and then
             2 * (command.rry + command.rrh) + command.rr_border_width <=
               2 * geometry.height,
             "Menu keyboard cue must remain wholly inside its row allocation.");
          if exact then
            Clair.Test.Assertions.assert_true
              (reporter, command.rrx = 5 and then command.rry = 3 and then
               command.rrw = 90 and then command.rrh = 26 and then
               command.rr_radius = 7 and then command.rr_border_width = 2,
               "Menu cue must follow the existing rounded state contour.");
          end if;
        end if;
      end loop;
      Clair.Test.Assertions.assert_equal_natural
        (reporter, count, expected,
         "Menu keyboard focus must have exactly the admitted visible cue.");
    end check;
  begin
    definition.metrics.control_corner_radius := 8;
    definition.metrics.focus_ring_width := 2;
    root := Guiyom.Widget.Tester.create_root_endpoint_probe
      (theme => definition);
    item := Guiyom.Widget.Menu_Item_View.create ("");
    widget := Guiyom.Widget.Widget_Access(item);
    root.add_child (widget);
    widget.arrange (geometry);
    check (0);
    Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, widget);
    check (1, exact => True);
    item.set_open_state (True);
    check (1, exact => True);
    item.set_open_state (False);
    declare
      enter_event : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Enter, others => <>);
      press : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Press,
         button => (x => 10, y => 10, which => Guiyom.Events.Left,
                    others => <>), others => <>);
      release : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Release,
         button => (x => 10, y => 10, which => Guiyom.Events.Left,
                    others => <>), others => <>);
    begin
      widget.dispatch_event (Guiyom.Events.Mouse_Enter, enter_event'access);
      check (1, exact => True);
      widget.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
      check (0);
      Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, widget);
      check (1, exact => True);
      widget.dispatch_event
        (Guiyom.Events.Mouse_Button_Release, release'access);
      check (1, exact => True);
    end;
    Guiyom.Widget.Tester.request_root_probe_focus_for_test
      (root, widget, show_indicator => False);
    check (0);
    Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, widget);
    check (1);
    widget.set_enabled (False);
    check (0);
    widget.set_enabled (True);
    Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, widget);
    widget.set_visible (False);
    check (0);
    widget.set_visible (True);

    for dark in Boolean loop
      definition := (if dark then Guiyom.Theme.Guiyom.dark
                     else Guiyom.Theme.Guiyom.light);
      definition.metrics.control_corner_radius := Guiyom.Extent'Last;
      definition.metrics.focus_ring_offset := Guiyom.Extent'Last;
      for scale of scales loop
        scale_values.display_scale := scale;
        scale_values.font_scale := scale;
        Guiyom.Widget.Tester.set_root_scales_for_test (root, scale_values);
        for width of widths loop
          definition.metrics.focus_ring_width := width;
          Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
          for size of sizes loop
            geometry := size;
            widget.arrange (geometry);
            Guiyom.Widget.Tester.request_root_probe_focus_for_test
              (root, widget);
            check ((if width > 0 and then geometry.width >= 17
                    and then geometry.height >= 9 then 1 else 0));
            Clair.Test.Assertions.assert_true
              (reporter, widget.get_geometry.width = geometry.width and then
               widget.get_geometry.height = geometry.height,
               "Menu focus must not alter allocation or hit geometry.");
          end loop;
        end loop;
      end loop;
    end loop;
    Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, null);
    check (0);
    widget := Guiyom.Widget.Widget_Access(
      Guiyom.Widget.Menu_Item_View.create ("", activation_enabled => False));
    root.add_child (widget);
    widget.arrange (geometry);
    widget.set_focusable (True);
    Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, widget);
    check (0);
    Guiyom.Widget.destroy (root);
    Guiyom.Render_Commands.clear (batch);
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin
          Guiyom.Render_Commands.clear (batch);
          if root /= null then
            Guiyom.Widget.destroy (root);
          end if;
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_menu_keyboard_focus_cue;

  procedure test_menu_shared_scalar_planning
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Items renames Guiyom.Widget.Menu_Item_View.Planning;
    package Bars renames Guiyom.Widget.Menu_Bar.Planning;
    package Boxes renames Guiyom.Widget.Layout.Box.Planning;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    label : constant Guiyom.Measure_Result :=
      (minimum => (width => 8, height => 9),
       preferred => (width => 17, height => 11));
    constraints : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.finite_limit(350)),
       vertical   => (minimum => 0, maximum => Guiyom.finite_limit(60)));
    item_params : Items.Parameters;
    bar_params : Bars.Parameters;
    item_measure : Guiyom.Measure_Result;
    row_measure : Guiyom.Measure_Result;
    bar_measure : Guiyom.Measure_Result;
    bar_rect : Guiyom.Rect;
    label_rect : Guiyom.Rect;
    inputs : Boxes.Child_Inputs (1 .. 3);
    row_params : constant Boxes.Parameters :=
      (orientation => Guiyom.Widget.Layout.Box.Horizontal,
       padding => Guiyom.Widget.Layout.ZERO_INSETS,
       spacing => 0);
  begin
    definition.metrics.control_padding_horizontal := 5;
    definition.metrics.control_padding_vertical := 3;
    definition.metrics.control_border_width := 1;
    item_params := Items.resolve(definition, scales);
    bar_params := Bars.resolve
      (definition, scales, Guiyom.Widget.default_border_policy);
    item_measure := Items.measure(item_params, label);
    inputs := [others => (measurement => item_measure, grow => 0, visible => True)];
    row_measure := Boxes.measure(row_params, inputs);
    bar_measure := Bars.measure(bar_params, constraints, row_measure);
    bar_rect := Bars.row_rectangle
      (bar_params, (0, 0, 350, 60), row_measure);
    label_rect := Items.label_rectangle
      (item_params, (0, 0, 27, 32), label);

    Clair.Test.Assertions.assert_true
      (reporter,
       item_params.pad_x = 5 and then
       item_params.pad_y = 3 and then
       item_measure.minimum.width = 18 and then
       item_measure.preferred.width = 27 and then
       item_measure.minimum.height = 32 and then
       item_measure.preferred.height = 32 and then
       row_measure.preferred = (width => 81, height => 32) and then
       bar_measure.minimum.width = 56 and then
       bar_measure.preferred.width = 350 and then
       bar_measure.preferred.height = 34 and then
       bar_rect = (1, 1, 348, 32) and then
       label_rect = (5, 10, 17, 11),
       "Menu pure scalar stages must preserve header/text geometry and " &
       "bordered finite-width layout before any Provider work.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Bars.row_rectangle(bar_params, (0, 0, 0, 0), row_measure) =
         (0, 0, 0, 0) and then
       Bars.row_rectangle(bar_params, (0, 0, 1, 1), row_measure) =
         (1, 1, 0, 0) and then
       Items.label_rectangle
         (item_params, (0, 0, 1, 1), label) = (5, 0, 17, 11),
       "Menu scalar allocation clamps narrow parents without wrapping.");

    scales.display_scale := (numerator => 2, denominator => 1);
    item_params := Items.resolve(definition, scales);
    bar_params := Bars.resolve
      (definition, scales, Guiyom.Widget.default_border_policy);
    Clair.Test.Assertions.assert_true
      (reporter,
       item_params.pad_x = 5 and then item_params.pad_y = 3 and then
       item_params.minimum_height = 32 and then
       bar_params.border_width = 1 and then
       Items.measure(item_params,label).preferred.height = 32,
       "Menu logical dimensions must remain scale-independent; the " &
       "captured scale still guards publication and native projection.");
  end test_menu_shared_scalar_planning;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Menu shared value-only scalar planning",
       test_menu_shared_scalar_planning'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Menu keyboard focus has a bounded rounded cue",
       test_menu_keyboard_focus_cue'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Menu Item Metrics, invalidation, cache, and state",
       test_menu_item_metrics_and_state'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Menu container Metrics and fixed policies",
       test_menu_container_metrics_and_policies'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Menu separator Metrics and rendering",
       test_menu_separator_metrics_and_rendering'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Menu Window binding and detached defaults",
       test_window_binding_and_detached_defaults'access);
  end run;

end Tests.Theme_Menu_Metrics;

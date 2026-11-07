-- ============================================================================
-- tests-theme_expander_metrics.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Fonts;
with Guiyom.Events;
with Guiyom.Widget.Tester;
with Guiyom.Render_Commands;
with Clair.Test.Assertions;
with Guiyom.Session;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Session.Tester;
with Guiyom.Theme;
with Guiyom.Widget;
with Guiyom.Widget.Expander;
with Guiyom.Widget.Expander.Tester;
with Guiyom.Widget.Label;
with Guiyom.Widget.Label.Tester;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;

package body Tests.Theme_Expander_Metrics is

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
                               title               => "Expander first");

    if second_window then
      fixture.second_window := Guiyom.Widget.Window.create
                                 (context             => fixture.session'unchecked_access,
                                  initial_client_size =>
                                    (width  => Guiyom.Extent(640),
                                     height => Guiyom.Extent(480)),
                                  title               => "Expander second");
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

  function nth_triangle
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive)
  return Guiyom.Render_Commands.Command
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

  procedure capture_expander
    (expander      : Guiyom.Widget.Expander.Expander_Access;
     header_height : out Guiyom.Coord;
     title_label   : out Guiyom.Widget.Label.Label_Access;
     content       : out Guiyom.Widget.Widget_Access) is
  begin
    Guiyom.Widget.Expander.Tester.capture_children_for_test
      (expander.all, header_height, title_label, content);
  end capture_expander;

  procedure test_compact_canonical_header
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    expander : Guiyom.Widget.Expander.Expander_Access;
    widget : Guiyom.Widget.Widget_Access;
    title : Guiyom.Widget.Label.Label_Access;
    content : Guiyom.Widget.Widget_Access;
    header : Guiyom.Coord;
    measured_title : Guiyom.Extent;
    expected : Guiyom.Extent;
    compact : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
  begin
    initialize (fixture);
    expander := Guiyom.Widget.Expander.create ("Section settings");
    widget := Guiyom.Widget.Widget_Access(expander);
    fixture.first_window.add_child (widget);
    measure_and_arrange (widget);
    capture_expander (expander, header, title, content);
    measured_title := title.get_measure_result.preferred.height;
    expected := Guiyom.Extent'max
      (24, Guiyom.Extent'max (16, measured_title) + 4);
    Clair.Test.Assertions.assert_true
      (reporter, header = Guiyom.Coord(expected),
       "Compact canonical header must follow measured content: title=" &
       measured_title'image & " header=" & header'image &
       " expected=" & expected'image);
    compact.metrics.expander_header_minimum_height := 0;
    compact.metrics.expander_header_padding_vertical := 1;
    fixture.first_window.set_theme (compact);
    measure_and_arrange (widget);
    capture_expander (expander, header, title, content);
    expected := Guiyom.Extent'max (16, measured_title) + 2;
    Clair.Test.Assertions.assert_true
      (reporter, header = Guiyom.Coord(expected) and then
       title.get_measure_result.preferred.height = measured_title,
       "Explicit compact Theme must remove the canonical 24-unit floor: " &
       "title=" & measured_title'image & " header=" & header'image &
       " expected=" & expected'image);
    fixture.first_window.set_theme (Guiyom.Theme.default_definition);
    measure_and_arrange (widget);
    capture_expander (expander, header, title, content);
    Clair.Test.Assertions.assert_true
      (reporter,
       header = Guiyom.Extent'max (24, Guiyom.Extent'max (16, measured_title) + 4),
       "Restoring the canonical Theme must restore its header policy.");
    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_compact_canonical_header;

  procedure test_header_density_geometry_matrix
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    root : Guiyom.Widget.Widget_Access := null;
    window_widget : Guiyom.Widget.Widget_Access := null;
    expander : Guiyom.Widget.Expander.Expander_Access;
    widget : Guiyom.Widget.Widget_Access;
    title : Guiyom.Widget.Label.Label_Access;
    content : Guiyom.Widget.Widget_Access;
    body_label : Guiyom.Widget.Label.Label_Access;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    header : Guiyom.Coord;
    collapsed : Guiyom.Size;
    title_size : Guiyom.Size;
    expected : Guiyom.Extent;
    batch : Guiyom.Render_Commands.Batch;
    mark : Guiyom.Render_Commands.Command;
    motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       motion => (x => 1, y => 1), others => <>);
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>),
       others => <>);
    type Scale_Array is array (Positive range <>) of Guiyom.Rational_Scale;
    scales : constant Scale_Array := [(1, 1), (5, 4), (3, 2), (2, 1)];
    type Extent_Array is array (Positive range <>) of Guiyom.Extent;
    minimums : constant Extent_Array := [0, 24, 48];
    paddings : constant Extent_Array := [0, 2, 7];
    fonts : constant Extent_Array := [14, 28, 56];
    feedback : Boolean;
    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);
      if root /= null then
        Guiyom.Widget.destroy (root);
      end if;
      if window_widget /= null then
        Guiyom.Widget.release_live (window_widget);
        window_widget := null;
      end if;
      finalize (fixture);
    end cleanup;
  begin
    initialize (fixture);
    root := Guiyom.Widget.Tester.create_root_endpoint_probe;
    window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test
      (fixture.first_window);
    root.bind_text_layout_factory (window_widget.get_text_layout_factory);
    Guiyom.Widget.release_live (window_widget);
    window_widget := null;
    expander := Guiyom.Widget.Expander.create
      ("Long disclosure label with measured content" & ASCII.LF &
       "Second line remains fully represented");
    widget := Guiyom.Widget.Widget_Access(expander);
    root.add_child (widget);
    body_label := Guiyom.Widget.Label.create ("Expanded body");
    expander.set_content (Guiyom.Widget.Widget_Access(body_label));

    for scale of scales loop
      Guiyom.Widget.Tester.set_root_scales_for_test
        (root, (display_scale => scale,
                text_scale_factor => Guiyom.UNIT_SCALE,
                font_scale => scale));
      for font_size of fonts loop
        theme.typography.default_font.size := font_size;
        for policy in minimums'range loop
          theme.metrics.expander_header_minimum_height := minimums(policy);
          theme.metrics.expander_header_padding_vertical := paddings(policy);
          Guiyom.Widget.Tester.set_root_theme_for_test (root, theme);
          expander.set_expanded (False);
          measure_and_arrange (widget);
          capture_expander (expander, header, title, content);
          collapsed := widget.get_measure_result.preferred;
          title_size := title.get_measure_result.preferred;
          expected := Guiyom.Extent'max
            (minimums(policy),
             Guiyom.Extent'max (theme.metrics.indicator_extent,
                                title_size.height) + 2 * paddings(policy));
          Clair.Test.Assertions.assert_true
            (reporter,
             header = Guiyom.Coord(expected) and then
             collapsed.height = expected and then
             title_size.height > 0 and then
             title.get_geometry.y = (header - title_size.height) / 2 and then
             title.get_geometry.height = title_size.height,
             "Density must preserve measured multiline/large-font geometry " &
             "at integer and fractional display scales.");

          motion.motion.y := header - 1;
          widget.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
          widget.draw (batch);
          mark := nth_triangle (batch, 1);
          feedback := False;
          for command of batch.commands loop
            if command.action = Guiyom.Render_Commands.Round_Rect and then
               command.rr_fill_color = theme.palette.control_bg(Guiyom.Theme.Hovered)
            then
              feedback := command.rrh = header;
            end if;
          end loop;
          Clair.Test.Assertions.assert_true
            (reporter, feedback and then
             2.0 * Float(mark.triangle_y) + mark.triangle_points(2).y +
               mark.triangle_points(3).y = Float(header),
             "Hover fill and disclosure center must use the measured header.");
          Guiyom.Render_Commands.clear (batch);

          press.button.y := header;
          release_event.button.y := header;
          widget.dispatch_event
            (Guiyom.Events.Mouse_Button_Press, press'access);
          widget.dispatch_event
            (Guiyom.Events.Mouse_Button_Release, release_event'access);
          Clair.Test.Assertions.assert_false
            (reporter, expander.is_expanded,
             "The first coordinate below the header must not activate it.");
          press.button.y := header - 1;
          release_event.button.y := header - 1;
          widget.dispatch_event
            (Guiyom.Events.Mouse_Button_Press, press'access);
          widget.dispatch_event
            (Guiyom.Events.Mouse_Button_Release, release_event'access);
          Clair.Test.Assertions.assert_true
            (reporter, expander.is_expanded,
             "The last coordinate inside the header must activate it.");
          Guiyom.Widget.Expander.Tester.set_animation_elapsed_for_test
            (expander.all, 1.0);
          measure_and_arrange (widget);
          capture_expander (expander, header, title, content);
          Clair.Test.Assertions.assert_true
            (reporter,
             header = Guiyom.Coord(expected) and then
             content.get_geometry.y = header and then
             widget.get_measure_result.preferred.height = expected +
               content.get_measure_result.preferred.height +
               theme.metrics.control_padding_vertical,
             "Expansion preserves header density and independent body padding.");
        end loop;
      end loop;
    end loop;

    theme := Guiyom.Theme.default_definition;
    Guiyom.Widget.Tester.set_root_theme_for_test (root, theme);
    Guiyom.Widget.Tester.set_root_scales_for_test
      (root, (display_scale => (5, 4), text_scale_factor => (1, 1),
              font_scale => (5, 4)));
    expander.set_expanded (False);
    measure_and_arrange (widget);
    capture_expander (expander, header, title, content);
    title_size := title.get_measure_result.preferred;
    Guiyom.Widget.Tester.set_root_scales_for_test
      (root, (display_scale => (5, 4), text_scale_factor => (2, 1),
              font_scale => (5, 2)));
    measure_and_arrange (widget);
    capture_expander (expander, header, title, content);
    expected := Guiyom.Extent'max
      (24, Guiyom.Extent'max
        (16, title.get_measure_result.preferred.height) + 4);
    Clair.Test.Assertions.assert_true
      (reporter,
       title.get_measure_result.preferred.height > title_size.height and then
       header = Guiyom.Coord(expected) and then
       title.get_geometry.height = title.get_measure_result.preferred.height,
       "Independent 200% text scaling refreshes title metrics and grows the " &
       "compact header at unchanged fractional display scale.");

    theme.metrics.expander_header_minimum_height := Guiyom.Extent'last;
    theme.metrics.expander_header_padding_vertical := 0;
    Guiyom.Widget.Tester.set_root_theme_for_test (root, theme);
    expander.set_expanded (False);
    widget.measure (unbounded_constraints);
    Clair.Test.Assertions.assert_true
      (reporter, widget.get_measure_result.preferred.height = Guiyom.Extent'last,
       "Maximum header minimum remains a valid representable measurement.");
    theme.metrics.expander_header_minimum_height := 0;
    theme.metrics.expander_header_padding_vertical := Guiyom.Extent'last;
    Guiyom.Widget.Tester.set_root_theme_for_test (root, theme);
    widget.measure (unbounded_constraints);
    Clair.Test.Assertions.assert_true
      (reporter, widget.get_measure_result.preferred.height = Guiyom.Extent'last,
       "Maximum header padding saturates without overflow or wrapping.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_header_density_geometry_matrix;

  procedure test_measure_arrange_invalidation_and_label_cache
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    expander : Guiyom.Widget.Expander.Expander_Access := null;
    widget   : Guiyom.Widget.Widget_Access := null;
    title    : Guiyom.Widget.Label.Label_Access := null;
    content  : Guiyom.Widget.Widget_Access := null;
    theme    : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    changed  : Guiyom.Theme.Definition;
    palette  : Guiyom.Theme.Definition;
    first_result   : Guiyom.Measure_Result;
    changed_result : Guiyom.Measure_Result;
    palette_result : Guiyom.Measure_Result;
    title_result   : Guiyom.Measure_Result;
    title_geometry : Guiyom.Rect;
    header_height  : Guiyom.Coord;
    pad_x          : Guiyom.Extent;
    pad_y          : Guiyom.Extent;
    indicator      : Guiyom.Extent;
    spacing        : Guiyom.Extent;
    title_x        : Guiyom.Extent;
    expected_width : Guiyom.Extent;
    expected_height : Guiyom.Extent;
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
    theme.metrics.expander_header_padding_vertical := 2;
    theme.metrics.indicator_extent           := 40;
    theme.metrics.control_spacing            := 5;
    fixture.first_window.set_theme (theme);

    expander := Guiyom.Widget.Expander.create ("Metrics title");
    widget   := Guiyom.Widget.Widget_Access(expander);
    fixture.first_window.add_child (widget);
    measure_and_arrange (widget);
    first_result := widget.all.get_measure_result;
    capture_expander (expander, header_height, title, content);
    title_result   := title.all.get_measure_result;
    title_geometry := title.all.get_geometry;

    pad_x           :=
      physical (widget, theme.metrics.control_padding_horizontal);
    pad_y           :=
      physical (widget, theme.metrics.expander_header_padding_vertical);
    indicator       := physical (widget, theme.metrics.indicator_extent);
    spacing         := physical (widget, theme.metrics.control_spacing);
    title_x         := pad_x + indicator + spacing;
    expected_width  := title_x + title_result.preferred.width + pad_x;
    expected_height := Guiyom.Extent'max
      (physical (widget, theme.metrics.expander_header_minimum_height),
       Guiyom.Extent'max (indicator, title_result.preferred.height) +
         (2 * pad_y));

    Clair.Test.Assertions.assert_true
      (reporter,
       first_result.preferred.width = expected_width and then
       first_result.preferred.height = expected_height and then
       header_height = Guiyom.Coord(expected_height) and then
       content = null,
       "Expander Measure must use Theme padding, indicator, and spacing.");
    Clair.Test.Assertions.assert_true
      (reporter,
       title_geometry.x = Guiyom.Coord(title_x) and then
       title_geometry.y =
         Guiyom.Coord((expected_height - title_result.preferred.height) / 2),
       "Expander Arrange must use the same Theme inset as Measure.");
    Clair.Test.Assertions.assert_false
      (reporter,
       title.all.is_hit_test_enabled,
       "Expander title Label must stay passive so the header owns pointer " &
       "hover/leave routing.");

    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (title.all, cache_valid_before, revision_before);
    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (title.all,
       color_before,
       font_before,
       layout_ready_before);

    changed                                    := theme;
    changed.metrics.control_padding_horizontal := 7;
    changed.metrics.expander_header_padding_vertical := 6;
    changed.metrics.indicator_extent           := 12;
    changed.metrics.control_spacing            := 9;
    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window) and then
       Guiyom.Widget.Window.Tester.is_paint_pending
         (fixture.first_window),
       "Expander Metrics changes must schedule layout and paint.");

    measure_and_arrange (widget);
    changed_result := widget.all.get_measure_result;
    capture_expander (expander, header_height, title, content);
    title_result    := title.all.get_measure_result;
    title_geometry  := title.all.get_geometry;
    pad_x           :=
      physical (widget, changed.metrics.control_padding_horizontal);
    pad_y           :=
      physical (widget, changed.metrics.expander_header_padding_vertical);
    indicator       := physical (widget, changed.metrics.indicator_extent);
    spacing         := physical (widget, changed.metrics.control_spacing);
    title_x         := pad_x + indicator + spacing;
    expected_width  := title_x + title_result.preferred.width + pad_x;
    expected_height := Guiyom.Extent'max
      (physical (widget, changed.metrics.expander_header_minimum_height),
       Guiyom.Extent'max (indicator, title_result.preferred.height) +
         (2 * pad_y));

    Clair.Test.Assertions.assert_true
      (reporter,
       changed_result.preferred.width = expected_width and then
       changed_result.preferred.height = expected_height and then
       title_geometry.x = Guiyom.Coord(title_x) and then
       content = null,
       "Changed Expander Metrics must remain coherent across " &
       "Measure and Arrange.");

    Guiyom.Widget.Label.Tester.capture_theme_cache_for_test
      (title.all, cache_valid_after, revision_after);
    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (title.all,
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
       "Expander Metrics must preserve the Label Typography cache contract.");

    palette                                          := changed;
    palette.palette.control_bg(Guiyom.Theme.Hovered) := Guiyom.COLOR_BLACK;
    clear_pending (fixture.first_window);
    fixture.first_window.set_theme (palette);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.is_layout_pending
         (fixture.first_window) and then
       Guiyom.Widget.Window.Tester.is_paint_pending
         (fixture.first_window),
       "A Palette-only Expander change must schedule paint only.");
    widget.all.measure (unbounded_constraints);
    palette_result := widget.all.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       palette_result.preferred = changed_result.preferred,
       "A Palette-only change must preserve Expander measurement.");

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
  end test_measure_arrange_invalidation_and_label_cache;

  procedure test_window_binding_defaults_and_expand_state
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    first_expander  : Guiyom.Widget.Expander.Expander_Access := null;
    second_expander : Guiyom.Widget.Expander.Expander_Access := null;
    detached        : Guiyom.Widget.Expander.Expander_Access := null;
    state_expander  : Guiyom.Widget.Expander.Expander_Access := null;
    content_label   : Guiyom.Widget.Label.Label_Access := null;
    first_widget  : Guiyom.Widget.Widget_Access := null;
    second_widget : Guiyom.Widget.Widget_Access := null;
    detached_widget : Guiyom.Widget.Widget_Access := null;
    state_widget    : Guiyom.Widget.Widget_Access := null;
    first_theme  : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    second_theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    first_title  : Guiyom.Widget.Label.Label_Access := null;
    second_title : Guiyom.Widget.Label.Label_Access := null;
    detached_title : Guiyom.Widget.Label.Label_Access := null;
    first_content  : Guiyom.Widget.Widget_Access := null;
    second_content : Guiyom.Widget.Widget_Access := null;
    detached_content : Guiyom.Widget.Widget_Access := null;
    state_content : Guiyom.Widget.Widget_Access := null;
    first_header    : Guiyom.Coord;
    second_header   : Guiyom.Coord;
    detached_header : Guiyom.Coord;
    state_header    : Guiyom.Coord;
    first_x  : Guiyom.Coord;
    second_x : Guiyom.Coord;
    expected_detached_x : Guiyom.Extent;
    collapsed_size    : Guiyom.Size;
    mid_expand_size   : Guiyom.Size;
    expanded_size     : Guiyom.Size;
    mid_collapse_size : Guiyom.Size;
    restored_size     : Guiyom.Size;
    animation_active  : Boolean;
    animation_value   : Natural;
  begin
    initialize (fixture, second_window => True);
    first_theme.metrics.control_padding_horizontal  := 2;
    first_theme.metrics.indicator_extent            := 6;
    first_theme.metrics.control_spacing             := 1;
    second_theme.metrics.control_padding_horizontal := 9;
    second_theme.metrics.indicator_extent           := 20;
    second_theme.metrics.control_spacing            := 7;
    fixture.first_window.set_theme (first_theme);
    fixture.second_window.set_theme (second_theme);

    first_expander  := Guiyom.Widget.Expander.create ("Same title");
    second_expander := Guiyom.Widget.Expander.create ("Same title");
    first_widget    := Guiyom.Widget.Widget_Access(first_expander);
    second_widget   := Guiyom.Widget.Widget_Access(second_expander);
    fixture.first_window.add_child (first_widget);
    fixture.second_window.add_child (second_widget);
    measure_and_arrange (first_widget);
    measure_and_arrange (second_widget);
    capture_expander (first_expander, first_header, first_title, first_content);
    capture_expander
      (second_expander, second_header, second_title, second_content);
    first_x  := first_title.all.get_geometry.x;
    second_x := second_title.all.get_geometry.x;

    Clair.Test.Assertions.assert_true
      (reporter,
       first_x = Guiyom.Coord
         (physical
            (first_widget,
             first_theme.metrics.control_padding_horizontal) +
          physical
            (first_widget, first_theme.metrics.indicator_extent) +
          physical
            (first_widget, first_theme.metrics.control_spacing)) and then
       second_x = Guiyom.Coord
         (physical
            (second_widget,
             second_theme.metrics.control_padding_horizontal) +
          physical
            (second_widget, second_theme.metrics.indicator_extent) +
          physical
            (second_widget, second_theme.metrics.control_spacing)) and then
       first_x /= second_x and then
       first_header > 0 and then second_header > 0 and then
       first_content = null and then second_content = null,
       "Expanders in different Windows must observe independent Metrics.");

    detached        := Guiyom.Widget.Expander.create ("Detached");
    detached_widget := Guiyom.Widget.Widget_Access(detached);
    measure_and_arrange (detached_widget);
    capture_expander
      (detached,
       detached_header,
       detached_title,
       detached_content);
    expected_detached_x :=
      physical
        (detached_widget,
         Guiyom.Theme.default_definition.metrics.control_padding_horizontal) +
      physical
        (detached_widget,
         Guiyom.Theme.default_definition.metrics.indicator_extent) +
      physical
        (detached_widget,
         Guiyom.Theme.default_definition.metrics.control_spacing);
    Clair.Test.Assertions.assert_true
      (reporter,
       detached_title.all.get_geometry.x =
         Guiyom.Coord(expected_detached_x) and then
       detached_header > 0 and then
       detached_content = null,
       "An unattached Expander must use default Theme Metrics.");
    Guiyom.Widget.destroy (detached_widget);
    detached := null;

    state_expander := Guiyom.Widget.Expander.create ("State");
    content_label  := Guiyom.Widget.Label.create ("Expanded content");
    state_expander.set_content (Guiyom.Widget.Widget_Access(content_label));
    state_widget := Guiyom.Widget.Widget_Access(state_expander);
    fixture.first_window.add_child (state_widget);
    state_widget.all.measure (unbounded_constraints);
    collapsed_size := state_widget.all.get_measure_result.preferred;
    capture_expander (state_expander, state_header, first_title, state_content);
    Clair.Test.Assertions.assert_true
      (reporter,
       state_content /= null and then
       state_header > 0 and then
       not state_content.all.is_visible and then
       not state_expander.is_expanded,
       "Collapsed Expander content must remain hidden.");

    state_expander.set_expanded (True);
    Guiyom.Widget.Expander.Tester.capture_animation_for_test
      (state_expander.all, animation_active, animation_value);
    Clair.Test.Assertions.assert_true
      (reporter,
       state_content.all.is_visible and then state_expander.is_expanded and then
       animation_active and then animation_value < 1000,
       "Expansion must publish its semantic target immediately while keeping " &
         "content visible for the height transition.");

    Guiyom.Widget.Expander.Tester.set_animation_elapsed_for_test
      (state_expander.all, 0.09);
    state_widget.all.measure (unbounded_constraints);
    mid_expand_size := state_widget.all.get_measure_result.preferred;
    Guiyom.Widget.Expander.Tester.capture_animation_for_test
      (state_expander.all, animation_active, animation_value);
    Clair.Test.Assertions.assert_true
      (reporter,
       animation_active and then animation_value > 0 and then
       animation_value < 1000 and then
       mid_expand_size.height > collapsed_size.height,
       "Half-progress expansion must have an intermediate nonzero height.");

    Guiyom.Widget.Expander.Tester.set_animation_elapsed_for_test
      (state_expander.all, 1.0);
    state_widget.all.measure (unbounded_constraints);
    expanded_size := state_widget.all.get_measure_result.preferred;
    Guiyom.Widget.Expander.Tester.capture_animation_for_test
      (state_expander.all, animation_active, animation_value);
    Clair.Test.Assertions.assert_true
      (reporter,
       not animation_active and then animation_value = 1000 and then
       expanded_size.height > mid_expand_size.height and then
       state_content.all.is_visible,
       "Completed expansion must settle at the full content height.");

    state_expander.set_expanded (False);
    Guiyom.Widget.Expander.Tester.set_animation_elapsed_for_test
      (state_expander.all, 0.09);
    state_widget.all.measure (unbounded_constraints);
    mid_collapse_size := state_widget.all.get_measure_result.preferred;
    Guiyom.Widget.Expander.Tester.capture_animation_for_test
      (state_expander.all, animation_active, animation_value);
    Clair.Test.Assertions.assert_true
      (reporter,
       not state_expander.is_expanded and then
       state_content.all.is_visible and then animation_active and then
       animation_value > 0 and then
       animation_value < 1000 and then
       mid_collapse_size.height > collapsed_size.height and then
       mid_collapse_size.height < expanded_size.height,
       "Collapse must shrink through an intermediate height without hiding " &
         "content early.");

    Guiyom.Widget.Expander.Tester.set_animation_elapsed_for_test
      (state_expander.all, 1.0);
    state_widget.all.measure (unbounded_constraints);
    restored_size := state_widget.all.get_measure_result.preferred;
    Guiyom.Widget.Expander.Tester.capture_animation_for_test
      (state_expander.all, animation_active, animation_value);
    Clair.Test.Assertions.assert_true
      (reporter,
       not animation_active and then animation_value = 0 and then
       not state_content.all.is_visible and then restored_size = collapsed_size,
       "Completed collapse must hide content and restore collapsed geometry.");

    finalize (fixture);
  exception
    when others =>
      if detached_widget /= null then
        Guiyom.Widget.destroy (detached_widget);
      end if;
      finalize (fixture);
      raise;
  end test_window_binding_defaults_and_expand_state;

  procedure test_animation_reversal_and_clipping
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    expander : Guiyom.Widget.Expander.Expander_Access := null;
    content  : Guiyom.Widget.Label.Label_Access := null;
    widget   : Guiyom.Widget.Widget_Access := null;
    batch    : Guiyom.Render_Commands.Batch;
    active_before : Boolean;
    active_after  : Boolean;
    value_before  : Natural;
    value_after   : Natural;
    reversal_origin : Natural;
    found_clip    : Boolean := False;
    clip_height   : Guiyom.Coord := 0;
    content_height : Guiyom.Coord := 0;
  begin
    initialize (fixture);
    expander := Guiyom.Widget.Expander.create ("Animated");
    content := Guiyom.Widget.Label.create
      ("Animated content must stay clipped inside the expanding height.");
    expander.set_content (Guiyom.Widget.Widget_Access(content));
    widget := Guiyom.Widget.Widget_Access(expander);
    fixture.first_window.add_child (widget);

    expander.set_expanded (True);
    Guiyom.Widget.Expander.Tester.set_animation_elapsed_for_test
      (expander.all, 0.09);
    measure_and_arrange (widget);
    Guiyom.Widget.Expander.Tester.capture_animation_for_test
      (expander.all, active_before, value_before);
    content_height := content.get_geometry.height;
    widget.all.draw (batch);

    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Clip_Rect then
        found_clip  := True;
        clip_height := command.ch;
        exit;
      end if;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       active_before and then value_before > 0 and then
       value_before < 1000 and then found_clip and then
       clip_height > 0 and then clip_height < content_height,
       "A partial expansion must clip content to the currently " &
         "revealed height.");

    expander.set_expanded (False);
    Guiyom.Widget.Expander.Tester.capture_animation_for_test
      (expander.all, active_after, value_after);
    reversal_origin :=
      Guiyom.Widget.Expander.Tester.animation_origin_for_test (expander.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       active_after and then not expander.is_expanded and then
       content.is_visible and then value_after > 0 and then
       value_after < 1000 and then reversal_origin > 0 and then
       reversal_origin < 1000,
       "Reversing mid-expansion must use an intermediate height as the new " &
         "animation origin instead of jumping to either endpoint.");

    Guiyom.Widget.Expander.Tester.set_animation_elapsed_for_test
      (expander.all, 1.0);
    widget.all.measure (unbounded_constraints);
    Guiyom.Widget.Expander.Tester.capture_animation_for_test
      (expander.all, active_after, value_after);
    Clair.Test.Assertions.assert_true
      (reporter,
       not active_after and then value_after = 0 and then
       not content.is_visible,
       "A reversed collapse must settle at zero and retire content " &
         "visibility.");

    Guiyom.Render_Commands.clear (batch);
    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      raise;
  end test_animation_reversal_and_clipping;

  procedure test_animation_subtree_detach_settles
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    row : Guiyom.Widget.Layout.Row.Row_Access := null;
    expander : Guiyom.Widget.Expander.Expander_Access := null;
    content : Guiyom.Widget.Label.Label_Access := null;
    row_widget : Guiyom.Widget.Widget_Access := null;
    active : Boolean;
    value  : Natural;
  begin
    initialize (fixture);
    row := Guiyom.Widget.Layout.Row.create;
    expander := Guiyom.Widget.Expander.create ("Detach animation");
    content := Guiyom.Widget.Label.create ("Nested animated content");
    expander.set_content (Guiyom.Widget.Widget_Access(content));
    row.add_child (Guiyom.Widget.Widget_Access(expander));
    row_widget := Guiyom.Widget.Widget_Access(row);
    fixture.first_window.add_child (row_widget);

    expander.set_expanded (True);
    Guiyom.Widget.Expander.Tester.set_animation_elapsed_for_test
      (expander.all, 0.06);
    measure_and_arrange (row_widget);
    Guiyom.Widget.Expander.Tester.capture_animation_for_test
      (expander.all, active, value);
    Clair.Test.Assertions.assert_true
      (reporter,
       active and then value > 0 and then value < 1000,
       "The nested Expander must be mid-animation before subtree detach.");

    fixture.first_window.remove_child (row_widget);
    Guiyom.Widget.Expander.Tester.capture_animation_for_test
      (expander.all, active, value);
    Clair.Test.Assertions.assert_true
      (reporter,
       not active and then value = 1000 and then content.is_visible and then
       row_widget.get_parent = null,
       "Detaching an ancestor subtree must settle nested animation to its " &
         "semantic target before the old Window boundary is released.");

    fixture.first_window.add_child (row_widget);
    finalize (fixture);
  exception
    when others =>
      if row_widget /= null and then row_widget.get_parent = null then
        Guiyom.Widget.destroy (row_widget);
        row := null;
        expander := null;
        content := null;
      end if;
      finalize (fixture);
      raise;
  end test_animation_subtree_detach_settles;

  procedure test_targeted_animation_deadline_completion
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    expander : Guiyom.Widget.Expander.Expander_Access := null;
    content : Guiyom.Widget.Label.Label_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    active : Boolean := False;
    value  : Natural := 0;
    completed : Boolean := False;
    procedure cleanup is
    begin
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size =>
         (width  => Guiyom.Extent(640),
          height => Guiyom.Extent(480)),
       title               => "Targeted animation deadline");
    expander := Guiyom.Widget.Expander.create ("Targeted animation");
    content := Guiyom.Widget.Label.create
      ("Targeted Window deadline must drive elapsed animation.");
    expander.set_content (Guiyom.Widget.Widget_Access(content));
    widget := Guiyom.Widget.Widget_Access(expander);
    window.add_child (widget);
    widget.all.measure (unbounded_constraints);
    widget.all.arrange
      ((x => 0,
        y => 0,
        width => Guiyom.Extent(320),
        height => Guiyom.Extent(120)));

    expander.set_expanded (True);
    Guiyom.Widget.Expander.Tester.capture_animation_for_test
      (expander.all, active, value);
    Clair.Test.Assertions.assert_true
      (reporter,
       active and then value < 1000,
       "Expander must begin as an active elapsed-time animation before " &
       "targeted deadline processing.");

    -- Use the reference runtime so native host events cannot become accidental
    -- timing authority. Visual/layout work is still allowed to observe elapsed
    -- time, so completion is not attributed to whichever legal opportunity
    -- happens to arrive first. The integration contract is stronger and
    -- deterministic: the semantic endpoint and all targeted temporal scheduler
    -- state must become quiescent within the wide 1.5 s bound.
    for attempt in 1 .. 1_500 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test
        (session);
      Guiyom.Widget.Expander.Tester.capture_animation_for_test
        (expander.all, active, value);
      if not active and then
         Guiyom.Session.Tester.window_temporal_deadline_count_for_test
           (session) = 0 and then
         not Guiyom.Session.Tester.window_temporal_pending_for_test (session)
      then
        completed := True;
        exit;
      end if;
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       completed and then value = 1000 and then content.is_visible,
       "Expander animation must reach its semantic endpoint while targeted " &
       "temporal scheduling becomes quiescent.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.window_temporal_deadline_count_for_test
         (session) = 0 and then
       not Guiyom.Session.Tester.window_temporal_pending_for_test (session),
       "Completed Expander animation must leave no deadline-mailbox or " &
       "targeted-temporal obligation.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_targeted_animation_deadline_completion;

  procedure test_multiline_disclosure_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    expander : Guiyom.Widget.Expander.Expander_Access := null;
    widget   : Guiyom.Widget.Widget_Access := null;
    title    : Guiyom.Widget.Label.Label_Access := null;
    content  : Guiyom.Widget.Widget_Access := null;
    batch    : Guiyom.Render_Commands.Batch;
    mark : Guiyom.Render_Commands.Command;
    title_result   : Guiyom.Measure_Result;
    title_geometry : Guiyom.Rect;
    header_height  : Guiyom.Coord;
    min_x : Float;
    max_x : Float;
    min_y : Float;
    max_y : Float;
  begin
    initialize (fixture);

    expander := Guiyom.Widget.Expander.create
      ("Layouts &" & ASCII.LF & "Containers");
    widget := Guiyom.Widget.Widget_Access(expander);
    fixture.first_window.add_child (widget);
    measure_and_arrange (widget);
    capture_expander (expander, header_height, title, content);
    title_result   := title.all.get_measure_result;
    title_geometry := title.all.get_geometry;

    widget.all.draw (batch);
    mark := nth_triangle (batch, 1);
    min_x := Float(mark.triangle_x) + mark.triangle_points(2).x;
    max_x := Float(mark.triangle_x) + mark.triangle_points(1).x;
    min_y := Float(mark.triangle_y) + mark.triangle_points(2).y;
    max_y := Float(mark.triangle_y) + mark.triangle_points(3).y;

    Clair.Test.Assertions.assert_true
      (reporter,
       title_result.preferred.height > 20 and then
       title_geometry.y =
         Guiyom.Coord
           ((Guiyom.Extent(header_height) - title_result.preferred.height) / 2),
       "A multiline Expander title must remain centered in the full header.");
    Clair.Test.Assertions.assert_true
      (reporter,
       max_x - min_x = 8.0 and then
       header_height > 0 and then min_y + max_y = Float(header_height) and then
       mark.triangle_points(1).y =
         (mark.triangle_points(2).y + mark.triangle_points(3).y) / 2.0,
       "The filled disclosure triangle must be symmetric and centered on " &
       "the complete multiline header, including fractional centers.");

    Guiyom.Render_Commands.clear (batch);
    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      raise;
  end test_multiline_disclosure_geometry;

  procedure test_glyph_clamp_and_large_indicator
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    expander : Guiyom.Widget.Expander.Expander_Access := null;
    widget   : Guiyom.Widget.Widget_Access := null;
    theme    : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    large    : Guiyom.Theme.Definition;
    batch    : Guiyom.Render_Commands.Batch;
    mark : Guiyom.Render_Commands.Command;
    result : Guiyom.Measure_Result;
  begin
    initialize (fixture);
    theme.metrics.control_padding_horizontal := 0;
    theme.metrics.control_padding_vertical   := 0;
    theme.metrics.control_spacing            := 0;
    theme.metrics.indicator_extent           := 1;
    fixture.first_window.set_theme (theme);

    expander := Guiyom.Widget.Expander.create ("");
    widget   := Guiyom.Widget.Widget_Access(expander);
    fixture.first_window.add_child (widget);
    measure_and_arrange (widget);
    widget.all.draw (batch);
    mark := nth_triangle (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       Float(mark.triangle_x) + mark.triangle_points(2).x >= 0.0 and then
       Float(mark.triangle_y) + mark.triangle_points(2).y >= 0.0 and then
       mark.triangle_points(1).x - mark.triangle_points(2).x = 1.0 and then
       mark.triangle_points(3).y - mark.triangle_points(2).y = 1.0 and then
       mark.triangle_points(1).y =
         (mark.triangle_points(2).y + mark.triangle_points(3).y) / 2.0,
       "A one-unit filled disclosure must remain bounded, nondegenerate " &
       "and symmetric.");
    Guiyom.Render_Commands.clear (batch);

    theme.metrics.indicator_extent := 2;
    fixture.first_window.set_theme (theme);
    measure_and_arrange (widget);
    widget.all.draw (batch);
    mark := nth_triangle (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       Float(mark.triangle_x) + mark.triangle_points(2).x >= 0.0 and then
       Float(mark.triangle_y) + mark.triangle_points(2).y >= 0.0 and then
       mark.triangle_points(1).x - mark.triangle_points(2).x = 2.0 and then
       mark.triangle_points(3).y - mark.triangle_points(2).y = 2.0 and then
       mark.triangle_points(1).y =
         (mark.triangle_points(2).y + mark.triangle_points(3).y) / 2.0,
       "A two-unit filled disclosure must remain bounded, nondegenerate " &
       "and symmetric.");
    Guiyom.Render_Commands.clear (batch);

    large                                    := theme;
    large.metrics.control_padding_horizontal := 1;
    large.metrics.control_padding_vertical   := 1;
    large.metrics.control_spacing            := 1;
    large.metrics.indicator_extent           := Guiyom.Extent'last;
    fixture.first_window.set_theme (large);
    widget.all.measure (unbounded_constraints);
    result := widget.all.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       result.minimum.width = Guiyom.Extent'last and then
       result.preferred.width = Guiyom.Extent'last and then
       result.minimum.height = Guiyom.Extent'last and then
       result.preferred.height = Guiyom.Extent'last,
       "A maximum logical indicator must saturate layout without wrapping.");

    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      raise;
  end test_glyph_clamp_and_large_indicator;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Theme Expander density geometry matrix",
       test_header_density_geometry_matrix'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Theme Expander compact canonical header",
       test_compact_canonical_header'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Expander Measure, Arrange, invalidation, and Label cache",
       test_measure_arrange_invalidation_and_label_cache'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Expander Window binding, defaults, and state",
       test_window_binding_defaults_and_expand_state'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Expander animation reversal and clipping",
       test_animation_reversal_and_clipping'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Expander animation subtree detach settles",
       test_animation_subtree_detach_settles'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Expander targeted animation deadline completion",
       test_targeted_animation_deadline_completion'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Expander multiline disclosure geometry",
       test_multiline_disclosure_geometry'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Theme Expander glyph and arithmetic clamps",
       test_glyph_clamp_and_large_indicator'access);
  end run;

end Tests.Theme_Expander_Metrics;

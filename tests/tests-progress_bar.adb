-- ============================================================================
-- tests-progress_bar.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Session.Widget_Bridge;
with Guiyom.Render_Commands;
with Ada.Exceptions;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Progress_Bar.Prepared;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Protocol.Window_Control;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Theme;
with Guiyom.Theme.Guiyom;
with Guiyom.Widget;
with Guiyom.Widget.Progress_Bar;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;

package body Tests.Progress_Bar is

  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Coord;
  use type Guiyom.Measure_Result;
  use type Guiyom.Rational_Scale;
  use type Guiyom.Widget.Progress_Bar.Amount;
  use type Guiyom.Widget.Progress_Bar.Progress;
  use type Guiyom.Widget.Widget_Access;

  UNBOUNDED_CONSTRAINTS : constant Guiyom.Measure_Constraints :=
    (horizontal =>
       (minimum => 0, maximum => Guiyom.unbounded_limit),
     vertical =>
       (minimum => 0, maximum => Guiyom.unbounded_limit));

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

    raise Program_Error with "missing expected Progress_Bar Round_Rect";
  end nth_round_rect;

  procedure destroy_bar
    (widget : in out Guiyom.Widget.Widget_Access)
  is
  begin
    if widget /= null then
      Guiyom.Widget.destroy (widget);
    end if;
  end destroy_bar;

  procedure test_state_contract_and_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    bar      : Guiyom.Widget.Progress_Bar.Progress_Bar_Access := null;
    widget   : Guiyom.Widget.Widget_Access := null;
    rejected : Boolean;
    expected : constant Guiyom.Widget.Progress_Bar.Progress :=
      (completed => 25, total => 100);
  begin
    for iteration in 1 .. 32 loop
      bar := Guiyom.Widget.Progress_Bar.create;
      widget := Guiyom.Widget.Widget_Access(bar);

      Clair.Test.Assertions.assert_true
        (reporter,
         bar.get_progress =
           Guiyom.Widget.Progress_Bar.Progress'(completed => 0, total => 1),
         "Progress_Bar create must publish a valid zero-progress state.");
      Clair.Test.Assertions.assert_true
        (reporter,
         widget.all.is_visible and then
         not widget.all.is_focusable and then
         not widget.all.is_hit_test_enabled,
         "Progress_Bar must be visible, non-focusable, and non-interactive.");

      bar.set_progress (expected);
      Clair.Test.Assertions.assert_true
        (reporter,
         bar.get_progress = expected,
         "A valid progress update must commit one coherent state.");

      rejected := False;
      begin
        bar.set_progress ((completed => 0, total => 0));
      exception
        when Constraint_Error =>
          rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter,
         rejected and then bar.get_progress = expected,
         "Zero total must be rejected without changing progress state.");

      rejected := False;
      begin
        bar.set_progress ((completed => 101, total => 100));
      exception
        when Constraint_Error =>
          rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter,
         rejected and then bar.get_progress = expected,
         "Completed above total must be rejected without state mutation.");

      destroy_bar (widget);
      Clair.Test.Assertions.assert_true
        (reporter,
         widget = null,
         "Progress_Bar destroy must clear the owning Widget access.");
      bar := null;
    end loop;
  exception
    when others =>
      destroy_bar (widget);
      raise;
  end test_state_contract_and_lifecycle;

  procedure test_measure_and_render_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    bar : Guiyom.Widget.Progress_Bar.Progress_Bar_Access :=
      Guiyom.Widget.Progress_Bar.create;
    widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(bar);
    batch  : Guiyom.Render_Commands.Batch;
    theme : constant Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    thickness : constant Guiyom.Extent := theme.metrics.indicator_extent;
    initial_measure : Guiyom.Measure_Result;
    updated_measure : Guiyom.Measure_Result;

    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);
      destroy_bar (widget);
      bar := null;
    end cleanup;
  begin
    widget.all.measure (UNBOUNDED_CONSTRAINTS);
    initial_measure := widget.all.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       initial_measure =
         Guiyom.Measure_Result'
           (minimum =>
              (width => thickness * 2, height => thickness),
            preferred =>
              (width => thickness * 8, height => thickness)),
       "Progress_Bar intrinsic size must derive only from indicator_extent.");

    bar.set_progress ((completed => 50, total => 100));
    widget.all.measure (UNBOUNDED_CONSTRAINTS);
    updated_measure := widget.all.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       updated_measure = initial_measure,
       "Progress changes must not change intrinsic measurement.");

    widget.all.arrange
      ((x => 0, y => 0, width => 128, height => Guiyom.Coord(thickness)));
    widget.all.draw (batch);

    declare
      track : constant Guiyom.Render_Commands.Command :=
        nth_round_rect (batch, 1);
      fill : constant Guiyom.Render_Commands.Command :=
        nth_round_rect (batch, 2);
      outline : constant Guiyom.Render_Commands.Command :=
        nth_round_rect (batch, 3);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         round_rect_count (batch) = 3 and then
         track.rrw = 128 and then track.rrh = Guiyom.Coord(thickness) and then
         fill.rrw = 64 and then fill.rrh = Guiyom.Coord(thickness) and then
         outline.rrw = 128 and then outline.rrh = Guiyom.Coord(thickness),
         "Midpoint progress must render an exact half-width fill.");
      Clair.Test.Assertions.assert_true
        (reporter,
         track.rr_fill_color =
           theme.palette.control_bg(Guiyom.Theme.Normal) and then
         fill.rr_fill_color =
           theme.palette.primary_bg(Guiyom.Theme.Normal) and then
         outline.rr_border_color = theme.palette.border,
         "Progress_Bar must use the existing neutral/primary/border palette.");
    end;

    Guiyom.Render_Commands.clear (batch);
    bar.set_progress ((completed => 0, total => 100));
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       round_rect_count (batch) = 2,
       "Exact zero progress must omit the completed fill.");

    Guiyom.Render_Commands.clear (batch);
    bar.set_progress ((completed => 100, total => 100));
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       nth_round_rect (batch, 2).rrw = 128,
       "Exact completion must reach the full track width.");

    Guiyom.Render_Commands.clear (batch);
    bar.set_progress ((completed => 50, total => 100));
    widget.all.arrange
      ((x => 0, y => 0, width => 1, height => Guiyom.Coord(thickness)));
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       round_rect_count (batch) = 1 and then
       nth_round_rect (batch, 1).rrw = 1,
       "A one-unit allocation must remain non-negative and deterministic.");

    Guiyom.Render_Commands.clear (batch);
    widget.all.arrange ((x => 0, y => 0, width => 0, height => 0));
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       round_rect_count (batch) = 0,
       "A zero allocation must emit no Progress_Bar geometry.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_measure_and_render_geometry;

  procedure test_extreme_ratio_arithmetic
    (reporter : in out Clair.Test.Reporter.Context)
  is
    bar : Guiyom.Widget.Progress_Bar.Progress_Bar_Access :=
      Guiyom.Widget.Progress_Bar.create;
    widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(bar);
    batch : Guiyom.Render_Commands.Batch;
    thickness : constant Guiyom.Extent :=
      Guiyom.Theme.default_definition.metrics.indicator_extent;
    maximum : constant Guiyom.Widget.Progress_Bar.Amount :=
      Guiyom.Widget.Progress_Bar.Amount'last;

    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);
      destroy_bar (widget);
      bar := null;
    end cleanup;
  begin
    widget.all.arrange
      ((x      => 0,
        y      => 0,
        width  => Guiyom.Coord(Guiyom.Extent'last),
        height => Guiyom.Coord(thickness)));
    bar.set_progress ((completed => maximum - 1, total => maximum));
    widget.all.draw (batch);

    Clair.Test.Assertions.assert_true
      (reporter,
       nth_round_rect (batch, 2).rrw = Guiyom.Coord(Guiyom.Extent'last - 1),
       "Maximum progress values must avoid multiply-before-divide overflow.");

    Guiyom.Render_Commands.clear (batch);
    bar.set_progress ((completed => maximum, total => maximum));
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       nth_round_rect (batch, 2).rrw = Guiyom.Coord(Guiyom.Extent'last),
       "Maximum exact completion must preserve the full logical extent.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_extreme_ratio_arithmetic;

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
                           (width  => Guiyom.Extent(640),
                            height => Guiyom.Extent(480)),
                         title               => "Progress Bar");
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

  procedure test_theme_and_noop_update
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    bar     : Guiyom.Widget.Progress_Bar.Progress_Bar_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    light_batch : Guiyom.Render_Commands.Batch;
    dark_batch  : Guiyom.Render_Commands.Batch;
    light_theme : constant Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.light;
    dark_theme  : constant Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.dark;
    light_measure : Guiyom.Measure_Result;
    scaled_measure : Guiyom.Measure_Result;
    dark_measure  : Guiyom.Measure_Result;
    size_control  : Guiyom.Protocol.Window_Control.Size_Control_Snapshot;
    resize_event  : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Window_Resize,
       source => Guiyom.Events.Native_Input,
       resize => (observation => <>),
       others => <>);

    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (light_batch);
      Guiyom.Render_Commands.clear (dark_batch);
      bar := null;
      widget := null;
      finalize (fixture);
    end cleanup;
  begin
    initialize (fixture);
    bar := Guiyom.Widget.Progress_Bar.create;
    widget := Guiyom.Widget.Widget_Access(bar);
    fixture.window.add_child (widget);

    fixture.window.set_theme (light_theme);
    widget.all.measure (UNBOUNDED_CONSTRAINTS);
    light_measure := widget.all.get_measure_result;
    widget.all.arrange
      ((x      => 0,
        y      => 0,
        width  => light_measure.preferred.width,
        height => light_measure.preferred.height));
    bar.set_progress ((completed => 40, total => 100));

    Clair.Test.Assertions.assert_true
      (reporter,
       widget.all.get_scales.display_scale =
         Guiyom.DEFAULT_SCALE.display_scale and then
       light_measure.preferred.height = light_theme.metrics.indicator_extent,
       "Progress_Bar logical metrics stay unscaled at non-unit display scale.");

    Guiyom.Widget.Window.Tester.capture_size_control_for_test
      (fixture.window, size_control);
    resize_event.resize.observation.source_generation :=
      Guiyom.Session.Widget_Bridge.current_display_generation (fixture.session);
    resize_event.resize.observation.sequence := 1;
    resize_event.resize.observation.display_scale_numerator := 3;
    resize_event.resize.observation.display_scale_denominator := 2;
    resize_event.resize.observation.applied_size_control_revision :=
      size_control.revision;
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.window, Guiyom.Events.Window_Resize, resize_event'access);
    widget.all.measure (UNBOUNDED_CONSTRAINTS);
    scaled_measure := widget.all.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       widget.all.get_scales.display_scale =
         Guiyom.Rational_Scale'(numerator => 3, denominator => 2) and then
       scaled_measure = light_measure,
       "A display-scale transition must not rescale logical progress metrics.");

    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (fixture.window);
    resize_event.resize.observation.sequence := 2;
    resize_event.resize.observation.text_scale_factor_numerator := 3;
    resize_event.resize.observation.text_scale_factor_denominator := 2;
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.window, Guiyom.Events.Window_Resize, resize_event'access);
    declare
      scales : constant Guiyom.Scale_Set := widget.all.get_scales;
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         scales.display_scale =
           Guiyom.Rational_Scale'(numerator => 3, denominator => 2) and then
         scales.text_scale_factor =
           Guiyom.Rational_Scale'(numerator => 3, denominator => 2) and then
         scales.font_scale =
           Guiyom.Rational_Scale'(numerator => 9, denominator => 4) and then
         Guiyom.Widget.Window.Tester.is_layout_pending (fixture.window),
         "A text-scale transition must reach Widgets and schedule relayout.");
    end;

    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (fixture.window);
    bar.set_progress ((completed => 40, total => 100));
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.is_paint_pending (fixture.window),
       "An equal progress update must be a no-op.");

    bar.set_progress ((completed => 41, total => 100));
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_paint_pending (fixture.window),
       "A changed progress update must schedule repaint work.");

    bar.set_progress ((completed => 50, total => 100));
    widget.all.draw (light_batch);
    declare
      track : constant Guiyom.Render_Commands.Command :=
        nth_round_rect (light_batch, 1);
      fill : constant Guiyom.Render_Commands.Command :=
        nth_round_rect (light_batch, 2);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         track.rr_fill_color =
           light_theme.palette.control_bg(Guiyom.Theme.Normal) and then
         fill.rr_fill_color =
           light_theme.palette.primary_bg(Guiyom.Theme.Normal),
         "Light Theme colors must be observed at draw time.");
    end;

    fixture.window.set_theme (dark_theme);
    widget.all.measure (UNBOUNDED_CONSTRAINTS);
    dark_measure := widget.all.get_measure_result;
    widget.all.draw (dark_batch);
    declare
      track : constant Guiyom.Render_Commands.Command :=
        nth_round_rect (dark_batch, 1);
      fill : constant Guiyom.Render_Commands.Command :=
        nth_round_rect (dark_batch, 2);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         dark_measure = light_measure and then
         track.rr_fill_color =
           dark_theme.palette.control_bg(Guiyom.Theme.Normal) and then
         fill.rr_fill_color =
           dark_theme.palette.primary_bg(Guiyom.Theme.Normal),
         "Theme revisions must update colors without changing equal metrics.");
    end;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_theme_and_noop_update;

  procedure test_prepared_scalar_candidate
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Prepared renames Guiyom.Widget.Progress_Bar.Prepared;
    use type Prepared.Candidate_Access;
    use type Guiyom.Rect;
    root, widget : Guiyom.Widget.Widget_Access := null;
    bar : Guiyom.Widget.Progress_Bar.Progress_Bar_Access := null;
    item : Prepared.Candidate_Access := null;
    token : Guiyom.Widget.Lock_Token;
    locked, settlement_attempted, cleanup_attempted : Boolean := False;
    boundary_uncertain : Boolean := False;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    constraints : Guiyom.Measure_Constraints := UNBOUNDED_CONSTRAINTS;
    allocation : Guiyom.Rect := (0, 0, 48, 50);
    expected : Guiyom.Measure_Result;
    refs_widget : Natural;
    rejected : Boolean;

    procedure unlock is
    begin
      if locked then
        locked := False;
        boundary_uncertain := True;
        Guiyom.Widget.release (token);
        boundary_uncertain := False;
      end if;
    end unlock;

    procedure lock is
    begin
      root.acquire (token);
      locked := True;
    end lock;

    procedure settle is
    begin
      unlock;
      if not boundary_uncertain and then item /= null and then
        not settlement_attempted
      then
        settlement_attempted := True;
        Prepared.settle (item.all);
        Prepared.dispose (item);
      end if;
    end settle;

    procedure capture (visible : Boolean := True) is
    begin
      item := Prepared.create;
      settlement_attempted := False;
      lock;
      Prepared.capture_locked
        (item.all, bar, root, root, allocation, constraints, visible);
      unlock;
      Prepared.prepare (item.all);
    end capture;

    procedure cleanup is
    begin
      if cleanup_attempted then return; end if;
      cleanup_attempted := True;
      settle;
      if boundary_uncertain or else item /= null then return; end if;
      if root /= null then Guiyom.Widget.destroy (root); end if;
      bar := null;
      widget := null;
    end cleanup;
  begin
    root := Guiyom.Widget.Tester.create_root_endpoint_probe;
    bar := Guiyom.Widget.Progress_Bar.create;
    widget := Guiyom.Widget.Widget_Access(bar);
    root.add_child (widget);
    refs_widget :=
      Guiyom.Widget.Tester.active_reference_count_for_test (widget.all);
    for variant in 0 .. 3 loop
      definition.metrics.indicator_extent :=
        (case variant is
           when 0 => 0,
           when 1 => 7,
           when 2 => Guiyom.Extent'Last / 4,
           when others => Guiyom.Extent'Last);
      Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
      for size in 0 .. 31 loop
        allocation := (3, 5, Guiyom.Coord(size), Guiyom.Coord(size + variant));
        constraints.horizontal.minimum := Guiyom.Extent(variant * 7);
        constraints.vertical.minimum := Guiyom.Extent(variant * 5);
        widget.measure (constraints);
        widget.arrange (allocation);
        expected := widget.get_measure_result;
        capture;
        Prepared.prepare_measurement (item.all, constraints);
        Prepared.prepare_publication (item.all, constraints);
        Prepared.set_allocation (item.all, allocation);
        lock;
        Clair.Test.Assertions.assert_true
          (reporter, Prepared.is_current_locked (item.all) and then
           Prepared.prepared_measurement (item.all) = expected,
           "Scalar Progress_Bar stages match legacy minima and saturating metrics.");
        Prepared.publish_locked (item.all);
        unlock;
        settle;
        Clair.Test.Assertions.assert_true
          (reporter, widget.get_geometry = allocation and then
           widget.get_measure_result = expected and then
           Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) =
             refs_widget,
           "Scalar publication preserves exact geometry and candidate retain balance.");
      end loop;
    end loop;

    -- Stage misuse must fail without publishing derived output.
    for misuse in 0 .. 5 loop
      capture;
      rejected := False;
      begin
        case misuse is
          when 0 => Prepared.prepare (item.all);
          when 1 => Prepared.prepare_publication (item.all, constraints);
          when 2 =>
            Prepared.prepare_measurement (item.all, constraints);
            Prepared.prepare_measurement (item.all, constraints);
          when 3 =>
            Prepared.prepare_measurement (item.all, constraints);
            Prepared.prepare_publication (item.all, constraints);
            Prepared.prepare_publication (item.all, constraints);
          when 4 =>
            Prepared.set_allocation (item.all, allocation);
            Prepared.set_allocation (item.all, allocation);
          when others =>
            Prepared.set_allocation (item.all, (0, 0, -1, 0));
        end case;
      exception
        when Program_Error | Constraint_Error => rejected := True;
      end;
      settle;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then widget.get_geometry = allocation and then
         widget.get_measure_result = expected and then
         Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) =
           refs_widget,
         "Invalid scalar stage ordering must preserve committed output and release holds.");
    end loop;

    capture;
    Prepared.set_allocation (item.all, allocation);
    definition.palette.border := Guiyom.COLOR_TRANSPARENT;
    Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
    lock;
    Clair.Test.Assertions.assert_true
      (reporter, not Prepared.is_current_locked (item.all),
       "Even equal-metric Theme revision changes reject captured scalar authority.");
    unlock;
    settle;

    capture (False);
    lock;
    Clair.Test.Assertions.assert_true
      (reporter, Prepared.is_current_locked (item.all),
       "An inherited-hidden scalar witness remains eligible without allocation.");
    Prepared.publish_locked (item.all);
    unlock;
    settle;
    Clair.Test.Assertions.assert_true
      (reporter, widget.get_geometry = allocation and then
       widget.get_measure_result = expected,
       "Inherited-hidden publication must retain prior visible geometry unchanged.");
    cleanup;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.save_occurrence (primary, failure);
        begin cleanup; exception when others => null; end;
        Ada.Exceptions.reraise_occurrence (primary);
      end;
  end test_prepared_scalar_candidate;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Progress state and repeated lifecycle",
       test_state_contract_and_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Progress measurement and render geometry",
       test_measure_and_render_geometry'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Progress extreme ratio arithmetic",
       test_extreme_ratio_arithmetic'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Progress Theme and no-op update",
       test_theme_and_noop_update'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Prepared Progress_Bar scalar lifecycle and stages",
       test_prepared_scalar_candidate'access);
  end run;

end Tests.Progress_Bar;

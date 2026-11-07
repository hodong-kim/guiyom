-- ============================================================================
-- tests-tooltip_scale_stress.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Session.Tester;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Theme.Guiyom;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Interfaces;
with System;

package body Tests.Tooltip_Scale_Stress is

  use type Guiyom.Coord;
  use type Guiyom.Rational_Scale;
  use type Guiyom.Widget.Button.Button_Access;
  use type Interfaces.Integer_64;
  use type System.Address;

  function byte_character (value : Natural) return Character is
  begin
    return Character'val (value);
  end byte_character;

  procedure dispatch_motion
    (window : Guiyom.Widget.Window.Handle;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord)
  is
    ev : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Motion,
       source => Guiyom.Events.Synthetic_Input,
       motion => (x => x, y => y),
       others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Motion, ev'access);
  end dispatch_motion;

  procedure dispatch_press
    (window : Guiyom.Widget.Window.Handle;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord)
  is
    ev : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       source => Guiyom.Events.Synthetic_Input,
       button => (x => x, y => y, which => Guiyom.Events.Left, others => <>),
       others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Button_Press, ev'access);
  end dispatch_press;

  procedure dispatch_release
    (window : Guiyom.Widget.Window.Handle;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord)
  is
    ev : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Release,
       source => Guiyom.Events.Synthetic_Input,
       button => (x => x, y => y, which => Guiyom.Events.Left, others => <>),
       others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Button_Release, ev'access);
  end dispatch_release;

  procedure dispatch_focus_in (window : Guiyom.Widget.Window.Handle)
  is
    ev : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Focus_In, ev'access);
  end dispatch_focus_in;

  procedure dispatch_scale_change
    (window      : Guiyom.Widget.Window.Handle;
     sequence    : Guiyom.Window_Surface_Observation_Sequence;
     numerator   : Interfaces.Integer_32;
     denominator : Interfaces.Integer_32)
  is
    ev : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Window_Resize,
       resize =>
         (observation =>
            (source_generation => 0, rejected_show_revision => 0,
            sequence => sequence,
             display_scale_numerator => numerator,
             display_scale_denominator => denominator,
             text_scale_factor_numerator => 1,
             text_scale_factor_denominator => 1,
             logical_extent_available => True,
             logical_width => 640,
             logical_height => 480,
             physical_extent_available => True,
             physical_width =>
               Interfaces.Integer_64(640) * Interfaces.Integer_64(numerator) /
               Interfaces.Integer_64(denominator),
             physical_height =>
               Interfaces.Integer_64(480) * Interfaces.Integer_64(numerator) /
               Interfaces.Integer_64(denominator),
             presentation_available => True,
             applied_size_control_revision => 0)),
       others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Window_Resize, ev'access);
  end dispatch_scale_change;

  procedure test_boundary_text_and_size_suppression
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source  : Guiyom.Widget.Button.Button_Access := null;
    source_widget : Guiyom.Widget.Widget_Access := null;
    initialized : Boolean := False;
    exact_bound : constant String (1 .. 1_024) := (others => 'x');
    malformed   : constant String :=
      [byte_character (16#C2#), 'A'];
    localized   : constant String :=
      "Fallback: " &
      [byte_character (16#EA#), byte_character (16#B0#), byte_character (16#80#)] &
      " / " &
      [byte_character (16#D8#), byte_character (16#A7#),
       byte_character (16#D9#), byte_character (16#84#)] &
      " / " &
      [byte_character (16#D7#), byte_character (16#90#)] &
      " / " &
      [byte_character (16#F0#), byte_character (16#9F#),
       byte_character (16#98#), byte_character (16#80#)];
    rejected : Boolean := False;
    view_address : System.Address := System.NULL_ADDRESS;
    active : Boolean := False;
    rect   : Guiyom.Rect := (0, 0, 0, 0);

    procedure cleanup is
    begin
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      elsif source /= null then
        Guiyom.Widget.Button.destroy (source);
      end if;
      source := null;
      source_widget := null;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(640),
                    height => Guiyom.Extent(2_000)),
                 title               => "Tooltip bounds");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 640, height => 2_000));
    window.set_visible (True);
    source := Guiyom.Widget.Button.create ("Boundary source");
    source_widget := Guiyom.Widget.Widget_Access(source);
    source.set_tooltip_text (exact_bound);
    window.add_child (source_widget);
    source.arrange ((x => 20, y => 20, width => 100, height => 30));
    dispatch_motion (window, 30, 30);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_text_for_test (window) = exact_bound,
       "An exact 1,024-byte Tooltip must publish without truncation when complete content fits.");
    view_address := Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window);

    rejected := False;
    begin
      source.set_tooltip_text (malformed);
    exception
      when Constraint_Error => rejected := True;
    end;
    Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_text_for_test (window) = exact_bound,
       "Malformed active replacement must preserve the complete committed Tooltip.");

    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 0, height => 0));
    Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) = view_address,
       "A zero-area Window must suppress Tooltip publication while retaining the reusable private view.");

    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 24, height => 400));
    source.arrange ((x => 1, y => 1, width => 20, height => 20));
    source.set_tooltip_text ("narrow");
    dispatch_motion (window, 2, 2);
    Guiyom.Widget.Window.Tester.capture_tooltip_geometry_for_test
      (window, active, rect);
    Clair.Test.Assertions.assert_true
      (reporter,
       active and then rect.x >= 0 and then rect.y >= 0 and then
       rect.x + rect.width <= 24 and then rect.y + rect.height <= 400,
       "A very narrow Window must keep complete Tooltip geometry inside presentation bounds.");

    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 8));
    source.arrange ((x => 1, y => 1, width => 20, height => 4));
    source.set_tooltip_text ("complete content cannot fit this short Window");
    dispatch_motion (window, 2, 2);
    Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Tester.tooltip_text_for_test (source.all) =
         "complete content cannot fit this short Window",
       "Insufficient height must suppress rather than truncate committed Tooltip content.");

    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 640, height => 480));
    source.arrange ((x => 20, y => 20, width => 100, height => 30));
    source.set_tooltip_text (localized);
    dispatch_motion (window, 30, 30);
    Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_text_for_test (window) = localized and then
       Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) = view_address,
       "Localized bidi/fallback-font text must keep complete UTF-8 content and reuse the private view.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_boundary_text_and_size_suppression;

  procedure test_light_dark_fractional_scales
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source  : Guiyom.Widget.Button.Button_Access := null;
    source_widget : Guiyom.Widget.Widget_Access := null;
    initialized : Boolean := False;
    view_address : System.Address := System.NULL_ADDRESS;
    active : Boolean := False;
    rect   : Guiyom.Rect := (0, 0, 0, 0);
    sequence : Guiyom.Window_Surface_Observation_Sequence := 0;

    type Scale_Case is record
      numerator   : Guiyom.Positive_64;
      denominator : Guiyom.Positive_64;
    end record;
    scales : constant array (Positive range 1 .. 5) of Scale_Case :=
      [(1, 1), (5, 4), (3, 2), (7, 4), (2, 1)];

    procedure cleanup is
    begin
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      elsif source /= null then
        Guiyom.Widget.Button.destroy (source);
      end if;
      source := null;
      source_widget := null;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;

    procedure exercise_theme (theme : Guiyom.Theme.Definition) is
    begin
      window.set_theme (theme);
      for item of scales loop
        sequence := Guiyom.Window_Surface_Observation_Sequence'succ (sequence);
        dispatch_scale_change
          (window,
           sequence,
           Interfaces.Integer_32(item.numerator),
           Interfaces.Integer_32(item.denominator));
        Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (window);
        Guiyom.Widget.Window.Tester.capture_tooltip_geometry_for_test
          (window, active, rect);
        Clair.Test.Assertions.assert_true
          (reporter,
           source.get_scales.display_scale =
             (item.numerator, item.denominator) and then
           active and then
           Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) =
             view_address and then
           Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 1 and then
           rect.x >= 0 and then rect.y >= 0 and then
           rect.x + rect.width <= 640 and then rect.y + rect.height <= 480,
           "Tooltip must preserve one bounded presentation across canonical fractional scales.");
      end loop;
    end exercise_theme;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(640),
                    height => Guiyom.Extent(480)),
                 title               => "Tooltip scales");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 640, height => 480));
    window.set_visible (True);
    source := Guiyom.Widget.Button.create ("Scale source");
    source_widget := Guiyom.Widget.Widget_Access(source);
    source.set_tooltip_text ("fractional scale Tooltip");
    window.add_child (source_widget);
    source.arrange ((x => 20, y => 20, width => 100, height => 30));
    dispatch_motion (window, 30, 30);
    view_address := Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window);

    exercise_theme (Guiyom.Theme.Guiyom.light);
    exercise_theme (Guiyom.Theme.Guiyom.dark);

    cleanup;
  exception
    when others => cleanup; raise;
  end test_light_dark_fractional_scales;

  procedure test_large_tree_target_locality
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    target  : Guiyom.Widget.Button.Button_Access := null;
    target_widget : Guiyom.Widget.Widget_Access := null;
    initialized : Boolean := False;
    view_address : System.Address := System.NULL_ADDRESS;

    procedure cleanup is
    begin
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      elsif target /= null then
        Guiyom.Widget.Button.destroy (target);
      end if;
      target := null;
      target_widget := null;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(800),
                    height => Guiyom.Extent(600)),
                 title               => "Tooltip large tree");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 800, height => 600));
    window.set_visible (True);

    for index in 1 .. 2_048 loop
      declare
        item : constant Guiyom.Widget.Button.Button_Access :=
          Guiyom.Widget.Button.create ("Dormant");
        widget : constant Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(item);
      begin
        item.set_tooltip_text ("dormant metadata");
        window.add_child (widget);
        item.arrange
          ((x => 1_000 + Guiyom.Coord(index mod 10),
            y => 1_000 + Guiyom.Coord(index / 10),
            width => 20, height => 20));
      end;
    end loop;

    window.set_theme (Guiyom.Theme.Guiyom.dark);
    dispatch_motion (window, 700, 500);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) =
         System.NULL_ADDRESS and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 0,
       "Dormant Tooltip metadata in a large tree must not create Window presentation during Theme or empty-target routing.");

    target := Guiyom.Widget.Button.create ("Target");
    target_widget := Guiyom.Widget.Widget_Access(target);
    target.set_tooltip_text ("only routed target");
    window.add_child (target_widget);
    target.arrange ((x => 20, y => 20, width => 100, height => 30));
    dispatch_motion (window, 30, 30);
    view_address := Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_source_address_for_test (window) =
         target.all'address and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 1,
       "Large-tree Tooltip work must remain target-local with one active source and one private overlay.");

    window.set_theme (Guiyom.Theme.Guiyom.light);
    Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) = view_address and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 1,
       "Theme reconciliation in a large dormant tree must reuse only the active Tooltip presentation.");

    target := null;
    target_widget := null;
    cleanup;
  exception
    when others => cleanup; raise;
  end test_large_tree_target_locality;

  procedure test_hundred_thousand_transition_balance
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source  : Guiyom.Widget.Button.Button_Access := null;
    source_widget : Guiyom.Widget.Widget_Access := null;
    initialized : Boolean := False;
    view_address : System.Address := System.NULL_ADDRESS;

    procedure cleanup is
    begin
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      elsif source /= null then
        Guiyom.Widget.Button.destroy (source);
      end if;
      source := null;
      source_widget := null;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "Tooltip stress");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 240));
    window.set_visible (True);
    source := Guiyom.Widget.Button.create ("Stress source");
    source_widget := Guiyom.Widget.Widget_Access(source);
    source.set_tooltip_text ("alpha");
    window.add_child (source_widget);
    source.arrange ((x => 20, y => 20, width => 100, height => 30));
    dispatch_motion (window, 30, 30);
    view_address := Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window);

    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (window);
    for iteration in 1 .. 100_000 loop
      dispatch_motion
        (window,
         21 + Guiyom.Coord(iteration mod 70),
         21 + Guiyom.Coord(iteration mod 8));
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.is_paint_pending (window) and then
       Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) = view_address and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 1 and then
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all) = 2,
       "100,000 unchanged same-source motions must request no redraw and preserve one view with balanced hover/Tooltip retains.");

    for iteration in 1 .. 100_000 loop
      case iteration mod 4 is
        when 0 =>
          dispatch_motion (window, 30, 30);
        when 1 =>
          if (iteration / 4) mod 2 = 0 then
            source.set_tooltip_text ("alpha");
          else
            source.set_tooltip_text ("beta");
          end if;
          Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (window);
        when 2 =>
          dispatch_press (window, 30, 30);
          dispatch_release (window, 30, 30);
        when others =>
          dispatch_motion (window, 30, 30);
      end case;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) = view_address and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 1 and then
       source.is_focused and then
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all) = 3,
       "100,000 mixed same-source replace/retire/reactivate transitions must " &
       "preserve one view, the independent pointer-acquired focus retain, " &
       "and balanced hover/Tooltip ownership.");

    dispatch_motion (window, 300, 200);
    Clair.Test.Assertions.assert_true
      (reporter,
       source.is_focused and then
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all) = 1,
       "Final pointer retirement must release hover and active Tooltip retains " &
       "while preserving semantic focus ownership.");

    window.request_widget_focus (null);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all),
       0,
       "Explicit focus retirement must release the remaining independent " &
       "focus retain.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_hundred_thousand_transition_balance;

  procedure test_concurrent_mutation_and_routing
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source  : Guiyom.Widget.Button.Button_Access := null;
    source_widget : Guiyom.Widget.Widget_Access := null;
    initialized : Boolean := False;
    focus_baseline_refs : Natural := 0;
    window_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;

    protected failure_state is
      procedure mark_failed;
      function failed return Boolean;
    private
      value : Boolean := False;
    end failure_state;

    protected body failure_state is
      procedure mark_failed is
      begin
        value := True;
      end mark_failed;

      function failed return Boolean is
      begin
        return value;
      end failed;
    end failure_state;

    procedure cleanup is
    begin
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      elsif source /= null then
        Guiyom.Widget.Button.destroy (source);
      end if;
      source := null;
      source_widget := null;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "Tooltip concurrency");
    window_handle := window.get_handle;
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 240));
    window.set_visible (True);
    source := Guiyom.Widget.Button.create ("Concurrent source");
    source_widget := Guiyom.Widget.Widget_Access(source);
    source.set_tooltip_text ("initial");
    window.add_child (source_widget);
    source.arrange ((x => 20, y => 20, width => 100, height => 30));
    dispatch_focus_in (window);
    window.request_widget_focus (source_widget);
    -- Pointer activity over the empty root retires the focus-triggered Tooltip
    -- while preserving Focus' independent liveness ownership. This gives the
    -- concurrent test a clean non-Tooltip reference baseline.
    dispatch_motion (window, 300, 200);
    focus_baseline_refs :=
      Guiyom.Widget.Tester.active_reference_count_for_test (source.all);

    declare
      task type Mutator is
        entry wait;
      end Mutator;
      task type Router is
        entry wait;
      end Router;

      task body Mutator is
      begin
        begin
          for iteration in 1 .. 20_000 loop
            case iteration mod 3 is
              when 0 => source.set_tooltip_text ("");
              when 1 => source.set_tooltip_text ("alpha");
              when others => source.set_tooltip_text ("beta");
            end case;
          end loop;
        exception
          when others => failure_state.mark_failed;
        end;
        accept wait;
      end Mutator;

      task body Router is
      begin
        begin
          for iteration in 1 .. 20_000 loop
            declare
              routed_event : constant Guiyom.Events.Event :=
                (kind      => Guiyom.Events.Mouse_Motion,
                 window_id => window_handle,
                 source    => Guiyom.Events.Synthetic_Input,
                 motion    =>
                   (x => 21 + Guiyom.Coord(iteration mod 70),
                    y => 21 + Guiyom.Coord(iteration mod 8)),
                 others    => <>);
            begin
              Guiyom.Session.Widget_Bridge.enqueue_event
                (session, routed_event);
              Guiyom.Session.Tester.process_event_queue_opportunity_for_test
                (session);
            end;

            if iteration mod 8 = 0 then
              window.request_widget_focus (source_widget);
            end if;
          end loop;
        exception
          when others => failure_state.mark_failed;
        end;
        accept wait;
      end Router;

      mutator_worker : Mutator;
      router_worker  : Router;
    begin
      mutator_worker.wait;
      router_worker.wait;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       not failure_state.failed,
       "Concurrent Tooltip mutation versus pointer/focus routing must not fail or deadlock.");

    source.set_tooltip_text ("final committed");
    dispatch_motion (window, 30, 30);
    Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_text_for_test (window) =
         "final committed" and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 1 and then
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all) =
         focus_baseline_refs + 2,
       "Concurrent stress must converge to one complete committed Tooltip with exactly hover plus active-source ownership above the focus baseline; active=" &
         Boolean'Image (Guiyom.Widget.Window.Tester.tooltip_active_for_test (window)) &
         ", text=" & Guiyom.Widget.Window.Tester.tooltip_text_for_test (window) &
         ", overlays=" & Natural'Image (Guiyom.Widget.Window.Tester.overlay_count_for_test (window)) &
         ", refs=" & Natural'Image (Guiyom.Widget.Tester.active_reference_count_for_test (source.all)) &
         ", focus_baseline=" & Natural'Image (focus_baseline_refs));

    dispatch_motion (window, 300, 200);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all),
       focus_baseline_refs,
       "Concurrent stress pointer retirement must release Tooltip/hover retains back to the independent focus baseline.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_concurrent_mutation_and_routing;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip exact-bound localized and size suppression",
       test_boundary_text_and_size_suppression'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip Light Dark and fractional-scale reuse",
       test_light_dark_fractional_scales'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip large-tree target locality",
       test_large_tree_target_locality'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip 100000 transition ownership balance",
       test_hundred_thousand_transition_balance'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip concurrent mutation and routing",
       test_concurrent_mutation_and_routing'access);
  end run;

end Tests.Tooltip_Scale_Stress;

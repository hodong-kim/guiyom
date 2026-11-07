-- ============================================================================
-- tests-scroll_bar_repeat_cadence.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with GNAT.OS_Lib;
with Ada.Text_IO;
with Ada.Exceptions;

with Ada.Environment_Variables;
with Ada.Real_Time;
with Clair.Event_Loop;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Event_Loop_Test_Support;
with Guiyom.Events;
with System;
with System.Address_To_Access_Conversions;
with Guiyom.Session;
with Guiyom.Session.Event_Source;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Scroll_Bar;
with Guiyom.Widget.Scroll_Bar.Tester;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;

package body Tests.Scroll_Bar_Repeat_Cadence is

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


  use type Ada.Real_Time.Time;
  use type Clair.Status.Code;
  use type Clair.Event_Loop.Source_Handle;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Tester.Time_Sample_Array_Access;

  DEFAULT_CYCLES        : constant Positive := 40;
  DEFAULT_HOLD_MS       : constant Positive := 1_500;
  MAX_CYCLES            : constant Positive := 200;
  MIN_HOLD_MS           : constant Positive := 700;
  MAX_HOLD_MS           : constant Positive := 5_000;
  CYCLES_ENV            : constant String :=
    "GUIYOM_SCROLL_REPEAT_CADENCE_CYCLES";
  HOLD_MS_ENV           : constant String :=
    "GUIYOM_SCROLL_REPEAT_CADENCE_HOLD_MS";
  CONTROL_ONLY_ENV      : constant String :=
    "GUIYOM_SCROLL_REPEAT_CADENCE_CONTROL_ONLY";

  MAX_SAMPLES_PER_HOLD  : constant Positive := 128;
  MAX_AGGREGATE_SAMPLES : constant Positive :=
    MAX_CYCLES * MAX_SAMPLES_PER_HOLD;

  type Duration_Array is array (Positive range <>) of Duration;
  type Natural_Access is access all Natural;

  HEARTBEAT_INTERVAL_MS : constant Clair.Event_Loop.Milliseconds := 10;
  MAX_HEARTBEATS_PER_HOLD : constant Positive := 256;

  type Heartbeat_Context is record
    samples : Guiyom.Widget.Tester.Time_Sample_Array_Access := null;
    count   : Natural_Access := null;
  end record;

  package Heartbeat_Context_Conversions is new
    System.Address_To_Access_Conversions (Heartbeat_Context);
  subtype Heartbeat_Context_Access is
    Heartbeat_Context_Conversions.Object_Pointer;
  use type Heartbeat_Context_Access;

  function on_heartbeat
    (source  : access constant Clair.Event_Loop.Source_Handle;
     context : System.Address) return Clair.Status.Code
  with Convention => C;

  function on_heartbeat
    (source  : access constant Clair.Event_Loop.Source_Handle;
     context : System.Address) return Clair.Status.Code
  is
    state : constant Heartbeat_Context_Access :=
      Heartbeat_Context_Conversions.To_Pointer (context);
  begin
    if source = null or else
       source.all = Clair.Event_Loop.NULL_SOURCE or else
       state = null or else
       state.samples = null or else
       state.count = null
    then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    if state.count.all = state.samples.all'length then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    state.count.all := state.count.all + 1;
    state.samples.all
      (state.samples.all'first + state.count.all - 1) :=
        Ada.Real_Time.Clock;
    return Clair.Status.OK;
  exception
    when others =>
      return Clair.Status.CALLBACK_FAILED;
  end on_heartbeat;

  task type Independent_Heartbeat_Task
    (samples : Guiyom.Widget.Tester.Time_Sample_Array_Access;
     count   : Natural_Access) is
    entry start;
    entry stop;
    entry shutdown;
  end Independent_Heartbeat_Task;

  task body Independent_Heartbeat_Task is
    use Ada.Real_Time;
    interval : constant Time_Span :=
      To_Time_Span (Duration(HEARTBEAT_INTERVAL_MS) / 1_000.0);
    stopping : Boolean := False;

    procedure record_sample is
    begin
      if samples = null or else count = null then
        raise Program_Error with
          "independent heartbeat requires live sample storage";
      end if;
      if count.all = samples.all'length then
        raise Program_Error with
          "independent heartbeat sample capacity exceeded";
      end if;
      count.all := count.all + 1;
      samples.all(samples.all'first + count.all - 1) := Clock;
    end record_sample;
  begin
    while not stopping loop
      select
        accept shutdown;
        stopping := True;
      or
        accept start do
          if samples = null or else count = null then
            raise Program_Error with
              "independent heartbeat start requires sample storage";
          end if;
          count.all := 0;
        end start;

        declare
          active    : Boolean := True;
          next_tick : Time := Clock + interval;
        begin
          while active and then not stopping loop
            select
              accept stop;
              active := False;
            or
              accept shutdown;
              active   := False;
              stopping := True;
            or
              delay until next_tick;
              record_sample;
              next_tick := Clock + interval;
            end select;
          end loop;
        end;
      end select;
    end loop;
  end Independent_Heartbeat_Task;

  function configured_positive
    (name          : String;
     default_value : Positive;
     minimum       : Positive;
     maximum       : Positive) return Positive
  is
    value : Positive;
  begin
    if not Ada.Environment_Variables.exists (name) then
      return default_value;
    end if;

    begin
      value := Positive'value (Ada.Environment_Variables.value (name));
    exception
      when Constraint_Error =>
        raise Program_Error with name & " must be a positive integer";
    end;

    if value < minimum or else value > maximum then
      raise Program_Error with
        name & " must be in" & minimum'image & " .." & maximum'image;
    end if;

    return value;
  end configured_positive;

  CYCLE_COUNT : constant Positive := configured_positive
    (CYCLES_ENV, DEFAULT_CYCLES, 1, MAX_CYCLES);
  HOLD_MS : constant Positive := configured_positive
    (HOLD_MS_ENV, DEFAULT_HOLD_MS, MIN_HOLD_MS, MAX_HOLD_MS);

  procedure require_ok
    (status  : Clair.Status.Code;
     message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message;
    end if;
  end require_ok;

  procedure sort_prefix
    (values : in out Duration_Array;
     count  : Natural) is
  begin
    if count < 2 then
      return;
    end if;

    for i in 2 .. count loop
      declare
        current : constant Duration := values(i);
        j       : Positive := i;
      begin
        while j > 1 and then values(j - 1) > current loop
          values(j) := values(j - 1);
          j := j - 1;
        end loop;
        values(j) := current;
      end;
    end loop;
  end sort_prefix;

  function percentile_index
    (count      : Positive;
     percentile : Positive) return Positive is
  begin
    return Positive'Min
      (count,
       Positive((count * percentile + 99) / 100));
  end percentile_index;

  procedure test_minimal_task_heartbeat_control
    (reporter : in out Clair.Test.Reporter.Context)
  is
    samples : aliased Guiyom.Widget.Tester.Time_Sample_Array :=
      [1 .. MAX_HEARTBEATS_PER_HOLD => Ada.Real_Time.Time_First];
    sample_count : aliased Natural := 0;
    heartbeat : Independent_Heartbeat_Task
      (samples'unchecked_access, sample_count'unchecked_access);
    shutdown_done : Boolean := False;

    aggregate : Duration_Array (1 .. MAX_AGGREGATE_SAMPLES) :=
      [others => 0.0];
    aggregate_count : Natural := 0;
    global_max : Duration := 0.0;

    procedure shutdown is
    begin
      if shutdown_done then
        return;
      end if;
      heartbeat.shutdown;
      shutdown_done := True;
    exception
      when Tasking_Error =>
        shutdown_done := True;
    end shutdown;
  begin
    Clair.Test.Reporter.info
      (reporter,
       "H3 minimal Ada heartbeat control: cycles=" & CYCLE_COUNT'image &
       ", hold_ms=" & HOLD_MS'image &
       ", no initialized Guiyom Session/Window/Event Loop state.");

    for cycle in 1 .. CYCLE_COUNT loop
      declare
        cycle_max : Duration := 0.0;
      begin
        sample_count := 0;
        heartbeat.start;
        delay Duration(HOLD_MS) / 1_000.0;
        heartbeat.stop;

        Clair.Test.Assertions.assert_true
          (reporter,
           sample_count >= 2,
           "H3 control must capture independent Ada heartbeat samples.");

        for i in 2 .. sample_count loop
          declare
            interval : constant Duration :=
              Ada.Real_Time.To_Duration (samples(i) - samples(i - 1));
          begin
            Clair.Test.Assertions.assert_true
              (reporter,
               interval > 0.0,
               "H3 control timestamps must remain strictly monotonic.");
            if aggregate_count = aggregate'length then
              raise Program_Error with
                "H3 control aggregate sample capacity exceeded";
            end if;
            aggregate_count := aggregate_count + 1;
            aggregate(aggregate_count) := interval;
            cycle_max := Duration'Max (cycle_max, interval);
          end;
        end loop;

        global_max := Duration'Max (global_max, cycle_max);
        Clair.Test.Reporter.info
          (reporter,
           "H3 control cycle" & cycle'image &
           ": samples=" & sample_count'image &
           ", max_gap=" & Duration'image(cycle_max) & "s");
      end;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       aggregate_count > 0,
       "H3 control must collect heartbeat intervals.");

    declare
      sorted : Duration_Array (1 .. aggregate_count) :=
        aggregate(1 .. aggregate_count);
      total : Duration := 0.0;
      le_030 : Natural := 0;
      le_050 : Natural := 0;
      le_100 : Natural := 0;
      gt_100 : Natural := 0;
    begin
      sort_prefix (sorted, aggregate_count);
      for i in sorted'range loop
        total := total + sorted(i);
        if sorted(i) <= 0.030 then
          le_030 := le_030 + 1;
        elsif sorted(i) <= 0.050 then
          le_050 := le_050 + 1;
        elsif sorted(i) <= 0.100 then
          le_100 := le_100 + 1;
        else
          gt_100 := gt_100 + 1;
        end if;
      end loop;

      Clair.Test.Reporter.info
        (reporter,
         "H3 control intervals=" & aggregate_count'image &
         ", mean=" & Duration'image(total / aggregate_count) &
         "s, p50=" &
         Duration'image(sorted(percentile_index(aggregate_count, 50))) &
         "s, p95=" &
         Duration'image(sorted(percentile_index(aggregate_count, 95))) &
         "s, p99=" &
         Duration'image(sorted(percentile_index(aggregate_count, 99))) &
         "s, max=" & Duration'image(global_max) & "s");
      Clair.Test.Reporter.info
        (reporter,
         "H3 control distribution: <=30ms=" & le_030'image &
         ", 30-50ms=" & le_050'image &
         ", 50-100ms=" & le_100'image &
         ", >100ms=" & gt_100'image);
    end;

    shutdown;
  exception
    when others =>
      shutdown;
      raise;
  end test_minimal_task_heartbeat_control;

  procedure test_real_time_repeat_cadence
    (reporter : in out Clair.Test.Reporter.Context)
  is
    main_loop : aliased Clair.Event_Loop.Context;
    session   : aliased Guiyom.Session.Context;
    source    : Guiyom.Session.Event_Source.Context;
    window    : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    window_widget : Guiyom.Widget.Widget_Access := null;
    context   : aliased Guiyom.Widget.Scroll.Context;
    bar       : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    widget    : Guiyom.Widget.Widget_Access := null;
    observer  : Guiyom.Widget.Widget_Access := null;

    main_loop_initialized : Boolean := False;
    session_initialized   : Boolean := False;
    source_registered     : Boolean := False;
    observer_attached     : Boolean := False;
    cleanup_completed     : Boolean := False;

    samples : aliased Guiyom.Widget.Tester.Time_Sample_Array :=
      [1 .. MAX_SAMPLES_PER_HOLD => Ada.Real_Time.Time_First];
    sample_count : aliased Natural := 0;
    heartbeat_samples : aliased Guiyom.Widget.Tester.Time_Sample_Array :=
      [1 .. MAX_HEARTBEATS_PER_HOLD => Ada.Real_Time.Time_First];
    heartbeat_count : aliased Natural := 0;
    heartbeat_probe : aliased Heartbeat_Context :=
      (samples => heartbeat_samples'unchecked_access,
       count   => heartbeat_count'unchecked_access);

    independent_samples : aliased Guiyom.Widget.Tester.Time_Sample_Array :=
      [1 .. MAX_HEARTBEATS_PER_HOLD => Ada.Real_Time.Time_First];
    independent_count : aliased Natural := 0;
    independent_heartbeat : Independent_Heartbeat_Task
      (independent_samples'unchecked_access,
       independent_count'unchecked_access);
    independent_shutdown : Boolean := False;

    aggregate : Duration_Array (1 .. MAX_AGGREGATE_SAMPLES) :=
      [others => 0.0];
    aggregate_count : Natural := 0;
    first_delay_min : Duration := Duration'Last;
    first_delay_max : Duration := 0.0;
    first_delay_sum : Duration := 0.0;
    heartbeat_global_max : Duration := 0.0;
    independent_heartbeat_global_max : Duration := 0.0;
    h1_action_gap_count : Natural := 0;
    h1_action_gap_with_heartbeat_over_50ms : Natural := 0;
    h1_action_gap_with_heartbeat_under_30ms : Natural := 0;
    h2_action_gap_with_independent_over_50ms : Natural := 0;
    h2_action_gap_with_independent_under_30ms : Natural := 0;

    press : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       source => Guiyom.Events.Synthetic_Input,
       button => (x => 6, y => 95, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Release,
       source => Guiyom.Events.Synthetic_Input,
       button => (x => 6, y => 95, which => Guiyom.Events.Left, others => <>),
       others => <>);

    function max_overlapping_gap
      (source     : Guiyom.Widget.Tester.Time_Sample_Array;
       count      : Natural;
       started_at : Ada.Real_Time.Time;
       ended_at   : Ada.Real_Time.Time) return Duration
    is
      result : Duration := 0.0;
    begin
      if count < 2 then
        return result;
      end if;

      for i in 2 .. count loop
        if source(i) >= started_at and then
           source(i - 1) <= ended_at
        then
          result := Duration'Max
            (result,
             Ada.Real_Time.To_Duration
               (source(i) - source(i - 1)));
        end if;
      end loop;
      return result;
    end max_overlapping_gap;

    scroll_cleanup_started : Boolean := False;
    scroll_cleanup_finished : Boolean := False;
    procedure cleanup is
      status : Clair.Status.Code;
      pragma unreferenced (status);
    begin
      if scroll_cleanup_finished then
        return;
      elsif scroll_cleanup_started then
        raise Program_Error with "Scroll fixture cleanup already failed";
      end if;
      scroll_cleanup_started := True;
      if cleanup_completed then
        return;
      end if;

      if not independent_shutdown then
        begin
          independent_heartbeat.shutdown;
        exception
          when Tasking_Error =>
            null;
        end;
        independent_shutdown := True;
      end if;

      if observer_attached and then observer /= null then
        context.detach (observer);
        observer_attached := False;
      end if;

      if observer /= null then
        Guiyom.Widget.destroy (observer);
        observer := null;
      end if;

      if window_widget /= null then
        Guiyom.Widget.release_live (window_widget);
        window_widget := null;
      end if;

      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
        window := Guiyom.Widget.Window.NULL_HANDLE;
      end if;
      bar := null;
      widget := null;

      if source_registered then
        status := Guiyom.Event_Loop_Test_Support.unregister_or_fail_stop (source);
        source_registered := False;
      end if;

      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;

      if main_loop_initialized then
        status := Clair.Event_Loop.finalize (main_loop);
        main_loop_initialized := False;
      end if;
      scroll_cleanup_finished := True;
      cleanup_completed := True;
    end cleanup;

    status : Clair.Status.Code;
  begin
    status := Clair.Event_Loop.initialize (main_loop);
    require_ok (status, "repeat cadence event loop initialize failed");
    main_loop_initialized := True;

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    source_registered := True; -- Cleanup obligation includes failed registration.
    status := Guiyom.Session.Event_Source.register
      (self       => source,
       event_loop => main_loop'unchecked_access,
       session    => session'unchecked_access);
    require_ok (status, "repeat cadence Session event source registration failed");

    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 160, height => 120),
       title               => "Scroll repeat cadence observation");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (window, (x => 0, y => 0, width => 160, height => 120));

    context.set_geometry
      (viewport_extent => 100,
       content_extent  => 100_000);
    context.set_line_step (1);

    bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical, context'unchecked_access);
    widget := Guiyom.Widget.Widget_Access(bar);
    window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test (window);
    window_widget.all.add_child (widget);
    widget.all.arrange ((x => 0, y => 0, width => 12, height => 100));
    Guiyom.Widget.release_live (window_widget);
    window_widget := null;

    observer := Guiyom.Widget.Tester.create_root_endpoint_probe
      (paint_timestamp_samples => samples'unchecked_access,
       paint_timestamp_count   => sample_count'access);
    context.attach (observer);
    observer_attached := True;

    Clair.Test.Reporter.info
      (reporter,
       "Real-time Scroll_Bar cadence observation: cycles=" &
       CYCLE_COUNT'image & ", hold_ms=" & HOLD_MS'image &
       ", bounded synchronous timestamp capacity=" &
       MAX_SAMPLES_PER_HOLD'image & " per hold, heartbeat_ms=" &
       Natural(HEARTBEAT_INTERVAL_MS)'image & ".");

    for cycle in 1 .. CYCLE_COUNT loop
      declare
        first_delay : Duration;
        sustained_max : Duration := 0.0;
        repeat_active : Boolean := False;
        pointer_valid : Boolean := False;
      begin
        context.set_offset (10_000);
        sample_count := 0;
        heartbeat_count := 0;
        independent_count := 0;
        independent_heartbeat.start;

        declare
          heartbeat_timer : Clair.Event_Loop.Source_Handle :=
            Clair.Event_Loop.NULL_SOURCE;
          stop_timer : Clair.Event_Loop.Source_Handle :=
            Clair.Event_Loop.NULL_SOURCE;
          stop_handler : aliased Guiyom.Event_Loop_Test_Support.Stop_Context;
        begin
          status := Clair.Event_Loop.add_timer
            (self             => main_loop,
             interval         => HEARTBEAT_INTERVAL_MS,
             callback         => on_heartbeat'access,
             callback_context => heartbeat_probe'address,
             one_shot         => False,
             source           => heartbeat_timer);
          require_ok (status, "repeat cadence heartbeat timer registration failed");

          Guiyom.Widget.Window.Tester.dispatch_event_for_test
            (window, Guiyom.Events.Mouse_Button_Press, press'access);

          stop_handler.main_loop := main_loop'unchecked_access;
          status := Clair.Event_Loop.add_timer
            (self     => main_loop,
             interval => Clair.Event_Loop.Milliseconds(HOLD_MS),
             callback         => Guiyom.Event_Loop_Test_Support.stop_callback'access,
         callback_context => stop_handler'address,
             one_shot => True,
             source   => stop_timer);
          require_ok (status, "repeat cadence stop timer registration failed");

          status := Clair.Event_Loop.run (main_loop);
          require_ok (status, "repeat cadence event loop run failed");

          status := Clair.Event_Loop.remove (main_loop, heartbeat_timer);
          require_ok (status, "repeat cadence heartbeat timer removal failed");
        end;
        independent_heartbeat.stop;

        Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
          (bar.all, repeat_active, pointer_valid);

        Guiyom.Widget.Window.Tester.dispatch_event_for_test
          (window, Guiyom.Events.Mouse_Button_Release, release'access);

        Clair.Test.Assertions.assert_true
          (reporter,
           repeat_active and then pointer_valid,
           "Held arrow must remain in active repeat ownership until release.");
        Clair.Test.Assertions.assert_true
          (reporter,
           sample_count >= 3,
           "Real-time observation must capture immediate action plus repeat samples.");
        Clair.Test.Assertions.assert_true
          (reporter,
           heartbeat_count >= 2,
           "H1 observation must capture independent Event Loop heartbeat callbacks.");
        Clair.Test.Assertions.assert_true
          (reporter,
           independent_count >= 2,
           "H2 observation must capture independent Ada-task heartbeat callbacks.");

        declare
          cycle_heartbeat_max : Duration := 0.0;
          cycle_independent_max : Duration := 0.0;
        begin
          for i in 2 .. heartbeat_count loop
            cycle_heartbeat_max := Duration'Max
              (cycle_heartbeat_max,
               Ada.Real_Time.To_Duration
                 (heartbeat_samples(i) - heartbeat_samples(i - 1)));
          end loop;
          for i in 2 .. independent_count loop
            cycle_independent_max := Duration'Max
              (cycle_independent_max,
               Ada.Real_Time.To_Duration
                 (independent_samples(i) - independent_samples(i - 1)));
          end loop;

          heartbeat_global_max :=
            Duration'Max (heartbeat_global_max, cycle_heartbeat_max);
          independent_heartbeat_global_max :=
            Duration'Max
              (independent_heartbeat_global_max, cycle_independent_max);
        end;

        first_delay := Ada.Real_Time.To_Duration (samples(2) - samples(1));
        first_delay_min := Duration'Min (first_delay_min, first_delay);
        first_delay_max := Duration'Max (first_delay_max, first_delay);
        first_delay_sum := first_delay_sum + first_delay;

        for i in 3 .. sample_count loop
          declare
            interval : constant Duration :=
              Ada.Real_Time.To_Duration (samples(i) - samples(i - 1));
          begin
            Clair.Test.Assertions.assert_true
              (reporter,
               interval > 0.0,
               "Captured repeat timestamps must remain strictly monotonic.");

            if aggregate_count = aggregate'length then
              raise Program_Error with
                "repeat cadence aggregate sample capacity exceeded";
            end if;
            aggregate_count := aggregate_count + 1;
            aggregate(aggregate_count) := interval;
            sustained_max := Duration'Max (sustained_max, interval);

            if interval > 0.100 then
              declare
                heartbeat_gap : constant Duration :=
                  max_overlapping_gap
                    (heartbeat_samples,
                     heartbeat_count,
                     samples(i - 1),
                     samples(i));
                independent_gap : constant Duration :=
                  max_overlapping_gap
                    (independent_samples,
                     independent_count,
                     samples(i - 1),
                     samples(i));
              begin
                h1_action_gap_count := h1_action_gap_count + 1;
                if heartbeat_gap > 0.050 then
                  h1_action_gap_with_heartbeat_over_50ms :=
                    h1_action_gap_with_heartbeat_over_50ms + 1;
                end if;
                if heartbeat_gap < 0.030 then
                  h1_action_gap_with_heartbeat_under_30ms :=
                    h1_action_gap_with_heartbeat_under_30ms + 1;
                end if;
                if independent_gap > 0.050 then
                  h2_action_gap_with_independent_over_50ms :=
                    h2_action_gap_with_independent_over_50ms + 1;
                end if;
                if independent_gap < 0.030 then
                  h2_action_gap_with_independent_under_30ms :=
                    h2_action_gap_with_independent_under_30ms + 1;
                end if;

                Clair.Test.Reporter.info
                  (reporter,
                   "H2 candidate cycle" & cycle'image &
                   ": action_gap=" & Duration'image(interval) &
                   "s, event_loop_heartbeat_max=" &
                   Duration'image(heartbeat_gap) &
                   "s, independent_task_heartbeat_max=" &
                   Duration'image(independent_gap) & "s");
              end;
            end if;
          end;
        end loop;

        Clair.Test.Reporter.info
          (reporter,
           "cycle" & cycle'image &
           ": actions=" & sample_count'image &
           ", first_delay=" & Duration'image(first_delay) &
           "s, sustained_max=" & Duration'image(sustained_max) & "s");
      end;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       aggregate_count > 0,
       "Cadence observation must collect sustained-repeat intervals.");

    declare
      sorted : Duration_Array (1 .. aggregate_count) :=
        aggregate(1 .. aggregate_count);
      total : Duration := 0.0;
      le_060 : Natural := 0;
      le_075 : Natural := 0;
      le_100 : Natural := 0;
      le_150 : Natural := 0;
      gt_150 : Natural := 0;
    begin
      sort_prefix (sorted, aggregate_count);
      for i in sorted'range loop
        total := total + sorted(i);
        if sorted(i) <= 0.060 then
          le_060 := le_060 + 1;
        elsif sorted(i) <= 0.075 then
          le_075 := le_075 + 1;
        elsif sorted(i) <= 0.100 then
          le_100 := le_100 + 1;
        elsif sorted(i) <= 0.150 then
          le_150 := le_150 + 1;
        else
          gt_150 := gt_150 + 1;
        end if;
      end loop;

      Clair.Test.Reporter.info
        (reporter,
         "sustained intervals=" & aggregate_count'image &
         ", mean=" &
         Duration'image(total / aggregate_count) &
         "s, p50=" &
         Duration'image(sorted(percentile_index(aggregate_count, 50))) &
         "s, p95=" &
         Duration'image(sorted(percentile_index(aggregate_count, 95))) &
         "s, p99=" &
         Duration'image(sorted(percentile_index(aggregate_count, 99))) &
         "s, max=" & Duration'image(sorted(aggregate_count)) & "s");

      Clair.Test.Reporter.info
        (reporter,
         "distribution: <=60ms=" & le_060'image &
         ", 60-75ms=" & le_075'image &
         ", 75-100ms=" & le_100'image &
         ", 100-150ms=" & le_150'image &
         ", >150ms=" & gt_150'image);

      Clair.Test.Reporter.info
        (reporter,
         "H1 correlation: action_gaps_over_100ms=" &
         h1_action_gap_count'image &
         ", with_overlapping_heartbeat_over_50ms=" &
         h1_action_gap_with_heartbeat_over_50ms'image &
         ", with_overlapping_heartbeat_under_30ms=" &
         h1_action_gap_with_heartbeat_under_30ms'image &
         ", heartbeat_global_max=" &
         Duration'image(heartbeat_global_max) & "s");

      Clair.Test.Reporter.info
        (reporter,
         "H2 correlation: action_gaps_over_100ms=" &
         h1_action_gap_count'image &
         ", with_independent_task_over_50ms=" &
         h2_action_gap_with_independent_over_50ms'image &
         ", with_independent_task_under_30ms=" &
         h2_action_gap_with_independent_under_30ms'image &
         ", independent_task_global_max=" &
         Duration'image(independent_heartbeat_global_max) & "s");

      Clair.Test.Reporter.info
        (reporter,
         "first-repeat delay: mean=" &
         Duration'image(first_delay_sum / CYCLE_COUNT) &
         "s, min=" & Duration'image(first_delay_min) &
         "s, max=" & Duration'image(first_delay_max) & "s");
    end;

    independent_heartbeat.shutdown;
    independent_shutdown := True;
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
            context.close_observers (closed);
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
  end test_real_time_repeat_cadence;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    if Ada.Environment_Variables.exists (CONTROL_ONLY_ENV) then
      Clair.Test.Reporter.run_scenario
        (reporter,
         "Minimal Ada task heartbeat control",
         test_minimal_task_heartbeat_control'access);
    else
      Clair.Test.Reporter.run_scenario
        (reporter,
         "Scroll Bar real-time repeat cadence observation",
         test_real_time_repeat_cadence'access);
    end if;
  end run;

end Tests.Scroll_Bar_Repeat_Cadence;

-- ============================================================================
-- tests-thread_stress.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Environment_Variables;
with Clair.Test.Assertions;
with System.Storage_Elements;
with System.Address_To_Access_Conversions;
with Clair.Event_Loop;
with Clair.Process;
with Clair.Status;
with Guiyom.Events;
with Guiyom.Widget.Window;
with Guiyom.Widget.Button;
with Guiyom.Widget.Thread_Stress_Surface;
with Guiyom.Widget;
with Guiyom.Session;
with Guiyom.Session.Tester;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.Event_Source;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Widget_Address_Testing;
with Ada.Numerics.Discrete_Random;
with Ada.Real_Time;
with Ada.Unchecked_Deallocation;
with Guiyom.Event_Loop_Test_Support;
with Guiyom.Widget.Window.Tester;

package body Tests.Thread_Stress is

  use type Guiyom.Coord;
  use type Clair.Status.Code;

  procedure require_ok
    (status  : Clair.Status.Code;
     message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message;
    end if;
  end require_ok;

  NUM_WORKERS : constant := 1000;
  OBSERVE_FIRST_FRAME : constant Boolean := False;
  DEFAULT_STRESS_DURATION_MS : constant Clair.Event_Loop.Milliseconds := 1_000;
  TS05B_SOAK_ENV : constant String := "GUIYOM_THREAD_STRESS_SOAK_SECONDS";
  TS05B_MAX_SOAK_SECONDS : constant Natural := 3_600;
  TS05B_SYNTHETIC_POINTER_ENV : constant String :=
    "GUIYOM_THREAD_STRESS_SYNTHETIC_POINTER";
  TS05B_PROBE_READY_BOUND : constant Duration := 10.0;
  TS05B_POINTER_PROBE_BOUND : constant Duration := 5.0;
  WORKER_YIELD_INTERVAL : constant Positive := 4;
  WORKER_SHUTDOWN_TIMEOUT : constant Duration := 30.0;
  WORKER_ABORT_TIMEOUT    : constant Duration := 5.0;

  type Native_Ready_Context is limited record
    main_loop : Clair.Event_Loop.Context_Access;
    window    : Guiyom.Widget.Window.Handle;
    deadline  : Ada.Real_Time.Time;
  end record;

  package Ready_Conversions is new
    System.Address_To_Access_Conversions (Native_Ready_Context);

  function native_ready_callback
    (source : access constant Clair.Event_Loop.Source_Handle;
     context : System.Address) return Clair.Status.Code
    with Convention => C;

  function native_ready_callback
    (source : access constant Clair.Event_Loop.Source_Handle;
     context : System.Address) return Clair.Status.Code
  is
    use type Ada.Real_Time.Time;
    pragma unreferenced (source);
    state : constant Ready_Conversions.Object_Pointer :=
      Ready_Conversions.To_Pointer (context);
  begin
    if (Guiyom.Widget.Window.Tester.has_native_size (state.window) and then
        not Guiyom.Widget.Window.Tester.is_layout_pending (state.window)) or else
       Ada.Real_Time.Clock >= state.deadline
    then
      return Clair.Event_Loop.quit (state.main_loop.all);
    end if;
    return Clair.Status.OK;
  exception
    when others =>
      return Clair.Status.CALLBACK_FAILED;
  end native_ready_callback;

  function configured_stress_duration_ms return Clair.Event_Loop.Milliseconds
  is
    seconds : Natural;
  begin
    if not Ada.Environment_Variables.exists (TS05B_SOAK_ENV) then
      return DEFAULT_STRESS_DURATION_MS;
    end if;

    begin
      seconds := Natural'value
        (Ada.Environment_Variables.value (TS05B_SOAK_ENV));
    exception
      when Constraint_Error =>
        raise Program_Error with
          "Thread_Stress soak duration must be an integer number of seconds";
    end;

    if seconds = 0 or else seconds > TS05B_MAX_SOAK_SECONDS then
      raise Program_Error with
        "Thread_Stress soak duration must be in 1 .." &
        TS05B_MAX_SOAK_SECONDS'image & " seconds";
    end if;

    return Clair.Event_Loop.Milliseconds (seconds * 1_000);
  end configured_stress_duration_ms;

  STRESS_DURATION_MS : constant Clair.Event_Loop.Milliseconds :=
    configured_stress_duration_ms;
  TS05B_SOAK_MODE : constant Boolean :=
    Ada.Environment_Variables.exists (TS05B_SOAK_ENV);
  TS05B_SYNTHETIC_POINTER_MODE : constant Boolean :=
    Ada.Environment_Variables.exists (TS05B_SYNTHETIC_POINTER_ENV);

  -- Global atomic flag for signaling graceful thread termination.
  is_shutting_down : Boolean := False with atomic;

  -- Worker tasks cannot propagate exceptions to the caller directly.
  -- This flag converts any worker-side exception into an explicit test
  -- assertion after the task scope is joined.
  worker_failed : Boolean := False with atomic;

  protected type Worker_Coordinator is
    procedure reset;
    procedure note_started;
    entry wait_until_started;
    procedure release_workers;
    entry wait_for_release;
    procedure note_probe_ready;
    entry wait_until_probe_ready;
    procedure release_probe_workers;
    entry wait_for_probe_release;
    procedure note_completed
      (has_failed     : Boolean;
       mutation_count : Natural);
    entry wait_until_complete;

    function started_count return Natural;
    function completed_count return Natural;
    function failed_count return Natural;
    function probe_ready_count return Natural;
    function participating_count return Natural;
    function total_mutation_count return Natural;
    function minimum_mutation_count return Natural;
  private
    started           : Natural := 0;
    completed         : Natural := 0;
    failed            : Natural := 0;
    probe_ready       : Natural := 0;
    participating     : Natural := 0;
    total_mutations   : Natural := 0;
    minimum_mutations : Natural := 0;
    released          : Boolean := False;
    probe_released    : Boolean := False;
  end Worker_Coordinator;

  protected body Worker_Coordinator is
    procedure reset is
    begin
      started           := 0;
      completed         := 0;
      failed            := 0;
      probe_ready       := 0;
      participating     := 0;
      total_mutations   := 0;
      minimum_mutations := 0;
      released          := False;
      probe_released    := False;
    end reset;

    procedure note_started is
    begin
      started := started + 1;
    end note_started;

    entry wait_until_started when started = NUM_WORKERS is
    begin
      null;
    end wait_until_started;

    procedure release_workers is
    begin
      released := True;
    end release_workers;

    entry wait_for_release when released is
    begin
      null;
    end wait_for_release;

    procedure note_probe_ready is
    begin
      probe_ready := probe_ready + 1;
    end note_probe_ready;

    entry wait_until_probe_ready when probe_ready + failed = NUM_WORKERS is
    begin
      null;
    end wait_until_probe_ready;

    procedure release_probe_workers is
    begin
      probe_released := True;
    end release_probe_workers;

    entry wait_for_probe_release when probe_released is
    begin
      null;
    end wait_for_probe_release;

    procedure note_completed
      (has_failed     : Boolean;
       mutation_count : Natural) is
    begin
      if mutation_count > 0 then
        participating := participating + 1;
      end if;

      total_mutations := total_mutations + mutation_count;
      if completed = 0 or else mutation_count < minimum_mutations then
        minimum_mutations := mutation_count;
      end if;

      completed := completed + 1;
      if has_failed then
        failed := failed + 1;
      end if;
    end note_completed;

    entry wait_until_complete when completed = NUM_WORKERS is
    begin
      null;
    end wait_until_complete;

    function started_count return Natural is
    begin
      return started;
    end started_count;

    function completed_count return Natural is
    begin
      return completed;
    end completed_count;

    function failed_count return Natural is
    begin
      return failed;
    end failed_count;

    function probe_ready_count return Natural is
    begin
      return probe_ready;
    end probe_ready_count;

    function participating_count return Natural is
    begin
      return participating;
    end participating_count;

    function total_mutation_count return Natural is
    begin
      return total_mutations;
    end total_mutation_count;

    function minimum_mutation_count return Natural is
    begin
      return minimum_mutations;
    end minimum_mutation_count;
  end Worker_Coordinator;

  coordinator : Worker_Coordinator;

  -----------------------------------------------------------------------------
  -- Background worker tasks for concurrent UI state mutation.
  -----------------------------------------------------------------------------

  -- Defines the spectrum of aggressive mutations used to stress thread-safe
  -- GUI state access, rendering snapshot isolation, backend command ingress,
  -- and deferred resource reclamation.
  type Action_Kind is
    (Mutate_Geometry,
     Mutate_Text,
     -- Exercise layout mutation without hierarchy removal.
     Mutate_Layout,
     Mutate_Lifecycle);

  package Action_Rand is new Ada.Numerics.Discrete_Random (Action_Kind);

  subtype Size_Range is Integer range 10 .. 300;
  package Size_Rand is new Ada.Numerics.Discrete_Random (Size_Range);

  task type UI_Worker is
    -- Limit per-task stack usage for large worker counts.
    pragma storage_size (256 * 1024);

    entry start
      (surface_addr : System.Storage_Elements.Integer_Address;
       task_id      : Integer);
  end UI_Worker;

  type UI_Worker_Access is access UI_Worker;

  procedure free_worker is new Ada.Unchecked_Deallocation
    (Object => UI_Worker,
     Name   => UI_Worker_Access);

  task body UI_Worker is
    surface : Guiyom.Widget.Thread_Stress_Surface.Surface_Access;
    btn     : Guiyom.Widget.Button.Button_Access;
    w : Integer;
    h : Integer;
    act   : Action_Kind;
    local_id : Integer;
    mutation_count : Natural := 0;
    iteration : Natural := 0;

    act_gen  : Action_Rand.Generator;
    size_gen : Size_Rand.Generator;
  begin
    accept start
      (surface_addr : System.Storage_Elements.Integer_Address;
       task_id      : Integer)
    do
      surface := Guiyom.Widget.Thread_Stress_Surface.Surface_Access
        (Guiyom.Widget_Address_Testing.to_widget
           (System.Storage_Elements.to_address (surface_addr)));

      Action_Rand.reset (act_gen, task_id);
      Size_Rand.reset (size_gen, task_id);
      local_id := task_id;
    end start;

    coordinator.note_started;
    coordinator.wait_for_release;

    begin
      -- Allocate a dedicated child widget for this specific worker to mutate.
      btn := Guiyom.Widget.Button.create ("Worker " & local_id'image);

      -- Hierarchy mutation: safe insertion across thread boundaries.
      surface.add_child (Guiyom.Widget.Widget_Access(btn));

      -- Execute high-frequency stochastic mutations on UI spatial, logical,
      -- and lifecycle parameters to evaluate thread-safety mechanisms.
      loop
        exit when is_shutting_down;
        exit when
          not (TS05B_SOAK_MODE or else TS05B_SYNTHETIC_POINTER_MODE)
          and then iteration >= 10_000;

        iteration := iteration + 1;
        act       := Action_Rand.random (act_gen);

        case act is
          when Mutate_Geometry =>
            -- [Invariant 1 & 2] Lock boundary and render snapshot validation.
            w := Size_Rand.random (size_gen);
            h := Size_Rand.random (size_gen) / 2 + 30;

            -- Widget geometry is logical.  The renderer applies the Surface
            -- display scale exactly once at the logical-to-physical boundary.
            btn.arrange
              (Guiyom.Rect'
                 (x      => Guiyom.Coord(Size_Rand.random (size_gen)),
                  y      => Guiyom.Coord(Size_Rand.random (size_gen)),
                  width  => Guiyom.Coord(w),
                  height => Guiyom.Coord(h)));

            btn.repaint;

          when Mutate_Text =>
            -- [Invariant 4] Triggers Deferred_Layout_Destruction (Lifetime).
            btn.set_text ("Stressed " & Size_Rand.random (size_gen)'image);

          when Mutate_Layout =>
            -- [Invariant 1] Stress persistent logical layout state without
            -- mutating the hierarchy.
            btn.set_size_policy
              (Guiyom.preferred_size
                 (width  => Guiyom.Extent(Size_Rand.random (size_gen)),
                  height => Guiyom.Extent(Size_Rand.random (size_gen))));

          when Mutate_Lifecycle =>
            -- [Invariant 3] Validate command marshaling and native ownership
            -- by rapidly injecting visibility changes into the MPSC ingress.
            btn.set_visible (not btn.is_visible);

        end case;

        -- Count only a mutation that returned successfully.
        mutation_count := mutation_count + 1;

        if mutation_count = 1 then
          -- A release barrier proves task admission, not actual scheduling.
          -- Record the first successful mutation for every worker, then hold
          -- it at the second gate. The timed barrage starts only after all
          -- 1000 workers have demonstrated real participation.
          coordinator.note_probe_ready;
          coordinator.wait_for_probe_release;
        end if;

        -- Periodic yielding preserves scheduler interleavings while avoiding
        -- one thousand timer wakeups after every individual mutation.
        if iteration mod WORKER_YIELD_INTERVAL = 0 then
          delay 0.001;
        end if;
      end loop;

      coordinator.note_completed
        (has_failed     => False,
         mutation_count => mutation_count);
    exception
      when e : others =>
        worker_failed := True;
        coordinator.note_completed
          (has_failed     => True,
           mutation_count => mutation_count);
        pragma unreferenced (e);
    end;
  end UI_Worker;

  -----------------------------------------------------------------------------
  -- Scenario Runner
  -----------------------------------------------------------------------------
  procedure test_multi_domain_thread_stress_barrage
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Ada.Real_Time.Time;

    main_loop : aliased Clair.Event_Loop.Context;
    session   : aliased Guiyom.Session.Context;
    win : Guiyom.Widget.Window.Handle;
    surface : Guiyom.Widget.Thread_Stress_Surface.Surface_Access;
    probe : Guiyom.Widget.Button.Button_Access;

    PROBE_RECT : constant Guiyom.Rect :=
      (x => 24, y => 24, width => 160, height => 48);

    main_loop_initialized : Boolean := False;
    session_initialized   : Boolean := False;
    cleanup_completed     : Boolean := False;
    event_source          : Guiyom.Session.Event_Source.Context;
    status                : Clair.Status.Code;
    pointer_probe_active    : Boolean := False with atomic;
    pointer_probe_timed_out : Boolean := False with atomic;

    task type Pointer_Probe_Watchdog is
      entry start;
    end Pointer_Probe_Watchdog;

    task body Pointer_Probe_Watchdog is
    begin
      accept start;

      declare
        deadline : constant Ada.Real_Time.Time :=
          Ada.Real_Time.Clock +
          Ada.Real_Time.To_Time_Span (TS05B_POINTER_PROBE_BOUND);
      begin
        while pointer_probe_active and then
              Ada.Real_Time.Clock < deadline
        loop
          delay 0.01;
        end loop;
      end;

      if pointer_probe_active then
        pointer_probe_timed_out := True;
        is_shutting_down        := True;
      end if;
    end Pointer_Probe_Watchdog;

    type Worker_Array is array (Positive range <>) of UI_Worker_Access;

    function all_workers_terminated (workers : Worker_Array) return Boolean is
    begin
      for worker of workers loop
        if worker /= null and then not worker.all'terminated then
          return False;
        end if;
      end loop;
      return True;
    end all_workers_terminated;

    procedure abort_workers (workers : Worker_Array) is
    begin
      for worker of workers loop
        if worker /= null and then not worker.all'terminated then
          abort worker.all;
        end if;
      end loop;
    end abort_workers;

    procedure wait_for_worker_termination
      (workers  : Worker_Array;
       timeout  : Duration;
       all_done : out Boolean)
    is
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (timeout);
    begin
      loop
        all_done := all_workers_terminated (workers);
        exit when all_done or else Ada.Real_Time.Clock >= deadline;
        delay 0.01;
      end loop;
    end wait_for_worker_termination;

    procedure reclaim_workers (workers : in out Worker_Array) is
    begin
      for worker of workers loop
        if worker /= null then
          if not worker.all'terminated then
            raise Program_Error with
              "Thread_Stress attempted to reclaim a live worker";
          end if;
          free_worker (worker);
        end if;
      end loop;
    end reclaim_workers;

    procedure terminate_failed_stress_process
    is
      message : constant String :=
        "Thread_Stress workers remained live after abort: started=" &
        coordinator.started_count'image &
        ", completed=" & coordinator.completed_count'image &
        ", failed=" & coordinator.failed_count'image &
        ", remaining=" &
        Natural'image (NUM_WORKERS - coordinator.completed_count);
    begin
      Clair.Test.Reporter.record_assertion_failure (reporter, message);
      Clair.Process.exit_process (Clair.Process.EXIT_FAILURE);
    end terminate_failed_stress_process;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if main_loop_initialized then
        declare
          remove_status : constant Clair.Status.Code :=
            Guiyom.Event_Loop_Test_Support.unregister_or_fail_stop (event_source);
          pragma unreferenced (remove_status);
        begin
          null;
        end;
      end if;

      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;

      if session_initialized then
        Guiyom.Session.Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;

      if main_loop_initialized then
        declare
          finalize_status : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (main_loop);
          pragma unreferenced (finalize_status);
        begin
          null;
        end;
        main_loop_initialized := False;
      end if;
    end cleanup;
  begin
    is_shutting_down := False;
    worker_failed    := False;
    coordinator.reset;

    status := Clair.Event_Loop.initialize (main_loop);
    require_ok (status, "thread stress event loop initialize failed");
    main_loop_initialized := True;

    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(800),
                 height => Guiyom.Extent(600)),
              title               => "Thread-Safe GUI State Stress Test");

    -- Window has one root-content child.  The test-only surface accepts the
    -- Window allocation but preserves manually assigned child geometry when
    -- text, visibility, or weight changes invalidate layout.
    surface := Guiyom.Widget.Thread_Stress_Surface.create;
    win.add_child (Guiyom.Widget.Widget_Access(surface));

    probe := Guiyom.Widget.Button.create ("Layout probe");
    surface.add_child (Guiyom.Widget.Widget_Access(probe));
    probe.arrange (PROBE_RECT);

    -- Both operations must reach the real root layout path.  The geometry
    -- assertion after warmup catches a regression to direct Window children,
    -- where every visible child is expanded to the full client area.
    probe.set_size_policy
      (Guiyom.preferred_size
         (width  => Guiyom.Extent(PROBE_RECT.width),
          height => Guiyom.Extent(PROBE_RECT.height)));
    probe.set_text ("Layout invalidation probe");

    status := Guiyom.Session.Event_Source.register
      (self       => event_source,
       event_loop => main_loop'unchecked_access,
       session    => session'unchecked_access);
    require_ok (status, "thread stress event source registration failed");

    -- Exercise the visible native path. Worker admission requires an actual
    -- Surface observation and completed root layout, not elapsed warmup time.
    win.set_activation_mode (Guiyom.No_Activate);
    win.set_visible (True);

    declare
      dummy_timer : Clair.Event_Loop.Source_Handle;
      ready : aliased Native_Ready_Context :=
        (main_loop => main_loop'unchecked_access,
         window => win,
         deadline => Ada.Real_Time."+"
           (Ada.Real_Time.Clock, Ada.Real_Time.To_Time_Span (2.0)));
      remove_status : Clair.Status.Code;
    begin
      status := Clair.Event_Loop.add_timer
        (self     => main_loop,
         interval => 10,
         callback         => native_ready_callback'access,
         callback_context => ready'address,
         one_shot => False,
         source   => dummy_timer);
      require_ok (status, "thread stress warmup timer registration failed");

      status := Clair.Event_Loop.run (main_loop);
      remove_status := Clair.Event_Loop.remove (main_loop, dummy_timer);
      require_ok (status, "thread stress warmup event loop run failed");
      require_ok (remove_status, "thread stress warmup timer removal failed");
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.has_native_size (win) and then
       not Guiyom.Widget.Window.Tester.is_layout_pending (win),
       "Thread_Stress requires observed native size and completed layout " &
       "within two seconds before worker mutation; realized=" &
       Boolean'Image (Guiyom.Widget.Window.Tester.is_realized (win)) &
       ", native_size=" &
       Boolean'Image (Guiyom.Widget.Window.Tester.has_native_size (win)) &
       ", layout_pending=" &
       Boolean'Image (Guiyom.Widget.Window.Tester.is_layout_pending (win)));

    declare
      geometry : constant Guiyom.Rect := probe.get_geometry;
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         geometry.x = PROBE_RECT.x and then
           geometry.y = PROBE_RECT.y and then
           geometry.width = PROBE_RECT.width and then
           geometry.height = PROBE_RECT.height,
         "Thread_Stress root layout must preserve freeform child geometry");
    end;

    if OBSERVE_FIRST_FRAME then
      Clair.Test.Reporter.info
      (reporter,
       "Native-ready window shown before worker mutation.");
      delay 1.0;
    end if;

    -- Dispatch N concurrent background worker tasks immediately prior to
    -- main thread execution.
    declare
      -- Enforces deterministic destruction of the timer prior to the manual
      -- finalization of the main_loop.
      dummy_timer : Clair.Event_Loop.Source_Handle
                  := Clair.Event_Loop.NULL_SOURCE;
      stop_handler : aliased Guiyom.Event_Loop_Test_Support.Stop_Context;

      workers : Worker_Array (1 .. NUM_WORKERS) := [others => null];
      workers_completed : Boolean := False;
      workers_terminated : Boolean := False;
    begin
      stop_handler.main_loop := main_loop'unchecked_access;

      Clair.Test.Reporter.info
      (reporter,
       "Spawning" & NUM_WORKERS'image &
         " concurrent workers to mutate all domains.");
      for i in workers'range loop
        workers(i) := new UI_Worker;
        workers(i).start (
          System.Storage_Elements.to_integer
            (Guiyom.Widget_Address_Testing.to_address
               (Guiyom.Widget.Widget_Access(surface))),
          i);
      end loop;

      -- Do not consume the timed stress interval while the runtime is still
      -- creating tasks.  All workers enter the same release barrier first.
      coordinator.wait_until_started;

      if OBSERVE_FIRST_FRAME then
        Clair.Test.Reporter.info
          (reporter,
           "Workers synchronized; releasing first mutation frame.");
      end if;

      if TS05B_SOAK_MODE then
        Clair.Test.Reporter.info
          (reporter,
           "TS-05B manual-interaction soak enabled for" &
           Natural'image (Natural(STRESS_DURATION_MS) / 1_000) &
           " seconds; apply one external interaction class per run.");
      end if;

      if TS05B_SYNTHETIC_POINTER_MODE then
        coordinator.release_workers;

        declare
          probe_ready_observed : Boolean := False;
        begin
          select
            coordinator.wait_until_probe_ready;
            probe_ready_observed := True;
          or
            delay TS05B_PROBE_READY_BOUND;
          end select;

          coordinator.release_probe_workers;

          Clair.Test.Assertions.assert_true
            (reporter,
             probe_ready_observed and then
               coordinator.probe_ready_count = NUM_WORKERS,
             "TS-05B synthetic pointer probe requires all workers ready: " &
               "ready=" & coordinator.probe_ready_count'image &
               ", failed=" & coordinator.failed_count'image);

          if probe_ready_observed and then
             coordinator.probe_ready_count = NUM_WORKERS
          then
            -- Let all synchronized workers enter shared Window LCBS contention
            -- before the main task executes the pointer hit-test path.
            delay 0.01;

            -- The point stays inside the 800x600 stress surface but outside
            -- the generated child bounds, forcing a full child hit-test scan.
            declare
              pointer_event : aliased Guiyom.Events.Event :=
                (kind   => Guiyom.Events.Mouse_Motion,
                 source => Guiyom.Events.Synthetic_Input,
                 motion => (x => 700, y => 550),
                 others => <>);
              started_at : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
              elapsed    : Duration;
              watchdog   : Pointer_Probe_Watchdog;
            begin
              pointer_probe_active    := True;
              pointer_probe_timed_out := False;
              watchdog.start;

              begin
                Guiyom.Widget.Window.Tester.dispatch_event_for_test
                  (win, Guiyom.Events.Mouse_Motion, pointer_event'access);
              exception
                when others =>
                  pointer_probe_active := False;
                  is_shutting_down     := True;
                  raise;
              end;

              pointer_probe_active := False;
              elapsed              := Ada.Real_Time.To_Duration
                (Ada.Real_Time.Clock - started_at);

              Clair.Test.Reporter.info
                (reporter,
                 "TS-05B synthetic pointer dispatch elapsed=" &
                   Duration'image (elapsed) & "s");

              Clair.Test.Assertions.assert_false
                (reporter,
                 pointer_probe_timed_out,
                 "TS-05B synthetic Mouse_Motion exceeded" &
                   Duration'image (TS05B_POINTER_PROBE_BOUND) &
                   "s under 1000-worker shared LCBS contention.");
            end;
          else
            is_shutting_down := True;
          end if;
        end;
      end if;

      if not TS05B_SYNTHETIC_POINTER_MODE then
        declare
          participation_ready : Boolean := False;
        begin
          coordinator.release_workers;

          select
            coordinator.wait_until_probe_ready;
            participation_ready := True;
          or
            delay TS05B_PROBE_READY_BOUND;
          end select;

          -- Release the synchronized first-mutation gate regardless of the
          -- assertion result so timeout/failure cleanup cannot strand tasks.
          coordinator.release_probe_workers;

          Clair.Test.Assertions.assert_true
            (reporter,
             participation_ready and then
               coordinator.probe_ready_count = NUM_WORKERS and then
               coordinator.failed_count = 0,
             "Thread_Stress first-mutation barrier requires every worker: " &
               "ready=" & coordinator.probe_ready_count'image &
               ", failed=" & coordinator.failed_count'image);

          if not participation_ready or else
             coordinator.probe_ready_count /= NUM_WORKERS or else
             coordinator.failed_count /= 0
          then
            is_shutting_down := True;
          end if;
        end;
      end if;

      status := Clair.Event_Loop.add_timer
        (self     => main_loop,
         interval => STRESS_DURATION_MS,
         callback         => Guiyom.Event_Loop_Test_Support.stop_callback'access,
         callback_context => stop_handler'address,
         one_shot => True,
         source   => dummy_timer);
      require_ok (status, "thread stress stop timer registration failed");

      status := Clair.Event_Loop.run (main_loop);
      require_ok (status, "thread stress event loop run failed");

      -- Signal all dependent UI_Worker tasks to terminate gracefully before
      -- waiting for the bounded completion protocol.
      is_shutting_down := True;

      select
        coordinator.wait_until_complete;
        workers_completed := True;
      or
        delay WORKER_SHUTDOWN_TIMEOUT;
      end select;

      if not workers_completed then
        abort_workers (workers);
      end if;

      wait_for_worker_termination
        (workers  => workers,
         timeout  => WORKER_ABORT_TIMEOUT,
         all_done => workers_terminated);

      if not workers_terminated then
        terminate_failed_stress_process;
      end if;

      reclaim_workers (workers);

      Clair.Test.Assertions.assert_true
        (reporter,
         workers_completed,
         "Thread_Stress worker shutdown timed out: started=" &
           coordinator.started_count'image &
           ", completed=" & coordinator.completed_count'image &
           ", failed=" & coordinator.failed_count'image &
           ", remaining=" &
           Natural'image
             (NUM_WORKERS - coordinator.completed_count));

      Clair.Test.Assertions.assert_true
        (reporter,
         coordinator.participating_count = NUM_WORKERS,
         "Thread_Stress requires every released worker to complete at least " &
           "one mutation: participating=" &
           coordinator.participating_count'image &
           ", minimum_mutations=" &
           coordinator.minimum_mutation_count'image &
           ", total_mutations=" &
           coordinator.total_mutation_count'image);

      Clair.Test.Reporter.info
        (reporter,
         "Thread_Stress participation: workers=" &
           coordinator.participating_count'image &
           ", minimum_mutations=" &
           coordinator.minimum_mutation_count'image &
           ", total_mutations=" &
           coordinator.total_mutation_count'image);
    exception
      when others =>
        is_shutting_down := True;
        abort_workers (workers);
        wait_for_worker_termination
          (workers  => workers,
           timeout  => WORKER_ABORT_TIMEOUT,
           all_done => workers_terminated);
        if not workers_terminated then
          terminate_failed_stress_process;
        end if;
        reclaim_workers (workers);
        raise;
    end;

    Clair.Test.Assertions.assert_false
      (reporter,
       worker_failed,
       "Thread_Stress worker tasks must not report exceptions.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.display_recovery_task_start_count (session) = 0
       and then Guiyom.Session.Tester.display_recovery_attempt_count (session) = 0
       and then not Guiyom.Session.Widget_Bridge.get_display (session).
         get_terminal_failure.valid,
       "Thread_Stress must complete without Display terminal failure or recovery");

    cleanup;
    Clair.Test.Reporter.pass
      (reporter,
       "Thread stress terminated successfully.");
  exception
    when others =>
      is_shutting_down := True;
      cleanup;
      raise;
  end test_multi_domain_thread_stress_barrage;

  -----------------------------------------------------------------------------
  -- Public Runner
  -----------------------------------------------------------------------------
  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Multi-domain thread stress barrage",
       test_multi_domain_thread_stress_barrage'access);
  end run;

end Tests.Thread_Stress;

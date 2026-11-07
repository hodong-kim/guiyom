-- ============================================================================
-- tests-diagnostics.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Diagnostics;
with Guiyom.Diagnostics.Session_Control;
with Guiyom.Diagnostics.Tester;
with Guiyom.Display;
with Interfaces;

package body Tests.Diagnostics is

  use type Clair.Status.Code;
  use type Guiyom.Diagnostics.Counter;
  use type Guiyom.Diagnostics.Epoch;
  use type Interfaces.Unsigned_64;

  procedure test_epoch_and_recording
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context     : Guiyom.Diagnostics.Context;
    diagnostics : Guiyom.Display.Release_Diagnostic_Snapshot :=
      (others => <>);
    snapshot    : Guiyom.Diagnostics.Snapshot;
  begin
    snapshot := Guiyom.Diagnostics.capture (context);
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.epoch_id = Guiyom.Diagnostics.NULL_EPOCH and then
       not snapshot.saturated and then
       snapshot.display_backend_crash_count = 0 and then
       not snapshot.maintenance_signal_failed,
       "A new Diagnostics Context must contain an empty snapshot.");

    Guiyom.Diagnostics.start_epoch (context);

    diagnostics.backend_crash_count        := 2;
    diagnostics.callback_failure_count     := 3;
    diagnostics.notification_failure_count := 4;
    diagnostics.terminal_failure           :=
      (valid      => True,
       pending    => True,
       generation => 7,
       code       => -11);
    diagnostics.teardown.valid                   := True;
    diagnostics.teardown.teardown_completed      := True;
    diagnostics.teardown.cleanup_operation_count := 5;

    Guiyom.Diagnostics.record_display_release (context, diagnostics);
    Guiyom.Diagnostics.record_maintenance_signal_failure
      (context, Clair.Status.OK);
    Guiyom.Diagnostics.record_maintenance_signal_failure
      (context, Clair.Status.INTERNAL_ERROR);
    Guiyom.Diagnostics.record_maintenance_signal_failure
      (context, Clair.Status.OUT_OF_MEMORY);

    snapshot := Guiyom.Diagnostics.capture (context);
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.epoch_id = 1 and then
       snapshot.display_backend_crash_count = 2 and then
       snapshot.display_callback_failure_count = 3 and then
       snapshot.display_notification_failure_count = 4 and then
       snapshot.display_terminal_failure.valid and then
       snapshot.display_terminal_failure.pending and then
       snapshot.display_terminal_failure.generation = 7 and then
       snapshot.display_terminal_failure.code = -11 and then
       snapshot.display_teardown.valid and then
       snapshot.display_teardown.teardown_completed and then
       snapshot.display_teardown.cleanup_operation_count = 5 and then
       snapshot.display_teardown_generation = 1 and then
       snapshot.maintenance_signal_failed and then
       snapshot.maintenance_signal_status = Clair.Status.INTERNAL_ERROR,
       "Diagnostics must capture one coherent bounded product snapshot.");

    Guiyom.Diagnostics.start_epoch (context);
    snapshot := Guiyom.Diagnostics.capture (context);
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.epoch_id = 2 and then
       not snapshot.saturated and then
       snapshot.display_backend_crash_count = 0 and then
       snapshot.display_teardown_generation = 0 and then
       not snapshot.display_terminal_failure.valid and then
       not snapshot.display_teardown.valid and then
       not snapshot.maintenance_signal_failed and then
       snapshot.maintenance_signal_status = Clair.Status.OK,
       "Starting a new epoch must reset only per-epoch diagnostics.");
  end test_epoch_and_recording;

  procedure test_independent_contexts
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first       : Guiyom.Diagnostics.Context;
    second      : Guiyom.Diagnostics.Context;
    diagnostics : Guiyom.Display.Release_Diagnostic_Snapshot :=
      (others => <>);
    first_snapshot  : Guiyom.Diagnostics.Snapshot;
    second_snapshot : Guiyom.Diagnostics.Snapshot;
  begin
    Guiyom.Diagnostics.start_epoch (first);
    Guiyom.Diagnostics.start_epoch (second);

    diagnostics.backend_crash_count := 9;
    Guiyom.Diagnostics.record_display_release (first, diagnostics);
    Guiyom.Diagnostics.record_maintenance_signal_failure
      (first, Clair.Status.INTERNAL_ERROR);

    first_snapshot  := Guiyom.Diagnostics.capture (first);
    second_snapshot := Guiyom.Diagnostics.capture (second);

    Clair.Test.Assertions.assert_true
      (reporter,
       first_snapshot.epoch_id = 1 and then
       first_snapshot.display_backend_crash_count = 9 and then
       first_snapshot.maintenance_signal_failed and then
       second_snapshot.epoch_id = 1 and then
       second_snapshot.display_backend_crash_count = 0 and then
       second_snapshot.display_teardown_generation = 0 and then
       not second_snapshot.maintenance_signal_failed,
       "Independent Diagnostics Context objects must not share state.");
  end test_independent_contexts;

  procedure test_saturation (reporter : in out Clair.Test.Reporter.Context)
  is
    epoch_context      : Guiyom.Diagnostics.Context;
    generation_context : Guiyom.Diagnostics.Context;
    diagnostics        : Guiyom.Display.Release_Diagnostic_Snapshot :=
      (others => <>);
    snapshot           : Guiyom.Diagnostics.Snapshot;
  begin
    Guiyom.Diagnostics.Tester.set_epoch
      (epoch_context, Guiyom.Diagnostics.Epoch'last);
    Guiyom.Diagnostics.start_epoch (epoch_context);
    snapshot := Guiyom.Diagnostics.capture (epoch_context);

    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.epoch_id = Guiyom.Diagnostics.Epoch'last and then
       snapshot.saturated,
       "Diagnostics epoch overflow must saturate without wrapping.");

    Guiyom.Diagnostics.start_epoch (generation_context);
    Guiyom.Diagnostics.Tester.set_display_teardown_generation
      (generation_context, Guiyom.Diagnostics.Counter'last);
    diagnostics.backend_crash_count := 1;
    Guiyom.Diagnostics.record_display_release (generation_context, diagnostics);
    snapshot := Guiyom.Diagnostics.capture (generation_context);

    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.display_teardown_generation =
         Guiyom.Diagnostics.Counter'last and then
       snapshot.display_backend_crash_count = 1 and then
       snapshot.saturated,
       "Display diagnostic generation overflow must saturate " &
       "without wrapping.");
  end test_saturation;

  procedure test_test_controls (reporter : in out Clair.Test.Reporter.Context)
  is
    first  : Guiyom.Diagnostics.Context;
    second : Guiyom.Diagnostics.Context;
  begin
    Guiyom.Diagnostics.Tester
      .fail_next_display_recovery_task_allocation (first);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Diagnostics.Session_Control
         .consume_display_recovery_task_allocation_failure (first) and then
       not Guiyom.Diagnostics.Session_Control
         .consume_display_recovery_task_allocation_failure (first) and then
       not Guiyom.Diagnostics.Session_Control
         .consume_display_recovery_task_allocation_failure (second),
       "Diagnostics fault injection must be one-shot and Context-local.");

    Guiyom.Diagnostics.Tester.fail_next_maintenance_wakeup (first);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Diagnostics.Session_Control
         .consume_maintenance_signal_failure (first) and then
       not Guiyom.Diagnostics.Session_Control
         .consume_maintenance_signal_failure (first),
       "Maintenance wakeup fault control must remain one-shot.");

    Guiyom.Diagnostics.Session_Control.record_last_maintenance_processed
      (first, 7);
    Guiyom.Diagnostics.Session_Control.note_display_recovery_task_start (first);
    Guiyom.Diagnostics.Session_Control
      .note_snapshot_recovery_publish_attempt (first, successful => False);
    Guiyom.Diagnostics.Session_Control
      .note_snapshot_recovery_publish_attempt (first, successful => True);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Diagnostics.Tester.last_maintenance_processed (first) = 7
         and then
       Guiyom.Diagnostics.Tester.display_recovery_task_start_count (first) = 1
         and then
       Guiyom.Diagnostics.Tester.snapshot_recovery_publish_attempt_count
         (first) = 2
         and then
       Guiyom.Diagnostics.Tester.snapshot_recovery_publish_success_count
         (first) = 1
         and then
       Guiyom.Diagnostics.Tester.last_maintenance_processed (second) = 0
         and then
       Guiyom.Diagnostics.Tester.display_recovery_task_start_count (second) = 0,
       "Diagnostics test observations must remain bounded and Context-local.");
  end test_test_controls;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Diagnostics epochs reset bounded product state",
       test_epoch_and_recording'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Diagnostics Context objects isolate Session state",
       test_independent_contexts'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Diagnostics counters saturate without wrapping",
       test_saturation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Diagnostics test controls are one-shot and Context-local",
       test_test_controls'access);
  end run;

end Tests.Diagnostics;

-- ============================================================================
-- guiyom-diagnostics.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Diagnostics is




  use type Clair.Status.Code;
  use type Control_Storage.Control_Access;
  use type Test_Control_Storage.Control_Access;

  procedure prepare_storage (self : in out Context) is
    acquire_diagnostic : constant Boolean := self.diagnostic_control.value = null;
    acquire_test : constant Boolean := self.test_state.value = null;
  begin
    Control_Storage.acquire (self.diagnostic_control);
    Test_Control_Storage.acquire (self.test_state);
  exception
    when others =>
      if acquire_test then
        Test_Control_Storage.release (self.test_state);
      end if;
      if acquire_diagnostic then
        Control_Storage.release (self.diagnostic_control);
      end if;
      raise;
  end prepare_storage;

  function diagnostic_control_of (self : Context)
    return not null Control_Storage.Control_Access is
  begin
    if self.diagnostic_control.value = null then
      raise Program_Error with "Guiyom.Diagnostics: storage is not prepared";
    end if;
    return self.diagnostic_control.value;
  end diagnostic_control_of;

  function test_control_of (self : Context)
    return not null Test_Control_Storage.Control_Access is
  begin
    if self.test_state.value = null then
      raise Program_Error with "Guiyom.Diagnostics: test storage is not prepared";
    end if;
    return self.test_state.value;
  end test_control_of;


  procedure saturating_increment
    (value     : in out Counter;
     saturated : in out Boolean) is
  begin
    if value = Counter'last then
      saturated := True;
    else
      value := value + 1;
    end if;
  end saturating_increment;

  protected body Control is

    procedure start_epoch
    is
      next_epoch      : Epoch := value.epoch_id;
      epoch_saturated : Boolean := False;
    begin
      if next_epoch = Epoch'last then
        epoch_saturated := True;
      else
        next_epoch := next_epoch + 1;
      end if;

      value :=
        (epoch_id  => next_epoch,
         saturated => epoch_saturated,
         others    => <>);
    end start_epoch;

    procedure record_display_release
      (diagnostics : Guiyom.Display.Release_Diagnostic_Snapshot) is
    begin
      value.display_backend_crash_count :=
        Counter(diagnostics.backend_crash_count);
      value.display_callback_failure_count :=
        Counter(diagnostics.callback_failure_count);
      value.display_notification_failure_count :=
        Counter(diagnostics.notification_failure_count);
      value.display_terminal_failure := diagnostics.terminal_failure;
      value.display_teardown         := diagnostics.teardown;

      saturating_increment (value.display_teardown_generation, value.saturated);
    end record_display_release;

    procedure record_maintenance_signal_failure (status : Clair.Status.Code) is
    begin
      if status = Clair.Status.OK then
        return;
      end if;

      value.maintenance_signal_failed := True;
      if value.maintenance_signal_status = Clair.Status.OK then
        value.maintenance_signal_status := status;
      end if;
    end record_maintenance_signal_failure;

    procedure set_epoch_for_test (new_epoch : Epoch) is
    begin
      value.epoch_id := new_epoch;
    end set_epoch_for_test;

    procedure set_display_teardown_generation_for_test (generation : Counter) is
    begin
      value.display_teardown_generation := generation;
    end set_display_teardown_generation_for_test;

    function capture return Snapshot is
    begin
      return value;
    end capture;

  end Control;

  protected body Test_Control is

    procedure fail_next_display_recovery_task_allocation is
    begin
      display_recovery_task_allocation_failure_armed := True;
    end fail_next_display_recovery_task_allocation;

    procedure consume_display_recovery_task_allocation_failure
      (should_fail : out Boolean) is
    begin
      should_fail                                    :=
        display_recovery_task_allocation_failure_armed;
      display_recovery_task_allocation_failure_armed := False;
    end consume_display_recovery_task_allocation_failure;

    procedure fail_next_display_recovery_task_start is
    begin
      display_recovery_task_start_failure_armed := True;
    end fail_next_display_recovery_task_start;

    procedure consume_display_recovery_task_start_failure
      (should_fail : out Boolean) is
    begin
      should_fail                               :=
        display_recovery_task_start_failure_armed;
      display_recovery_task_start_failure_armed := False;
    end consume_display_recovery_task_start_failure;

    procedure fail_display_creation_after_channels is
    begin
      display_creation_after_channels_failure_armed := True;
    end fail_display_creation_after_channels;

    procedure consume_display_creation_after_channels_failure
      (should_fail : out Boolean) is
    begin
      should_fail                                   :=
        display_creation_after_channels_failure_armed;
      display_creation_after_channels_failure_armed := False;
    end consume_display_creation_after_channels_failure;

    procedure fail_next_maintenance_wakeup is
    begin
      maintenance_signal_failure_armed := True;
    end fail_next_maintenance_wakeup;

    procedure reset_maintenance_state is
    begin
      maintenance_signal_failure_armed := False;
      last_maintenance_processed_value := 0;
    end reset_maintenance_state;

    procedure consume_maintenance_signal_failure (should_fail : out Boolean) is
    begin
      should_fail                      := maintenance_signal_failure_armed;
      maintenance_signal_failure_armed := False;
    end consume_maintenance_signal_failure;

    procedure record_last_maintenance_processed (processed : Natural) is
    begin
      last_maintenance_processed_value := processed;
    end record_last_maintenance_processed;

    function last_maintenance_processed return Natural is
    begin
      return last_maintenance_processed_value;
    end last_maintenance_processed;

    procedure note_display_recovery_task_start is
    begin
      if display_recovery_task_start_count_value < Natural'last then
        display_recovery_task_start_count_value :=
          display_recovery_task_start_count_value + 1;
      end if;
    end note_display_recovery_task_start;

    function display_recovery_task_start_count return Natural is
    begin
      return display_recovery_task_start_count_value;
    end display_recovery_task_start_count;

    procedure note_display_recovery_attempt is
    begin
      if display_recovery_attempt_count_value < Natural'last then
        display_recovery_attempt_count_value :=
          display_recovery_attempt_count_value + 1;
      end if;
    end note_display_recovery_attempt;

    function display_recovery_attempt_count return Natural is
    begin
      return display_recovery_attempt_count_value;
    end display_recovery_attempt_count;

    procedure reset_snapshot_recovery_publish_counts is
    begin
      snapshot_recovery_publish_attempt_count_value := 0;
      snapshot_recovery_publish_success_count_value := 0;
    end reset_snapshot_recovery_publish_counts;

    procedure note_snapshot_recovery_publish_attempt (successful : Boolean) is
    begin
      if snapshot_recovery_publish_attempt_count_value < Natural'last then
        snapshot_recovery_publish_attempt_count_value :=
          snapshot_recovery_publish_attempt_count_value + 1;
      end if;

      if successful and then
         snapshot_recovery_publish_success_count_value < Natural'last
      then
        snapshot_recovery_publish_success_count_value :=
          snapshot_recovery_publish_success_count_value + 1;
      end if;
    end note_snapshot_recovery_publish_attempt;

    function snapshot_recovery_publish_attempt_count return Natural is
    begin
      return snapshot_recovery_publish_attempt_count_value;
    end snapshot_recovery_publish_attempt_count;

    function snapshot_recovery_publish_success_count return Natural is
    begin
      return snapshot_recovery_publish_success_count_value;
    end snapshot_recovery_publish_success_count;

  end Test_Control;

  procedure start_epoch (self : in out Context) is
  begin
    prepare_storage (self);
    diagnostic_control_of (self).all.start_epoch;
  end start_epoch;

  procedure record_display_release
    (self        : in out Context;
     diagnostics : Guiyom.Display.Release_Diagnostic_Snapshot) is
  begin
    diagnostic_control_of (self).all.record_display_release (diagnostics);
  end record_display_release;

  procedure record_maintenance_signal_failure
    (self   : in out Context;
     status : Clair.Status.Code) is
  begin
    if status = Clair.Status.OK then
      return;
    end if;
    diagnostic_control_of (self).all.record_maintenance_signal_failure (status);
  end record_maintenance_signal_failure;

  function capture (self : Context) return Snapshot is
  begin
    if self.diagnostic_control.value = null then
      return (others => <>);
    end if;
    return self.diagnostic_control.value.capture;
  end capture;

end Guiyom.Diagnostics;

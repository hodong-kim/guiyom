-- ============================================================================
-- guiyom-diagnostics-session_control.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Diagnostics.Session_Control is

  use type Test_Control_Storage.Control_Access;

  function consume_display_recovery_task_allocation_failure
    (self : in out Context) return Boolean
  is
    should_fail : Boolean;
  begin
    if self.test_state.value = null then
      return False;
    end if;
    test_control_of (self).all.consume_display_recovery_task_allocation_failure
      (should_fail);
    return should_fail;
  end consume_display_recovery_task_allocation_failure;

  function consume_display_recovery_task_start_failure (self : in out Context)
  return Boolean
  is
    should_fail : Boolean;
  begin
    if self.test_state.value = null then
      return False;
    end if;
    test_control_of (self).all.consume_display_recovery_task_start_failure (should_fail);
    return should_fail;
  end consume_display_recovery_task_start_failure;

  function consume_display_creation_after_channels_failure
    (self : in out Context) return Boolean
  is
    should_fail : Boolean;
  begin
    if self.test_state.value = null then
      return False;
    end if;
    test_control_of (self).all.consume_display_creation_after_channels_failure
      (should_fail);
    return should_fail;
  end consume_display_creation_after_channels_failure;

  procedure reset_maintenance_test_state (self : in out Context) is
  begin
    if self.test_state.value = null then
      return;
    end if;
    test_control_of (self).all.reset_maintenance_state;
  end reset_maintenance_test_state;

  function consume_maintenance_signal_failure (self : in out Context)
  return Boolean
  is
    should_fail : Boolean;
  begin
    if self.test_state.value = null then
      return False;
    end if;
    test_control_of (self).all.consume_maintenance_signal_failure (should_fail);
    return should_fail;
  end consume_maintenance_signal_failure;

  procedure record_last_maintenance_processed
    (self      : in out Context;
     processed : Natural) is
  begin
    test_control_of (self).all.record_last_maintenance_processed (processed);
  end record_last_maintenance_processed;

  procedure note_display_recovery_task_start (self : in out Context) is
  begin
    test_control_of (self).all.note_display_recovery_task_start;
  end note_display_recovery_task_start;

  procedure note_display_recovery_attempt (self : in out Context) is
  begin
    test_control_of (self).all.note_display_recovery_attempt;
  end note_display_recovery_attempt;

  procedure reset_snapshot_recovery_publish_counts (self : in out Context) is
  begin
    if self.test_state.value = null then
      return;
    end if;
    test_control_of (self).all.reset_snapshot_recovery_publish_counts;
  end reset_snapshot_recovery_publish_counts;

  procedure note_snapshot_recovery_publish_attempt
    (self       : in out Context;
     successful : Boolean) is
  begin
    test_control_of (self).all.note_snapshot_recovery_publish_attempt (successful);
  end note_snapshot_recovery_publish_attempt;

end Guiyom.Diagnostics.Session_Control;

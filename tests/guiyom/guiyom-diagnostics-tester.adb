-- ============================================================================
-- guiyom-diagnostics-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Diagnostics.Tester is

  use type Test_Control_Storage.Control_Access;

  procedure prepare (self : in out Context) is
  begin
    prepare_storage (self);
  end prepare;

  procedure set_epoch
    (self      : in out Context;
     new_epoch : Epoch) is
  begin
    prepare_storage (self);
    self.diagnostic_control.value.set_epoch_for_test (new_epoch);
  end set_epoch;

  procedure set_display_teardown_generation
    (self       : in out Context;
     generation : Counter) is
  begin
    prepare_storage (self);
    self.diagnostic_control.value.set_display_teardown_generation_for_test
      (generation);
  end set_display_teardown_generation;

  procedure fail_next_display_recovery_task_allocation (self : in out Context)
  is
  begin
    prepare_storage (self);
    self.test_state.value.fail_next_display_recovery_task_allocation;
  end fail_next_display_recovery_task_allocation;

  procedure fail_next_display_recovery_task_start (self : in out Context) is
  begin
    prepare_storage (self);
    self.test_state.value.fail_next_display_recovery_task_start;
  end fail_next_display_recovery_task_start;

  procedure fail_display_creation_after_channels (self : in out Context) is
  begin
    prepare_storage (self);
    self.test_state.value.fail_display_creation_after_channels;
  end fail_display_creation_after_channels;

  procedure fail_next_maintenance_wakeup (self : in out Context) is
  begin
    prepare_storage (self);
    self.test_state.value.fail_next_maintenance_wakeup;
  end fail_next_maintenance_wakeup;

  function last_maintenance_processed (self : Context) return Natural is
  begin
    if self.test_state.value = null then
      return 0;
    end if;
    return self.test_state.value.last_maintenance_processed;
  end last_maintenance_processed;

  function display_recovery_task_start_count (self : Context) return Natural is
  begin
    if self.test_state.value = null then
      return 0;
    end if;
    return self.test_state.value.display_recovery_task_start_count;
  end display_recovery_task_start_count;

  function display_recovery_attempt_count (self : Context) return Natural is
  begin
    if self.test_state.value = null then
      return 0;
    end if;
    return self.test_state.value.display_recovery_attempt_count;
  end display_recovery_attempt_count;

  function snapshot_recovery_publish_attempt_count (self : Context)
  return Natural is
  begin
    if self.test_state.value = null then
      return 0;
    end if;
    return self.test_state.value.snapshot_recovery_publish_attempt_count;
  end snapshot_recovery_publish_attempt_count;

  function snapshot_recovery_publish_success_count (self : Context)
  return Natural is
  begin
    if self.test_state.value = null then
      return 0;
    end if;
    return self.test_state.value.snapshot_recovery_publish_success_count;
  end snapshot_recovery_publish_success_count;

end Guiyom.Diagnostics.Tester;

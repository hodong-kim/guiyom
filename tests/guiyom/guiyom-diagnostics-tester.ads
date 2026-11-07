-- ============================================================================
-- guiyom-diagnostics-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Diagnostics.Tester is

  -- Exclusive fixture setup before publishing a default Context to workers.
  procedure prepare (self : in out Context);

  procedure set_epoch
    (self      : in out Context;
     new_epoch : Epoch);

  procedure set_display_teardown_generation
    (self       : in out Context;
     generation : Counter);

  procedure fail_next_display_recovery_task_allocation (self : in out Context);

  procedure fail_next_display_recovery_task_start (self : in out Context);

  procedure fail_display_creation_after_channels (self : in out Context);

  procedure fail_next_maintenance_wakeup (self : in out Context);

  function last_maintenance_processed (self : Context) return Natural;

  function display_recovery_task_start_count (self : Context) return Natural;

  function display_recovery_attempt_count (self : Context) return Natural;

  function snapshot_recovery_publish_attempt_count (self : Context)
  return Natural;

  function snapshot_recovery_publish_success_count (self : Context)
  return Natural;

end Guiyom.Diagnostics.Tester;

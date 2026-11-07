-- ============================================================================
-- guiyom-diagnostics-session_control.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Diagnostics.Session_Control is

  function consume_display_recovery_task_allocation_failure
    (self : in out Context) return Boolean;

  function consume_display_recovery_task_start_failure (self : in out Context)
  return Boolean;

  function consume_display_creation_after_channels_failure
    (self : in out Context) return Boolean;

  procedure reset_maintenance_test_state (self : in out Context);

  function consume_maintenance_signal_failure (self : in out Context)
  return Boolean;

  procedure record_last_maintenance_processed
    (self      : in out Context;
     processed : Natural);

  procedure note_display_recovery_task_start (self : in out Context);

  procedure note_display_recovery_attempt (self : in out Context);

  procedure reset_snapshot_recovery_publish_counts (self : in out Context);

  procedure note_snapshot_recovery_publish_attempt
    (self       : in out Context;
     successful : Boolean);

end Guiyom.Diagnostics.Session_Control;

-- ============================================================================
-- guiyom-diagnostics.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Display;
with Interfaces;

private with Guiyom.Protected_Storage;

package Guiyom.Diagnostics is

  type Counter is new Interfaces.Unsigned_64;
  type Epoch is new Interfaces.Unsigned_64;

  NULL_EPOCH : constant Epoch := 0;

  type Snapshot is record
    epoch_id                           : Epoch := NULL_EPOCH;
    saturated                          : Boolean := False;
    display_backend_crash_count        : Counter := 0;
    display_callback_failure_count     : Counter := 0;
    display_notification_failure_count : Counter := 0;
    display_terminal_failure :
      Guiyom.Display.Terminal_Failure_Snapshot := (others => <>);
    display_teardown :
      Guiyom.Display.Teardown_Diagnostic_Snapshot := (others => <>);
    display_teardown_generation : Counter := 0;
    maintenance_signal_failed   : Boolean := False;
    maintenance_signal_status   : Clair.Status.Code := Clair.Status.OK;
  end record;

  type Context is limited private;

  -- First start_epoch acquires storage and must be owner-exclusive, including
  -- capture. On failure the previous state is preserved. Later epochs retain
  -- the same controls and normal protected-operation synchronization.
  procedure start_epoch (self : in out Context);
  -- Mutations require one successful start_epoch (or internal test preparation).
  -- Default capture is allocation-free and returns an empty snapshot.


  procedure record_display_release
    (self        : in out Context;
     diagnostics : Guiyom.Display.Release_Diagnostic_Snapshot);

  procedure record_maintenance_signal_failure
    (self   : in out Context;
     status : Clair.Status.Code);

  function capture (self : Context) return Snapshot;

private

  protected type Control is
    procedure start_epoch;

    procedure record_display_release
      (diagnostics : Guiyom.Display.Release_Diagnostic_Snapshot);

    procedure record_maintenance_signal_failure (status : Clair.Status.Code);

    procedure set_epoch_for_test (new_epoch : Epoch);

    procedure set_display_teardown_generation_for_test (generation : Counter);

    function capture return Snapshot;
  private
    value : Snapshot;
  end Control;

  package Control_Storage is new Guiyom.Protected_Storage (Control);


  protected type Test_Control is
    procedure fail_next_display_recovery_task_allocation;
    procedure consume_display_recovery_task_allocation_failure
      (should_fail : out Boolean);

    procedure fail_next_display_recovery_task_start;
    procedure consume_display_recovery_task_start_failure
      (should_fail : out Boolean);

    procedure fail_display_creation_after_channels;
    procedure consume_display_creation_after_channels_failure
      (should_fail : out Boolean);

    procedure fail_next_maintenance_wakeup;
    procedure reset_maintenance_state;
    procedure consume_maintenance_signal_failure (should_fail : out Boolean);
    procedure record_last_maintenance_processed (processed : Natural);
    function last_maintenance_processed return Natural;

    procedure note_display_recovery_task_start;
    function display_recovery_task_start_count return Natural;

    procedure note_display_recovery_attempt;
    function display_recovery_attempt_count return Natural;

    procedure reset_snapshot_recovery_publish_counts;
    procedure note_snapshot_recovery_publish_attempt (successful : Boolean);
    function snapshot_recovery_publish_attempt_count return Natural;
    function snapshot_recovery_publish_success_count return Natural;
  private
    display_recovery_task_allocation_failure_armed : Boolean := False;
    display_recovery_task_start_failure_armed      : Boolean := False;
    display_creation_after_channels_failure_armed  : Boolean := False;
    maintenance_signal_failure_armed               : Boolean := False;
    last_maintenance_processed_value               : Natural := 0;
    display_recovery_task_start_count_value         : Natural := 0;
    display_recovery_attempt_count_value            : Natural := 0;
    snapshot_recovery_publish_attempt_count_value   : Natural := 0;
    snapshot_recovery_publish_success_count_value   : Natural := 0;
  end Test_Control;

  package Test_Control_Storage is new Guiyom.Protected_Storage (Test_Control);


  type Context is limited record
    diagnostic_control : Control_Storage.Owner;
    test_state         : Test_Control_Storage.Owner;
  end record;

  procedure prepare_storage (self : in out Context);
  function diagnostic_control_of (self : Context)
    return not null Control_Storage.Control_Access;
  function test_control_of (self : Context)
    return not null Test_Control_Storage.Control_Access;
end Guiyom.Diagnostics;

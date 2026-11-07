-- ============================================================================
-- guiyom-display_commands-channel-transfer_tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Window_Control;

package Guiyom.Display_Commands.Channel.Transfer_Tester is

  -- Caller holds Session producer serialization and explicitly pauses the
  -- original consumer; no concurrent finalization or endpoint mutation.
  -- Copied scalars only. valid qualifies ledger shape, not Snapshot presence.
  type Control_Pressure_Observation is record
    valid : Boolean := False;
    staged, ready, active : Natural := 0;
    publication_resume_ready : Boolean := False;
    single_window_snapshot : Boolean := False;
    snapshot_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    snapshot_owner : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    snapshot_revision : Guiyom.Window_Control.Control_Revision := 0;
    snapshot_visible : Boolean := False;
  end record;

  function observe_control_pressure
    (prod : Producer; cons : Consumer) return Control_Pressure_Observation;

  -- Caller owns completed Session/channel finalization; inspect embedded Relay
  -- storage directly, never dereference either detached endpoint link.
  function finalized_storage_is_empty
    (shared : Relay; prod : Producer; cons : Consumer) return Boolean;

  Transfer_After_Publication : exception;

  function staged_command_count (self : Producer) return Natural;

  function ready_command_count (self : Producer) return Natural;

  function active_command_count (self : Consumer) return Natural;

  -- Read-only exact edge witness; does not consume the producer's receipt.
  function publication_resume_is_ready (self : Producer) return Boolean;

  function token_accounting_is_valid
    (prod : Producer;
     cons : Consumer) return Boolean;

  procedure fill_staging_to_capacity (self : in out Producer);

  procedure restore_staging_count
    (self  : in out Producer;
     count : Natural);

  -- Establishes ready-token ownership, clears the producer token, and raises
  -- before notification. This is a test-only fault at the transfer boundary.
  procedure transfer_then_raise_before_notification (self : in out Producer);

  -- Primes one already-pending processing opportunity so the next transfer
  -- exercises platform wakeup coalescing without changing command ownership.
  procedure prime_notification (self : in out Producer);

  procedure try_read_notification
    (self  : Consumer;
     found : out Boolean);

  procedure drain_notifications
    (self  : Consumer;
     count : out Natural);

  -- Injects one notification failure after command ownership is transferred.
  procedure fail_next_notification_signal (self : in out Producer);

end Guiyom.Display_Commands.Channel.Transfer_Tester;

-- ============================================================================
-- guiyom-snapshot.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Interfaces;
with Guiyom.Window_Control;

package Guiyom.Snapshot is

  -----------------------------------------------------------------------------
  -- System State Snapshot for Recovery
  -----------------------------------------------------------------------------
  --
  -- These snapshot structures are used by display recovery control commands.
  -- They describe the target logical/native window state after command-channel
  -- saturation, display reconnect, or lost incremental commands.
  --
  -- A snapshot supersedes stale unconsumed incremental commands.  The display
  -- backend reconciles its current physical state to the target state
  -- represented here.

  type Window_Snapshot is record
    -- Logical/native handle of the window resource to reconcile.
    handle     : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;

    -- Session-local generational owner identity.  No Widget or Window address
    -- crosses the Display boundary or survives in a recovery snapshot.
    owner_identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;

    -- Creation fallback and the most recent authoritative backend observation.
    initial_client_size  : Guiyom.Size := (width => 1, height => 1);
    observed_client_size :
      Guiyom.Window_Control.Optional_Client_Size;

    -- Full persistent native client-size control state.  Its revision domain is
    -- independent from control_revision below.
    size_control :
      Guiyom.Window_Control.Size_Control_Snapshot;

    -- Latest application-selected absolute placement intent. An absent target
    -- means no native placement request has ever been admitted for this Window.
    position_control :
      Guiyom.Window_Control.Position_Control_Snapshot;

    -- Target visibility and ordering state.
    is_visible : Boolean := False;
    content_readiness : Guiyom.Window_Control.Content_Readiness;
    z_order    : Integer := 0;

    -- Logical revision corresponding to the captured visibility, modal, parent,
    -- and activation state. The display backend uses this as the recovery
    -- baseline when rejecting stale incremental visibility commands.
    control_revision :
      Guiyom.Window_Control.Control_Revision :=
        Guiyom.Window_Control.INITIAL_CONTROL_REVISION;

    -- Additional native/window attributes needed to recreate or resynchronize
    -- a missing physical window.
    title           : Ada.Strings.Unbounded.Unbounded_String;
    creation_policy : Guiyom.Window_Creation_Policy :=
      Guiyom.DEFAULT_WINDOW_CREATION_POLICY;
    is_modal        : Boolean := False;
    parent_handle   : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
  end record;

  MAX_SNAPSHOT_WINDOWS : constant := Guiyom.MAX_WINDOW_HANDLES;

  type Window_Snapshot_Array is array (1 .. MAX_SNAPSHOT_WINDOWS)
    of Window_Snapshot;

  -- Complete target-state packet for display recovery.
  --
  -- count specifies how many entries in windows are valid.  snapshot_id may be
  -- used by implementations to order, diagnose, or suppress stale recovery
  -- attempts.
  type System_Snapshot is record
    windows     : Window_Snapshot_Array;
    count       : Natural := 0;
    snapshot_id : Interfaces.Unsigned_64 := 0;
  end record;

end Guiyom.Snapshot;

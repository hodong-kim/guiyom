-- ============================================================================
-- guiyom-display-reconciliation.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Snapshot;

package Guiyom.Display.Reconciliation is

  -- Reconciles the display backend physical state to a committed target-state
  -- snapshot after command-channel saturation, reconnect, or command loss.
  procedure reconcile_snapshot
    (ctx      : in out Guiyom.Display.Context'class;
     snapshot : Guiyom.Snapshot.System_Snapshot);

end Guiyom.Display.Reconciliation;

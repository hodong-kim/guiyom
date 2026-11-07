-- ============================================================================
-- guiyom-protocol-widget_lifecycle.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Protocol.Widget_Lifecycle is

  -- Widget lifecycle transition protocol.
  --
  -- This package owns no Widget state and does not acquire locks.  The caller
  -- must hold the widget lock before invoking procedures whose names end in
  -- _locked.
  --
  -- This protocol currently guards recursive logical destruction.  Physical
  -- storage release remains owned by Guiyom.Widget.  A later ownership
  -- refactor can split logical destroy from physical reclaim without changing
  -- the public transition vocabulary introduced here.

  type State is
    (Alive,
     Destroying,
     Destroyed);

  procedure begin_destroy_locked
    (lifecycle      : in out State;
     should_destroy : out Boolean);

  procedure commit_destroy_locked (lifecycle : in out State);

end Guiyom.Protocol.Widget_Lifecycle;

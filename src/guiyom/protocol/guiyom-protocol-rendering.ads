-- ============================================================================
-- guiyom-protocol-rendering.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Protocol.Rendering is

  -- Rendering transition protocol.
  --
  -- This package owns no runtime state and does not acquire locks.
  -- Callers must hold the owner lock protecting every state argument passed
  -- to a transition whose name ends in _locked.

  function request_window_paint_locked
    (is_paint_pending    : in out Boolean;
     paint_rearm_pending : in out Boolean)
  return Boolean;

end Guiyom.Protocol.Rendering;

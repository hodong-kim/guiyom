-- ============================================================================
-- guiyom-protocol-rendering.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Protocol.Rendering is

  function request_window_paint_locked
    (is_paint_pending    : in out Boolean;
     paint_rearm_pending : in out Boolean)
  return Boolean is
  begin
    if is_paint_pending then
      paint_rearm_pending := True;
      return False;
    end if;

    paint_rearm_pending := False;
    is_paint_pending    := True;
    return True;
  end request_window_paint_locked;

end Guiyom.Protocol.Rendering;

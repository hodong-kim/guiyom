-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Session.X11_Anchors is
  function capture
    (self : in out Context;
     root : Interfaces.Unsigned_32;
     rectangle : Guiyom.Physical_Rect) return Guiyom.Anchor_Import_Result
  is
    result : Guiyom.Anchor_Import_Result;
  begin
    self.display_recovery_mutex.lock;
    begin
      if self.is_finalizing or else self.init_phase /= Running or else
         self.conn = null
      then
        result := (status => Guiyom.Anchor_Unavailable,
                   anchor => Guiyom.NO_DESKTOP_ANCHOR);
      else
        result := self.conn.import_x11_root_anchor (root, rectangle);
      end if;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
    return result;
  end capture;
end Guiyom.Session.X11_Anchors;

-- ============================================================================
-- guiyom-protocol-pointer_capture-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Protocol.Pointer_Capture.Tester is
  procedure set_last_epoch_while_idle (self : in out State; value : Epoch) is
  begin
    if self.current_phase /= Idle or else self.current /= NO_CLAIM or else value < self.last_epoch then
      raise Program_Error with "Pointer_Capture test epoch requires idle forward-only state";
    end if;
    self.completed := NO_CLAIM;
    self.last_epoch := value;
  end set_last_epoch_while_idle;
end Guiyom.Protocol.Pointer_Capture.Tester;

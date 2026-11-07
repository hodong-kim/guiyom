-- ============================================================================
-- guiyom-session-shutdown_tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Session.Shutdown_Tester is

  procedure restart_renderer_with_delegate
    (self     : in out Context;
     delegate : Guiyom.Renderer.Display_Delegate) is
  begin
    if not self.is_initialized then
      raise Program_Error with
        "Guiyom.Session.Shutdown_Tester requires an initialized Session";
    end if;

    Guiyom.Renderer.stop_loop (self.renderer);
    Guiyom.Renderer.start_loop (self.renderer, delegate);
  end restart_renderer_with_delegate;

end Guiyom.Session.Shutdown_Tester;

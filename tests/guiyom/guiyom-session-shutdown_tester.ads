-- ============================================================================
-- guiyom-session-shutdown_tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Renderer;

package Guiyom.Session.Shutdown_Tester is

  procedure restart_renderer_with_delegate
    (self     : in out Context;
     delegate : Guiyom.Renderer.Display_Delegate);

end Guiyom.Session.Shutdown_Tester;

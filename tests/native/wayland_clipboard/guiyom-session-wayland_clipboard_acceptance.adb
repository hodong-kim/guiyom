-- ============================================================================
-- guiyom-session-wayland_clipboard_acceptance.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Session.Wayland_Clipboard_Acceptance is

  procedure process_opportunity (self : in out Context) is
  begin
    Guiyom.Session.process_event_queue_opportunity (self);
  end process_opportunity;

end Guiyom.Session.Wayland_Clipboard_Acceptance;

-- ============================================================================
-- guiyom-widget-window-wayland_clipboard_acceptance.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Session.Widget_Bridge;

package body Guiyom.Widget.Window.Wayland_Clipboard_Acceptance is

  function is_focused (self : Handle) return Boolean
  is
    object : Guiyom.Widget.Widget_Access := null;
    lease  : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    result : Boolean;
  begin
    if self.is_null then
      return False;
    end if;

    Guiyom.Session.Widget_Bridge.acquire_window_call
      (self.context.all, self.identity, object, lease);
    begin
      result := object.is_focused;
    exception
      when others =>
        Guiyom.Session.Widget_Bridge.release_window_call (lease);
        raise;
    end;
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return result;
  end is_focused;

end Guiyom.Widget.Window.Wayland_Clipboard_Acceptance;

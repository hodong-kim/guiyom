-- ============================================================================
-- guiyom-display-unix_selection.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Display.Unix_Selection is
  type Backend_Kind is (Wayland_Backend, XCB_Backend);

  -- Wayland is authoritative when a Wayland display endpoint is present, even
  -- when DISPLAY is also set for XWayland compatibility.  XCB is the fallback
  -- for X11 sessions and for legacy callers without desktop environment hints.
  function choose
    (wayland_display : String;
     x11_display     : String) return Backend_Kind;

  function current return Backend_Kind;

end Guiyom.Display.Unix_Selection;

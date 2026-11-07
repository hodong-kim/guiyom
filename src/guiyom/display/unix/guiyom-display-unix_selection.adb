-- ============================================================================
-- guiyom-display-unix_selection.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Environment_Variables;

package body Guiyom.Display.Unix_Selection is

  function choose
    (wayland_display : String;
     x11_display     : String) return Backend_Kind
  is
  begin
    if wayland_display'length > 0 then
      return Wayland_Backend;
    elsif x11_display'length > 0 then
      return XCB_Backend;
    else
      -- Preserve the historical compatibility fallback for callers that do
      -- not publish either desktop endpoint.  Native startup will still report
      -- the real connection failure instead of silently selecting another
      -- backend.
      return XCB_Backend;
    end if;
  end choose;

  function current return Backend_Kind is
  begin
    return choose
      (Ada.Environment_Variables.value ("WAYLAND_DISPLAY", ""),
       Ada.Environment_Variables.value ("DISPLAY", ""));
  end current;

end Guiyom.Display.Unix_Selection;

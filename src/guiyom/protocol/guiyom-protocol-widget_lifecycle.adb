-- ============================================================================
-- guiyom-protocol-widget_lifecycle.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Protocol.Widget_Lifecycle is

  procedure begin_destroy_locked
    (lifecycle      : in out State;
     should_destroy : out Boolean) is
  begin
    case lifecycle is
      when Alive =>
        lifecycle      := Destroying;
        should_destroy := True;

      when Destroying | Destroyed =>
        should_destroy := False;
    end case;
  end begin_destroy_locked;

  procedure commit_destroy_locked (lifecycle : in out State) is
  begin
    if lifecycle /= Destroying then
      raise Program_Error with
        "Guiyom.Protocol.Widget_Lifecycle: unmatched destroy commit";
    end if;

    lifecycle := Destroyed;
  end commit_destroy_locked;

end Guiyom.Protocol.Widget_Lifecycle;

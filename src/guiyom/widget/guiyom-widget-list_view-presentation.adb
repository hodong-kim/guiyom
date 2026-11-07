-- ============================================================================
-- guiyom-widget-list_view-presentation.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Protocol.Widget_Lifecycle;
package body Guiyom.Widget.List_View.Presentation is
  use type Guiyom.Protocol.Widget_Lifecycle.State;

  function item_colors
    (self : in out Object'class; index : Positive)
  return Guiyom.Theme.Item_Colors
  is
    token : Guiyom.Widget.Lock_Token;
    result : Guiyom.Theme.Item_Colors;
  begin
    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         self.reclaim_requested or else not self.arrangement_available
      then
        raise Program_Error with "List item presentation requires arrangement";
      end if;
      result := item_colors_locked (Object(self), index, self.get_theme.palette);
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end item_colors;
end Guiyom.Widget.List_View.Presentation;

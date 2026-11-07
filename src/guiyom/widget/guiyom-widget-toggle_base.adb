-- ============================================================================
-- guiyom-widget-toggle_base.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Toggle_Base is

  function is_checked (self : in out Object) return Boolean
  is
    res   : Boolean;
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      res := self.checked;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    return res;
  end is_checked;

  procedure set_checked
    (self  : in out Object;
     state : Boolean)
  is
    changed : Boolean := False;
    token   : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.checked /= state then
        self.checked := state;
        changed      := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      self.repaint;
      Guiyom.Widget.Toggle_Base.Object'class(self).on_toggled;
    end if;
  end set_checked;

  overriding procedure on_clicked (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.checked := not self.checked;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    self.repaint;
    Guiyom.Widget.Toggle_Base.Object'class(self).on_toggled;
  end on_clicked;

end Guiyom.Widget.Toggle_Base;

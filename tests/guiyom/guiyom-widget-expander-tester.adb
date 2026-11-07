-- ============================================================================
-- guiyom-widget-expander-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Real_Time;

package body Guiyom.Widget.Expander.Tester is

  use type Ada.Real_Time.Time;

  procedure capture_children_for_test
    (self          : in out Object'class;
     header_height : out Guiyom.Coord;
     title_label   : out Guiyom.Widget.Label.Label_Access;
     content       : out Guiyom.Widget.Widget_Access)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      header_height := self.header_h;
      title_label   := self.title_label;
      content       := self.content;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_children_for_test;

  procedure set_animation_elapsed_for_test
    (self    : in out Object'class;
     elapsed : Duration)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.animation_active then
        self.animation_started_at :=
          Ada.Real_Time.Clock - Ada.Real_Time.To_Time_Span (elapsed);
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end set_animation_elapsed_for_test;

  procedure capture_animation_for_test
    (self   : in out Object'class;
     active : out Boolean;
     value  : out Natural)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      active := self.animation_active;
      value  := Natural(self.animation_value);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_animation_for_test;

  function animation_origin_for_test
    (self : in out Object'class) return Natural
  is
    value : Natural;
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      value := Natural(self.animation_from);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return value;
  end animation_origin_for_test;

end Guiyom.Widget.Expander.Tester;

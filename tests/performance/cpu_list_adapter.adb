-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- Explicit CPU component baseline; see tests/performance/README.md.
with Ada.Strings.Fixed;
package body Cpu_List_Adapter is
  overriding procedure retain(self : in out Adapter) is
  begin self.stats.references := self.stats.references+1; end retain;
  overriding procedure release(self : in out Adapter) is
  begin
    if self.stats.references=0 then raise Program_Error with "Adapter release underflow"; end if;
    self.stats.references := self.stats.references-1;
  end release;
  overriding function get_item_count(self : Adapter) return Natural is
  begin return self.count; end get_item_count;
  overriding function create_widget(self : Adapter) return Guiyom.Widget.Widget_Access is
    Item : constant Row_Access := new Row;
  begin
    Item.lifetime.stats := self.stats;
    self.stats.created := self.stats.created+1;
    self.stats.live := self.stats.live+1;
    self.stats.peak := Natural'Max(self.stats.peak,self.stats.live);
    return Guiyom.Widget.Widget_Access(Item);
  end create_widget;
  overriding procedure bind_widget(self : Adapter; widget : Guiyom.Widget.Widget_Access; index : Positive) is
  begin
    if self.stats.frame_binds=0 then self.stats.first_bound:=index; end if;
    self.stats.last_bound:=index;
    self.stats.frame_binds:=self.stats.frame_binds+1;
    self.stats.binds:=self.stats.binds+1;
    Guiyom.Widget.Label.Object'class(widget.all).set_text
      ("Item " & Ada.Strings.Fixed.Trim(Positive'Image(index),Ada.Strings.Both) &
       " - Guiyom scrolling baseline");
  end bind_widget;
  overriding procedure Finalize(self : in out Lifetime) is
  begin
    if self.stats/=null then
      self.stats.live:=self.stats.live-1;
      self.stats.released:=self.stats.released+1;
      self.stats:=null;
    end if;
  end Finalize;
end Cpu_List_Adapter;

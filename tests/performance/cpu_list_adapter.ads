-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- Explicit CPU component baseline; see tests/performance/README.md.
with Ada.Finalization;
with Guiyom.Adapters;
with Guiyom.Widget;
with Guiyom.Widget.Label;
package Cpu_List_Adapter is
  type Counts is record
    references, created, released, live, peak, binds : Natural := 0;
    frame_binds, first_bound, last_bound : Natural := 0;
  end record;
  type Counts_Access is access all Counts;
  type Adapter is new Guiyom.Adapters.List_Adapter with record
    count : Positive := 1000;
    stats : Counts_Access;
  end record;
  overriding procedure retain(self : in out Adapter);
  overriding procedure release(self : in out Adapter);
  overriding function get_item_count(self : Adapter) return Natural;
  overriding function create_widget(self : Adapter) return Guiyom.Widget.Widget_Access;
  overriding procedure bind_widget(self : Adapter; widget : Guiyom.Widget.Widget_Access; index : Positive);
private
  type Lifetime is new Ada.Finalization.Limited_Controlled with record
    stats : Counts_Access := null;
  end record;
  overriding procedure Finalize(self : in out Lifetime);
  type Row is new Guiyom.Widget.Label.Object with record
    lifetime : Cpu_List_Adapter.Lifetime;
  end record;
  type Row_Access is access all Row;
end Cpu_List_Adapter;

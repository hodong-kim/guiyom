-- ============================================================================
-- guiyom-widget-menu_bar-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

with Guiyom.Menus;
with Guiyom.Menus.Snapshots;

package body Guiyom.Widget.Menu_Bar.Tester is

  use type Guiyom.Menus.Item_Kind;

  procedure root_position_scan_probe_for_test
    (self     : in out Object'class;
     ordinal  : Positive;
     visited  : out Natural;
     position : out Natural)
  is
    seen  : Natural := 0;
    count : constant Natural :=
      Guiyom.Menus.Snapshots.direct_child_count (self.snapshot, 0);
  begin
    visited  := 0;
    position := 0;

    for child_ordinal in 1 .. count loop
      declare
        index : constant Positive :=
          Guiyom.Menus.Snapshots.direct_child_position_at
            (self.snapshot, 0, Positive(child_ordinal));
      begin
        visited := visited + 1;
        if Guiyom.Menus.Snapshots.kind_at (self.snapshot, index) =
             Guiyom.Menus.Submenu
        then
          seen := seen + 1;
          if seen = ordinal then
            position := index;
            return;
          end if;
        end if;
      end;
    end loop;
  end root_position_scan_probe_for_test;

end Guiyom.Widget.Menu_Bar.Tester;

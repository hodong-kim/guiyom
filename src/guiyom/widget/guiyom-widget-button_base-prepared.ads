-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
-- Implementation-only mandatory state transition for a retained, suppressed
-- compact pane. No callbacks, allocation, lock acquisition, or new authority.
package Guiyom.Widget.Button_Base.Prepared is
  procedure retire_hover_locked
    (self : in out Object'Class;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     repaint_needed : in out Boolean);
end Guiyom.Widget.Button_Base.Prepared;

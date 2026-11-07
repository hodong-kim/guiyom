-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Task_Identification;
package body Guiyom.Widget.Button_Base.Prepared is
  use type Ada.Task_Identification.Task_Id;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  procedure retire_hover_locked
    (self : in out Object'Class;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     repaint_needed : in out Boolean)
  is
    widget : Guiyom.Widget.Object renames Guiyom.Widget.Object(self);
  begin
    if expected_boundary.lock_count = 0 or else
       expected_boundary.lock_owner /= Ada.Task_Identification.Current_Task or else
       widget.is_lock_boundary or else widget.cached_lock_target /= expected_boundary or else
       widget.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
    then
      raise Program_Error with "Button_Base.Prepared: hover retirement requires exact held owner";
    end if;
    repaint_needed := repaint_needed or self.hovered;
    self.hovered := False;
  end retire_hover_locked;
end Guiyom.Widget.Button_Base.Prepared;

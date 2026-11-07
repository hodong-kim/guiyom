-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Task_Identification;

package body Guiyom.Widget.Focus.Prepared is
  use type Ada.Task_Identification.Task_Id;

  procedure observe_locked
    (self : Context;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     target : out Guiyom.Widget.Widget_Access;
     generation : out Focus_Generation) is
  begin
    target := null;
    generation := NO_GENERATION;
    if (not expected_boundary.is_lock_boundary and then
        expected_boundary.cached_lock_target /= null) or else
       expected_boundary.lock_count = 0 or else
       expected_boundary.lock_owner /= Ada.Task_Identification.Current_Task
    then
      raise Program_Error with
        "Guiyom.Widget.Focus.Prepared: observation requires the exact held root";
    end if;
    target := self.current;
    generation := self.generation;
  end observe_locked;
end Guiyom.Widget.Focus.Prepared;

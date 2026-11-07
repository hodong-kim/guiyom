-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
package body Guiyom.Widget.Layout.Form.Prepared.Tester is
  use type Guiyom.Widget.Label.Prepared.Candidate_Access;
  function capture_owned_payload_for_test
    (item : Candidate) return Candidate_Observation
  is
    result : Candidate_Observation;
  begin
    if item.release_failed then
      raise Program_Error with "Form Candidate observation after uncertainty";
    end if;
    result.designated_bytes :=
      (Long_Long_Integer(item'Size) + System.Storage_Unit - 1) / System.Storage_Unit;
    result.captured_count := item.count;
    result.row_count := item.row_count;
    result.child_length := Natural(item.children.Length);
    result.child_capacity := Natural(item.children.Capacity);
    result.row_length := Natural(item.rows.Length);
    result.row_capacity := Natural(item.rows.Capacity);
    result.self_holds := (if item.widget = null then 0 else 1);
    for i in 1 .. item.count loop
      declare
        slot_reference : constant Child_Slot_Vectors.Constant_Reference_Type :=
          item.children.Constant_Reference(i);
        slot : Child_Slot renames slot_reference.Element.all;
      begin
        if slot.release_failed then
          raise Program_Error with "Form slot observation after uncertainty";
        end if;
        if slot.widget /= null then
          result.child_holds := result.child_holds + 1;
        end if;
        if slot.candidate /= null then
          result.live_label_candidates := result.live_label_candidates + 1;
        end if;
      end;
    end loop;
    return result;
  end capture_owned_payload_for_test;
end Guiyom.Widget.Layout.Form.Prepared.Tester;

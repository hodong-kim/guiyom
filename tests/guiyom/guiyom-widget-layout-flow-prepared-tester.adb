-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
package body Guiyom.Widget.Layout.Flow.Prepared.Tester is
  function capture_owned_payload_for_test
    (item : Candidate) return Candidate_Observation
  is
    result : Candidate_Observation;
  begin
    if item.release_failed or else
      (item.settlement_started and then not is_settled(item))
    then
      raise Program_Error with "Flow Candidate observation after uncertainty";
    end if;
    result.designated_bytes :=
      (Long_Long_Integer(item'Size) + System.Storage_Unit - 1) / System.Storage_Unit;
    result.captured_count := item.count;
    result.slot_capacity := Natural(item.children.Capacity);
    result.self_holds := (if item.widget = null then 0 else 1);
    for i in 1 .. item.count loop
      if item.children(i).release_failed then
        raise Program_Error with "Flow slot observation after uncertainty";
      end if;
      if item.children(i).held then
        result.inactive_holds := result.inactive_holds + 1;
      end if;
      if item.children(i).box_candidate /= null then
        result.live_box_candidates := result.live_box_candidates + 1;
      end if;
    end loop;
    return result;
  end capture_owned_payload_for_test;
end Guiyom.Widget.Layout.Flow.Prepared.Tester;

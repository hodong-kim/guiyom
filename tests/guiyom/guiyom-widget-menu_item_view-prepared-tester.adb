-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
package body Guiyom.Widget.Menu_Item_View.Prepared.Tester is
  use type Guiyom.Widget.Label.Label_Access;
  use type Guiyom.Widget.Label.Prepared.Candidate_Access;
  function capture_owned_payload_for_test
    (item : Candidate) return Candidate_Observation
  is
    result : Candidate_Observation;
  begin
    if item.release_failed or else item.label_release_failed or else
      (item.settlement_started and then not is_settled(item))
    then
      raise Program_Error with "Menu item Candidate observation after uncertainty";
    end if;
    result.designated_bytes :=
      (Long_Long_Integer(item'Size) + System.Storage_Unit - 1) / System.Storage_Unit;
    result.self_holds := (if item.widget = null then 0 else 1);
    result.label_holds := (if item.label = null then 0 else 1);
    result.live_label_candidates := (if item.label_candidate = null then 0 else 1);
    return result;
  end capture_owned_payload_for_test;
end Guiyom.Widget.Menu_Item_View.Prepared.Tester;

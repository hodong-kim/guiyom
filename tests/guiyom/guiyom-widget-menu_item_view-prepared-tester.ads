-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Widget.Menu_Item_View.Prepared.Tester is
  type Candidate_Observation is record
    designated_bytes : Long_Long_Integer := 0;
    self_holds, label_holds, live_label_candidates : Natural := 0;
  end record;
  -- Exclusive known-live, certainly owned candidate only. No owned-record copy
  -- or child/resource dereference; these scalar flags are not allocator sizes.
  function capture_owned_payload_for_test
    (item : Candidate) return Candidate_Observation;
end Guiyom.Widget.Menu_Item_View.Prepared.Tester;

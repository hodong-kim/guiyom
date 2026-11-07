-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Widget.Layout.Form.Prepared.Tester is
  type Candidate_Observation is record
    designated_bytes : Long_Long_Integer := 0;
    captured_count, row_count : Natural := 0;
    child_length, child_capacity, row_length, row_capacity : Natural := 0;
    self_holds, child_holds, live_label_candidates : Natural := 0;
  end record;
  -- Exclusive, known-live, certainly owned Candidate only; never call after
  -- uncertain child settlement. Reads scalar metadata, never copies a slot or
  -- dereferences its Widget/candidate/resource. Capacity is not allocator bytes.
  function capture_owned_payload_for_test
    (item : Candidate) return Candidate_Observation;
end Guiyom.Widget.Layout.Form.Prepared.Tester;

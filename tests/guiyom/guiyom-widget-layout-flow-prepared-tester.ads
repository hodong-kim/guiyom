-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Widget.Layout.Flow.Prepared.Tester is
  type Candidate_Observation is record
    designated_bytes : Long_Long_Integer := 0;
    captured_count, slot_capacity : Natural := 0;
    self_holds, inactive_holds, live_box_candidates : Natural := 0;
  end record;
  -- Exclusively owned, known-live Candidate only. Refuses uncertain cleanup;
  -- no child Candidate/Widget/resource is dereferenced. Capacity is slots, not
  -- allocator bytes; designated size includes only the vector control object.
  function capture_owned_payload_for_test
    (item : Candidate) return Candidate_Observation;
end Guiyom.Widget.Layout.Flow.Prepared.Tester;

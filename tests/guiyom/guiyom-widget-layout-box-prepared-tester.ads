-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
package Guiyom.Widget.Layout.Box.Prepared.Tester is
  type Candidate_Observation is record
    designated_bytes : Long_Long_Integer := 0;
    captured_count, parent_holds : Natural := 0;
    live_slot_holds, live_child_candidates : Natural := 0;
  end record;
  -- Known-live Candidate, exclusively owned by the fixture task. Never call
  -- after uncertain settlement or disposal. No storage-representation-specific queries are used: the same observer
  -- runs before and after compaction. Inline slots are part of designated_bytes.
  function capture_owned_payload_for_test
    (item : Candidate) return Candidate_Observation;
  -- Isolated flat-three-Label fixture only. Reads stable Box/slot pointer
  -- metadata, never a nested Candidate or potentially consumed resource.
  -- This is no recovery capability and proves no consumed-resource liveness.
  function quarantined_label_slot_for_test
    (item : Candidate; position : Positive) return Boolean;
end Guiyom.Widget.Layout.Box.Prepared.Tester;

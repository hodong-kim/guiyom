-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
-- Passive known-live certain ownership only; no Row_Slot/resource copies.
package Guiyom.Widget.Menu_View.Prepared.Tester is
  type Candidate_Observation is record
    designated_bytes, row_slot_bytes : Long_Long_Integer := 0;
    row_count, row_length, row_capacity : Natural := 0;
    view_holds, column_holds, row_holds : Natural := 0;
    live_item_candidates, live_label_candidates : Natural := 0;
  end record;
  function capture_owned_payload_for_test (item : Candidate)
    return Candidate_Observation;
end Guiyom.Widget.Menu_View.Prepared.Tester;

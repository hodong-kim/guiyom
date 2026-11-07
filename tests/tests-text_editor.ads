-- ============================================================================
-- tests-text_editor.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Reporter;

package Tests.Text_Editor is

  procedure run (reporter : in out Clair.Test.Reporter.Context);
  procedure run_composition_seed_probe (mode : String) with No_Return;

  -- Process-isolated terminal failure fixture; deliberately never retries quarantine.
  procedure run_staging_quarantine_probe
    (parked : Boolean; hidden_origin : Boolean := False;
     selection_emitter : Boolean := False; admitted_work : Boolean := False;
     compound_failure : Boolean := False) with No_Return;

end Tests.Text_Editor;

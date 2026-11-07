-- ============================================================================
-- tests-text_field.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Reporter;

package Tests.Text_Field is

  -- Validates the mathematical integrity of the Text_Field's internal
  -- auto-tracking scroll mechanics without requiring display realization.
  procedure run (reporter : in out Clair.Test.Reporter.Context);

end Tests.Text_Field;

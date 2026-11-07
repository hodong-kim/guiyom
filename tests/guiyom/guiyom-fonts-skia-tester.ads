-- ============================================================================
-- guiyom-fonts-skia-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Fonts.Skia.Tester is

  function get_reference_count (owner : Provider_Owner) return Natural;
  function get_initialization_count (owner : Provider_Owner) return Natural;
  function get_finalization_count (owner : Provider_Owner) return Natural;
  function has_fault (owner : Provider_Owner) return Boolean;

  function get_manager_share_count return Natural;

  procedure reset_diagnostics (owner : in out Provider_Owner);

end Guiyom.Fonts.Skia.Tester;

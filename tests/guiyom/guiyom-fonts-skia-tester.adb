-- ============================================================================
-- guiyom-fonts-skia-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Fonts.Skia.Tester is

  function get_reference_count (owner : Provider_Owner) return Natural is
  begin
    return diagnostic_reference_count (owner);
  end get_reference_count;

  function get_initialization_count (owner : Provider_Owner) return Natural is
  begin
    return diagnostic_initialization_count (owner);
  end get_initialization_count;

  function get_finalization_count (owner : Provider_Owner) return Natural is
  begin
    return diagnostic_finalization_count (owner);
  end get_finalization_count;

  function has_fault (owner : Provider_Owner) return Boolean is
  begin
    return diagnostic_has_fault (owner);
  end has_fault;

  function get_manager_share_count return Natural is
  begin
    return diagnostic_manager_share_count;
  end get_manager_share_count;

  procedure reset_diagnostics (owner : in out Provider_Owner) is
  begin
    reset_diagnostics_for_test (owner);
  end reset_diagnostics;

end Guiyom.Fonts.Skia.Tester;

-- ============================================================================
-- guiyom-icon_theme_resolver.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package body Guiyom.Icon_Theme_Resolver is

  function resolve
    (name             : String;
     requested_extent : Guiyom.Extent)
  return Resolution
  is
    pragma Unreferenced (name, requested_extent);
  begin
    return (others => <>);
  end resolve;

  function path_value (value : Resolution) return String is
  begin
    if value.path_length = 0 then
      return "";
    end if;
    return value.path (1 .. value.path_length);
  end path_value;

end Guiyom.Icon_Theme_Resolver;

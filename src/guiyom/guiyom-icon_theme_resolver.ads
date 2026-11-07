-- ============================================================================
-- guiyom-icon_theme_resolver.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Resources;

package Guiyom.Icon_Theme_Resolver is

  MAX_RESOLVED_PATH_BYTES : constant Positive := 4 * 1024;

  type Resolution_Status is
    (Resolved,
     Unavailable,
     Failed);

  type Resolution is record
    status      : Resolution_Status := Unavailable;
    path_length : Natural range 0 .. MAX_RESOLVED_PATH_BYTES := 0;
    path        : String (1 .. MAX_RESOLVED_PATH_BYTES) := [others => Character'Val(0)];
    color_mode  : Guiyom.Render_Resources.Image_Color_Mode :=
      Guiyom.Render_Resources.Original_Colors;
  end record;

  function resolve
    (name             : String;
     requested_extent : Guiyom.Extent)
  return Resolution;

  function path_value (value : Resolution) return String;

end Guiyom.Icon_Theme_Resolver;

-- ============================================================================
-- skia-graphics.adb
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Interfaces.C;

package body Skia.Graphics is

  procedure skiada_graphics_init
  with import,
       convention => c,
       external_name => "skiada_graphics_init";

  function skiada_graphics_purge_all_caches return Interfaces.C.int
  with import,
       convention => c,
       external_name => "skiada_graphics_purge_all_caches";

  procedure initialize is
  begin
    skiada_graphics_init;
  end initialize;

  procedure purge_all_caches is
    status : constant Interfaces.C.int := skiada_graphics_purge_all_caches;
  begin
    case status is
      when 0 => null;
      when 1 => raise Storage_Error with "SkGraphics cache allocation failed";
      when others => raise Program_Error with "SkGraphics cache purge failed";
    end case;
  end purge_all_caches;

end Skia.Graphics;

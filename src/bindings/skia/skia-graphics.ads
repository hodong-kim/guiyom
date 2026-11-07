-- ============================================================================
-- skia-graphics.ads
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
package Skia.Graphics is

  -- Initializes process-wide Skia graphics state before first use.
  procedure initialize;
  -- SkGraphics::PurgeAllCaches; does not finalize the graphics engine.
  procedure purge_all_caches;

end Skia.Graphics;

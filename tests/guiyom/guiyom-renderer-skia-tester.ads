-- ============================================================================
-- guiyom-renderer-skia-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
package Guiyom.Renderer.Skia.Tester is

  -- Observe the existing paint only; no ownership or state is changed.
  procedure get_paint_stroke
    (self  : Object;
     width : out Float;
     cap   : out Standard.Skia.Paint.Cap);

  -- Borrowed only while the initialized test renderer/frame remains alive.
  function get_canvas
    (self : Object; idx : Guiyom.Frame_Index)
  return Standard.Skia.Canvas.Handle;

end Guiyom.Renderer.Skia.Tester;

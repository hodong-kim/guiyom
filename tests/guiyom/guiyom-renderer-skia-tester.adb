-- ============================================================================
-- guiyom-renderer-skia-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
package body Guiyom.Renderer.Skia.Tester is

  procedure get_paint_stroke
    (self  : Object;
     width : out Float;
     cap   : out Standard.Skia.Paint.Cap) is
  begin
    width := Standard.Skia.Paint.get_stroke_width (self.paint);
    cap := Standard.Skia.Paint.get_stroke_cap (self.paint);
  end get_paint_stroke;

  function get_canvas
    (self : Object; idx : Guiyom.Frame_Index)
  return Standard.Skia.Canvas.Handle is
  begin
    return self.canvases(idx);
  end get_canvas;

end Guiyom.Renderer.Skia.Tester;

-- ============================================================================
-- skia-paint.adb
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Interfaces.C;

package body Skia.Paint is

  function c_create (result : access Handle) return Interfaces.C.int
  with import, convention => c, external_name => "skiada_paint_create";

  procedure c_destroy (ptr : Handle)
  with import, convention => c, external_name => "skiada_paint_destroy";

  procedure c_set_color
    (ptr   : Handle;
     color : Interfaces.Unsigned_32)
  with import, convention => c, external_name => "skiada_paint_set_color";

  procedure c_set_style
    (ptr   : Handle;
     style : Interfaces.C.int)
  with import, convention => c, external_name => "skiada_paint_set_style";

  procedure c_set_stroke_width
    (ptr   : Handle;
     width : Interfaces.C.C_float)
  with import,
       convention => c,
       external_name => "skiada_paint_set_stroke_width";

  function c_get_stroke_width (ptr : Handle) return Interfaces.C.C_float
  with import, convention => c,
       external_name => "skiada_paint_get_stroke_width";

  function c_get_stroke_cap (ptr : Handle) return Interfaces.C.int
  with import, convention => c,
       external_name => "skiada_paint_get_stroke_cap";

  procedure c_set_stroke_cap
    (ptr : Handle;
     cap : Interfaces.C.int)
  with import, convention => c,
       external_name => "skiada_paint_set_stroke_cap";

  procedure c_set_anti_alias
    (ptr     : Handle;
     enabled : Interfaces.C.int)
  with import,
       convention => c,
       external_name => "skiada_paint_set_antialias";

  function c_set_color_filter
    (ptr    : Handle;
     filter : Skia.Color_Filter.Handle)
  return Interfaces.C.int
  with import, convention => c,
       external_name => "skiada_paint_set_color_filter";

  function create return Handle is
    result : aliased Handle := NULL_HANDLE;
    status : constant Interfaces.C.int := c_create (result'Access);
  begin
    case status is
      when 0 => return result;
      when 1 => raise Storage_Error with "SkPaint allocation failed";
      when others => raise Program_Error with "SkPaint creation failed";
    end case;
  end create;

  procedure destroy (self : in out Handle) is
  begin
    if self /= NULL_HANDLE then
      c_destroy (self);
      self := NULL_HANDLE;
    end if;
  end destroy;

  procedure set_color
    (self  : Handle;
     value : Skia.Color) is
  begin
    c_set_color (self, Interfaces.Unsigned_32(value));
  end set_color;

  procedure set_argb
    (self : Handle;
     a    : Interfaces.Unsigned_8;
     r    : Interfaces.Unsigned_8;
     g    : Interfaces.Unsigned_8;
     b    : Interfaces.Unsigned_8) is
  begin
    set_color (self, Skia.make_color (a, r, g, b));
  end set_argb;

  procedure set_style
    (self  : Handle;
     value : Style) is
  begin
    c_set_style (self, Interfaces.C.int(Style'pos (value)));
  end set_style;

  procedure set_stroke_width
    (self  : Handle;
     width : Float) is
  begin
    c_set_stroke_width (self, Interfaces.C.C_float(width));
  end set_stroke_width;

  function get_stroke_width (self : Handle) return Float is
    (Float(c_get_stroke_width (self)));

  function get_stroke_cap (self : Handle) return Cap is
    (Cap'Val (c_get_stroke_cap (self)));

  procedure set_stroke_cap
    (self  : Handle;
     value : Cap) is
  begin
    c_set_stroke_cap (self, Interfaces.C.int(Cap'Pos (value)));
  end set_stroke_cap;

  procedure set_anti_alias
    (self    : Handle;
     enabled : Boolean) is
  begin
    c_set_anti_alias (self, Interfaces.C.int(Boolean'pos (enabled)));
  end set_anti_alias;

  procedure set_color_filter
    (self   : Handle;
     filter : Skia.Color_Filter.Handle)
  is
    status : constant Interfaces.C.int := c_set_color_filter (self, filter);
  begin
    case status is
      when 0 => null;
      when 1 =>
        raise Storage_Error with "SkPaint::setColorFilter allocation failed";
      when others => raise Program_Error with "SkPaint::setColorFilter failed";
    end case;
  end set_color_filter;

end Skia.Paint;

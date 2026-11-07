-- ============================================================================
-- skia-paint.ads
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Interfaces;
with Skia.Color_Filter;
with System;

package Skia.Paint is

  type Handle is private;
  NULL_HANDLE : constant Handle;

  type Style is (Fill, Stroke, Stroke_And_Fill);
  for Style use (Fill => 0, Stroke => 1, Stroke_And_Fill => 2);

  -- SkPaint::Cap uses these exact public numeric identities.
  type Cap is (Butt, Round, Square);
  for Cap use (Butt => 0, Round => 1, Square => 2);

  -- Owns one SkPaint value; destroy releases it and clears the handle.
  function create return Handle;
  procedure destroy (self : in out Handle);

  procedure set_color
    (self  : Handle;
     value : Skia.Color);

  procedure set_argb
    (self : Handle;
     a    : Interfaces.Unsigned_8;
     r    : Interfaces.Unsigned_8;
     g    : Interfaces.Unsigned_8;
     b    : Interfaces.Unsigned_8);

  procedure set_style
    (self  : Handle;
     value : Style);

  procedure set_stroke_width
    (self  : Handle;
     width : Float);

  function get_stroke_width (self : Handle) return Float;
  function get_stroke_cap (self : Handle) return Cap;
  procedure set_stroke_cap
    (self  : Handle;
     value : Cap);

  procedure set_anti_alias
    (self    : Handle;
     enabled : Boolean);

  -- SkPaint::setColorFilter retains a borrowed filter, or clears with null.
  -- The caller keeps its own reference and may release it after this call.
  procedure set_color_filter
    (self   : Handle;
     filter : Skia.Color_Filter.Handle);

private

  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.NULL_ADDRESS);

end Skia.Paint;

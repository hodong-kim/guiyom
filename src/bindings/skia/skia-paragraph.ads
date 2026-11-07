-- ============================================================================
-- skia-paragraph.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces.C;
with System;

package Skia.Paragraph is

  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.NULL_ADDRESS);

  type Rect_Height_Style is
    (Height_Tight,
     Height_Max,
     Height_Include_Line_Spacing_Middle,
     Height_Include_Line_Spacing_Top,
     Height_Include_Line_Spacing_Bottom,
     Height_Strut)
  with convention => c;

  type Rect_Width_Style is (Width_Tight, Width_Max)
  with convention => c;

  type Text_Direction is (Left_To_Right, Right_To_Left)
  with convention => c;
  for Text_Direction use
    (Left_To_Right => 0,
     Right_To_Left => 1);
  for Text_Direction'size use Interfaces.C.int'size;

  type Text_Box is record
    left      : Float;
    top       : Float;
    right     : Float;
    bottom    : Float;
    direction : Text_Direction;
  end record
  with convention => c;

  type Text_Box_Array is array (Natural range <>) of aliased Text_Box;

  -- Consumes the uniquely owned paragraph; null is accepted.
  procedure destroy (self : Handle);

  -- Executes line breaking and paragraph layout for the supplied width.
  procedure layout
    (self      : Handle;
     max_width : Float);

  function get_max_intrinsic_width (self : Handle) return Float;
  function get_height (self : Handle) return Float;
  function get_line_count (self : Handle) return Natural;

  -- Two-pass copied result; caller keeps paragraph stable across the call.
  function get_rects_for_range
    (self    : Handle;
     start_i : Natural;
     end_i   : Natural;
     h_style : Rect_Height_Style;
     w_style : Rect_Width_Style)
  return Text_Box_Array;

  type Affinity is (Upstream, Downstream)
  with convention => c;

  type Glyph_Position is record
    position : Natural;
    aff      : Affinity;
  end record;

  function get_glyph_position_at_coordinate
    (self : Handle;
     dx   : Float;
     dy   : Float)
  return Glyph_Position;

  procedure paint
    (self   : Handle;
     canvas : System.Address;
     x      : Float;
     y      : Float);

private

  pragma import (c, destroy, "skiada_paragraph_destroy");

  function c_layout
    (self      : Handle;
     max_width : Interfaces.C.C_float) return Interfaces.C.int;
  pragma import (c, c_layout, "skiada_paragraph_layout");

  function c_get_max_width (self : Handle) return Interfaces.C.C_float;
  pragma import
    (c, c_get_max_width, "skiada_paragraph_get_max_intrinsic_width");

  function c_get_height (self : Handle) return Interfaces.C.C_float;
  pragma import (c, c_get_height, "skiada_paragraph_get_height");

  function c_get_line_count (self : Handle) return Interfaces.C.size_t;
  pragma import (c, c_get_line_count, "skiada_paragraph_get_line_count");

  function c_get_rects_for_range
    (self     : Handle;
     start_i  : Interfaces.C.unsigned;
     end_i    : Interfaces.C.unsigned;
     h_style  : Interfaces.C.int;
     w_style  : Interfaces.C.int;
     rects    : System.Address;
     capacity : Interfaces.C.size_t;
     result   : access Interfaces.C.size_t)
  return Interfaces.C.int;
  pragma import
    (c, c_get_rects_for_range, "skiada_paragraph_get_rects_for_range");

  function c_get_glyph_position_at_coordinate
    (self         : Handle;
     dx           : Interfaces.C.C_float;
     dy           : Interfaces.C.C_float;
     out_position : access Interfaces.C.int;
     out_affinity : access Interfaces.C.int) return Interfaces.C.int;
  pragma import
    (c,
     c_get_glyph_position_at_coordinate,
     "skiada_paragraph_get_glyph_position_at_coordinate");

  function c_paint
    (self   : Handle;
     canvas : System.Address;
     x      : Interfaces.C.C_float;
     y      : Interfaces.C.C_float) return Interfaces.C.int;
  pragma import (c, c_paint, "skiada_paragraph_paint");

end Skia.Paragraph;

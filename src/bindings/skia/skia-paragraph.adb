-- ============================================================================
-- skia-paragraph.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Skia.Paragraph is

  use type Interfaces.C.size_t;

  procedure check_status (status : Interfaces.C.int) is
  begin
    case status is
      when 0 => null;
      when 1 =>
        raise Storage_Error with "Skia.Paragraph: allocation failed";
      when others =>
        raise Program_Error with "Skia.Paragraph: native operation failed";
    end case;
  end check_status;

  procedure layout
    (self      : Handle;
     max_width : Float) is
  begin
    check_status (c_layout (self, Interfaces.C.C_float(max_width)));
  end layout;

  function get_max_intrinsic_width (self : Handle) return Float is
  begin
    return Float(c_get_max_width (self));
  end get_max_intrinsic_width;

  function get_height (self : Handle) return Float is
  begin
    return Float(c_get_height (self));
  end get_height;

  function get_line_count (self : Handle) return Natural is
  begin
    return Natural(c_get_line_count (self));
  end get_line_count;

  function get_rects_for_range
    (self    : Handle;
     start_i : Natural;
     end_i   : Natural;
     h_style : Rect_Height_Style;
     w_style : Rect_Width_Style)
  return Text_Box_Array
  is
    c_count : aliased Interfaces.C.size_t := 0;
  begin
    check_status
      (c_get_rects_for_range
        (self,
         Interfaces.C.unsigned(start_i),
         Interfaces.C.unsigned(end_i),
         Rect_Height_Style'pos (h_style),
         Rect_Width_Style'pos (w_style),
         System.NULL_ADDRESS,
         0, c_count'access));

    if c_count = 0 then
      return [1 .. 0 => <>];
    end if;

    declare
      result          : Text_Box_Array (1 .. Natural(c_count));
      extracted_count : aliased Interfaces.C.size_t := 0;
    begin
      check_status
        (c_get_rects_for_range
          (self,
           Interfaces.C.unsigned(start_i),
           Interfaces.C.unsigned(end_i),
           Rect_Height_Style'pos (h_style),
           Rect_Width_Style'pos (w_style),
           result(result'first)'address,
           Interfaces.C.size_t(result'length), extracted_count'access));

      if extracted_count /= c_count then
        raise Program_Error with
          "Skia.Paragraph: text-box count changed during extraction";
      end if;

      return result;
    end;
  end get_rects_for_range;

  function get_glyph_position_at_coordinate
    (self : Handle;
     dx   : Float;
     dy   : Float)
  return Glyph_Position
  is
    position : aliased Interfaces.C.int := 0;
    c_affinity : aliased Interfaces.C.int := 0;
  begin
    check_status (c_get_glyph_position_at_coordinate
      (self,
       Interfaces.C.C_float(dx),
       Interfaces.C.C_float(dy),
       position'access,
       c_affinity'access));

    return (position => Natural(position),
            aff      => Affinity'val (Natural(c_affinity)));
  end get_glyph_position_at_coordinate;

  procedure paint
    (self   : Handle;
     canvas : System.Address;
     x      : Float;
     y      : Float) is
  begin
    check_status (c_paint
      (self, canvas, Interfaces.C.C_float(x), Interfaces.C.C_float(y)));
  end paint;

end Skia.Paragraph;

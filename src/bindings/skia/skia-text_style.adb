-- ============================================================================
-- skia-text_style.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Skia.Text_Style is

  procedure check_status (status : Interfaces.C.int) is
  begin
    case status is
      when 0 => null;
      when 1 =>
        raise Storage_Error with "Skia.Text_Style: allocation failed";
      when others =>
        raise Program_Error with "Skia.Text_Style: native operation failed";
    end case;
  end check_status;

  function create return Handle
  is
    result : aliased Handle := NULL_HANDLE;
  begin
    check_status (c_create (result'access));
    return result;
  end create;

  procedure set_font_size
    (self : Handle;
     size : Float) is
  begin
    c_set_font_size (self, Interfaces.C.C_float(size));
  end set_font_size;

  procedure set_font_families
    (self     : Handle;
     families : Skia.String_View_Array)
  is
    values : constant System.Address :=
      (if families'length = 0 then System.NULL_ADDRESS
       else families(families'first)'address);
  begin
    check_status (c_set_font_families
      (self, values, Interfaces.C.size_t(families'length)));
  end set_font_families;

  procedure set_font_style
    (self   : Handle;
     weight : Interfaces.C.int;
     width  : Interfaces.C.int;
     slant  : Interfaces.C.int) is
  begin
    c_set_font_style (self, weight, width, slant);
  end set_font_style;

  procedure set_color
    (self  : Handle;
     color : Skia.Color) is
  begin
    c_set_color (self, color);
  end set_color;

  procedure set_decoration
    (self  : Handle;
     value : Decoration) is
  begin
    c_set_decoration
      (self, Interfaces.C.int(value));
  end set_decoration;

end Skia.Text_Style;

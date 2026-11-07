-- ============================================================================
-- skia-strut_style.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package body Skia.Strut_Style is

  function c_create (result : access Handle) return Interfaces.C.int
  with import,
       convention => c,
       external_name => "skiada_strut_style_create";

  procedure c_destroy (self : Handle)
  with import,
       convention => c,
       external_name => "skiada_strut_style_destroy";

  function c_set_font_families
    (self   : Handle;
     values : System.Address;
     count  : Interfaces.C.size_t) return Interfaces.C.int
  with import,
       convention => c,
       external_name => "skiada_strut_style_set_font_families";

  procedure c_set_font_size
    (self : Handle;
     size : Interfaces.C.C_float)
  with import,
       convention => c,
       external_name => "skiada_strut_style_set_font_size";

  procedure c_set_font_style
    (self   : Handle;
     weight : Interfaces.C.int;
     width  : Interfaces.C.int;
     slant  : Interfaces.C.int)
  with import,
       convention => c,
       external_name => "skiada_strut_style_set_font_style";

  procedure c_set_strut_enabled
    (self    : Handle;
     enabled : Interfaces.C.int)
  with import,
       convention => c,
       external_name => "skiada_strut_style_set_strut_enabled";

  procedure c_set_force_strut_height
    (self  : Handle;
     force : Interfaces.C.int)
  with import,
       convention => c,
       external_name => "skiada_strut_style_set_force_strut_height";

  procedure check_status (status : Interfaces.C.int) is
  begin
    case status is
      when 0 => null;
      when 1 =>
        raise Storage_Error with "Skia.Strut_Style: allocation failed";
      when others =>
        raise Program_Error with "Skia.Strut_Style: native operation failed";
    end case;
  end check_status;

  function create return Handle
  is
    result : aliased Handle := NULL_HANDLE;
  begin
    check_status (c_create (result'access));
    return result;
  end create;

  procedure destroy (self : Handle) is
  begin
    if self /= NULL_HANDLE then
      c_destroy (self);
    end if;
  end destroy;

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

  procedure set_font_size
    (self : Handle;
     size : Float) is
  begin
    c_set_font_size (self, Interfaces.C.C_float(size));
  end set_font_size;

  procedure set_font_style
    (self   : Handle;
     weight : Interfaces.C.int;
     width  : Interfaces.C.int;
     slant  : Interfaces.C.int) is
  begin
    c_set_font_style (self, weight, width, slant);
  end set_font_style;

  procedure set_strut_enabled
    (self    : Handle;
     enabled : Boolean) is
  begin
    c_set_strut_enabled (self, Interfaces.C.int(Boolean'pos (enabled)));
  end set_strut_enabled;

  procedure set_force_strut_height
    (self  : Handle;
     force : Boolean) is
  begin
    c_set_force_strut_height (self, Interfaces.C.int(Boolean'pos (force)));
  end set_force_strut_height;

end Skia.Strut_Style;

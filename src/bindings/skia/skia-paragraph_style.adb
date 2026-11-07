-- ============================================================================
-- skia-paragraph_style.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Skia.Paragraph_Style is

  procedure check_status (status : Interfaces.C.int) is
  begin
    case status is
      when 0 => null;
      when 1 =>
        raise Storage_Error with "Skia.Paragraph_Style: allocation failed";
      when others =>
        raise Program_Error with
          "Skia.Paragraph_Style: native operation failed";
    end case;
  end check_status;

  function create return Handle
  is
    result : aliased Handle := NULL_HANDLE;
  begin
    check_status (c_create (result'access));
    return result;
  end create;

  procedure set_text_style
    (self       : Handle;
     text_style : Skia.Text_Style.Handle) is
  begin
    check_status (c_set_text_style (self, text_style));
  end set_text_style;

  procedure set_strut_style
    (self        : Handle;
     strut_style : Skia.Strut_Style.Handle) is
  begin
    check_status (c_set_strut_style (self, strut_style));
  end set_strut_style;

end Skia.Paragraph_Style;

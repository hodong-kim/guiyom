-- ============================================================================
-- skia-paragraph_builder.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Skia.Paragraph_Builder is

  procedure check_status (status : Interfaces.C.int) is
  begin
    case status is
      when 0 => null;
      when 1 =>
        raise Storage_Error with "Skia.Paragraph_Builder: allocation failed";
      when others =>
        raise Program_Error with
          "Skia.Paragraph_Builder: native operation failed";
    end case;
  end check_status;

  function make
    (style           : Skia.Paragraph_Style.Handle;
     font_collection : Skia.Font_Collection.Handle;
     unicode         : Skia.Unicode.Handle)
  return Handle
  is
    result : aliased Handle := NULL_HANDLE;
  begin
    check_status (c_make (style, font_collection, unicode, result'access));
    return result;
  end make;

  function build (self : Handle) return Skia.Paragraph.Handle
  is
    result : aliased Skia.Paragraph.Handle := Skia.Paragraph.NULL_HANDLE;
  begin
    check_status (c_build (self, result'access));
    return result;
  end build;

  procedure add_text
    (self : Handle;
     text : String) is
  begin
    if text'length = 0 then
      return;
    end if;

    check_status (c_add_text
      (self,
       text(text'first)'address,
       Interfaces.C.size_t(text'length)));
  end add_text;

end Skia.Paragraph_Builder;

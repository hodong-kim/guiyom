-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
with Interfaces.C;

package body Skia.Unicode is
  function c_make (result : access Handle) return Interfaces.C.int
  with import, convention => c, external_name => "skiada_unicode_icu_make";

  function make_icu return Handle
  is
    result : aliased Handle := NULL_HANDLE;
    status : Interfaces.C.int;
  begin
    status := c_make (result'access);
    case status is
      when 0 => null;
      when 1 => raise Storage_Error with "SkUnicode ICU allocation failed";
      when others => raise Program_Error with "SkUnicode ICU factory failed";
    end case;
    return result;
  end make_icu;
end Skia.Unicode;

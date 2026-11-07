-- ============================================================================
-- skia-data.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Interfaces.C;

package body Skia.Data is

  function c_make
    (path : Interfaces.C.char_array; result : access Handle)
  return Interfaces.C.int
  with import,
       convention => c,
       external_name => "skiada_data_make_from_file_name";

  procedure c_unref (self : Handle)
  with import, convention => c, external_name => "skiada_data_unref";

  function make_from_file_name (path : String) return Handle
  is
    c_path : constant Interfaces.C.char_array := Interfaces.C.to_c (path);
    result : aliased Handle := NULL_HANDLE;
    status : constant Interfaces.C.int := c_make (c_path, result'Access);
  begin
    case status is
      when 0 => return result;
      when 1 => raise Storage_Error with "SkData allocation failed";
      when others => raise Program_Error with "SkData file mapping failed";
    end case;
  end make_from_file_name;

  procedure unref (self : Handle) is
  begin
    if self /= NULL_HANDLE then
      c_unref (self);
    end if;
  end unref;

end Skia.Data;

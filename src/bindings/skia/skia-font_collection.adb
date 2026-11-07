-- ============================================================================
-- skia-font_collection.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Interfaces.C;

package body Skia.Font_Collection is

  procedure check_status (status : Interfaces.C.int) is
  begin
    case status is
      when 0 => null;
      when 1 =>
        raise Storage_Error with "Skia FontCollection allocation failed";
      when others => raise Program_Error with "Skia FontCollection failed";
    end case;
  end check_status;

  function c_create (result : access Handle) return Interfaces.C.int
  with import,
       convention => c,
       external_name => "skiada_font_collection_create";

  procedure c_unref (self : Handle)
  with import,
       convention => c,
       external_name => "skiada_font_collection_unref";

  function c_set_default_font_manager
    (self : Handle;
     mgr  : Skia.FontMgr.Handle) return Interfaces.C.int
  with import,
       convention => c,
       external_name => "skiada_font_collection_set_default_font_manager";

  function create return Handle
  is
    result : aliased Handle := NULL_HANDLE;
  begin
    check_status (c_create (result'access));
    return result;
  end create;

  procedure unref (self : Handle) is
  begin
    if self /= NULL_HANDLE then
      c_unref (self);
    end if;
  end unref;

  procedure set_default_font_manager
    (self : Handle;
     mgr  : Skia.FontMgr.Handle) is
  begin
    check_status (c_set_default_font_manager (self, mgr));
  end set_default_font_manager;

end Skia.Font_Collection;

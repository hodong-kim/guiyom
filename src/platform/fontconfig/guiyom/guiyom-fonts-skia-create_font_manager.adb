-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
with Interfaces.C;
with System;

separate (Guiyom.Fonts.Skia)
function create_font_manager return Standard.Skia.FontMgr.Handle
is
  function make_scanner (result : access System.Address)
  return Interfaces.C.int
  with import, convention => c,
       external_name => "skiada_fontscanner_make_freetype";

  -- The C call clears this actual aliased cell before any fallible transfer.
  -- No Ada in-out copy-back is relied upon after an exception.
  function make_manager
    (config  : System.Address;
     scanner : access System.Address;
     result  : access Standard.Skia.FontMgr.Handle)
  return Interfaces.C.int
  with import, convention => c,
       external_name => "skiada_fontmgr_new_fontconfig";

  use type System.Address;
  use type Interfaces.C.int;
  scanner : aliased System.Address := System.NULL_ADDRESS;
  result  : aliased Standard.Skia.FontMgr.Handle :=
    Standard.Skia.FontMgr.NULL_HANDLE;
  status  : Interfaces.C.int;
begin
  status := make_scanner (scanner'access);
  if status /= 0 or else scanner = System.NULL_ADDRESS then
    if status = 1 then
      raise Storage_Error with "Skia FreeType scanner allocation failed";
    end if;
    raise Program_Error with "Skia FreeType scanner factory failed";
  end if;
  -- Native platform choice and null/default FontConfig policy belong here.
  status := make_manager (System.NULL_ADDRESS, scanner'access, result'access);
  case status is
    when 0 => null;
    when 1 => raise Storage_Error with "Skia font-manager allocation failed";
    when others => raise Program_Error with "Skia font-manager factory failed";
  end case;
  return result;
end create_font_manager;

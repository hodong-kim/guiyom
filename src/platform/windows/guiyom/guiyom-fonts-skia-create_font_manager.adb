-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
with Interfaces.C;
with System;

separate (Guiyom.Fonts.Skia)
function create_font_manager return Standard.Skia.FontMgr.Handle
is
  function make_manager
    (factory    : System.Address;
     collection : System.Address;
     result     : access Standard.Skia.FontMgr.Handle)
  return Interfaces.C.int
  with import, convention => c,
       external_name => "skiada_fontmgr_new_directwrite";

  result : aliased Standard.Skia.FontMgr.Handle :=
    Standard.Skia.FontMgr.NULL_HANDLE;
  status : Interfaces.C.int;
begin
  status := make_manager
    (System.NULL_ADDRESS, System.NULL_ADDRESS, result'access);
  case status is
    when 0 => null;
    when 1 => raise Storage_Error with "Skia font-manager allocation failed";
    when others => raise Program_Error with "Skia font-manager factory failed";
  end case;
  return result;
end create_font_manager;

-- ============================================================================
-- guiyom_demo_native_path.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Command_Line;
with Ada.Directories;
with GNAT.OS_Lib;

package body Guiyom_Demo_Native_Path is

  use type GNAT.OS_Lib.String_Access;

  function current_directory return Guiyom.Widget.File_Dialog.Native_Path is
  begin
    return Guiyom.Widget.File_Dialog.make_posix_path
      (Ada.Directories.Current_Directory);
  end current_directory;

  function asset_directory return Guiyom.Widget.File_Dialog.Native_Path
  is
    executable : GNAT.OS_Lib.String_Access :=
      GNAT.OS_Lib.Locate_Exec_On_Path (Ada.Command_Line.Command_Name);
  begin
    if executable = null then
      raise Ada.Directories.Name_Error with
        "Guiyom demo cannot locate its executable";
    end if;

    declare
      full_name : constant String :=
        GNAT.OS_Lib.Normalize_Pathname (executable.all);
    begin
      GNAT.OS_Lib.Free (executable);
      if full_name = "" then
        raise Ada.Directories.Name_Error with
          "Guiyom demo cannot resolve its executable path";
      end if;
      return Guiyom.Widget.File_Dialog.make_posix_path
        (Ada.Directories.Compose
           (Ada.Directories.Containing_Directory (full_name), "demo"));
    end;
  exception
    when others =>
      GNAT.OS_Lib.Free (executable);
      raise;
  end asset_directory;

  function asset_file_name
    (directory : Guiyom.Widget.File_Dialog.Native_Path;
     name      : String)
  return String is
  begin
    return Ada.Directories.Compose
      (Guiyom.Widget.File_Dialog.posix_bytes_of (directory), name);
  end asset_file_name;

end Guiyom_Demo_Native_Path;

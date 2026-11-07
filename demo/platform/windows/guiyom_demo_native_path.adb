-- ============================================================================
-- guiyom_demo_native_path.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.IO_Exceptions;
with Ada.Strings.UTF_Encoding.Wide_Strings;
with Interfaces;
with System;

package body Guiyom_Demo_Native_Path is

  subtype DWORD is Interfaces.Unsigned_32;
  use type DWORD;
  use type Interfaces.Unsigned_16;

  MAX_DIRECTORY_UNITS : constant DWORD := 32_768;

  type UTF16_Buffer is array (Natural range <>) of aliased Interfaces.Unsigned_16
  with Convention => C;

  function get_current_directory_w
    (buffer_length : DWORD;
     buffer        : System.Address) return DWORD
  with Import,
       Convention    => Stdcall,
       External_Name => "GetCurrentDirectoryW";

  function get_module_file_name_w
    (module        : System.Address;
     buffer        : System.Address;
     buffer_length : DWORD)
  return DWORD
  with Import,
       Convention    => Stdcall,
       External_Name => "GetModuleFileNameW";

  function current_directory return Guiyom.Widget.File_Dialog.Native_Path
  is
    required : constant DWORD :=
      get_current_directory_w (0, System.NULL_ADDRESS);
  begin
    if required = 0 or else required > MAX_DIRECTORY_UNITS then
      raise Program_Error with
        "Guiyom demo cannot capture the native current directory";
    end if;

    declare
      buffer : aliased UTF16_Buffer (0 .. Natural(required) - 1);
      copied : constant DWORD :=
        get_current_directory_w (required, buffer'Address);
    begin
      if copied = 0 or else copied >= required then
        raise Program_Error with
          "Guiyom demo current directory changed during capture";
      end if;

      declare
        units : Wide_String (1 .. Natural(copied));
      begin
        for index in units'Range loop
          units(index) := Wide_Character'Val
            (Natural(buffer(index - units'First)));
        end loop;
        return Guiyom.Widget.File_Dialog.make_windows_path (units);
      end;
    end;
  end current_directory;

  function asset_directory return Guiyom.Widget.File_Dialog.Native_Path
  is
    buffer : aliased UTF16_Buffer (0 .. Natural(MAX_DIRECTORY_UNITS) - 1);
    copied : constant DWORD := get_module_file_name_w
      (System.NULL_ADDRESS, buffer'address, MAX_DIRECTORY_UNITS);
  begin
    if copied = 0 or else copied >= MAX_DIRECTORY_UNITS then
      raise Ada.IO_Exceptions.Name_Error with
        "Guiyom demo cannot capture its executable path";
    end if;

    for index in reverse 0 .. Natural(copied) - 1 loop
      if buffer(index) = 16#5C# or else buffer(index) = 16#2F# then
        declare
          directory : Wide_String (1 .. index + 1);
        begin
          for item in directory'range loop
            directory(item) := Wide_Character'val (buffer(item - 1));
          end loop;
          return Guiyom.Widget.File_Dialog.make_windows_path
            (directory & "demo");
        end;
      end if;
    end loop;
    raise Ada.IO_Exceptions.Name_Error with
      "Guiyom demo executable path has no directory";
  end asset_directory;

  function asset_file_name
    (directory : Guiyom.Widget.File_Dialog.Native_Path;
     name      : String)
  return String is
  begin
    return Ada.Strings.UTF_Encoding.Wide_Strings.Encode
      (Guiyom.Widget.File_Dialog.windows_units_of (directory)) & "\" & name;
  end asset_file_name;

end Guiyom_Demo_Native_Path;

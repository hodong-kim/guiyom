-- ============================================================================
-- tests-icon_theme_resolver.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Clair.Test.Assertions;
with Guiyom.Icon_Theme_Resolver;
with Guiyom.Render_Resources;

package body Tests.Icon_Theme_Resolver is

  use type Guiyom.Icon_Theme_Resolver.Resolution_Status;
  use type Guiyom.Render_Resources.Image_Color_Mode;

  FIXTURE_ROOT : constant String := "build/tmp/icon-theme-resolver-test";

  type Saved_Value is record
    exists : Boolean := False;
    value  : Ada.Strings.Unbounded.Unbounded_String;
  end record;

  function save_variable (name : String) return Saved_Value
  is
    result : Saved_Value;
  begin
    result.exists := Ada.Environment_Variables.Exists (name);
    if result.exists then
      result.value := Ada.Strings.Unbounded.To_Unbounded_String
        (Ada.Environment_Variables.Value (name));
    end if;
    return result;
  end save_variable;

  procedure restore_variable (name : String; saved : Saved_Value) is
  begin
    if saved.exists then
      Ada.Environment_Variables.Set
        (name, Ada.Strings.Unbounded.To_String (saved.value));
    else
      Ada.Environment_Variables.Clear (name);
    end if;
  end restore_variable;

  procedure write_file (path : String; contents : String) is
    file : Ada.Text_IO.File_Type;
  begin
    Ada.Text_IO.Create (file, Ada.Text_IO.Out_File, path);
    Ada.Text_IO.Put (file, contents);
    Ada.Text_IO.Close (file);
  exception
    when others =>
      if Ada.Text_IO.Is_Open (file) then
        Ada.Text_IO.Close (file);
      end if;
      raise;
  end write_file;

  procedure prepare_fixture is
  begin
    if Ada.Directories.Exists (FIXTURE_ROOT) then
      Ada.Directories.Delete_Tree (FIXTURE_ROOT);
    end if;

    Ada.Directories.Create_Path
      (FIXTURE_ROOT & "/share/icons/Selected/24x24/actions");
    Ada.Directories.Create_Path
      (FIXTURE_ROOT & "/share/icons/Demo/symbolic/actions");
    Ada.Directories.Create_Path
      (FIXTURE_ROOT & "/share/icons/Demo/16x16/actions");
    Ada.Directories.Create_Path
      (FIXTURE_ROOT & "/share/icons/Demo/48x48/actions");
    Ada.Directories.Create_Path
      (FIXTURE_ROOT & "/share/icons/hicolor/32x32/actions");
    Ada.Directories.Create_Path
      (FIXTURE_ROOT & "/config/gtk-3.0");
    Ada.Directories.Create_Path (FIXTURE_ROOT & "/home");

    write_file
      (FIXTURE_ROOT & "/config/gtk-3.0/settings.ini",
       "[Settings]" & ASCII.LF &
       "gtk-icon-theme-name=Selected" & ASCII.LF);

    write_file
      (FIXTURE_ROOT & "/share/icons/Selected/index.theme",
       "[Icon Theme]" & ASCII.LF &
       "Name=Selected" & ASCII.LF &
       "Comment=Selected" & ASCII.LF &
       "Directories=24x24/actions" & ASCII.LF &
       "Inherits=Demo" & ASCII.LF & ASCII.LF &
       "[24x24/actions]" & ASCII.LF &
       "Size=24" & ASCII.LF &
       "Type=Fixed" & ASCII.LF &
       "Context=Actions" & ASCII.LF);

    write_file
      (FIXTURE_ROOT & "/share/icons/Demo/index.theme",
       "[Icon Theme]" & ASCII.LF &
       "Name=Demo" & ASCII.LF &
       "Comment=Demo" & ASCII.LF &
       "Directories=symbolic/actions,16x16/actions,48x48/actions" &
       ASCII.LF & ASCII.LF &
       "[symbolic/actions]" & ASCII.LF &
       "Size=16" & ASCII.LF &
       "Type=Scalable" & ASCII.LF &
       "MinSize=1" & ASCII.LF &
       "MaxSize=512" & ASCII.LF &
       "Context=Actions" & ASCII.LF & ASCII.LF &
       "[16x16/actions]" & ASCII.LF &
       "Size=16" & ASCII.LF &
       "Type=Fixed" & ASCII.LF &
       "Context=Actions" & ASCII.LF & ASCII.LF &
       "[48x48/actions]" & ASCII.LF &
       "Size=48" & ASCII.LF &
       "Type=Fixed" & ASCII.LF &
       "Context=Actions" & ASCII.LF);

    write_file
      (FIXTURE_ROOT & "/share/icons/hicolor/index.theme",
       "[Icon Theme]" & ASCII.LF &
       "Name=hicolor" & ASCII.LF &
       "Comment=fallback" & ASCII.LF &
       "Directories=32x32/actions" & ASCII.LF & ASCII.LF &
       "[32x32/actions]" & ASCII.LF &
       "Size=32" & ASCII.LF &
       "Type=Fixed" & ASCII.LF &
       "Context=Actions" & ASCII.LF);

    write_file
      (FIXTURE_ROOT &
       "/share/icons/Demo/symbolic/actions/list-add-symbolic.svg",
       "<svg/>" & ASCII.LF);
    write_file
      (FIXTURE_ROOT & "/share/icons/Demo/16x16/actions/size-choice.png",
       "16");
    write_file
      (FIXTURE_ROOT & "/share/icons/Demo/48x48/actions/size-choice.png",
       "48");
    write_file
      (FIXTURE_ROOT & "/share/icons/hicolor/32x32/actions/geany-build.png",
       "png");
  end prepare_fixture;

  procedure test_exact_lookup_and_color_mode
    (reporter : in out Clair.Test.Reporter.Context)
  is
    data_dirs_saved : constant Saved_Value := save_variable ("XDG_DATA_DIRS");
    data_home_saved : constant Saved_Value := save_variable ("XDG_DATA_HOME");
    config_saved    : constant Saved_Value := save_variable ("XDG_CONFIG_HOME");
    desktop_saved   : constant Saved_Value :=
      save_variable ("XDG_CURRENT_DESKTOP");
    home_saved      : constant Saved_Value := save_variable ("HOME");

    symbolic : Guiyom.Icon_Theme_Resolver.Resolution;
    regular  : Guiyom.Icon_Theme_Resolver.Resolution;
    custom   : Guiyom.Icon_Theme_Resolver.Resolution;
    closest  : Guiyom.Icon_Theme_Resolver.Resolution;
  begin
    prepare_fixture;
    Ada.Environment_Variables.Set
      ("XDG_DATA_DIRS", FIXTURE_ROOT & "/share");
    Ada.Environment_Variables.Set
      ("XDG_DATA_HOME", FIXTURE_ROOT & "/data-home");
    Ada.Environment_Variables.Set
      ("XDG_CONFIG_HOME", FIXTURE_ROOT & "/config");
    Ada.Environment_Variables.Set ("XDG_CURRENT_DESKTOP", "TEST");
    Ada.Environment_Variables.Set ("HOME", FIXTURE_ROOT & "/home");

    symbolic :=
      Guiyom.Icon_Theme_Resolver.resolve ("list-add-symbolic", 24);
    regular := Guiyom.Icon_Theme_Resolver.resolve ("list-add", 24);
    custom := Guiyom.Icon_Theme_Resolver.resolve ("geany-build", 32);
    closest := Guiyom.Icon_Theme_Resolver.resolve ("size-choice", 40);

    Clair.Test.Assertions.assert_true
      (reporter,
       symbolic.status = Guiyom.Icon_Theme_Resolver.Resolved and then
       symbolic.color_mode = Guiyom.Render_Resources.Theme_Foreground and then
       Ada.Strings.Fixed.Index
         (Guiyom.Icon_Theme_Resolver.path_value (symbolic),
          "/Demo/symbolic/actions/list-add-symbolic.svg") /= 0,
       "Symbolic exact names must preserve identity and publish Theme foreground metadata.");

    Clair.Test.Assertions.assert_true
      (reporter,
       regular.status = Guiyom.Icon_Theme_Resolver.Unavailable,
       "A regular icon name must not auto-substitute a symbolic sibling.");

    Clair.Test.Assertions.assert_true
      (reporter,
       custom.status = Guiyom.Icon_Theme_Resolver.Resolved and then
       custom.color_mode = Guiyom.Render_Resources.Original_Colors and then
       Ada.Strings.Fixed.Index
         (Guiyom.Icon_Theme_Resolver.path_value (custom),
          "/hicolor/32x32/actions/geany-build.png") /= 0,
       "Arbitrary application icon names must resolve through hicolor with original colors.");

    Clair.Test.Assertions.assert_true
      (reporter,
       closest.status = Guiyom.Icon_Theme_Resolver.Resolved and then
       Ada.Strings.Fixed.Index
         (Guiyom.Icon_Theme_Resolver.path_value (closest),
          "/48x48/actions/size-choice.png") /= 0,
       "Freedesktop lookup must select the closest size within the current inheritance tree.");

    restore_variable ("XDG_DATA_DIRS", data_dirs_saved);
    restore_variable ("XDG_DATA_HOME", data_home_saved);
    restore_variable ("XDG_CONFIG_HOME", config_saved);
    restore_variable ("XDG_CURRENT_DESKTOP", desktop_saved);
    restore_variable ("HOME", home_saved);
    Ada.Directories.Delete_Tree (FIXTURE_ROOT);
  exception
    when others =>
      restore_variable ("XDG_DATA_DIRS", data_dirs_saved);
      restore_variable ("XDG_DATA_HOME", data_home_saved);
      restore_variable ("XDG_CONFIG_HOME", config_saved);
      restore_variable ("XDG_CURRENT_DESKTOP", desktop_saved);
      restore_variable ("HOME", home_saved);
      if Ada.Directories.Exists (FIXTURE_ROOT) then
        Ada.Directories.Delete_Tree (FIXTURE_ROOT);
      end if;
      raise;
  end test_exact_lookup_and_color_mode;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Freedesktop exact named-icon lookup and color metadata",
       test_exact_lookup_and_color_mode'access);
  end run;

end Tests.Icon_Theme_Resolver;

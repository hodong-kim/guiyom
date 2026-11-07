-- ============================================================================
-- tests-default_runtime_selection.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Environment_Variables;
with Ada.Strings.Unbounded;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Default_Runtime;
with Guiyom.Display.Unix_Selection;
with Guiyom.Display_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Identity.Wayland;
with Guiyom.Provider_Identity.XCB;
with Guiyom.Runtime;

package body Tests.Default_Runtime_Selection is

  use type Clair.Status.Code;
  use type Guiyom.Display.Unix_Selection.Backend_Kind;
  use type Guiyom.Display_Provider.Provider_Access;
  use type Guiyom.Provider_Identity.Provider_Id;

  type Saved_Environment is record
    wayland_exists : Boolean := False;
    display_exists : Boolean := False;
    wayland_value  : Ada.Strings.Unbounded.Unbounded_String;
    display_value  : Ada.Strings.Unbounded.Unbounded_String;
  end record;

  function save_environment return Saved_Environment is
    result : Saved_Environment;
  begin
    result.wayland_exists :=
      Ada.Environment_Variables.exists ("WAYLAND_DISPLAY");
    result.display_exists := Ada.Environment_Variables.exists ("DISPLAY");
    if result.wayland_exists then
      result.wayland_value := Ada.Strings.Unbounded.to_unbounded_string
        (Ada.Environment_Variables.value ("WAYLAND_DISPLAY"));
    end if;
    if result.display_exists then
      result.display_value := Ada.Strings.Unbounded.to_unbounded_string
        (Ada.Environment_Variables.value ("DISPLAY"));
    end if;
    return result;
  end save_environment;

  procedure restore_environment (saved : Saved_Environment) is
  begin
    if saved.wayland_exists then
      Ada.Environment_Variables.set
        ("WAYLAND_DISPLAY",
         Ada.Strings.Unbounded.to_string (saved.wayland_value));
    else
      Ada.Environment_Variables.clear ("WAYLAND_DISPLAY");
    end if;

    if saved.display_exists then
      Ada.Environment_Variables.set
        ("DISPLAY", Ada.Strings.Unbounded.to_string (saved.display_value));
    else
      Ada.Environment_Variables.clear ("DISPLAY");
    end if;
  end restore_environment;

  procedure assert_default_identity
    (reporter : in out Clair.Test.Reporter.Context;
     expected : Guiyom.Provider_Identity.Provider_Id;
     message  : String)
  is
    owner   : Guiyom.Default_Runtime.Owner;
    runtime : Guiyom.Default_Runtime.Runtime_Access;
    provider : Guiyom.Display_Provider.Provider_Access;
    status  : Clair.Status.Code;
  begin
    status := Guiyom.Default_Runtime.initialize (owner);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(status), Integer(Clair.Status.OK),
       "Default Runtime initialization must succeed for selection tests.");
    if status /= Clair.Status.OK then
      return;
    end if;

    runtime := Guiyom.Default_Runtime.get_runtime (owner);
    provider := Guiyom.Runtime.get_display_provider (runtime.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       provider /= null and then
       Guiyom.Display_Provider.get_identity (provider.all) = expected,
       message);

    status := Guiyom.Default_Runtime.finalize (owner);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(status), Integer(Clair.Status.OK),
       "Default Runtime finalization must release the selected Provider.");
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Default_Runtime.is_empty (owner),
       "Default Runtime finalization must return its owner to Empty.");
  exception
    when others =>
      declare
        ignored : constant Clair.Status.Code :=
          Guiyom.Default_Runtime.finalize (owner);
        pragma unreferenced (ignored);
      begin
        null;
      end;
      raise;
  end assert_default_identity;

  procedure test_policy_prefers_wayland_over_xwayland
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Unix_Selection.choose ("wayland-0", ":0") =
         Guiyom.Display.Unix_Selection.Wayland_Backend and then
       Guiyom.Display.Unix_Selection.choose ("", ":0") =
         Guiyom.Display.Unix_Selection.XCB_Backend and then
       Guiyom.Display.Unix_Selection.choose ("", "") =
         Guiyom.Display.Unix_Selection.XCB_Backend,
       "Unix default selection must prefer Wayland when XWayland DISPLAY " &
       "also exists, use XCB for X11, and preserve the legacy headless " &
       "fallback.");
  end test_policy_prefers_wayland_over_xwayland;

  procedure test_default_runtime_tracks_desktop_environment
    (reporter : in out Clair.Test.Reporter.Context)
  is
    saved : constant Saved_Environment := save_environment;
  begin
    Ada.Environment_Variables.set ("WAYLAND_DISPLAY", "wayland-test");
    Ada.Environment_Variables.set ("DISPLAY", ":99");
    assert_default_identity
      (reporter,
       Guiyom.Provider_Identity.Wayland.DISPLAY_PROVIDER_ID,
       "WAYLAND_DISPLAY must select the Wayland Provider even when DISPLAY " &
       "is set.");

    Ada.Environment_Variables.clear ("WAYLAND_DISPLAY");
    Ada.Environment_Variables.set ("DISPLAY", ":99");
    assert_default_identity
      (reporter,
       Guiyom.Provider_Identity.XCB.DISPLAY_PROVIDER_ID,
       "An X11 DISPLAY without WAYLAND_DISPLAY must select the XCB Provider.");

    restore_environment (saved);
  exception
    when others =>
      restore_environment (saved);
      raise;
  end test_default_runtime_tracks_desktop_environment;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Unix default backend policy prefers native Wayland",
       test_policy_prefers_wayland_over_xwayland'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Default Runtime follows Wayland/X11 environment",
       test_default_runtime_tracks_desktop_environment'access);
  end run;

end Tests.Default_Runtime_Selection;

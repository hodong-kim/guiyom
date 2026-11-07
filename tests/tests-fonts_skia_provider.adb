-- ============================================================================
-- tests-fonts_skia_provider.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Font_Provider;
with Guiyom.Fonts.Skia;
with Guiyom.Fonts.Skia.Tester;
with Guiyom.Graphics.Skia;
with Guiyom.Graphics_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Identity.Skia;
with Skia.FontMgr;

package body Tests.Fonts_Skia_Provider is

  use type Clair.Status.Code;
  use type Guiyom.Font_Provider.Provider_Access;
  use type Guiyom.Graphics_Provider.Provider_Access;
  use type Guiyom.Provider_Identity.Provider_Id;
  use type Guiyom.Provider_Identity.Resource_Family_Id;
  use type Standard.Skia.FontMgr.Handle;

  type Provider_Fixture is limited record
    graphics_owner : Guiyom.Graphics.Skia.Provider_Owner;
    font_owner     : Guiyom.Fonts.Skia.Provider_Owner;
    graphics_live  : Boolean := False;
  end record;

  procedure assert_status
    (reporter : in out Clair.Test.Reporter.Context;
     actual   : Clair.Status.Code;
     expected : Clair.Status.Code;
     message  : String) is
  begin
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(actual), Integer(expected), message);
  end assert_status;

  function font_provider (fixture : Provider_Fixture)
  return Guiyom.Font_Provider.Provider_Access is
  begin
    return Guiyom.Fonts.Skia.get_provider (fixture.font_owner);
  end font_provider;

  function graphics_provider (fixture : Provider_Fixture)
  return Guiyom.Graphics_Provider.Provider_Access is
  begin
    return Guiyom.Graphics.Skia.get_provider (fixture.graphics_owner);
  end graphics_provider;

  procedure release_font_all (fixture : in out Provider_Fixture)
  is
    current : constant Guiyom.Font_Provider.Provider_Access :=
      font_provider (fixture);
    status : Clair.Status.Code;
  begin
    if current = null then
      return;
    end if;
    for index in 1 ..
      Guiyom.Fonts.Skia.Tester.get_reference_count (fixture.font_owner)
    loop
      pragma unreferenced (index);
      status := Guiyom.Font_Provider.release (current.all);
      exit when status /= Clair.Status.OK;
    end loop;
  end release_font_all;

  procedure initialize (fixture : in out Provider_Fixture)
  is
    status : Clair.Status.Code;
  begin
    status := Guiyom.Graphics.Skia.create_provider (fixture.graphics_owner);
    if status /= Clair.Status.OK then
      raise Program_Error with "Skia Graphics owner creation failed for font test";
    end if;
    status := Guiyom.Graphics_Provider.acquire (graphics_provider (fixture).all);
    if status /= Clair.Status.OK then
      raise Program_Error with "Skia Graphics acquire failed for font test";
    end if;
    fixture.graphics_live := True;

    status := Guiyom.Fonts.Skia.create_provider (fixture.font_owner);
    if status /= Clair.Status.OK then
      raise Program_Error with "Skia Font Provider Owner creation failed";
    end if;
    Guiyom.Fonts.Skia.Tester.reset_diagnostics (fixture.font_owner);
  end initialize;

  procedure finalize (fixture : in out Provider_Fixture)
  is
    status : Clair.Status.Code;
  begin
    release_font_all (fixture);
    if font_provider (fixture) /= null then
      status := Guiyom.Fonts.Skia.destroy_provider (fixture.font_owner);
      if status /= Clair.Status.OK then
        raise Program_Error with "Skia Font Provider Owner destruction failed";
      end if;
    end if;

    if fixture.graphics_live then
      status := Guiyom.Graphics_Provider.release (graphics_provider (fixture).all);
      fixture.graphics_live := False;
      if status /= Clair.Status.OK then
        raise Program_Error with "Skia Graphics release failed after font test";
      end if;
    end if;
    if graphics_provider (fixture) /= null then
      status := Guiyom.Graphics.Skia.destroy_provider (fixture.graphics_owner);
      if status /= Clair.Status.OK then
        raise Program_Error with "Skia Graphics owner destruction failed";
      end if;
    end if;
  exception
    when others =>
      null;
  end finalize;

  procedure test_identity_and_resource_family
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
  begin
    initialize (fixture);
    declare
      provider_a : constant Guiyom.Font_Provider.Provider_Access :=
        font_provider (fixture);
      provider_b : constant Guiyom.Font_Provider.Provider_Access :=
        font_provider (fixture);
    begin
      Clair.Test.Assertions.assert_true
        (reporter, provider_a = provider_b,
         "One Skia Font owner must publish one stable Provider object.");
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Font_Provider.get_identity (provider_a.all) =
           Guiyom.Provider_Identity.Skia.FONT_PROVIDER_ID and then
         Guiyom.Font_Provider.get_font_resource_family (provider_a.all) =
           Guiyom.Provider_Identity.Skia.FONT_RESOURCE_FAMILY_ID,
         "The Skia Font Provider must publish stable identities.");
    end;
    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_identity_and_resource_family;

  procedure test_reference_counted_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
  begin
    initialize (fixture);
    declare
      current : constant Guiyom.Font_Provider.Provider_Access :=
        font_provider (fixture);
    begin
      assert_status
        (reporter, Guiyom.Font_Provider.acquire (current.all), Clair.Status.OK,
         "The first Skia Font Provider acquire must succeed.");
      assert_status
        (reporter, Guiyom.Font_Provider.acquire (current.all), Clair.Status.OK,
         "A shared owner-local Skia Font acquire must succeed.");
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Fonts.Skia.Tester.get_reference_count (fixture.font_owner) = 2 and then
         Guiyom.Fonts.Skia.Tester.get_initialization_count (fixture.font_owner) = 1 and then
         Guiyom.Fonts.Skia.Tester.get_finalization_count (fixture.font_owner) = 0 and then
         Guiyom.Fonts.Skia.Tester.get_manager_share_count = 1 and then
         Guiyom.Fonts.Skia.get_font_manager /=
           Standard.Skia.FontMgr.Null_Handle,
         "Only the first owner-local acquire may publish one " &
         "FontMgr share.");
      assert_status
        (reporter, Guiyom.Font_Provider.release (current.all), Clair.Status.OK,
         "The first shared Skia Font release must succeed.");
      assert_status
        (reporter, Guiyom.Font_Provider.release (current.all), Clair.Status.OK,
         "The last owner-local Skia Font release must succeed.");
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Fonts.Skia.Tester.get_reference_count (fixture.font_owner) = 0 and then
         Guiyom.Fonts.Skia.Tester.get_initialization_count (fixture.font_owner) = 1 and then
         Guiyom.Fonts.Skia.Tester.get_finalization_count (fixture.font_owner) = 1 and then
         Guiyom.Fonts.Skia.Tester.get_manager_share_count = 0 and then
         not Guiyom.Fonts.Skia.Tester.has_fault (fixture.font_owner),
         "The last FontMgr share must release bounded process-wide " &
         "font resources.");
      assert_status
        (reporter,
         Guiyom.Font_Provider.release (current.all),
         Clair.Status.CONTRACT_VIOLATION,
         "Skia Font Provider must reject release without ownership.");
    end;
    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_reference_counted_lifecycle;

  procedure test_two_owners_share_only_font_manager
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first  : Provider_Fixture;
    second : Provider_Fixture;
  begin
    initialize (first);
    initialize (second);
    Clair.Test.Assertions.assert_true
      (reporter, font_provider (first) /= font_provider (second),
       "Distinct Font owners must publish distinct Provider objects.");
    assert_status
      (reporter, Guiyom.Font_Provider.acquire (font_provider (first).all),
       Clair.Status.OK, "First Font owner acquire must succeed.");
    assert_status
      (reporter, Guiyom.Font_Provider.acquire (font_provider (second).all),
       Clair.Status.OK, "Second Font owner acquire must succeed.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Fonts.Skia.Tester.get_manager_share_count, 2,
       "Two active Font Provider owners must own two FontMgr shares.");
    assert_status
      (reporter, Guiyom.Font_Provider.release (font_provider (first).all),
       Clair.Status.OK, "First Font owner release must succeed.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Fonts.Skia.Tester.get_manager_share_count = 1 and then
       Guiyom.Fonts.Skia.get_font_manager /=
         Standard.Skia.FontMgr.Null_Handle,
       "Releasing one Font owner must keep the shared FontMgr alive for " &
       "its active peer.");
    assert_status
      (reporter, Guiyom.Font_Provider.release (font_provider (second).all),
       Clair.Status.OK, "Second Font owner release must succeed.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Fonts.Skia.Tester.get_manager_share_count = 0,
       "The process FontMgr must retire only after its final active " &
       "share.");
    finalize (first);
    finalize (second);
  exception
    when others =>
      finalize (first);
      finalize (second);
      raise;
  end test_two_owners_share_only_font_manager;

  procedure test_repeated_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
  begin
    initialize (fixture);
    for cycle in 1 .. 3 loop
      assert_status
        (reporter, Guiyom.Font_Provider.acquire (font_provider (fixture).all),
         Clair.Status.OK, "Repeated Skia Font acquire must succeed.");
      assert_status
        (reporter, Guiyom.Font_Provider.release (font_provider (fixture).all),
         Clair.Status.OK, "Repeated Skia Font release must succeed.");
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         Guiyom.Fonts.Skia.Tester.get_initialization_count (fixture.font_owner),
         cycle, "Each owner-local zero-to-one transition must initialize once.");
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         Guiyom.Fonts.Skia.Tester.get_finalization_count (fixture.font_owner),
         cycle, "Each owner-local one-to-zero transition must finalize once.");
    end loop;
    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_repeated_lifecycle;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Skia Font Provider publishes stable identity and resource family",
       test_identity_and_resource_family'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Skia Font Provider owns an owner-local reference count",
       test_reference_counted_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Distinct Font owners share only the process FontMgr",
       test_two_owners_share_only_font_manager'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Skia Font Provider supports repeated lifecycle generations",
       test_repeated_lifecycle'access);
  end run;

end Tests.Fonts_Skia_Provider;

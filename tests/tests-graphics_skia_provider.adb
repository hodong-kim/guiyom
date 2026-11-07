-- ============================================================================
-- tests-graphics_skia_provider.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Directories;
with Ada.Streams;
with Ada.Streams.Stream_IO;
with Ada.Text_IO;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Graphics.Skia;
with Guiyom.Graphics.Skia.Tester;
with Guiyom.Graphics_Provider;
with Guiyom.Image_Resource_Factory;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Identity.Host_Raster;
with Guiyom.Provider_Identity.Skia;
with Guiyom.Render_Resources;
with Interfaces;

package body Tests.Graphics_Skia_Provider is

  use type Clair.Status.Code;
  use type Guiyom.Graphics_Provider.Provider_Access;
  use type Guiyom.Image_Resource_Factory.Factory_Access;
  use type Guiyom.Image_Resource_Factory.Load_Result;
  use type Guiyom.Provider_Identity.Provider_Id;
  use type Guiyom.Provider_Identity.Resource_Family_Id;
  use type Interfaces.Unsigned_64;

  type Provider_Fixture is limited record
    owner : Guiyom.Graphics.Skia.Provider_Owner;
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

  function provider (fixture : Provider_Fixture)
  return Guiyom.Graphics_Provider.Provider_Access is
  begin
    return Guiyom.Graphics.Skia.get_provider (fixture.owner);
  end provider;

  procedure release_all (fixture : in out Provider_Fixture)
  is
    current : constant Guiyom.Graphics_Provider.Provider_Access :=
      provider (fixture);
    status : Clair.Status.Code;
  begin
    if current = null then
      return;
    end if;
    for index in 1 ..
      Guiyom.Graphics.Skia.Tester.get_reference_count (fixture.owner)
    loop
      pragma unreferenced (index);
      status := Guiyom.Graphics_Provider.release (current.all);
      exit when status /= Clair.Status.OK;
    end loop;
  end release_all;

  procedure initialize (fixture : in out Provider_Fixture) is
    status : constant Clair.Status.Code :=
      Guiyom.Graphics.Skia.create_provider (fixture.owner);
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with "Skia Graphics Provider Owner creation failed";
    end if;
    Guiyom.Graphics.Skia.Tester.reset_diagnostics (fixture.owner);
  end initialize;

  procedure finalize (fixture : in out Provider_Fixture) is
    status : Clair.Status.Code;
  begin
    release_all (fixture);
    if provider (fixture) /= null then
      status := Guiyom.Graphics.Skia.destroy_provider (fixture.owner);
      if status /= Clair.Status.OK then
        raise Program_Error with "Skia Graphics Provider Owner destruction failed";
      end if;
    end if;
  exception
    when others =>
      null;
  end finalize;

  procedure test_identity_and_compatibility
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
  begin
    initialize (fixture);
    declare
      provider_a : constant Guiyom.Graphics_Provider.Provider_Access :=
        provider (fixture);
      provider_b : constant Guiyom.Graphics_Provider.Provider_Access :=
        provider (fixture);
      capabilities : constant Guiyom.Graphics_Provider.Capabilities :=
        Guiyom.Graphics_Provider.get_capabilities (provider_a.all);
      image_factory : constant Guiyom.Image_Resource_Factory.Factory_Access :=
        Guiyom.Image_Resource_Factory.from_provider (provider_a);
    begin
      Clair.Test.Assertions.assert_true
        (reporter, provider_a = provider_b,
         "One Skia Graphics owner must publish one stable Provider object.");
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Graphics_Provider.get_identity (provider_a.all) =
           Guiyom.Provider_Identity.Skia.GRAPHICS_PROVIDER_ID and then
         Guiyom.Graphics_Provider.get_surface_resource_family (provider_a.all) =
           Guiyom.Provider_Identity.Skia.SURFACE_RESOURCE_FAMILY_ID,
         "The Skia Graphics Provider must publish stable identities.");
      Clair.Test.Assertions.assert_true
        (reporter,
         image_factory /= null and then
         image_factory.get_provider_identity =
           Guiyom.Provider_Identity.Skia.GRAPHICS_PROVIDER_ID and then
         image_factory.get_resource_family =
           Guiyom.Provider_Identity.Skia.IMAGE_RESOURCE_FAMILY_ID,
         "Skia image capability must expose its exact Provider-bound factory.");
      Clair.Test.Assertions.assert_true
        (reporter,
         capabilities.supports_shapes and then
         capabilities.supports_images and then
         capabilities.supports_native_text_resources and then
         not capabilities.supports_portable_glyph_runs,
         "Skia Graphics capabilities must match the native renderer path.");
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Graphics_Provider.accepts_target_resource_family
           (provider_a.all,
            Guiyom.Provider_Identity.Host_Raster.TARGET_FAMILY_ID) and then
         Guiyom.Graphics_Provider.accepts_text_resource_family
           (provider_a.all,
            Guiyom.Provider_Identity.Skia.TEXT_RESOURCE_FAMILY_ID) and then
         not Guiyom.Graphics_Provider.accepts_target_resource_family
           (provider_a.all, Guiyom.Provider_Identity.NULL_RESOURCE_FAMILY_ID) and then
         not Guiyom.Graphics_Provider.accepts_text_resource_family
           (provider_a.all, Guiyom.Provider_Identity.NULL_RESOURCE_FAMILY_ID),
         "Skia Graphics compatibility must accept only declared families.");
    end;
    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_identity_and_compatibility;

  procedure test_reference_counted_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
  begin
    initialize (fixture);
    declare
      current : constant Guiyom.Graphics_Provider.Provider_Access :=
        provider (fixture);
    begin
      assert_status
        (reporter, Guiyom.Graphics_Provider.acquire (current.all), Clair.Status.OK,
         "The first Skia Graphics Provider acquire must succeed.");
      assert_status
        (reporter, Guiyom.Graphics_Provider.acquire (current.all), Clair.Status.OK,
         "A shared owner-local Skia Graphics acquire must succeed.");
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Graphics.Skia.Tester.get_reference_count (fixture.owner) = 2 and then
         Guiyom.Graphics.Skia.Tester.get_initialization_count (fixture.owner) = 1 and then
         Guiyom.Graphics.Skia.Tester.get_finalization_count (fixture.owner) = 0,
         "Only the first owner-local acquire may initialize Skia Graphics.");
      assert_status
        (reporter, Guiyom.Graphics_Provider.release (current.all), Clair.Status.OK,
         "The first shared Skia Graphics release must succeed.");
      assert_status
        (reporter, Guiyom.Graphics_Provider.release (current.all), Clair.Status.OK,
         "The last owner-local Skia Graphics release must succeed.");
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Graphics.Skia.Tester.get_reference_count (fixture.owner) = 0 and then
         Guiyom.Graphics.Skia.Tester.get_initialization_count (fixture.owner) = 1 and then
         Guiyom.Graphics.Skia.Tester.get_finalization_count (fixture.owner) = 1 and then
         not Guiyom.Graphics.Skia.Tester.has_fault (fixture.owner),
         "The last owner-local release must finalize that Provider generation.");
      assert_status
        (reporter,
         Guiyom.Graphics_Provider.release (current.all),
         Clair.Status.CONTRACT_VIOLATION,
         "Skia Graphics must reject release without ownership.");
    end;
    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_reference_counted_lifecycle;

  procedure test_distinct_owners_are_isolated
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first  : Provider_Fixture;
    second : Provider_Fixture;
  begin
    initialize (first);
    initialize (second);
    Clair.Test.Assertions.assert_true
      (reporter, provider (first) /= provider (second),
       "Distinct Skia Graphics owners must publish distinct Provider objects.");
    assert_status
      (reporter,
       Guiyom.Graphics_Provider.acquire (provider (first).all),
       Clair.Status.OK,
       "First owner must acquire independently.");
    assert_status
      (reporter,
       Guiyom.Graphics_Provider.acquire (provider (second).all),
       Clair.Status.OK,
       "Second owner must acquire independently.");
    assert_status
      (reporter,
       Guiyom.Graphics_Provider.release (provider (first).all),
       Clair.Status.OK,
       "First owner must release independently.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Graphics.Skia.Tester.get_reference_count (first.owner) = 0 and then
       Guiyom.Graphics.Skia.Tester.get_reference_count (second.owner) = 1,
       "One Graphics owner release must not alter another owner's lifecycle.");
    assert_status
      (reporter,
       Guiyom.Graphics_Provider.release (provider (second).all),
       Clair.Status.OK,
       "Second owner must remain releasable after first owner finalization.");
    finalize (first);
    finalize (second);
  exception
    when others =>
      finalize (first);
      finalize (second);
      raise;
  end test_distinct_owners_are_isolated;

  procedure test_repeated_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
  begin
    initialize (fixture);
    for cycle in 1 .. 3 loop
      assert_status
        (reporter,
         Guiyom.Graphics_Provider.acquire (provider (fixture).all),
         Clair.Status.OK,
         "Repeated Skia Graphics acquire must succeed.");
      assert_status
        (reporter,
         Guiyom.Graphics_Provider.release (provider (fixture).all),
         Clair.Status.OK,
         "Repeated Skia Graphics release must succeed.");
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         Guiyom.Graphics.Skia.Tester.get_initialization_count (fixture.owner),
         cycle,
         "Each zero-to-one transition must initialize exactly once.");
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         Guiyom.Graphics.Skia.Tester.get_finalization_count (fixture.owner),
         cycle,
         "Each one-to-zero transition must finalize exactly once.");
    end loop;
    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_repeated_lifecycle;


  procedure test_image_asset_admission
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Provider_Fixture;
    current : Guiyom.Graphics_Provider.Provider_Access := null;
    factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    resource : Guiyom.Render_Resources.Image_Reference;
    width  : Float := 0.0;
    height : Float := 0.0;
    kind   : Guiyom.Render_Resources.Image_Kind :=
      Guiyom.Render_Resources.Raster_Image;
    result : Guiyom.Image_Resource_Factory.Load_Result :=
      Guiyom.Image_Resource_Factory.Contract_Violation;
    status : Clair.Status.Code := Clair.Status.OK;
    acquired : Boolean := False;
    oversized_path : constant String :=
      "build/tmp/guiyom-image-budget-test.svg";
    malformed_png_path : constant String :=
      "build/tmp/guiyom-image-malformed-test.png";
    malformed_svg_path : constant String :=
      "build/tmp/guiyom-image-malformed-test.svg";
    overlong_path : constant String
      (1 .. Guiyom.Image_Resource_Factory.MAX_PATH_BYTES + 1) :=
        [others => 'x'];

    procedure remove_fixture is
    begin
      if Ada.Directories.Exists (oversized_path) then
        Ada.Directories.Delete_File (oversized_path);
      end if;
      if Ada.Directories.Exists (malformed_png_path) then
        Ada.Directories.Delete_File (malformed_png_path);
      end if;
      if Ada.Directories.Exists (malformed_svg_path) then
        Ada.Directories.Delete_File (malformed_svg_path);
      end if;
    exception
      when others => null;
    end remove_fixture;

    procedure write_text_fixture (path : String; text : String) is
      file : Ada.Text_IO.File_Type;
    begin
      Ada.Text_IO.Create (file, Ada.Text_IO.Out_File, path);
      Ada.Text_IO.Put (file, text);
      Ada.Text_IO.Close (file);
    exception
      when others =>
        if Ada.Text_IO.Is_Open (file) then
          Ada.Text_IO.Close (file);
        end if;
        raise;
    end write_text_fixture;
  begin
    initialize (fixture);
    current := provider (fixture);
    status := Guiyom.Graphics_Provider.acquire (current.all);
    if status /= Clair.Status.OK then
      raise Program_Error with "Skia image admission provider acquire failed";
    end if;
    acquired := True;
    factory := Guiyom.Image_Resource_Factory.from_provider (current);
    if factory = null then
      raise Program_Error with "Skia image factory unavailable";
    end if;

    result := factory.create_from_file
      (path     => "build/tmp/__guiyom_missing_image_probe__.svg",
       resource => resource,
       width    => width,
       height   => height,
       kind     => kind);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Image_Resource_Factory.Asset_Unavailable and then
       Guiyom.Render_Resources.is_null (resource),
       "Skia image factory must classify a missing file as an external unavailable asset.");

    result := factory.create_from_file
      (path     => overlong_path,
       resource => resource,
       width    => width,
       height   => height,
       kind     => kind);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Image_Resource_Factory.Budget_Exceeded and then
       Guiyom.Render_Resources.is_null (resource),
       "Skia image factory must reject overlong paths before filesystem admission.");

    remove_fixture;
    write_text_fixture (malformed_png_path, "not a png");
    result := factory.create_from_file
      (path     => malformed_png_path,
       resource => resource,
       width    => width,
       height   => height,
       kind     => kind);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Image_Resource_Factory.Asset_Invalid and then
       Guiyom.Render_Resources.is_null (resource),
       "Skia image factory must classify malformed raster input as an invalid external asset.");

    write_text_fixture (malformed_svg_path, "<svg");
    result := factory.create_from_file
      (path     => malformed_svg_path,
       resource => resource,
       width    => width,
       height   => height,
       kind     => kind);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Image_Resource_Factory.Asset_Invalid and then
       Guiyom.Render_Resources.is_null (resource),
       "Skia image factory must classify malformed SVG input as an invalid external asset.");

    remove_fixture;
    declare
      file : Ada.Streams.Stream_IO.File_Type;
      byte : constant Ada.Streams.Stream_Element_Array (1 .. 1) := [others => 0];
    begin
      Ada.Streams.Stream_IO.Create
        (file, Ada.Streams.Stream_IO.Out_File, oversized_path);
      Ada.Streams.Stream_IO.Set_Index
        (file,
         Ada.Streams.Stream_IO.Count
           (Guiyom.Image_Resource_Factory.MAX_SVG_ENCODED_BYTES + 1));
      Ada.Streams.Stream_IO.Write (file, byte);
      Ada.Streams.Stream_IO.Close (file);
    exception
      when others =>
        if Ada.Streams.Stream_IO.Is_Open (file) then
          Ada.Streams.Stream_IO.Close (file);
        end if;
        remove_fixture;
        raise;
    end;

    result := factory.create_from_file
      (path     => oversized_path,
       resource => resource,
       width    => width,
       height   => height,
       kind     => kind);
    remove_fixture;
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Image_Resource_Factory.Budget_Exceeded and then
       Guiyom.Render_Resources.is_null (resource),
       "Skia image factory must reject oversized SVG input before parser/native resource creation.");

    status := Guiyom.Graphics_Provider.release (current.all);
    if status /= Clair.Status.OK then
      raise Program_Error with "Skia image admission provider release failed";
    end if;
    acquired := False;
    finalize (fixture);
  exception
    when others =>
      remove_fixture;
      Guiyom.Render_Resources.clear (resource);
      if acquired and then current /= null then
        status := Guiyom.Graphics_Provider.release (current.all);
      end if;
      finalize (fixture);
      raise;
  end test_image_asset_admission;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Skia Graphics Provider publishes concrete compatibility metadata",
       test_identity_and_compatibility'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Skia image factory enforces bounded external asset admission",
       test_image_asset_admission'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Skia Graphics Provider owns an owner-local reference count",
       test_reference_counted_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Distinct Skia Graphics Provider owners are isolated",
       test_distinct_owners_are_isolated'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Skia Graphics Provider supports repeated lifecycle generations",
       test_repeated_lifecycle'access);
  end run;

end Tests.Graphics_Skia_Provider;

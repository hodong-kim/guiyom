-- ============================================================================
-- tests-rendering_profile_skia.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display_Provider;
with Guiyom.Font_Provider;
with Guiyom.Fonts.Skia.Tester;
with Guiyom.Graphics_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Identity.Host_Raster;
with Guiyom.Provider_Identity.Skia;
with Guiyom.Renderer;
with Guiyom.Renderer_Factory;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Text_Layout_Provider;

package body Tests.Rendering_Profile_Skia is

  use type Clair.Status.Code;
  use type Guiyom.Font_Provider.Provider_Access;
  use type Guiyom.Graphics_Provider.Provider_Access;
  use type Guiyom.Provider_Identity.Profile_Id;
  use type Guiyom.Renderer.Renderer_Access;
  use type Guiyom.Renderer_Factory.Factory_Access;
  use type Guiyom.Rendering_Profile.Profile_Access;
  use type Guiyom.Text_Layout_Provider.Provider_Access;

  package Profile_Fixture renames Guiyom.Rendering_Profile.Skia.Test_Fixture;

  DISPLAY_PROVIDER_ID : constant Guiyom.Provider_Identity.Provider_Id
                      := Guiyom.Provider_Identity.make_provider_id
      (16#4755_4959_4449_5350#,
       1);

  type Fake_Display is new Guiyom.Display_Provider.Provider with record
    target_family : Guiyom.Provider_Identity.Resource_Family_Id
                  := Guiyom.Provider_Identity.Host_Raster.TARGET_FAMILY_ID;
  end record;

  overriding function get_identity (self : Fake_Display)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function get_capabilities (self : Fake_Display)
  return Guiyom.Display_Provider.Capabilities;

  overriding function get_target_resource_family (self : Fake_Display)
  return Guiyom.Provider_Identity.Resource_Family_Id;

  overriding function acquire (self : in out Fake_Display)
  return Clair.Status.Code;

  overriding function release (self : in out Fake_Display)
  return Clair.Status.Code;

  overriding function get_identity (self : Fake_Display)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return DISPLAY_PROVIDER_ID;
  end get_identity;

  overriding function get_capabilities (self : Fake_Display)
  return Guiyom.Display_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return (supports_windowed_targets => True,
            supports_headless_targets => True,
            supports_remote_targets   => False);
  end get_capabilities;

  overriding function get_target_resource_family (self : Fake_Display)
  return Guiyom.Provider_Identity.Resource_Family_Id is
  begin
    return self.target_family;
  end get_target_resource_family;

  overriding function acquire (self : in out Fake_Display)
  return Clair.Status.Code
  is
    pragma unreferenced (self);
  begin
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Fake_Display)
  return Clair.Status.Code
  is
    pragma unreferenced (self);
  begin
    return Clair.Status.OK;
  end release;

  procedure assert_status
    (reporter : in out Clair.Test.Reporter.Context;
     actual   : Clair.Status.Code;
     expected : Clair.Status.Code;
     message  : String) is
  begin
    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       Integer(actual),
       Integer(expected),
       message);
  end assert_status;

  procedure finalize_quietly (fixture : in out Profile_Fixture.Context) is
    ignored : constant Clair.Status.Code := Profile_Fixture.finalize (fixture);
    pragma unreferenced (ignored);
  begin
    null;
  exception
    when others =>
      null;
  end finalize_quietly;

  procedure test_identity_and_owner_isolation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first  : Profile_Fixture.Context;
    second : Profile_Fixture.Context;
    display : aliased Fake_Display;
    profile_a : Guiyom.Rendering_Profile.Profile_Access := null;
    profile_a_again : Guiyom.Rendering_Profile.Profile_Access := null;
    profile_b : Guiyom.Rendering_Profile.Profile_Access := null;
    status : Clair.Status.Code;
  begin
    status := Profile_Fixture.initialize (first);
    assert_status
      (reporter, status, Clair.Status.OK,
       "First Skia profile owner creation must succeed.");
    if status /= Clair.Status.OK then
      return;
    end if;

    status := Profile_Fixture.initialize (second);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Second Skia profile owner creation must succeed.");
    if status /= Clair.Status.OK then
      finalize_quietly (first);
      return;
    end if;

    Profile_Fixture.reset_diagnostics (first);
    Profile_Fixture.reset_diagnostics (second);
    profile_a       := Profile_Fixture.get_profile (first);
    profile_a_again := Profile_Fixture.get_profile (first);
    profile_b       := Profile_Fixture.get_profile (second);

    Clair.Test.Assertions.assert_true
      (reporter,
       profile_a /= null and then
       profile_a = profile_a_again and then
       profile_a /= profile_b and then
       Guiyom.Rendering_Profile.get_identity (profile_a.all) =
         Guiyom.Provider_Identity.Skia.SKIA_PROFILE_ID and then
       Guiyom.Rendering_Profile.get_identity (profile_b.all) =
         Guiyom.Provider_Identity.Skia.SKIA_PROFILE_ID,
       "Each owner must publish one stable, distinct Skia Profile object.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Rendering_Profile.get_graphics_provider (profile_a.all) /=
         Guiyom.Rendering_Profile.get_graphics_provider (profile_b.all) and then
       Guiyom.Rendering_Profile.get_font_provider (profile_a.all) /=
         Guiyom.Rendering_Profile.get_font_provider (profile_b.all) and then
       Guiyom.Rendering_Profile.get_text_layout_provider (profile_a.all) /=
         Guiyom.Rendering_Profile.get_text_layout_provider (profile_b.all),
       "Distinct Profile owners must own distinct component Provider objects.");

    assert_status
      (reporter,
       Guiyom.Rendering_Profile.validate_compatibility
         (profile_a.all, display'unchecked_access),
       Clair.Status.OK,
       "The Skia profile must accept a host-raster display target.");

    display.target_family := Guiyom.Provider_Identity.NULL_RESOURCE_FAMILY_ID;
    assert_status
      (reporter,
       Guiyom.Rendering_Profile.validate_compatibility
         (profile_a.all, display'unchecked_access),
       Clair.Status.INVALID_ARGUMENT,
       "The Skia profile must reject an invalid display resource family.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Profile_Fixture.reference_counts_equal (first, 0) and then
       Profile_Fixture.reference_counts_equal (second, 0) and then
       Profile_Fixture.initialization_counts_equal (first, 0) and then
       Profile_Fixture.initialization_counts_equal (second, 0),
       "Compatibility validation must not acquire either owner's Providers.");

    assert_status
      (reporter, Profile_Fixture.finalize (first), Clair.Status.OK,
       "First Skia profile owner destruction must succeed.");
    assert_status
      (reporter, Profile_Fixture.finalize (second), Clair.Status.OK,
       "Second Skia profile owner destruction must succeed.");
  exception
    when others =>
      finalize_quietly (first);
      finalize_quietly (second);
      raise;
  end test_identity_and_owner_isolation;

  procedure test_distinct_owners_share_only_font_cache
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first  : Profile_Fixture.Context;
    second : Profile_Fixture.Context;
    first_lease  : Guiyom.Rendering_Profile.Profile_Lease;
    second_lease : Guiyom.Rendering_Profile.Profile_Lease;
    status : Clair.Status.Code;
  begin
    status := Profile_Fixture.initialize (first);
    assert_status
      (reporter, status, Clair.Status.OK,
       "First cache-sharing Profile owner creation must succeed.");
    if status /= Clair.Status.OK then
      return;
    end if;

    status := Profile_Fixture.initialize (second);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Second cache-sharing Profile owner creation must succeed.");
    if status /= Clair.Status.OK then
      finalize_quietly (first);
      return;
    end if;

    assert_status
      (reporter,
       Guiyom.Rendering_Profile.acquire
         (Profile_Fixture.get_profile (first).all, first_lease),
       Clair.Status.OK,
       "First owner Profile acquire must succeed.");
    assert_status
      (reporter,
       Guiyom.Rendering_Profile.acquire
         (Profile_Fixture.get_profile (second).all, second_lease),
       Clair.Status.OK,
       "Second owner Profile acquire must succeed.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Profile_Fixture.reference_counts_equal (first, 1) and then
       Profile_Fixture.reference_counts_equal (second, 1) and then
       Guiyom.Fonts.Skia.Tester.get_manager_share_count = 2,
       "Distinct Profile owners must share only two FontCollection shares.");

    assert_status
      (reporter,
       Guiyom.Rendering_Profile.release (first_lease),
       Clair.Status.OK,
       "First owner Profile release must succeed.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Profile_Fixture.reference_counts_equal (first, 0) and then
       Profile_Fixture.reference_counts_equal (second, 1) and then
       Guiyom.Fonts.Skia.Tester.get_manager_share_count = 1,
       "Releasing one owner must not affect the peer Provider lifecycle.");

    assert_status
      (reporter,
       Guiyom.Rendering_Profile.release (second_lease),
       Clair.Status.OK,
       "Second owner Profile release must succeed.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Profile_Fixture.reference_counts_equal (second, 0) and then
       Guiyom.Fonts.Skia.Tester.get_manager_share_count = 0,
       "The process FontCollection must retire after the final owner share.");

    assert_status
      (reporter, Profile_Fixture.finalize (first), Clair.Status.OK,
       "First cache-sharing Profile owner destruction must succeed.");
    assert_status
      (reporter, Profile_Fixture.finalize (second), Clair.Status.OK,
       "Second cache-sharing Profile owner destruction must succeed.");
  exception
    when others =>
      if Guiyom.Rendering_Profile.is_active (first_lease) and then
         not Guiyom.Rendering_Profile.has_fault (first_lease)
      then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Rendering_Profile.release (first_lease);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      if Guiyom.Rendering_Profile.is_active (second_lease) and then
         not Guiyom.Rendering_Profile.has_fault (second_lease)
      then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Rendering_Profile.release (second_lease);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      finalize_quietly (first);
      finalize_quietly (second);
      raise;
  end test_distinct_owners_share_only_font_cache;

  procedure test_reference_counted_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Profile_Fixture.Context;
    first_lease  : Guiyom.Rendering_Profile.Profile_Lease;
    second_lease : Guiyom.Rendering_Profile.Profile_Lease;
    status : Clair.Status.Code;
  begin
    status := Profile_Fixture.initialize (fixture);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Skia Profile owner creation must succeed.");
    if status /= Clair.Status.OK then
      return;
    end if;
    Profile_Fixture.reset_diagnostics (fixture);

    assert_status
      (reporter,
       Guiyom.Rendering_Profile.acquire
         (Profile_Fixture.get_profile (fixture).all, first_lease),
       Clair.Status.OK,
       "The first Skia rendering-profile acquire must succeed.");
    assert_status
      (reporter,
       Guiyom.Rendering_Profile.acquire
         (Profile_Fixture.get_profile (fixture).all, second_lease),
       Clair.Status.OK,
       "A shared owner-local Skia rendering-profile acquire must succeed.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Profile_Fixture.reference_counts_equal (fixture, 2) and then
       Profile_Fixture.initialization_counts_equal (fixture, 1) and then
       Profile_Fixture.finalization_counts_equal (fixture, 0),
       "Only the first Profile acquire may initialize its component Providers.");

    assert_status
      (reporter,
       Guiyom.Rendering_Profile.release (first_lease),
       Clair.Status.OK,
       "The first shared Skia rendering-profile release must succeed.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Profile_Fixture.reference_counts_equal (fixture, 1) and then
       Profile_Fixture.finalization_counts_equal (fixture, 0),
       "Remaining Profile references must keep all Providers active.");

    assert_status
      (reporter,
       Guiyom.Rendering_Profile.release (second_lease),
       Clair.Status.OK,
       "The last Skia rendering-profile release must succeed.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Profile_Fixture.reference_counts_equal (fixture, 0) and then
       Profile_Fixture.initialization_counts_equal (fixture, 1) and then
       Profile_Fixture.finalization_counts_equal (fixture, 1) and then
       Profile_Fixture.providers_are_healthy (fixture),
       "The last Profile release must finalize every Provider exactly once.");

    assert_status
      (reporter,
       Guiyom.Rendering_Profile.release (second_lease),
       Clair.Status.INVALID_STATE,
       "A released Profile lease must reject duplicate release.");

    assert_status
      (reporter, Profile_Fixture.finalize (fixture), Clair.Status.OK,
       "An idle Profile owner must destroy all component Provider storage.");
  exception
    when others =>
      finalize_quietly (fixture);
      raise;
  end test_reference_counted_lifecycle;

  procedure test_active_lease_blocks_owner_destruction
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Profile_Fixture.Context;
    lease   : Guiyom.Rendering_Profile.Profile_Lease;
    profile : Guiyom.Rendering_Profile.Profile_Access := null;
    status  : Clair.Status.Code;
  begin
    status := Profile_Fixture.initialize (fixture);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Active-destroy Profile owner creation must succeed.");
    if status /= Clair.Status.OK then
      return;
    end if;
    profile := Profile_Fixture.get_profile (fixture);

    assert_status
      (reporter,
       Guiyom.Rendering_Profile.acquire (profile.all, lease),
       Clair.Status.OK,
       "The Profile lease must acquire before owner-destroy rejection.");
    assert_status
      (reporter,
       Profile_Fixture.finalize (fixture),
       Clair.Status.INVALID_STATE,
       "Profile owner destruction must reject an active component lease.");
    Clair.Test.Assertions.assert_true
      (reporter,
       not Profile_Fixture.is_empty (fixture) and then
       Profile_Fixture.get_profile (fixture) = profile and then
       Profile_Fixture.reference_counts_equal (fixture, 1),
       "Rejected owner destruction must retain Profile and Provider storage.");

    assert_status
      (reporter,
       Guiyom.Rendering_Profile.release (lease),
       Clair.Status.OK,
       "The active Profile lease must remain releasable after rejection.");
    assert_status
      (reporter,
       Profile_Fixture.finalize (fixture),
       Clair.Status.OK,
       "Profile owner destruction must succeed after the final lease release.");
  exception
    when others =>
      if Guiyom.Rendering_Profile.is_active (lease) and then
         not Guiyom.Rendering_Profile.has_fault (lease)
      then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Rendering_Profile.release (lease);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      finalize_quietly (fixture);
      raise;
  end test_active_lease_blocks_owner_destruction;

  procedure test_partial_owner_teardown_is_retryable
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture  : Profile_Fixture.Context;
    profile  : Guiyom.Rendering_Profile.Profile_Access := null;
    graphics : Guiyom.Graphics_Provider.Provider_Access := null;
    graphics_acquired : Boolean := False;
    status : Clair.Status.Code;
  begin
    status := Profile_Fixture.initialize (fixture);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Partial-teardown Profile owner creation must succeed.");
    if status /= Clair.Status.OK then
      return;
    end if;

    profile  := Profile_Fixture.get_profile (fixture);
    graphics := Guiyom.Rendering_Profile.get_graphics_provider (profile.all);
    status   := Guiyom.Graphics_Provider.acquire (graphics.all);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The direct Graphics reference must acquire before teardown.");
    graphics_acquired := status = Clair.Status.OK;

    assert_status
      (reporter,
       Profile_Fixture.finalize (fixture),
       Clair.Status.INVALID_STATE,
       "Profile owner destruction must reject the active Graphics Provider.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Profile_Fixture.get_profile (fixture) = profile and then
       Guiyom.Rendering_Profile.get_graphics_provider (profile.all) = graphics and then
       Guiyom.Rendering_Profile.get_font_provider (profile.all) = null and then
       Guiyom.Rendering_Profile.get_text_layout_provider (profile.all) = null,
       "Interrupted composite teardown must null only successfully destroyed " &
       "Provider pointers and retain the active Provider without dangling state.");

    assert_status
      (reporter,
       Guiyom.Graphics_Provider.release (graphics.all),
       Clair.Status.OK,
       "The retained Graphics Provider must remain releasable after rejection.");
    graphics_acquired := False;

    assert_status
      (reporter,
       Profile_Fixture.finalize (fixture),
       Clair.Status.OK,
       "Retry must finish the remaining Profile owner teardown.");
  exception
    when others =>
      if graphics_acquired and then graphics /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Graphics_Provider.release (graphics.all);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      finalize_quietly (fixture);
      raise;
  end test_partial_owner_teardown_is_retryable;

  procedure test_renderer_factory_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Profile_Fixture.Context;
    profile : Guiyom.Rendering_Profile.Profile_Access := null;
    graphics : Guiyom.Graphics_Provider.Provider_Access := null;
    factory : Guiyom.Renderer_Factory.Factory_Access := null;
    renderer : Guiyom.Renderer.Renderer_Access := null;
    profile_lease : Guiyom.Rendering_Profile.Profile_Lease;
    status : Clair.Status.Code;

    procedure cleanup is
    begin
      if renderer /= null and then factory /= null and then
         Guiyom.Rendering_Profile.is_active (profile_lease)
      then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Renderer_Factory.destroy_renderer (factory.all, renderer);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;

      if Guiyom.Rendering_Profile.is_active (profile_lease) and then
         not Guiyom.Rendering_Profile.has_fault (profile_lease)
      then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Rendering_Profile.release (profile_lease);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      finalize_quietly (fixture);
    exception
      when others =>
        null;
    end cleanup;
  begin
    status := Profile_Fixture.initialize (fixture);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Renderer test Profile owner creation must succeed.");
    if status /= Clair.Status.OK then
      return;
    end if;

    profile  := Profile_Fixture.get_profile (fixture);
    graphics := Guiyom.Rendering_Profile.get_graphics_provider (profile.all);
    factory  := Guiyom.Renderer_Factory.from_provider (graphics);

    Clair.Test.Assertions.assert_true
      (reporter, factory /= null,
       "The Skia Graphics Provider must implement Renderer_Factory.");
    if factory = null then
      finalize_quietly (fixture);
      return;
    end if;

    status := Guiyom.Renderer_Factory.create_renderer
      (factory.all, 64, 48, renderer);
    assert_status
      (reporter, status, Clair.Status.INVALID_STATE,
       "Renderer creation must require an acquired Graphics Provider.");
    Clair.Test.Assertions.assert_true
      (reporter, renderer = null,
       "Rejected renderer creation must not publish an instance.");

    assert_status
      (reporter,
       Guiyom.Rendering_Profile.acquire (profile.all, profile_lease),
       Clair.Status.OK,
       "The Skia Profile must acquire before renderer creation.");

    status := Guiyom.Renderer_Factory.create_renderer
      (factory.all, 0, 48, renderer);
    assert_status
      (reporter, status, Clair.Status.INVALID_ARGUMENT,
       "Renderer creation must reject non-positive dimensions.");

    status := Guiyom.Renderer_Factory.create_renderer
      (factory.all, 64, 48, renderer);
    assert_status
      (reporter, status, Clair.Status.OK,
       "An acquired Skia Provider must create a renderer.");
    Clair.Test.Assertions.assert_true
      (reporter,
       renderer /= null and then
       renderer.get_width = 64 and then renderer.get_height = 48,
       "The factory must publish the requested renderer dimensions.");

    assert_status
      (reporter,
       Guiyom.Renderer_Factory.destroy_renderer (factory.all, renderer),
       Clair.Status.OK,
       "The creating factory must destroy its renderer.");
    Clair.Test.Assertions.assert_true
      (reporter, renderer = null,
       "Successful factory destruction must clear renderer ownership.");

    assert_status
      (reporter,
       Guiyom.Renderer_Factory.destroy_renderer (factory.all, renderer),
       Clair.Status.INVALID_ARGUMENT,
       "Renderer destruction must reject missing ownership.");

    assert_status
      (reporter,
       Guiyom.Rendering_Profile.release (profile_lease),
       Clair.Status.OK,
       "The Skia Profile must release after renderer destruction.");
    assert_status
      (reporter, Profile_Fixture.finalize (fixture), Clair.Status.OK,
       "Renderer test Profile owner destruction must succeed.");
  exception
    when others =>
      cleanup;
      raise;
  end test_renderer_factory_lifecycle;

  procedure test_repeated_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Profile_Fixture.Context;
    profile_lease : Guiyom.Rendering_Profile.Profile_Lease;
    status : Clair.Status.Code;
  begin
    status := Profile_Fixture.initialize (fixture);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Repeated-lifecycle Profile owner creation must succeed.");
    if status /= Clair.Status.OK then
      return;
    end if;
    Profile_Fixture.reset_diagnostics (fixture);

    for cycle in 1 .. 3 loop
      assert_status
        (reporter,
         Guiyom.Rendering_Profile.acquire
           (Profile_Fixture.get_profile (fixture).all, profile_lease),
         Clair.Status.OK,
         "Repeated Skia rendering-profile acquire must succeed.");
      assert_status
        (reporter,
         Guiyom.Rendering_Profile.release (profile_lease),
         Clair.Status.OK,
         "Repeated Skia rendering-profile release must succeed.");

      Clair.Test.Assertions.assert_true
        (reporter,
         Profile_Fixture.reference_counts_equal (fixture, 0) and then
         Profile_Fixture.initialization_counts_equal (fixture, cycle) and then
         Profile_Fixture.finalization_counts_equal (fixture, cycle),
         "Each Profile lifecycle generation must affect every Provider once.");
    end loop;

    assert_status
      (reporter, Profile_Fixture.finalize (fixture), Clair.Status.OK,
       "Repeated-lifecycle Profile owner destruction must succeed.");
  exception
    when others =>
      finalize_quietly (fixture);
      raise;
  end test_repeated_lifecycle;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Skia Profile owners publish isolated compatible Provider sets",
       test_identity_and_owner_isolation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Skia Profile owners share only the process FontCollection",
       test_distinct_owners_share_only_font_cache'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Skia Profile coordinates owner-local Provider references",
       test_reference_counted_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Active Profile lease blocks owner destruction",
       test_active_lease_blocks_owner_destruction'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Partial Skia Profile owner teardown remains retryable",
       test_partial_owner_teardown_is_retryable'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Skia Graphics Provider owns renderer factory lifecycle",
       test_renderer_factory_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Skia Profile owner supports repeated lifecycle generations",
       test_repeated_lifecycle'access);
  end run;

end Tests.Rendering_Profile_Skia;

-- ============================================================================
-- tests-renderer_resource_compatibility.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Graphics_Provider;
with Guiyom.Image_Resource_Factory;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Identity.Host_Raster;
with Guiyom.Provider_Identity.Skia;
with Guiyom.Render_Resources;
with Guiyom.Renderer;
with Guiyom.Renderer.Tester;
with Guiyom.Renderer_Factory;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Text_Layout_Provider;
with Guiyom.Text_Layout.Reference_Provider;
with System;
with System.Storage_Elements;

package body Tests.Renderer_Resource_Compatibility is

  use type Clair.Status.Code;
  use type Guiyom.Image_Resource_Factory.Factory_Access;
  use type Guiyom.Image_Resource_Factory.Load_Result;
  use type Guiyom.Render_Resources.Image_Kind;
  use type Guiyom.Renderer.Renderer_Access;
  use type Guiyom.Renderer.Render_Target_Generation;
  use type Guiyom.Renderer_Factory.Factory_Access;

  release_count       : Natural := 0;
  image_release_count : Natural := 0;

  MISMATCH_GRAPHICS_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (16#494D_4750_524F_5601#, 1);
  MISMATCH_SURFACE_FAMILY : constant
    Guiyom.Provider_Identity.Resource_Family_Id :=
      Guiyom.Provider_Identity.make_resource_family_id
        (16#494D_4752_4553_4601#, 1);

  type Mismatch_Graphics is new Guiyom.Graphics_Provider.Provider with
    null record;

  overriding function get_identity (self : Mismatch_Graphics)
  return Guiyom.Provider_Identity.Provider_Id
  is
    (MISMATCH_GRAPHICS_ID);

  overriding function get_capabilities (self : Mismatch_Graphics)
  return Guiyom.Graphics_Provider.Capabilities
  is
    ((others => False));

  overriding function get_surface_resource_family (self : Mismatch_Graphics)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    (MISMATCH_SURFACE_FAMILY);

  overriding function accepts_target_resource_family
    (self   : Mismatch_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean is (False);

  overriding function accepts_text_resource_family
    (self   : Mismatch_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean is (False);

  overriding function acquire (self : in out Mismatch_Graphics)
  return Clair.Status.Code
  is
    (Clair.Status.OK);

  overriding function release (self : in out Mismatch_Graphics)
  return Clair.Status.Code
  is
    (Clair.Status.OK);

  procedure release_test_paragraph (handle : System.Address)
  is
    pragma unreferenced (handle);
  begin
    release_count := release_count + 1;
  end release_test_paragraph;

  procedure release_test_image (handle : System.Address)
  is
    pragma unreferenced (handle);
  begin
    image_release_count := image_release_count + 1;
  end release_test_image;


  function text_provider_reference_count return Natural
  is
    diagnostic : constant
      Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot :=
        Guiyom.Text_Layout.Reference_Provider.diagnostics;
  begin
    return diagnostic.provider_references;
  end text_provider_reference_count;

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

  procedure test_paragraph_resource_validation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    profile : Guiyom.Rendering_Profile.Profile_Access := null;
    profile_ready : Boolean := False;
    graphics : Guiyom.Graphics_Provider.Provider_Access := null;
    factory : Guiyom.Renderer_Factory.Factory_Access := null;
    image_factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    renderer : Guiyom.Renderer.Renderer_Access := null;
    resource       : Guiyom.Render_Resources.Paragraph_Reference;
    image_resource : Guiyom.Render_Resources.Image_Reference;
    mismatch_provider : aliased Mismatch_Graphics;
    text_provider : constant Guiyom.Text_Layout_Provider.Provider_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_provider;
    batch : Guiyom.Render_Commands.Batch;
    status : Clair.Status.Code;
    image_status : Guiyom.Image_Resource_Factory.Load_Result :=
      Guiyom.Image_Resource_Factory.Contract_Violation;
    profile_lease : Guiyom.Rendering_Profile.Profile_Lease;
    incompatible_rejected : Boolean := False;
    invalid_index_rejected : Boolean := False;
    image_provider_rejected : Boolean := False;
    image_family_rejected   : Boolean := False;
    accepted_image_drawn    : Boolean := False;
    image_width             : Float := 0.0;
    image_height            : Float := 0.0;
    image_kind              : Guiyom.Render_Resources.Image_Kind :=
      Guiyom.Render_Resources.Raster_Image;

    procedure cleanup is
    begin
      Guiyom.Render_Resources.clear (resource);
      Guiyom.Render_Resources.clear (image_resource);

      begin
        Guiyom.Render_Commands.clear (batch);
      exception
        when others =>
          null;
      end;

      if renderer /= null and then factory /= null then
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

      if profile_ready then
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
              (profile_fixture);
          pragma unreferenced (ignored);
        begin
          profile_ready := False;
        end;
      end if;
    exception
      when others =>
        null;
    end cleanup;
  begin
    release_count := 0;

    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
      (profile_fixture);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The renderer compatibility test must create an explicit Skia profile.");
    if status /= Clair.Status.OK then
      return;
    end if;
    profile_ready := True;
    profile := Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile
      (profile_fixture);

    status := Guiyom.Rendering_Profile.acquire (profile.all, profile_lease);
    assert_status
      (reporter,
       status,
       Clair.Status.OK,
       "The Skia rendering profile must acquire before renderer creation.");
    if status /= Clair.Status.OK then
      return;
    end if;
    graphics := Guiyom.Rendering_Profile.get_graphics_provider (profile_lease);
    factory  := Guiyom.Renderer_Factory.from_provider (graphics);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, factory /= null, True,
       "The acquired Skia graphics provider must expose a renderer factory.");
    if factory = null then
      cleanup;
      return;
    end if;

    image_factory := Guiyom.Image_Resource_Factory.from_provider (graphics);
    Clair.Test.Assertions.assert_true
      (reporter,
       image_factory /= null,
       "The image-capable Skia provider must expose its image factory.");
    if image_factory = null then
      cleanup;
      return;
    end if;

    status := Guiyom.Renderer_Factory.create_renderer
      (factory.all, 64, 48, renderer);
    assert_status
      (reporter,
       status,
       Clair.Status.OK,
       "The acquired Skia factory must create a renderer.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       renderer /= null,
       True,
       "Renderer creation must publish an instance.");

    if renderer = null then
      cleanup;
      return;
    end if;

    Clair.Test.Assertions.assert_true
      (reporter,
       renderer.current_target_generation = 1,
       "Factory creation must establish the first renderer-owned target " &
       "generation.");

    renderer.draw_batch (batch, 0);
    Clair.Test.Assertions.assert_true
      (reporter,
       renderer.frame_target_generation (0) = 1,
       "A completed frame must retain the target generation used to draw it.");

    renderer.resize_target_if_needed (96, 48);
    Clair.Test.Assertions.assert_true
      (reporter,
       renderer.current_target_generation = 2 and then
       renderer.frame_target_generation (0) = 1,
       "A successful resize must advance target generation once without " &
       "rewriting older frame provenance.");

    renderer.draw_batch (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       renderer.frame_target_generation (1) = 2,
       "A post-resize frame must publish the new target generation.");

    Guiyom.Renderer.Tester.advance_target_generation_for_test (renderer.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       renderer.current_target_generation = 3 and then
       renderer.frame_target_generation (1) = 2,
       "Same-dimension target replacement must remain distinguishable from " &
       "the completed frame it supersedes.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       renderer.accepts_text_resource_family
         (Guiyom.Provider_Identity.Skia.TEXT_RESOURCE_FAMILY_ID) and then
         not renderer.accepts_text_resource_family
           (Guiyom.Text_Layout.Reference_Provider.text_resource_family),
       True,
       "The Skia renderer must accept only its declared text family.");

    image_status := image_factory.create_from_file
      (path     => "assets/guiyom-logo.svg",
       resource => image_resource,
       width    => image_width,
       height   => image_height,
       kind     => image_kind);
    Clair.Test.Assertions.assert_true
      (reporter,
       image_status = Guiyom.Image_Resource_Factory.Load_Success,
       "Skia image factory must create an SVG renderer resource.");
    if image_status = Guiyom.Image_Resource_Factory.Load_Success then
      Clair.Test.Assertions.assert_true
        (reporter,
         image_kind = Guiyom.Render_Resources.SVG_Image and then
         image_width > 0.0 and then image_height > 0.0,
         "Skia SVG resource metadata must be usable before rendering.");
      Guiyom.Render_Commands.append_draw_svg
        (batch, image_resource, 0.0, 0.0, image_width, image_height);
      renderer.draw_batch (batch, 0);
      accepted_image_drawn := True;
      Guiyom.Render_Commands.clear (batch);
    end if;
    Clair.Test.Assertions.assert_true
      (reporter,
       accepted_image_drawn,
       "Renderer preflight must accept its exact image provider and family.");

    image_release_count := 0;
    Guiyom.Render_Resources.adopt_image_reference
      (reference       => image_resource,
       handle          => System.Storage_Elements.to_address (16#8123#),
       provider        => mismatch_provider'unchecked_access,
       resource_family => MISMATCH_SURFACE_FAMILY,
       kind            => Guiyom.Render_Resources.Raster_Image,
       release_proc    => release_test_image'access);
    Guiyom.Render_Commands.append_draw_image
      (batch, image_resource, 0.0, 0.0, 8.0, 8.0);

    begin
      renderer.draw_batch (batch, 0);
    exception
      when Program_Error =>
        image_provider_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       image_provider_rejected,
       "Renderer preflight must reject a mismatched image provider.");
    Guiyom.Render_Commands.clear (batch);

    Guiyom.Render_Resources.adopt_image_reference
      (reference       => image_resource,
       handle          => System.Storage_Elements.to_address (16#8456#),
       provider        => graphics,
       resource_family =>
         Guiyom.Provider_Identity.Host_Raster.TARGET_FAMILY_ID,
       kind            => Guiyom.Render_Resources.Raster_Image,
       release_proc    => release_test_image'access);
    Guiyom.Render_Commands.append_draw_image
      (batch, image_resource, 0.0, 0.0, 8.0, 8.0);

    begin
      renderer.draw_batch (batch, 0);
    exception
      when Program_Error =>
        image_family_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       image_family_rejected and then image_release_count = 1,
       "Renderer preflight must reject a mismatched image resource family.");
    Guiyom.Render_Commands.clear (batch);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       image_release_count,
       2,
       "Rejected image resources must remain batch-owned until clear.");

    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Guiyom.Render_Resources.create_paragraph
      (reference    => resource,
       handle       => System.Storage_Elements.to_address (16#7123#),
       provider     => text_provider,
       release_proc => release_test_paragraph'access);

    Guiyom.Render_Commands.append_draw_paragraph (batch, resource, 0, 0);
    Guiyom.Render_Resources.clear (resource);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       text_provider_reference_count,
       1,
       "The batch resource must own its provider acquisition.");

    begin
      renderer.draw_batch (batch, 0);
    exception
      when Program_Error =>
        incompatible_rejected := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       incompatible_rejected,
       True,
       "Renderer preflight must reject an incompatible text-resource family.");

    Guiyom.Render_Commands.clear (batch);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       release_count,
       1,
       "Rejected resources must remain batch-owned until the batch is " &
         "cleared.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       text_provider_reference_count,
       0,
       "Batch cleanup must release the incompatible text provider anchor.");

    declare
      rectangles : Guiyom.Render_Commands.Rectangle_Vectors.Vector;
      append_rejected, family_rejected : Boolean := False;
    begin
      Guiyom.Render_Resources.create_paragraph
        (reference => resource, handle => System.Storage_Elements.to_address (16#7124#),
         provider => text_provider, release_proc => release_test_paragraph'Access);
      begin
        Guiyom.Render_Commands.append_draw_selected_paragraph
          (batch, resource, 0, 0, rectangles, Guiyom.COLOR_WHITE, Guiyom.COLOR_BLACK);
      exception
        when Constraint_Error => append_rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, append_rejected and then not Guiyom.Render_Resources.is_null(resource) and then
         batch.commands.Is_Empty and then text_provider_reference_count = 1,
         "Rejected selection construction must preserve producer ownership before transfer.");
      rectangles.Append (Guiyom.Rect'(0, 0, 8, 8));
      Guiyom.Render_Commands.append_draw_selected_paragraph
        (batch, resource, 0, 0, rectangles, Guiyom.COLOR_WHITE, Guiyom.COLOR_BLACK);
      rectangles.Clear;
      begin
        renderer.draw_batch (batch, 0);
      exception
        when Program_Error => family_rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, family_rejected and then Guiyom.Render_Resources.is_null(resource) and then
         text_provider_reference_count = 1 and then release_count = 1,
         "Selected paragraphs must retain the existing text-family boundary and exact batch ownership after rejection.");
      Guiyom.Render_Commands.clear (batch);
      Clair.Test.Assertions.assert_true
        (reporter, text_provider_reference_count = 0 and then release_count = 2,
         "Clearing a rejected selected paragraph must retire its resource and provider exactly once.");
    end;

    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action                   => Guiyom.Render_Commands.Draw_Paragraph,
          paragraph_resource_index => 1,
          para_x                   => 0,
          para_y                   => 0));

    begin
      renderer.draw_batch (batch, 0);
    exception
      when Program_Error =>
        invalid_index_rejected := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       invalid_index_rejected,
       True,
       "Renderer preflight must reject an invalid paragraph resource index.");

    Guiyom.Render_Commands.clear (batch);

    -- A rejected preflight must not leave native frame state partially entered.
    renderer.draw_batch (batch, 0);

    status := Guiyom.Renderer_Factory.destroy_renderer (factory.all, renderer);
    assert_status
      (reporter,
       status,
       Clair.Status.OK,
       "The factory must destroy the renderer after validation.");
    if status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    status := Guiyom.Rendering_Profile.release (profile_lease);
    assert_status
      (reporter,
       status,
       Clair.Status.OK,
       "The rendering profile must release after renderer destruction.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_paragraph_resource_validation;

  procedure test_paragraph_exception_releases_execution
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner : aliased Guiyom.Renderer.Tester.Fault_Factory;
    factory : constant Guiyom.Renderer_Factory.Factory_Access :=
      Guiyom.Renderer.Tester.factory_access (owner);
    renderer : Guiyom.Renderer.Renderer_Access := null;
    batch : Guiyom.Render_Commands.Batch;
    resource : Guiyom.Render_Resources.Paragraph_Reference;
    rectangles : Guiyom.Render_Commands.Rectangle_Vectors.Vector;
    status : Clair.Status.Code;
    raised : Boolean;
    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);
      Guiyom.Render_Resources.clear (resource);
      if renderer /= null then status := factory.destroy_renderer (renderer); end if;
    end cleanup;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    status := factory.create_renderer (16, 16, renderer);
    assert_status (reporter, status, Clair.Status.OK, "Paint exception renderer creation.");
    rectangles.append (Guiyom.Rect'(0, 0, 8, 8));
    for selected in Boolean loop
      Guiyom.Render_Resources.create_paragraph
        (resource, System.Storage_Elements.to_address (16#8123#),
         Guiyom.Text_Layout.Reference_Provider.get_provider,
         release_test_paragraph'access);
      if selected then
        Guiyom.Render_Commands.append_draw_selected_paragraph
          (batch, resource, 0, 0, rectangles, Guiyom.COLOR_WHITE, Guiyom.COLOR_BLACK);
      else
        Guiyom.Render_Commands.append_draw_paragraph (batch, resource, 0, 0);
      end if;
      Guiyom.Render_Resources.clear (resource);
      Guiyom.Renderer.Tester.fail_next_paragraph_draw (owner);
      raised := False;
      begin
        renderer.draw_batch (batch, 0);
      exception
        when Storage_Error => raised := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, raised, "Plain/selected native paint failure must propagate.");
      -- The exact retained paragraph must be executable again after failure.
      renderer.draw_batch (batch, 0);
      Guiyom.Render_Commands.clear (batch);
    end loop;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, text_provider_reference_count, 0,
       "Failed and retried paint must settle execution before final token cleanup.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_paragraph_exception_releases_execution;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Paragraph paint exceptions release exact execution guard",
       test_paragraph_exception_releases_execution'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Renderer rejects incompatible paragraph resources before drawing",
       test_paragraph_resource_validation'access);
  end run;

end Tests.Renderer_Resource_Compatibility;

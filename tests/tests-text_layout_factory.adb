-- ============================================================================
-- tests-text_layout_factory.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display.Reference_Provider;
with Guiyom.Display_Provider;
with Guiyom.Font_Provider;
with Guiyom.Graphics_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Render_Resources;
with Guiyom.Renderer;
with Guiyom.Renderer_Factory;
with Guiyom.Rendering_Profile;
with Guiyom.Runtime;
with Guiyom.Session;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Text_Layout_Provider;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout.Reference_Provider;
with Guiyom.Text_Layout_Factory;
with Guiyom.Widget;
with Guiyom.Widget.Label;
with Guiyom.Widget.Label.Tester;
with Guiyom.Widget.Text_Field;
with Guiyom.Widget.Text_Field.Tester;
with System;

package body Tests.Text_Layout_Factory is

  use type Clair.Status.Code;
  use type Guiyom.Display_Provider.Provider_Access;
  use type Guiyom.Runtime.State;
  use type Guiyom.Provider_Identity.Resource_Family_Id;
  use type Guiyom.Renderer.Renderer_Access;
  use type Guiyom.Text_Layout_Provider.Provider_Access;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Widget.Label.Label_Access;
  use type Guiyom.Widget.Text_Field.Text_Field_Access;
  use type System.Address;

  GRAPHICS_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (16#4755_4959_4F4D_8301#, 1);
  FONT_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (16#4755_4959_4F4D_8301#, 2);
  PROFILE_ID : constant Guiyom.Provider_Identity.Profile_Id :=
    Guiyom.Provider_Identity.make_profile_id (16#4755_4959_4F4D_8401#, 1);
  SURFACE_FAMILY_ID : constant Guiyom.Provider_Identity.Resource_Family_Id :=
    Guiyom.Provider_Identity.make_resource_family_id
      (16#4755_4959_4F4D_8501#, 1);

  FAULT_FACTORY_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (16#4755_4959_4F4D_8601#, 1);

  type Fault_Layout is new Guiyom.Text_Layout.Object with record
    owner : System.Address := System.NULL_ADDRESS;
  end record;
  type Fault_Layout_Access is access all Fault_Layout'class;

  overriding procedure compute_layout (self : in out Fault_Layout);

  overriding procedure acquire_current_paragraph_reference
    (self      : in out Fault_Layout;
     reference : in out Guiyom.Render_Resources.Paragraph_Reference);

  overriding function get_rects_for_range_impl
    (self        : in out Fault_Layout;
     start_idx   : Natural;
     end_idx     : Natural;
     height_mode : Guiyom.Text_Layout.Rect_Height_Mode;
     width_mode  : Guiyom.Text_Layout.Rect_Width_Mode)
  return Guiyom.Text_Layout.Text_Box_Array;

  overriding function get_text_position_at_coordinate_impl
    (self : in out Fault_Layout;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Text_Layout.Text_Hit;

  type Fault_Layout_Factory is limited new
    Guiyom.Text_Layout_Factory.Factory with record
      create_attempts                : Natural := 0;
      destroy_attempts               : Natural := 0;
      destroy_successes              : Natural := 0;
      live_layouts                   : Natural := 0;
      create_failure_on              : Natural := 0;
      partial_create_failure_on      : Natural := 0;
      destroy_failure_on             : Natural := 0;
      failed_live_layout : Guiyom.Text_Layout.Layout_Access := null;
    end record;

  overriding function get_provider_identity (self : Fault_Layout_Factory)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function create_layout
    (self   : in out Fault_Layout_Factory;
     layout : out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code;

  overriding function destroy_layout
    (self   : in out Fault_Layout_Factory;
     layout : in out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code;

  procedure free_fault_layout is new Ada.Unchecked_Deallocation
    (Object => Fault_Layout'class,
     Name   => Fault_Layout_Access);

  overriding procedure compute_layout (self : in out Fault_Layout) is
  begin
    self.set_computed_result ((width => 0, height => 1), line_count => 1);
  end compute_layout;

  overriding procedure acquire_current_paragraph_reference
    (self      : in out Fault_Layout;
     reference : in out Guiyom.Render_Resources.Paragraph_Reference)
  is
    pragma unreferenced (self, reference);
  begin
    null;
  end acquire_current_paragraph_reference;

  overriding function get_rects_for_range_impl
    (self        : in out Fault_Layout;
     start_idx   : Natural;
     end_idx     : Natural;
     height_mode : Guiyom.Text_Layout.Rect_Height_Mode;
     width_mode  : Guiyom.Text_Layout.Rect_Width_Mode)
  return Guiyom.Text_Layout.Text_Box_Array
  is
    pragma unreferenced
      (self, start_idx, end_idx, height_mode, width_mode);
  begin
    return [1 .. 0 => <>];
  end get_rects_for_range_impl;

  overriding function get_text_position_at_coordinate_impl
    (self : in out Fault_Layout;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Text_Layout.Text_Hit
  is
    pragma unreferenced (self, x, y);
  begin
    return (position => 0, affinity => Guiyom.Text_Layout.Downstream);
  end get_text_position_at_coordinate_impl;

  overriding function get_provider_identity (self : Fault_Layout_Factory)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return FAULT_FACTORY_ID;
  end get_provider_identity;

  overriding function create_layout
    (self   : in out Fault_Layout_Factory;
     layout : out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code
  is
    candidate : Fault_Layout_Access := null;
  begin
    layout               := null;
    self.create_attempts := self.create_attempts + 1;
    if self.create_failure_on = self.create_attempts then
      return Clair.Status.INTERNAL_ERROR;
    end if;

    begin
      candidate := new Fault_Layout;
    exception
      when Storage_Error =>
        return Clair.Status.OUT_OF_MEMORY;
    end;
    candidate.owner   := self'address;
    layout            := Guiyom.Text_Layout.Layout_Access(candidate);
    self.live_layouts := self.live_layouts + 1;

    if self.partial_create_failure_on = self.create_attempts then
      return Clair.Status.INTERNAL_ERROR;
    end if;
    return Clair.Status.OK;
  end create_layout;

  overriding function destroy_layout
    (self   : in out Fault_Layout_Factory;
     layout : in out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code
  is
    concrete : Fault_Layout_Access;
  begin
    if layout = null or else not (layout.all in Fault_Layout'class) then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    concrete := Fault_Layout_Access(layout);
    if concrete.owner /= self'address then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    self.destroy_attempts := self.destroy_attempts + 1;
    if self.destroy_failure_on = self.destroy_attempts then
      -- This fixture reports failure before touching the exact owned Layout.
      self.failed_live_layout := layout;
      return Clair.Status.INTERNAL_ERROR;
    end if;

    if self.failed_live_layout = layout then
      self.failed_live_layout := null;
    end if;
    free_fault_layout (concrete);
    layout := null;
    if self.live_layouts = 0 then
      return Clair.Status.INTERNAL_ERROR;
    end if;
    self.live_layouts      := self.live_layouts - 1;
    self.destroy_successes := self.destroy_successes + 1;
    return Clair.Status.OK;
  end destroy_layout;

  type Fake_Graphics is new Guiyom.Graphics_Provider.Provider and
    Guiyom.Renderer_Factory.Factory with record
      acquire_count : Natural := 0;
      release_count : Natural := 0;
    end record;

  overriding function get_identity (self : Fake_Graphics)
  return Guiyom.Provider_Identity.Provider_Id;
  overriding function get_capabilities (self : Fake_Graphics)
  return Guiyom.Graphics_Provider.Capabilities;
  overriding function get_surface_resource_family (self : Fake_Graphics)
  return Guiyom.Provider_Identity.Resource_Family_Id;
  overriding function accepts_target_resource_family
    (self : Fake_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id) return Boolean;
  overriding function accepts_text_resource_family
    (self : Fake_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id) return Boolean;
  overriding function create_renderer
    (self : in out Fake_Graphics;
     width : Integer;
     height : Integer;
     renderer : out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code;
  overriding function destroy_renderer
    (self : in out Fake_Graphics;
     renderer : in out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code;
  overriding function acquire (self : in out Fake_Graphics)
  return Clair.Status.Code;
  overriding function release (self : in out Fake_Graphics)
  return Clair.Status.Code;

  overriding function get_identity (self : Fake_Graphics)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return GRAPHICS_ID;
  end get_identity;

  overriding function get_capabilities (self : Fake_Graphics)
  return Guiyom.Graphics_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return
      (supports_shapes => True,
       supports_images => False,
       supports_native_text_resources => True,
       supports_portable_glyph_runs => False);
  end get_capabilities;

  overriding function get_surface_resource_family (self : Fake_Graphics)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return SURFACE_FAMILY_ID;
  end get_surface_resource_family;

  overriding function accepts_target_resource_family
    (self : Fake_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id) return Boolean
  is
    pragma unreferenced (self);
  begin
    return not Guiyom.Provider_Identity.is_null (family);
  end accepts_target_resource_family;

  overriding function accepts_text_resource_family
    (self : Fake_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id) return Boolean
  is
    pragma unreferenced (self);
  begin
    return family =
      Guiyom.Text_Layout.Reference_Provider.text_resource_family;
  end accepts_text_resource_family;

  overriding function create_renderer
    (self : in out Fake_Graphics;
     width : Integer;
     height : Integer;
     renderer : out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code
  is
    pragma unreferenced (self, width, height);
  begin
    renderer := null;
    return Clair.Status.INTERNAL_ERROR;
  end create_renderer;

  overriding function destroy_renderer
    (self : in out Fake_Graphics;
     renderer : in out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code
  is
    pragma unreferenced (self);
  begin
    if renderer = null then
      return Clair.Status.INVALID_ARGUMENT;
    end if;
    return Clair.Status.INTERNAL_ERROR;
  end destroy_renderer;

  overriding function acquire (self : in out Fake_Graphics)
  return Clair.Status.Code is
  begin
    self.acquire_count := self.acquire_count + 1;
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Fake_Graphics)
  return Clair.Status.Code is
  begin
    self.release_count := self.release_count + 1;
    return Clair.Status.OK;
  end release;

  type Fake_Font is new Guiyom.Font_Provider.Provider with record
    acquire_count : Natural := 0;
    release_count : Natural := 0;
  end record;

  overriding function get_identity (self : Fake_Font)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function get_font_resource_family (self : Fake_Font)
  return Guiyom.Provider_Identity.Resource_Family_Id;
  overriding function acquire (self : in out Fake_Font)
  return Clair.Status.Code;
  overriding function release (self : in out Fake_Font)
  return Clair.Status.Code;

  overriding function get_identity (self : Fake_Font)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return FONT_ID;
  end get_identity;

  overriding function get_font_resource_family (self : Fake_Font)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Text_Layout.Reference_Provider.font_resource_family;
  end get_font_resource_family;

  overriding function acquire (self : in out Fake_Font)
  return Clair.Status.Code is
  begin
    self.acquire_count := self.acquire_count + 1;
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Fake_Font)
  return Clair.Status.Code is
  begin
    self.release_count := self.release_count + 1;
    return Clair.Status.OK;
  end release;

  type Fake_Profile is new Guiyom.Rendering_Profile.Profile with record
    graphics : Guiyom.Graphics_Provider.Provider_Access := null;
    font : Guiyom.Font_Provider.Provider_Access := null;
    text : Guiyom.Text_Layout_Provider.Provider_Access := null;
  end record;

  overriding function get_identity (self : Fake_Profile)
  return Guiyom.Provider_Identity.Profile_Id;
  overriding function get_graphics_provider (self : Fake_Profile)
  return Guiyom.Graphics_Provider.Provider_Access;
  overriding function get_font_provider (self : Fake_Profile)
  return Guiyom.Font_Provider.Provider_Access;
  overriding function get_text_layout_provider (self : Fake_Profile)
  return Guiyom.Text_Layout_Provider.Provider_Access;

  overriding function get_identity (self : Fake_Profile)
  return Guiyom.Provider_Identity.Profile_Id
  is
    pragma unreferenced (self);
  begin
    return PROFILE_ID;
  end get_identity;

  overriding function get_graphics_provider (self : Fake_Profile)
  return Guiyom.Graphics_Provider.Provider_Access is
  begin
    return self.graphics;
  end get_graphics_provider;

  overriding function get_font_provider (self : Fake_Profile)
  return Guiyom.Font_Provider.Provider_Access is
  begin
    return self.font;
  end get_font_provider;

  overriding function get_text_layout_provider (self : Fake_Profile)
  return Guiyom.Text_Layout_Provider.Provider_Access is
  begin
    return self.text;
  end get_text_layout_provider;

  procedure assert_status
    (reporter : in out Clair.Test.Reporter.Context;
     actual : Clair.Status.Code;
     expected : Clair.Status.Code;
     message : String) is
  begin
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(actual), Integer(expected), message);
  end assert_status;

  procedure destroy_widget (widget : in out Guiyom.Widget.Widget_Access) is
  begin
    Guiyom.Widget.destroy (widget);
  end destroy_widget;

  procedure prepare_reference
    (provider : out Guiyom.Text_Layout_Provider.Provider_Access;
     factory : out Guiyom.Text_Layout_Factory.Factory_Access)
  is
    status : Clair.Status.Code;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    provider := Guiyom.Text_Layout.Reference_Provider.get_provider;
    factory  := Guiyom.Text_Layout.Reference_Provider.get_factory;
    if factory = null then
      raise Program_Error with "reference text layout factory is unavailable";
    end if;

    status := Guiyom.Text_Layout_Provider.acquire (provider.all);
    if status /= Clair.Status.OK then
      raise Program_Error with "reference text layout provider acquire failed";
    end if;
  end prepare_reference;

  procedure finish_reference
    (provider : in out Guiyom.Text_Layout_Provider.Provider_Access) is
  begin
    if provider /= null then
      declare
        status : constant Clair.Status.Code :=
          Guiyom.Text_Layout_Provider.release (provider.all);
      begin
        if status /= Clair.Status.OK then
          raise Program_Error with
            "reference text layout provider release failed";
        end if;
        provider := null;
      end;
    end if;
  end finish_reference;

  procedure test_factory_resolution
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : constant Guiyom.Text_Layout_Provider.Provider_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_provider;
    display_owner : Guiyom.Display.Reference_Provider.Provider_Owner;
    display : Guiyom.Display_Provider.Provider_Access := null;
    graphics : aliased Fake_Graphics;
    font : aliased Fake_Font;
    profile : aliased Fake_Profile;
    runtime : aliased Guiyom.Runtime.Context;
    status : Clair.Status.Code;
    runtime_initialized : Boolean := False;
  begin
    status :=
      Guiyom.Display.Reference_Provider.create_provider (display_owner);
    if status /= Clair.Status.OK then
      raise Program_Error with
        "reference Display Provider Owner creation failed";
    end if;
    display :=
      Guiyom.Display.Reference_Provider.get_provider (display_owner);
    if display = null then
      raise Program_Error with
        "reference Display Provider Owner publication failed";
    end if;

    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Text_Layout_Factory.from_provider (null) = null,
       "A null text-layout provider must not resolve a factory.");

    Guiyom.Text_Layout.Reference_Provider.set_factory_identity_compatible
      (False);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Text_Layout_Factory.from_provider (provider) = null,
       "A mismatched factory identity must be rejected.");

    profile.graphics := graphics'unchecked_access;
    profile.font     := font'unchecked_access;
    profile.text     := provider;
    status           := Guiyom.Runtime.initialize
      (runtime, display, profile'unchecked_access);
    if status = Clair.Status.OK then
      runtime_initialized := True;
      declare
        shutdown_status : constant Clair.Status.Code :=
          Guiyom.Runtime.shutdown (runtime);
        finalize_status : constant Clair.Status.Code :=
          Guiyom.Runtime.finalize (runtime);
        pragma unreferenced (shutdown_status, finalize_status);
      begin
        runtime_initialized := False;
      end;
    end if;
    assert_status
      (reporter, status, Clair.Status.INVALID_ARGUMENT,
       "A profile with a mismatched text layout factory must be rejected.");

    Guiyom.Text_Layout.Reference_Provider
      .set_factory_identity_compatible (True);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Text_Layout_Factory.from_provider (provider) /= null,
       "A compatible provider must expose its layout factory.");

    status :=
      Guiyom.Display.Reference_Provider.destroy_provider (display_owner);
    assert_status
      (reporter,
       status,
       Clair.Status.OK,
       "The idle reference Display Provider Owner must be destroyed.");
    if status /= Clair.Status.OK then
      raise Program_Error with
        "reference Display Provider Owner destruction failed";
    end if;
  exception
    when others =>
      Guiyom.Text_Layout.Reference_Provider.set_factory_identity_compatible
        (True);
      if runtime_initialized then
        declare
          shutdown_status : constant Clair.Status.Code :=
            Guiyom.Runtime.shutdown (runtime);
          finalize_status : constant Clair.Status.Code :=
            Guiyom.Runtime.finalize (runtime);
          pragma unreferenced (shutdown_status, finalize_status);
        begin
          null;
        end;
      end if;
      declare
        ignored : constant Clair.Status.Code :=
          Guiyom.Display.Reference_Provider.destroy_provider (display_owner);
        pragma unreferenced (ignored);
      begin
        null;
      end;
      raise;
  end test_factory_resolution;

  procedure test_creation_failure_rollback
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    label : Guiyom.Widget.Label.Label_Access := null;
    field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    rejected : Boolean := False;
    diag : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
  begin
    prepare_reference (provider, factory);
    Guiyom.Text_Layout.Reference_Provider.fail_create_on (1);
    begin
      label := Guiyom.Widget.Label.create ("failure", factory);
    exception
      when Program_Error =>
        rejected := True;
    end;
    diag := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then label = null and then diag.live_layouts = 0,
       "The first Label layout failure must not leak a layout.");
    finish_reference (provider);

    prepare_reference (provider, factory);
    Guiyom.Text_Layout.Reference_Provider.fail_create_on (2);
    rejected := False;
    begin
      field := Guiyom.Widget.Text_Field.create ("failure", factory);
    exception
      when Program_Error =>
        rejected := True;
    end;
    diag := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then field = null and then
       diag.create_successes = 1 and then
       diag.destroy_successes = 1 and then diag.live_layouts = 0,
       "The second Text_Field layout failure must roll back the first.");
    finish_reference (provider);
  exception
    when others =>
      finish_reference (provider);
      raise;
  end test_creation_failure_rollback;

  procedure test_partial_create_cleanup_retains_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    factory : aliased Fault_Layout_Factory;
    factory_ref : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      factory'unchecked_access;
    label : Guiyom.Widget.Label.Label_Access :=
      Guiyom.Widget.Label.create ("partial create");
    widget : Guiyom.Widget.Widget_Access;
    failed : Boolean := False;
    primary_preserved : Boolean := False;
    retry_failed : Boolean := False;
  begin
    factory.partial_create_failure_on := 1;
    factory.destroy_failure_on        := 1;

    begin
      Guiyom.Widget.bind_text_layout_factory
        (Guiyom.Widget.Object'class(label.all), factory_ref);
    exception
      when failure : Program_Error =>
        failed            := True;
        primary_preserved := Ada.Exceptions.exception_message (failure) =
          "Guiyom.Widget.Label: text layout creation failed";
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       failed and then primary_preserved and then
       label.get_text_layout_factory = null and then
       factory.create_attempts = 1 and then
       factory.destroy_attempts = 1 and then
       factory.destroy_successes = 0 and then
       factory.live_layouts = 1,
       "A partial create cleanup failure must retain the candidate.");

    factory.partial_create_failure_on := 0;
    begin
      Guiyom.Widget.bind_text_layout_factory
        (Guiyom.Widget.Object'class(label.all), factory_ref);
    exception
      when Program_Error =>
        retry_failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       retry_failed and then
       label.get_text_layout_factory = null and then
       factory.create_attempts = 1 and then
       factory.destroy_attempts = 1 and then
       factory.destroy_successes = 0 and then
       factory.live_layouts = 1 and then factory.failed_live_layout /= null,
       "Ambiguous pending cleanup must reject replacement without retry.");

    factory.destroy_failure_on := 0;
    Guiyom.Widget.Label.Tester.settle_known_pending_cleanup_for_test
      (label.all, factory_ref, factory.failed_live_layout);
    widget := Guiyom.Widget.Widget_Access(label);
    destroy_widget (widget);
    label := null;

    Clair.Test.Assertions.assert_true
      (reporter,
       factory.destroy_attempts = 2 and then
       factory.destroy_successes = 1 and then
       factory.live_layouts = 0 and then factory.failed_live_layout = null,
       "Proven fixture settlement permits one exact final candidate cleanup.");
  exception
    when others =>
      factory.destroy_failure_on := 0;
      if label /= null then
        if factory.failed_live_layout /= null then
          Guiyom.Widget.Label.Tester.settle_known_pending_cleanup_for_test
            (label.all, factory_ref, factory.failed_live_layout);
        end if;
        widget := Guiyom.Widget.Widget_Access(label);
        destroy_widget (widget);
      end if;
      raise;
  end test_partial_create_cleanup_retains_ownership;

  procedure test_text_field_candidate_cleanup_retains_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    factory : aliased Fault_Layout_Factory;
    factory_ref : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      factory'unchecked_access;
    field : Guiyom.Widget.Text_Field.Text_Field_Access :=
      Guiyom.Widget.Text_Field.create ("candidate rollback");
    widget : Guiyom.Widget.Widget_Access;
    failed : Boolean := False;
    primary_preserved : Boolean := False;
    retry_failed : Boolean := False;
  begin
    factory.create_failure_on  := 2;
    factory.destroy_failure_on := 1;

    begin
      Guiyom.Widget.bind_text_layout_factory
        (Guiyom.Widget.Object'class(field.all), factory_ref);
    exception
      when failure : Program_Error =>
        failed            := True;
        primary_preserved := Ada.Exceptions.exception_message (failure) =
          "Guiyom.Widget.Text_Field: text layout creation failed";
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       failed and then primary_preserved and then
       field.get_text_layout_factory = null and then
       factory.create_attempts = 2 and then
       factory.destroy_attempts = 1 and then
       factory.destroy_successes = 0 and then
       factory.live_layouts = 1,
       "A failed second layout must retain the first rollback candidate.");

    factory.create_failure_on := 0;
    begin
      Guiyom.Widget.bind_text_layout_factory
        (Guiyom.Widget.Object'class(field.all), factory_ref);
    exception
      when Program_Error =>
        retry_failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       retry_failed and then
       field.get_text_layout_factory = null and then
       factory.create_attempts = 2 and then
       factory.destroy_attempts = 1 and then
       factory.destroy_successes = 0 and then
       factory.live_layouts = 1 and then factory.failed_live_layout /= null,
       "Ambiguous Field rollback must reject replacement without retry.");

    factory.destroy_failure_on := 0;
    Guiyom.Widget.Text_Field.Tester.settle_known_layout_cleanup_for_test
      (field.all, factory_ref, factory.failed_live_layout);
    widget                     := Guiyom.Widget.Widget_Access(field);
    destroy_widget (widget);
    field := null;

    Clair.Test.Assertions.assert_true
      (reporter,
       factory.destroy_attempts = 2 and then
       factory.destroy_successes = 1 and then
       factory.live_layouts = 0 and then factory.failed_live_layout = null,
       "Proven Field fixture settlement allows exact final cleanup.");
  exception
    when others =>
      factory.destroy_failure_on := 0;
      if field /= null then
        if factory.failed_live_layout /= null then
          Guiyom.Widget.Text_Field.Tester.settle_known_layout_cleanup_for_test
            (field.all, factory_ref, factory.failed_live_layout);
        end if;
        widget := Guiyom.Widget.Widget_Access(field);
        destroy_widget (widget);
      end if;
      raise;
  end test_text_field_candidate_cleanup_retains_ownership;

  procedure test_text_field_unbind_preserves_partial_cleanup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    factory : aliased Fault_Layout_Factory;
    factory_ref : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      factory'unchecked_access;
    field : Guiyom.Widget.Text_Field.Text_Field_Access :=
      Guiyom.Widget.Text_Field.create ("unbind rollback");
    widget : Guiyom.Widget.Widget_Access;
    failed : Boolean := False;
    retry_failed : Boolean := False;
    has_layout : Boolean := False;
    has_placeholder : Boolean := False;
  begin
    Guiyom.Widget.bind_text_layout_factory
      (Guiyom.Widget.Object'class(field.all), factory_ref);
    factory.destroy_failure_on := 2;

    begin
      Guiyom.Widget.bind_text_layout_factory
        (Guiyom.Widget.Object'class(field.all), null);
    exception
      when Program_Error =>
        failed := True;
    end;

    Guiyom.Widget.Text_Field.Tester.capture_layout_presence_for_test
      (field.all, has_layout, has_placeholder);
    Clair.Test.Assertions.assert_true
      (reporter,
       failed and then
       field.get_text_layout_factory = factory_ref and then
       has_layout and then not has_placeholder and then
       factory.destroy_attempts = 2 and then
       factory.destroy_successes = 1 and then
       factory.live_layouts = 1,
       "Partial unbind must leave only the still-owned layout published.");

    -- Regression-only recovery: if a destroyed slot is still published,
    -- clear both test pointers without dereferencing either one.  The local
    -- fault factory may leak one test allocation, but Widget/Cim ownership is
    -- still finalized and later suites are not exposed to a dangling pointer.
    if has_placeholder and then factory.live_layouts = 1 then
      Guiyom.Widget.Text_Field.Tester
        .clear_layout_pointers_for_test (field.all);
      factory.destroy_failure_on := 0;
      widget                     := Guiyom.Widget.Widget_Access(field);
      destroy_widget (widget);
      field := null;
      return;
    end if;

    factory.destroy_failure_on := 0;
    begin
      Guiyom.Widget.bind_text_layout_factory
        (Guiyom.Widget.Object'class(field.all), null);
    exception
      when Program_Error =>
        retry_failed := True;
    end;
    Guiyom.Widget.Text_Field.Tester.capture_layout_presence_for_test
      (field.all, has_layout, has_placeholder);

    Clair.Test.Assertions.assert_true
      (reporter,
       retry_failed and then
       field.get_text_layout_factory = factory_ref and then
       has_layout and then not has_placeholder and then
       factory.destroy_attempts = 2 and then
       factory.destroy_successes = 1 and then
       factory.live_layouts = 1 and then factory.failed_live_layout /= null,
       "Ambiguous active Field cleanup must reject unbind without retry.");

    Guiyom.Widget.Text_Field.Tester.settle_known_layout_cleanup_for_test
      (field.all, factory_ref, factory.failed_live_layout);
    Guiyom.Widget.bind_text_layout_factory
      (Guiyom.Widget.Object'class(field.all), null);
    Guiyom.Widget.Text_Field.Tester.capture_layout_presence_for_test
      (field.all, has_layout, has_placeholder);
    Clair.Test.Assertions.assert_true
      (reporter,
       field.get_text_layout_factory = null and then
       not has_layout and then not has_placeholder and then
       factory.destroy_attempts = 3 and then
       factory.destroy_successes = 2 and then
       factory.live_layouts = 0 and then factory.failed_live_layout = null,
       "Proven Field fixture settlement completes exact-factory unbind.");

    widget := Guiyom.Widget.Widget_Access(field);
    destroy_widget (widget);
    field := null;
  exception
    when others =>
      factory.destroy_failure_on := 0;
      if field /= null then
        if factory.failed_live_layout /= null then
          Guiyom.Widget.Text_Field.Tester.settle_known_layout_cleanup_for_test
            (field.all, factory_ref, factory.failed_live_layout);
        end if;
        widget := Guiyom.Widget.Widget_Access(field);
        destroy_widget (widget);
      end if;
      raise;
  end test_text_field_unbind_preserves_partial_cleanup;

  procedure test_widget_factory_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    parent : Guiyom.Widget.Label.Label_Access := null;
    child : Guiyom.Widget.Label.Label_Access := null;
    field : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    parent_widget : Guiyom.Widget.Widget_Access;
    child_widget : Guiyom.Widget.Widget_Access;
    field_widget : Guiyom.Widget.Widget_Access;
    child_attached : Boolean := False;
    diag : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
  begin
    prepare_reference (provider, factory);
    parent := Guiyom.Widget.Label.create ("parent", factory);
    child  := Guiyom.Widget.Label.create ("child");
    field  := Guiyom.Widget.Text_Field.create ("field", factory);
    field.set_placeholder_text ("placeholder");

    parent.add_child (Guiyom.Widget.Widget_Access(child));
    child_attached := True;
    child.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
        vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)));
    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       Integer(child.get_measure_result.preferred.width),
       5,
       "The reference layout must measure without a Skia implementation.");

    assert_status
      (reporter,
       Guiyom.Text_Layout_Provider.release (provider.all),
       Clair.Status.INVALID_STATE,
       "The provider must reject final release while layouts are alive.");

    diag := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       diag.live_layouts = 4 and then
       diag.provider_references = 1 and then
       child.get_text_layout_factory = factory,
       "A bound parent must propagate one cached factory to its child.");

    parent.remove_child (Guiyom.Widget.Widget_Access(child));
    child_attached := False;
    diag           := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       diag.live_layouts = 3 and then
       child.get_text_layout_factory = null,
       "Detaching a child must release its factory-owned layout.");

    parent_widget := Guiyom.Widget.Widget_Access(parent);
    child_widget  := Guiyom.Widget.Widget_Access(child);
    field_widget  := Guiyom.Widget.Widget_Access(field);
    destroy_widget (field_widget);
    destroy_widget (child_widget);
    destroy_widget (parent_widget);
    parent := null;
    child  := null;
    field  := null;

    diag := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       diag.live_layouts = 0 and then
       diag.create_successes = diag.destroy_successes,
       "Every widget layout must be destroyed by its owning factory.");
    finish_reference (provider);
  exception
    when others =>
      if field /= null then
        field_widget := Guiyom.Widget.Widget_Access(field);
        destroy_widget (field_widget);
      end if;
      if parent /= null then
        parent_widget := Guiyom.Widget.Widget_Access(parent);
        destroy_widget (parent_widget);
        parent := null;
        if child_attached then
          child := null;
        end if;
      end if;
      if child /= null then
        child_widget := Guiyom.Widget.Widget_Access(child);
        destroy_widget (child_widget);
        child := null;
      end if;
      finish_reference (provider);
      raise;
  end test_widget_factory_ownership;

  procedure test_runtime_session_provider_lifetime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display_owner : Guiyom.Display.Reference_Provider.Provider_Owner;
    display : Guiyom.Display_Provider.Provider_Access := null;
    graphics : aliased Fake_Graphics;
    font : aliased Fake_Font;
    profile : aliased Fake_Profile;
    runtime : aliased Guiyom.Runtime.Context;
    session : Guiyom.Session.Context;
    factory : Guiyom.Text_Layout_Factory.Factory_Access;
    status : Clair.Status.Code;
    session_initialized : Boolean := False;
    runtime_initialized : Boolean := False;
    diag : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
  begin
    status :=
      Guiyom.Display.Reference_Provider.create_provider (display_owner);
    if status /= Clair.Status.OK then
      raise Program_Error with
        "reference Display Provider Owner creation failed";
    end if;

    display :=
      Guiyom.Display.Reference_Provider.get_provider (display_owner);
    if display = null then
      raise Program_Error with
        "reference Display Provider Owner publication failed";
    end if;

    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    profile.graphics := graphics'unchecked_access;
    profile.font     := font'unchecked_access;
    profile.text     := Guiyom.Text_Layout.Reference_Provider.get_provider;

    status := Guiyom.Runtime.initialize
      (runtime, display, profile'unchecked_access);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The fake rendering profile must initialize a Runtime.");
    runtime_initialized := True;

    Guiyom.Session.initialize (session, runtime);
    session_initialized := True;
    factory             :=
      Guiyom.Session.Widget_Bridge.get_text_layout_factory (session);
    diag                := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       factory = Guiyom.Text_Layout.Reference_Provider.get_factory and then
       diag.provider_references = 1,
       "Session must cache the Runtime-selected text layout factory.");

    Guiyom.Session.finalize (session);
    session_initialized := False;
    diag                := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_references, 1,
       "Session finalization must not release the Runtime provider reference.");

    assert_status
      (reporter, Guiyom.Runtime.shutdown (runtime), Clair.Status.OK,
       "Runtime shutdown must enter Closing.");
    assert_status
      (reporter, Guiyom.Runtime.finalize (runtime), Clair.Status.OK,
       "Runtime finalization must release the rendering profile.");
    runtime_initialized := False;

    diag := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diag.provider_references, 0,
       "The last Runtime release must deactivate the text-layout provider.");

    status :=
      Guiyom.Display.Reference_Provider.destroy_provider (display_owner);
    assert_status
      (reporter,
       status,
       Clair.Status.OK,
       "The idle reference Display Provider Owner must be destroyed.");
    if status /= Clair.Status.OK then
      raise Program_Error with
        "reference Display Provider Owner destruction failed";
    end if;
  exception
    when others =>
      if session_initialized then
        Guiyom.Session.finalize (session);
      end if;
      if runtime_initialized then
        if Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Ready then
          declare
            cleanup_status : constant Clair.Status.Code :=
              Guiyom.Runtime.shutdown (runtime);
            pragma unreferenced (cleanup_status);
          begin
            null;
          end;
        end if;
        if Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Closing and then
           Guiyom.Runtime.get_active_session_count (runtime) = 0
        then
          declare
            cleanup_status : constant Clair.Status.Code :=
              Guiyom.Runtime.finalize (runtime);
            pragma unreferenced (cleanup_status);
          begin
            null;
          end;
        end if;
      end if;

      if Guiyom.Display.Reference_Provider.get_provider
           (display_owner) /= null
      then
        declare
          cleanup_status : constant Clair.Status.Code :=
            Guiyom.Display.Reference_Provider.destroy_provider (display_owner);
          pragma unreferenced (cleanup_status);
        begin
          null;
        end;
      end if;
      raise;
  end test_runtime_session_provider_lifetime;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text layout factories validate provider identity",
       test_factory_resolution'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget layout creation failures roll back exactly",
       test_creation_failure_rollback'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Field partial unbind keeps only live layout slots",
       test_text_field_unbind_preserves_partial_cleanup'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Field candidate rollback retains ownership",
       test_text_field_candidate_cleanup_retains_ownership'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Partial typography create cleanup retains ownership",
       test_partial_create_cleanup_retains_ownership'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widgets preserve exact text layout factory ownership",
       test_widget_factory_ownership'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Runtime and Session preserve text layout provider lifetime",
       test_runtime_session_provider_lifetime'access);
  end run;

end Tests.Text_Layout_Factory;

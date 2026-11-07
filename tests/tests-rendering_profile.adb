-- ============================================================================
-- tests-rendering_profile.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display_Provider;
with Guiyom.Font_Provider;
with Guiyom.Graphics_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Renderer;
with Guiyom.Renderer_Factory;
with Guiyom.Rendering_Profile;
with Guiyom.Text_Layout_Provider;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout_Factory;

package body Tests.Rendering_Profile is

  use type Guiyom.Font_Provider.Provider_Access;
  use type Guiyom.Graphics_Provider.Provider_Access;
  use type Guiyom.Provider_Identity.Resource_Family_Id;
  use type Guiyom.Text_Layout_Provider.Provider_Access;

  PROVIDER_HIGH_WORD : constant := 16#4755_4959_4F4D_2001#;
  PROFILE_HIGH_WORD  : constant := 16#4755_4959_4F4D_3001#;
  FAMILY_HIGH_WORD   : constant := 16#4755_4959_4F4D_4001#;

  DISPLAY_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (PROVIDER_HIGH_WORD, 1);
  GRAPHICS_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (PROVIDER_HIGH_WORD, 2);
  FONT_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (PROVIDER_HIGH_WORD, 3);
  TEXT_LAYOUT_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (PROVIDER_HIGH_WORD, 4);
  PROFILE_ID : constant Guiyom.Provider_Identity.Profile_Id :=
    Guiyom.Provider_Identity.make_profile_id (PROFILE_HIGH_WORD, 1);

  TARGET_FAMILY : constant Guiyom.Provider_Identity.Resource_Family_Id :=
    Guiyom.Provider_Identity.make_resource_family_id (FAMILY_HIGH_WORD, 1);
  SURFACE_FAMILY : constant Guiyom.Provider_Identity.Resource_Family_Id :=
    Guiyom.Provider_Identity.make_resource_family_id (FAMILY_HIGH_WORD, 2);
  FONT_FAMILY : constant Guiyom.Provider_Identity.Resource_Family_Id :=
    Guiyom.Provider_Identity.make_resource_family_id (FAMILY_HIGH_WORD, 3);
  TEXT_FAMILY : constant Guiyom.Provider_Identity.Resource_Family_Id :=
    Guiyom.Provider_Identity.make_resource_family_id (FAMILY_HIGH_WORD, 4);
  OTHER_FAMILY : constant Guiyom.Provider_Identity.Resource_Family_Id :=
    Guiyom.Provider_Identity.make_resource_family_id (FAMILY_HIGH_WORD, 5);

  type Trace_Event is
    (Acquire_Graphics,
     Acquire_Font,
     Acquire_Text_Layout,
     Release_Text_Layout,
     Release_Font,
     Release_Graphics);

  type Trace_Event_Array is array (Positive range 1 .. 16) of Trace_Event;

  type Lifecycle_Trace is record
    events : Trace_Event_Array := [others => Acquire_Graphics];
    count  : Natural := 0;
  end record;

  type Trace_Access is access all Lifecycle_Trace;

  procedure record_event
    (target : Trace_Access;
     event  : Trace_Event) is
  begin
    if target = null or else target.count = target.events'last then
      raise Program_Error with "invalid rendering profile test trace";
    end if;

    target.count                := target.count + 1;
    target.events(target.count) := event;
  end record_event;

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

  procedure assert_trace_event
    (reporter : in out Clair.Test.Reporter.Context;
     trace    : Lifecycle_Trace;
     index    : Positive;
     expected : Trace_Event;
     message  : String) is
  begin
    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       Trace_Event'pos (trace.events(index)),
       Trace_Event'pos (expected),
       message);
  end assert_trace_event;

  type Fake_Display is new Guiyom.Display_Provider.Provider with record
    identity      : Guiyom.Provider_Identity.Provider_Id := DISPLAY_ID;
    target_family_id : Guiyom.Provider_Identity.Resource_Family_Id :=
      TARGET_FAMILY;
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
  return Guiyom.Provider_Identity.Provider_Id is
  begin
    return self.identity;
  end get_identity;

  overriding function get_capabilities (self : Fake_Display)
  return Guiyom.Display_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return
      (supports_windowed_targets => True,
       supports_headless_targets => False,
       supports_remote_targets   => False);
  end get_capabilities;

  overriding function get_target_resource_family (self : Fake_Display)
  return Guiyom.Provider_Identity.Resource_Family_Id is
  begin
    return self.target_family_id;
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

  type Fake_Graphics is new Guiyom.Graphics_Provider.Provider and
    Guiyom.Renderer_Factory.Factory with record
    identity             : Guiyom.Provider_Identity.Provider_Id := GRAPHICS_ID;
    accepted_target      : Guiyom.Provider_Identity.Resource_Family_Id :=
      TARGET_FAMILY;
    accepted_text        : Guiyom.Provider_Identity.Resource_Family_Id :=
      TEXT_FAMILY;
    surface_family_id    : Guiyom.Provider_Identity.Resource_Family_Id :=
      SURFACE_FAMILY;
    supports_images      : Boolean := False;
    supports_native_text : Boolean := True;
    supports_glyph_runs  : Boolean := True;
    trace                : Trace_Access;
    acquire_result       : Clair.Status.Code := Clair.Status.OK;
    release_result       : Clair.Status.Code := Clair.Status.OK;
  end record;

  overriding function get_identity (self : Fake_Graphics)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function get_capabilities (self : Fake_Graphics)
  return Guiyom.Graphics_Provider.Capabilities;

  overriding function get_surface_resource_family (self : Fake_Graphics)
  return Guiyom.Provider_Identity.Resource_Family_Id;

  overriding function accepts_target_resource_family
    (self   : Fake_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean;

  overriding function accepts_text_resource_family
    (self   : Fake_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean;

  overriding function create_renderer
    (self     : in out Fake_Graphics;
     width    : Integer;
     height   : Integer;
     renderer : out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code;

  overriding function destroy_renderer
    (self     : in out Fake_Graphics;
     renderer : in out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code;

  overriding function acquire (self : in out Fake_Graphics)
  return Clair.Status.Code;

  overriding function release (self : in out Fake_Graphics)
  return Clair.Status.Code;

  overriding function get_identity (self : Fake_Graphics)
  return Guiyom.Provider_Identity.Provider_Id is
  begin
    return self.identity;
  end get_identity;

  overriding function get_capabilities (self : Fake_Graphics)
  return Guiyom.Graphics_Provider.Capabilities is
  begin
    return
      (supports_shapes                => True,
       supports_images                => self.supports_images,
       supports_native_text_resources => self.supports_native_text,
       supports_portable_glyph_runs   => self.supports_glyph_runs);
  end get_capabilities;

  overriding function get_surface_resource_family (self : Fake_Graphics)
  return Guiyom.Provider_Identity.Resource_Family_Id is
  begin
    return self.surface_family_id;
  end get_surface_resource_family;

  overriding function accepts_target_resource_family
    (self   : Fake_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean is
  begin
    return family = self.accepted_target;
  end accepts_target_resource_family;

  overriding function accepts_text_resource_family
    (self   : Fake_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean is
  begin
    return family = self.accepted_text;
  end accepts_text_resource_family;

  overriding function create_renderer
    (self     : in out Fake_Graphics;
     width    : Integer;
     height   : Integer;
     renderer : out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code
  is
    pragma unreferenced (self, width, height);
  begin
    renderer := null;
    return Clair.Status.INTERNAL_ERROR;
  end create_renderer;

  overriding function destroy_renderer
    (self     : in out Fake_Graphics;
     renderer : in out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code
  is
    pragma unreferenced (self, renderer);
  begin
    return Clair.Status.INVALID_ARGUMENT;
  end destroy_renderer;

  overriding function acquire (self : in out Fake_Graphics)
  return Clair.Status.Code is
  begin
    record_event (self.trace, Acquire_Graphics);
    return self.acquire_result;
  end acquire;

  overriding function release (self : in out Fake_Graphics)
  return Clair.Status.Code is
  begin
    record_event (self.trace, Release_Graphics);
    return self.release_result;
  end release;

  type Fake_Font is new Guiyom.Font_Provider.Provider with record
    identity       : Guiyom.Provider_Identity.Provider_Id := FONT_ID;
    font_family_id : Guiyom.Provider_Identity.Resource_Family_Id :=
      FONT_FAMILY;
    trace          : Trace_Access;
    acquire_result : Clair.Status.Code := Clair.Status.OK;
    release_result : Clair.Status.Code := Clair.Status.OK;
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
  return Guiyom.Provider_Identity.Provider_Id is
  begin
    return self.identity;
  end get_identity;


  overriding function get_font_resource_family (self : Fake_Font)
  return Guiyom.Provider_Identity.Resource_Family_Id is
  begin
    return self.font_family_id;
  end get_font_resource_family;

  overriding function acquire (self : in out Fake_Font)
  return Clair.Status.Code is
  begin
    record_event (self.trace, Acquire_Font);
    return self.acquire_result;
  end acquire;

  overriding function release (self : in out Fake_Font)
  return Clair.Status.Code is
  begin
    record_event (self.trace, Release_Font);
    return self.release_result;
  end release;

  type Fake_Text_Layout is new Guiyom.Text_Layout_Provider.Provider and
    Guiyom.Text_Layout_Factory.Factory with record
    identity       : Guiyom.Provider_Identity.Provider_Id := TEXT_LAYOUT_ID;
    accepted_font  : Guiyom.Provider_Identity.Resource_Family_Id :=
      FONT_FAMILY;
    text_family_id : Guiyom.Provider_Identity.Resource_Family_Id :=
      TEXT_FAMILY;
    resource_kind  : Guiyom.Text_Layout_Provider.Text_Resource_Kind :=
      Guiyom.Text_Layout_Provider.Native_Text_Resource;
    trace          : Trace_Access;
    acquire_result : Clair.Status.Code := Clair.Status.OK;
    release_result : Clair.Status.Code := Clair.Status.OK;
  end record;

  overriding function get_identity (self : Fake_Text_Layout)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function get_capabilities (self : Fake_Text_Layout)
  return Guiyom.Text_Layout_Provider.Capabilities;

  overriding function accepts_font_resource_family
    (self   : Fake_Text_Layout;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean;

  overriding function get_text_resource_family (self : Fake_Text_Layout)
  return Guiyom.Provider_Identity.Resource_Family_Id;

  overriding function get_text_resource_kind (self : Fake_Text_Layout)
  return Guiyom.Text_Layout_Provider.Text_Resource_Kind;

  overriding function get_provider_identity (self : Fake_Text_Layout)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function create_layout
    (self   : in out Fake_Text_Layout;
     layout : out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code;

  overriding function destroy_layout
    (self   : in out Fake_Text_Layout;
     layout : in out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code;

  overriding function acquire (self : in out Fake_Text_Layout)
  return Clair.Status.Code;

  overriding function release (self : in out Fake_Text_Layout)
  return Clair.Status.Code;

  overriding function get_identity (self : Fake_Text_Layout)
  return Guiyom.Provider_Identity.Provider_Id is
  begin
    return self.identity;
  end get_identity;

  overriding function get_capabilities (self : Fake_Text_Layout)
  return Guiyom.Text_Layout_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return
      (supports_bidirectional_text => True,
       supports_range_geometry     => True,
       supports_hit_testing        => True);
  end get_capabilities;

  overriding function accepts_font_resource_family
    (self   : Fake_Text_Layout;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean is
  begin
    return family = self.accepted_font;
  end accepts_font_resource_family;

  overriding function get_text_resource_family (self : Fake_Text_Layout)
  return Guiyom.Provider_Identity.Resource_Family_Id is
  begin
    return self.text_family_id;
  end get_text_resource_family;

  overriding function get_text_resource_kind (self : Fake_Text_Layout)
  return Guiyom.Text_Layout_Provider.Text_Resource_Kind is
  begin
    return self.resource_kind;
  end get_text_resource_kind;

  overriding function get_provider_identity (self : Fake_Text_Layout)
  return Guiyom.Provider_Identity.Provider_Id is
  begin
    return self.identity;
  end get_provider_identity;

  overriding function create_layout
    (self   : in out Fake_Text_Layout;
     layout : out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code
  is
    pragma unreferenced (self);
  begin
    layout := null;
    return Clair.Status.INTERNAL_ERROR;
  end create_layout;

  overriding function destroy_layout
    (self   : in out Fake_Text_Layout;
     layout : in out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code
  is
    pragma unreferenced (self, layout);
  begin
    return Clair.Status.INVALID_ARGUMENT;
  end destroy_layout;

  overriding function acquire (self : in out Fake_Text_Layout)
  return Clair.Status.Code is
  begin
    record_event (self.trace, Acquire_Text_Layout);
    return self.acquire_result;
  end acquire;

  overriding function release (self : in out Fake_Text_Layout)
  return Clair.Status.Code is
  begin
    record_event (self.trace, Release_Text_Layout);
    return self.release_result;
  end release;

  type Fake_Profile is new Guiyom.Rendering_Profile.Profile with record
    identity    : Guiyom.Provider_Identity.Profile_Id := PROFILE_ID;
    graphics    : Guiyom.Graphics_Provider.Provider_Access;
    font        : Guiyom.Font_Provider.Provider_Access;
    text_layout : Guiyom.Text_Layout_Provider.Provider_Access;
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
  return Guiyom.Provider_Identity.Profile_Id is
  begin
    return self.identity;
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
    return self.text_layout;
  end get_text_layout_provider;

  procedure test_compatible_profile_has_no_validation_side_effects
    (reporter : in out Clair.Test.Reporter.Context)
  is
    trace       : aliased Lifecycle_Trace;
    display     : aliased Fake_Display;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;
    profile     : Fake_Profile;
    status : Clair.Status.Code;
  begin
    graphics.trace      := trace'unchecked_access;
    font.trace          := trace'unchecked_access;
    text_layout.trace   := trace'unchecked_access;
    profile.graphics    := graphics'unchecked_access;
    profile.font        := font'unchecked_access;
    profile.text_layout := text_layout'unchecked_access;

    status := Guiyom.Rendering_Profile.validate_compatibility
      (profile, display'unchecked_access);

    assert_status
      (reporter,
       status,
       Clair.Status.OK,
       "A compatible rendering profile must validate.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       trace.count,
       0,
       "Profile validation must not acquire or release providers.");
  end test_compatible_profile_has_no_validation_side_effects;

  procedure test_incompatible_resource_families_are_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    trace       : aliased Lifecycle_Trace;
    display     : aliased Fake_Display;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;
    profile     : Fake_Profile;
    status : Clair.Status.Code;
  begin
    graphics.trace      := trace'unchecked_access;
    font.trace          := trace'unchecked_access;
    text_layout.trace   := trace'unchecked_access;
    profile.graphics    := graphics'unchecked_access;
    profile.font        := font'unchecked_access;
    profile.text_layout := text_layout'unchecked_access;

    graphics.accepted_target := OTHER_FAMILY;
    status                   := Guiyom.Rendering_Profile.validate_compatibility
      (profile, display'unchecked_access);
    assert_status
      (reporter,
       status,
       Clair.Status.INVALID_ARGUMENT,
       "Graphics must reject an incompatible display target family.");

    graphics.accepted_target  := TARGET_FAMILY;
    text_layout.accepted_font := OTHER_FAMILY;
    status                    := Guiyom.Rendering_Profile.validate_compatibility
      (profile, display'unchecked_access);
    assert_status
      (reporter,
       status,
       Clair.Status.INVALID_ARGUMENT,
       "Text layout must reject an incompatible font family.");

    text_layout.accepted_font := FONT_FAMILY;
    graphics.accepted_text    := OTHER_FAMILY;
    status                    := Guiyom.Rendering_Profile.validate_compatibility
      (profile, display'unchecked_access);
    assert_status
      (reporter,
       status,
       Clair.Status.INVALID_ARGUMENT,
       "Graphics must reject an incompatible text resource family.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       trace.count,
       0,
       "Rejected compatibility checks must not change provider lifecycle.");
  end test_incompatible_resource_families_are_rejected;

  procedure test_image_capability_requires_factory_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    trace    : aliased Lifecycle_Trace;
    display  : aliased Fake_Display;
    graphics : aliased Fake_Graphics :=
      (supports_images => True,
       trace => trace'unchecked_access,
       others => <>);
    font     : aliased Fake_Font :=
      (trace => trace'unchecked_access, others => <>);
    text     : aliased Fake_Text_Layout :=
      (trace => trace'unchecked_access, others => <>);
    profile  : aliased constant Fake_Profile :=
      (graphics => graphics'unchecked_access,
       font => font'unchecked_access,
       text_layout => text'unchecked_access,
       others => <>);
  begin
    assert_status
      (reporter,
       Guiyom.Rendering_Profile.validate_compatibility
         (profile, display'unchecked_access),
       Clair.Status.INVALID_ARGUMENT,
       "Image capability requires a provider-bound image resource factory.");
  end test_image_capability_requires_factory_contract;

  procedure test_text_resource_capability_is_required
    (reporter : in out Clair.Test.Reporter.Context)
  is
    trace       : aliased Lifecycle_Trace;
    display     : aliased Fake_Display;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;
    profile     : Fake_Profile;
    status : Clair.Status.Code;
  begin
    graphics.trace      := trace'unchecked_access;
    font.trace          := trace'unchecked_access;
    text_layout.trace   := trace'unchecked_access;
    profile.graphics    := graphics'unchecked_access;
    profile.font        := font'unchecked_access;
    profile.text_layout := text_layout'unchecked_access;

    graphics.supports_native_text := False;
    status                        :=
      Guiyom.Rendering_Profile.validate_compatibility
      (profile, display'unchecked_access);
    assert_status
      (reporter,
       status,
       Clair.Status.INVALID_ARGUMENT,
       "Native text profiles require native text graphics support.");

    text_layout.resource_kind :=
      Guiyom.Text_Layout_Provider.Portable_Glyph_Run;
    graphics.supports_native_text := True;
    graphics.supports_glyph_runs  := False;
    status                        :=
      Guiyom.Rendering_Profile.validate_compatibility
      (profile, display'unchecked_access);
    assert_status
      (reporter,
       status,
       Clair.Status.INVALID_ARGUMENT,
       "Portable glyph profiles require glyph-run graphics support.");
  end test_text_resource_capability_is_required;

  procedure test_acquire_and_release_order
    (reporter : in out Clair.Test.Reporter.Context)
  is
    trace       : aliased Lifecycle_Trace;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;
    profile     : Fake_Profile;
    lease  : Guiyom.Rendering_Profile.Profile_Lease;
    status : Clair.Status.Code;
  begin
    graphics.trace      := trace'unchecked_access;
    font.trace          := trace'unchecked_access;
    text_layout.trace   := trace'unchecked_access;
    profile.graphics    := graphics'unchecked_access;
    profile.font        := font'unchecked_access;
    profile.text_layout := text_layout'unchecked_access;

    status := Guiyom.Rendering_Profile.acquire (profile, lease);
    assert_status
      (reporter,
       status,
       Clair.Status.OK,
       "A valid rendering profile must acquire all component providers.");

    status := Guiyom.Rendering_Profile.release (lease);
    assert_status
      (reporter,
       status,
       Clair.Status.OK,
       "A valid rendering profile must release all component providers.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       trace.count,
       6,
       "Profile lifecycle must emit six ordered provider operations.");
    assert_trace_event
      (reporter, trace, 1, Acquire_Graphics,
       "Graphics must be acquired first.");
    assert_trace_event
      (reporter, trace, 2, Acquire_Font,
       "Font must be acquired second.");
    assert_trace_event
      (reporter, trace, 3, Acquire_Text_Layout,
       "Text layout must be acquired third.");
    assert_trace_event
      (reporter, trace, 4, Release_Text_Layout,
       "Text layout must be released first.");
    assert_trace_event
      (reporter, trace, 5, Release_Font,
       "Font must be released second.");
    assert_trace_event
      (reporter, trace, 6, Release_Graphics,
       "Graphics must be released last.");
  end test_acquire_and_release_order;

  procedure test_acquire_failure_rolls_back_reverse_order
    (reporter : in out Clair.Test.Reporter.Context)
  is
    trace       : aliased Lifecycle_Trace;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;
    profile     : Fake_Profile;
    lease  : Guiyom.Rendering_Profile.Profile_Lease;
    status : Clair.Status.Code;
  begin
    graphics.trace             := trace'unchecked_access;
    font.trace                 := trace'unchecked_access;
    text_layout.trace          := trace'unchecked_access;
    profile.graphics           := graphics'unchecked_access;
    profile.font               := font'unchecked_access;
    profile.text_layout        := text_layout'unchecked_access;
    text_layout.acquire_result := Clair.Status.INVALID_ARGUMENT;

    status := Guiyom.Rendering_Profile.acquire (profile, lease);

    assert_status
      (reporter,
       status,
       Clair.Status.INVALID_ARGUMENT,
       "Profile acquire must return the failing provider status.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       trace.count,
       5,
       "Text-layout acquire failure must roll back two providers.");
    assert_trace_event
      (reporter, trace, 1, Acquire_Graphics,
       "Rollback test must acquire graphics first.");
    assert_trace_event
      (reporter, trace, 2, Acquire_Font,
       "Rollback test must acquire font second.");
    assert_trace_event
      (reporter, trace, 3, Acquire_Text_Layout,
       "Rollback test must attempt text layout third.");
    assert_trace_event
      (reporter, trace, 4, Release_Font,
       "Rollback must release font before graphics.");
    assert_trace_event
      (reporter, trace, 5, Release_Graphics,
       "Rollback must release graphics last.");
  end test_acquire_failure_rolls_back_reverse_order;

  procedure test_rollback_failure_retains_exact_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    trace       : aliased Lifecycle_Trace;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;
    profile     : Fake_Profile;
    lease       : Guiyom.Rendering_Profile.Profile_Lease;
    diagnostics : Guiyom.Rendering_Profile.Cleanup_Diagnostic_Snapshot;
    status      : Clair.Status.Code;
  begin
    graphics.trace      := trace'unchecked_access;
    font.trace          := trace'unchecked_access;
    text_layout.trace   := trace'unchecked_access;
    profile.graphics    := graphics'unchecked_access;
    profile.font        := font'unchecked_access;
    profile.text_layout := text_layout'unchecked_access;

    text_layout.acquire_result := Clair.Status.INTERNAL_ERROR;
    font.release_result        := Clair.Status.INVALID_ARGUMENT;

    status      := Guiyom.Rendering_Profile.acquire (profile, lease);
    diagnostics := Guiyom.Rendering_Profile.get_cleanup_diagnostics (lease);

    assert_status
      (reporter, status, Clair.Status.INTERNAL_ERROR,
       "Profile acquire must preserve the primary provider failure.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Rendering_Profile.is_active (lease) and then
       Guiyom.Rendering_Profile.has_fault (lease),
       True,
       "Failed rollback must retain and quarantine remaining ownership.");
    assert_status
      (reporter, diagnostics.first_failure, Clair.Status.INVALID_ARGUMENT,
       "Rollback diagnostics must retain the first cleanup failure.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diagnostics.failure_count, 1,
       "Rollback diagnostics must count cleanup failures boundedly.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, trace.count, 5,
       "Rollback must continue after a cleanup failure.");
    assert_trace_event
      (reporter, trace, 4, Release_Font,
       "Rollback must attempt the failed font release first.");
    assert_trace_event
      (reporter, trace, 5, Release_Graphics,
       "Rollback must continue with graphics release after font failure.");
  end test_rollback_failure_retains_exact_ownership;

  procedure test_release_uses_exact_acquired_provider_objects
    (reporter : in out Clair.Test.Reporter.Context)
  is
    acquired_trace : aliased Lifecycle_Trace;
    other_trace    : aliased Lifecycle_Trace;
    graphics_a     : aliased Fake_Graphics;
    font_a         : aliased Fake_Font;
    text_layout_a  : aliased Fake_Text_Layout;
    graphics_b     : aliased Fake_Graphics;
    font_b         : aliased Fake_Font;
    text_layout_b  : aliased Fake_Text_Layout;
    profile        : Fake_Profile;
    lease          : Guiyom.Rendering_Profile.Profile_Lease;
    status         : Clair.Status.Code;
  begin
    graphics_a.trace    := acquired_trace'unchecked_access;
    font_a.trace        := acquired_trace'unchecked_access;
    text_layout_a.trace := acquired_trace'unchecked_access;
    graphics_b.trace    := other_trace'unchecked_access;
    font_b.trace        := other_trace'unchecked_access;
    text_layout_b.trace := other_trace'unchecked_access;

    profile.graphics    := graphics_a'unchecked_access;
    profile.font        := font_a'unchecked_access;
    profile.text_layout := text_layout_a'unchecked_access;

    status := Guiyom.Rendering_Profile.acquire (profile, lease);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Profile acquire must bind the initial provider objects.");

    profile.graphics    := graphics_b'unchecked_access;
    profile.font        := font_b'unchecked_access;
    profile.text_layout := text_layout_b'unchecked_access;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       get_graphics_provider (profile) =
         graphics_b'unchecked_access and then
       get_font_provider (profile) =
         font_b'unchecked_access and then
       get_text_layout_provider (profile) =
         text_layout_b'unchecked_access,
       True,
       "Profile getters must now resolve the replacement provider objects.");

    status := Guiyom.Rendering_Profile.release (lease);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Profile release must succeed for the acquired provider objects.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter, acquired_trace.count, 6,
       "Release must target the exact provider objects acquired earlier.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, other_trace.count, 0,
       "A different provider object must not receive the release.");
  end test_release_uses_exact_acquired_provider_objects;

  procedure test_null_identity_is_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    trace       : aliased Lifecycle_Trace;
    display     : aliased Fake_Display;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;
    profile     : Fake_Profile;
    status : Clair.Status.Code;
  begin
    graphics.trace      := trace'unchecked_access;
    font.trace          := trace'unchecked_access;
    text_layout.trace   := trace'unchecked_access;
    profile.graphics    := graphics'unchecked_access;
    profile.font        := font'unchecked_access;
    profile.text_layout := text_layout'unchecked_access;
    graphics.identity   := Guiyom.Provider_Identity.NULL_PROVIDER_ID;

    status := Guiyom.Rendering_Profile.validate_compatibility
      (profile, display'unchecked_access);
    assert_status
      (reporter,
       status,
       Clair.Status.INVALID_ARGUMENT,
       "Compatibility validation must reject null provider identities.");

    graphics.identity := GRAPHICS_ID;
    profile.identity  := Guiyom.Provider_Identity.NULL_PROFILE_ID;
    status            := Guiyom.Rendering_Profile.validate_compatibility
      (profile, display'unchecked_access);
    assert_status
      (reporter,
       status,
       Clair.Status.INVALID_ARGUMENT,
       "Compatibility validation must reject a null profile identity.");
  end test_null_identity_is_rejected;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Rendering profile validates without lifecycle side effects",
       test_compatible_profile_has_no_validation_side_effects'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Rendering profile rejects incompatible resource families",
       test_incompatible_resource_families_are_rejected'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Rendering profile requires matching text capabilities",
       test_text_resource_capability_is_required'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Image capability requires a resource factory contract",
       test_image_capability_requires_factory_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Rendering profile uses deterministic lifecycle order",
       test_acquire_and_release_order'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Rendering profile rolls back failed acquisition",
       test_acquire_failure_rolls_back_reverse_order'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Rendering profile retains failed rollback ownership",
       test_rollback_failure_retains_exact_ownership'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Rendering profile releases exact acquired providers",
       test_release_uses_exact_acquired_provider_objects'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Rendering profile rejects null identities",
       test_null_identity_is_rejected'access);
  end run;

end Tests.Rendering_Profile;

-- ============================================================================
-- tests-provider_contracts.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display_Provider;
with Guiyom.Font_Provider;
with Guiyom.Graphics_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Lifecycle;
with Guiyom.Text_Layout_Provider;

package body Tests.Provider_Contracts is

  use type Guiyom.Provider_Identity.Provider_Id;
  use type Guiyom.Provider_Identity.Resource_Family_Id;
  use type Guiyom.Text_Layout_Provider.Text_Resource_Kind;

  PROVIDER_HIGH_WORD : constant := 16#4755_4959_4F4D_0001#;
  FAMILY_HIGH_WORD   : constant := 16#4755_4959_4F4D_1001#;

  DISPLAY_ID : constant Guiyom.Provider_Identity.Provider_Id
             := Guiyom.Provider_Identity.make_provider_id
                  (PROVIDER_HIGH_WORD, 1);
  GRAPHICS_ID : constant Guiyom.Provider_Identity.Provider_Id
              := Guiyom.Provider_Identity.make_provider_id
                   (PROVIDER_HIGH_WORD, 2);
  FONT_ID : constant Guiyom.Provider_Identity.Provider_Id
          := Guiyom.Provider_Identity.make_provider_id (PROVIDER_HIGH_WORD, 3);
  TEXT_LAYOUT_ID : constant Guiyom.Provider_Identity.Provider_Id
                 := Guiyom.Provider_Identity.make_provider_id
                      (PROVIDER_HIGH_WORD, 4);

  TARGET_FAMILY : constant Guiyom.Provider_Identity.Resource_Family_Id
                := Guiyom.Provider_Identity.make_resource_family_id
                     (FAMILY_HIGH_WORD, 1);
  SURFACE_FAMILY : constant Guiyom.Provider_Identity.Resource_Family_Id
                 := Guiyom.Provider_Identity.make_resource_family_id
                      (FAMILY_HIGH_WORD, 2);
  FONT_FAMILY : constant Guiyom.Provider_Identity.Resource_Family_Id
              := Guiyom.Provider_Identity.make_resource_family_id
                   (FAMILY_HIGH_WORD, 3);
  TEXT_FAMILY : constant Guiyom.Provider_Identity.Resource_Family_Id
              := Guiyom.Provider_Identity.make_resource_family_id
                   (FAMILY_HIGH_WORD, 4);
  OTHER_FAMILY : constant Guiyom.Provider_Identity.Resource_Family_Id
               := Guiyom.Provider_Identity.make_resource_family_id
                    (FAMILY_HIGH_WORD, 5);

  type Lifecycle_Counts is record
    acquire_count : Natural := 0;
    release_count : Natural := 0;
  end record;

  type Fake_Display is new Guiyom.Display_Provider.Provider with record
    lifecycle : Lifecycle_Counts;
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
    return DISPLAY_ID;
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
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return TARGET_FAMILY;
  end get_target_resource_family;

  overriding function acquire (self : in out Fake_Display)
  return Clair.Status.Code is
  begin
    self.lifecycle.acquire_count := self.lifecycle.acquire_count + 1;
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Fake_Display)
  return Clair.Status.Code is
  begin
    self.lifecycle.release_count := self.lifecycle.release_count + 1;
    return Clair.Status.OK;
  end release;

  type Fake_Graphics is new Guiyom.Graphics_Provider.Provider with record
    lifecycle : Lifecycle_Counts;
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
    return (supports_shapes                => True,
            supports_images                => False,
            supports_native_text_resources => True,
            supports_portable_glyph_runs   => False);
  end get_capabilities;

  overriding function get_surface_resource_family (self : Fake_Graphics)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return SURFACE_FAMILY;
  end get_surface_resource_family;

  overriding function accepts_target_resource_family
    (self   : Fake_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    pragma unreferenced (self);
  begin
    return family = TARGET_FAMILY;
  end accepts_target_resource_family;

  overriding function accepts_text_resource_family
    (self   : Fake_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    pragma unreferenced (self);
  begin
    return family = TEXT_FAMILY;
  end accepts_text_resource_family;

  overriding function acquire (self : in out Fake_Graphics)
  return Clair.Status.Code is
  begin
    self.lifecycle.acquire_count := self.lifecycle.acquire_count + 1;
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Fake_Graphics)
  return Clair.Status.Code is
  begin
    self.lifecycle.release_count := self.lifecycle.release_count + 1;
    return Clair.Status.OK;
  end release;

  type Fake_Font is new Guiyom.Font_Provider.Provider with record
    lifecycle : Lifecycle_Counts;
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
    return FONT_FAMILY;
  end get_font_resource_family;

  overriding function acquire (self : in out Fake_Font)
  return Clair.Status.Code is
  begin
    self.lifecycle.acquire_count := self.lifecycle.acquire_count + 1;
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Fake_Font)
  return Clair.Status.Code is
  begin
    self.lifecycle.release_count := self.lifecycle.release_count + 1;
    return Clair.Status.OK;
  end release;

  type Fake_Text_Layout is new Guiyom.Text_Layout_Provider.Provider with record
    lifecycle : Lifecycle_Counts;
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

  overriding function acquire (self : in out Fake_Text_Layout)
  return Clair.Status.Code;

  overriding function release (self : in out Fake_Text_Layout)
  return Clair.Status.Code;

  overriding function get_identity (self : Fake_Text_Layout)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return TEXT_LAYOUT_ID;
  end get_identity;

  overriding function get_capabilities (self : Fake_Text_Layout)
  return Guiyom.Text_Layout_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return (supports_bidirectional_text => True,
            supports_range_geometry     => True,
            supports_hit_testing        => True);
  end get_capabilities;

  overriding function accepts_font_resource_family
    (self   : Fake_Text_Layout;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    pragma unreferenced (self);
  begin
    return family = FONT_FAMILY;
  end accepts_font_resource_family;

  overriding function get_text_resource_family (self : Fake_Text_Layout)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return TEXT_FAMILY;
  end get_text_resource_family;

  overriding function get_text_resource_kind (self : Fake_Text_Layout)
  return Guiyom.Text_Layout_Provider.Text_Resource_Kind
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Text_Layout_Provider.Native_Text_Resource;
  end get_text_resource_kind;

  overriding function acquire (self : in out Fake_Text_Layout)
  return Clair.Status.Code is
  begin
    self.lifecycle.acquire_count := self.lifecycle.acquire_count + 1;
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Fake_Text_Layout)
  return Clair.Status.Code is
  begin
    self.lifecycle.release_count := self.lifecycle.release_count + 1;
    return Clair.Status.OK;
  end release;

  procedure assert_status_ok
    (reporter : in out Clair.Test.Reporter.Context;
     status   : Clair.Status.Code;
     message  : String) is
  begin
    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       Integer(status),
       Integer(Clair.Status.OK),
       message);
  end assert_status_ok;

  procedure test_failed_final_release_retains_usage_reference
    (reporter : in out Clair.Test.Reporter.Context)
  is
    lifecycle : Guiyom.Provider_Lifecycle.Control;
    is_first  : Boolean;
    is_last   : Boolean;
    status    : Clair.Status.Code;
  begin
    lifecycle.begin_acquire (is_first, status);
    assert_status_ok
      (reporter, status,
       "Provider lifecycle first acquire must begin successfully.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, is_first, True,
       "Provider lifecycle must mark the first acquire.");
    lifecycle.complete_acquire (True);

    lifecycle.begin_release (is_last, status);
    assert_status_ok
      (reporter, status,
       "Provider lifecycle final release must begin successfully.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, is_last, True,
       "Provider lifecycle must mark the final release.");

    lifecycle.complete_release (False);

    Clair.Test.Assertions.assert_equal_natural
      (reporter, lifecycle.reference_total, 1,
       "Failed final release must retain the usage reference.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, lifecycle.has_fault, True,
       "Failed final release must quarantine the provider.");
  end test_failed_final_release_retains_usage_reference;

  procedure test_lifecycle_dispatch
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display     : aliased Fake_Display;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;

    display_ref : constant Guiyom.Display_Provider.Provider_Access
                := display'unchecked_access;
    graphics_ref : constant Guiyom.Graphics_Provider.Provider_Access
                 := graphics'unchecked_access;
    font_ref : constant Guiyom.Font_Provider.Provider_Access
             := font'unchecked_access;
    text_layout_ref : constant Guiyom.Text_Layout_Provider.Provider_Access
                    := text_layout'unchecked_access;
  begin
    assert_status_ok
      (reporter,
       Guiyom.Display_Provider.acquire (display_ref.all),
       "Display provider acquire must dispatch successfully.");
    assert_status_ok
      (reporter,
       Guiyom.Graphics_Provider.acquire (graphics_ref.all),
       "Graphics provider acquire must dispatch successfully.");
    assert_status_ok
      (reporter,
       Guiyom.Font_Provider.acquire (font_ref.all),
       "Font provider acquire must dispatch successfully.");
    assert_status_ok
      (reporter,
       Guiyom.Text_Layout_Provider.acquire (text_layout_ref.all),
       "Text-layout provider acquire must dispatch successfully.");

    assert_status_ok
      (reporter,
       Guiyom.Text_Layout_Provider.release (text_layout_ref.all),
       "Text-layout provider release must dispatch successfully.");
    assert_status_ok
      (reporter,
       Guiyom.Font_Provider.release (font_ref.all),
       "Font provider release must dispatch successfully.");
    assert_status_ok
      (reporter,
       Guiyom.Graphics_Provider.release (graphics_ref.all),
       "Graphics provider release must dispatch successfully.");
    assert_status_ok
      (reporter,
       Guiyom.Display_Provider.release (display_ref.all),
       "Display provider release must dispatch successfully.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       display.lifecycle = (acquire_count => 1, release_count => 1) and then
       graphics.lifecycle = (acquire_count => 1, release_count => 1) and then
       font.lifecycle = (acquire_count => 1, release_count => 1) and then
       text_layout.lifecycle = (acquire_count => 1, release_count => 1),
       True,
       "Each provider contract must preserve explicit lifecycle accounting.");
  end test_lifecycle_dispatch;

  procedure test_identity_and_capability_dispatch
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display     : aliased Fake_Display;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;

    display_ref : constant Guiyom.Display_Provider.Provider_Access
                := display'unchecked_access;
    graphics_ref : constant Guiyom.Graphics_Provider.Provider_Access
                 := graphics'unchecked_access;
    font_ref : constant Guiyom.Font_Provider.Provider_Access
             := font'unchecked_access;
    text_layout_ref : constant Guiyom.Text_Layout_Provider.Provider_Access
                    := text_layout'unchecked_access;

    display_caps : constant Guiyom.Display_Provider.Capabilities
                 := Guiyom.Display_Provider.get_capabilities (display_ref.all);
    graphics_caps : constant Guiyom.Graphics_Provider.Capabilities
                  := Guiyom.Graphics_Provider.get_capabilities
                       (graphics_ref.all);
    text_caps : constant Guiyom.Text_Layout_Provider.Capabilities
              := Guiyom.Text_Layout_Provider.get_capabilities
                   (text_layout_ref.all);
  begin
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display_Provider.get_identity
         (display_ref.all) = DISPLAY_ID and then
       Guiyom.Graphics_Provider.get_identity
         (graphics_ref.all) = GRAPHICS_ID and then
       Guiyom.Font_Provider.get_identity (font_ref.all) = FONT_ID and then
       Guiyom.Text_Layout_Provider.get_identity
         (text_layout_ref.all) = TEXT_LAYOUT_ID,
       True,
       "Provider identities must dispatch without concrete backend types.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       display_caps.supports_windowed_targets and then
       display_caps.supports_headless_targets and then
       not display_caps.supports_remote_targets and then
       graphics_caps.supports_shapes and then
       not graphics_caps.supports_images and then
       graphics_caps.supports_native_text_resources and then
       not graphics_caps.supports_portable_glyph_runs and then
       text_caps.supports_bidirectional_text and then
       text_caps.supports_range_geometry and then
       text_caps.supports_hit_testing,
       True,
       "Capability-bearing providers must retain role-specific value " &
       "contracts.");
  end test_identity_and_capability_dispatch;

  procedure test_resource_family_compatibility
    (reporter : in out Clair.Test.Reporter.Context)
  is
    display     : aliased Fake_Display;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;

    display_ref : constant Guiyom.Display_Provider.Provider_Access
                := display'unchecked_access;
    graphics_ref : constant Guiyom.Graphics_Provider.Provider_Access
                 := graphics'unchecked_access;
    font_ref : constant Guiyom.Font_Provider.Provider_Access
             := font'unchecked_access;
    text_layout_ref : constant Guiyom.Text_Layout_Provider.Provider_Access
                    := text_layout'unchecked_access;

    target_family : constant Guiyom.Provider_Identity.Resource_Family_Id
                  := Guiyom.Display_Provider.get_target_resource_family
                       (display_ref.all);
    font_family : constant Guiyom.Provider_Identity.Resource_Family_Id
                := Guiyom.Font_Provider.get_font_resource_family (font_ref.all);
    text_family : constant Guiyom.Provider_Identity.Resource_Family_Id
                := Guiyom.Text_Layout_Provider.get_text_resource_family
                     (text_layout_ref.all);
  begin
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Graphics_Provider.get_surface_resource_family
         (graphics_ref.all) = SURFACE_FAMILY and then
       Guiyom.Graphics_Provider.accepts_target_resource_family
         (graphics_ref.all, target_family) and then
       not Guiyom.Graphics_Provider.accepts_target_resource_family
         (graphics_ref.all, OTHER_FAMILY) and then
       Guiyom.Text_Layout_Provider.accepts_font_resource_family
         (text_layout_ref.all, font_family) and then
       not Guiyom.Text_Layout_Provider.accepts_font_resource_family
         (text_layout_ref.all, OTHER_FAMILY) and then
       Guiyom.Graphics_Provider.accepts_text_resource_family
         (graphics_ref.all, text_family) and then
       not Guiyom.Graphics_Provider.accepts_text_resource_family
         (graphics_ref.all, OTHER_FAMILY),
       True,
       "Resource-family compatibility must reject mismatched providers.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Text_Layout_Provider.get_text_resource_kind
         (text_layout_ref.all) =
           Guiyom.Text_Layout_Provider.Native_Text_Resource,
       True,
       "Text-layout providers must identify native or portable output.");
  end test_resource_family_compatibility;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Provider failed final release retains ownership",
       test_failed_final_release_retains_usage_reference'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Provider contracts dispatch explicit lifecycle operations",
       test_lifecycle_dispatch'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Provider contracts expose role-specific capabilities",
       test_identity_and_capability_dispatch'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Provider contracts expose resource-family compatibility",
       test_resource_family_compatibility'access);
  end run;

end Tests.Provider_Contracts;

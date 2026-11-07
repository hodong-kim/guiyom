-- ============================================================================
-- tests-runtime_lifecycle.adb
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
with Guiyom.Runtime;
with Guiyom.Runtime.Tester;
with Guiyom.Runtime.Raster_Budget;
with Guiyom.Raster_Allocation;
with Guiyom.Text_Layout_Provider;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout_Factory;

package body Tests.Runtime_Lifecycle is

  use type Guiyom.Raster_Allocation.Reservation_Attempt_Result;

  use type Clair.Status.Code;
  use type Guiyom.Display_Provider.Provider_Access;
  use type Guiyom.Font_Provider.Provider_Access;
  use type Guiyom.Graphics_Provider.Provider_Access;
  use type Guiyom.Rendering_Profile.Profile_Access;
  use type Guiyom.Text_Layout_Provider.Provider_Access;
  use type Guiyom.Runtime.Generation;
  use type Guiyom.Runtime.State;
  use type Guiyom.Raster_Allocation.Budget_Epoch;
  use type Guiyom.Raster_Allocation_Byte_Count;

  -- Deliberate library-elaboration regression, not process-wide GUI authority.
  -- These remain uninitialized/inactive and own no Providers, Session or work.
  -- Default owners remain passive; first explicit setup acquires native controls.
  package Elaboration_Probe is
    runtime : Guiyom.Runtime.Context;
    budget  : Guiyom.Raster_Allocation.Budget_Control;
  end Elaboration_Probe;

  procedure test_library_elaboration_native_storage
    (reporter : in out Clair.Test.Reporter.Context)
  is
    budget : constant Guiyom.Raster_Allocation.Budget_Snapshot :=
      Guiyom.Raster_Allocation.snapshot (Elaboration_Probe.budget);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Runtime.get_state (Elaboration_Probe.runtime) =
         Guiyom.Runtime.Uninitialized,
       "Library-level Runtime storage must remain unprepared.");
    Clair.Test.Assertions.assert_true
      (reporter, not budget.active,
       "Library-level Budget storage must remain inactive and unprepared.");
  end test_library_elaboration_native_storage;

  PROVIDER_HIGH_WORD : constant := 16#4755_4959_4F4D_5001#;
  PROFILE_HIGH_WORD  : constant := 16#4755_4959_4F4D_6001#;
  FAMILY_HIGH_WORD   : constant := 16#4755_4959_4F4D_7001#;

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

  TARGET_FAMILY_ID : constant Guiyom.Provider_Identity.Resource_Family_Id :=
    Guiyom.Provider_Identity.make_resource_family_id (FAMILY_HIGH_WORD, 1);
  SURFACE_FAMILY_ID : constant Guiyom.Provider_Identity.Resource_Family_Id :=
    Guiyom.Provider_Identity.make_resource_family_id (FAMILY_HIGH_WORD, 2);
  FONT_FAMILY_ID : constant Guiyom.Provider_Identity.Resource_Family_Id :=
    Guiyom.Provider_Identity.make_resource_family_id (FAMILY_HIGH_WORD, 3);
  TEXT_FAMILY_ID : constant Guiyom.Provider_Identity.Resource_Family_Id :=
    Guiyom.Provider_Identity.make_resource_family_id (FAMILY_HIGH_WORD, 4);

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

  type Fake_Display is new Guiyom.Display_Provider.Provider with record
    identity_id    : Guiyom.Provider_Identity.Provider_Id := DISPLAY_ID;
    target_family_value : Guiyom.Provider_Identity.Resource_Family_Id :=
      TARGET_FAMILY_ID;
    acquire_status : Clair.Status.Code := Clair.Status.OK;
    release_status : Clair.Status.Code := Clair.Status.OK;
    acquire_count  : Natural := 0;
    release_count  : Natural := 0;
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
    return self.identity_id;
  end get_identity;

  overriding function get_capabilities (self : Fake_Display)
  return Guiyom.Display_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return (supports_windowed_targets => True,
            supports_headless_targets => False,
            supports_remote_targets   => False);
  end get_capabilities;

  overriding function get_target_resource_family (self : Fake_Display)
  return Guiyom.Provider_Identity.Resource_Family_Id is
  begin
    return self.target_family_value;
  end get_target_resource_family;

  overriding function acquire (self : in out Fake_Display)
  return Clair.Status.Code is
  begin
    self.acquire_count := self.acquire_count + 1;
    return self.acquire_status;
  end acquire;

  overriding function release (self : in out Fake_Display)
  return Clair.Status.Code is
  begin
    self.release_count := self.release_count + 1;
    return self.release_status;
  end release;

  type Fake_Graphics is new Guiyom.Graphics_Provider.Provider and
    Guiyom.Renderer_Factory.Factory with record
    identity_id      : Guiyom.Provider_Identity.Provider_Id := GRAPHICS_ID;
    accepts_target   : Boolean := True;
    accepts_text     : Boolean := True;
    acquire_status   : Clair.Status.Code := Clair.Status.OK;
    release_status   : Clair.Status.Code := Clair.Status.OK;
    acquire_count    : Natural := 0;
    release_count    : Natural := 0;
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
    return self.identity_id;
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
    return SURFACE_FAMILY_ID;
  end get_surface_resource_family;

  overriding function accepts_target_resource_family
    (self   : Fake_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    use type Guiyom.Provider_Identity.Resource_Family_Id;
  begin
    return self.accepts_target and then family = TARGET_FAMILY_ID;
  end accepts_target_resource_family;

  overriding function accepts_text_resource_family
    (self   : Fake_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    use type Guiyom.Provider_Identity.Resource_Family_Id;
  begin
    return self.accepts_text and then family = TEXT_FAMILY_ID;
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
    self.acquire_count := self.acquire_count + 1;
    return self.acquire_status;
  end acquire;

  overriding function release (self : in out Fake_Graphics)
  return Clair.Status.Code is
  begin
    self.release_count := self.release_count + 1;
    return self.release_status;
  end release;

  type Fake_Font is new Guiyom.Font_Provider.Provider with record
    identity_id    : Guiyom.Provider_Identity.Provider_Id := FONT_ID;
    acquire_status : Clair.Status.Code := Clair.Status.OK;
    release_status : Clair.Status.Code := Clair.Status.OK;
    acquire_count  : Natural := 0;
    release_count  : Natural := 0;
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
    return self.identity_id;
  end get_identity;


  overriding function get_font_resource_family (self : Fake_Font)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return FONT_FAMILY_ID;
  end get_font_resource_family;

  overriding function acquire (self : in out Fake_Font)
  return Clair.Status.Code is
  begin
    self.acquire_count := self.acquire_count + 1;
    return self.acquire_status;
  end acquire;

  overriding function release (self : in out Fake_Font)
  return Clair.Status.Code is
  begin
    self.release_count := self.release_count + 1;
    return self.release_status;
  end release;

  type Fake_Text_Layout is new Guiyom.Text_Layout_Provider.Provider and
    Guiyom.Text_Layout_Factory.Factory with record
    identity_id    : Guiyom.Provider_Identity.Provider_Id := TEXT_LAYOUT_ID;
    accepts_font   : Boolean := True;
    acquire_status : Clair.Status.Code := Clair.Status.OK;
    release_status : Clair.Status.Code := Clair.Status.OK;
    acquire_count  : Natural := 0;
    release_count  : Natural := 0;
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
    return self.identity_id;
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
    use type Guiyom.Provider_Identity.Resource_Family_Id;
  begin
    return self.accepts_font and then family = FONT_FAMILY_ID;
  end accepts_font_resource_family;

  overriding function get_text_resource_family (self : Fake_Text_Layout)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return TEXT_FAMILY_ID;
  end get_text_resource_family;

  overriding function get_text_resource_kind (self : Fake_Text_Layout)
  return Guiyom.Text_Layout_Provider.Text_Resource_Kind
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Text_Layout_Provider.Native_Text_Resource;
  end get_text_resource_kind;

  overriding function get_provider_identity (self : Fake_Text_Layout)
  return Guiyom.Provider_Identity.Provider_Id is
  begin
    return self.identity_id;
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
    self.acquire_count := self.acquire_count + 1;
    return self.acquire_status;
  end acquire;

  overriding function release (self : in out Fake_Text_Layout)
  return Clair.Status.Code is
  begin
    self.release_count := self.release_count + 1;
    return self.release_status;
  end release;

  type Fake_Profile is new Guiyom.Rendering_Profile.Profile with record
    identity_id : Guiyom.Provider_Identity.Profile_Id := PROFILE_ID;
    graphics_ref : Guiyom.Graphics_Provider.Provider_Access := null;
    font_ref : Guiyom.Font_Provider.Provider_Access := null;
    text_layout_ref : Guiyom.Text_Layout_Provider.Provider_Access := null;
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
    return self.identity_id;
  end get_identity;

  overriding function get_graphics_provider (self : Fake_Profile)
  return Guiyom.Graphics_Provider.Provider_Access is
  begin
    return self.graphics_ref;
  end get_graphics_provider;

  overriding function get_font_provider (self : Fake_Profile)
  return Guiyom.Font_Provider.Provider_Access is
  begin
    return self.font_ref;
  end get_font_provider;

  overriding function get_text_layout_provider (self : Fake_Profile)
  return Guiyom.Text_Layout_Provider.Provider_Access is
  begin
    return self.text_layout_ref;
  end get_text_layout_provider;

  procedure bind_profile
    (profile     : in out Fake_Profile;
     graphics    : aliased in out Fake_Graphics;
     font        : aliased in out Fake_Font;
     text_layout : aliased in out Fake_Text_Layout) is
  begin
    profile.graphics_ref    := graphics'unchecked_access;
    profile.font_ref        := font'unchecked_access;
    profile.text_layout_ref := text_layout'unchecked_access;
  end bind_profile;

  procedure finish_runtime (runtime : aliased in out Guiyom.Runtime.Context)
  is
    status : Clair.Status.Code;
  begin
    if Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Ready then
      status := Guiyom.Runtime.shutdown (runtime);
      if status /= Clair.Status.OK then
        raise Program_Error with "runtime shutdown cleanup failed";
      end if;
    end if;

    if Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Closing and then
       Guiyom.Runtime.get_active_session_count (runtime) = 0
    then
      status := Guiyom.Runtime.finalize (runtime);
      if status /= Clair.Status.OK then
        raise Program_Error with "runtime finalization cleanup failed";
      end if;
    end if;
  end finish_runtime;

  procedure test_unprepared_runtime_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Runtime.Configuration;
    use type Guiyom.Runtime.Cleanup_Diagnostic_Snapshot;
    use type Guiyom.Raster_Allocation.Budget_Snapshot;
    runtime : aliased Guiyom.Runtime.Context;
    lease : Guiyom.Runtime.Session_Lease;
    display : aliased Fake_Display;
    profile : aliased Fake_Profile;
    rejected : Boolean := False;
    procedure check_defaults is
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Uninitialized and then
         Guiyom.Runtime.get_generation (runtime) = Guiyom.Runtime.NULL_GENERATION and then
         Guiyom.Runtime.get_active_session_count (runtime) = 0 and then
         Guiyom.Runtime.get_configuration (runtime) = Guiyom.Runtime.DEFAULT_CONFIGURATION and then
         Guiyom.Runtime.get_display_provider (runtime) = null and then
         Guiyom.Runtime.get_rendering_profile (runtime) = null and then
         Guiyom.Runtime.get_graphics_provider (runtime) = null and then
         Guiyom.Runtime.get_font_provider (runtime) = null and then
         Guiyom.Runtime.get_text_layout_provider (runtime) = null and then
         not Guiyom.Runtime.has_fault (runtime) and then
         Guiyom.Runtime.get_cleanup_diagnostics (runtime) =
           Guiyom.Runtime.Cleanup_Diagnostic_Snapshot'(others => <>) and then
         Guiyom.Runtime.Tester.raster_budget_snapshot (runtime) =
           Guiyom.Raster_Allocation.Budget_Snapshot'(others => <>),
         "Unprepared Runtime exposes the complete empty snapshot.");
    end check_defaults;
  begin
    check_defaults;
    assert_status (reporter, Guiyom.Runtime.shutdown (runtime),
      Clair.Status.INVALID_STATE, "Unprepared shutdown rejects.");
    assert_status (reporter, Guiyom.Runtime.finalize (runtime),
      Clair.Status.INVALID_STATE, "Unprepared finalize rejects.");
    assert_status (reporter, Guiyom.Runtime.acquire_session_lease (runtime, lease),
      Clair.Status.INVALID_STATE, "Unprepared lease acquisition rejects.");
    assert_status (reporter, Guiyom.Runtime.release_session_lease (runtime, lease),
      Clair.Status.CONTRACT_VIOLATION, "Unowned lease release rejects.");
    Guiyom.Runtime.Tester.set_generation (lease, 1);
    assert_status (reporter, Guiyom.Runtime.acquire_session_lease (runtime, lease),
      Clair.Status.CONTRACT_VIOLATION, "Malformed lease precedes empty Runtime state.");
    assert_status (reporter, Guiyom.Runtime.release_session_lease (runtime, lease),
      Clair.Status.CONTRACT_VIOLATION, "Malformed lease release rejects.");
    Guiyom.Runtime.Tester.set_generation (lease, 0);
    assert_status (reporter, Guiyom.Runtime.initialize
      (runtime, null, profile'unchecked_access),
      Clair.Status.INVALID_ARGUMENT, "Null Display precedes storage preparation.");
    assert_status (reporter, Guiyom.Runtime.initialize
      (runtime, display'unchecked_access, null),
      Clair.Status.INVALID_ARGUMENT, "Null Profile precedes storage preparation.");
    assert_status (reporter, Guiyom.Runtime.initialize
      (runtime, display'unchecked_access, profile'unchecked_access,
       (raster_allocation_byte_budget => 0)),
      Clair.Status.INVALID_ARGUMENT, "Zero budget precedes storage preparation.");
    begin
      declare
        borrowed : constant Guiyom.Raster_Allocation.Budget_Access :=
          Guiyom.Runtime.Raster_Budget.borrow (runtime, lease);
        pragma Unreferenced (borrowed);
      begin
        null;
      end;
    exception
      when Program_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected and then display.acquire_count = 0,
       "Invalid budget borrow and rejected initialization publish no ownership.");
    check_defaults;
  end test_unprepared_runtime_contract;


  procedure test_raster_budget_configuration_is_generation_owned
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime     : aliased Guiyom.Runtime.Context;
    display     : aliased Fake_Display;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;
    profile     : aliased Fake_Profile;
    first       : constant Guiyom.Runtime.Configuration :=
      (raster_allocation_byte_budget => 67_108_864);
    second      : constant Guiyom.Runtime.Configuration :=
      (raster_allocation_byte_budget => 134_217_728);
    invalid     : constant Guiyom.Runtime.Configuration :=
      (raster_allocation_byte_budget => 0);
    observed    : Guiyom.Runtime.Configuration;
    budget      : Guiyom.Raster_Allocation.Budget_Snapshot;
    first_epoch : Guiyom.Raster_Allocation.Budget_Epoch :=
      Guiyom.Raster_Allocation.NULL_BUDGET_EPOCH;
  begin
    bind_profile (profile, graphics, font, text_layout);

    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime,
          display'unchecked_access,
          profile'unchecked_access,
          invalid),
       Clair.Status.INVALID_ARGUMENT,
       "A zero raster budget must be rejected before Runtime acquisition.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Uninitialized and then
       Guiyom.Runtime.get_generation (runtime) =
         Guiyom.Runtime.NULL_GENERATION and then
       display.acquire_count = 0 and then graphics.acquire_count = 0 and then
       font.acquire_count = 0 and then text_layout.acquire_count = 0,
       "Invalid Runtime configuration must not mutate generation or providers.");

    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime,
          display'unchecked_access,
          profile'unchecked_access,
          first),
       Clair.Status.OK,
       "A positive raster budget must initialize one Runtime generation.");
    observed := Guiyom.Runtime.get_configuration (runtime);
    budget := Guiyom.Runtime.Tester.raster_budget_snapshot (runtime);
    first_epoch := budget.epoch;
    Clair.Test.Assertions.assert_true
      (reporter,
       observed.raster_allocation_byte_budget =
         first.raster_allocation_byte_budget and then
       budget.active and then
       budget.capacity_bytes = first.raster_allocation_byte_budget and then
       budget.reserved_bytes = 0 and then
       budget.epoch /= Guiyom.Raster_Allocation.NULL_BUDGET_EPOCH,
       "Ready Runtime must own the exact active generation raster budget.");

    finish_runtime (runtime);
    observed := Guiyom.Runtime.get_configuration (runtime);
    budget := Guiyom.Runtime.Tester.raster_budget_snapshot (runtime);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Uninitialized and then
       observed.raster_allocation_byte_budget =
         Guiyom.DEFAULT_RASTER_ALLOCATION_BYTE_BUDGET and then
       not budget.active and then budget.reserved_bytes = 0,
       "Successful finalization must retire the generation raster budget.");

    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime,
          display'unchecked_access,
          profile'unchecked_access,
          second),
       Clair.Status.OK,
       "A later Runtime generation may select a different raster budget.");
    observed := Guiyom.Runtime.get_configuration (runtime);
    budget := Guiyom.Runtime.Tester.raster_budget_snapshot (runtime);
    Clair.Test.Assertions.assert_true
      (reporter,
       observed.raster_allocation_byte_budget =
         second.raster_allocation_byte_budget and then
       budget.active and then
       budget.capacity_bytes = second.raster_allocation_byte_budget and then
       budget.epoch > first_epoch,
       "Runtime budget activation must be generation-local and monotonically fenced.");

    finish_runtime (runtime);
  exception
    when others =>
      finish_runtime (runtime);
      raise;
  end test_raster_budget_configuration_is_generation_owned;

  procedure test_live_raster_reservation_quarantines_finalize
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime     : aliased Guiyom.Runtime.Context;
    display     : aliased Fake_Display;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;
    profile     : aliased Fake_Profile;
    lease       : Guiyom.Runtime.Session_Lease;
    reservation : Guiyom.Raster_Allocation.Reservation;
    waiter      : aliased Guiyom.Raster_Allocation.Waiter;
    budget      : Guiyom.Raster_Allocation.Budget_Access;
    diagnostics : Guiyom.Runtime.Cleanup_Diagnostic_Snapshot;
    status      : Clair.Status.Code;
    reserve_result : Guiyom.Raster_Allocation.Reservation_Attempt_Result;
  begin
    bind_profile (profile, graphics, font, text_layout);

    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime,
          display'unchecked_access,
          profile'unchecked_access,
          (raster_allocation_byte_budget => 1_024)),
       Clair.Status.OK,
       "Raster quarantine fixture must initialize Runtime.");

    assert_status
      (reporter,
       Guiyom.Runtime.acquire_session_lease (runtime, lease),
       Clair.Status.OK,
       "Raster quarantine fixture must acquire one Session lease.");

    budget := Guiyom.Runtime.Raster_Budget.borrow (runtime, lease);
    reserve_result := Guiyom.Raster_Allocation.try_reserve
      (budget, 512, reservation, waiter'unchecked_access);
    if reserve_result /= Guiyom.Raster_Allocation.Reservation_Acquired then
      raise Program_Error with
        "Raster quarantine fixture reservation unexpectedly rejected";
    end if;

    assert_status
      (reporter,
       Guiyom.Runtime.release_session_lease (runtime, lease),
       Clair.Status.OK,
       "Raster quarantine fixture must release the Session lease.");
    assert_status
      (reporter,
       Guiyom.Runtime.shutdown (runtime),
       Clair.Status.OK,
       "Raster quarantine fixture must enter Closing.");

    status := Guiyom.Runtime.finalize (runtime);
    diagnostics := Guiyom.Runtime.get_cleanup_diagnostics (runtime);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Clair.Status.CONTRACT_VIOLATION and then
       Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Closing and then
       Guiyom.Runtime.has_fault (runtime) and then
       diagnostics.raster_budget_failure =
         Clair.Status.CONTRACT_VIOLATION and then
       display.release_count = 0 and then
       graphics.release_count = 0 and then
       font.release_count = 0 and then
       text_layout.release_count = 0,
       "Live raster bytes must terminally quarantine Runtime before provider release.");

    Guiyom.Raster_Allocation.release (reservation);
  exception
    when others =>
      if Guiyom.Raster_Allocation.is_active (reservation) then
        Guiyom.Raster_Allocation.release (reservation);
      end if;
      raise;
  end test_live_raster_reservation_quarantines_finalize;

  procedure test_lifecycle_and_generation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime     : aliased Guiyom.Runtime.Context;
    display     : aliased Fake_Display;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;
    profile     : aliased Fake_Profile;
    lease       : Guiyom.Runtime.Session_Lease;
    generation_1 : Guiyom.Runtime.Generation;
    generation_2 : Guiyom.Runtime.Generation;
  begin
    bind_profile (profile, graphics, font, text_layout);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Runtime.get_state (runtime) =
         Guiyom.Runtime.Uninitialized and then
       Guiyom.Runtime.get_generation (runtime) =
         Guiyom.Runtime.NULL_GENERATION,
       True,
       "A default Runtime must be uninitialized with a null generation.");

    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime, display'unchecked_access, profile'unchecked_access),
       Clair.Status.OK,
       "Runtime initialization must acquire a compatible provider set.");

    generation_1 := Guiyom.Runtime.get_generation (runtime);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Ready and then
       generation_1 /= Guiyom.Runtime.NULL_GENERATION and then
       Guiyom.Runtime.get_display_provider (runtime) =
         display'unchecked_access and then
       Guiyom.Runtime.get_rendering_profile (runtime) =
         profile'unchecked_access,
       True,
       "Runtime initialization must publish providers and a generation.");

    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime, display'unchecked_access, profile'unchecked_access),
       Clair.Status.INVALID_STATE,
       "A Ready Runtime must reject repeated initialization.");

    assert_status
      (reporter,
       Guiyom.Runtime.finalize (runtime),
       Clair.Status.INVALID_STATE,
       "Runtime finalization must require the Closing state.");

    assert_status
      (reporter,
       Guiyom.Runtime.acquire_session_lease (runtime, lease),
       Clair.Status.OK,
       "A Ready Runtime must issue a Session lease.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Runtime.is_active (lease) and then
       Guiyom.Runtime.get_generation (lease) = generation_1 and then
       Guiyom.Runtime.get_active_session_count (runtime) = 1,
       True,
       "A Session lease must capture the current Runtime generation.");

    assert_status
      (reporter,
       Guiyom.Runtime.acquire_session_lease (runtime, lease),
       Clair.Status.CONTRACT_VIOLATION,
       "An active Session lease must not be acquired twice.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Runtime.get_active_session_count (runtime),
       1,
       "Duplicate lease acquisition must not change Session accounting.");

    assert_status
      (reporter,
       Guiyom.Runtime.shutdown (runtime),
       Clair.Status.OK,
       "Runtime shutdown must enter Closing without stopping Sessions.");

    declare
      blocked_lease : Guiyom.Runtime.Session_Lease;
    begin
      assert_status
        (reporter,
         Guiyom.Runtime.acquire_session_lease (runtime, blocked_lease),
         Clair.Status.INVALID_STATE,
         "A Closing Runtime must reject new Session leases.");
    end;

    assert_status
      (reporter,
       Guiyom.Runtime.finalize (runtime),
       Clair.Status.INVALID_STATE,
       "Runtime finalization must reject active Session leases.");

    assert_status
      (reporter,
       Guiyom.Runtime.release_session_lease (runtime, lease),
       Clair.Status.OK,
       "The owning Runtime must release an active Session lease.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Closing,
       True,
       "The last Session release must not finalize the Runtime.");

    assert_status
      (reporter,
       Guiyom.Runtime.finalize (runtime),
       Clair.Status.OK,
       "A Closing Runtime without leases must finalize.");

    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime, display'unchecked_access, profile'unchecked_access),
       Clair.Status.OK,
       "A finalized Runtime must support explicit reinitialization.");

    generation_2 := Guiyom.Runtime.get_generation (runtime);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       generation_2 > generation_1,
       True,
       "Runtime reinitialization must publish a newer generation.");

    assert_status
      (reporter,
       Guiyom.Runtime.shutdown (runtime),
       Clair.Status.OK,
       "Reinitialized Runtime shutdown must succeed.");
    assert_status
      (reporter,
       Guiyom.Runtime.finalize (runtime),
       Clair.Status.OK,
       "Reinitialized Runtime finalization must succeed.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       display.acquire_count = 2 and then display.release_count = 2 and then
       graphics.acquire_count = 2 and then graphics.release_count = 2 and then
       font.acquire_count = 2 and then font.release_count = 2 and then
       text_layout.acquire_count = 2 and then
       text_layout.release_count = 2,
       True,
       "Each Runtime generation must own one provider acquisition reference.");
  exception
    when others =>
      if Guiyom.Runtime.is_active (lease) then
        declare
          status : constant Clair.Status.Code :=
            Guiyom.Runtime.release_session_lease (runtime, lease);
          pragma unreferenced (status);
        begin
          null;
        end;
      end if;
      finish_runtime (runtime);
      raise;
  end test_lifecycle_and_generation;

  procedure test_session_lease_capacity_is_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime     : aliased Guiyom.Runtime.Context;
    display     : aliased Fake_Display;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;
    profile     : aliased Fake_Profile;
    type Lease_Array is array
      (Positive range 1 .. Guiyom.MAX_RUNTIME_SESSIONS)
      of Guiyom.Runtime.Session_Lease;
    leases : Lease_Array;
    overflow_lease : Guiyom.Runtime.Session_Lease;
    status : Clair.Status.Code;
  begin
    bind_profile (profile, graphics, font, text_layout);
    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime, display'unchecked_access, profile'unchecked_access),
       Clair.Status.OK,
       "Runtime Session-capacity fixture must initialize.");

    for index in leases'range loop
      status := Guiyom.Runtime.acquire_session_lease (runtime, leases(index));
      if status /= Clair.Status.OK then
        raise Program_Error with
          "Runtime rejected a Session lease below its fixed capacity";
      end if;
    end loop;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Runtime.get_active_session_count (runtime),
       Guiyom.MAX_RUNTIME_SESSIONS,
       "Runtime must admit exactly its fixed active Session capacity.");

    assert_status
      (reporter,
       Guiyom.Runtime.acquire_session_lease (runtime, overflow_lease),
       Clair.Status.RANGE_ERROR,
       "Runtime must reject a Session lease beyond its fixed capacity.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Runtime.get_active_session_count (runtime),
       Guiyom.MAX_RUNTIME_SESSIONS,
       "Rejected Session admission must not change Runtime accounting.");

    for index in reverse leases'range loop
      status := Guiyom.Runtime.release_session_lease (runtime, leases(index));
      if status /= Clair.Status.OK then
        raise Program_Error with
          "Runtime failed to release a bounded Session lease";
      end if;
    end loop;

    assert_status
      (reporter, Guiyom.Runtime.shutdown (runtime), Clair.Status.OK,
       "Bounded Session fixture shutdown must succeed.");
    assert_status
      (reporter, Guiyom.Runtime.finalize (runtime), Clair.Status.OK,
       "Bounded Session fixture finalization must succeed.");
  end test_session_lease_capacity_is_bounded;

  procedure test_invalid_lease_releases_preserve_accounting
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime_a   : aliased Guiyom.Runtime.Context;
    runtime_b   : aliased Guiyom.Runtime.Context;
    display_a   : aliased Fake_Display;
    display_b   : aliased Fake_Display;
    graphics_a  : aliased Fake_Graphics;
    graphics_b  : aliased Fake_Graphics;
    font_a      : aliased Fake_Font;
    font_b      : aliased Fake_Font;
    text_a      : aliased Fake_Text_Layout;
    text_b      : aliased Fake_Text_Layout;
    profile_a   : aliased Fake_Profile;
    profile_b   : aliased Fake_Profile;
    lease       : Guiyom.Runtime.Session_Lease;
    generation  : Guiyom.Runtime.Generation;
  begin
    bind_profile (profile_a, graphics_a, font_a, text_a);
    bind_profile (profile_b, graphics_b, font_b, text_b);

    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime_a, display_a'unchecked_access, profile_a'unchecked_access),
       Clair.Status.OK,
       "First Runtime initialization must succeed.");
    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime_b, display_b'unchecked_access, profile_b'unchecked_access),
       Clair.Status.OK,
       "Second Runtime initialization must succeed.");
    assert_status
      (reporter,
       Guiyom.Runtime.acquire_session_lease (runtime_a, lease),
       Clair.Status.OK,
       "First Runtime must issue the test lease.");

    generation := Guiyom.Runtime.get_generation (lease);

    assert_status
      (reporter,
       Guiyom.Runtime.release_session_lease (runtime_b, lease),
       Clair.Status.CONTRACT_VIOLATION,
       "A Runtime must reject a lease owned by another Runtime.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Runtime.get_active_session_count (runtime_a),
       1,
       "Wrong-owner release must not change active Session accounting.");

    Guiyom.Runtime.Tester.set_generation (lease, generation + 1);
    assert_status
      (reporter,
       Guiyom.Runtime.release_session_lease (runtime_a, lease),
       Clair.Status.CONTRACT_VIOLATION,
       "A Runtime must reject a stale-generation Session lease.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Runtime.get_active_session_count (runtime_a),
       1,
       "Stale-generation release must not change Session accounting.");

    Guiyom.Runtime.Tester.set_generation (lease, generation);
    assert_status
      (reporter,
       Guiyom.Runtime.release_session_lease (runtime_a, lease),
       Clair.Status.OK,
       "Restoring the owner generation must permit lease release.");
    assert_status
      (reporter,
       Guiyom.Runtime.release_session_lease (runtime_a, lease),
       Clair.Status.CONTRACT_VIOLATION,
       "A Runtime must reject duplicate Session lease release.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Runtime.get_active_session_count (runtime_a),
       0,
       "Duplicate release must not underflow active Session accounting.");

    finish_runtime (runtime_a);
    finish_runtime (runtime_b);
  exception
    when others =>
      if Guiyom.Runtime.is_active (lease) then
        Guiyom.Runtime.Tester.set_generation
          (lease, Guiyom.Runtime.get_generation (runtime_a));
        declare
          status : constant Clair.Status.Code :=
            Guiyom.Runtime.release_session_lease (runtime_a, lease);
          pragma unreferenced (status);
        begin
          null;
        end;
      end if;
      finish_runtime (runtime_a);
      finish_runtime (runtime_b);
      raise;
  end test_invalid_lease_releases_preserve_accounting;

  procedure test_validation_precedes_acquisition
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime     : aliased Guiyom.Runtime.Context;
    display     : aliased Fake_Display;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;
    profile     : aliased Fake_Profile;
  begin
    graphics.accepts_target := False;
    bind_profile (profile, graphics, font, text_layout);

    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime, display'unchecked_access, profile'unchecked_access),
       Clair.Status.INVALID_ARGUMENT,
       "Runtime must reject an incompatible Rendering Profile.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Runtime.get_state (runtime) =
         Guiyom.Runtime.Uninitialized and then
       display.acquire_count = 0 and then
       graphics.acquire_count = 0 and then
       font.acquire_count = 0 and then
       text_layout.acquire_count = 0,
       True,
       "Compatibility validation must complete before provider acquisition.");
  end test_validation_precedes_acquisition;

  procedure test_profile_failure_rolls_back_display
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime     : aliased Guiyom.Runtime.Context;
    display     : aliased Fake_Display;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;
    profile     : aliased Fake_Profile;
  begin
    text_layout.acquire_status := Clair.Status.INTERNAL_ERROR;
    bind_profile (profile, graphics, font, text_layout);

    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime, display'unchecked_access, profile'unchecked_access),
       Clair.Status.INTERNAL_ERROR,
       "Runtime must propagate Rendering Profile acquisition failure.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Runtime.get_state (runtime) =
         Guiyom.Runtime.Uninitialized and then
       display.acquire_count = 1 and then display.release_count = 1 and then
       graphics.acquire_count = 1 and then graphics.release_count = 1 and then
       font.acquire_count = 1 and then font.release_count = 1 and then
       text_layout.acquire_count = 1 and then
       text_layout.release_count = 0,
       True,
       "Runtime initialization failure must roll back acquired providers.");
  end test_profile_failure_rolls_back_display;

  procedure test_runtime_publishes_exact_profile_providers
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime       : aliased Guiyom.Runtime.Context;
    display       : aliased Fake_Display;
    graphics_a    : aliased Fake_Graphics;
    font_a        : aliased Fake_Font;
    text_layout_a : aliased Fake_Text_Layout;
    graphics_b    : aliased Fake_Graphics;
    font_b        : aliased Fake_Font;
    text_layout_b : aliased Fake_Text_Layout;
    profile       : aliased Fake_Profile;
  begin
    bind_profile (profile, graphics_a, font_a, text_layout_a);

    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime, display'unchecked_access, profile'unchecked_access),
       Clair.Status.OK,
       "Runtime must acquire the initial exact profile providers.");

    profile.graphics_ref    := graphics_b'unchecked_access;
    profile.font_ref        := font_b'unchecked_access;
    profile.text_layout_ref := text_layout_b'unchecked_access;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Runtime.get_graphics_provider (runtime) =
         graphics_a'unchecked_access and then
       Guiyom.Runtime.get_font_provider (runtime) =
         font_a'unchecked_access and then
       Guiyom.Runtime.get_text_layout_provider (runtime) =
         text_layout_a'unchecked_access,
       True,
       "Runtime must publish the providers captured by its Profile lease.");

    assert_status
      (reporter, Guiyom.Runtime.shutdown (runtime), Clair.Status.OK,
       "Exact-provider Runtime shutdown must succeed.");
    assert_status
      (reporter, Guiyom.Runtime.finalize (runtime), Clair.Status.OK,
       "Exact-provider Runtime finalization must succeed.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       graphics_a.release_count = 1 and then
       font_a.release_count = 1 and then
       text_layout_a.release_count = 1 and then
       graphics_b.acquire_count = 0 and then
         graphics_b.release_count = 0 and then
       font_b.acquire_count = 0 and then font_b.release_count = 0 and then
       text_layout_b.acquire_count = 0 and then
       text_layout_b.release_count = 0,
       True,
       "Runtime must release only the exact providers it acquired.");
  end test_runtime_publishes_exact_profile_providers;

  procedure test_finalize_release_failure_quarantines_runtime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime     : aliased Guiyom.Runtime.Context;
    display     : aliased Fake_Display;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;
    profile     : aliased Fake_Profile;
    diagnostics : Guiyom.Runtime.Cleanup_Diagnostic_Snapshot;
  begin
    bind_profile (profile, graphics, font, text_layout);
    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime, display'unchecked_access, profile'unchecked_access),
       Clair.Status.OK,
       "Runtime finalization-failure setup must initialize.");
    assert_status
      (reporter, Guiyom.Runtime.shutdown (runtime), Clair.Status.OK,
       "Runtime finalization-failure setup must enter Closing.");

    text_layout.release_status := Clair.Status.INTERNAL_ERROR;
    assert_status
      (reporter, Guiyom.Runtime.finalize (runtime), Clair.Status.INTERNAL_ERROR,
       "Runtime must return the first Provider release failure.");
    diagnostics := Guiyom.Runtime.get_cleanup_diagnostics (runtime);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Closing and then
       Guiyom.Runtime.has_fault (runtime) and then
       Guiyom.Runtime.get_display_provider (runtime) =
         display'unchecked_access and then
       Guiyom.Runtime.get_rendering_profile (runtime) =
         profile'unchecked_access,
       True,
       "Failed finalization must retain Closing ownership and quarantine " &
       "Runtime.");
    assert_status
      (reporter, diagnostics.profile_release_failure,
       Clair.Status.INTERNAL_ERROR,
       "Runtime diagnostics must retain the Profile release failure.");
    assert_status
      (reporter, diagnostics.profile_cleanup.first_failure,
       Clair.Status.INTERNAL_ERROR,
       "Runtime diagnostics must retain the exact component cleanup failure.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diagnostics.profile_cleanup.failure_count, 1,
       "Runtime diagnostics must count the failed component release.");
    assert_status
      (reporter, diagnostics.display_release_failure, Clair.Status.OK,
       "Successful Display cleanup must not be reported as failed.");

    assert_status
      (reporter, Guiyom.Runtime.finalize (runtime), Clair.Status.INTERNAL_ERROR,
       "A quarantined Runtime must reject generic finalization retry.");
    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime, display'unchecked_access, profile'unchecked_access),
       Clair.Status.INTERNAL_ERROR,
       "A quarantined Runtime must reject reinitialization.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       display.release_count = 1 and then
       graphics.release_count = 1 and then
       font.release_count = 1 and then
       text_layout.release_count = 1,
       True,
       "Quarantine must prevent duplicate Provider releases.");
  end test_finalize_release_failure_quarantines_runtime;

  procedure test_initialize_rollback_failure_quarantines_runtime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime     : aliased Guiyom.Runtime.Context;
    display     : aliased Fake_Display;
    graphics    : aliased Fake_Graphics;
    font        : aliased Fake_Font;
    text_layout : aliased Fake_Text_Layout;
    profile     : aliased Fake_Profile;
    diagnostics : Guiyom.Runtime.Cleanup_Diagnostic_Snapshot;
  begin
    bind_profile (profile, graphics, font, text_layout);
    text_layout.acquire_status := Clair.Status.INTERNAL_ERROR;
    font.release_status        := Clair.Status.INVALID_ARGUMENT;

    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime, display'unchecked_access, profile'unchecked_access),
       Clair.Status.INTERNAL_ERROR,
       "Runtime must preserve the primary Profile acquisition failure.");
    diagnostics := Guiyom.Runtime.get_cleanup_diagnostics (runtime);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Runtime.get_state (runtime) =
         Guiyom.Runtime.Uninitialized and then
       Guiyom.Runtime.has_fault (runtime),
       True,
       "Failed initialization rollback must quarantine the Runtime.");
    assert_status
      (reporter, diagnostics.profile_release_failure, Clair.Status.OK,
       "Profile rollback failure must remain a cleanup diagnostic, not " &
       "primary.");
    assert_status
      (reporter, diagnostics.profile_cleanup.first_failure,
       Clair.Status.INVALID_ARGUMENT,
       "Runtime must retain the first Profile rollback cleanup failure.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, diagnostics.profile_cleanup.failure_count, 1,
       "Runtime must retain bounded Profile rollback failure accounting.");
    assert_status
      (reporter, diagnostics.display_release_failure, Clair.Status.OK,
       "Display rollback must still complete after Profile cleanup failure.");

    assert_status
      (reporter,
       Guiyom.Runtime.initialize
         (runtime, display'unchecked_access, profile'unchecked_access),
       Clair.Status.INTERNAL_ERROR,
       "Initialization-quarantined Runtime must reject reuse.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       display.acquire_count = 1 and then display.release_count = 1 and then
       graphics.acquire_count = 1 and then graphics.release_count = 1 and then
       font.acquire_count = 1 and then font.release_count = 1 and then
       text_layout.acquire_count = 1 and then text_layout.release_count = 0,
       True,
       "Failed rollback quarantine must prevent duplicate lifecycle " &
       "operations.");
  end test_initialize_rollback_failure_quarantines_runtime;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Unprepared Runtime preserves complete default and rejection contract",
       test_unprepared_runtime_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Library elaboration constructs passive native storage safely",
       test_library_elaboration_native_storage'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Runtime raster budget is immutable per generation",
       test_raster_budget_configuration_is_generation_owned'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Live raster reservations quarantine Runtime before provider release",
       test_live_raster_reservation_quarantines_finalize'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Runtime lifecycle owns provider generations and Session leases",
       test_lifecycle_and_generation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Runtime bounds active Session leases",
       test_session_lease_capacity_is_bounded'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Runtime rejects invalid Session lease releases",
       test_invalid_lease_releases_preserve_accounting'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Runtime validates compatibility before provider acquisition",
       test_validation_precedes_acquisition'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Runtime rolls back Display after Rendering Profile failure",
       test_profile_failure_rolls_back_display'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Runtime publishes exact Profile providers",
       test_runtime_publishes_exact_profile_providers'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Runtime quarantines failed finalization ownership",
       test_finalize_release_failure_quarantines_runtime'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Runtime quarantines failed initialization rollback",
       test_initialize_rollback_failure_quarantines_runtime'access);
  end run;

end Tests.Runtime_Lifecycle;

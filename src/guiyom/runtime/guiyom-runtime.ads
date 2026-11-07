-- ============================================================================
-- guiyom-runtime.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Display_Provider;
with Guiyom.Font_Provider;
with Guiyom.Graphics_Provider;
with Guiyom.Rendering_Profile;
with Guiyom.Text_Layout_Provider;
with Interfaces;
private with Guiyom.Raster_Allocation;
private with Guiyom.Protected_Storage;

package Guiyom.Runtime is
  -- Supported scalar spelling for the existing provider status domain.
  -- Exact type identity is retained: no conversion, translation or flattening
  -- of failures. Provider callable packages are not part of this source SDK.
  subtype Status_Code is Clair.Status.Code;
  OK : constant Status_Code := Clair.Status.OK;

  type State is
    (Uninitialized,
     Ready,
     Closing);

  type Generation is new Interfaces.Unsigned_64;
  NULL_GENERATION : constant Generation := 0;

  type Context is limited private;

  type Configuration is record
    raster_allocation_byte_budget :
      Guiyom.Raster_Allocation_Byte_Count :=
        Guiyom.DEFAULT_RASTER_ALLOCATION_BYTE_BUDGET;
  end record;

  DEFAULT_CONFIGURATION : constant Configuration := (others => <>);

  type Cleanup_Diagnostic_Snapshot is record
    raster_budget_failure : Status_Code := OK;
    profile_release_failure : Status_Code := OK;
    profile_cleanup : Guiyom.Rendering_Profile.Cleanup_Diagnostic_Snapshot :=
      (others => <>);
    display_release_failure : Status_Code := OK;
  end record;

  -- Session leases are limited so ownership cannot be duplicated by assignment.
  type Session_Lease is limited private;

  -- `display` and `profile` are borrowed object accesses.  The host or Provider
  -- Manager owns their object storage and must keep both objects alive until a
  -- successful Runtime finalize has released the Runtime's acquired
  -- references.
  -- The first initialization/storage acquisition (including retries until
  -- prepared) is an owner-exclusive construction phase: no overlapping calls
  -- or queries. After preparation the existing protected lifecycle serializes
  -- operations; controls remain stable until externally quiescent destruction.
  -- Default queries and rejected argument/state paths never acquire storage.
  function initialize
    (self          : in out Context;
     display       : Guiyom.Display_Provider.Provider_Access;
     profile       : Guiyom.Rendering_Profile.Profile_Access;
     config        : Configuration := DEFAULT_CONFIGURATION)
  return Status_Code;

  function shutdown (self : in out Context) return Status_Code;

  function finalize (self : in out Context) return Status_Code;

  function acquire_session_lease
    (self  : aliased in out Context;
     lease : in out Session_Lease)
  return Status_Code;

  function release_session_lease
    (self  : aliased in out Context;
     lease : in out Session_Lease)
  return Status_Code;

  function get_state (self : Context) return State;
  function get_generation (self : Context) return Generation;
  function get_active_session_count (self : Context) return Natural;

  function get_configuration (self : Context) return Configuration;

  function get_display_provider (self : Context)
  return Guiyom.Display_Provider.Provider_Access;

  function get_rendering_profile (self : Context)
  return Guiyom.Rendering_Profile.Profile_Access;

  function get_graphics_provider (self : Context)
  return Guiyom.Graphics_Provider.Provider_Access;

  function get_font_provider (self : Context)
  return Guiyom.Font_Provider.Provider_Access;

  function get_text_layout_provider (self : Context)
  return Guiyom.Text_Layout_Provider.Provider_Access;

  function has_fault (self : Context) return Boolean;
  function get_cleanup_diagnostics (self : Context)
  return Cleanup_Diagnostic_Snapshot;

  function is_active (lease : Session_Lease) return Boolean;
  function get_generation (lease : Session_Lease) return Generation;

private

  type Context_Access is access all Context;

  type Session_Lease is limited record
    owner         : Context_Access := null;
    generation_id : Generation := NULL_GENERATION;
    active        : Boolean := False;
  end record;

  type Transition is
    (Stable,
     Initializing,
     Finalizing);

  protected type Lifecycle is

    procedure begin_initialize (status : out Clair.Status.Code);

    procedure complete_initialize
      (display       : Guiyom.Display_Provider.Provider_Access;
       profile       : Guiyom.Rendering_Profile.Profile_Access;
       graphics      : Guiyom.Graphics_Provider.Provider_Access;
       font          : Guiyom.Font_Provider.Provider_Access;
       text_layout   : Guiyom.Text_Layout_Provider.Provider_Access;
       config        : Configuration;
       status        : out Clair.Status.Code);

    procedure cancel_initialize
      (faulted     : Boolean;
       diagnostics : Cleanup_Diagnostic_Snapshot);

    procedure begin_shutdown (status : out Clair.Status.Code);

    procedure begin_finalize
      (display : out Guiyom.Display_Provider.Provider_Access;
       profile : out Guiyom.Rendering_Profile.Profile_Access;
       status  : out Clair.Status.Code);

    procedure complete_finalize
      (success     : Boolean;
       diagnostics : Cleanup_Diagnostic_Snapshot);

    procedure acquire_lease
      (owner  : Context_Access;
       lease  : in out Session_Lease;
       status : out Clair.Status.Code);

    procedure release_lease
      (owner  : Context_Access;
       lease  : in out Session_Lease;
       status : out Clair.Status.Code);

    function state_value return State;
    function generation_value return Generation;
    function active_session_count return Natural;
    function configuration_value return Configuration;

    function display_value return Guiyom.Display_Provider.Provider_Access;

    function profile_value return Guiyom.Rendering_Profile.Profile_Access;

    function graphics_value return Guiyom.Graphics_Provider.Provider_Access;

    function font_value return Guiyom.Font_Provider.Provider_Access;

    function text_layout_value
      return Guiyom.Text_Layout_Provider.Provider_Access;

    function fault_value return Boolean;
    function cleanup_diagnostics_value return Cleanup_Diagnostic_Snapshot;

  private

    current_state      : State := Uninitialized;
    current_transition : Transition := Stable;
    current_generation : Generation := NULL_GENERATION;
    active_sessions    :
      Natural range 0 .. Guiyom.MAX_RUNTIME_SESSIONS := 0;
    runtime_configuration : Configuration := DEFAULT_CONFIGURATION;
    display_provider   : Guiyom.Display_Provider.Provider_Access := null;
    rendering_profile  : Guiyom.Rendering_Profile.Profile_Access := null;
    graphics_provider  : Guiyom.Graphics_Provider.Provider_Access := null;
    font_provider      : Guiyom.Font_Provider.Provider_Access := null;
    text_layout_provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    terminal_fault     : Boolean := False;
    cleanup_diagnostics : Cleanup_Diagnostic_Snapshot := (others => <>);

  end Lifecycle;

  -- Empty default storage; initialize prepares both controls before any logical
  -- transition. Native storage survives logical finalize/reinitialization.
  package Lifecycle_Storage_Owner is new Guiyom.Protected_Storage (Lifecycle);
  subtype Lifecycle_Access is Lifecycle_Storage_Owner.Control_Access;
  subtype Lifecycle_Storage is Lifecycle_Storage_Owner.Owner;

  type Context is limited record
    lifecycle_control       : Lifecycle_Storage;
    raster_budget           : aliased Guiyom.Raster_Allocation.Budget_Control;
    profile_lease           : Guiyom.Rendering_Profile.Profile_Lease;
    display_reference       : Guiyom.Display_Provider.Provider_Access := null;
    display_reference_owned : Boolean := False;
  end record;

end Guiyom.Runtime;

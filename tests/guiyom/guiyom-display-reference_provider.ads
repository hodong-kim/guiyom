with Guiyom.Display_Channels;
-- ============================================================================
-- guiyom-display-reference_provider.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Display_Factory;
with Guiyom.Display_Provider;
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Display.Clipboard_Backend;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Lifecycle;
with Guiyom.Window_Control;
private with Guiyom.Protocol.Clipboard;
with System;

package Guiyom.Display.Reference_Provider is

  type Failure_Point is
    (No_Failure,
     Create_Before_Allocation,
     Create_After_Allocation,
     Startup_Failure);

  type Diagnostic_Snapshot is record
    provider_acquire_calls : Natural := 0;
    provider_release_calls : Natural := 0;
    provider_references    : Natural := 0;
    global_initializations : Natural := 0;
    global_finalizations   : Natural := 0;
    release_prepare_calls  : Natural := 0;
    release_storage_calls  : Natural := 0;
    create_attempts        : Natural := 0;
    create_successes       : Natural := 0;
    destroy_count          : Natural := 0;
    startup_count          : Natural := 0;
    shutdown_count         : Natural := 0;
    live_instances         : Natural := 0;
    worker_start_count     : Natural := 0;
    worker_stop_count      : Natural := 0;
    worker_crash_count     : Natural := 0;
    execution_lease_acquires : Natural := 0;
    execution_lease_releases : Natural := 0;
    physical_destroy_count   : Natural := 0;
    last_acquire_sequence  : Natural := 0;
    last_create_sequence   : Natural := 0;
    last_startup_sequence  : Natural := 0;
    last_execution_acquire_sequence : Natural := 0;
    last_execution_release_sequence : Natural := 0;
    last_shutdown_sequence : Natural := 0;
    last_destroy_sequence  : Natural := 0;
    last_release_sequence  : Natural := 0;
  end record;

  type Provider_Owner is limited private;

  -- The terminal policy is fixed before Runtime acquisition; no live setter.
  function create_provider (owner : in out Provider_Owner)
  return Clair.Status.Code;

  function create_provider
    (owner : in out Provider_Owner;
     policy : Guiyom.Display_Factory.Terminal_Failure_Policy)
  return Clair.Status.Code;

  function get_provider (owner : Provider_Owner)
  return Guiyom.Display_Provider.Provider_Access;

  function destroy_provider (owner : in out Provider_Owner)
  return Clair.Status.Code;

  procedure reset_diagnostics (owner : in out Provider_Owner);
  procedure fail_next
    (owner : in out Provider_Owner;
     point : Failure_Point);
  function diagnostics (owner : Provider_Owner) return Diagnostic_Snapshot;

  -- Held gates return known-retained before destructive work until released.
  -- Isolated fail-stop probe only: declares ownership uncertain without free.
  procedure make_storage_release_unknown
    (owner : in out Provider_Owner; prior_storage_calls : out Natural);

  procedure retain_one_storage_release (owner : in out Provider_Owner);

  procedure set_preparation_retained
    (owner : in out Provider_Owner; retained : Boolean);
  procedure set_storage_retained
    (owner : in out Provider_Owner; retained : Boolean);

  -- Window handles are local to one Context.  Distinct Context objects may
  -- issue equal numeric handles while retaining independent resource pools.
  --
  -- The inherited Resource_Pool.Tester operations model an identity native
  -- window realization plus contract-safe no-op display operations.  The
  -- contract suite observes every operation that it intentionally exercises.
  type Context is
    new Guiyom.Display.Resource_Pool.Tester.Context and
      Guiyom.Display.Clipboard_Backend.Backend with private;

  overriding procedure startup_backend (self : in out Context);
  overriding procedure shutdown_backend (self : in out Context);
  overriding procedure complete_shutdown (self : in out Context);

  overriding function get_native_window_capabilities (self : Context)
  return Guiyom.Display.Native_Window_Capabilities;

  overriding procedure apply_window_size_control
    (self          : in out Context;
     native_handle : System.Address;
     snapshot      : Guiyom.Window_Control.Size_Control_Snapshot);

  overriding function query_initial_typography (self : in out Context)
  return Guiyom.Display.Initial_Typography_Observation;

  procedure set_initial_typography_for_test
    (self   : in out Guiyom.Display.Context'class;
     result : Guiyom.Display.Initial_Typography_Observation);

  overriding function query_usable_area
    (self : in out Context;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Usable_Area_Query_Result;

  procedure set_usable_area_result
    (self   : in out Guiyom.Display.Context'class;
     result : Guiyom.Usable_Area_Query_Result);

  procedure set_absolute_position_supported
    (self      : in out Guiyom.Display.Context'class;
     supported : Boolean);

  procedure set_resizable_control_supported
    (self      : in out Guiyom.Display.Context'class;
     supported : Boolean);

  procedure set_client_size_request_supported
    (self      : in out Guiyom.Display.Context'class;
     supported : Boolean);

  procedure set_active_focus_supported
    (self      : in out Guiyom.Display.Context'class;
     supported : Boolean);

  procedure set_undecorated_creation_supported
    (self      : in out Guiyom.Display.Context'class;
     supported : Boolean);

  type Ordinary_Show_Mode is
    (Manual_Owner, Admit_Show, Withhold_Show, Cancel_Refresh);
  type Show_Observation is record
    shows, restacks, focus_requests : Natural := 0;
    revision : Guiyom.Window_Control.Control_Revision := 0;
  end record;
  procedure set_ordinary_show_mode
    (self : in out Guiyom.Display.Context'class; mode : Ordinary_Show_Mode);
  function capture_show_observation (self : Guiyom.Display.Context'class)
    return Show_Observation;
  overriding procedure show_window
    (self : in out Context; handle : Guiyom.Window_Handle;
     is_modal : Boolean := False;
     parent_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
     activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
     input_revision : Guiyom.Window_Control.Control_Revision := 0);
  overriding procedure restack_window
    (self : in out Context; handle : Guiyom.Window_Handle);
  overriding procedure request_active_focus
    (self : in out Context; handle : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0);

  procedure set_ordinary_menu_creation_supported
    (self : in out Guiyom.Display.Context'class; supported : Boolean);
  function ordinary_snapshot (self : Guiyom.Display.Context'class)
    return Guiyom.Display_Channels.Presentation_Snapshot;
  procedure admit_ordinary
    (self : in out Guiyom.Display.Context'class;
     key : Guiyom.Display_Channels.Presentation_Key;
     revision : Guiyom.Display_Channels.Presentation_Revision; accepted : out Boolean);
  procedure cancel_ordinary
    (self : in out Guiyom.Display.Context'class;
     key : Guiyom.Display_Channels.Presentation_Key;
     revision : Guiyom.Display_Channels.Presentation_Revision;
     reason : Guiyom.Display_Channels.Cancellation_Reason; accepted : out Boolean);
  procedure retire_ordinary
    (self : in out Guiyom.Display.Context'class;
     key : Guiyom.Display_Channels.Presentation_Key);

  procedure set_non_activating_auxiliary_creation_supported
    (self      : in out Guiyom.Display.Context'class;
     supported : Boolean);

  overriding procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address);

  overriding function get_backend_crash_count (self : Context) return Natural;

  function instance_identity (self : Guiyom.Display.Context'class)
  return Natural;

  procedure hold_execution_lease
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle);

  procedure release_execution_lease (self : in out Guiyom.Display.Context'class)
  ;

  function execution_lease_entered (self : Guiyom.Display.Context'class)
  return Boolean;

  function execution_lease_is_valid (self : Guiyom.Display.Context'class)
  return Boolean;

  function shown_window_count (self : Guiyom.Display.Context'class)
  return Natural;

  function hidden_window_count (self : Guiyom.Display.Context'class)
  return Natural;

  procedure select_next_free_slot
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle);

  -- Test-only external Clipboard owner transitions run on the managed reference
  -- backend task so deterministic tests preserve the production execution
  -- boundary rather than mutating native fixture state from the caller.
  procedure replace_clipboard_from_external
    (self : in out Guiyom.Display.Context'class;
     text : String);

  procedure clear_clipboard_from_external
    (self : in out Guiyom.Display.Context'class);

  procedure pause_clipboard_processing
    (self : in out Guiyom.Display.Context'class);

  procedure resume_clipboard_processing
    (self : in out Guiyom.Display.Context'class);

  -- Test-only deterministic handoff of the Reference EBRA control-consumer
  -- endpoint. When already started, pause returns after DCTR consumption
  -- is quiescent. A pre-start Session test hook instead sets the new task
  -- initially paused; no consumer endpoint is active before startup.
  -- Caller pins the Session/Display lifetime. Only the existing native task
  -- invokes completion; this is a synchronous test rendezvous, not a queue.
  procedure complete_creation_for_test
    (self : in out Guiyom.Display.Context'class;
     attempt : Guiyom.Display.Native_Creation_Attempt;
     result : out Guiyom.Display.Native_Completion_Result);

  procedure pause_control_processing
    (self : in out Guiyom.Display.Context'class);

  procedure resume_control_processing
    (self : in out Guiyom.Display.Context'class);

  -- Inject an unexpected executor exception after successful startup.
  procedure crash_backend_for_test
    (self : in out Guiyom.Display.Context'class);

private

  protected type Diagnostic_Control is
    procedure reset;
    procedure set_failure (point : Failure_Point);
    procedure take_failure (point : out Failure_Point);
    procedure allocate_identity (identity : out Natural);
    procedure note_provider_acquire;
    procedure note_provider_release;
    procedure arm_storage_unknown (prior_storage_calls : out Natural);
    procedure arm_storage_once;
    procedure set_preparation_gate (retained : Boolean);
    procedure set_storage_gate (retained : Boolean);
    procedure take_preparation_gate (retained : out Boolean);
    procedure take_storage_gate (retained, unknown : out Boolean);
    procedure note_create_attempt;
    procedure note_create_success;
    procedure note_destroy;
    procedure note_startup;
    procedure note_shutdown;
    procedure note_worker_start;
    procedure note_worker_stop;
    procedure note_worker_crash;
    procedure note_execution_lease_acquire;
    procedure note_execution_lease_release;
    procedure note_physical_destroy;
    procedure next_sequence (sequence : out Natural);
    function snapshot return Diagnostic_Snapshot;
  private
    retain_preparation : Boolean := False;
    retain_storage : Boolean := False;
    retain_storage_once : Boolean := False;
    storage_unknown : Boolean := False;
    value            : Diagnostic_Snapshot;
    pending_failure  : Failure_Point := No_Failure;
    next_identity    : Natural := 1;
    sequence_counter : Natural := 0;
  end Diagnostic_Control;

  type Diagnostic_Control_Access is access all Diagnostic_Control;

  type Provider_Implementation
    (failure_policy : Guiyom.Display_Factory.Terminal_Failure_Policy)
  is limited new
    Guiyom.Display_Provider.Provider and
    Guiyom.Display_Factory.Factory with record
      lifecycle_state : Guiyom.Provider_Lifecycle.Control;
      diagnostic_state : aliased Diagnostic_Control;
    end record;

  overriding function get_terminal_failure_policy
    (self : Provider_Implementation)
  return Guiyom.Display_Factory.Terminal_Failure_Policy;

  overriding function create_instance
    (self     : in out Provider_Implementation;
     instance : out Guiyom.Display_Factory.Instance_Access)
  return Clair.Status.Code;

  overriding function prepare_instance_release
    (self        : in out Provider_Implementation;
     instance    : Guiyom.Display_Factory.Instance_Access;
     diagnostics : out Guiyom.Display.Release_Diagnostic_Snapshot;
     outcome     : out Guiyom.Display_Factory.Release_Preparation_Outcome)
  return Clair.Status.Code;

  overriding function release_instance_storage
    (self     : in out Provider_Implementation;
     instance : in out Guiyom.Display_Factory.Instance_Access;
     outcome  : out Guiyom.Display_Factory.Storage_Release_Outcome)
  return Clair.Status.Code;

  overriding function get_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function get_capabilities (self : Provider_Implementation)
  return Guiyom.Display_Provider.Capabilities;

  overriding function get_target_resource_family
    (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Resource_Family_Id;

  overriding function acquire (self : in out Provider_Implementation)
  return Clair.Status.Code;

  overriding function release (self : in out Provider_Implementation)
  return Clair.Status.Code;

  type Provider_Implementation_Access is access all Provider_Implementation;

  type Provider_Owner is limited record
    provider : Provider_Implementation_Access := null;
  end record;

  overriding function capabilities (self : Context)
  return Guiyom.Protocol.Clipboard.Capabilities;

  overriding procedure set_text
    (self : in out Context;
     text : String);

  overriding procedure clear (self : in out Context);

  overriding procedure request_text
    (self       : in out Context;
     request_id : Guiyom.Protocol.Clipboard.Request_Id);

  overriding function request_processing (self : in out Context)
  return Clair.Status.Code;

  protected type Clipboard_Wake_Control is
    procedure request;
    procedure take (requested : out Boolean);
    procedure pause;
    procedure resume;
  private
    pending : Boolean := False;
    paused  : Boolean := False;
  end Clipboard_Wake_Control;

  task type Backend_Task
    (parent : access Guiyom.Display.Context'class)
  is
    entry start;
    entry hold_resource (handle : Guiyom.Window_Handle);
    entry release_resource;
    entry replace_clipboard_from_external (text : String);
    entry clear_clipboard_from_external;
    entry complete_creation_for_test
      (attempt : Guiyom.Display.Native_Creation_Attempt;
       result : out Guiyom.Display.Native_Completion_Result);
    entry pause_control_processing;
    entry resume_control_processing;
    entry stop;
    entry crash_for_test;
  end Backend_Task;

  type Backend_Task_Access is access all Backend_Task;

  protected type Initial_Typography_Control is
    function get return Guiyom.Display.Initial_Typography_Observation;
    procedure set (result : Guiyom.Display.Initial_Typography_Observation);
  private
    value : Guiyom.Display.Initial_Typography_Observation :=
      (status => Guiyom.Display.Initial_Typography_Ready,
       text_scale_factor => Guiyom.UNIT_SCALE);
  end Initial_Typography_Control;

  type Context is
    new Guiyom.Display.Resource_Pool.Tester.Context and
      Guiyom.Display.Clipboard_Backend.Backend with record
      provider_owner_address   : System.Address := System.NULL_ADDRESS;
      diagnostic_state         : Diagnostic_Control_Access := null;
      identity                 : Natural := 0;
      is_shutdown              : Boolean := False;
      backend_task             : Backend_Task_Access := null;
      fail_startup             : Boolean := False;
      -- The Session test startup hook may run before this task exists.
      pause_control_on_startup_for_test : Boolean := False;
      lease_entered            : Boolean := False with atomic;
      lease_valid              : Boolean := False with atomic;
      backend_task_crash_count : Natural := 0;
      clipboard_wake            : Clipboard_Wake_Control;
      clipboard_self_owned      : Boolean := False;
      clipboard_external_text   : Guiyom.Protocol.Clipboard.Text_Access := null;
      absolute_position_supported    : Boolean := False with atomic;
      client_size_request_supported  : Boolean := False with atomic;
      resizable_control_supported    : Boolean := False with atomic;
      active_focus_supported         : Boolean := False with atomic;
      undecorated_creation_supported : Boolean := False with atomic;
      non_activating_auxiliary_creation_supported : Boolean := False with atomic;
      ordinary_menu_creation_supported : Boolean := False with atomic;
      show_mode : Ordinary_Show_Mode := Manual_Owner with Atomic;
      observed_shows : Natural := 0 with Atomic;
      observed_restacks : Natural := 0 with Atomic;
      observed_focus_requests : Natural := 0 with Atomic;
      observed_show_revision : Guiyom.Window_Control.Control_Revision := 0 with Atomic;
      -- Explicit deterministic default; tests can inject readiness, failure,
      -- or a non-unit text factor without mutating Surface configuration.
      initial_typography : Initial_Typography_Control;
      usable_area_result : Guiyom.Usable_Area_Query_Result :=
        (status => Guiyom.Usable_Area_Unsupported, area => (others => 0));
    end record;

end Guiyom.Display.Reference_Provider;

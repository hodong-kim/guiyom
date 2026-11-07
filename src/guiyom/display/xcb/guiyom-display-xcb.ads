with Ada.Exceptions;
-- ============================================================================
-- guiyom-display-xcb.ads
-- Copyright (c) 2025, 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
with Clair.IO;
with Clair.Status;
with Interfaces;
with Interfaces.C;
with Ada.Containers;
with Ada.Containers.Hashed_Maps;
with Guiyom.Bindings.XCB;
with Guiyom.Events;
private with Guiyom.Display_Channels;
with Guiyom.Display_Factory;
with Guiyom.Display_Provider;
with Guiyom.Display.Clipboard_Backend;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Lifecycle;
with Guiyom.Window_Control;
with Guiyom.Protocol.Event_Staging;
private with Guiyom.Protocol.Window_Control;
private with Guiyom.Protocol.Clipboard;

package Guiyom.Display.XCB is

  use type Interfaces.C.unsigned;
  use type Interfaces.C.int;

  Connection_Open_Error  : exception;
  Connection_Close_Error : exception;
  Invalid_Connection     : exception renames Guiyom.Display.External_Failure;

  type Provider_Owner is limited private;

  -- The host serializes create, borrowed-access publication, and destroy for
  -- one Owner.  A borrowed Provider access must not race Owner destruction.

  --! summary: Creates one independently owned XCB Display Provider object.
  function create_provider (owner : in out Provider_Owner)
  return Clair.Status.Code;

  --! summary: Returns the Provider object borrowed from `owner`.
  function get_provider (owner : Provider_Owner)
  return Guiyom.Display_Provider.Provider_Access;

  --! summary: Destroys an idle Provider object owned by `owner`.
  --! contract: No acquired references or live Display instances may remain.
  function destroy_provider (owner : in out Provider_Owner)
  return Clair.Status.Code;

  type Context is
  new Guiyom.Display.Context and Guiyom.Display.Clipboard_Backend.Backend
    with private;

  overriding procedure startup_backend (self : in out Context);
  overriding procedure shutdown_backend (self : in out Context);
  overriding procedure complete_shutdown (self : in out Context);

  overriding function get_native_window_capabilities (self : Context)
     return Guiyom.Display.Native_Window_Capabilities;

  overriding function query_initial_typography (self : in out Context)
  return Guiyom.Display.Initial_Typography_Observation;

  overriding function query_usable_area
    (self : in out Context;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Usable_Area_Query_Result;

  overriding function import_x11_root_anchor
    (self : in out Context;
     root : Interfaces.Unsigned_32;
     rectangle : Guiyom.Physical_Rect) return Guiyom.Anchor_Import_Result;

  overriding procedure apply_window_size_control
    (self          : in out Context;
     native_handle : System.Address;
     snapshot      :
       Guiyom.Window_Control.Size_Control_Snapshot);

  overriding function create_window
    (self                : in out Context;
     attempt : Guiyom.Display.Native_Creation_Attempt;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
  return Guiyom.Display.Native_Creation_Outcome;

  overriding procedure present
    (self       : in out Context;
     handle     : Guiyom.Window_Handle;
     buffer_idx : Guiyom.Frame_Index);

  overriding procedure apply_native_transient_for
    (self : in out Context;
     target, transient_for : Guiyom.Display.Resource_Lease);

  overriding procedure show_window
    (self            : in out Context;
     handle          : Guiyom.Window_Handle;
     is_modal        : Boolean := False;
     parent_handle   : Guiyom.Window_Handle
                         := Guiyom.NULL_WINDOW_HANDLE;
     activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
     input_revision : Guiyom.Window_Control.Control_Revision := 0);

  overriding procedure restack_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle);

  overriding procedure hide_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle);

  overriding procedure request_active_focus
    (self      : in out Context;
     handle    : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0);

  overriding function content_extent_matches
    (self : in out Context; handle : Guiyom.Window_Handle;
     expected : Guiyom.Physical_Size) return Boolean;

  overriding function place_anchor
    (self : in out Context; handle : Guiyom.Window_Handle;
     anchor : Guiyom.Desktop_Anchor) return Boolean;

  overriding procedure move_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle;
     x : Guiyom.Coord;
     y : Guiyom.Coord);

  overriding function get_fd (self : Context) return Clair.IO.Descriptor;

  overriding procedure dispatch_events (self : in out Context);

  overriding procedure rearm_native_event_ingress (self : in out Context);

  overriding procedure request_shutdown (self : in out Context);

  overriding procedure sever_connection (self : in out Context);

  overriding procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address);

  overriding function get_backend_crash_count (self : Context) return Natural;

private
  -- Existing test hook uses the actual native executor and checked retirement.
  procedure retire_native_for_recovery_test
    (self : in out Context; handle : Guiyom.Window_Handle);

  type Provider_Implementation is limited new
    Guiyom.Display_Provider.Provider and
    Guiyom.Display_Factory.Factory with record
      lifecycle_state : Guiyom.Provider_Lifecycle.Control;
    end record;

  overriding function create_instance
    (self     : in out Provider_Implementation;
     instance : out Guiyom.Display_Factory.Instance_Access)
  return Clair.Status.Code;

  overriding function get_terminal_failure_policy
    (self : Provider_Implementation)
  return Guiyom.Display_Factory.Terminal_Failure_Policy;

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

  function diagnostic_provider_reference_count (owner : Provider_Owner)
  return Natural;
  function diagnostic_provider_live_instance_count (owner : Provider_Owner)
  return Natural;
  function diagnostic_provider_initialization_count (owner : Provider_Owner)
  return Natural;
  function diagnostic_provider_finalization_count (owner : Provider_Owner)
  return Natural;
  function diagnostic_provider_has_fault (owner : Provider_Owner)
  return Boolean;
  procedure reset_provider_diagnostics_for_test (owner : in out Provider_Owner);

  function diagnostic_xkb_per_client_cookie_object_size return Natural;
  function diagnostic_xkb_per_client_reply_object_size return Natural;
  function diagnostic_xkb_get_state_cookie_object_size return Natural;
  function diagnostic_xkb_get_state_reply_object_size return Natural;
  function diagnostic_query_keymap_cookie_object_size return Natural;
  function diagnostic_query_keymap_reply_object_size return Natural;
  function diagnostic_xkb_state_notify_object_size return Natural;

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

  task type Backend_Task (parent : access Guiyom.Display.Context'class) is
    entry start;
    entry started (success : out Boolean);
    entry stop (safe_to_release : out Boolean);
  end Backend_Task;

  type Backend_Task_Access is access all Backend_Task;

  -- Test-owned storage survives its last backend access independently of Context.
  type Backend_Exit_Test_Barrier is limited record
    entered           : Boolean := False with atomic;
    release_requested : Boolean := False with atomic;
    completed         : Boolean := False with atomic;
  end record;
  type Backend_Exit_Test_Barrier_Access is
    access all Backend_Exit_Test_Barrier;

  function hash_xid (key : Interfaces.C.unsigned)
  return Ada.Containers.Hash_Type is (Ada.Containers.Hash_Type(key));

  package XID_Maps is new Ada.Containers.Hashed_Maps
    (Key_Type        => Interfaces.C.unsigned,
     Element_Type    => Guiyom.Window_Handle,
     Hash            => hash_xid,
     Equivalent_Keys => "=");

  type Initial_Display_Scale_Source_Kind is
    (Initial_Display_Scale_Unresolved,
     Initial_Display_Scale_XSettings_Gdk,
     Initial_Display_Scale_Default_Fallback);

  type Initial_Font_Scale_Source_Kind is
    (Initial_Font_Scale_Unresolved,
     Initial_Font_Scale_XSettings_Unscaled_DPI,
     Initial_Font_Scale_XSettings_Xft_DPI,
     Initial_Font_Scale_Default_Fallback);

  type Sync_State is record
    counter_id : Interfaces.C.unsigned := 0;
    val_lo     : Interfaces.C.unsigned := 0;
    val_hi     : Interfaces.C.unsigned := 0;
    request_pending : Boolean := False;
  end record;
  type Sync_State_Array is array
    (Guiyom.Display.Slot_Index range 1 .. Guiyom.MAX_WINDOW_HANDLES)
    of Sync_State;

  type Surface_Size_Control_State is record
    valid        : Boolean := False;
    limits       : Guiyom.Protocol.Window_Control.Client_Size_Limits :=
      Guiyom.Protocol.Window_Control.DEFAULT_CLIENT_SIZE_LIMITS;
    resizable    : Boolean := True;
    fixed_anchor : Guiyom.Protocol.Window_Control.Optional_Client_Size;
  end record;

  type Pending_Configure_Kind is
    (No_Pending_Configure,
     Pending_Scale_Transition,
     Pending_Size_Control);

  type Surface_Scale_State is record
    handle        : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    active_scales : Guiyom.Scale_Set := (others => Guiyom.UNIT_SCALE);
    pending_kind  : Pending_Configure_Kind := No_Pending_Configure;
    pending_scales : Guiyom.Scale_Set := (others => Guiyom.UNIT_SCALE);
    pending_scale_start_sequence : Interfaces.Unsigned_32 := 0;
    pending_request_sequence     : Interfaces.Unsigned_32 := 0;
    pending_request_outstanding  : Boolean := False;
    desired_logical_width        : Guiyom.Coord := 0;
    desired_logical_height       : Guiyom.Coord := 0;
    reconfigure_required         : Boolean := False;
    -- A matching server query supersedes only older queued ConfigureNotify.
    -- This floor expires at the next proved native queue read-through boundary.
    geometry_query_floor_valid   : Boolean := False;
    geometry_query_floor         : Interfaces.Unsigned_32 := 0;
    size_control                 : Surface_Size_Control_State;
    anchor_input_gated : Boolean := False;
    anchor_input_revision : Guiyom.Window_Control.Control_Revision := 0;
    anchor_input_pending : Boolean := False;
    anchor_input_pending_revision : Guiyom.Window_Control.Control_Revision := 0;
  end record;

  type Pending_Key_Release_State is record
    event  : Interfaces.C.unsigned := 0;
    detail : Interfaces.C.unsigned_char := 0;
    state  : Interfaces.C.unsigned_short := 0;
    time   : Interfaces.C.unsigned := 0;
    native_sequence : Interfaces.Unsigned_32 := 0;
    ownership : Guiyom.Display_Channels.Presentation_Key;
    ownership_revision : Guiyom.Window_Control.Control_Revision := 0;
  end record;

  function is_synthetic_autorepeat_pair
    (pending : Pending_Key_Release_State;
     press   : Guiyom.Bindings.XCB.Key_Press_Event_T) return Boolean;

  type Key_Held_Bitmap is array (Natural range 0 .. 3) of
    Interfaces.Unsigned_64;

  type Ordinary_Native_Phase is
    (No_Ordinary_Owner, Acquiring_Ordinary, Active_Ordinary, Closing_Ordinary);
  -- Sole native executor owns these fixed scalars. Surface retirement does not
  -- erase observed release debt; no Window/Widget pointer is retained here.
  type Ordinary_Native_Owner is record
    phase : Ordinary_Native_Phase := No_Ordinary_Owner;
    key : Guiyom.Display_Channels.Presentation_Key;
    revision : Guiyom.Window_Control.Control_Revision := 0;
    xid : Interfaces.C.unsigned := 0;
    pointer_grabbed, keyboard_grabbed : Boolean := False;
    pointer_sequence, keyboard_sequence : Interfaces.Unsigned_32 := 0;
    readthrough_pending : Boolean := False;
    unmap_requested : Boolean := False;
    held_buttons, eligible_buttons : Key_Held_Bitmap := [others => 0];
    held_keys, eligible_keys, preheld_keys : Key_Held_Bitmap := [others => 0];
  end record;

  procedure set_held_key
    (bitmap  : in out Key_Held_Bitmap;
     keycode : Interfaces.C.unsigned_char;
     held    : Boolean);

  function any_held_key (bitmap : Key_Held_Bitmap) return Boolean;

  function build_modifier_observation
    (raw_state  : Interfaces.C.unsigned_short;
     alt_known  : Boolean;
     alt_active : Boolean)
     return Guiyom.Events.Modifier_Observation;

  function build_logical_key_observation
    (xkb_available : Boolean;
     group_known   : Boolean;
     keysym        : Interfaces.Unsigned_32)
     return Guiyom.Events.Logical_Key_Observation;

  type Surface_Scale_State_Array is array
    (Guiyom.Display.Slot_Index range 1 .. Guiyom.MAX_WINDOW_HANDLES)
    of Surface_Scale_State;

  -- Test-owned synchronization state. XCB only borrows this object while one
  -- deterministic present barrier is armed; production callers never bind it.
  type Present_Test_Barrier_State is limited record
    armed             : Boolean := False;
    release_requested : Boolean := False;
    entered           : Boolean := False;
    completed         : Boolean := False;
    pragma atomic (armed);
    pragma atomic (release_requested);
    pragma atomic (entered);
    pragma atomic (completed);
  end record;
  type Present_Test_Barrier_Access is access all Present_Test_Barrier_State;

  -- Test-only one-shot request passed from a fixture thread to the XCB backend
  -- task. The protected state serializes the multi-field request/result; an
  -- atomic pending flag lets the production command callback avoid entering the
  -- protected object unless a fixture has actually submitted work.
  type Pointer_Projection_Test_Kind is
    (Pointer_Motion_Then_Enter, Pointer_Left_Button_Press);

  type Pointer_Projection_Test_Request is record
    kind           : Pointer_Projection_Test_Kind := Pointer_Motion_Then_Enter;
    xid            : Interfaces.C.unsigned := 0;
    handle         : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    logical_x      : Guiyom.Coord := 0;
    logical_y      : Guiyom.Coord := 0;
    prime_surface  : Boolean := False;
    surface_width  : Interfaces.C.unsigned_short := 0;
    surface_height : Interfaces.C.unsigned_short := 0;
  end record;

  protected type Pointer_Projection_Test_State is
    procedure reset;
    procedure submit
      (request  : Pointer_Projection_Test_Request;
       accepted : out Boolean);
    procedure take
      (request : out Pointer_Projection_Test_Request;
       found   : out Boolean);
    procedure complete (admitted : Boolean);
    procedure capture
      (completed : out Boolean;
       admitted  : out Boolean);
  private
    pending          : Boolean := False;
    result_completed : Boolean := False;
    result_admitted  : Boolean := False;
    current_request  : Pointer_Projection_Test_Request;
  end Pointer_Projection_Test_State;

  type Context is
  new Guiyom.Display.Context and
    Guiyom.Display.Clipboard_Backend.Backend with record
    provider_owner_address : System.Address := System.NULL_ADDRESS;
    conn             : Guiyom.Bindings.XCB.Connection
                     := Guiyom.Bindings.XCB.NULL_CONNECTION;
    screen_number    : Interfaces.C.int := 0;
    root_window      : Interfaces.C.unsigned := 0;
    ordinary_owner : Ordinary_Native_Owner;
    -- Private diagnostic/fault-fixture flag; not native role admission authority.
    ordinary_menu_enabled_for_test : Boolean := False with Atomic;
    -- Configured only before startup; initialize_xkb owns the native request.
    force_legacy_autorepeat_for_test : Boolean := False;
    initial_display_scale_source : Initial_Display_Scale_Source_Kind :=
      Initial_Display_Scale_Unresolved;
    initial_font_scale_source : Initial_Font_Scale_Source_Kind :=
      Initial_Font_Scale_Unresolved;

    xsettings_selection_atom : Interfaces.C.unsigned := 0;
    xsettings_settings_atom  : Interfaces.C.unsigned := 0;
    xsettings_manager_atom   : Interfaces.C.unsigned := 0;
    xsettings_owner_window   : Interfaces.C.unsigned := 0;

    surface_scale_states : Surface_Scale_State_Array;
    geometry_query_floors_armed : Boolean := False;
    scale_transition_active : Boolean := False;
    scale_transition_next_slot : Natural := 1;
    scale_transition_target : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    scale_transition_retry_round  : Natural := 0;
    scale_transition_retry_needed : Boolean := False;

    wm_protocols     : Interfaces.C.unsigned := 0;
    wm_delete_window : Interfaces.C.unsigned := 0;

    atom_net_wm_state                : Interfaces.C.unsigned := 0;
    atom_net_wm_state_modal          : Interfaces.C.unsigned := 0;
    atom_net_wm_state_skip_taskbar   : Interfaces.C.unsigned := 0;
    atom_net_wm_state_skip_pager     : Interfaces.C.unsigned := 0;
    atom_net_wm_window_type          : Interfaces.C.unsigned := 0;
    atom_net_wm_window_type_utility  : Interfaces.C.unsigned := 0;
    atom_net_active_window           : Interfaces.C.unsigned := 0;
    atom_net_wm_user_time       : Interfaces.C.unsigned := 0;
    atom_net_workarea           : Interfaces.C.unsigned := 0;
    atom_net_current_desktop    : Interfaces.C.unsigned := 0;
    atom_motif_wm_hints         : Interfaces.C.unsigned := 0;

    atom_net_wm_sync_request         : Interfaces.C.unsigned := 0;
    atom_net_wm_sync_request_counter : Interfaces.C.unsigned := 0;
    sync_supported                   : Boolean := False;
    sync_states                      : Sync_State_Array;

    -- [libxkbcommon] Keyboard state and keymap contexts
    xkb_ctx       : System.Address := System.NULL_ADDRESS;
    xkb_map       : System.Address := System.NULL_ADDRESS;
    xkb_st        : System.Address := System.NULL_ADDRESS;
    xkb_device_id : Interfaces.C.int := -1;
    xkb_base_event : Interfaces.C.unsigned_char := 0;
    xkb_events_selected : Boolean := False;
    xkb_group_state_known : Boolean := False;
    xkb_effective_group : Interfaces.C.unsigned_char := 0;
    detectable_autorepeat : Boolean := False;
    -- Backend-owned hint; pending authority remains in existing resource slots.
    manual_native_ingress_for_test : Boolean := False;
    anchor_input_barrier_pending : Boolean := False;
    has_pending_key_release : Boolean := False;
    pending_key_release : Pending_Key_Release_State;
    alt_state_known : Boolean := False;
    alt_held_keys : Key_Held_Bitmap := [others => 0];

    backend          : Backend_Task_Access;

    -- Clipboard protocol state is owned by this exact XCB Display instance.
    -- The hidden requestor/owner window is never mapped and is distinct from
    -- application Window resources.
    internal_window           : Interfaces.C.unsigned := 0;
    clipboard_atom            : Interfaces.C.unsigned := 0;
    clipboard_utf8_atom       : Interfaces.C.unsigned := 0;
    clipboard_targets_atom    : Interfaces.C.unsigned := 0;
    clipboard_incr_atom       : Interfaces.C.unsigned := 0;
    clipboard_property_atom   : Interfaces.C.unsigned := 0;
    clipboard_xfixes_supported : Boolean := False;
    clipboard_xfixes_event_base : Interfaces.C.unsigned_char := 0;
    clipboard_max_text_bytes  : Natural := 0;
    clipboard_read_pending    : Boolean := False;
    clipboard_read_request_id : Guiyom.Protocol.Clipboard.Request_Id :=
      Guiyom.Protocol.Clipboard.NO_REQUEST_ID;
    clipboard_read_owner      : Interfaces.C.unsigned := 0;

    shutdown_requested : Boolean := False;
    pragma atomic (shutdown_requested);

    window_map : XID_Maps.Map;

    staged_events : Guiyom.Protocol.Event_Staging.State;

    native_event_ingress_blocked : Boolean := False;
    pragma atomic (native_event_ingress_blocked);

    native_event_delivery_pending : Boolean := False;
    pragma atomic (native_event_delivery_pending);

    pending_raw_event : System.Address := System.NULL_ADDRESS;

    backend_task_crash_count : Natural := 0;
    pragma atomic (backend_task_crash_count);
    -- An explicit callback-owner completion receipt. Task termination alone
    -- does not consume a cleanup-pending native Event Loop source.
    event_loop_cleanup_complete : Boolean := False with atomic;
    -- Test-only owner-loop fatal, consumed on the actual backend task.
    recovery_retirement_handle_for_test : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    recovery_retirement_state_for_test : Integer := 0 with Atomic;
    recovery_retirement_error_for_test : Ada.Exceptions.Exception_Occurrence;
    executor_fatal_requested_for_test : Boolean := False with atomic;
    startup_after_watches_fatal_for_test : Boolean := False with atomic;
    backend_loop_failure_requested_for_test : Boolean := False with atomic;
    backend_loop_error_seen_for_test : Boolean := False with atomic;
    cleanup_finish_seen_for_test : Boolean := False with atomic;
    cleanup_finalize_ok_for_test : Boolean := False with atomic;
    exit_barrier_for_test : Backend_Exit_Test_Barrier_Access := null;

    is_shutdown : Boolean := False;

    -- Test-only deterministic barrier for a present operation that already
    -- holds both the Present_Slot lease and the XCB present lease. The pointed
    -- state is owned by the test scope and is consumed by one present only.
    block_next_present_for_test : Boolean := False;
    present_barrier_for_test    : Present_Test_Barrier_Access := null;
    ordinary_prepare_barrier_for_test : Present_Test_Barrier_Access := null;
    pragma atomic (block_next_present_for_test);
    pragma atomic (present_barrier_for_test);

    -- Test-only barrier after Window_Realized publication ownership is
    -- established but before create_window returns to reconciliation.
    block_after_realization_publish_for_test   : Boolean := False;
    realization_publish_block_entered_for_test : Boolean := False;
    release_realization_publish_block_for_test : Boolean := False;
    pragma atomic (block_after_realization_publish_for_test);
    pragma atomic (realization_publish_block_entered_for_test);
    pragma atomic (release_realization_publish_block_for_test);

    -- Test-only one-shot pointer projection. The backend task is the only
    -- consumer, preserving Event_Staging's single-writer ownership.
    pointer_projection_probe_state : Pointer_Projection_Test_State;
    pointer_projection_request_pending_for_test : Boolean := False;
    pragma atomic (pointer_projection_request_pending_for_test);

    -- Test-only lifecycle diagnostic.  Production code does not branch on this
    -- value.  It allows backend-boundary tests to prove that invalid logical
    -- handles are rejected before native window creation is attempted.
    native_window_create_count_for_test : Natural := 0;

    -- Test-only native-realization diagnostics.  Production code does not
    -- branch on these values.  Each counter has one backend-boundary writer;
    -- atomic reads let acceptance tests observe progress without adding locks.
    show_window_call_count_for_test       : Natural := 0;
    hide_window_call_count_for_test       : Natural := 0;
    map_window_success_count_for_test     : Natural := 0;
    map_notify_count_for_test             : Natural := 0;
    resolved_map_notify_count_for_test    : Natural := 0;
    realized_publish_attempt_count_for_test : Natural := 0;
    realized_enqueue_count_for_test       : Natural := 0;
    xcb_watch_callback_count_for_test      : Natural := 0;
    raw_event_count_for_test               : Natural := 0;
    direct_key_release_enqueue_count_for_test : Natural := 0;
    legacy_repeat_filtered_count_for_test : Natural := 0;
    managed_configure_count_for_test       : Natural := 0;
    sync_request_count_for_test            : Natural := 0;
    sync_counter_update_count_for_test     : Natural := 0;
    pragma atomic (show_window_call_count_for_test);
    pragma atomic (hide_window_call_count_for_test);
    pragma atomic (map_window_success_count_for_test);
    pragma atomic (map_notify_count_for_test);
    pragma atomic (resolved_map_notify_count_for_test);
    pragma atomic (realized_publish_attempt_count_for_test);
    pragma atomic (realized_enqueue_count_for_test);
    pragma atomic (xcb_watch_callback_count_for_test);
    pragma atomic (raw_event_count_for_test);
    pragma atomic (direct_key_release_enqueue_count_for_test);
    pragma atomic (legacy_repeat_filtered_count_for_test);
    pragma atomic (managed_configure_count_for_test);
    pragma atomic (sync_request_count_for_test);
    pragma atomic (sync_counter_update_count_for_test);

    -- Test-only event ownership diagnostic.  Production code does not branch on
    -- this value.  It allows backend-boundary tests to prove that polled XCB
    -- events are released across exceptional event-processing paths.
    polled_event_free_count_for_test : Natural := 0;

    -- Test-only fault injection.  Production code does not set this flag.
    fail_next_raw_event_for_test : Boolean := False;

    -- Test-only configure diagnostics.  Production code does not branch on
    -- these values.  They allow backend-boundary tests to prove that signed
    -- move coordinates and size requests reach the native configure path.
    configure_window_call_count_for_test : Natural := 0;
    last_configure_mask_for_test        : Interfaces.C.unsigned_short := 0;
    last_configure_x_for_test           : Interfaces.Integer_32 := 0;
    last_configure_y_for_test           : Interfaces.Integer_32 := 0;

    size_configure_call_count_for_test : Natural := 0;
    last_size_configure_mask_for_test  : Interfaces.C.unsigned_short := 0;
    last_size_configure_width_for_test : Integer := 0;
    last_size_configure_height_for_test : Integer := 0;

    size_hint_write_count_for_test : Natural := 0;
    last_size_hint_flags_for_test  : Interfaces.Unsigned_32 := 0;
    last_size_hint_min_width_for_test  : Integer := 0;
    last_size_hint_min_height_for_test : Integer := 0;
    last_size_hint_max_width_for_test  : Integer := 0;
    last_size_hint_max_height_for_test : Integer := 0;

  end record;

  type Context_Access is access all Context;
  -- Native/backend callback addresses alias the original Ada Context.
  -- Do not let optimized builds assume otherwise when dereferencing.
  pragma No_Strict_Aliasing (Context_Access);

  procedure configure_initial_scale_from_xsettings_data
    (self   : in out Context;
     data   : System.Address;
     length : Natural;
     parsed : out Boolean);

  function sequence_has_reached
    (observed  : Interfaces.Unsigned_32;
     requested : Interfaces.Unsigned_32) return Boolean;

  procedure initialize_surface_scale_state
    (self   : in out Context;
     handle : Guiyom.Window_Handle;
     scales : Guiyom.Scale_Set);

  procedure begin_surface_scale_transition
    (self             : in out Context;
     handle           : Guiyom.Window_Handle;
     scales           : Guiyom.Scale_Set;
     request_sequence : Interfaces.Unsigned_32;
     logical_width    : Guiyom.Coord;
     logical_height   : Guiyom.Coord);

  procedure begin_surface_size_request
    (self             : in out Context;
     handle           : Guiyom.Window_Handle;
     scales           : Guiyom.Scale_Set;
     request_sequence : Interfaces.Unsigned_32;
     logical_width    : Guiyom.Coord;
     logical_height   : Guiyom.Coord);

  function surface_configure_scales
    (self   : in out Context;
     handle : Guiyom.Window_Handle) return Guiyom.Scale_Set;

  function to_physical_pixel
    (self  : Context;
     value : Integer) return Integer;

  procedure process_discrete_event
     (ctx      : Context_Access;
      ev_data  : Guiyom.Events.Event;
      success  : out Boolean);

  subtype Crossing_Event_Type is Guiyom.Events.Event_Type
    range Guiyom.Events.Mouse_Enter .. Guiyom.Events.Mouse_Leave;

  procedure process_crossing_event
    (ctx    : Context_Access;
     xid    : Interfaces.C.unsigned;
     kind   : Crossing_Event_Type;
     queued : out Boolean);

  procedure process_motion_event
    (ctx       : Context_Access;
     xid       : Interfaces.C.unsigned;
     x         : Interfaces.C.short;
     y         : Interfaces.C.short;
     timestamp : Interfaces.C.unsigned;
     queued    : out Boolean);

  procedure process_button_event
    (ctx       : Context_Access;
     xid       : Interfaces.C.unsigned;
     x         : Interfaces.C.short;
     y         : Interfaces.C.short;
     detail    : Interfaces.C.unsigned_char;
     timestamp : Interfaces.C.unsigned;
     code      : Interfaces.C.unsigned_char;
     raw_state : Interfaces.C.unsigned_short;
     queued    : out Boolean);

  -- Private production conversion helper exposed to the XCB child Tester so
  -- deterministic lifecycle tests can enqueue one native key observation through
  -- the same projection/staging path as the backend task.
  procedure publish_key_event
    (ctx       : Context_Access;
     xid       : Interfaces.C.unsigned;
     detail    : Interfaces.C.unsigned_char;
     raw_state : Interfaces.C.unsigned_short;
     time      : Interfaces.C.unsigned;
     code      : Interfaces.C.unsigned_char;
     native_sequence : Interfaces.Unsigned_32 := 0;
     ownership : Guiyom.Display_Channels.Presentation_Key := (others => <>);
     ownership_revision : Guiyom.Window_Control.Control_Revision := 0);

  procedure process_configure_event
    (ctx           : Context_Access;
     xid           : Interfaces.C.unsigned;
     width         : Interfaces.C.unsigned_short;
     height        : Interfaces.C.unsigned_short;
     full_sequence : Interfaces.Unsigned_32;
     queued        : out Boolean);

  procedure process_scale_transition_batch (ctx : Context_Access);

  -- Single-consumer ingress. The child Tester invokes this only on an
  -- unpublished, fixture-owned Context with no Backend_Task.
  procedure poll_xcb_events
    (ctx : Context_Access; catch_event_errors, clear_flush_failure : Boolean);

  procedure flush_staged_xcb_events
    (ctx             : Context_Access;
     clear_on_failed : Boolean);

  procedure apply_xsettings_scales_from_data
    (self    : in out Context;
     data    : System.Address;
     length  : Natural;
     initial : Boolean;
     parsed  : out Boolean);

  -- Processes one event returned by xcb_poll_for_event.  This operation owns
  -- the event buffer release boundary.
  procedure process_polled_event
    (ctx                : Context_Access;
     evt_ptr            : System.Address;
     catch_event_errors : Boolean);

  procedure initialize_wm_atoms (self : in out Context);

  procedure release_sync_counter
    (self : in out Context; handle : Guiyom.Window_Handle);

  procedure finish_present
    (self : in out Context; handle : Guiyom.Window_Handle);

end Guiyom.Display.XCB;

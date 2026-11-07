with Guiyom.Wayland_Host_Contracts;
with Guiyom.Wayland_Host_Storage;
with Guiyom.Display.Resource_Pool;
-- ============================================================================
-- guiyom-display-wayland.ads
-- Copyright (c) 2025, 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
with Clair.IO;
with Clair.Status;
with Interfaces.C;
with Guiyom.Display_Factory;
with Guiyom.Display_Provider;
with Guiyom.Display.Clipboard_Backend;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Lifecycle;
with Guiyom.Events;
with Guiyom.Window_Control;
with Guiyom.Protocol.Event_Staging;
with Guiyom.Protocol.Clipboard;
with Guiyom.Raster_Allocation;
with Guiyom.Wakeup;

private with Guiyom.Protected_Storage;

package Guiyom.Display.Wayland is

  subtype Wayland_ID is System.Address;

  use type System.Address;

  subtype Provider_Owner is Guiyom.Wayland_Host_Storage.Provider_Owner;

  function create_provider (owner : in out Provider_Owner)
  return Clair.Status.Code;

  function get_provider (owner : Provider_Owner)
  return Guiyom.Display_Provider.Provider_Access;

  function destroy_provider (owner : in out Provider_Owner)
  return Clair.Status.Code;

  type Native_Staging_State is limited private;
  type Teardown_Diagnostic_Control is limited private;
  type Borrowed_Host_State is limited private;

  type Context;
  type Context_Access is access all Context;
  -- Native/backend callback addresses alias the original Ada Context.
  -- Do not let optimized builds assume otherwise when dereferencing.
  pragma No_Strict_Aliasing (Context_Access);

  task type Backend_Task (parent : access Context) is
    entry start;
    entry started (success : out Boolean);
    entry stop (cleanup_status : out Clair.Status.Code);
  end Backend_Task;

  type Backend_Task_Access is access all Backend_Task;

  type Clipboard_Action_Kind is
    (Clipboard_No_Desired_Action,
     Clipboard_Set_Desired,
     Clipboard_Clear_Desired);

  type Context is new Guiyom.Display.Context and
    Guiyom.Display.Clipboard_Backend.Backend with record
    provider_owner_address : System.Address := System.NULL_ADDRESS;
    borrowed_host : Borrowed_Host_State;
    display            : System.Address := System.NULL_ADDRESS;
    registry           : System.Address := System.NULL_ADDRESS;
    compositor         : System.Address := System.NULL_ADDRESS;
    shm                : System.Address := System.NULL_ADDRESS;
    xdg_wm_base        : System.Address := System.NULL_ADDRESS;
    viewporter         : System.Address := System.NULL_ADDRESS;
    viewporter_name    : Interfaces.C.unsigned := 0;
    fractional_scale_manager : System.Address := System.NULL_ADDRESS;
    fractional_scale_manager_name : Interfaces.C.unsigned := 0;
    decoration_manager : System.Address := System.NULL_ADDRESS;
    decoration_manager_name : Interfaces.C.unsigned := 0;
    cursor_shape_manager : System.Address := System.NULL_ADDRESS;
    cursor_shape_manager_name : Interfaces.C.unsigned := 0;
    data_device_manager : System.Address := System.NULL_ADDRESS;
    data_device_manager_name : Interfaces.C.unsigned := 0;
    clipboard_state : System.Address := System.NULL_ADDRESS;
    clipboard_protocol_supported : Boolean := False;
    clipboard_serial : Interfaces.Unsigned_32 := 0;
    clipboard_serial_valid : Boolean := False;
    clipboard_desired_action : Clipboard_Action_Kind :=
      Clipboard_No_Desired_Action;
    clipboard_read_pending : Boolean := False;
    clipboard_read_request_id : Guiyom.Protocol.Clipboard.Request_Id :=
      Guiyom.Protocol.Clipboard.NO_REQUEST_ID;
    seat               : System.Address := System.NULL_ADDRESS;
    seat_name          : Interfaces.C.unsigned := 0;
    input_state        : System.Address := System.NULL_ADDRESS;
    shutdown_wakeup    : Guiyom.Wakeup.Context;
    teardown_diagnostics : Teardown_Diagnostic_Control;
    backend_task       : Backend_Task_Access := null;
    -- No task exists initially. Clear BEFORE task allocation/activation; only
    -- successful post-run source cleanup may publish this native release proof.
    backend_callbacks_quiescent : Boolean := True with Atomic;
    -- Executor-owned demand, not a second resource lifecycle.
    buffer_release_pending : Boolean := False;
    target_return_pending : Boolean := False;
    buffer_wake_refused_for_test : Boolean := False with Atomic;
    buffer_publication_failed_for_test : Boolean := False with Atomic;
    buffer_retirement_failed_for_test : Boolean := False with Atomic;
    backend_cleanup_refused_for_test : Boolean := False with Atomic;
    backend_shutdown_wakeup_refused_for_test : Boolean := False with Atomic;
    backend_abort_before_cleanup_for_test : Boolean := False with Atomic;
    shutdown_requested : aliased Guiyom.Display.Resource_Pool.Admission_Flag :=
      Guiyom.Display.Resource_Pool.Admission_Flag'(False);
    startup_callback_failed : Boolean := False;
    pragma atomic (startup_callback_failed);
    callback_failure_count : Natural := 0;
    pragma atomic (callback_failure_count);
    backend_task_crash_count : Natural := 0;
    pragma atomic (backend_task_crash_count);
    -- Scoped fault injection mirrors the existing XCB executor-loss probe.
    backend_loop_failure_requested_for_test : Boolean := False with Atomic;
    backend_loop_error_seen_for_test : Boolean := False with Atomic;
    hold_command_callback_for_test : Boolean := False with Atomic;
    command_callback_held_for_test : Boolean := False with Atomic;
    surface_fault_for_test : Interfaces.C.int := 0 with Atomic;
    surface_pause_for_test : Boolean := False with Atomic;
    surface_observed_for_test : Interfaces.C.int := 0 with Atomic;
    surface_watermark_for_test : Interfaces.Unsigned_32 := 0 with Atomic;
    surface_release_for_test : Interfaces.C.int := 0 with Atomic;
    surface_cleanup_refused_for_test : Boolean := False with Atomic;
    surface_refusals_for_test : Boolean := False with Atomic;
    native_staging : Native_Staging_State;
    native_event_delivery_pending : Boolean := False;
    pragma atomic (native_event_delivery_pending);
    is_shutdown : Boolean := True;
  end record;

  overriding procedure prepare_control_storage (self : in out Context);

  overriding function query_initial_typography (self : in out Context)
  return Guiyom.Display.Initial_Typography_Observation;

  overriding procedure ensure_current_display_exact_retirement
    (self : in out Context; handle : Guiyom.Window_Handle;
     revision : Guiyom.Window_Control.Control_Revision;
     result : out Guiyom.Display.Exact_Handle_Retirement_Result);

  overriding procedure startup_backend (self : in out Context);

  overriding procedure shutdown_backend (self : in out Context);
  overriding procedure complete_shutdown (self : in out Context);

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

  overriding function get_native_window_capabilities (self : Context)
     return Guiyom.Display.Native_Window_Capabilities;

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

  overriding procedure present
    (self       : in out Context;
     handle     : Guiyom.Window_Handle;
     buffer_idx : Guiyom.Frame_Index);

  overriding function get_fd (self : Context) return Clair.IO.Descriptor;

  overriding procedure dispatch_events  (self : in out Context);

  overriding procedure rearm_native_event_ingress (self : in out Context);

  overriding procedure request_shutdown (self : in out Context);

  overriding procedure sever_connection (self : in out Context);

  overriding procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address);

  overriding function get_backend_crash_count
    (self : Context) return Natural;

  overriding function get_callback_boundary_failure_count
    (self : Context) return Natural;

  overriding function get_teardown_diagnostics (self : Context)
  return Guiyom.Display.Teardown_Diagnostic_Snapshot;

private

  use Guiyom.Wayland_Host_Contracts;
  use Guiyom.Wayland_Host_Storage;

  -- Existing owner aliases share one relocated representation and receipt source.
  type Host_Configuration is record
    enabled : Boolean := False;
    display, seat, compositor, shm : System.Address := System.Null_Address;
    shm_argb8888_observed : Boolean := False;
    queue : Host_Queue_Selection;
    identity : Host_Identity;
    install : Host_Install_Callback := null;
    port : Host_Port_Access := null;
  end record;
  -- Checked scalar arithmetic, shared by admission and boundary tests. Zero is
  -- never an admitted Turn; exhaustion is a contract failure before mutation.
  function next_host_turn_incarnation (current : Interfaces.Unsigned_64)
    return Interfaces.Unsigned_64;
  protected type Host_Receipt_Control is
    procedure installed (result : Host_Registration_Result);
    procedure request_stop (failure : Integer);
    procedure request_work;
    procedure begin_turn
      (retirement : Boolean; accepted : out Boolean;
       incarnation : out Interfaces.Unsigned_64);
    procedure try_borrow_operation (retirement : Boolean; accepted : out Boolean);
    procedure return_operation;
    procedure end_turn (incarnation : Interfaces.Unsigned_64);
    procedure after_return;
    procedure wake_delivered;
    procedure failure_delivered;
    procedure permit_terminal_disposal;
    procedure seal_native_settled;
    procedure uncertain;
    procedure complete_removal (port : in out Host_Port);
    function snapshot return Host_Release_View;
  private
    value : Host_Release_View;
    installation_settled : Boolean := False;
  end Host_Receipt_Control;

  package Host_Receipt_Storage is new Guiyom.Protected_Storage (Host_Receipt_Control);

  type Borrowed_Host_State is limited record
    config : Host_Configuration;
    registration : Host_Registration;
    receipt : Host_Receipt_Storage.Owner;
  end record;

  -- Pins the current receipt only while the nonblocking teardown guard reads it.
  -- Lock order is Pin -> Receipt; no Receipt operation acquires this pin.
  protected type Host_Context_Pin is
    procedure bind (ctx : Context_Access);
    procedure clear (ctx : Context_Access);
    function teardown_allowed return Boolean;
    function binding_consumed return Boolean;
  private
    current : Context_Access := null;
    consumed : Boolean := False;
  end Host_Context_Pin;

  procedure resolve_size_control_for_native
    (snapshot       : Guiyom.Window_Control.Size_Control_Snapshot;
     minimum_width  : out Interfaces.C.int;
     minimum_height : out Interfaces.C.int;
     maximum_width  : out Interfaces.C.int;
     maximum_height : out Interfaces.C.int);

  protected type Teardown_Diagnostic_State is
    procedure reset;
    procedure record_failure (status : Clair.Status.Code);
    procedure record_cleanup_operation (status : Clair.Status.Code);
    procedure mark_completed;
    function snapshot return Guiyom.Display.Teardown_Diagnostic_Snapshot;
  private
    valid                   : Boolean := False;
    completed               : Boolean := False;
    had_failure             : Boolean := False;
    first_failure_code      : Integer := 0;
    cleanup_operation_count : Natural := 0;
  end Teardown_Diagnostic_State;

  package Teardown_Storage is new Guiyom.Protected_Storage
    (Teardown_Diagnostic_State);
  type Teardown_Diagnostic_Control is new Teardown_Storage.Owner with null record;


  WAYLAND_NATIVE_BATCH_CAPACITY : constant :=
    Guiyom.MAX_EVENTS_PER_CYCLE * 4;

  -- One backend callback must not drain an indefinitely replenished control
  -- stream. Remaining published work is explicitly rearmed for a later event-
  -- loop opportunity.
  WAYLAND_CONTROL_COMMAND_BUDGET : constant Positive :=
    Guiyom.MAX_EVENTS_PER_CYCLE;

  procedure process_control_queue
    (ctx          : Context_Access;
     processed    : out Natural;
     rearm_posted : out Boolean);

  procedure fail_wayland_backend
    (ctx    : Context_Access;
     status : Clair.Status.Code);

  function terminalize_repeat_failure
    (ctx    : Context_Access;
     status : Clair.Status.Code) return Clair.Status.Code;

  function signal_backend_shutdown
    (self : in out Context) return Clair.Status.Code;

  -- Backend-owned SHM storage is admitted synchronously. Display backend work
  -- must never block on the Session renderer wait channel.
  function try_set_shm_cache_reservation
    (self   : in out Context;
     amount : Guiyom.Raster_Allocation_Byte_Count;
     token  : in out Guiyom.Raster_Allocation.Reservation) return Boolean;

  type Native_Event_Array is array
    (Positive range 1 .. WAYLAND_NATIVE_BATCH_CAPACITY) of Guiyom.Events.Event;

  type Configure_Size_Resolution is
    (Configure_Size_Resolved,
     Configure_Size_Unavailable,
     Configure_Size_Invalid);

  type Decoration_Mode is
    (Decoration_Unknown,
     Decoration_Client_Side,
     Decoration_Server_Side,
     Decoration_Host_None);

  -- Private native-SHM ownership representation. Keeping this in the parent
  -- private part lets the Tester child exercise the exact destroy path without
  -- adding production test branches or exposing the representation publicly.
  -- Cleanup-only helper: caller reraises its original construction failure.
  -- Admission refusal retains ownership; admitted destructive uncertainty keeps
  -- exact native fields and closes borrowed ownership through existing Unknown.
  procedure rollback_failed_native_creation
    (self : in out Context; lease : Guiyom.Display.Resource_Lease);

  type Cached_Buffer is limited record
    initialized : Boolean := False;
    w : Interfaces.C.int := 0;
    h : Interfaces.C.int := 0;
    fd : Interfaces.C.int := Interfaces.C.int(-1);
    size : Interfaces.C.int := 0;
    addr : System.Address := System.NULL_ADDRESS;
    pool : System.Address := System.NULL_ADDRESS;
    wl_buffer : System.Address := System.NULL_ADDRESS;
    listener : System.Address := System.NULL_ADDRESS;
    busy : aliased Interfaces.C.int := 0;
    hold : Guiyom.Display.Resource_Lease;
    cleanup_uncertain : Boolean := False;
    cleanup_failure_status : Clair.Status.Code := Clair.Status.OK;
  end record;

  type Buffer_Cache_Array is array (Guiyom.Frame_Index) of Cached_Buffer;

  type Surface_Mapping_State is
    (Surface_Unmapped,
     Surface_Configure_Pending,
     Surface_Configured);

  type Native_Origin is (Owned_Xdg, Host_Selected);
  type Host_Native_Disposition is
    (Native_Pending, Native_Retired_Awaiting_Return, Native_Consumed);

  type Surface_Context is new Surface_Representation with record
    origin : Native_Origin := Owned_Xdg;
    content_enabled : Boolean := False;
    content_initial_size : Guiyom.Size := (0, 0);
    host_input_revision : Guiyom.Window_Control.Control_Revision := 0;
    admission_closed : aliased Guiyom.Display.Resource_Pool.Admission_Flag :=
      Guiyom.Display.Resource_Pool.Admission_Flag'(False);
    host_native : Host_Native_Disposition := Native_Pending;
    target_return : Host_Target_Return_State_Access := null;
    target_hold : aliased Guiyom.Display.Resource_Lease;
    cache : Buffer_Cache_Array;
    surface_data : System.Address := System.NULL_ADDRESS;
    mapping_state : Surface_Mapping_State := Surface_Unmapped;
    decoration_mode : Guiyom.Display.Wayland.Decoration_Mode :=
      Decoration_Unknown;
    pending_decoration_mode : Guiyom.Display.Wayland.Decoration_Mode :=
      Decoration_Unknown;
    logical_width : Integer := 0;
    logical_height : Integer := 0;
    preferred_scale : Guiyom.Rational_Scale := Guiyom.UNIT_SCALE;
    has_toplevel_configure : Boolean := False;
    visible_requested : Boolean := False;
    content_mapped : Boolean := False;
    retirement_detached : Boolean := False;
    raster_reservation : Guiyom.Raster_Allocation.Reservation;
  end record;
  type Surface_Context_Access is access all Surface_Context;
  pragma No_Strict_Aliasing (Surface_Context_Access);

  -- Exact existing Resource owners retain each published slot until callback
  -- return or proven terminal proxy retirement. These helpers never admit a
  -- public borrowed Window or unrelated external surface.
  function publish_buffer_slot
    (self : in out Context;
     lease : Guiyom.Display.Resource_Lease;
     handle : Guiyom.Window_Handle;
     slot, frame_index : Guiyom.Frame_Index;
     width, height : Interfaces.C.int) return Boolean;
  procedure settle_released_buffer_holds (self : in out Context);
  procedure prepare_buffer_retirement (self : in out Context);
  procedure prepare_host_content_buffer_retirement
    (self : in out Context; res : Guiyom.Display.Window_Resource_Access);

  -- Successful native commit boundaries. Mapping state is owned only here;
  -- dependent restoration uses the existing classwide Display resource owner.
  procedure complete_content_mapping
    (self : in out Guiyom.Display.Context'class;
     surface : in out Surface_Context;
     lease : Guiyom.Display.Resource_Lease);
  procedure complete_unmap (surface : in out Surface_Context);

  function decoration_logical_extent_is_representable
    (value : Integer) return Boolean;

  procedure resolve_decoration_mode
    (mode     : Interfaces.C.unsigned;
     resolved : out Decoration_Mode;
     valid    : out Boolean);

  procedure resolve_toplevel_configure_size
    (current_width    : Integer;
     current_height   : Integer;
     suggested_width  : Interfaces.C.int;
     suggested_height : Interfaces.C.int;
     resolved_width   : out Integer;
     resolved_height  : out Integer;
     resolution       : out Configure_Size_Resolution);

  type Native_Staging_State is limited record
    events              : Guiyom.Protocol.Event_Staging.State;
    batch               : Native_Event_Array;
    batch_head          : Positive := 1;
    batch_count         : Natural := 0;
    capture_after_block : Boolean := False;
    overflowed          : Boolean := False;
  end record;

  procedure ingest_native_event
    (ctx   : Context_Access;
     event : Guiyom.Events.Event);

  procedure drain_native_staging (ctx : Context_Access);

  type Provider_Implementation is limited new
    Guiyom.Display_Provider.Provider and
    Guiyom.Display_Factory.Factory with record
      lifecycle_state : Guiyom.Provider_Lifecycle.Control;
      host_config : Host_Configuration;
      host_pin : Host_Context_Pin;
    end record;

  overriding procedure validate_session_teardown_context
    (self : Provider_Implementation);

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


end Guiyom.Display.Wayland;

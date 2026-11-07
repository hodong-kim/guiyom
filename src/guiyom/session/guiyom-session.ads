private with Guiyom.Display.Resource_Pool;
-- ============================================================================
-- guiyom-session.ads
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
private with Ada.Strings.Unbounded;
private with Ada.Exceptions;
private with Ada.Containers.Vectors;
private with Ada.Unchecked_Conversion;
private with Ada.Real_Time;
with Clair.IO;
with Clair.Status;
private with Clair.Worker_Pool;
private with Guiyom.Events;
private with Guiyom.Image_Resource_Factory;
private with Guiyom.Renderer;
private with Guiyom.Raster_Allocation;
private with Guiyom.Display_Commands;
private with Guiyom.Display_Channels;
private with Guiyom.Protected_Storage;
with Guiyom.Diagnostics;
private with Guiyom.Display_Commands.Channel;
private with Interfaces;
private with Guiyom.Display;
with Guiyom.Runtime;
private with Guiyom.Default_Runtime;
private with Guiyom.Text_Layout_Factory;
private with Guiyom.Widget;
private with Guiyom.Protocol.Window_Control;
private with Guiyom.Protocol.Window_Lifecycle;
private with Guiyom.Protocol.Clipboard;
private with Guiyom.Session_Internals;

package Guiyom.Session is
  -- Supported spelling for host descriptor callbacks; this is the exact
  -- existing provider type, not a new descriptor domain or conversion.
  subtype Descriptor is Clair.IO.Descriptor;
  INVALID_DESCRIPTOR : constant Descriptor := Clair.IO.INVALID_DESCRIPTOR;

  type Context is tagged limited private;

  type Context_Access is access all Context;

  -- External loss of the selected Display may leave a Running Session
  -- logically live but unable to admit a new native Window. This is distinct
  -- from an unsupported creation policy or an invalid Session lifecycle.
  Display_Unavailable : exception;

  -- Session implementation state is deliberately not exposed from the host
  -- package. Widget/Window integration uses Guiyom.Session.Widget_Bridge, an
  -- implementation-only child excluded from the public Ada SDK.

  -- A default snapshot is empty and allocation-free. The first initialization
  -- (or first test-only diagnostic preparation) is owner-exclusive, including
  -- snapshots and other queries. After storage preparation, diagnostic controls
  -- stay stable across logical reuse and retain protected synchronization.
  function get_diagnostics_snapshot (self : Context)
  return Guiyom.Diagnostics.Snapshot;

  -- Both initialize overloads require owner-exclusive first storage acquisition:
  -- no simultaneous initialization or queries until that construction phase
  -- returns. Failure before admission leaves the complete object reusable.
  procedure initialize (object : in out Context);

  --! summary: Initializes a Session backed by an acquired Runtime generation.
  --! contract: runtime must outlive the initialized Session.
  --! contract: Repeating initialization with the same Runtime is a no-op.
  --! contract: A different Runtime or inconsistent partial state is rejected.
  procedure initialize
    (object  : in out Context;
     runtime : aliased in out Guiyom.Runtime.Context);

  --! summary: Finalizes an initialized Session or resumes retryable teardown.
  --! contract: A Closed Session rejects finalization.
  --! contract: A Closing Session may resume its pending teardown.
  procedure finalize (object : in out Context);

  type Session_Lifecycle_State is
    (Session_Closed,
     Session_Open,
     Session_Closing,
     Session_Quarantined);

  -- Returns the existing Session owner state without advancing lifecycle work
  -- or changing the lifecycle failure status. The owner must serialize this
  -- query with initialization, finalization, and Context storage release.
  -- Query only a fully constructed Context before its first initialization,
  -- or after the current lifecycle call has returned or raised; never during
  -- a lifecycle operation or after Context storage has been released.
  -- Closed includes never-initialized and fully rolled-back Contexts. It can
  -- also accompany a reported teardown error after known cleanup completed.
  -- Closing permits continuation only under the existing readiness rules;
  -- Quarantined, including fatal or unknown ownership, grants no retry right.
  -- This scalar snapshot grants no operation, storage-release, Port, callback,
  -- or dynamic-library unload authority and does not replace their receipts.
  function get_lifecycle_state
    (object : in out Context) return Session_Lifecycle_State;

  -- Equivalent to get_lifecycle_state (object) = Session_Closed, with the same
  -- owner-serialization and lifetime requirements.
  function is_closed (object : in out Context) return Boolean;

  -- Returns one bounded current desktop observation for `x`, `y` in logical
  -- desktop coordinates.  The call owns no monitor/output object and retains
  -- no native handle after return.
  function query_usable_area
    (self : in out Context;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Usable_Area_Query_Result;

  -- Captures the first non-OK Clair status reported by the current lifecycle
  -- operation.  Status is owner-local and reset when a new initialize/finalize
  -- operation begins; exception-only contract violations leave it at OK.
  function get_lifecycle_failure_status
    (object : in out Context) return Guiyom.Runtime.Status_Code;


  -----------------------------------------------------------------------------
  -- Main Loop Integration: descriptor-style callback API.
  -- Descriptor-based targets may register this source directly.  Windows
  -- wakeups use a native HANDLE and therefore require native-handle integration
  -- rather than a fabricated descriptor.
  -----------------------------------------------------------------------------

  type Dispatcher_Callback is access procedure
    (fd     : Descriptor;
     events : Integer;
     data   : System.Address)
  with convention => c;

  type Add_Watch_Callback is access procedure
    (registration_context : System.Address;
     fd      : Descriptor;
     events  : Integer;
     data    : System.Address;
     handler : Dispatcher_Callback)
  with convention => c;

  -- The host owns callback scheduling.  For one Session, supplied dispatch
  -- callbacks shall be serialized and shall not overlap or re-enter.  This is
  -- a processing-flow condition, not transfer of Session or GUI authority.
  -- Sequential stale or duplicate opportunities are permitted.
  -- The host keeps Session state valid through each admitted callback's return,
  -- and stops/quiesces dispatch before completing teardown or reinitialization.
  -- Registration invokes callback synchronously with the caller's independent
  -- registration_context; Guiyom does not store or interpret that context.
  -- The supplied dispatcher data is a separate opaque cookie: forward it to
  -- handler unchanged, never reinterpret it as Session or host state.
  -- A failed/throwing host registration may retain a watch. The host must remove
  -- and quiesce every such watch before Session finalization/reinitialization.
  procedure register_event_sources
    (self                 : in out Context;
     registration_context : System.Address;
     callback             : not null Add_Watch_Callback);

  procedure dispatch_event
    (fd     : Descriptor;
     events : Integer;
     data   : System.Address)
  with convention => c;

  function get_event_queue_fd (self : in out Context)
  return Descriptor;

  procedure set_user_data
    (self : in out Context;
     data : System.Address);
  function  get_user_data (self : Context) return System.Address;


private

  -- Cross-unit representation lives outside the host-visible Session surface so
  -- Window implementation callbacks and leases do not become application API.
  subtype Window_Call_Lease is Guiyom.Session_Internals.Window_Call_Lease;
  subtype Window_Call_Lease_State is
    Guiyom.Session_Internals.Window_Call_Lease_State;
  subtype Window_Callbacks is Guiyom.Session_Internals.Window_Callbacks;

  subtype Window_Dispatch_Callback is
    Guiyom.Session_Internals.Window_Dispatch_Callback;
  subtype Window_Temporal_Callback is
    Guiyom.Session_Internals.Window_Temporal_Callback;
  subtype Window_Visual_Callback is
    Guiyom.Session_Internals.Window_Visual_Callback;
  subtype Window_Snapshot_Callback is
    Guiyom.Session_Internals.Window_Snapshot_Callback;
  subtype Window_Text_Commit_Callback is
    Guiyom.Session_Internals.Window_Text_Commit_Callback;
  subtype Window_Text_Target_Capture_Callback is
    Guiyom.Session_Internals.Window_Text_Target_Capture_Callback;
  subtype Window_Text_Transaction_Callback is
    Guiyom.Session_Internals.Window_Text_Transaction_Callback;
  subtype Window_Clear_Binding_Callback is
    Guiyom.Session_Internals.Window_Clear_Binding_Callback;
  subtype Window_Cleanup_Callback is
    Guiyom.Session_Internals.Window_Cleanup_Callback;
  subtype Window_Reclaim_Callback is
    Guiyom.Session_Internals.Window_Reclaim_Callback;
  subtype Window_Commit_Modal_Callback is
    Guiyom.Session_Internals.Window_Commit_Modal_Callback;

  Lease_Active : constant Window_Call_Lease_State :=
    Guiyom.Session_Internals.Lease_Active;
  Lease_Releasing : constant Window_Call_Lease_State :=
    Guiyom.Session_Internals.Lease_Releasing;
  Lease_Released : constant Window_Call_Lease_State :=
    Guiyom.Session_Internals.Lease_Released;
  Lease_Unknown_Release : constant Window_Call_Lease_State :=
    Guiyom.Session_Internals.Lease_Unknown_Release;

  Initial_Fixed_Size_Unsupported : exception;

  type Display_Lifetime_Generation is new Interfaces.Unsigned_64;

  -- Copied provenance only. Registry construction ownership pins the Session,
  -- Runtime and factories; this value neither borrows nor retains a Display.
  type Window_Construction_Typography is record
    source_context    : Context_Access := null;
    identity          : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    source_generation : Display_Lifetime_Generation := 0;
    observation       : Guiyom.Display.Initial_Typography_Observation;
  end record;

  function try_begin_window_construction
    (self          : in out Context;
     policy        : Guiyom.Window_Creation_Policy;
     identity      : out Guiyom.Window_Identity;
     factory       : out Guiyom.Text_Layout_Factory.Factory_Access;
     image_factory : out Guiyom.Image_Resource_Factory.Factory_Access;
     requires_transient : Boolean := False;
     initial_typography : access Window_Construction_Typography := null;
     require_fixed_size : Boolean := False;
     preparation : access Guiyom.Display.Resource_Pool.Window_Preparation := null)
  return Boolean;

  procedure attach_window_object
    (self      : in out Context;
     identity  : Guiyom.Window_Identity;
     object    : Guiyom.Widget.Widget_Access;
     callbacks : Window_Callbacks);

  -- Final Window-native admission: one DR-owned transaction allocates the
  -- current Display handle, publishes its immutable command, and commits the
  -- Registry. The two borrowed scalar slots are never stored. The Window
  -- object is already attached and owns its construction rollback cleanup.
  procedure publish_window_creation
    (self               : in out Context;
     identity           : Guiyom.Window_Identity;
     object             : Guiyom.Widget.Widget_Access;
     assign_handle      : not null access procedure (value : Guiyom.Window_Handle);
     committed          : not null access Boolean;
     title              : Ada.Strings.Unbounded.Unbounded_String;
     initial_client_size : Guiyom.Size;
     policy             : Guiyom.Window_Creation_Policy;
     requires_transient : Boolean;
     initial_typography : access constant Window_Construction_Typography := null;
     require_fixed_size : Boolean := False;
     preparation : access Guiyom.Display.Resource_Pool.Window_Preparation := null);

  procedure abort_window_construction
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access);

  procedure acquire_window_call
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : out Guiyom.Widget.Widget_Access;
     lease    : out Window_Call_Lease);

  function try_acquire_window_dispatch
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : out Guiyom.Widget.Widget_Access;
     lease    : out Window_Call_Lease) return Boolean;

  procedure release_window_call (lease : in out Window_Call_Lease);

  procedure validate_window_call_lease
    (lease  : Window_Call_Lease;
     object : Guiyom.Widget.Widget_Access);

  function window_listener_dispatch_allowed
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access) return Boolean;

  procedure retire_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     already_retiring_ok : Boolean := False);

  procedure register_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access);

  procedure unregister_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access);

  procedure register_modal_window
    (self          : in out Context;
     identity      : Guiyom.Window_Identity;
     object        : Guiyom.Widget.Widget_Access;
     modal         : Boolean);

  procedure wake_ordinary_presentation (self : in out Context);

  procedure commit_window_visibility
    (self : in out Context;
     identity : Guiyom.Window_Identity;
     object : Guiyom.Widget.Widget_Access;
     visible : Boolean;
     result : in out Guiyom.Session_Internals.Window_Visibility_Commit;
     retire_input : access procedure (token : Guiyom.Widget.Lock_Token) := null);

  procedure clear_modal_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity);

  procedure ensure_terminal_destroy_authority
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision);

  procedure repair_deferred_window_schedules (self : in out Context);
  procedure drain_deferred_window_reclaims_if_idle (self : in out Context);
  procedure require_window_registry_quiescent (self : in out Context);

  function to_context is new Ada.Unchecked_Conversion
    (System.Address, Context_Access);

  function to_address is new Ada.Unchecked_Conversion
    (Context_Access, System.Address);

  procedure append_command
    (self : in out Context;
     cmd  : Guiyom.Display_Commands.Command_Access);

  function get_display (self : Context)
  return access Guiyom.Display.Context'class;

  function get_text_layout_factory (self : Context)
  return Guiyom.Text_Layout_Factory.Factory_Access;

  function get_image_resource_factory (self : Context)
  return Guiyom.Image_Resource_Factory.Factory_Access;

  procedure enqueue_event
    (self  : in out Context;
     event : Guiyom.Events.Event);

  procedure enqueue_event
    (self    : in out Context;
     event   : Guiyom.Events.Event;
     success : out Boolean);

  procedure dequeue_event
    (self  : in out Context;
     event : out Guiyom.Events.Event;
     found : out Boolean);

  procedure submit_render
    (self : in out Context;
     job  : in out Guiyom.Renderer.Render_Job);

  procedure submit_render
    (self      : in out Context;
     job       : in out Guiyom.Renderer.Render_Job;
     submitted : out Boolean);

  function request_window_visual_opportunity
    (self     : in out Context;
     identity : Guiyom.Window_Identity) return Boolean;

  procedure cancel_deferred_render
    (self   : in out Context;
     handle : Guiyom.Window_Handle);

  -- Optional receipt commits at queue append, before the wakeup tail.
  procedure enqueue_widget_reclaim
    (self   : in out Context;
     widget : Guiyom.Widget.Widget_Access;
     transferred : access Boolean := null);

  -- Target-selected Event Source adapters use these internal processing
  -- opportunity primitives without exposing native wait handles publicly.
  function get_event_queue_native_handle (self : in out Context)
  return System.Address;

  procedure process_event_queue_opportunity (self : in out Context);

  -- Internal full-replacement admission, shared with its deterministic fixture.
  procedure process_system_error (self : in out Context);
  procedure begin_initialization (object : in out Context);
  procedure quarantine_teardown (object : in out Context);

  -- Publishes one already-due Window-local temporal obligation. The Window
  -- identity is generation checked at targeted dispatch; this path never
  -- becomes FIFO event payload or GUI authority.
  function request_window_temporal_opportunity
    (self     : in out Context;
     identity : Guiyom.Window_Identity) return Boolean;

  function request_window_temporal_deadline
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     deadline : Ada.Real_Time.Time) return Boolean;

  function has_window_temporal_pending
    (self : in out Context) return Boolean;

  procedure request_maintenance_wakeup (self : in out Context);

  -- Implementation-only Clipboard service entrypoints.  The eventual
  -- application surface is extracted only after native vertical slices prove
  -- the lifetime and result model.
  function clipboard_capabilities (self : in out Context)
  return Guiyom.Protocol.Clipboard.Capabilities;

  procedure clipboard_set_text
    (self   : in out Context;
     text   : String;
     result : out Guiyom.Protocol.Clipboard.Submission_Result);

  procedure clipboard_clear
    (self   : in out Context;
     result : out Guiyom.Protocol.Clipboard.Submission_Result);

  procedure clipboard_request_text
    (self      : in out Context;
     callback  : Guiyom.Protocol.Clipboard.Text_Completion_Callback;
     user_data : System.Address;
     request   : out Guiyom.Protocol.Clipboard.Request_Id;
     result    : out Guiyom.Protocol.Clipboard.Submission_Result);

  function clipboard_cancel_request
    (self    : in out Context;
     request : Guiyom.Protocol.Clipboard.Request_Id) return Boolean;

  procedure clipboard_set_changed_callback
    (self      : in out Context;
     callback  : Guiyom.Protocol.Clipboard.Changed_Callback;
     user_data : System.Address;
     result    : out Guiyom.Protocol.Clipboard.Submission_Result);

  procedure clipboard_clear_changed_callback (self : in out Context);

  procedure quarantine_from_window_registry (self : in out Context);
  procedure process_maintenance_opportunity (self : in out Context);

  -- [Lock-Free] Type designated for atomic issuance of event sequences.
  type Atomic_Sequence is new Interfaces.Unsigned_64;
  pragma atomic (Atomic_Sequence);

  -- Access type for polymorphic display handling.
  type Display_Access is access all Guiyom.Display.Context'class;
  -- Existing release-owner phase receipt, under DR or exclusive teardown.
  -- The pointer is identity only, never an additional storage owner. Retained
  -- storage retries must not repeat preparation or overwrite final diagnostics.
  type Display_Preparation_Receipt is record
    instance : Display_Access := null;
    diagnostics : Guiyom.Display.Release_Diagnostic_Snapshot := (others => <>);
    diagnostics_published : Boolean := False;
  end record;


  -- Borrowed per-Session test observer. Installed only by an exclusive test
  -- fixture; its environment outlives each observed About construction.
  type Initial_About_Observer_Access is access procedure
    (owner : Guiyom.Widget.Widget_Access; identity : Guiyom.Window_Identity);

  type Display_Startup_Hook_Access is access procedure
    (display : in out Guiyom.Display.Context'class);

  -- Background task that schedules display backend recovery attempts.
  task type Display_Recovery_Task (parent : access Context) is
    entry start (success : out Boolean);
    entry stop;
  end Display_Recovery_Task;

  type Display_Recovery_Task_Access is access all Display_Recovery_Task;

  protected type Recovery_Publish_Test_Gate is
    procedure reset;
    procedure request_pause;
    procedure arrive_before_publish (must_wait : out Boolean);
    entry wait_until_paused;
    entry wait_until_resumed;
    procedure resume;
    procedure note_finalization_requested;
    entry wait_until_finalization_requested;
  private
    pause_requested        : Boolean := False;
    paused                 : Boolean := False;
    finalization_requested : Boolean := False;
  end Recovery_Publish_Test_Gate;

  protected type Terminal_Authority_Operation_Gate is
    procedure reset;
    procedure begin_operation;
    procedure finish_operation;
    function active_count return Natural;
    entry wait_until_idle;
  private
    count : Natural := 0;
  end Terminal_Authority_Operation_Gate;

  use type Guiyom.Widget.Widget_Access;

  NULL_WINDOW_CALLBACKS : constant Window_Callbacks :=
    (cancel_presentation => null,
     dispatch_event       => null,
     dispatch_temporal    => null,
     dispatch_visual      => null,
     commit_text          => null,
     capture_text_target  => null,
     apply_text_transaction => null,
     capture_snapshot     => null,
     clear_binding      => null,
     cleanup_step       => null,
     request_reclaim    => null,
     commit_modal_state => null,
     commit_visibility => null);

  package Widget_GC_Vectors is new Ada.Containers.Vectors
    (index_type   => Positive,
     element_type => Guiyom.Widget.Widget_Access);

  type Widget_GC_Test_Failure is
    (No_GC_Failure, Before_GC_Append, After_GC_Transfer);

  type Widget_GC_Context is limited record
    failure_for_test : Widget_GC_Test_Failure := No_GC_Failure;
    mutex           : Guiyom.Mutex;
    pending         : Widget_GC_Vectors.Vector;
    processing      : Widget_GC_Vectors.Vector;
    processing_next : Positive := 1;
    processing_left : Natural := 0;
    current         : Guiyom.Widget.Widget_Access := null;
    current_consumed : aliased Boolean := False;
    draining        : Boolean := False;
    faulted         : Boolean := False;
    failure         : Ada.Exceptions.Exception_Occurrence;
    -- Only the active drain writes current_consumed outside mutex. Other
    -- readers must first establish not draining under mutex. Current remains
    -- outstanding work throughout a consumed hold's callback/free tail.
  end record;

  procedure process_widget_gc (self : in out Context);

  function widget_gc_pending_count (self : in out Context) return Natural;

  procedure process_widget_gc_for_test (self : in out Context);

  function widget_gc_pending_count_for_test (self : in out Context)
  return Natural;

  subtype Window_Registry_Index is Positive
    range 1 .. Guiyom.MAX_WINDOW_HANDLES;
  subtype Optional_Window_Registry_Index is Natural
    range 0 .. Guiyom.MAX_WINDOW_HANDLES;

  type Window_Registry_Entry is record
    state : Guiyom.Protocol.Window_Lifecycle.Registry_State :=
      Guiyom.Protocol.Window_Lifecycle.Empty;
    generation : Interfaces.Unsigned_32 := 1;
    object : Guiyom.Widget.Widget_Access := null;
    callbacks : Window_Callbacks;
    active_call_count : Natural := 0;
    -- A failed release may have left the physical retain in either state.
    -- This barrier is terminal and is never retried or decremented.
    unknown_physical_retain_barrier_count : Natural := 0;
    cleanup_in_progress : Boolean := False;
    cleanup_waiting : Boolean := False;
    cleanup_progress_notified : Boolean := False;
    cleanup_kind : Guiyom.Protocol.Window_Lifecycle.Cleanup_Kind :=
      Guiyom.Protocol.Window_Lifecycle.No_Cleanup;
    cleanup_claim_id : Interfaces.Unsigned_64 := 0;
    cleanup_work_queued : Boolean := False;
    cleanup_work_schedule_id : Interfaces.Unsigned_64 := 0;
    cleanup_work_next : Optional_Window_Registry_Index := 0;
    construction_retain_owned : Boolean := False;
    retirement_retain_owned : Boolean := False;
    cleanup_phase : Guiyom.Protocol.Window_Lifecycle.Cleanup_Phase :=
      Guiyom.Protocol.Window_Lifecycle.Destroy_Not_Started;
    cleanup_failed : Boolean := False;
    cleanup_quarantined : Boolean := False;
    failure_code : Integer := 0;
    next_free : Optional_Window_Registry_Index := 0;
    construction_owner_active : Boolean := False;
    cleanup_disposition : Guiyom.Protocol.Window_Lifecycle.Cleanup_Disposition
                        :=
      Guiyom.Protocol.Window_Lifecycle.Direct_Reclaim;
    deferred_schedule_id : Interfaces.Unsigned_64 := 0;
    deferred_schedule_published : Boolean := False;
    terminal_destroy_enqueued : Boolean := False;
    terminal_destroy_handle : Guiyom.Window_Handle :=
      Guiyom.NULL_WINDOW_HANDLE;
    terminal_destroy_revision :
      Guiyom.Protocol.Window_Control.Control_Revision :=
        Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION;
    final_release_state : Guiyom.Protocol.Window_Lifecycle.Pending_Release_State
                        :=
      Guiyom.Protocol.Window_Lifecycle.No_Release;
    diagnostic_object_address : System.Address := System.NULL_ADDRESS;
  end record;
  type Window_Registry_Array is array (Window_Registry_Index)
    of Window_Registry_Entry;
  type Window_Identity_Array is array (Window_Registry_Index)
    of Guiyom.Window_Identity;

  type Window_Targeted_Work_Kind is (Temporal_Work, Visual_Work);
  subtype Window_Targeted_Work_Node_Index is Positive range
    1 .. Guiyom.MAX_WINDOW_HANDLES * 2;
  subtype Optional_Window_Targeted_Work_Node_Index is Natural range
    0 .. Guiyom.MAX_WINDOW_HANDLES * 2;
  type Window_Blocking_Credit_State is
    (No_Blocking_Credit, Waiting_Blocking_Credit, Reserved_Blocking_Credit);
  type Window_Targeted_Work_Entry is record
    -- Independent of targeted identity/next; blocking_work_mutex owns these.
    blocking_credit_identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    blocking_credit_previous : Optional_Window_Targeted_Work_Node_Index := 0;
    blocking_credit_next : Optional_Window_Targeted_Work_Node_Index := 0;
    blocking_credit_state : Window_Blocking_Credit_State := No_Blocking_Credit;
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    next     : Optional_Window_Targeted_Work_Node_Index := 0;
  end record;
  type Window_Targeted_Work_Array is array (Window_Targeted_Work_Node_Index)
    of Window_Targeted_Work_Entry;
  type Window_Targeted_Work_Node_Array is array (Window_Targeted_Work_Kind)
    of Optional_Window_Targeted_Work_Node_Index;
  type Window_Targeted_Work_Count_Array is array (Window_Targeted_Work_Kind)
    of Natural range 0 .. Guiyom.MAX_WINDOW_HANDLES;

  type Window_Registry_Boolean_Array is array (Window_Registry_Index)
    of Boolean;
  type Window_Temporal_Deadline_Array is array (Window_Registry_Index)
    of Ada.Real_Time.Time;
  subtype Window_Temporal_Heap_Index is Positive range
    1 .. Guiyom.MAX_WINDOW_HANDLES;
  subtype Optional_Window_Temporal_Heap_Index is Natural range
    0 .. Guiyom.MAX_WINDOW_HANDLES;
  type Window_Temporal_Heap_Array is array (Window_Temporal_Heap_Index)
    of Window_Registry_Index;
  type Window_Temporal_Heap_Position_Array is array (Window_Registry_Index)
    of Optional_Window_Temporal_Heap_Index;

  -- Thread-safe fixed-capacity min-heap for Window-local temporal work.
  -- Producers never rendezvous with the scheduler task. Update/pop cost is
  -- O(log MAX_WINDOW_HANDLES), next-deadline observation is O(1), and all
  -- storage is Session-owned and allocation-free after Context construction.
  protected type Window_Temporal_Deadline_State is
    procedure reset;
    procedure schedule
      (identity : Guiyom.Window_Identity;
       deadline : Ada.Real_Time.Time;
       accepted : out Boolean);
    procedure snapshot_next
      (deadline       : out Ada.Real_Time.Time;
       found          : out Boolean;
       stop_requested : out Boolean);
    procedure take_due
      (now      : Ada.Real_Time.Time;
       identity : out Guiyom.Window_Identity;
       found    : out Boolean);
    procedure request_stop;
    function pending_count return Natural;
    entry wait_for_change;
  private
    identities : Window_Identity_Array :=
      [others => Guiyom.NULL_WINDOW_IDENTITY];
    deadlines : Window_Temporal_Deadline_Array :=
      [others => Ada.Real_Time.Time_Last];
    heap : Window_Temporal_Heap_Array :=
      [others => Window_Registry_Index'first];
    positions : Window_Temporal_Heap_Position_Array :=
      [others => 0];
    heap_count     : Natural range 0 .. Guiyom.MAX_WINDOW_HANDLES := 0;
    change_pending : Boolean := False;
    stopping       : Boolean := False;
  end Window_Temporal_Deadline_State;

  task type Window_Temporal_Deadline_Task (parent : access Context);

  type Window_Temporal_Deadline_Task_Access is
    access all Window_Temporal_Deadline_Task;

  type Deferred_Window_Ticket is record
    state : Guiyom.Protocol.Window_Lifecycle.Deferred_Ticket_State :=
      Guiyom.Protocol.Window_Lifecycle.Empty;
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    generation : Interfaces.Unsigned_32 := 0;
    cleanup_kind : Guiyom.Protocol.Window_Lifecycle.Cleanup_Kind :=
      Guiyom.Protocol.Window_Lifecycle.No_Cleanup;
    schedule_id : Interfaces.Unsigned_64 := 0;
    next_ready : Optional_Window_Registry_Index := 0;
  end record;
  type Deferred_Window_Ticket_Array is array (Window_Registry_Index)
    of Deferred_Window_Ticket;

  type Pending_Terminal_Destroy_Entry is record
    state : Guiyom.Protocol.Window_Lifecycle.Pending_Terminal_Destroy_State :=
      Guiyom.Protocol.Window_Lifecycle.Empty;
    origin : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    revision : Guiyom.Protocol.Window_Control.Control_Revision :=
      Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION;
    schedule_id : Interfaces.Unsigned_64 := 0;
    next_ready : Optional_Window_Registry_Index := 0;
    next_free : Optional_Window_Registry_Index := 0;
  end record;
  type Pending_Terminal_Destroy_Array is array (Window_Registry_Index)
    of Pending_Terminal_Destroy_Entry;

  -- A transferred Destroy command can be replaced by a newer DCTR snapshot
  -- before EBRA consumes it. The Session therefore retains the highest
  -- retired native generation per Display resource slot across reconnects.
  -- Protected by display_recovery_mutex; no additional queue or executor.
  type Native_Retirement_Watermark is record
    generation : Interfaces.Unsigned_32 := 0;
    revision   : Guiyom.Protocol.Window_Control.Control_Revision :=
      Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION;
  end record;
  type Native_Retirement_Watermark_Array is array
    (Guiyom.Display.Slot_Index range
      1 .. Guiyom.Display.Slot_Index(Guiyom.MAX_WINDOW_HANDLES))
    of Native_Retirement_Watermark;

  type Clipboard_Request_State is
    (Clipboard_No_Request,
     Clipboard_Request_Pending,
     Clipboard_Request_In_Flight,
     Clipboard_Completion_Pending);

  type Initialization_Phase is
    (Uninitialized,
     Default_Runtime_Prepared,
     Runtime_Lease_Ready,
     Channels_Ready,
     Display_Ready,
     Renderer_Ready,
     Running);

  type Session_Teardown_Mode is
    (No_Teardown,
     Normal_Finalize,
     Initialization_Rollback);

  -- The value names the next teardown operation to execute.  A successful
  -- operation advances the value before another operation can begin.
  type Session_Teardown_Step is
    (Publish_Stop_Gate,
     Quiesce_Recovery_Transition,
     Quiesce_Window_Registry,
     Close_Control_Ingress,
     Stop_Renderer,
     Join_Recovery_Task,
     Join_Window_Temporal_Deadline_Task,
     Join_Blocking_Work,
     Prepare_Display_Release,
     Finalize_Clipboard,
     Release_Display_Instance,
     Release_Display_Channels,
     Finalize_Control_Channel,
     Flush_Widget_GC,
     Finalize_Event_Queue,
     Clear_Typography,
     Release_Provider,
     Teardown_Completed);

  type Window_Registry_Lifecycle_State is
    (Registry_Closed,
     Registry_Open,
     Registry_Native_Stopping,
     Registry_Native_Stopped,
     Registry_Closing,
     Registry_Quarantined);

  -- Session-owned bounded executor for explicitly ownership-controlled internal
  -- work. Job copying moves only stable access values; successful submission
  -- transfers the allocation until terminal cleanup/settlement, which precedes
  -- publication of a pointer-empty worker completion marker.
  BLOCKING_WORKER_COUNT : constant Positive := 2;
  BLOCKING_PENDING_CAPACITY : constant Positive := 8;
  BLOCKING_WORK_CAPACITY : constant Positive :=
    BLOCKING_WORKER_COUNT + BLOCKING_PENDING_CAPACITY;

  type Blocking_Work_Ownership is
    (Owned_Work, Transferred_Work, Settled_Failed_Work, Quarantined_Work);
  type Blocking_Work_Settled_Test_Hook is access procedure;
  type Blocking_Work_Quarantine_Array is array (1 .. BLOCKING_WORK_CAPACITY) of
    Guiyom.Session_Internals.Blocking_Work_Item_Access;

  type Blocking_Work_Job is tagged record
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    owner : Context_Access := null;
    ownership : Blocking_Work_Ownership := Owned_Work;
  end record;

  procedure execute_blocking_work (job : in out Blocking_Work_Job);

  procedure drain_blocking_work_locked
    (self : in out Context;
     callback_failed : in out Boolean);

  procedure shutdown_blocking_work (self : in out Context);

  package Blocking_Workers is new Clair.Worker_Pool
    (Job_Type => Blocking_Work_Job,
     execute  => execute_blocking_work);

  function submit_blocking_work
    (self     : in out Context;
     item     : in out Guiyom.Session_Internals.Blocking_Work_Item_Access;
     accepted : out Boolean) return Clair.Status.Code;

  function request_window_blocking_credit
    (self : in out Context; identity : Guiyom.Window_Identity) return Boolean;
  procedure cancel_window_blocking_credit
    (self : in out Context; identity : Guiyom.Window_Identity);
  function submit_reserved_blocking_work
    (self : in out Context;
     item : in out Guiyom.Session_Internals.Blocking_Work_Item_Access;
     credit : not null access Boolean; accepted : out Boolean) return Clair.Status.Code;
  procedure claim_window_blocking_credit
    (self : in out Context; identity : Guiyom.Window_Identity;
     credit : not null access Boolean; blocking_closed : out Boolean);
  procedure settle_window_blocking_credit
    (self : in out Context; credit : not null access Boolean);
  function take_window_targeted_pending
    (self : in out Context; kind : out Window_Targeted_Work_Kind;
     identity : out Guiyom.Window_Identity) return Boolean;

  procedure close_blocking_work_admission (self : in out Context);
  procedure note_lifecycle_failure_status
    (object : in out Context; status : Clair.Status.Code);

  package Ordinary_Presentation_Storage is new Guiyom.Protected_Storage
    (Guiyom.Display_Channels.Ordinary_Presentation_Control);

  type Context is tagged limited record
    -- Fault setup is exclusive to the test host, never a production producer.
    fail_ordinary_session_wakeup_for_test : Boolean := False;
    ordinary_presentation : Ordinary_Presentation_Storage.Owner;
    -- Stable borrow survives intentional quarantine detachment of storage ownership.
    ordinary_control : Guiyom.Display_Channels.Ordinary_Presentation_Access := null;
    is_initialized : aliased Boolean := False;
    init_phase     : Initialization_Phase := Uninitialized;
    lifecycle_state : Session_Lifecycle_State := Session_Closed;
    teardown_mode : Session_Teardown_Mode := No_Teardown;
    next_teardown_step : Session_Teardown_Step := Teardown_Completed;
    finalize_operation_active : Boolean := False;
    pause_finalize_retryable_for_test : Boolean := False with Atomic;
    finalize_retryable_paused_for_test : Boolean := False with Atomic;
    initialization_operation_active : Boolean := False;
    teardown_error_pending : Boolean := False;
    lifecycle_failure_status : Clair.Status.Code := Clair.Status.OK;
    runtime_owner  : access Guiyom.Runtime.Context := null;
    default_runtime_owner : aliased Guiyom.Default_Runtime.Owner;
    owns_default_runtime  : Boolean := False;
    -- Opaque storage owned only by the legacy Runtime_Fixture child package.
    -- Production Runtime-backed Sessions leave this field null.
    runtime_fixture_storage : System.Address := System.NULL_ADDRESS;
    runtime_lease  : Guiyom.Runtime.Session_Lease;
    -- One Runtime-generation budget is borrowed under runtime_lease. The
    -- Session embeds exactly one waiter because its renderer owns one worker
    -- and therefore at most one blocked immutable render job at a time.
    raster_budget : Guiyom.Raster_Allocation.Budget_Access := null;
    raster_budget_waiter : aliased Guiyom.Raster_Allocation.Waiter;
    diagnostics    : Guiyom.Diagnostics.Context;
    -- Lifecycle writers remain serialized by display_recovery_mutex. Native
    -- text callbacks already borrow their source Display through backend
    -- callback quiescence; one atomic identity read must not wait for recovery,
    -- which may itself be joining that native execution context.
    conn           : Display_Access := null with Atomic;
    prepared_display : Display_Preparation_Receipt;
    -- Monotonic for this Context's full lifetime, including reinitialization.
    -- Initialization exclusion or DR protects writes; readers hold DR.
    -- Zero means no Display has ever been assigned. Never reset at teardown.
    display_lifetime_generation : Guiyom.Session.Display_Lifetime_Generation := 0;
    text_layout_factory :
      Guiyom.Text_Layout_Factory.Factory_Access := null;
    image_resource_factory :
      Guiyom.Image_Resource_Factory.Factory_Access := null;
    user_data      : System.Address  := System.NULL_ADDRESS;

    -- Session-owned Clipboard logical state.  This is a bounded one-write /
    -- one-read-request vertical slice; native state remains Display-owned.
    clipboard_mutex        : Guiyom.Mutex;
    clipboard_source_display : System.Address := System.NULL_ADDRESS;
    clipboard_capability   : Guiyom.Protocol.Clipboard.Capabilities :=
      Guiyom.Protocol.Clipboard.NO_CAPABILITIES;
    clipboard_pending_write : Guiyom.Protocol.Clipboard.Work_Item;
    clipboard_request_phase : Clipboard_Request_State := Clipboard_No_Request;
    clipboard_next_request  : Guiyom.Protocol.Clipboard.Request_Id := 1;
    clipboard_request_id    : Guiyom.Protocol.Clipboard.Request_Id :=
      Guiyom.Protocol.Clipboard.NO_REQUEST_ID;
    clipboard_request_callback :
      Guiyom.Protocol.Clipboard.Text_Completion_Callback := null;
    clipboard_request_user_data : System.Address := System.NULL_ADDRESS;
    clipboard_cancel_requested  : Boolean := False;
    clipboard_completion : Guiyom.Protocol.Clipboard.Completion;
    clipboard_changed_callback :
      Guiyom.Protocol.Clipboard.Changed_Callback := null;
    clipboard_changed_user_data : System.Address := System.NULL_ADDRESS;
    clipboard_changed_pending   : Boolean := False;

    -- Control and Input Queues
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    q_event          : aliased Guiyom.Events.Queue.Context; -- Display -> Main
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;

    -- Session-level synchronization boundaries.
    --
    -- control_mutex serializes control-command submissions from multiple
    -- public GUI API callers into the single DCTR Producer endpoint.
    -- endpoint.  Command_Channel itself remains a bounded producer/consumer
    -- exchange; the session layer provides the multi-caller adaptation.
    --
    -- render_mutex serializes render-buffer acquisition and submission.
    render_mutex  : Guiyom.Mutex;
    control_mutex : Guiyom.Mutex;
    control_ingress_open : Boolean := False;
    pragma atomic (control_ingress_open);

    -- State management for transactional display backend recovery ownership.
    display_recovery_mutex : Guiyom.Mutex;
    display_recovery_task : Display_Recovery_Task_Access := null;
    -- A one-bit due obligation owned by the existing periodic recovery task.
    -- Protected by display_recovery_mutex; independent of ordinary FIFO
    -- admission. The host consumes it on an existing Session opportunity.
    recovery_tick_due : Boolean := False;
    -- Test-only periodic owner wakeup diagnostic, under display_recovery_mutex.
    recovery_tick_timeout_count_for_test : Natural := 0;
    -- Host-owned native continuity boundary. The old Display's queued
    -- native observations are retired at source loss and again after exact
    -- backend shutdown, before replacement resources are made available.
    native_source_invalidated : Boolean := False with Atomic;
    native_input_reset_due    : Boolean := False with Atomic;

    -- Already-due Window-local work is independent of FIFO event payload.
    -- One fixed node exists for each (Window slot, work kind) pair. Publication
    -- is generation-monotonic and coalesced in place; enqueue/dequeue are O(1)
    -- and allocation-free after Context construction.
    targeted_work_mutex   : Guiyom.Mutex;
    targeted_work         : Window_Targeted_Work_Array :=
      [others => (identity => Guiyom.NULL_WINDOW_IDENTITY, next => 0, others => <>)];
    targeted_work_head    : Window_Targeted_Work_Node_Array := [others => 0];
    targeted_work_tail    : Window_Targeted_Work_Node_Array := [others => 0];
    targeted_work_count   : Natural range
      0 .. Guiyom.MAX_WINDOW_HANDLES * 2 := 0;
    targeted_kind_count   : Window_Targeted_Work_Count_Array := [others => 0];
    targeted_turn         : Boolean := False;
    targeted_visual_turn  : Boolean := False;

    window_temporal_deadlines : Window_Temporal_Deadline_State;
    window_temporal_deadline_task_mutex : Guiyom.Mutex;
    window_temporal_deadline_task :
      Window_Temporal_Deadline_Task_Access := null;
    is_recovering : Boolean := False;
    pragma atomic (is_recovering);
    is_finalizing : Boolean := False;
    pragma atomic (is_finalizing);
    recovery_dispatch_epoch : Interfaces.Unsigned_64 := 0;
    last_recovery_attempt_epoch : Interfaces.Unsigned_64 :=
      Interfaces.Unsigned_64'last;
    recovery_publish_test_barrier : Recovery_Publish_Test_Gate;
    -- Test-only interleaving: admission is complete, but Widget construction
    -- has not yet reached Display allocation. Never pauses under owner locks.
    pause_window_construction_for_test : Boolean := False with Atomic;
    window_construction_paused_for_test : Boolean := False with Atomic;

    -- Dedicated bounded renderer context with one worker task.
    renderer : aliased Guiyom.Renderer.Context;
    renderer_stop_requested : Boolean := False;
    pragma atomic (renderer_stop_requested);

    -- Lazily initialized bounded blocking-work owner.  It is Session-local so
    -- a stalled operation cannot consume worker capacity from another Session.
    blocking_work_mutex       : Guiyom.Mutex;
    blocking_worker_pool      : Blocking_Workers.Context;
    blocking_worker_pool_initialized : Boolean := False;
    -- Counts logical item ownership, not transient completed handoff markers.
    blocking_work_outstanding : Natural range 0 .. BLOCKING_WORK_CAPACITY := 0;
    -- Fixed ownership retention, not a retry/work queue. Failed cancellation
    -- closes this executor and prevents Session storage release.
    blocking_work_quarantine : Blocking_Work_Quarantine_Array := [others => null];
    blocking_work_quarantined : Natural range 0 .. BLOCKING_WORK_CAPACITY := 0;
    blocking_work_reserved : Natural range 0 .. BLOCKING_WORK_CAPACITY := 0;
    blocking_work_frames : Natural range 0 .. BLOCKING_WORK_CAPACITY := 0;
    blocking_work_waiting : Natural range 0 .. Guiyom.MAX_WINDOW_HANDLES := 0;
    blocking_credit_head : Optional_Window_Targeted_Work_Node_Index := 0;
    blocking_credit_tail : Optional_Window_Targeted_Work_Node_Index := 0;
    blocking_work_closed : Boolean := False;
    blocking_work_failure_pending : Boolean := False;
    blocking_work_after_settle_for_test : Blocking_Work_Settled_Test_Hook := null;

    -- Per-session deferred widget storage reclamation.
    widget_gc : Widget_GC_Context;

    pending_display_channels : Guiyom.Display_Channels.Bundle_Access := null;

    -- Bounded DCTR snapshot retry state. Publication-capacity retry is resumed
    -- only by the Command Channel's exact consumer-progress edge. Snapshot
    -- construction resource failure uses the existing periodic recovery owner;
    -- it never relies on a capacity edge that construction could not arm.
    is_snapshot_pending : Boolean := False;
    pragma atomic (is_snapshot_pending);
    -- True when only snapshot restoration remains, including healthy-Display
    -- construction retries. False with is_recovering means full reconnect owns
    -- snapshot admission.
    snapshot_retry_on_recovery_tick : Boolean := False;

    window_finalize_mutex : Guiyom.Mutex;
    window_registry_mutex : Guiyom.Mutex;
    window_registry_state : Window_Registry_Lifecycle_State := Registry_Closed;
    window_cleanup_admission_open : Boolean := False;
    pragma atomic (window_cleanup_admission_open);
    window_registry : Window_Registry_Array;
    window_free_head : Optional_Window_Registry_Index := 0;
    next_cleanup_claim_id : Interfaces.Unsigned_64 := 1;
    waiting_cleanup_count : Natural range 0 .. Guiyom.MAX_WINDOW_HANDLES := 0;
    pause_cleanup_wait_for_test : Boolean := False with Atomic;
    cleanup_wait_paused_for_test : Boolean := False with Atomic;

    next_cleanup_work_schedule_id : Interfaces.Unsigned_64 := 1;
    cleanup_work_head : Optional_Window_Registry_Index := 0;
    cleanup_work_tail : Optional_Window_Registry_Index := 0;
    cleanup_work_count : Natural := 0;
    next_deferred_schedule_id : Interfaces.Unsigned_64 := 1;
    -- Used when a failed lease return can no longer be matched to its slot.
    unknown_window_physical_retain_barrier_count : Natural := 0;

    z_mutex : Guiyom.Mutex;
    z_bottom : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    z_top : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    z_below : Window_Identity_Array := [others => Guiyom.NULL_WINDOW_IDENTITY];
    z_above : Window_Identity_Array := [others => Guiyom.NULL_WINDOW_IDENTITY];
    z_linked : Window_Registry_Boolean_Array := [others => False];

    -- Event routing modal gate is an identity, never a Window pointer.
    modal_target : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;

    active_z_dispatch_snapshot_count : Natural := 0;
    z_dispatch_admission_open : Boolean := False;
    z_reclaim_in_progress : Boolean := False;
    deferred_window_tickets : Deferred_Window_Ticket_Array
                            := [others => (others => <>)];
    deferred_window_ticket_count : Natural := 0;
    deferred_window_ready_head : Optional_Window_Registry_Index := 0;
    deferred_window_ready_tail : Optional_Window_Registry_Index := 0;

    -- Durable terminal destroy authority.  This table is protected by
    -- display_recovery_mutex (DR); enqueue acquires control_mutex (C) only in
    -- the documented DR -> C order.
    pending_terminal_destroy : Pending_Terminal_Destroy_Array
                             := [others => (others => <>)];
    native_retirement_watermarks : Native_Retirement_Watermark_Array :=
      [others => (others => <>)];
    pending_terminal_free_head : Optional_Window_Registry_Index := 0;
    pending_terminal_ready_head : Optional_Window_Registry_Index := 0;
    pending_terminal_ready_tail : Optional_Window_Registry_Index := 0;
    pending_terminal_destroy_count : Natural := 0;
    next_pending_terminal_schedule_id : Interfaces.Unsigned_64 := 1;
    terminal_authority_operations : Terminal_Authority_Operation_Gate;

    maintenance_mutex : Guiyom.Mutex;
    maintenance_operation_active : Boolean := False;
    maintenance_reschedule_requested : Boolean := False;
    maintenance_wakeup_pending : Boolean := False;
    maintenance_wakeup_generation : Interfaces.Unsigned_64 := 0;

    -- Causality guard: Internal sequence trackers to overcome operating system
    -- timestamp overflow limitations.
    -- Note: Two's complement overflow protection is intentionally omitted
    -- to optimize performance, as a 64-bit integer provides sufficient
    -- longevity.
    global_event_seq : aliased Atomic_Sequence := 0;
    latest_event_seq : Interfaces.Unsigned_64 := 0;
    last_state_seq   : Interfaces.Unsigned_64 := 0;
    -- Test-only fault injection.  Production code does not set this flag.
    display_startup_hook_for_test : Display_Startup_Hook_Access := null;
    initial_about_observer_for_test : Initial_About_Observer_Access := null;
    pause_display_finalization_for_test : Boolean := False;
    pragma atomic (pause_display_finalization_for_test);
    display_finalization_paused_for_test : Boolean := False;
    pragma atomic (display_finalization_paused_for_test);

    -- Test-only race injection for Z-order snapshot dispatch.
    z_dispatch_race_target_for_test : Guiyom.Window_Identity :=
      Guiyom.NULL_WINDOW_IDENTITY;

    -- Test-only counters for validating the dispatch snapshot lifetime
    -- protocol.  They are not production diagnostics.
    deferred_window_reclaim_count_for_test  : Natural := 0;
    completed_window_reclaim_count_for_test : Natural := 0;

  end record;

end Guiyom.Session;

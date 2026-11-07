-- ============================================================================
-- guiyom-display-drm.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
with Interfaces;
with Interfaces.C;
with Clair.IO;
with Clair.Status;
with Guiyom.Display_Factory;
with Guiyom.Display_Provider;
with Guiyom.Events;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Lifecycle;
private with Guiyom.Raster_Allocation;

package Guiyom.Display.DRM is

  use type Interfaces.C.int;

  -- A known native device/mode initialization outage is an external Display
  -- failure, not a Session ownership or lifecycle contract violation.
  Device_Initialization_Error : exception renames Guiyom.Display.External_Failure;
  Presentation_Error          : exception;

  type Provider_Owner is limited private;

  -- The host serializes create, borrowed-access publication, and destroy for
  -- one Owner.  A borrowed Provider access must not race Owner destruction.

  --! summary: Creates one independently owned DRM Display Provider object.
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
  new Guiyom.Display.Context with private;

  overriding function query_initial_typography (self : in out Context)
  return Guiyom.Display.Initial_Typography_Observation;

  overriding procedure startup_backend (self : in out Context);
  overriding procedure shutdown_backend (self : in out Context);
  overriding procedure complete_shutdown (self : in out Context);

  overriding function create_window
    (self                : in out Context;
     attempt : Guiyom.Display.Native_Creation_Attempt;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
  return Guiyom.Display.Native_Creation_Outcome;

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

  overriding procedure request_active_focus
    (self      : in out Context;
     handle    : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0);

  overriding procedure present
    (self       : in out Context;
     handle     : Guiyom.Window_Handle;
     buffer_idx : Guiyom.Frame_Index);

  overriding function get_fd (self : Context) return Clair.IO.Descriptor;

  overriding procedure dispatch_events (self : in out Context);
  overriding procedure request_shutdown (self : in out Context);
  overriding procedure sever_connection (self : in out Context);

  overriding procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address);

  overriding function get_backend_crash_count (self : Context) return Natural;

  overriding function get_callback_boundary_failure_count (self : Context)
  return Natural;

  overriding function get_fatal_notification_failure_count (self : Context)
  return Natural;

  overriding procedure record_terminal_failure
    (self   : in out Context;
     code   : Integer;
     is_new : out Boolean);

  overriding function get_terminal_failure (self : Context)
  return Guiyom.Display.Terminal_Failure_Snapshot;

  overriding function get_teardown_diagnostics (self : Context)
  return Guiyom.Display.Teardown_Diagnostic_Snapshot;

  overriding procedure acknowledge_terminal_failure
    (self       : in out Context;
     generation : Interfaces.Unsigned_64);

  -- Internal native-input handlers used only by the Guiyom.C DRM callback
  -- adapter.  The public C ABI remains owned by Guiyom.C.DRM_Callbacks.
  procedure handle_native_mouse_motion
    (context   : System.Address;
     x         : Interfaces.C.int;
     y         : Interfaces.C.int;
     timestamp : Interfaces.Unsigned_64);

  procedure handle_native_mouse_button
    (context         : System.Address;
     pressed         : Interfaces.C.int;
     button          : Interfaces.C.int;
     x               : Interfaces.C.int;
     y               : Interfaces.C.int;
     standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64;
     timestamp       : Interfaces.Unsigned_64);

  procedure handle_native_mouse_wheel
    (context   : System.Address;
     delta_x   : Interfaces.C.int;
     delta_y   : Interfaces.C.int;
     x         : Interfaces.C.int;
     y         : Interfaces.C.int;
     timestamp : Interfaces.Unsigned_64);

  procedure handle_native_key
    (context         : System.Address;
     pressed         : Interfaces.C.int;
     code            : Interfaces.C.int;
     keyval          : Interfaces.Unsigned_32;
     standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64;
     timestamp       : Interfaces.Unsigned_64);


  -- Internal C-to-Ada raster-budget callbacks used only while the DRM backend
  -- owns its native startup/cleanup sequence. No exception crosses this ABI.
  function handle_native_raster_reserve_available
    (context        : System.Address;
     buffer_index   : Interfaces.C.int;
     minimum_amount : Interfaces.Unsigned_64) return Interfaces.C.int;

  function handle_native_raster_commit_exact
    (context      : System.Address;
     buffer_index : Interfaces.C.int;
     exact_amount : Interfaces.Unsigned_64) return Interfaces.C.int;

private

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

  function build_key_data
    (code            : Interfaces.C.int;
     keyval          : Interfaces.Unsigned_32;
     standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64)
     return Guiyom.Events.Key_Event;

  subtype Native_Mask is Interfaces.Unsigned_64;

  type Native_Test_Plan is record
    enabled              : Interfaces.C.int := 0;
    fail_stage           : Interfaces.C.int := 0;
    fail_code            : Interfaces.C.int := -5;
    poll_failure_code    : Interfaces.C.int := 0;
    force_flip_pending   : Interfaces.C.int := 0;
    cleanup_failure_mask : Native_Mask := 0;
    buffer_size_extra    : Interfaces.Unsigned_64 := 0;
  end record
  with convention => c_pass_by_copy;

  type Native_Diagnostic is record
    lifecycle_state           : Interfaces.C.int := 0;
    primary_failure_stage     : Interfaces.C.int := 0;
    primary_failure_code      : Interfaces.C.int := 0;
    first_cleanup_failure_code : Interfaces.C.int := 0;
    acquired_mask             : Native_Mask := 0;
    released_mask             : Native_Mask := 0;
    cleanup_failure_mask      : Native_Mask := 0;
    cleanup_order_0           : Native_Mask := 0;
    cleanup_order_1           : Native_Mask := 0;
    cleanup_order_2           : Native_Mask := 0;
    cleanup_order_count       : Interfaces.C.int := 0;
    rollback_order_start      : Interfaces.C.int := 0;
    flip_drain_result         : Interfaces.C.int := 0;
    restore_attempted         : Interfaces.C.int := 0;
    restore_result            : Interfaces.C.int := 0;
    unreleased_mask           : Native_Mask := 0;
  end record
  with convention => c_pass_by_copy;

  type Diagnostic_Snapshot is record
    native                     : Native_Diagnostic;
    terminal_failure           : Guiyom.Display.Terminal_Failure_Snapshot;
    backend_task_crash_count   : Natural := 0;
    callback_failure_count     : Natural := 0;
    notification_failure_count : Natural := 0;
  end record;

  protected type Diagnostic_Control is
    procedure reset_native;
    procedure publish_native (snapshot_value : Native_Diagnostic);
    procedure record_fatal
      (code   : Integer;
       is_new : out Boolean);
    procedure acknowledge_fatal (generation : Interfaces.Unsigned_64);
    procedure record_backend_task_crash;
    procedure record_callback_failure;
    procedure record_notification_failure;
    function snapshot return Diagnostic_Snapshot;
  private
    value : Diagnostic_Snapshot;
    terminal_generation_exhausted : Boolean := False;
  end Diagnostic_Control;

  type Context_Access is access all Context;
  -- Native/backend callback addresses alias the original Ada Context.
  -- Do not let optimized builds assume otherwise when dereferencing.
  pragma No_Strict_Aliasing (Context_Access);

  task type Backend_Task (parent : access Context) is
    entry start (success : out Boolean);
    entry stop;
  end Backend_Task;

  type Backend_Task_Access is access all Backend_Task;

  type Context is
  new Guiyom.Display.Context with record
    provider_owner_address : System.Address := System.NULL_ADDRESS;
    backend_task       : Backend_Task_Access := null;
    native_c_context   : System.Address := System.NULL_ADDRESS;
    main_window_handle : Guiyom.Window_Handle
                           := Guiyom.NULL_WINDOW_HANDLE;
    screen_width       : Integer := 0;
    screen_height      : Integer := 0;
    shutdown_requested : Boolean := False;
    pragma atomic (shutdown_requested);
    is_shutdown        : Boolean := False;
    diagnostics        : Diagnostic_Control;
    test_plan          : aliased Native_Test_Plan;
    fail_next_fatal_notification_for_test : Boolean := False;
    pragma atomic (fail_next_fatal_notification_for_test);
    raise_backend_task_exception_for_test : Boolean := False;
    pragma atomic (raise_backend_task_exception_for_test);
    fail_shutdown_after_partial_cleanup_for_test : Boolean := False;
    pragma atomic (fail_shutdown_after_partial_cleanup_for_test);
    scanout_0_raster_reservation : Guiyom.Raster_Allocation.Reservation;
    scanout_1_raster_reservation : Guiyom.Raster_Allocation.Reservation;
  end record;

end Guiyom.Display.DRM;

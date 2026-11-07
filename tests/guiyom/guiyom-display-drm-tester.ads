-- ============================================================================
-- guiyom-display-drm-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;
with Interfaces.C;
with Guiyom.Events;

package Guiyom.Display.DRM.Tester is

  type Startup_Stage is
    (No_Stage,
     Context_Allocation,
     Device_Open,
     Resources_Query,
     Output_Selection,
     Previous_CRTC_Query,
     Previous_Connectors,
     Buffer_0,
     Buffer_1,
     Initial_Modeset,
     Udev_Creation,
     Libinput_Creation,
     Seat_Assignment,
     XKB_Context_Creation,
     XKB_Keymap_Creation,
     XKB_State_Creation,
     DRM_Master_Check);

  type Cleanup_Operation is
    (No_Cleanup,
     Free_Resources,
     Release_XKB_State,
     Release_XKB_Keymap,
     Release_XKB_Context,
     Release_Libinput,
     Release_Udev,
     Drain_Pending_Flip,
     Restore_CRTC,
     Buffer_1_Unmap,
     Buffer_1_Remove_FB,
     Buffer_1_Destroy,
     Buffer_0_Unmap,
     Buffer_0_Remove_FB,
     Buffer_0_Destroy,
     Release_Saved_Connectors,
     Release_Saved_CRTC,
     Close_Device,
     Release_Context_Storage);

  type Lifecycle_Snapshot is record
    lifecycle_state            : Integer := 0;
    primary_failure_stage      : Startup_Stage := No_Stage;
    primary_failure_code       : Integer := 0;
    first_cleanup_failure_code : Integer := 0;
    acquired_mask              : Interfaces.Unsigned_64 := 0;
    released_mask              : Interfaces.Unsigned_64 := 0;
    cleanup_failure_mask       : Interfaces.Unsigned_64 := 0;
    cleanup_order_count        : Natural := 0;
    rollback_order_start       : Natural := 0;
    flip_drain_result          : Integer := 0;
    restore_attempted          : Boolean := False;
    restore_result             : Integer := 0;
    unreleased_mask            : Interfaces.Unsigned_64 := 0;
    terminal_failure           : Guiyom.Display.Terminal_Failure_Snapshot;
    backend_task_crash_count   : Natural := 0;
    callback_failure_count     : Natural := 0;
    notification_failure_count : Natural := 0;
  end record;

  function provider_reference_count (owner : Provider_Owner) return Natural;
  function provider_live_instance_count (owner : Provider_Owner) return Natural;
  function provider_initialization_count (owner : Provider_Owner)
  return Natural;
  function provider_finalization_count (owner : Provider_Owner) return Natural;
  function provider_has_fault (owner : Provider_Owner) return Boolean;

  procedure reset_provider_diagnostics (owner : in out Provider_Owner);

  procedure configure_native_test
    (self                 : in out Context;
     fail_stage           : Startup_Stage := No_Stage;
     failure_code         : Interfaces.C.int := -5;
     cleanup_failure_mask : Interfaces.Unsigned_64 := 0;
     poll_failure_code    : Interfaces.C.int := 0;
     force_flip_pending   : Boolean := False;
     buffer_size_extra    : Interfaces.Unsigned_64 := 0);

  procedure disable_native_test (self : in out Context);

  function cleanup_mask (operation : Cleanup_Operation)
  return Interfaces.Unsigned_64;

  function get_lifecycle_snapshot (self : Context) return Lifecycle_Snapshot;

  function scanout_raster_reserved_bytes_for_test
    (self         : Context;
     buffer_index : Interfaces.C.int)
     return Guiyom.Raster_Allocation_Byte_Count;

  function cleanup_operation_at
    (self  : Context;
     index : Positive) return Cleanup_Operation;

  function cleanup_order_is_reverse_and_unique (self : Context) return Boolean;

  procedure fail_next_fatal_notification (self : in out Context);
  procedure inject_callback_boundary_failure (self : in out Context);
  procedure inject_backend_task_exception (self : in out Context);
  procedure fail_shutdown_after_partial_cleanup_once (self : in out Context);

  procedure inject_terminal_failure
    (self : in out Context;
     code : Integer := -5);

  function wait_for_terminal_failure
    (self         : Context;
     timeout_secs : Duration := 1.0) return Boolean;

  function wait_for_backend_task_crash
    (self         : Context;
     timeout_secs : Duration := 1.0) return Boolean;

  function has_native_context (self : Context) return Boolean;
  function has_backend_task (self : Context) return Boolean;

  function build_key_data_for_test
    (code            : Interfaces.C.int;
     keyval          : Interfaces.Unsigned_32;
     standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64)
     return Guiyom.Events.Key_Event;

  function probe_pointer_modifiers_for_test
    (self    : in out Context;
     window  : Guiyom.Window_Handle;
     phase   : Interfaces.C.int;
     pressed : Boolean) return Boolean;

  function probe_default_alt_modifiers_for_test
    (standard_known  : out Interfaces.Unsigned_32;
     standard_active : out Interfaces.Unsigned_32;
     model_known     : out Interfaces.Unsigned_64;
     model_active    : out Interfaces.Unsigned_64) return Boolean;

end Guiyom.Display.DRM.Tester;

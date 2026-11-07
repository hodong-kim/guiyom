-- ============================================================================
-- guiyom-display-drm-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Real_Time;
with Clair.Status;
with System;

package body Guiyom.Display.DRM.Tester is

  use type Ada.Real_Time.Time;
  use type Clair.Status.Code;
  use type Guiyom.Display_Channels.Bundle_Access;
  use type Interfaces.Unsigned_64;
  use type System.Address;

  function provider_reference_count (owner : Provider_Owner) return Natural is
  begin
    return diagnostic_provider_reference_count (owner);
  end provider_reference_count;

  function provider_live_instance_count (owner : Provider_Owner)
  return Natural is
  begin
    return diagnostic_provider_live_instance_count (owner);
  end provider_live_instance_count;

  function provider_initialization_count (owner : Provider_Owner)
  return Natural is
  begin
    return diagnostic_provider_initialization_count (owner);
  end provider_initialization_count;

  function provider_finalization_count (owner : Provider_Owner)
  return Natural is
  begin
    return diagnostic_provider_finalization_count (owner);
  end provider_finalization_count;

  function provider_has_fault (owner : Provider_Owner) return Boolean is
  begin
    return diagnostic_provider_has_fault (owner);
  end provider_has_fault;

  procedure reset_provider_diagnostics (owner : in out Provider_Owner) is
  begin
    reset_provider_diagnostics_for_test (owner);
  end reset_provider_diagnostics;

  procedure configure_native_test
    (self                 : in out Context;
     fail_stage           : Startup_Stage := No_Stage;
     failure_code         : Interfaces.C.int := -5;
     cleanup_failure_mask : Interfaces.Unsigned_64 := 0;
     poll_failure_code    : Interfaces.C.int := 0;
     force_flip_pending   : Boolean := False;
     buffer_size_extra    : Interfaces.Unsigned_64 := 0) is
  begin
    if self.backend_task /= null or else
       self.native_c_context /= System.NULL_ADDRESS
    then
      raise Program_Error with
        "Guiyom.Display.DRM.Tester: test plan requires an idle instance";
    end if;

    if failure_code >= 0 then
      raise Program_Error with
        "Guiyom.Display.DRM.Tester: failure code must be negative";
    end if;

    self.test_plan :=
      (enabled              => 1,
       fail_stage           =>
         Interfaces.C.int(Startup_Stage'pos (fail_stage)),
       fail_code            => failure_code,
       poll_failure_code    => poll_failure_code,
       force_flip_pending   =>
         Interfaces.C.int(Boolean'pos (force_flip_pending)),
       cleanup_failure_mask => cleanup_failure_mask,
       buffer_size_extra    => buffer_size_extra);
  end configure_native_test;

  procedure disable_native_test (self : in out Context) is
  begin
    if self.backend_task /= null or else
       self.native_c_context /= System.NULL_ADDRESS
    then
      raise Program_Error with
        "Guiyom.Display.DRM.Tester: test plan requires an idle instance";
    end if;

    self.test_plan := (others => <>);
  end disable_native_test;

  function cleanup_mask (operation : Cleanup_Operation)
  return Interfaces.Unsigned_64 is
  begin
    if operation = No_Cleanup then
      return 0;
    end if;

    return Interfaces.Shift_Left
      (Interfaces.Unsigned_64(1), Cleanup_Operation'pos (operation) - 1);
  end cleanup_mask;

  function to_public (value : Diagnostic_Snapshot) return Lifecycle_Snapshot
  is
    stage_position : constant Integer :=
      Integer(value.native.primary_failure_stage);
  begin
    return
      (lifecycle_state            => Integer(value.native.lifecycle_state),
       primary_failure_stage      => Startup_Stage'val (stage_position),
       primary_failure_code       =>
         Integer(value.native.primary_failure_code),
       first_cleanup_failure_code =>
         Integer(value.native.first_cleanup_failure_code),
       acquired_mask              => value.native.acquired_mask,
       released_mask              => value.native.released_mask,
       cleanup_failure_mask       => value.native.cleanup_failure_mask,
       cleanup_order_count        =>
         Natural(value.native.cleanup_order_count),
       rollback_order_start       =>
         Natural(value.native.rollback_order_start),
       flip_drain_result          => Integer(value.native.flip_drain_result),
       restore_attempted          => value.native.restore_attempted /= 0,
       restore_result             => Integer(value.native.restore_result),
       unreleased_mask            => value.native.unreleased_mask,
       terminal_failure           => value.terminal_failure,
       backend_task_crash_count   => value.backend_task_crash_count,
       callback_failure_count     => value.callback_failure_count,
       notification_failure_count => value.notification_failure_count);
  end to_public;

  function get_lifecycle_snapshot (self : Context) return Lifecycle_Snapshot is
  begin
    return to_public (self.diagnostics.snapshot);
  end get_lifecycle_snapshot;

  function scanout_raster_reserved_bytes_for_test
    (self         : Context;
     buffer_index : Interfaces.C.int)
     return Guiyom.Raster_Allocation_Byte_Count is
  begin
    if buffer_index = 0 then
      if Guiyom.Raster_Allocation.is_active
        (self.scanout_0_raster_reservation)
      then
        return Guiyom.Raster_Allocation.reserved_bytes
          (self.scanout_0_raster_reservation);
      end if;
    elsif buffer_index = 1 then
      if Guiyom.Raster_Allocation.is_active
        (self.scanout_1_raster_reservation)
      then
        return Guiyom.Raster_Allocation.reserved_bytes
          (self.scanout_1_raster_reservation);
      end if;
    else
      raise Program_Error with "invalid DRM scanout buffer index";
    end if;
    return 0;
  end scanout_raster_reserved_bytes_for_test;

  function packed_operation
    (value : Native_Diagnostic;
     index : Natural) return Cleanup_Operation
  is
    word  : Interfaces.Unsigned_64;
    shift : Natural;
    code  : Interfaces.Unsigned_64;
  begin
    if index < 8 then
      word := value.cleanup_order_0;
    elsif index < 16 then
      word := value.cleanup_order_1;
    else
      word := value.cleanup_order_2;
    end if;

    shift := (index mod 8) * 8;
    code  := Interfaces.Shift_Right (word, shift) and 16#ff#;
    return Cleanup_Operation'val (Integer(code));
  end packed_operation;

  function cleanup_operation_at
    (self  : Context;
     index : Positive) return Cleanup_Operation
  is
    value : constant Diagnostic_Snapshot := self.diagnostics.snapshot;
  begin
    if index > Natural(value.native.cleanup_order_count) then
      raise Constraint_Error with
        "Guiyom.Display.DRM.Tester: cleanup index is out of range";
    end if;

    return packed_operation (value.native, index - 1);
  end cleanup_operation_at;

  function acquisition_rank (operation : Cleanup_Operation) return Natural is
  begin
    case operation is
      when No_Cleanup | Drain_Pending_Flip =>
        return 0;
      when Release_Context_Storage =>
        return 1;
      when Close_Device =>
        return 2;
      when Free_Resources =>
        return 3;
      when Release_Saved_CRTC =>
        return 4;
      when Release_Saved_Connectors =>
        return 5;
      when Buffer_0_Destroy =>
        return 6;
      when Buffer_0_Remove_FB =>
        return 7;
      when Buffer_0_Unmap =>
        return 8;
      when Buffer_1_Destroy =>
        return 9;
      when Buffer_1_Remove_FB =>
        return 10;
      when Buffer_1_Unmap =>
        return 11;
      when Restore_CRTC =>
        return 12;
      when Release_Udev =>
        return 13;
      when Release_Libinput =>
        return 14;
      when Release_XKB_Context =>
        return 15;
      when Release_XKB_Keymap =>
        return 16;
      when Release_XKB_State =>
        return 17;
    end case;
  end acquisition_rank;

  function cleanup_order_is_reverse_and_unique (self : Context) return Boolean
  is
    value : constant Diagnostic_Snapshot := self.diagnostics.snapshot;
    seen : Interfaces.Unsigned_64 := 0;
    previous_rank : Natural := Natural'last;
    operation : Cleanup_Operation;
    operation_mask : Interfaces.Unsigned_64;
    rank : Natural;
  begin
    if value.native.cleanup_order_count < 0 or else
       value.native.rollback_order_start < 0 or else
       value.native.rollback_order_start > value.native.cleanup_order_count
    then
      return False;
    end if;

    if value.native.rollback_order_start = value.native.cleanup_order_count then
      return True;
    end if;

    for index in Natural(value.native.rollback_order_start) ..
                 Natural(value.native.cleanup_order_count) - 1
    loop
      operation      := packed_operation (value.native, index);
      operation_mask := cleanup_mask (operation);
      if operation_mask /= 0 and then (seen and operation_mask) /= 0 then
        return False;
      end if;
      seen := seen or operation_mask;

      rank := acquisition_rank (operation);
      if rank /= 0 then
        if rank >= previous_rank then
          return False;
        end if;
        previous_rank := rank;
      end if;
    end loop;

    return True;
  end cleanup_order_is_reverse_and_unique;

  procedure fail_next_fatal_notification (self : in out Context) is
  begin
    self.fail_next_fatal_notification_for_test := True;
  end fail_next_fatal_notification;

  procedure inject_callback_boundary_failure (self : in out Context) is
  begin
    self.diagnostics.record_callback_failure;
  end inject_callback_boundary_failure;

  procedure inject_backend_task_exception (self : in out Context) is
  begin
    if self.backend_task = null then
      raise Program_Error with
        "Guiyom.Display.DRM.Tester: backend task is not running";
    end if;
    self.raise_backend_task_exception_for_test := True;
  end inject_backend_task_exception;

  procedure fail_shutdown_after_partial_cleanup_once (self : in out Context) is
  begin
    self.fail_shutdown_after_partial_cleanup_for_test := True;
  end fail_shutdown_after_partial_cleanup_once;

  procedure inject_terminal_failure
    (self : in out Context;
     code : Integer := -5)
  is
    is_new : Boolean;
    status : Clair.Status.Code;
  begin
    self.diagnostics.record_fatal (code, is_new);
    if not is_new or else self.channels = null or else
       self.channels.event_queue = null
    then
      return;
    end if;

    status := Guiyom.Events.Queue.signal (self.channels.event_queue.all);
    if status /= Clair.Status.OK then
      self.diagnostics.record_notification_failure;
    end if;
  end inject_terminal_failure;

  function wait_for_terminal_failure
    (self         : Context;
     timeout_secs : Duration := 1.0) return Boolean
  is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (timeout_secs);
  begin
    loop
      if self.diagnostics.snapshot.terminal_failure.pending then
        return True;
      end if;
      exit when Ada.Real_Time.Clock >= deadline;
      delay 0.001;
    end loop;
    return False;
  end wait_for_terminal_failure;

  function wait_for_backend_task_crash
    (self         : Context;
     timeout_secs : Duration := 1.0) return Boolean
  is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (timeout_secs);
  begin
    loop
      if self.diagnostics.snapshot.backend_task_crash_count > 0 then
        return True;
      end if;
      exit when Ada.Real_Time.Clock >= deadline;
      delay 0.001;
    end loop;
    return False;
  end wait_for_backend_task_crash;

  function has_native_context (self : Context) return Boolean is
  begin
    return self.native_c_context /= System.NULL_ADDRESS;
  end has_native_context;

  function has_backend_task (self : Context) return Boolean is
  begin
    return self.backend_task /= null;
  end has_backend_task;

  function native_probe_default_alt_modifiers_for_test
    (standard_known  : access Interfaces.Unsigned_32;
     standard_active : access Interfaces.Unsigned_32;
     model_known     : access Interfaces.Unsigned_64;
     model_active    : access Interfaces.Unsigned_64) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_drm_probe_default_alt_modifiers_for_test";

  function build_key_data_for_test
    (code            : Interfaces.C.int;
     keyval          : Interfaces.Unsigned_32;
     standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64)
     return Guiyom.Events.Key_Event is
  begin
    return build_key_data
      (code            => code,
       keyval          => keyval,
       standard_known  => standard_known,
       standard_active => standard_active,
       model_known     => model_known,
       model_active    => model_active);
  end build_key_data_for_test;

  function native_probe_pointer_modifiers_for_test
    (context : System.Address;
     phase   : Interfaces.C.int;
     pressed : Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_drm_probe_pointer_modifiers_for_test";

  function probe_pointer_modifiers_for_test
    (self    : in out Context;
     window  : Guiyom.Window_Handle;
     phase   : Interfaces.C.int;
     pressed : Boolean) return Boolean
  is
    previous : constant Guiyom.Window_Handle := self.main_window_handle;
    result : Interfaces.C.int;
  begin
    self.main_window_handle := window;
    result := native_probe_pointer_modifiers_for_test
      (self'address, phase, Boolean'pos (pressed));
    self.main_window_handle := previous;
    return result = 0;
  exception
    when others =>
      self.main_window_handle := previous;
      raise;
  end probe_pointer_modifiers_for_test;

  function probe_default_alt_modifiers_for_test
    (standard_known  : out Interfaces.Unsigned_32;
     standard_active : out Interfaces.Unsigned_32;
     model_known     : out Interfaces.Unsigned_64;
     model_active    : out Interfaces.Unsigned_64) return Boolean
  is
    known  : aliased Interfaces.Unsigned_32 := 0;
    active : aliased Interfaces.Unsigned_32 := 0;
    m_known  : aliased Interfaces.Unsigned_64 := 0;
    m_active : aliased Interfaces.Unsigned_64 := 0;
    result : Interfaces.C.int;
  begin
    result := native_probe_default_alt_modifiers_for_test
      (known'access, active'access, m_known'access, m_active'access);
    standard_known  := known;
    standard_active := active;
    model_known     := m_known;
    model_active    := m_active;
    return result = 0;
  end probe_default_alt_modifiers_for_test;

end Guiyom.Display.DRM.Tester;

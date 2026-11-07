-- ============================================================================
-- guiyom-display-drm.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Channels;
with Guiyom.Display.Command_Execution;
with Guiyom.Display_Commands;
with Ada.Exceptions;
with Ada.Unchecked_Conversion;
with Ada.Unchecked_Deallocation;
with Clair.Log;
with Guiyom.Display_Commands.Channel;
with Guiyom.Provider_Identity.DRM;
with Guiyom.Provider_Identity.Host_Raster;

package body Guiyom.Display.DRM is

  use type Guiyom.Display_Channels.Bundle_Access;

  use type Clair.Status.Code;
  use type Guiyom.Display_Commands.Command_Access;
  use type Guiyom.Display_Factory.Instance_Access;
  use type Guiyom.Raster_Allocation.Budget_Access;
  use type Guiyom.Raster_Allocation.Reservation_Attempt_Result;
  use type Interfaces.Unsigned_64;
  use type System.Address;

  function native_initialize
    (ada_context : System.Address;
     test_plan   : access constant Native_Test_Plan;
     diagnostic  : access Native_Diagnostic) return System.Address
  with import,
       convention => c,
       external_name => "guiyom_drm_init";

  function native_cleanup
    (context    : System.Address;
     diagnostic : access Native_Diagnostic) return Interfaces.C.int
  with import,
       convention => c,
       external_name => "guiyom_drm_cleanup";

  function native_cleanup_partial_for_test
    (context    : System.Address;
     diagnostic : access Native_Diagnostic) return Interfaces.C.int
  with import,
       convention => c,
       external_name => "guiyom_drm_cleanup_partial_for_test";

  function native_poll_events
    (context    : System.Address;
     timeout_ms : Interfaces.C.int) return Interfaces.C.int
  with import,
       convention => c,
       external_name => "guiyom_drm_poll_events";

  function native_flush
    (context : System.Address;
     pixels  : System.Address;
     width   : Interfaces.C.int;
     height  : Interfaces.C.int) return Interfaces.C.int
  with import,
       convention => c,
       external_name => "guiyom_drm_flush";

  function native_get_size
    (context : System.Address;
     width   : access Interfaces.C.int;
     height  : access Interfaces.C.int) return Interfaces.C.int
  with import,
       convention => c,
       external_name => "guiyom_drm_get_size";

  procedure free_display_instance is new Ada.Unchecked_Deallocation
    (object => Guiyom.Display.Context'class,
     name   => Guiyom.Display_Factory.Instance_Access);

  procedure free_provider is new Ada.Unchecked_Deallocation
    (object => Provider_Implementation,
     name   => Provider_Implementation_Access);

  procedure free_backend_task is new Ada.Unchecked_Deallocation
    (object => Backend_Task,
     name   => Backend_Task_Access);

  procedure wait_and_free_backend (backend : in out Backend_Task_Access) is
  begin
    if backend = null then
      return;
    end if;

    while not backend'terminated loop
      delay 0.001;
    end loop;
    free_backend_task (backend);
  end wait_and_free_backend;

  function to_context is new Ada.Unchecked_Conversion
    (source => System.Address,
     target => Context_Access);


  NATIVE_RASTER_OK : constant Interfaces.C.int := 0;
  NATIVE_RASTER_BUDGET_REJECTED : constant Interfaces.C.int := 1;
  NATIVE_RASTER_CONTRACT_FAILURE : constant Interfaces.C.int := 2;

  BUFFER_0_NATIVE_OWNERSHIP : constant Interfaces.Unsigned_64 :=
    Interfaces.Shift_Left (Interfaces.Unsigned_64(1), 5) or
    Interfaces.Shift_Left (Interfaces.Unsigned_64(1), 6) or
    Interfaces.Shift_Left (Interfaces.Unsigned_64(1), 7);
  BUFFER_1_NATIVE_OWNERSHIP : constant Interfaces.Unsigned_64 :=
    Interfaces.Shift_Left (Interfaces.Unsigned_64(1), 8) or
    Interfaces.Shift_Left (Interfaces.Unsigned_64(1), 9) or
    Interfaces.Shift_Left (Interfaces.Unsigned_64(1), 10);

  protected body Diagnostic_Control is

    procedure reset_native is
    begin
      value.native := (others => <>);
    end reset_native;

    procedure publish_native (snapshot_value : Native_Diagnostic) is
    begin
      value.native := snapshot_value;
    end publish_native;

    procedure record_fatal
      (code   : Integer;
       is_new : out Boolean) is
    begin
      is_new := False;
      if value.terminal_failure.pending then
        return;
      end if;

      value.terminal_failure.valid   := True;
      value.terminal_failure.pending := True;
      if value.terminal_failure.generation = Interfaces.Unsigned_64'last then
        terminal_generation_exhausted := True;
      else
        value.terminal_failure.generation :=
          value.terminal_failure.generation + 1;
      end if;
      value.terminal_failure.code := code;
      is_new                      := True;
    end record_fatal;

    procedure acknowledge_fatal (generation : Interfaces.Unsigned_64) is
    begin
      if not terminal_generation_exhausted and then
         value.terminal_failure.pending and then
         value.terminal_failure.generation = generation
      then
        value.terminal_failure.pending := False;
      end if;
    end acknowledge_fatal;

    procedure record_backend_task_crash is
    begin
      if value.backend_task_crash_count < Natural'last then
        value.backend_task_crash_count :=
          value.backend_task_crash_count + 1;
      end if;
    end record_backend_task_crash;

    procedure record_callback_failure is
    begin
      if value.callback_failure_count < Natural'last then
        value.callback_failure_count := value.callback_failure_count + 1;
      end if;
    end record_callback_failure;

    procedure record_notification_failure is
    begin
      if value.notification_failure_count < Natural'last then
        value.notification_failure_count :=
          value.notification_failure_count + 1;
      end if;
    end record_notification_failure;

    function snapshot return Diagnostic_Snapshot is
    begin
      return value;
    end snapshot;

  end Diagnostic_Control;

  function create_provider (owner : in out Provider_Owner)
  return Clair.Status.Code is
  begin
    if owner.provider /= null then
      return Clair.Status.INVALID_STATE;
    end if;

    begin
      owner.provider := new Provider_Implementation;
    exception
      when Storage_Error =>
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end;

    return Clair.Status.OK;
  end create_provider;

  function get_provider (owner : Provider_Owner)
  return Guiyom.Display_Provider.Provider_Access is
  begin
    return Guiyom.Display_Provider.Provider_Access(owner.provider);
  end get_provider;

  function destroy_provider (owner : in out Provider_Owner)
  return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    if owner.provider = null then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    owner.provider.lifecycle_state.begin_destroy (status);
    if status /= Clair.Status.OK then
      return status;
    end if;

    begin
      free_provider (owner.provider);
    exception
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end;
    return Clair.Status.OK;
  end destroy_provider;

  overriding function get_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.DRM.DISPLAY_PROVIDER_ID;
  end get_identity;

  overriding function get_capabilities (self : Provider_Implementation)
  return Guiyom.Display_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return (supports_windowed_targets => True,
            supports_headless_targets => False,
            supports_remote_targets   => False);
  end get_capabilities;

  overriding function get_target_resource_family
    (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.Host_Raster.TARGET_FAMILY_ID;
  end get_target_resource_family;

  overriding function create_instance
    (self     : in out Provider_Implementation;
     instance : out Guiyom.Display_Factory.Instance_Access)
  return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    instance := null;

    self.lifecycle_state.begin_instance_create (status);
    if status /= Clair.Status.OK then
      return status;
    end if;

    begin
      instance := new Context;
      Guiyom.Display.prepare_control_storage (instance.all);
      Context(instance.all).provider_owner_address := self'address;
    exception
      when Storage_Error =>
        free_display_instance (instance);
        self.lifecycle_state.complete_instance_create (False);
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        free_display_instance (instance);
        self.lifecycle_state.complete_instance_create (False);
        return Clair.Status.INTERNAL_ERROR;
    end;

    self.lifecycle_state.complete_instance_create (True);
    return Clair.Status.OK;
  end create_instance;

  overriding function get_terminal_failure_policy
    (self : Provider_Implementation)
  return Guiyom.Display_Factory.Terminal_Failure_Policy
  is
    pragma Unreferenced (self);
  begin
    return Guiyom.Display_Factory.Reconnect;
  end get_terminal_failure_policy;

  overriding function prepare_instance_release
    (self        : in out Provider_Implementation;
     instance    : Guiyom.Display_Factory.Instance_Access;
     diagnostics : out Guiyom.Display.Release_Diagnostic_Snapshot;
     outcome     : out Guiyom.Display_Factory.Release_Preparation_Outcome)
  return Clair.Status.Code is
  begin
    diagnostics := (others => <>);
    outcome     := Guiyom.Display_Factory.Release_Outcome_Unknown;
    if not self.lifecycle_state.is_active then
      return Clair.Status.INVALID_STATE;
    end if;

    if instance = null or else
       not (instance.all in Context'class) or else
       Context(instance.all).provider_owner_address /= self'address
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    Guiyom.Display_Factory.shutdown_and_capture
      (instance, diagnostics, outcome);
    return Clair.Status.OK;
  end prepare_instance_release;

  overriding function release_instance_storage
    (self     : in out Provider_Implementation;
     instance : in out Guiyom.Display_Factory.Instance_Access;
     outcome  : out Guiyom.Display_Factory.Storage_Release_Outcome)
  return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    outcome := Guiyom.Display_Factory.Storage_Retained;
    if instance = null or else
       not (instance.all in Context'class) or else
       Context(instance.all).provider_owner_address /= self'address
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    self.lifecycle_state.begin_instance_release (status);
    if status /= Clair.Status.OK then
      return status;
    end if;

    begin
      free_display_instance (instance);
    exception
      when others =>
        self.lifecycle_state.complete_instance_release (False);
        outcome := Guiyom.Display_Factory.Storage_Outcome_Unknown;
        return Clair.Status.INTERNAL_ERROR;
    end;

    self.lifecycle_state.complete_instance_release (True);
    outcome := Guiyom.Display_Factory.Storage_Consumed;
    return Clair.Status.OK;
  end release_instance_storage;

  overriding function acquire (self : in out Provider_Implementation)
  return Clair.Status.Code
  is
    is_first : Boolean;
    status   : Clair.Status.Code;
  begin
    self.lifecycle_state.begin_acquire (is_first, status);

    if status /= Clair.Status.OK or else not is_first then
      return status;
    end if;

    self.lifecycle_state.complete_acquire (True);
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Provider_Implementation)
  return Clair.Status.Code
  is
    is_last : Boolean;
    status  : Clair.Status.Code;
  begin
    self.lifecycle_state.begin_release (is_last, status);

    if status /= Clair.Status.OK or else not is_last then
      return status;
    end if;

    self.lifecycle_state.complete_release (True);
    return Clair.Status.OK;
  end release;

  function diagnostic_provider_reference_count (owner : Provider_Owner)
  return Natural is
  begin
    if owner.provider = null then
      return 0;
    end if;
    return owner.provider.lifecycle_state.reference_total;
  end diagnostic_provider_reference_count;

  function diagnostic_provider_live_instance_count (owner : Provider_Owner)
  return Natural is
  begin
    if owner.provider = null then
      return 0;
    end if;
    return owner.provider.lifecycle_state.live_instance_total;
  end diagnostic_provider_live_instance_count;

  function diagnostic_provider_initialization_count (owner : Provider_Owner)
  return Natural is
  begin
    if owner.provider = null then
      return 0;
    end if;
    return owner.provider.lifecycle_state.initialization_total;
  end diagnostic_provider_initialization_count;

  function diagnostic_provider_finalization_count (owner : Provider_Owner)
  return Natural is
  begin
    if owner.provider = null then
      return 0;
    end if;
    return owner.provider.lifecycle_state.finalization_total;
  end diagnostic_provider_finalization_count;

  function diagnostic_provider_has_fault (owner : Provider_Owner)
  return Boolean is
  begin
    return owner.provider /= null and then
      owner.provider.lifecycle_state.has_fault;
  end diagnostic_provider_has_fault;

  procedure reset_provider_diagnostics_for_test (owner : in out Provider_Owner)
  is
  begin
    if owner.provider = null then
      raise Program_Error with "DRM Provider Owner is not initialized";
    end if;
    owner.provider.lifecycle_state.reset_diagnostics;
  end reset_provider_diagnostics_for_test;

  procedure publish_event
    (context : Context_Access;
     event   : Guiyom.Events.Event)
  is
    status  : Clair.Status.Code;
    success : Boolean;
  begin
    if context = null or else context.channels = null or else
       context.channels.event_queue = null
    then
      return;
    end if;

    status := Guiyom.Events.Queue.enqueue
      (context.channels.event_queue.all, event, success);

    if (status /= Clair.Status.OK or else not success) and then
       event.window_id /= Guiyom.NULL_WINDOW_HANDLE
    then
      context.defer_window_event (event.window_id, event);
    end if;
  end publish_event;

  procedure publish_system_error
    (context : Context_Access;
     code    : Interfaces.C.int;
     fatal   : Boolean)
  is
    event : Guiyom.Events.Event;
    status : Clair.Status.Code := Clair.Status.INTERNAL_ERROR;
    wake_status : Clair.Status.Code;
    success : Boolean := False;
    is_new  : Boolean;
  begin
    if context = null then
      return;
    end if;

    context.diagnostics.record_fatal (Integer(code), is_new);
    if not is_new then
      return;
    end if;

    event :=
      (kind        => Guiyom.Events.System_Error,
       window_id   => context.main_window_handle,
       timestamp   => 0,
       source      => Guiyom.Events.Native_Input,
       text_service_consumed => False,
       presentation_revision => 0,
       sequence_id => 0,
       error       => (code     => Integer(code),
                       is_fatal => fatal));

    if context.channels /= null and then
       context.channels.event_queue /= null
    then
      if context.fail_next_fatal_notification_for_test then
        context.fail_next_fatal_notification_for_test := False;
      else
        begin
          status := Guiyom.Events.Queue.enqueue
            (context.channels.event_queue.all, event, success);
        exception
          when others =>
            status  := Clair.Status.INTERNAL_ERROR;
            success := False;
        end;
      end if;
    end if;

    if status = Clair.Status.OK and then success then
      return;
    end if;

    context.diagnostics.record_notification_failure;
    if context.channels /= null and then
       context.channels.event_queue /= null
    then
      wake_status := Guiyom.Events.Queue.signal
        (context.channels.event_queue.all);
      if wake_status /= Clair.Status.OK then
        Clair.Log.error
          ("DRM Display: failed to signal a sticky fatal diagnostic");
      end if;
    end if;
  exception
    when others =>
      if context /= null then
        context.diagnostics.record_notification_failure;
      end if;
  end publish_system_error;

  procedure record_callback_failure_safely (target : Context_Access) is
  begin
    target.diagnostics.record_callback_failure;
  exception
    when others =>
      null;
  end record_callback_failure_safely;

  function handle_native_raster_reserve_available
    (context        : System.Address;
     buffer_index   : Interfaces.C.int;
     minimum_amount : Interfaces.Unsigned_64) return Interfaces.C.int
  is
    target   : constant Context_Access := to_context (context);
    acquired : Boolean;
  begin
    if target = null or else
       (buffer_index /= 0 and then buffer_index /= 1) or else
       minimum_amount = 0
    then
      raise Program_Error with
        "Guiyom.Display.DRM: invalid native raster reservation callback";
    end if;

    if not target.raster_budget_bound or else target.raster_budget = null then
      if target.test_plan.enabled /= 0 then
        return NATIVE_RASTER_OK;
      end if;
      raise Program_Error with
        "Guiyom.Display.DRM: raster budget must bind before native startup";
    end if;

    if buffer_index = 0 then
      acquired := Guiyom.Raster_Allocation.try_reserve_available
        (target.raster_budget,
         Guiyom.Raster_Allocation_Byte_Count(minimum_amount),
         target.scanout_0_raster_reservation);
    else
      acquired := Guiyom.Raster_Allocation.try_reserve_available
        (target.raster_budget,
         Guiyom.Raster_Allocation_Byte_Count(minimum_amount),
         target.scanout_1_raster_reservation);
    end if;

    return
      (if acquired then NATIVE_RASTER_OK
       else NATIVE_RASTER_BUDGET_REJECTED);
  exception
    when others =>
      record_callback_failure_safely (target);
      return NATIVE_RASTER_CONTRACT_FAILURE;
  end handle_native_raster_reserve_available;

  function handle_native_raster_commit_exact
    (context      : System.Address;
     buffer_index : Interfaces.C.int;
     exact_amount : Interfaces.Unsigned_64) return Interfaces.C.int
  is
    target : constant Context_Access := to_context (context);
    waiter : aliased Guiyom.Raster_Allocation.Waiter;
    result : Guiyom.Raster_Allocation.Reservation_Attempt_Result;
  begin
    if target = null or else
       (buffer_index /= 0 and then buffer_index /= 1) or else
       exact_amount = 0
    then
      raise Program_Error with
        "Guiyom.Display.DRM: invalid native raster commit callback";
    end if;

    if not target.raster_budget_bound or else target.raster_budget = null then
      if target.test_plan.enabled /= 0 then
        return NATIVE_RASTER_OK;
      end if;
      raise Program_Error with
        "Guiyom.Display.DRM: raster budget must bind before native startup";
    end if;

    if buffer_index = 0 then
      if not Guiyom.Raster_Allocation.is_active
        (target.scanout_0_raster_reservation)
      then
        raise Program_Error with
          "Guiyom.Display.DRM: scanout 0 has no provisional reservation";
      elsif Guiyom.Raster_Allocation_Byte_Count(exact_amount) >
            Guiyom.Raster_Allocation.reserved_bytes
              (target.scanout_0_raster_reservation)
      then
        return NATIVE_RASTER_BUDGET_REJECTED;
      end if;

      result := Guiyom.Raster_Allocation.try_resize
        (target.scanout_0_raster_reservation,
         Guiyom.Raster_Allocation_Byte_Count(exact_amount),
         waiter'unchecked_access);
    else
      if not Guiyom.Raster_Allocation.is_active
        (target.scanout_1_raster_reservation)
      then
        raise Program_Error with
          "Guiyom.Display.DRM: scanout 1 has no provisional reservation";
      elsif Guiyom.Raster_Allocation_Byte_Count(exact_amount) >
            Guiyom.Raster_Allocation.reserved_bytes
              (target.scanout_1_raster_reservation)
      then
        return NATIVE_RASTER_BUDGET_REJECTED;
      end if;

      result := Guiyom.Raster_Allocation.try_resize
        (target.scanout_1_raster_reservation,
         Guiyom.Raster_Allocation_Byte_Count(exact_amount),
         waiter'unchecked_access);
    end if;

    if result /= Guiyom.Raster_Allocation.Reservation_Acquired then
      raise Program_Error with
        "Guiyom.Display.DRM: exact native raster shrink was not acquired";
    end if;
    return NATIVE_RASTER_OK;
  exception
    when others =>
      record_callback_failure_safely (target);
      return NATIVE_RASTER_CONTRACT_FAILURE;
  end handle_native_raster_commit_exact;

  procedure reconcile_scanout_raster_reservations
    (self     : in out Context;
     snapshot : Native_Diagnostic)
  is
    procedure reconcile_one
      (token       : in out Guiyom.Raster_Allocation.Reservation;
       native_mask : Interfaces.Unsigned_64)
    is
      native_was_acquired : constant Boolean :=
        (snapshot.acquired_mask and native_mask) /= 0;
      native_is_uncertain : constant Boolean :=
        (snapshot.unreleased_mask and native_mask) /= 0;
    begin
      if not Guiyom.Raster_Allocation.is_active (token) then
        if native_was_acquired then
          raise Program_Error with
            "Guiyom.Display.DRM: native scanout ownership lacks reservation";
        end if;
        return;
      end if;

      if not native_is_uncertain then
        Guiyom.Raster_Allocation.release (token);
      end if;
    end reconcile_one;
  begin
    if not self.raster_budget_bound or else self.raster_budget = null then
      if self.test_plan.enabled /= 0 then
        return;
      end if;
      raise Program_Error with
        "Guiyom.Display.DRM: raster budget missing during native reconciliation";
    end if;

    reconcile_one
      (self.scanout_0_raster_reservation, BUFFER_0_NATIVE_OWNERSHIP);
    reconcile_one
      (self.scanout_1_raster_reservation, BUFFER_1_NATIVE_OWNERSHIP);
  exception
    when others =>
      self.diagnostics.record_callback_failure;
  end reconcile_scanout_raster_reservations;

  procedure handle_native_mouse_motion
    (context   : System.Address;
     x         : Interfaces.C.int;
     y         : Interfaces.C.int;
     timestamp : Interfaces.Unsigned_64)
  is
    target : constant Context_Access := to_context (context);
    event  : Guiyom.Events.Event;
  begin
    if target = null or else
       target.main_window_handle = Guiyom.NULL_WINDOW_HANDLE
    then
      return;
    end if;

    event :=
      (kind        => Guiyom.Events.Mouse_Motion,
       window_id   => target.main_window_handle,
       timestamp   => Long_Long_Integer(timestamp),
       source      => Guiyom.Events.Native_Input,
       text_service_consumed => False,
       presentation_revision => 0,
       sequence_id => 0,
       motion      => (x => Guiyom.Coord(x),
                       y => Guiyom.Coord(y)));
    publish_event (target, event);
  exception
    when others =>
      record_callback_failure_safely (target);
  end handle_native_mouse_motion;

  function build_modifier_data
    (standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64;
     state_position  : Guiyom.Events.Modifier_State_Position)
     return Guiyom.Events.Modifier_Observation
  is
    use type Interfaces.Unsigned_32;
  begin
    if model_known = 0 then
      return (others => <>);
    end if;
    return
      (standard_known  =>
         Guiyom.Events.Standard_Modifier_Mask
           (standard_known and Interfaces.Unsigned_32
              (Guiyom.Events.STANDARD_MOD_ALL)),
       standard_active =>
         Guiyom.Events.Standard_Modifier_Mask
           (standard_active and Interfaces.Unsigned_32
              (Guiyom.Events.STANDARD_MOD_ALL)),
       model_id        => Guiyom.Events.XKB_MODIFIER_MODEL_V1,
       model_known     => model_known,
       model_active    => model_active,
       model_coverage  => Guiyom.Events.Partial,
       state_position  => state_position);
  end build_modifier_data;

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
     timestamp       : Interfaces.Unsigned_64)
  is
    target : constant Context_Access := to_context (context);
    which : Guiyom.Events.Mouse_Button_Kind;
    event : Guiyom.Events.Event;
  begin
    if target = null or else
       target.main_window_handle = Guiyom.NULL_WINDOW_HANDLE
    then
      return;
    end if;

    if button < 0 or else
       button > Interfaces.C.int
         (Guiyom.Events.Mouse_Button_Kind'pos
            (Guiyom.Events.Mouse_Button_Kind'last))
    then
      which := Guiyom.Events.Other;
    else
      which := Guiyom.Events.Mouse_Button_Kind'val (Integer(button));
    end if;

    if pressed /= 0 then
      event :=
        (kind        => Guiyom.Events.Mouse_Button_Press,
         window_id   => target.main_window_handle,
         timestamp   => Long_Long_Integer(timestamp),
         source      => Guiyom.Events.Native_Input,
         text_service_consumed => False,
         presentation_revision => 0,
         sequence_id => 0,
         button      => (x     => Guiyom.Coord(x),
                         y     => Guiyom.Coord(y),
                         which => which,
                         modifiers => build_modifier_data
                           (standard_known, standard_active,
                            model_known, model_active,
                            Guiyom.Events.Relation_Unspecified)));
    else
      event :=
        (kind        => Guiyom.Events.Mouse_Button_Release,
         window_id   => target.main_window_handle,
         timestamp   => Long_Long_Integer(timestamp),
         source      => Guiyom.Events.Native_Input,
         text_service_consumed => False,
         presentation_revision => 0,
         sequence_id => 0,
         button      => (x     => Guiyom.Coord(x),
                         y     => Guiyom.Coord(y),
                         which => which,
                         modifiers => build_modifier_data
                           (standard_known, standard_active,
                            model_known, model_active,
                            Guiyom.Events.Relation_Unspecified)));
    end if;
    publish_event (target, event);
  exception
    when others =>
      record_callback_failure_safely (target);
  end handle_native_mouse_button;

  procedure handle_native_mouse_wheel
    (context   : System.Address;
     delta_x   : Interfaces.C.int;
     delta_y   : Interfaces.C.int;
     x         : Interfaces.C.int;
     y         : Interfaces.C.int;
     timestamp : Interfaces.Unsigned_64)
  is
    target : constant Context_Access := to_context (context);
    event  : Guiyom.Events.Event;
  begin
    if target = null or else
       target.main_window_handle = Guiyom.NULL_WINDOW_HANDLE
    then
      return;
    end if;

    event :=
      (kind        => Guiyom.Events.Mouse_Wheel,
       window_id   => target.main_window_handle,
       timestamp   => Long_Long_Integer(timestamp),
       source      => Guiyom.Events.Native_Input,
       text_service_consumed => False,
       presentation_revision => 0,
       sequence_id => 0,
       wheel       => (unit => Guiyom.Events.Scroll_Lines,
                       x       => Guiyom.Coord(x),
                       y       => Guiyom.Coord(y),
                       delta_x => Guiyom.Coord(delta_x),
                       delta_y => Guiyom.Coord(delta_y)));
    publish_event (target, event);
  exception
    when others =>
      record_callback_failure_safely (target);
  end handle_native_mouse_wheel;

  function standard_key_from_xkb (keysym : Interfaces.Unsigned_32)
  return Guiyom.Events.Standard_Key
  is
    use Guiyom.Events;
  begin
    case keysym is
      when 16#FF08# => return Standard_Backspace;
      -- Shifted XKB Tab retains its native keysym and modifier observation.
      when 16#FF09# | 16#FE20# => return Standard_Tab;
      when 16#FF0D# => return Standard_Enter;
      when 16#FF1B# => return Standard_Escape;
      when 16#0020# => return Standard_Space;
      when 16#FF50# => return Standard_Home;
      when 16#FF51# => return Standard_Left;
      when 16#FF52# => return Standard_Up;
      when 16#FF53# => return Standard_Right;
      when 16#FF54# => return Standard_Down;
      when 16#FF57# => return Standard_End;
      when 16#FFFF# => return Standard_Delete;
      when 16#FFE1# | 16#FFE2# => return Standard_Shift;
      when 16#FFE3# | 16#FFE4# => return Standard_Control;
      when 16#FFE9# | 16#FFEA# => return Standard_Alt;
      when others => return No_Standard_Key;
    end case;
  end standard_key_from_xkb;

  function build_key_data
    (code            : Interfaces.C.int;
     keyval          : Interfaces.Unsigned_32;
     standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64)
     return Guiyom.Events.Key_Event
  is
    use type Interfaces.Unsigned_32;
  begin
    return
      (source_key  =>
         (model_id => Guiyom.Events.EVDEV_SOURCE_KEY_MODEL_V1,
          value    => Guiyom.Events.Input_Model_Value(code)),
       logical_key =>
         (standard => standard_key_from_xkb (keyval),
          model_id => Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1,
          value    => Guiyom.Events.Input_Model_Value(keyval),
          coverage =>
            (if keyval = 0 then Guiyom.Events.Partial
             else Guiyom.Events.Complete)),
       modifiers => build_modifier_data
         (standard_known, standard_active, model_known, model_active,
          Guiyom.Events.Before_Transition));
  end build_key_data;

  procedure handle_native_key
    (context          : System.Address;
     pressed          : Interfaces.C.int;
     code             : Interfaces.C.int;
     keyval           : Interfaces.Unsigned_32;
     standard_known   : Interfaces.Unsigned_32;
     standard_active  : Interfaces.Unsigned_32;
     model_known      : Interfaces.Unsigned_64;
     model_active     : Interfaces.Unsigned_64;
     timestamp        : Interfaces.Unsigned_64)
  is
    subtype Key_Event_Kind is Guiyom.Events.Event_Type range
      Guiyom.Events.Key_Press .. Guiyom.Events.Key_Release;

    target : constant Context_Access := to_context (context);
    key_data : constant Guiyom.Events.Key_Event :=
      build_key_data
        (code            => code,
         keyval          => keyval,
         standard_known  => standard_known,
         standard_active => standard_active,
         model_known     => model_known,
         model_active    => model_active);
  begin
    if target = null or else
       target.main_window_handle = Guiyom.NULL_WINDOW_HANDLE
    then
      return;
    end if;

    declare
      event_kind : constant Key_Event_Kind :=
        (if pressed /= 0 then Guiyom.Events.Key_Press
         else Guiyom.Events.Key_Release);
      event : constant Guiyom.Events.Event :=
        (kind        => event_kind,
         window_id   => target.main_window_handle,
         timestamp   => Long_Long_Integer(timestamp),
         source      => Guiyom.Events.Native_Input,
         text_service_consumed => False,
         presentation_revision => 0,
         sequence_id => 0,
         key         => key_data);
    begin
      publish_event (target, event);
    end;
  exception
    when others =>
      record_callback_failure_safely (target);
  end handle_native_key;

  procedure process_commands (context : Context_Access)
  is
    command          : Guiyom.Display_Commands.Command_Access;
    found            : Boolean;
    execution_failed : Boolean;
    execution_error  : Ada.Exceptions.Exception_Occurrence;
  begin
    if context = null or else context.channels = null or else
       context.channels.control_consumer = null
    then
      return;
    end if;

    loop
      Guiyom.Display_Commands.Channel.get
        (context.channels.control_consumer.all, command, found);
      exit when not found;

      if command /= null then
        Guiyom.Display.Command_Execution.execute_and_release
          (command, context.all, execution_failed, execution_error);
        if execution_failed then
          Clair.Log.error
            ("DRM Display: command execution failed - " &
             Ada.Exceptions.exception_information (execution_error));
        end if;
      end if;
    end loop;
  end process_commands;

  task body Backend_Task is
    context      : constant Context_Access := parent.all'unchecked_access;
    poll_result  : Interfaces.C.int;
    initialized  : Boolean := False;
    native_snapshot  : aliased Native_Diagnostic;
    cleanup_snapshot : aliased Native_Diagnostic;
    cleanup_status   : Interfaces.C.int;

    procedure cleanup_native is
    begin
      if context.native_c_context = System.NULL_ADDRESS then
        return;
      end if;

      cleanup_snapshot := (others => <>);
      if context.fail_shutdown_after_partial_cleanup_for_test then
        cleanup_status := native_cleanup_partial_for_test
          (context.native_c_context, cleanup_snapshot'access);
      else
        cleanup_status := native_cleanup
          (context.native_c_context, cleanup_snapshot'access);
        context.native_c_context := System.NULL_ADDRESS;
        reconcile_scanout_raster_reservations
          (context.all, cleanup_snapshot);
      end if;
      context.diagnostics.publish_native (cleanup_snapshot);

      if cleanup_status /= 0 then
        Clair.Log.error ("DRM Display: native cleanup completed with failures");
      end if;
    end cleanup_native;
  begin
    accept start (success : out Boolean) do
      native_snapshot := (others => <>);
      context.diagnostics.reset_native;
      context.native_c_context := native_initialize
        (context.all'address,
         context.test_plan'access,
         native_snapshot'access);
      if context.native_c_context = System.NULL_ADDRESS then
        reconcile_scanout_raster_reservations
          (context.all, native_snapshot);
      end if;
      context.diagnostics.publish_native (native_snapshot);
      success     := context.native_c_context /= System.NULL_ADDRESS;
      initialized := success;
    end start;

    if initialized then
      loop
        select
          accept stop;
          exit;
        else
          if context.raise_backend_task_exception_for_test then
            context.raise_backend_task_exception_for_test := False;
            raise Program_Error with
              "Guiyom.Display.DRM.Tester: injected backend task failure";
          end if;

          process_commands (context);
          context.process_pending_presents;

          if context.has_deferred_resources then
            context.cleanup_deferred_resources;
          end if;
          context.flush_pending_events;

          exit when context.shutdown_requested;

          poll_result := native_poll_events (context.native_c_context, 10);
          if poll_result < 0 then
            publish_system_error (context, poll_result, True);
            context.shutdown_requested := True;
          end if;
        end select;
      end loop;

      cleanup_native;
    else
      accept stop;
    end if;
  exception
    when error : others =>
      context.diagnostics.record_backend_task_crash;
      publish_system_error (context, Interfaces.C.int(-5), True);
      Clair.Log.error
        ("DRM Display: backend task failed - " &
         Ada.Exceptions.exception_information (error));
      cleanup_native;
  end Backend_Task;

  overriding function query_initial_typography (self : in out Context)
  return Guiyom.Display.Initial_Typography_Observation
  is
    pragma unreferenced (self);
  begin
    -- This backend currently defines logical typography at factor one,
    -- independently of native raster density. No platform text factor is
    -- currently observed; this explicit policy is also used before creation.
    return
      (status            => Guiyom.Display.Initial_Typography_Ready,
       text_scale_factor => Guiyom.UNIT_SCALE);
  end query_initial_typography;

  overriding procedure startup_backend (self : in out Context)
  is
    success : Boolean := False;
  begin
    if self.backend_task /= null then
      return;
    end if;

    self.shutdown_requested := False;
    self.is_shutdown        := False;
    self.backend_task       := new Backend_Task (self'unchecked_access);

    begin
      self.backend_task.start (success);
      if not success then
        declare
          snapshot : constant Diagnostic_Snapshot := self.diagnostics.snapshot;
        begin
          self.backend_task.stop;
          wait_and_free_backend (self.backend_task);
          raise Device_Initialization_Error with
            "Guiyom.Display.DRM: native DRM initialization failed" &
            " (stage=" &
            Interfaces.C.int'image
              (snapshot.native.primary_failure_stage) &
            ", code=" &
            Interfaces.C.int'image
              (snapshot.native.primary_failure_code) &
            ", cleanup=" &
            Interfaces.C.int'image
              (snapshot.native.first_cleanup_failure_code) &
            ", unreleased=" &
            Native_Mask'image (snapshot.native.unreleased_mask) &
            ")";
        end;
      end if;
    exception
      when others =>
        if self.backend_task /= null then
          begin
            if not self.backend_task'terminated then
              self.backend_task.stop;
            end if;
          exception
            when others =>
              null;
          end;
          wait_and_free_backend (self.backend_task);
        end if;
        self.native_c_context := System.NULL_ADDRESS;
        raise;
    end;
  end startup_backend;

  overriding procedure shutdown_backend (self : in out Context)
  is
    cleanup_snapshot : aliased Native_Diagnostic;
    cleanup_status   : Interfaces.C.int;
  begin
    if self.is_shutdown then
      return;
    end if;

    self.shutdown_requested := True;

    if self.backend_task /= null then
      begin
        if not self.backend_task'terminated then
          self.backend_task.stop;
        end if;
      exception
        when others =>
          null;
      end;
      wait_and_free_backend (self.backend_task);
    end if;

    if self.fail_shutdown_after_partial_cleanup_for_test then
      self.fail_shutdown_after_partial_cleanup_for_test := False;
      raise Device_Initialization_Error with
        "Guiyom.Display.DRM.Tester: injected partial shutdown failure";
    end if;

    if self.native_c_context /= System.NULL_ADDRESS then
      cleanup_snapshot := (others => <>);
      cleanup_status   := native_cleanup
        (self.native_c_context, cleanup_snapshot'access);
      self.native_c_context := System.NULL_ADDRESS;
      reconcile_scanout_raster_reservations (self, cleanup_snapshot);
      self.diagnostics.publish_native (cleanup_snapshot);

      if cleanup_status /= 0 then
        Clair.Log.error ("DRM Display: native cleanup completed with failures");
      end if;
    end if;

  end shutdown_backend;

  overriding procedure complete_shutdown (self : in out Context) is
  begin
    self.is_shutdown := True;
  end complete_shutdown;

  overriding function create_window
    (self                : in out Context;
     attempt : Guiyom.Display.Native_Creation_Attempt;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
  return Guiyom.Display.Native_Creation_Outcome
  is
    handle : constant Guiyom.Window_Handle := attempt.handle;
    pragma unreferenced (initial_client_size, title);

    native_width    : aliased Interfaces.C.int;
    native_height   : aliased Interfaces.C.int;
    native_status   : Interfaces.C.int;
    lease           : Guiyom.Display.Resource_Lease;
    renderer_created : Boolean := False;
    native_attached  : Boolean := False;
  begin
    if not Guiyom.Display.supports_creation_policy
      (self.get_native_window_capabilities, policy)
    then
      raise Program_Error with
        "Guiyom.Display: unsupported Window creation policy reached backend";
    end if;

    if self.native_c_context = System.NULL_ADDRESS then
      raise Device_Initialization_Error with
        "Guiyom.Display.DRM: create_window requires an active DRM device";
    end if;

    if self.main_window_handle /= Guiyom.NULL_WINDOW_HANDLE then
      raise Program_Error with
        "Guiyom.Display.DRM: only one fullscreen window is supported";
    end if;

    native_status := native_get_size
      (self.native_c_context, native_width'access, native_height'access);
    if native_status /= 0 or else native_width <= 0 or else native_height <= 0
    then
      raise Device_Initialization_Error with
        "Guiyom.Display.DRM: failed to query the active display mode";
    end if;

    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "Guiyom.Display.DRM: create_window requires a valid handle";
    end if;

    begin
      self.screen_width  := Integer(native_width);
      self.screen_height := Integer(native_height);
      Guiyom.Display.create_renderer
        (lease, self.screen_width, self.screen_height);
      renderer_created := True;
      Guiyom.Display.set_native_size
        (lease, self.screen_width, self.screen_height);
      Guiyom.Display.set_native_handle (lease, self.native_c_context);
      native_attached         := True;
      self.main_window_handle := handle;

      if Guiyom.Display.complete_window_creation(self, attempt) /=
         Guiyom.Display.Completion_Committed
      then
        raise Program_Error with "Display: exact native completion was rejected";
      end if;
    exception
      when others =>
        -- Completion commits native ownership before fallible event delivery.
        -- A later wake/flush failure must not dismantle that published owner.
        if Guiyom.Display.creation_state(lease) /=
           Guiyom.Display.Creation_Completed
        then
          self.main_window_handle := Guiyom.NULL_WINDOW_HANDLE;
          if native_attached then
            Guiyom.Display.clear_native_resource (lease);
          end if;
          if renderer_created then
            Guiyom.Display.free_renderer (lease);
          end if;
        end if;
        Guiyom.Display.release (lease);
        raise;
    end;

    Guiyom.Display.release (lease);
    return Guiyom.Display.Creation_Complete;
  end create_window;

  procedure require_main_window
    (self   : Context;
     handle : Guiyom.Window_Handle) is
  begin
    if handle = Guiyom.NULL_WINDOW_HANDLE or else
       handle /= self.main_window_handle
    then
      raise Program_Error with
        "Guiyom.Display.DRM: operation requires the fullscreen window";
    end if;
  end require_main_window;

  overriding procedure show_window
    (self            : in out Context;
     handle          : Guiyom.Window_Handle;
     is_modal        : Boolean := False;
     parent_handle   : Guiyom.Window_Handle
                         := Guiyom.NULL_WINDOW_HANDLE;
     activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
     input_revision : Guiyom.Window_Control.Control_Revision := 0)
  is
    pragma unreferenced (is_modal, parent_handle, activation_mode);
  begin
    if Guiyom.Window_Control.Control_Revision'Pos(input_revision) /= 0 then
      raise Program_Error with "backend does not support anchored input admission";
    end if;
    require_main_window (self, handle);
  end show_window;

  overriding procedure restack_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle) is
  begin
    require_main_window (self, handle);
  end restack_window;

  overriding procedure request_active_focus
    (self      : in out Context;
     handle    : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0)
  is
    pragma unreferenced (self, handle, timestamp);
  begin
    raise Program_Error with
      "Guiyom.Display.DRM: active-focus request is unsupported";
  end request_active_focus;

  overriding procedure present
    (self       : in out Context;
     handle     : Guiyom.Window_Handle;
     buffer_idx : Guiyom.Frame_Index)
  is
    lease  : Guiyom.Display.Resource_Lease;
    frame  : Guiyom.Display.Resource_Frame_Snapshot;
    status : Interfaces.C.int;
  begin
    require_main_window (self, handle);

    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "Guiyom.Display.DRM: present requires a valid resource lease";
    end if;

    begin
      frame := Guiyom.Display.snapshot_present_frame (lease, buffer_idx);
      if not frame.valid or else frame.pixels = System.NULL_ADDRESS then
        raise Program_Error with
          "Guiyom.Display.DRM: present requires a committed frame";
      end if;
      if frame.width /= self.screen_width or else
         frame.height /= self.screen_height
      then
        raise Constraint_Error with
          "Guiyom.Display.DRM: frame dimensions differ from the DRM mode";
      end if;

      status := native_flush
        (self.native_c_context,
         frame.pixels,
         Interfaces.C.int(frame.width),
         Interfaces.C.int(frame.height));
      if status /= 0 then
        publish_system_error (self'unchecked_access, status, True);
        self.shutdown_requested := True;
        raise Presentation_Error with
          "Guiyom.Display.DRM: native page flip failed";
      end if;
    exception
      when others =>
        Guiyom.Display.release (lease);
        raise;
    end;

    Guiyom.Display.release (lease);

    if self.has_deferred_resources then
      self.cleanup_deferred_resources;
    end if;
  end present;

  overriding function get_fd (self : Context) return Clair.IO.Descriptor
  is
    pragma unreferenced (self);
  begin
    return Clair.IO.INVALID_DESCRIPTOR;
  end get_fd;

  overriding procedure dispatch_events (self : in out Context)
  is
    pragma unreferenced (self);
  begin
    null;
  end dispatch_events;

  overriding procedure request_shutdown (self : in out Context) is
  begin
    self.shutdown_requested := True;
  end request_shutdown;

  overriding procedure sever_connection (self : in out Context) is
  begin
    self.shutdown_requested := True;
    self.send_wake_up_signal;
  end sever_connection;

  overriding procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address)
  is
    pragma unreferenced (native_handle, device_context);
  begin
    self.main_window_handle := Guiyom.NULL_WINDOW_HANDLE;
    self.screen_width       := 0;
    self.screen_height      := 0;
  end destroy_native_window;

  overriding function get_teardown_diagnostics (self : Context)
  return Guiyom.Display.Teardown_Diagnostic_Snapshot
  is
    snapshot : constant Diagnostic_Snapshot := self.diagnostics.snapshot;
    cleanup_count : constant Natural :=
      (if snapshot.native.cleanup_order_count > 0 then
         Natural(snapshot.native.cleanup_order_count)
       else
         0);
    restore_attempted : constant Boolean :=
      snapshot.native.restore_attempted /= 0;
  begin
    return
      (valid                => self.is_shutdown or else cleanup_count > 0,
       capture_failed       => False,
       teardown_completed   => self.is_shutdown,
       teardown_had_failure =>
         snapshot.native.first_cleanup_failure_code /= 0 or else
         snapshot.native.cleanup_failure_mask /= 0 or else
         snapshot.native.flip_drain_result /= 0 or else
         (restore_attempted and then
          snapshot.native.restore_result /= 0) or else
         snapshot.native.unreleased_mask /= 0,
       shutdown_attempt_count         => 0,
       shutdown_failure_count         => 0,
       initial_shutdown_failed        => False,
       factory_shutdown_attempt_count => 0,
       factory_shutdown_failure_count => 0,
       native_cleanup_code =>
         Integer(snapshot.native.first_cleanup_failure_code),
       cleanup_operation_count => cleanup_count,
       flip_drain_result => Integer(snapshot.native.flip_drain_result),
       restore_attempted => restore_attempted,
       restore_succeeded =>
         restore_attempted and then snapshot.native.restore_result = 0,
       restore_result => Integer(snapshot.native.restore_result),
       unreleased_present => snapshot.native.unreleased_mask /= 0);
  end get_teardown_diagnostics;

  overriding function get_backend_crash_count (self : Context) return Natural is
  begin
    return self.diagnostics.snapshot.backend_task_crash_count;
  end get_backend_crash_count;

  overriding function get_callback_boundary_failure_count (self : Context)
  return Natural is
  begin
    return self.diagnostics.snapshot.callback_failure_count;
  end get_callback_boundary_failure_count;

  overriding function get_fatal_notification_failure_count (self : Context)
  return Natural is
  begin
    return self.diagnostics.snapshot.notification_failure_count;
  end get_fatal_notification_failure_count;

  overriding procedure record_terminal_failure
    (self   : in out Context;
     code   : Integer;
     is_new : out Boolean) is
  begin
    self.diagnostics.record_fatal (code, is_new);
  end record_terminal_failure;

  overriding function get_terminal_failure (self : Context)
  return Guiyom.Display.Terminal_Failure_Snapshot is
  begin
    return self.diagnostics.snapshot.terminal_failure;
  end get_terminal_failure;

  overriding procedure acknowledge_terminal_failure
    (self       : in out Context;
     generation : Interfaces.Unsigned_64) is
  begin
    self.diagnostics.acknowledge_fatal (generation);
  end acknowledge_terminal_failure;

end Guiyom.Display.DRM;

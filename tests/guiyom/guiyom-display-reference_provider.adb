-- ============================================================================
-- guiyom-display-reference_provider.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Clair.Log;
with Guiyom.Provider_Identity.Host_Raster;
with Guiyom.Display.Clipboard;
with Guiyom.Display.Command_Execution;
with Guiyom.Display_Commands;
with Guiyom.Display_Commands.Channel;

package body Guiyom.Display.Reference_Provider is

  use type Clair.Status.Code;
  use type Guiyom.Display_Factory.Instance_Access;
  use type Guiyom.Display_Commands.Command_Access;
  use type Guiyom.Display_Channels.Bundle_Access;
  use type Guiyom.Protocol.Clipboard.Text_Access;
  use type System.Address;

  PROVIDER_HIGH_WORD : constant := 16#4755_4959_4F4D_9001#;

  REFERENCE_PROVIDER_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (PROVIDER_HIGH_WORD, 1);

  protected body Diagnostic_Control is

    procedure next_sequence (sequence : out Natural) is
    begin
      if sequence_counter = Natural'last then
        raise Program_Error with
          "reference provider diagnostic sequence exhausted";
      end if;

      sequence_counter := sequence_counter + 1;
      sequence         := sequence_counter;
    end next_sequence;

    procedure reset is
    begin
      retain_preparation := False;
      retain_storage := False;
      retain_storage_once := False;
      storage_unknown := False;
      value            := (others => 0);
      pending_failure  := No_Failure;
      next_identity    := 1;
      sequence_counter := 0;
    end reset;

    procedure set_failure (point : Failure_Point) is
    begin
      if pending_failure /= No_Failure then
        raise Program_Error with
          "reference provider already has a pending failure";
      end if;

      pending_failure := point;
    end set_failure;

    procedure take_failure (point : out Failure_Point) is
    begin
      point           := pending_failure;
      pending_failure := No_Failure;
    end take_failure;

    procedure allocate_identity (identity : out Natural) is
    begin
      if next_identity = Natural'last then
        raise Program_Error with "reference instance identity exhausted";
      end if;

      identity      := next_identity;
      next_identity := next_identity + 1;
    end allocate_identity;

    procedure note_provider_acquire
    is
      sequence : Natural;
    begin
      value.provider_acquire_calls := value.provider_acquire_calls + 1;
      next_sequence (sequence);
      value.last_acquire_sequence := sequence;
    end note_provider_acquire;

    procedure note_provider_release
    is
      sequence : Natural;
    begin
      value.provider_release_calls := value.provider_release_calls + 1;
      next_sequence (sequence);
      value.last_release_sequence := sequence;
    end note_provider_release;

    procedure arm_storage_unknown (prior_storage_calls : out Natural) is
    begin
      prior_storage_calls := value.release_storage_calls;
      storage_unknown := True;
    end arm_storage_unknown;

    procedure arm_storage_once is
    begin
      if retain_storage_once then
        raise Program_Error with "One-shot storage retention already armed";
      end if;
      retain_storage_once := True;
    end arm_storage_once;

    procedure set_preparation_gate (retained : Boolean) is
    begin
      retain_preparation := retained;
    end set_preparation_gate;

    procedure set_storage_gate (retained : Boolean) is
    begin
      retain_storage := retained;
    end set_storage_gate;

    procedure take_preparation_gate (retained : out Boolean) is
    begin
      value.release_prepare_calls := value.release_prepare_calls + 1;
      retained := retain_preparation;
    end take_preparation_gate;

    procedure take_storage_gate (retained, unknown : out Boolean) is
    begin
      value.release_storage_calls := value.release_storage_calls + 1;
      unknown := storage_unknown;
      retained := retain_storage or else retain_storage_once;
      retain_storage_once := False;
    end take_storage_gate;

    procedure note_create_attempt is
    begin
      value.create_attempts := value.create_attempts + 1;
    end note_create_attempt;

    procedure note_create_success
    is
      sequence : Natural;
    begin
      value.create_successes := value.create_successes + 1;
      value.live_instances   := value.live_instances + 1;
      next_sequence (sequence);
      value.last_create_sequence := sequence;
    end note_create_success;

    procedure note_destroy
    is
      sequence : Natural;
    begin
      if value.live_instances = 0 then
        raise Program_Error with "reference instance destroy underflow";
      end if;

      value.destroy_count  := value.destroy_count + 1;
      value.live_instances := value.live_instances - 1;
      next_sequence (sequence);
      value.last_destroy_sequence := sequence;
    end note_destroy;

    procedure note_startup
    is
      sequence : Natural;
    begin
      value.startup_count := value.startup_count + 1;
      next_sequence (sequence);
      value.last_startup_sequence := sequence;
    end note_startup;

    procedure note_shutdown
    is
      sequence : Natural;
    begin
      value.shutdown_count := value.shutdown_count + 1;
      next_sequence (sequence);
      value.last_shutdown_sequence := sequence;
    end note_shutdown;

    procedure note_worker_start is
    begin
      value.worker_start_count := value.worker_start_count + 1;
    end note_worker_start;

    procedure note_worker_stop is
    begin
      value.worker_stop_count := value.worker_stop_count + 1;
    end note_worker_stop;

    procedure note_worker_crash is
    begin
      value.worker_crash_count := value.worker_crash_count + 1;
    end note_worker_crash;

    procedure note_execution_lease_acquire
    is
      sequence : Natural;
    begin
      value.execution_lease_acquires :=
        value.execution_lease_acquires + 1;
      next_sequence (sequence);
      value.last_execution_acquire_sequence := sequence;
    end note_execution_lease_acquire;

    procedure note_execution_lease_release
    is
      sequence : Natural;
    begin
      value.execution_lease_releases :=
        value.execution_lease_releases + 1;
      next_sequence (sequence);
      value.last_execution_release_sequence := sequence;
    end note_execution_lease_release;

    procedure note_physical_destroy is
    begin
      value.physical_destroy_count :=
        value.physical_destroy_count + 1;
    end note_physical_destroy;

    function snapshot return Diagnostic_Snapshot is
    begin
      return value;
    end snapshot;

  end Diagnostic_Control;

  procedure free_provider is new Ada.Unchecked_Deallocation
    (object => Provider_Implementation,
     name   => Provider_Implementation_Access);

  procedure free_display_instance is new Ada.Unchecked_Deallocation
    (object => Guiyom.Display.Context'class,
     name   => Guiyom.Display_Factory.Instance_Access);

  procedure free_backend_task is new Ada.Unchecked_Deallocation
    (object => Backend_Task,
     name   => Backend_Task_Access);

  procedure require_reference_context (self : Guiyom.Display.Context'class) is
  begin
    if self not in Context'class then
      raise Program_Error with
        "Guiyom.Display.Reference_Provider requires a reference Context";
    end if;
  end require_reference_context;

  function create_provider (owner : in out Provider_Owner)
  return Clair.Status.Code is
  begin
    return create_provider (owner, Guiyom.Display_Factory.Reconnect);
  end create_provider;

  function create_provider
    (owner : in out Provider_Owner;
     policy : Guiyom.Display_Factory.Terminal_Failure_Policy)
  return Clair.Status.Code is
  begin
    if owner.provider /= null then
      return Clair.Status.INVALID_STATE;
    end if;

    begin
      owner.provider := new Provider_Implementation (policy);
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

  procedure reset_diagnostics (owner : in out Provider_Owner) is
  begin
    if owner.provider = null then
      raise Program_Error with "Reference Provider Owner is not initialized";
    end if;

    owner.provider.lifecycle_state.reset_diagnostics;
    owner.provider.diagnostic_state.reset;
  end reset_diagnostics;

  procedure fail_next
    (owner : in out Provider_Owner;
     point : Failure_Point) is
  begin
    if owner.provider = null then
      raise Program_Error with "Reference Provider Owner is not initialized";
    end if;
    if point = No_Failure then
      raise Program_Error with "No_Failure is not an injection point";
    end if;

    owner.provider.diagnostic_state.set_failure (point);
  end fail_next;

  procedure make_storage_release_unknown
    (owner : in out Provider_Owner; prior_storage_calls : out Natural) is
  begin
    if owner.provider = null then
      raise Program_Error with "Reference Provider Owner is not initialized";
    end if;
    owner.provider.diagnostic_state.arm_storage_unknown (prior_storage_calls);
  end make_storage_release_unknown;

  procedure retain_one_storage_release (owner : in out Provider_Owner) is
  begin
    if owner.provider = null then
      raise Program_Error with "Reference Provider Owner is not initialized";
    end if;
    owner.provider.diagnostic_state.arm_storage_once;
  end retain_one_storage_release;

  procedure set_preparation_retained
    (owner : in out Provider_Owner; retained : Boolean) is
  begin
    if owner.provider = null then
      raise Program_Error with "Reference Provider Owner is not initialized";
    end if;
    owner.provider.diagnostic_state.set_preparation_gate (retained);
  end set_preparation_retained;

  procedure set_storage_retained
    (owner : in out Provider_Owner; retained : Boolean) is
  begin
    if owner.provider = null then
      raise Program_Error with "Reference Provider Owner is not initialized";
    end if;
    owner.provider.diagnostic_state.set_storage_gate (retained);
  end set_storage_retained;

  function diagnostics (owner : Provider_Owner) return Diagnostic_Snapshot
  is
    result : Diagnostic_Snapshot;
  begin
    if owner.provider = null then
      raise Program_Error with "Reference Provider Owner is not initialized";
    end if;

    result                     := owner.provider.diagnostic_state.snapshot;
    result.provider_references :=
      owner.provider.lifecycle_state.reference_total;
    result.global_initializations :=
      owner.provider.lifecycle_state.initialization_total;
    result.global_finalizations :=
      owner.provider.lifecycle_state.finalization_total;
    return result;
  end diagnostics;

  overriding function get_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return REFERENCE_PROVIDER_ID;
  end get_identity;

  overriding function get_capabilities (self : Provider_Implementation)
  return Guiyom.Display_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return
      (supports_windowed_targets => True,
       supports_headless_targets => True,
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

  overriding function acquire (self : in out Provider_Implementation)
  return Clair.Status.Code
  is
    is_first : Boolean;
    status   : Clair.Status.Code;
  begin
    self.lifecycle_state.begin_acquire (is_first, status);
    if status /= Clair.Status.OK then
      return status;
    end if;

    self.diagnostic_state.note_provider_acquire;

    if is_first then
      self.lifecycle_state.complete_acquire (True);
    end if;

    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Provider_Implementation)
  return Clair.Status.Code
  is
    is_last : Boolean;
    status  : Clair.Status.Code;
  begin
    self.lifecycle_state.begin_release (is_last, status);
    if status /= Clair.Status.OK then
      return status;
    end if;

    if is_last then
      self.lifecycle_state.complete_release (True);
    end if;

    self.diagnostic_state.note_provider_release;
    return Clair.Status.OK;
  end release;

  overriding function get_terminal_failure_policy
    (self : Provider_Implementation)
  return Guiyom.Display_Factory.Terminal_Failure_Policy is
  begin
    return self.failure_policy;
  end get_terminal_failure_policy;

  overriding function create_instance
    (self     : in out Provider_Implementation;
     instance : out Guiyom.Display_Factory.Instance_Access)
  return Clair.Status.Code
  is
    failure  : Failure_Point;
    identity : Natural;
    status   : Clair.Status.Code;
  begin
    instance := null;
    self.diagnostic_state.note_create_attempt;
    self.lifecycle_state.begin_instance_create (status);
    if status /= Clair.Status.OK then
      return status;
    end if;

    begin
      self.diagnostic_state.take_failure (failure);
      if failure = Create_Before_Allocation then
        self.lifecycle_state.complete_instance_create (False);
        return Clair.Status.INTERNAL_ERROR;
      end if;

      self.diagnostic_state.allocate_identity (identity);
      instance := new Context;
      Guiyom.Display.prepare_control_storage (instance.all);
      Context(instance.all).provider_owner_address := self'address;
      Context(instance.all).diagnostic_state :=
        self.diagnostic_state'unchecked_access;
      Context(instance.all).identity := identity;
      Context(instance.all).fail_startup := failure = Startup_Failure;

      if failure = Create_After_Allocation then
        free_display_instance (instance);
        self.lifecycle_state.complete_instance_create (False);
        return Clair.Status.INTERNAL_ERROR;
      end if;

      self.diagnostic_state.note_create_success;
    exception
      when Storage_Error =>
        if instance /= null then
          free_display_instance (instance);
        end if;
        self.lifecycle_state.complete_instance_create (False);
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        if instance /= null then
          free_display_instance (instance);
        end if;
        self.lifecycle_state.complete_instance_create (False);
        return Clair.Status.INTERNAL_ERROR;
    end;

    self.lifecycle_state.complete_instance_create (True);
    return Clair.Status.OK;
  end create_instance;

  overriding function prepare_instance_release
    (self        : in out Provider_Implementation;
     instance    : Guiyom.Display_Factory.Instance_Access;
     diagnostics : out Guiyom.Display.Release_Diagnostic_Snapshot;
     outcome     : out Guiyom.Display_Factory.Release_Preparation_Outcome)
  return Clair.Status.Code
  is
    retained : Boolean;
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

    self.diagnostic_state.take_preparation_gate (retained);
    if retained then
      outcome := Guiyom.Display_Factory.Release_Retryable;
      return Clair.Status.OK;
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
    retained, unknown : Boolean;
  begin
    outcome := Guiyom.Display_Factory.Storage_Retained;
    if instance = null or else
       not (instance.all in Context'class) or else
       Context(instance.all).provider_owner_address /= self'address
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    self.diagnostic_state.take_storage_gate (retained, unknown);
    if unknown then
      outcome := Guiyom.Display_Factory.Storage_Outcome_Unknown;
      return Clair.Status.OK;
    end if;
    if retained then
      return Clair.Status.OK;
    end if;

    self.lifecycle_state.begin_instance_release (status);
    if status /= Clair.Status.OK then
      return status;
    end if;

    begin
      self.diagnostic_state.note_destroy;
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

  protected body Clipboard_Wake_Control is
    procedure request is
    begin
      pending := True;
    end request;

    procedure take (requested : out Boolean) is
    begin
      requested := pending and then not paused;
      if requested then
        pending := False;
      end if;
    end take;

    procedure pause is
    begin
      paused := True;
    end pause;

    procedure resume is
    begin
      paused := False;
    end resume;
  end Clipboard_Wake_Control;

  overriding function capabilities (self : Context)
  return Guiyom.Protocol.Clipboard.Capabilities
  is
    pragma unreferenced (self);
  begin
    return
      (text_read            => True,
       text_write           => True,
       clear                => True,
       change_notifications => True,
       max_text_bytes       => Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES);
  end capabilities;

  overriding procedure set_text
    (self : in out Context;
     text : String)
  is
    pragma unreferenced (text);
  begin
    self.clipboard_self_owned := True;
    Guiyom.Protocol.Clipboard.release_text (self.clipboard_external_text);
    Guiyom.Display.Clipboard.publish_changed (self);
  end set_text;

  overriding procedure clear (self : in out Context) is
  begin
    self.clipboard_self_owned := False;
    Guiyom.Protocol.Clipboard.release_text (self.clipboard_external_text);
    Guiyom.Display.Clipboard.publish_changed (self);
  end clear;

  overriding procedure request_text
    (self       : in out Context;
     request_id : Guiyom.Protocol.Clipboard.Request_Id) is
  begin
    if self.clipboard_self_owned then
      Guiyom.Display.Clipboard.publish_text
        (self, request_id, Guiyom.Display.Clipboard.owned_text (self));
    elsif self.clipboard_external_text /= null then
      Guiyom.Display.Clipboard.publish_text
        (self, request_id, self.clipboard_external_text.all);
    else
      Guiyom.Display.Clipboard.publish_no_text (self, request_id);
    end if;
  end request_text;

  overriding function request_processing (self : in out Context)
  return Clair.Status.Code is
  begin
    self.clipboard_wake.request;
    return Clair.Status.OK;
  end request_processing;

  procedure process_control_commands (ctx : in out Context)
  is
    display_context  : Guiyom.Display.Context renames
      Guiyom.Display.Context(ctx);
    command          : Guiyom.Display_Commands.Command_Access := null;
    found            : Boolean := False;
    execution_failed : Boolean := False;
    execution_error  : Ada.Exceptions.Exception_Occurrence;
    wake_status      : Clair.Status.Code;
  begin
    if display_context.channels = null or else
       display_context.channels.control_consumer = null or else
       not Guiyom.Display_Commands.Channel.has_pending
         (display_context.channels.control_consumer.all)
    then
      return;
    end if;

    -- The managed reference backend owns the same EBRA command-consumer
    -- boundary as production backends.  Consume the readiness hint before
    -- draining the bounded DCTR buffer so long-running tests cannot retain an
    -- ever-signaled wakeup while command ownership has already moved.
    wake_status := Guiyom.Display_Commands.Channel.consume_wakeup
      (display_context.channels.control_consumer.all);
    if wake_status /= Clair.Status.OK then
      raise Program_Error with
        "reference backend failed to consume DCTR wakeup";
    end if;

    loop
      Guiyom.Display_Commands.Channel.get
        (display_context.channels.control_consumer.all, command, found);
      exit when not found;

      if command /= null then
        Guiyom.Display.Command_Execution.execute_and_release
          (command, ctx, execution_failed, execution_error);
        if execution_failed then
          Clair.Log.error
            ("Reference Display: command execution failed - " &
             Ada.Exceptions.exception_information (execution_error));
        end if;
      end if;
    end loop;
  end process_control_commands;

  task body Backend_Task is
    target_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    lease  : Guiyom.Display.Resource_Lease;
    valid  : Boolean := False;
    ctx    : Context renames Context(parent.all);
    control_processing_paused : Boolean :=
      ctx.pause_control_on_startup_for_test;
  begin
    accept start do
      ctx.diagnostic_state.all.note_worker_start;
    end start;

    loop
      select
        accept hold_resource (handle : Guiyom.Window_Handle) do
          target_handle := handle;
        end hold_resource;

        parent.all.acquire_resource_lease (target_handle, lease);
        valid             := Guiyom.Display.is_valid (lease);
        ctx.lease_valid   := valid;
        ctx.lease_entered := True;

        if not valid then
          raise Program_Error with
            "managed reference backend lease acquisition failed";
        end if;

        ctx.diagnostic_state.all.note_execution_lease_acquire;
        accept release_resource;

        if valid then
          Guiyom.Display.release (lease);
          valid := False;
        end if;

        ctx.diagnostic_state.all.note_execution_lease_release;
      or
        accept replace_clipboard_from_external (text : String) do
          Guiyom.Protocol.Clipboard.release_text (ctx.clipboard_external_text);
          ctx.clipboard_external_text := Guiyom.Protocol.Clipboard.copy_text (text);
          ctx.clipboard_self_owned    := False;
          Guiyom.Display.Clipboard.publish_changed (ctx);
        end replace_clipboard_from_external;
      or
        accept clear_clipboard_from_external do
          Guiyom.Protocol.Clipboard.release_text (ctx.clipboard_external_text);
          ctx.clipboard_self_owned := False;
          Guiyom.Display.Clipboard.publish_changed (ctx);
        end clear_clipboard_from_external;
      or
        accept pause_control_processing do
          control_processing_paused := True;
        end pause_control_processing;
      or
        accept complete_creation_for_test
          (attempt : Guiyom.Display.Native_Creation_Attempt;
           result : out Guiyom.Display.Native_Completion_Result)
        do
          result := Guiyom.Display.complete_window_creation (ctx, attempt);
        end complete_creation_for_test;
      or
        accept resume_control_processing do
          control_processing_paused := False;
        end resume_control_processing;
      or
        accept stop;
        exit;
      or
        accept crash_for_test;
        raise Program_Error with "injected reference backend executor fatal";
      or
        delay 0.001;
      end select;

      if not control_processing_paused then
        process_control_commands (ctx);
      end if;

      declare
        requested : Boolean;
      begin
        ctx.clipboard_wake.take (requested);
        if requested then
          Guiyom.Display.Clipboard.process_pending (ctx);
        end if;
      end;
    end loop;

    ctx.diagnostic_state.all.note_worker_stop;
  exception
    when others =>
      if valid then
        begin
          Guiyom.Display.release (lease);
        exception
          when others =>
            null;
        end;
      end if;

      ctx.backend_task_crash_count := ctx.backend_task_crash_count + 1;
      declare
        is_new : Boolean;
      begin
        Guiyom.Display.record_terminal_failure
          (parent.all, 7101, is_new);
      end;
      ctx.diagnostic_state.all.note_worker_crash;
      ctx.diagnostic_state.all.note_worker_stop;
  end Backend_Task;

  overriding procedure startup_backend (self : in out Context) is
  begin
    self.diagnostic_state.all.note_startup;

    if self.fail_startup then
      self.fail_startup := False;
      raise Program_Error with "injected reference backend startup failure";
    end if;

    if self.backend_task /= null then
      raise Program_Error with "reference backend already started";
    end if;

    self.is_shutdown  := False;
    self.backend_task := new Backend_Task (self'unchecked_access);
    self.backend_task.start;
  exception
    when others =>
      if self.backend_task /= null then
        abort self.backend_task.all;
        free_backend_task (self.backend_task);
      end if;
      raise;
  end startup_backend;

  overriding procedure shutdown_backend (self : in out Context) is
  begin
    if self.is_shutdown then
      return;
    end if;
    if self.backend_task /= null then
      if not self.backend_task.all'terminated then
        self.backend_task.stop;
      end if;

      while not self.backend_task.all'terminated loop
        delay 0.001;
      end loop;

      free_backend_task (self.backend_task);
    end if;

    Guiyom.Protocol.Clipboard.release_text (self.clipboard_external_text);
    self.clipboard_self_owned := False;
    self.diagnostic_state.all.note_shutdown;
  end shutdown_backend;

  overriding procedure complete_shutdown (self : in out Context) is
  begin
    self.is_shutdown := True;
  end complete_shutdown;

  overriding function get_native_window_capabilities (self : Context)
  return Guiyom.Display.Native_Window_Capabilities is
  begin
    return
      (absolute_position_request => self.absolute_position_supported,
       undecorated_creation      => self.undecorated_creation_supported,
       non_activating_auxiliary_creation =>
         self.non_activating_auxiliary_creation_supported,
       ordinary_menu_creation => self.ordinary_menu_creation_supported,
       active_focus_request      => self.active_focus_supported,
       client_size_request       => self.client_size_request_supported,
       resizable_control         => self.resizable_control_supported,
       transient_relationship => True,
            others                    => False);
  end get_native_window_capabilities;

  overriding procedure apply_window_size_control
    (self          : in out Context;
     native_handle : System.Address;
     snapshot      : Guiyom.Window_Control.Size_Control_Snapshot)
  is
    pragma unreferenced (self, native_handle, snapshot);
  begin
    null;
  end apply_window_size_control;

  protected body Initial_Typography_Control is
    function get return Guiyom.Display.Initial_Typography_Observation is
    begin
      return value;
    end get;
    procedure set (result : Guiyom.Display.Initial_Typography_Observation) is
    begin
      value := result;
    end set;
  end Initial_Typography_Control;

  overriding function query_initial_typography (self : in out Context)
  return Guiyom.Display.Initial_Typography_Observation is
  begin
    return self.initial_typography.get;
  end query_initial_typography;

  procedure set_initial_typography_for_test
    (self : in out Guiyom.Display.Context'class;
     result : Guiyom.Display.Initial_Typography_Observation)
  is
    object : Context renames Context(self);
  begin
    object.initial_typography.set(result);
  end set_initial_typography_for_test;

  overriding function query_usable_area
    (self : in out Context;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Usable_Area_Query_Result
  is
    pragma unreferenced (x, y);
  begin
    return self.usable_area_result;
  end query_usable_area;

  procedure set_usable_area_result
    (self   : in out Guiyom.Display.Context'class;
     result : Guiyom.Usable_Area_Query_Result) is
  begin
    require_reference_context (self);
    Context(self).usable_area_result := result;
  end set_usable_area_result;

  procedure set_absolute_position_supported
    (self      : in out Guiyom.Display.Context'class;
     supported : Boolean) is
  begin
    require_reference_context (self);
    Context(self).absolute_position_supported := supported;
  end set_absolute_position_supported;

  procedure set_resizable_control_supported
    (self      : in out Guiyom.Display.Context'class;
     supported : Boolean) is
  begin
    require_reference_context (self);
    Context(self).resizable_control_supported := supported;
  end set_resizable_control_supported;

  procedure set_client_size_request_supported
    (self      : in out Guiyom.Display.Context'class;
     supported : Boolean) is
  begin
    require_reference_context (self);
    Context(self).client_size_request_supported := supported;
  end set_client_size_request_supported;

  procedure set_active_focus_supported
    (self      : in out Guiyom.Display.Context'class;
     supported : Boolean) is
  begin
    require_reference_context (self);
    Context(self).active_focus_supported := supported;
  end set_active_focus_supported;

  procedure set_undecorated_creation_supported
    (self      : in out Guiyom.Display.Context'class;
     supported : Boolean) is
  begin
    require_reference_context (self);
    Context(self).undecorated_creation_supported := supported;
  end set_undecorated_creation_supported;

  procedure set_ordinary_show_mode
    (self : in out Guiyom.Display.Context'class; mode : Ordinary_Show_Mode) is
  begin
    require_reference_context (self);
    Context (self).show_mode := mode;
  end set_ordinary_show_mode;

  function capture_show_observation (self : Guiyom.Display.Context'class)
    return Show_Observation is
  begin
    require_reference_context (self);
    return (Context (self).observed_shows, Context (self).observed_restacks,
            Context (self).observed_focus_requests,
            Context (self).observed_show_revision);
  end capture_show_observation;

  overriding procedure show_window
    (self : in out Context; handle : Guiyom.Window_Handle;
     is_modal : Boolean := False;
     parent_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
     activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
     input_revision : Guiyom.Window_Control.Control_Revision := 0)
  is
    use type Guiyom.Display_Channels.Ordinary_Presentation_Access;
    observed : Guiyom.Display_Channels.Presentation_Snapshot;
    accepted : Boolean;
  begin
    self.observed_shows := self.observed_shows + 1;
    self.observed_show_revision := input_revision;
    if Guiyom.Display.Context (self).channels /= null and then Guiyom.Display.Context (self).channels.ordinary_presentation /= null then
      observed := Guiyom.Display.Context (self).channels.ordinary_presentation.snapshot;
      if observed.occupied and then observed.key.handle = handle then
        case self.show_mode is
          when Manual_Owner => null;
          when Withhold_Show => return;
          when Cancel_Refresh =>
            cancel_ordinary
              (self, observed.key, observed.native_revision,
               Guiyom.Display_Channels.Outside_Input, accepted);
            Guiyom.Display.Context (self).channels.ordinary_presentation.admit_native
              (observed.key, input_revision, accepted);
            if accepted then
              raise Program_Error with "Reference reopened canceled ordinary Show";
            end if;
            return;
          when Admit_Show =>
            Guiyom.Display.Context (self).channels.ordinary_presentation.admit_native
              (observed.key, input_revision, accepted);
            if not accepted then return; end if;
        end case;
      end if;
    end if;
    Guiyom.Display.Resource_Pool.Tester.show_window
      (Guiyom.Display.Resource_Pool.Tester.Context (self), handle, is_modal,
       parent_handle, activation_mode, input_revision);
  end show_window;

  overriding procedure restack_window
    (self : in out Context; handle : Guiyom.Window_Handle) is
  begin
    self.observed_restacks := self.observed_restacks + 1;
    Guiyom.Display.Resource_Pool.Tester.restack_window
      (Guiyom.Display.Resource_Pool.Tester.Context (self), handle);
  end restack_window;

  overriding procedure request_active_focus
    (self : in out Context; handle : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0) is
  begin
    self.observed_focus_requests := self.observed_focus_requests + 1;
    Guiyom.Display.Resource_Pool.Tester.request_active_focus
      (Guiyom.Display.Resource_Pool.Tester.Context (self), handle, timestamp);
  end request_active_focus;

  procedure set_ordinary_menu_creation_supported
    (self : in out Guiyom.Display.Context'class; supported : Boolean) is
  begin
    require_reference_context (self);
    Context(self).ordinary_menu_creation_supported := supported;
  end set_ordinary_menu_creation_supported;

  function ordinary_snapshot (self : Guiyom.Display.Context'class)
    return Guiyom.Display_Channels.Presentation_Snapshot is
  begin
    require_reference_context (self);
    return self.channels.ordinary_presentation.snapshot;
  end ordinary_snapshot;

  procedure admit_ordinary
    (self : in out Guiyom.Display.Context'class;
     key : Guiyom.Display_Channels.Presentation_Key;
     revision : Guiyom.Display_Channels.Presentation_Revision; accepted : out Boolean) is
  begin
    require_reference_context (self);
    self.channels.ordinary_presentation.admit_native (key, revision, accepted);
  end admit_ordinary;

  procedure cancel_ordinary
    (self : in out Guiyom.Display.Context'class;
     key : Guiyom.Display_Channels.Presentation_Key;
     revision : Guiyom.Display_Channels.Presentation_Revision;
     reason : Guiyom.Display_Channels.Cancellation_Reason; accepted : out Boolean)
  is
    status : Clair.Status.Code;
  begin
    require_reference_context (self);
    self.channels.ordinary_presentation.cancel_native (key, revision, reason, accepted);
    if accepted then
      status := Guiyom.Events.Queue.signal (self.channels.event_queue.all);
      if status /= Clair.Status.OK then
        raise Program_Error with "Reference ordinary cancellation signal failed";
      end if;
    end if;
  end cancel_ordinary;

  procedure retire_ordinary
    (self : in out Guiyom.Display.Context'class;
     key : Guiyom.Display_Channels.Presentation_Key) is
  begin
    require_reference_context (self);
    self.channels.ordinary_presentation.retire_native (key);
  end retire_ordinary;

  procedure set_non_activating_auxiliary_creation_supported
    (self      : in out Guiyom.Display.Context'class;
     supported : Boolean) is
  begin
    require_reference_context (self);
    Context(self).non_activating_auxiliary_creation_supported := supported;
  end set_non_activating_auxiliary_creation_supported;

  overriding procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address) is
  begin
    Guiyom.Display.Resource_Pool.Tester.destroy_native_window
      (Guiyom.Display.Resource_Pool.Tester.Context(self),
       native_handle,
       device_context);
    self.diagnostic_state.all.note_physical_destroy;
  end destroy_native_window;

  overriding function get_backend_crash_count (self : Context) return Natural is
  begin
    return self.backend_task_crash_count;
  end get_backend_crash_count;

  function instance_identity (self : Guiyom.Display.Context'class)
  return Natural is
  begin
    require_reference_context (self);
    return Context(self).identity;
  end instance_identity;

  procedure hold_execution_lease
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle)
  is
    ctx : Context renames Context(self);
  begin
    if ctx.backend_task = null then
      raise Program_Error with "reference backend is not running";
    end if;

    ctx.lease_entered := False;
    ctx.lease_valid   := False;
    ctx.backend_task.hold_resource (handle);
  end hold_execution_lease;

  procedure release_execution_lease (self : in out Guiyom.Display.Context'class)
  is
    ctx : Context renames Context(self);
  begin
    if ctx.backend_task = null then
      raise Program_Error with "reference backend is not running";
    end if;

    ctx.backend_task.release_resource;
  end release_execution_lease;

  function execution_lease_entered (self : Guiyom.Display.Context'class)
  return Boolean is
  begin
    require_reference_context (self);
    return Context(self).lease_entered;
  end execution_lease_entered;

  function execution_lease_is_valid (self : Guiyom.Display.Context'class)
  return Boolean is
  begin
    require_reference_context (self);
    return Context(self).lease_valid;
  end execution_lease_is_valid;

  function shown_window_count (self : Guiyom.Display.Context'class)
  return Natural is
  begin
    require_reference_context (self);
    return Guiyom.Display.Resource_Pool.Tester.shown_window_count
      (Guiyom.Display.Resource_Pool.Tester.Context(self));
  end shown_window_count;

  function hidden_window_count (self : Guiyom.Display.Context'class)
  return Natural is
  begin
    require_reference_context (self);
    return Guiyom.Display.Resource_Pool.Tester.hidden_window_count
      (Guiyom.Display.Resource_Pool.Tester.Context(self));
  end hidden_window_count;

  procedure select_next_free_slot
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle) is
  begin
    require_reference_context (self);
    Guiyom.Display.Resource_Pool.Tester.select_next_free_slot
      (Guiyom.Display.Resource_Pool.Tester.Context'class(self),
       handle);
  end select_next_free_slot;

  procedure replace_clipboard_from_external
    (self : in out Guiyom.Display.Context'class;
     text : String)
  is
    ctx : Context renames Context(self);
  begin
    if ctx.backend_task = null then
      raise Program_Error with "reference backend is not running";
    elsif not Guiyom.Protocol.Clipboard.is_text_size_supported (text) then
      raise Constraint_Error with "reference Clipboard fixture text is too large";
    end if;
    ctx.backend_task.replace_clipboard_from_external (text);
  end replace_clipboard_from_external;

  procedure clear_clipboard_from_external
    (self : in out Guiyom.Display.Context'class)
  is
    ctx : Context renames Context(self);
  begin
    if ctx.backend_task = null then
      raise Program_Error with "reference backend is not running";
    end if;
    ctx.backend_task.clear_clipboard_from_external;
  end clear_clipboard_from_external;

  procedure pause_clipboard_processing
    (self : in out Guiyom.Display.Context'class)
  is
    ctx : Context renames Context(self);
  begin
    ctx.clipboard_wake.pause;
  end pause_clipboard_processing;

  procedure resume_clipboard_processing
    (self : in out Guiyom.Display.Context'class)
  is
    ctx : Context renames Context(self);
  begin
    ctx.clipboard_wake.resume;
  end resume_clipboard_processing;

  procedure complete_creation_for_test
    (self : in out Guiyom.Display.Context'class;
     attempt : Guiyom.Display.Native_Creation_Attempt;
     result : out Guiyom.Display.Native_Completion_Result)
  is
    ctx : Context renames Context(self);
  begin
    if ctx.backend_task = null or else ctx.backend_task.all'terminated then
      raise Program_Error with "Reference completion requires live native executor";
    end if;
    ctx.backend_task.complete_creation_for_test (attempt, result);
  end complete_creation_for_test;

  procedure pause_control_processing
    (self : in out Guiyom.Display.Context'class)
  is
    ctx : Context renames Context(self);
  begin
    if ctx.backend_task = null then
      -- Test startup hook runs before backend startup. No consumer can yet
      -- borrow DCTR, so a task-local initially paused state is sufficient.
      ctx.pause_control_on_startup_for_test := True;
      return;
    end if;
    ctx.backend_task.pause_control_processing;
  end pause_control_processing;

  procedure resume_control_processing
    (self : in out Guiyom.Display.Context'class)
  is
    ctx : Context renames Context(self);
  begin
    if ctx.backend_task = null then
      raise Program_Error with "reference backend is not running";
    end if;
    ctx.backend_task.resume_control_processing;
  end resume_control_processing;

  procedure crash_backend_for_test
    (self : in out Guiyom.Display.Context'class)
  is
    ctx : Context renames Context(self);
  begin
    if ctx.backend_task = null or else ctx.backend_task.all'terminated then
      raise Program_Error with "Reference backend is not running";
    end if;
    ctx.backend_task.crash_for_test;
    for attempt in 1 .. 1000 loop
      exit when ctx.backend_task.all'terminated;
      delay 0.001;
    end loop;
    if not ctx.backend_task.all'terminated then
      raise Program_Error with "Reference executor fatal did not terminate";
    end if;
  end crash_backend_for_test;


end Guiyom.Display.Reference_Provider;

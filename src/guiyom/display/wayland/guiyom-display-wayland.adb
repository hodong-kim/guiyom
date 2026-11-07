-- ============================================================================
-- guiyom-display-wayland.adb
-- Copyright (c) 2025, 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Channels;
with Guiyom.Display.Wayland.Host_Binding;
with Guiyom.Display.Command_Execution;
with Guiyom.Display_Commands;
with Clair.Errno;
with Clair.Event_Loop;
with Ada.Exceptions;
with Ada.Unchecked_Conversion;
with Clair.Log;
with Interfaces.C.Strings;
with Ada.Unchecked_Deallocation;
with Guiyom.Display_Commands.Channel;
with Guiyom.Display.Clipboard;
with Guiyom.Protocol.Window_Control;
with Guiyom.Provider_Identity.Host_Raster;
with Guiyom.Provider_Identity.Wayland;

package body Guiyom.Display.Wayland is



  use type Guiyom.Window_Control.Control_Revision;
  use type Guiyom.Display_Provider.Provider_Access;

  use type Guiyom.Display_Channels.Bundle_Access;
  use type Ada.Exceptions.Exception_Id;

  use type Interfaces.C.int;
  use type Interfaces.C.unsigned;
  use type Interfaces.C.Strings.chars_ptr;
  use type Interfaces.C.size_t;
  use type Interfaces.Unsigned_32;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Display_Commands.Command_Access;
  use type Interfaces.Integer_64;
  use type Clair.Event_Loop.Source_Handle;
  use type Clair.Status.Code;
  use type Guiyom.Display_Factory.Instance_Access;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Protocol.Clipboard.Request_Id;
  use type Guiyom.Protocol.Clipboard.Text_Access;
  use type Guiyom.Raster_Allocation.Budget_Access;

  procedure free_display_instance is new Ada.Unchecked_Deallocation
    (object => Guiyom.Display.Context'class,
     name   => Guiyom.Display_Factory.Instance_Access);

  procedure free_provider is new Ada.Unchecked_Deallocation
    (object => Provider_Implementation,
     name   => Provider_Implementation_Access);

  function next_host_turn_incarnation (current : Interfaces.Unsigned_64)
    return Interfaces.Unsigned_64 is
  begin
    if current = Interfaces.Unsigned_64'Last then
      raise Program_Error with "Wayland host: Turn incarnation exhausted";
    end if;
    return current + 1;
  end next_host_turn_incarnation;

  protected body Host_Receipt_Control is
    procedure installed (result : Host_Registration_Result) is
    begin
      if installation_settled then
        raise Program_Error with "Wayland host: duplicate installation";
      end if;
      installation_settled := True;
      -- An installer can request stop or violate work admission before it
      -- returns. That revocation must not erase its durable ownership result.
      if value.phase = Host_Uncertain then return; end if;
      case result is
        when Host_Installed =>
          if value.phase = Host_Unbound then value.phase := Host_Running; end if;
        when Host_No_Acquisition =>
          value.native_settled := True;
          value.phase := Host_Quiescent;
        when Host_Known_Retained =>
          value.phase := Host_Stop_Requested;
          value.wake_pending := True;
        when Host_Unknown => value.phase := Host_Uncertain;
      end case;
    end installed;

    procedure request_stop (failure : Integer) is
    begin
      if value.phase in Host_Quiescent | Host_Uncertain then return; end if;
      if value.first_failure = 0 and then failure /= 0 then
        value.first_failure := failure;
        value.failure_pending := True;
      end if;
      if value.phase in Host_Unbound | Host_Running then
        value.phase := Host_Stop_Requested;
      end if;
      value.wake_pending := True;
    end request_stop;

    procedure request_work is
    begin
      if value.phase = Host_Running then value.wake_pending := True; end if;
    end request_work;

    procedure begin_turn
      (retirement : Boolean; accepted : out Boolean;
       incarnation : out Interfaces.Unsigned_64) is
    begin
      incarnation := 0;
      accepted := installation_settled and then not value.turn_active and then
        not value.native_settled and then
        (if retirement then value.phase = Host_Returned_Stop
         else value.phase = Host_Running);
      if accepted then
        value.turn_incarnation := next_host_turn_incarnation (value.turn_incarnation);
        incarnation := value.turn_incarnation;
        value.turn_active := True;
        value.retirement_turn := retirement;
      end if;
    end begin_turn;

    procedure try_borrow_operation (retirement : Boolean; accepted : out Boolean) is
    begin
      accepted := value.turn_active and then not value.operation_borrowed and then
        value.retirement_turn = retirement and then
        (if retirement then value.phase = Host_Returned_Stop
         else value.phase = Host_Running);
      if accepted then value.operation_borrowed := True; end if;
    end try_borrow_operation;

    procedure return_operation is
    begin
      -- Stop or Unknown may revoke admission while the admitted operation runs.
      -- Its exact borrow must still settle before the enclosing Turn can end.
      if not value.turn_active or else not value.operation_borrowed then
        raise Program_Error with "Wayland host: no borrowed operation";
      end if;
      value.operation_borrowed := False;
    end return_operation;

    procedure end_turn (incarnation : Interfaces.Unsigned_64) is
    begin
      if incarnation = 0 or else incarnation /= value.turn_incarnation or else
         not value.turn_active or else value.operation_borrowed then
        raise Program_Error with "Wayland host: no unborrowed admitted turn";
      end if;
      value.turn_active := False;
      value.retirement_turn := False;
    end end_turn;

    procedure after_return is
    begin
      if not installation_settled or else value.turn_active then
        raise Program_Error with "Wayland host: installation/outer turn has not returned";
      end if;
      if value.phase = Host_Stop_Requested then
        value.phase := Host_Returned_Stop;
      end if;
    end after_return;

    procedure wake_delivered is
    begin
      value.wake_pending := False;
    end wake_delivered;

    procedure failure_delivered is
    begin
      value.failure_pending := False;
    end failure_delivered;

    procedure permit_terminal_disposal is
    begin
      if not installation_settled or else
         value.phase /= Host_Returned_Stop or else value.turn_active
      then
        raise Program_Error with "Wayland host: disposal before callback return";
      end if;
      value.terminal_disposal := True;
    end permit_terminal_disposal;

    procedure seal_native_settled is
    begin
      if value.phase /= Host_Returned_Stop or else
         not value.turn_active or else not value.retirement_turn or else
         value.native_settled
      then
        raise Program_Error with "Wayland host: invalid native settlement";
      end if;
      value.native_settled := True;
    end seal_native_settled;

    procedure uncertain is
    begin
      value.phase := Host_Uncertain;
    end uncertain;

    procedure complete_removal (port : in out Host_Port) is
    begin
      if not installation_settled or else value.phase /= Host_Returned_Stop or else
         value.turn_active or else not value.native_settled
      then
        raise Program_Error with "Wayland host: removal before native settlement";
      end if;
      port.ctx := null;
      port.identity := (others => <>);
      value.phase := Host_Quiescent;
      -- Last action; Context can be freed as soon as this lock is released.
    end complete_removal;

    function snapshot return Host_Release_View is
    begin
      return value;
    end snapshot;
  end Host_Receipt_Control;

  protected body Host_Context_Pin is
    procedure bind (ctx : Context_Access) is
    begin
      -- Sole caller owns Creating_Instance and has checked live count zero.
      -- Allocation has succeeded; publication is an infallible scalar action.
      -- The immutable host-issued identity is single-use even if startup later
      -- reports No_Acquisition. Allocation failure never reaches this action.
      current := ctx;
      consumed := True;
    end bind;

    procedure clear (ctx : Context_Access) is
    begin
      if current /= ctx then
        raise Program_Error with "Wayland host: foreign Context pin release";
      end if;
      current := null;
    end clear;

    function binding_consumed return Boolean is
    begin
      return consumed;
    end binding_consumed;

    function teardown_allowed return Boolean is
      view : Host_Release_View;
    begin
      if current = null then return True; end if;
      view := current.borrowed_host.receipt.value.snapshot;
      return not view.turn_active and then
        view.phase in Host_Unbound | Host_Returned_Stop |
                      Host_Quiescent | Host_Uncertain;
    end teardown_allowed;
  end Host_Context_Pin;

  overriding procedure validate_session_teardown_context
    (self : Provider_Implementation) is
  begin
    if self.host_config.enabled and then not self.host_pin.teardown_allowed then
      raise Program_Error with
        "Wayland host: Session finalize requires the after-return stop boundary";
    end if;
  end validate_session_teardown_context;

  protected body Teardown_Diagnostic_State is

    procedure reset is
    begin
      valid                   := False;
      completed               := False;
      had_failure             := False;
      first_failure_code      := 0;
      cleanup_operation_count := 0;
    end reset;

    procedure record_failure (status : Clair.Status.Code) is
    begin
      if status = Clair.Status.OK then
        return;
      end if;

      valid       := True;
      had_failure := True;
      if first_failure_code = 0 then
        first_failure_code := Integer(status);
      end if;
    end record_failure;

    procedure record_cleanup_operation (status : Clair.Status.Code) is
    begin
      valid := True;
      if cleanup_operation_count < Natural'last then
        cleanup_operation_count := cleanup_operation_count + 1;
      end if;
      if status /= Clair.Status.OK then
        had_failure := True;
        if first_failure_code = 0 then
          first_failure_code := Integer(status);
        end if;
      end if;
    end record_cleanup_operation;

    procedure mark_completed is
    begin
      valid     := True;
      completed := True;
    end mark_completed;

    function snapshot return Guiyom.Display.Teardown_Diagnostic_Snapshot is
    begin
      return
        (valid                          => valid,
         capture_failed                 => False,
         teardown_completed             => completed,
         teardown_had_failure           => had_failure,
         shutdown_attempt_count         => 0,
         shutdown_failure_count         => 0,
         initial_shutdown_failed        => False,
         factory_shutdown_attempt_count => 0,
         factory_shutdown_failure_count => 0,
         native_cleanup_code            => first_failure_code,
         cleanup_operation_count        => cleanup_operation_count,
         flip_drain_result              => 0,
         restore_attempted              => False,
         restore_succeeded              => False,
         restore_result                 => 0,
         unreleased_present             => False);
    end snapshot;

  end Teardown_Diagnostic_State;

  function create_provider (owner : in out Provider_Owner)
  return Clair.Status.Code is
  begin
    if owner.provider /= null then
      return Clair.Status.INVALID_STATE;
    end if;

    begin
      owner.provider := Guiyom.Display_Provider.Provider_Access
        (Provider_Implementation_Access'(new Provider_Implementation));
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
    return owner.provider;
  end get_provider;

  function destroy_provider (owner : in out Provider_Owner)
  return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    if owner.provider = null then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    Provider_Implementation_Access(owner.provider).lifecycle_state.begin_destroy (status);
    if status /= Clair.Status.OK then
      return status;
    end if;

    begin
      declare
        specific : Provider_Implementation_Access :=
          Provider_Implementation_Access(owner.provider);
      begin
        free_provider (specific);
        -- Same owner slot is consumed only after the existing free succeeds.
        owner.provider := Guiyom.Display_Provider.Provider_Access(specific);
      end;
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
    return Guiyom.Provider_Identity.Wayland.DISPLAY_PROVIDER_ID;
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

  overriding procedure prepare_control_storage (self : in out Context) is
    use type Terminal_Failure_Storage.Control_Access;
    use type Host_Receipt_Storage.Control_Access;
    use type Teardown_Storage.Control_Access;
    acquire_terminal : constant Boolean := self.terminal_failure.value = null;
    acquire_receipt : constant Boolean := self.borrowed_host.receipt.value = null;
    acquire_teardown : constant Boolean := self.teardown_diagnostics.value = null;
  begin
    -- Ancestor conversion deliberately suppresses redispatch.
    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (self));
    Host_Receipt_Storage.acquire (self.borrowed_host.receipt);
    Teardown_Storage.acquire (Teardown_Storage.Owner (self.teardown_diagnostics));
  exception
    when others =>
      if acquire_teardown then
        Teardown_Storage.release
          (Teardown_Storage.Owner (self.teardown_diagnostics));
      end if;
      if acquire_receipt then
        Host_Receipt_Storage.release (self.borrowed_host.receipt);
      end if;
      if acquire_terminal then
        Terminal_Failure_Storage.release (self.terminal_failure);
      end if;
      raise;
  end prepare_control_storage;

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

    -- Creating_Instance is already reserved. A pre-reservation count check
    -- would race a second caller on the same immutable borrowed configuration.
    if self.host_config.enabled and then
       (self.lifecycle_state.live_instance_total /= 0 or else
        self.host_pin.binding_consumed)
    then
      self.lifecycle_state.complete_instance_create (False);
      return Clair.Status.INVALID_STATE;
    end if;
    begin
      instance := new Context;
      Guiyom.Display.prepare_control_storage (instance.all);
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

    -- Passive controls are now prepared on the owned, unpublished root.
    -- No allocation/native call follows this provider/config/pin publication.
    Context(instance.all).provider_owner_address := self'address;
    Context(instance.all).borrowed_host.config := self.host_config;
    if self.host_config.enabled then
      self.host_pin.bind (Context_Access(instance));
    end if;
    self.lifecycle_state.complete_instance_create (True);
    return Clair.Status.OK;
  end create_instance;

  overriding function get_terminal_failure_policy
    (self : Provider_Implementation)
  return Guiyom.Display_Factory.Terminal_Failure_Policy
  is
  begin
    return (if self.host_config.enabled then Guiyom.Display_Factory.Retire_Only
            else Guiyom.Display_Factory.Reconnect);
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

    if self.host_config.enabled then
      case Context(instance.all).borrowed_host.receipt.value.snapshot.phase is
        when Host_Unbound | Host_Quiescent => null;
        when Host_Uncertain =>
          outcome := Guiyom.Display_Factory.Release_Outcome_Unknown;
          return Clair.Status.OK;
        when others =>
          outcome := Guiyom.Display_Factory.Release_Retryable;
          return Clair.Status.OK;
      end case;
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
      if self.host_config.enabled then
        self.host_pin.clear (Context_Access(instance));
      end if;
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

    -- Wayland connections, registry objects, and input state are per-session.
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

  -----------------------------------------------------------------------------
  -- Wayland C API Imports
  -----------------------------------------------------------------------------
  function wl_display_connect (name : System.Address) return System.Address
  with import, convention => c, external_name => "wl_display_connect";

  procedure wl_display_disconnect (display : System.Address)
  with import, convention => c, external_name => "wl_display_disconnect";

  function wl_display_get_error (display : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "wl_display_get_error";
  procedure wl_proxy_destroy (proxy : System.Address)
    with Import, Convention => C, External_Name => "wl_proxy_destroy";

  function wl_display_get_fd (display : System.Address) return Interfaces.C.int
  with import, convention => c, external_name => "wl_display_get_fd";

  function wl_display_dispatch (display : System.Address)
  return Interfaces.C.int
  with import, convention => c, external_name => "wl_display_dispatch";

  function wl_display_flush (display : System.Address)
  return Interfaces.C.int
  with import, convention => c, external_name => "wl_display_flush";

  function wl_display_roundtrip (display : System.Address)
  return Interfaces.C.int
  with import, convention => c, external_name => "wl_display_roundtrip";

  function wl_display_get_registry (display : System.Address)
  return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_display_get_registry";

  function glue_registry_add_listener
    (registry : System.Address;
     data     : System.Address) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_registry_add_listener";

  function wl_compositor_create_surface (compositor : System.Address)
  return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_compositor_create_surface";

  procedure wl_surface_commit (surface : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_surface_commit";

  procedure wl_surface_attach
    (surface : System.Address;
     buffer  : System.Address;
     x : Interfaces.C.int;
     y : Interfaces.C.int)
  with import, convention => c,
       external_name => "guiyom_wayland_surface_attach";

  procedure wl_surface_damage
    (surface    : System.Address;
     x : Interfaces.C.int;
     y : Interfaces.C.int;
     w : Interfaces.C.int;
     h : Interfaces.C.int)
  with import, convention => c,
       external_name => "guiyom_wayland_surface_damage";

  procedure wl_surface_destroy (surface : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_surface_destroy";

  function glue_bind_compositor
    (registry   : System.Address;
     name       : Interfaces.C.unsigned;
     advertised : Interfaces.C.unsigned) return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_bind_compositor";

  function glue_bind_shm
    (registry   : System.Address;
     name       : Interfaces.C.unsigned;
     advertised : Interfaces.C.unsigned) return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_bind_shm";

  function glue_bind_wm_base
    (registry   : System.Address;
     name       : Interfaces.C.unsigned;
     advertised : Interfaces.C.unsigned) return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_bind_wm_base";

  function glue_bind_seat
    (registry   : System.Address;
     name       : Interfaces.C.unsigned;
     advertised : Interfaces.C.unsigned) return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_bind_seat";

  function glue_bind_viewporter
    (registry   : System.Address;
     name       : Interfaces.C.unsigned;
     advertised : Interfaces.C.unsigned) return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_bind_viewporter";

  function glue_bind_fractional_scale_manager
    (registry   : System.Address;
     name       : Interfaces.C.unsigned;
     advertised : Interfaces.C.unsigned) return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_bind_fractional_scale_manager";

  function glue_bind_decoration_manager
    (registry   : System.Address;
     name       : Interfaces.C.unsigned;
     advertised : Interfaces.C.unsigned) return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_bind_decoration_manager";

  function glue_bind_cursor_shape_manager
    (registry   : System.Address;
     name       : Interfaces.C.unsigned;
     advertised : Interfaces.C.unsigned) return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_bind_cursor_shape_manager";

  function glue_bind_data_device_manager
    (registry   : System.Address;
     name       : Interfaces.C.unsigned;
     advertised : Interfaces.C.unsigned) return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_bind_data_device_manager";

  procedure glue_viewporter_destroy (viewporter : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_viewporter_destroy";

  procedure glue_fractional_scale_manager_destroy (manager : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_fractional_scale_manager_destroy";

  procedure glue_decoration_manager_destroy (manager : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_decoration_manager_destroy";

  procedure glue_cursor_shape_manager_destroy (manager : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_cursor_shape_manager_destroy";

  procedure glue_data_device_manager_destroy (manager : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_data_device_manager_destroy";

  function glue_borrowed_shm_create_pool
    (display, shm, queue : System.Address;
     fd, size : Interfaces.C.int; result : System.Address) return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_wayland_borrowed_shm_create_pool";

  function wl_shm_create_pool
    (shm  : System.Address;
     fd   : Interfaces.C.int;
     size : Interfaces.C.int) return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_shm_create_pool";

  function wl_shm_pool_create_buffer
    (pool   : System.Address;
     offset : Interfaces.C.int;
     width  : Interfaces.C.int;
     height : Interfaces.C.int;
     stride : Interfaces.C.int;
     format : Interfaces.C.unsigned) return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_shm_pool_create_buffer";

  procedure wl_shm_pool_destroy (pool : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_shm_pool_destroy";

  procedure wl_buffer_destroy (buffer : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_buffer_destroy";

  WL_SHM_FORMAT_ARGB8888 : constant Interfaces.C.unsigned := 0;

  -----------------------------------------------------------------------------
  -- Guiyom XDG Shell C Glue
  -----------------------------------------------------------------------------
  function glue_add_wm_base_listener
    (wm_base : System.Address) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_add_wm_base_listener";

  function glue_allocate_surface_state
    (fail_allocation_for_test : Interfaces.C.int) return System.Address
  with Import, Convention => C,
       External_Name => "guiyom_wayland_allocate_surface_state";
  function glue_initialize_common_surface
    (state, compositor, surface, viewporter, fractional_scale_manager,
     ctx_ptr : System.Address; handle : Interfaces.Unsigned_64;
     fault_stage_for_test : Interfaces.C.int) return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_wayland_initialize_common_surface";
  function glue_initialize_xdg_role
    (state, wm_base, decoration_manager : System.Address;
     title : Interfaces.C.Strings.chars_ptr;
     fault_stage_for_test : Interfaces.C.int) return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_wayland_initialize_xdg_role";
  function glue_commit_initial_xdg (state : System.Address) return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_wayland_commit_initial_xdg";

  function glue_xdg_role_ready (state : System.Address) return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_wayland_xdg_role_ready";

  procedure glue_destroy_surface_state (surface_data : System.Address)
  with Import, Convention => C,
       External_Name => "guiyom_wayland_destroy_surface_state";

  function glue_set_toplevel_parent
    (child_data  : System.Address;
     parent_data : System.Address) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_set_toplevel_parent";

  procedure glue_retire_surface_proxies (win_data : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_retire_surface_proxies";

  function glue_free_retired_surface_state (state : System.Address)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_free_retired_surface_state";

  procedure glue_abandon_surface_state (win_data : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_abandon_surface_state";

  function glue_window_apply_decoration
    (win_data      : System.Address;
     client_side   : Interfaces.C.int;
     client_width  : Interfaces.C.int;
     client_height : Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_window_apply_decoration";

  function glue_surface_apply_size_limits
    (wl_surface     : System.Address;
     minimum_width  : Interfaces.C.int;
     minimum_height : Interfaces.C.int;
     maximum_width  : Interfaces.C.int;
     maximum_height : Interfaces.C.int;
     resizable      : Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_surface_apply_size_limits";

  function glue_window_scaled_buffer_metrics
    (win_data              : System.Address;
     logical_client_width  : Interfaces.C.int;
     logical_client_height : Interfaces.C.int;
     physical_client_width : Interfaces.C.int;
     physical_client_height : Interfaces.C.int;
     numerator             : Interfaces.Unsigned_32;
     denominator           : Interfaces.Unsigned_32;
     physical_surface_width  : access Interfaces.C.int;
     physical_surface_height : access Interfaces.C.int;
     physical_client_x       : access Interfaces.C.int;
     physical_client_y       : access Interfaces.C.int;
     logical_surface_width   : access Interfaces.C.int;
     logical_surface_height  : access Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_window_scaled_buffer_metrics";

  function glue_window_apply_scale
    (win_data       : System.Address;
     numerator      : Interfaces.Unsigned_32;
     denominator    : Interfaces.Unsigned_32;
     logical_width  : Interfaces.C.int;
     logical_height : Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_window_apply_scale";

  function glue_window_compose_buffer_scaled
    (win_data               : System.Address;
     destination            : System.Address;
     client_pixels          : System.Address;
     logical_client_width   : Interfaces.C.int;
     logical_client_height  : Interfaces.C.int;
     physical_client_width  : Interfaces.C.int;
     physical_client_height : Interfaces.C.int;
     numerator              : Interfaces.Unsigned_32;
     denominator            : Interfaces.Unsigned_32) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_window_compose_buffer_scaled";

  function glue_buffer_listener_create
    (buffer    : System.Address;
     busy_flag : System.Address;
     ctx_ptr   : System.Address;
     handle    : Interfaces.Unsigned_64) return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_buffer_listener_create";

  procedure glue_buffer_listener_set_redraw
    (listener : System.Address; requested : Interfaces.C.int)
  with import, convention => c,
       external_name => "guiyom_wayland_buffer_listener_set_redraw";

  procedure glue_buffer_listener_destroy
    (listener : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_buffer_listener_destroy";

  function glue_input_create
    (seat    : System.Address;
     ctx_ptr : System.Address) return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_input_create";

  procedure glue_input_detach (input_state : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_input_detach";

  procedure glue_input_set_cursor_shape_manager
    (input_state : System.Address;
     manager     : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_input_set_cursor_shape_manager";

  procedure glue_input_destroy_local (input_state : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_input_destroy_local";

  procedure glue_seat_destroy (seat : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_seat_destroy";

  function glue_repeat_snapshot
    (input_state : System.Address;
     generation  : access Interfaces.Unsigned_64;
     active      : access Interfaces.C.int;
     started     : access Interfaces.C.int;
     delay_ms    : access Interfaces.Unsigned_32;
     period_ms   : access Interfaces.Unsigned_32) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_repeat_snapshot";

  function glue_repeat_fire
    (input_state : System.Address;
     generation  : Interfaces.Unsigned_64) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_repeat_fire";


  function glue_clipboard_create (ctx_ptr : System.Address)
  return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_create";

  function glue_clipboard_attach
    (state   : System.Address;
     manager : System.Address;
     seat    : System.Address) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_attach";

  procedure glue_clipboard_detach (state : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_detach";

  procedure glue_clipboard_destroy_local (state : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_destroy_local";

  procedure glue_clipboard_set_keyboard_focus
    (state   : System.Address;
     focused : Interfaces.C.int)
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_set_keyboard_focus";

  function glue_clipboard_set_text
    (state  : System.Address;
     text   : System.Address;
     length : Interfaces.C.size_t;
     serial : Interfaces.Unsigned_32) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_set_text";

  function glue_clipboard_clear_own
    (state  : System.Address;
     serial : Interfaces.Unsigned_32) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_clear_own";

  function glue_clipboard_owns_selection (state : System.Address)
  return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_owns_selection";

  function glue_clipboard_begin_receive (state : System.Address)
  return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_begin_receive";

  function glue_clipboard_incoming_fd (state : System.Address)
  return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_incoming_fd";

  function glue_clipboard_incoming_progress (state : System.Address)
  return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_incoming_progress";

  function glue_clipboard_incoming_data (state : System.Address)
  return System.Address
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_incoming_data";

  function glue_clipboard_incoming_length (state : System.Address)
  return Interfaces.C.size_t
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_incoming_length";

  procedure glue_clipboard_incoming_release (state : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_incoming_release";

  function glue_clipboard_outgoing_fd
    (state : System.Address;
     slot  : Interfaces.C.unsigned) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_outgoing_fd";

  function glue_clipboard_outgoing_progress
    (state : System.Address;
     slot  : Interfaces.C.unsigned) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_outgoing_progress";

  procedure glue_clipboard_outgoing_release
    (state : System.Address;
     slot  : Interfaces.C.unsigned)
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_outgoing_release";

  procedure glue_clipboard_abort_transfers (state : System.Address)
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_abort_transfers";

  WAYLAND_CLIPBOARD_SEND_SLOTS : constant Positive := 4;
  subtype Clipboard_Send_Slot is
    Positive range 1 .. WAYLAND_CLIPBOARD_SEND_SLOTS;

  CLIPBOARD_RECEIVE_STARTED          : constant Interfaces.C.int := 0;
  CLIPBOARD_RECEIVE_NO_TEXT          : constant Interfaces.C.int := 1;
  CLIPBOARD_RECEIVE_UNAVAILABLE      : constant Interfaces.C.int := 2;
  CLIPBOARD_RECEIVE_RESOURCE_LIMIT   : constant Interfaces.C.int := 3;
  CLIPBOARD_RECEIVE_EXTERNAL_FAILURE : constant Interfaces.C.int := 4;

  CLIPBOARD_PROGRESS_PENDING          : constant Interfaces.C.int := 0;
  CLIPBOARD_PROGRESS_COMPLETE         : constant Interfaces.C.int := 1;
  CLIPBOARD_PROGRESS_RESOURCE_LIMIT   : constant Interfaces.C.int := 2;
  CLIPBOARD_PROGRESS_EXTERNAL_FAILURE : constant Interfaces.C.int := 3;

  CLIPBOARD_SET_APPLIED          : constant Interfaces.C.int := 0;
  CLIPBOARD_SET_UNAVAILABLE      : constant Interfaces.C.int := 1;
  CLIPBOARD_SET_RESOURCE_LIMIT   : constant Interfaces.C.int := 2;
  CLIPBOARD_SET_EXTERNAL_FAILURE : constant Interfaces.C.int := 3;
  CLIPBOARD_CLEAR_NO_OWNERSHIP   : constant Interfaces.C.int := 2;

  -----------------------------------------------------------------------------
  -- Task Data & Helper Types
  -----------------------------------------------------------------------------
  type Repeat_Owner;
  type Repeat_Owner_Access is access all Repeat_Owner;

  type Repeat_Timer_Phase is (Initial_Delay, Periodic);

  type Repeat_Timer_Handler is record
    owner : Repeat_Owner_Access := null;
    phase : Repeat_Timer_Phase := Initial_Delay;
  end record;
  type Repeat_Timer_Handler_Access is access all Repeat_Timer_Handler;

  function on_timer
    (source  : access constant Clair.Event_Loop.Source_Handle;
     context : System.Address) return Clair.Status.Code
  with Convention => C;

  type Repeat_Owner is limited record
    ctx             : Context_Access := null;
    task_loop       : access Clair.Event_Loop.Context := null;
    generation      : Interfaces.Unsigned_64 := 0;
    delay_source    : Clair.Event_Loop.Source_Handle :=
      Clair.Event_Loop.NULL_SOURCE;
    periodic_source : Clair.Event_Loop.Source_Handle :=
      Clair.Event_Loop.NULL_SOURCE;
    delay_handler   : aliased Repeat_Timer_Handler;
    period_handler  : aliased Repeat_Timer_Handler;
  end record;

  type Event_Loop_Source_Handle_Array is array (Clipboard_Send_Slot)
    of Clair.Event_Loop.Source_Handle;

  type Watch_Kind is
    (Wayland_Display_Watch,
     Command_Watch,
     Shutdown_Watch,
     Clipboard_Incoming_Watch,
     Clipboard_Outgoing_Watch);

  type Backend_IO_Handler is record
    kind           : Watch_Kind := Wayland_Display_Watch;
    user_data      : System.Address := System.NULL_ADDRESS;
    clipboard_slot : Natural := 0;
  end record;
  type Backend_IO_Handler_Access is access all Backend_IO_Handler;
  type Backend_IO_Handler_Access_Array is array (Clipboard_Send_Slot)
    of Backend_IO_Handler_Access;
  type Backend_IO_Handler_Array is array (Clipboard_Send_Slot)
    of aliased Backend_IO_Handler;

  type Task_Data_Record is record
    ctx             : Context_Access;
    task_loop       : access Clair.Event_Loop.Context;
    repeat_owner    : Repeat_Owner_Access;
    display_handler : Backend_IO_Handler_Access := null;
    display_watch   : Clair.Event_Loop.Source_Handle :=
      Clair.Event_Loop.NULL_SOURCE;
    output_interest : Boolean := False;
    clipboard_incoming_handler : Backend_IO_Handler_Access := null;
    clipboard_incoming_watch : Clair.Event_Loop.Source_Handle :=
      Clair.Event_Loop.NULL_SOURCE;
    clipboard_outgoing_handlers : Backend_IO_Handler_Access_Array :=
      [others => null];
    clipboard_outgoing_watches : Event_Loop_Source_Handle_Array :=
      [others => Clair.Event_Loop.NULL_SOURCE];
  end record;
  type Task_Data_Access is access all Task_Data_Record;

  function on_io
    (source  : access constant Clair.Event_Loop.Source_Handle;
     fd      : Clair.IO.Descriptor;
     events  : Clair.Event_Loop.Event_Mask;
     context : System.Address) return Clair.Status.Code
  with Convention => C;

  function to_context_ptr is new Ada.Unchecked_Conversion
    (System.Address, Context_Access);
  function to_ctx_addr is new Ada.Unchecked_Conversion
    (Context_Access, System.Address);
  function to_task_data is new Ada.Unchecked_Conversion
    (System.Address, Task_Data_Access);
  function to_repeat_timer_handler is new Ada.Unchecked_Conversion
    (System.Address, Repeat_Timer_Handler_Access);
  function to_backend_io_handler is new Ada.Unchecked_Conversion
    (System.Address, Backend_IO_Handler_Access);

  -----------------------------------------------------------------------------
  -- Buffer Pooling
  -----------------------------------------------------------------------------
  function to_surface_ctx is new Ada.Unchecked_Conversion
    (System.Address, Surface_Context_Access);
  function to_addr is new Ada.Unchecked_Conversion
    (Surface_Context_Access, System.Address);
  procedure free_surface_ctx is new Ada.Unchecked_Deallocation
    (Surface_Context, Surface_Context_Access);

  -----------------------------------------------------------------------------
  -- Linux System Calls for Shared Memory
  -----------------------------------------------------------------------------
  function memfd_create
    (name  : Interfaces.C.Strings.chars_ptr;
     flags : Interfaces.C.unsigned) return Interfaces.C.int
  with import, convention => c, external_name => "memfd_create";

  function ftruncate
    (fd     : Interfaces.C.int;
     length : Interfaces.C.long) return Interfaces.C.int
  with import, convention => c, external_name => "ftruncate";

  PROT_READ  : constant := 1;
  PROT_WRITE : constant := 2;
  MAP_SHARED : constant := 1;
  MAP_FAILED : constant System.Address
                 := System'to_address (Interfaces.Integer_64'(-1));

  function mmap
    (addr   : System.Address;
     length : Interfaces.C.size_t;
     prot   : Interfaces.C.int;
     flags  : Interfaces.C.int;
     fd     : Interfaces.C.int;
     offset : Interfaces.C.long) return System.Address
  with import, convention => c, external_name => "mmap";

  function munmap
    (addr   : System.Address;
     length : Interfaces.C.size_t) return Interfaces.C.int
  with import, convention => c, external_name => "munmap";

  function close (fd : Interfaces.C.int) return Interfaces.C.int
  with import, convention => c, external_name => "close";

  -----------------------------------------------------------------------------
  -- Forward Declarations
  -----------------------------------------------------------------------------
  function on_command_event
    (task_data : Task_Data_Access) return Clair.Status.Code;

  function on_wayland_event
    (task_data : Task_Data_Access;
     events    : Clair.Event_Loop.Event_Mask) return Clair.Status.Code;

  procedure handle_keyboard_focus
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64;
     focused : Interfaces.C.int)
  with export, convention => c,
       external_name => "guiyom_wayland_on_keyboard_focus";


  procedure handle_input_serial
    (ctx_ptr : System.Address;
     serial  : Interfaces.Unsigned_32)
  with export, convention => c,
       external_name => "guiyom_wayland_on_input_serial";

  procedure handle_clipboard_changed (ctx_ptr : System.Address)
  with export, convention => c,
       external_name => "guiyom_wayland_on_clipboard_changed";

  procedure handle_keyboard_key
    (ctx_ptr         : System.Address;
     handle          : Interfaces.Unsigned_64;
     pressed         : Interfaces.C.int;
     code            : Interfaces.Unsigned_32;
     keyval          : Interfaces.Unsigned_32;
     standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64;
     timestamp       : Interfaces.Unsigned_32)
  with export, convention => c,
       external_name => "guiyom_wayland_on_keyboard_key";

  procedure handle_buffer_release
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64;
     redraw  : Interfaces.C.int)
  with export, convention => c,
       external_name => "guiyom_wayland_on_buffer_release";

  procedure handle_csd_redraw
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64)
  with export, convention => c,
       external_name => "guiyom_wayland_on_csd_redraw";

  procedure handle_surface_configured
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64)
  with export, convention => c,
       external_name => "guiyom_wayland_on_surface_configured";

  procedure handle_surface_scale
    (ctx_ptr     : System.Address;
     handle      : Interfaces.Unsigned_64;
     numerator   : Interfaces.Unsigned_32;
     denominator : Interfaces.Unsigned_32)
  with export, convention => c,
       external_name => "guiyom_wayland_on_surface_scale";

  procedure handle_decoration_configure
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64;
     mode    : Interfaces.C.unsigned)
  with export, convention => c,
       external_name => "guiyom_wayland_on_decoration_configure";

  procedure resolve_toplevel_configure_size
    (current_width    : Integer;
     current_height   : Integer;
     suggested_width  : Interfaces.C.int;
     suggested_height : Interfaces.C.int;
     resolved_width   : out Integer;
     resolved_height  : out Integer;
     resolution       : out Configure_Size_Resolution)
  is
    width_value  : constant Long_Long_Integer :=
      Long_Long_Integer(suggested_width);
    height_value : constant Long_Long_Integer :=
      Long_Long_Integer(suggested_height);
  begin
    resolved_width  := 0;
    resolved_height := 0;

    if width_value < 0 or else height_value < 0 or else
       width_value > Long_Long_Integer(Integer'last) or else
       height_value > Long_Long_Integer(Integer'last)
    then
      resolution := Configure_Size_Invalid;
      return;
    end if;

    resolved_width :=
      (if width_value = 0 then current_width else Integer(width_value));
    resolved_height :=
      (if height_value = 0 then current_height else Integer(height_value));

    if resolved_width <= 0 or else resolved_height <= 0 then
      resolution := Configure_Size_Unavailable;
    else
      resolution := Configure_Size_Resolved;
    end if;
  end resolve_toplevel_configure_size;

  procedure resolve_decoration_mode
    (mode     : Interfaces.C.unsigned;
     resolved : out Decoration_Mode;
     valid    : out Boolean) is
  begin
    case mode is
      when 1 =>
        resolved := Decoration_Client_Side;
        valid    := True;
      when 2 =>
        resolved := Decoration_Server_Side;
        valid    := True;
      when others =>
        resolved := Decoration_Unknown;
        valid    := False;
    end case;
  end resolve_decoration_mode;

  procedure handle_toplevel_configure
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64;
     width   : Interfaces.C.int;
     height  : Interfaces.C.int)
  with export, convention => c,
       external_name => "guiyom_wayland_on_toplevel_configure";

  procedure handle_toplevel_close
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64)
  with export, convention => c,
       external_name => "guiyom_wayland_on_toplevel_close";

  procedure handle_pointer_focus
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64;
     focused : Interfaces.C.int;
     x       : Interfaces.C.int;
     y       : Interfaces.C.int)
  with export, convention => c,
       external_name => "guiyom_wayland_on_pointer_focus";

  procedure handle_pointer_motion
    (ctx_ptr   : System.Address;
     handle    : Interfaces.Unsigned_64;
     x         : Interfaces.C.int;
     y         : Interfaces.C.int;
     timestamp : Interfaces.Unsigned_32)
  with export, convention => c,
       external_name => "guiyom_wayland_on_pointer_motion";

  procedure handle_pointer_button
    (ctx_ptr         : System.Address;
     handle          : Interfaces.Unsigned_64;
     pressed         : Interfaces.C.int;
     button          : Interfaces.Unsigned_32;
     x               : Interfaces.C.int;
     y               : Interfaces.C.int;
     standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64;
     timestamp       : Interfaces.Unsigned_32)
  with export, convention => c,
       external_name => "guiyom_wayland_on_pointer_button";

  procedure handle_pointer_axis
    (ctx_ptr   : System.Address;
     handle    : Interfaces.Unsigned_64;
     delta_x   : Interfaces.C.int;
     delta_y   : Interfaces.C.int;
     x         : Interfaces.C.int;
     y         : Interfaces.C.int;
     timestamp : Interfaces.Unsigned_32)
  with export, convention => c,
       external_name => "guiyom_wayland_on_pointer_axis";

  -----------------------------------------------------------------------------
  -- C Callback Handlers
  -----------------------------------------------------------------------------
  procedure record_callback_boundary_failure (ctx : Context_Access) is
  begin
    if ctx /= null and then ctx.callback_failure_count < Natural'last then
      ctx.callback_failure_count := ctx.callback_failure_count + 1;
    end if;
  exception
    when others =>
      null;
  end record_callback_boundary_failure;

  procedure fail_callback_boundary (ctx : Context_Access);

  function decoration_logical_extent_is_representable
    (value : Integer) return Boolean is
  begin
    -- xdg_surface geometry is expressed in logical coordinates. Do not apply
    -- the physical renderer-frame extent ceiling here: sub-unity rational
    -- scales can legitimately map a larger logical extent to a supported
    -- physical frame. The C boundary itself is signed 32-bit.
    -- On supported Wayland targets Ada Integer is range-compatible with C int;
    -- the C helper performs the checked CSD additions and scaled narrowing.
    return value > 0;
  end decoration_logical_extent_is_representable;

  procedure apply_surface_decoration_geometry
    (surface : Surface_Context_Access)
  is
    result : Interfaces.C.int;
  begin
    if surface = null or else
       surface.surface_data = System.NULL_ADDRESS or else
       surface.decoration_mode = Decoration_Unknown
    then
      return;
    end if;

    if surface.content_enabled then
      if surface.origin /= Host_Selected or else surface.decoration_mode /= Decoration_Host_None then
        raise Program_Error with "Wayland: invalid host content decoration state";
      end if;
      return; -- Exact fixed common geometry owns this role, never xdg/CSD.
    end if;

    if glue_xdg_role_ready(surface.surface_data) /= 1 then
      raise Program_Error with "Wayland: decoration requires complete xdg setup";
    end if;

    if not decoration_logical_extent_is_representable
             (surface.logical_width) or else
       not decoration_logical_extent_is_representable
             (surface.logical_height)
    then
      raise Program_Error with
        "Wayland: invalid logical client extent for decoration geometry";
    end if;

    result := glue_window_apply_decoration
      (surface.surface_data,
       (if surface.decoration_mode = Decoration_Client_Side then 1 else 0),
       Interfaces.C.int(surface.logical_width),
       Interfaces.C.int(surface.logical_height));
    if result /= 0 then
      raise Program_Error with
        "Wayland: failed to apply decoration window geometry";
    end if;
  end apply_surface_decoration_geometry;

  function normalized_surface_scale
    (numerator   : Interfaces.Unsigned_32;
     denominator : Interfaces.Unsigned_32) return Guiyom.Rational_Scale
  is
    a : Interfaces.Integer_64 := Interfaces.Integer_64(numerator);
    b : Interfaces.Integer_64 := Interfaces.Integer_64(denominator);
    t : Interfaces.Integer_64;
    gcd : Interfaces.Integer_64;
  begin
    if numerator = 0 or else denominator = 0 then
      raise Constraint_Error with "Wayland: invalid zero Surface scale";
    end if;

    while b /= 0 loop
      t := a rem b;
      a := b;
      b := t;
    end loop;
    gcd := a;
    if gcd <= 0 then
      raise Constraint_Error with "Wayland: invalid Surface scale divisor";
    end if;

    return
      (numerator   => Interfaces.Integer_64(numerator) / gcd,
       denominator =>
         Guiyom.Positive_64(Interfaces.Integer_64(denominator) / gcd));
  end normalized_surface_scale;

  function physical_extent_for_surface
    (logical : Integer;
     scale   : Guiyom.Rational_Scale) return Integer
  is
    result : Guiyom.Physical_Extent;
  begin
    if logical <= 0 then
      raise Constraint_Error with "Wayland: logical extent must be positive";
    end if;

    result := Guiyom.to_physical_extent_ceiling
      (Guiyom.Extent(logical), scale);
    if result = 0 or else
       result > Guiyom.Physical_Extent(MAX_RENDER_FRAME_EXTENT)
    then
      raise Constraint_Error with
        "Wayland: physical render extent exceeds supported raster bounds";
    end if;
    return Integer(result);
  end physical_extent_for_surface;

  procedure publish_surface_observation
    (ctx            : Context_Access;
     window         : Guiyom.Window_Handle;
     logical_width  : Integer;
     logical_height : Integer;
     scale          : Guiyom.Rational_Scale)
  is
    lease            : Guiyom.Display.Resource_Lease;
    lease_held       : Boolean := False;
    surface          : Surface_Context_Access;
    sequence         :
      Guiyom.Protocol.Window_Control.Surface_Observation_Sequence;
    size_revision    :
      Guiyom.Protocol.Window_Control.Size_Control_Revision :=
        Guiyom.Protocol.Window_Control.INITIAL_SIZE_CONTROL_REVISION;
    physical_width      : Integer;
    physical_height     : Integer;
    display_numerator   : Interfaces.Integer_32;
    display_denominator : Interfaces.Integer_32;
    event_data : Guiyom.Events.Event;
  begin
    if ctx = null or else window = Guiyom.NULL_WINDOW_HANDLE then
      return;
    end if;

    Guiyom.validate (scale);
    display_numerator := Interfaces.Integer_32(scale.numerator);
    display_denominator := Interfaces.Integer_32(scale.denominator);
    physical_width  := physical_extent_for_surface (logical_width, scale);
    physical_height := physical_extent_for_surface (logical_height, scale);

    ctx.acquire_resource_lease (window, lease);
    if not Guiyom.Display.is_valid (lease) then
      return;
    end if;
    lease_held := True;

    surface := to_surface_ctx (Guiyom.Display.device_context (lease));
    if surface = null or else surface.mapping_state = Surface_Unmapped then
      Guiyom.Display.release (lease);
      return;
    end if;

    surface.logical_width   := logical_width;
    surface.logical_height  := logical_height;
    surface.preferred_scale := scale;
    Guiyom.Display.set_native_size
      (lease, physical_width, physical_height);
    apply_surface_decoration_geometry (surface);
    size_revision := Guiyom.Display.current_size_control_revision (lease);

    Guiyom.Display.release (lease);
    lease_held := False;

    ctx.issue_surface_observation (window, scale, sequence);
    if sequence =
       Guiyom.Protocol.Window_Control.INITIAL_SURFACE_OBSERVATION_SEQUENCE
    then
      return;
    end if;

    event_data :=
       (kind        => Guiyom.Events.Window_Resize,
        source      => Guiyom.Events.Native_Input,
        window_id   => window,
        timestamp   => 0,
        text_service_consumed => False,
        presentation_revision => 0,
        sequence_id => 0,
        resize      =>
          (observation =>
             (source_generation => 0, rejected_show_revision => 0,
               sequence => sequence,
              display_scale_numerator => display_numerator,
              display_scale_denominator => display_denominator,
              text_scale_factor_numerator => 1,
              text_scale_factor_denominator => 1,
              logical_extent_available => True,
              logical_width => Interfaces.Integer_64(logical_width),
              logical_height => Interfaces.Integer_64(logical_height),
              physical_extent_available => True,
              physical_width => Interfaces.Integer_64(physical_width),
              physical_height => Interfaces.Integer_64(physical_height),
              presentation_available => True,
              applied_size_control_revision => size_revision)));
    ctx.qualify_surface_observation (window, event_data.resize.observation);
    ingest_native_event (ctx, event_data);
  exception
    when others =>
      if lease_held and then Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
      end if;
      raise;
  end publish_surface_observation;

  procedure handle_surface_configured
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64)
  is
    ctx     : constant Context_Access := to_context_ptr (ctx_ptr);
    window  : constant Guiyom.Window_Handle := Guiyom.Window_Handle(handle);
    lease   : Guiyom.Display.Resource_Lease;
    surface : Surface_Context_Access;
    redraw  : Boolean := False;
  begin
    if ctx = null or else window = Guiyom.NULL_WINDOW_HANDLE then
      return;
    end if;

    ctx.acquire_resource_lease (window, lease);
    if not Guiyom.Display.is_valid (lease) then
      return;
    end if;

    begin
      surface := to_surface_ctx (Guiyom.Display.device_context (lease));
      if surface /= null then
        if surface.pending_decoration_mode /= Decoration_Unknown then
          surface.decoration_mode := surface.pending_decoration_mode;
          surface.pending_decoration_mode := Decoration_Unknown;
        end if;
        apply_surface_decoration_geometry (surface);

        case surface.mapping_state is
          when Surface_Configure_Pending =>
            surface.mapping_state := Surface_Configured;
            redraw := surface.visible_requested and then
              surface.decoration_mode /= Decoration_Unknown;
          when Surface_Configured =>
            -- Later mapped configure cycles request a fresh frame.
            redraw := surface.visible_requested and then
              surface.decoration_mode /= Decoration_Unknown;
          when Surface_Unmapped =>
            -- A configure queued before explicit unmap is stale.
            null;
        end case;
      end if;
    exception
      when others =>
        Guiyom.Display.release (lease);
        raise;
    end;
    Guiyom.Display.release (lease);

    if redraw then
      ctx.request_window_redraw (window);
    end if;
  exception
    when others =>
      fail_callback_boundary (ctx);
  end handle_surface_configured;

  procedure handle_decoration_configure
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64;
     mode    : Interfaces.C.unsigned)
  is
    ctx      : constant Context_Access := to_context_ptr (ctx_ptr);
    window   : constant Guiyom.Window_Handle := Guiyom.Window_Handle(handle);
    lease    : Guiyom.Display.Resource_Lease;
    surface  : Surface_Context_Access;
    resolved : Decoration_Mode;
    valid    : Boolean := False;
  begin
    if ctx = null or else window = Guiyom.NULL_WINDOW_HANDLE then
      return;
    end if;

    resolve_decoration_mode (mode, resolved, valid);
    if not valid then
      fail_callback_boundary (ctx);
      return;
    end if;

    ctx.acquire_resource_lease (window, lease);
    if not Guiyom.Display.is_valid (lease) then
      return;
    end if;

    begin
      surface := to_surface_ctx (Guiyom.Display.device_context (lease));
      if surface /= null then
        -- xdg-decoration mode is pending state until the compositor's
        -- corresponding xdg_surface.configure is acknowledged.
        surface.pending_decoration_mode := resolved;
      end if;
    exception
      when others =>
        Guiyom.Display.release (lease);
        raise;
    end;
    Guiyom.Display.release (lease);

  exception
    when others =>
      fail_callback_boundary (ctx);
  end handle_decoration_configure;


  procedure signal_buffer_progress (self : in out Context) is
    status : Clair.Status.Code;
  begin
    -- Borrowed failure demand survives until the host's explicit after-return
    -- retry. A release/settlement joins it, rather than retrying a failed
    -- signal inside the same callback-return boundary.
    if self.borrowed_host.config.enabled and then
       self.borrowed_host.receipt.value.snapshot.wake_pending
    then
      return;
    end if;
    status :=
      (if self.buffer_wake_refused_for_test then Clair.Status.INTERNAL_ERROR
       else Guiyom.Display_Commands.Channel.signal_checked
         (self.channels.control_consumer.all));
    if status /= Clair.Status.OK then
      -- A failed notification is a visible causal stop, not silently consumed
      -- dirty demand. Borrowed stop/wake obligation remains in its receipt.
      fail_wayland_backend (self'unchecked_access, status);
    end if;
  end signal_buffer_progress;

  procedure handle_buffer_release
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64;
     redraw  : Interfaces.C.int)
  is
    ctx    : constant Context_Access := to_context_ptr (ctx_ptr);
    window : constant Guiyom.Window_Handle := Guiyom.Window_Handle(handle);
  begin
    if ctx /= null then
      ctx.buffer_release_pending := True;
      signal_buffer_progress (ctx.all);
      if redraw /= 0 and then window /= Guiyom.NULL_WINDOW_HANDLE then
        ctx.request_window_redraw (window);
      end if;
    end if;
  exception
    when others =>
      fail_callback_boundary (ctx);
  end handle_buffer_release;

  procedure handle_csd_redraw
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64)
  is
    ctx    : constant Context_Access := to_context_ptr (ctx_ptr);
    window : constant Guiyom.Window_Handle := Guiyom.Window_Handle(handle);
  begin
    if ctx /= null and then window /= Guiyom.NULL_WINDOW_HANDLE then
      ctx.request_window_redraw (window);
    end if;
  exception
    when others =>
      fail_callback_boundary (ctx);
  end handle_csd_redraw;

  procedure handle_toplevel_configure
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64;
     width   : Interfaces.C.int;
     height  : Interfaces.C.int)
  is
    ctx      : constant Context_Access := to_context_ptr (ctx_ptr);
    window   : constant Guiyom.Window_Handle := Guiyom.Window_Handle(handle);
    lease    : Guiyom.Display.Resource_Lease;
    surface  : Surface_Context_Access;
    current_width   : Integer := 0;
    current_height  : Integer := 0;
    scale           : Guiyom.Rational_Scale := Guiyom.UNIT_SCALE;
    resolved_width  : Integer := 0;
    resolved_height : Integer := 0;
    resolution : Configure_Size_Resolution := Configure_Size_Invalid;
  begin
    if ctx = null or else window = Guiyom.NULL_WINDOW_HANDLE then
      return;
    end if;

    ctx.acquire_resource_lease (window, lease);
    if not Guiyom.Display.is_valid (lease) then
      return;
    end if;
    begin
      surface := to_surface_ctx (Guiyom.Display.device_context (lease));
      if surface = null or else surface.mapping_state = Surface_Unmapped then
        Guiyom.Display.release (lease);
        return;
      end if;
      current_width  := surface.logical_width;
      current_height := surface.logical_height;
      scale          := surface.preferred_scale;
      surface.has_toplevel_configure := True;
    exception
      when others =>
        Guiyom.Display.release (lease);
        raise;
    end;
    Guiyom.Display.release (lease);

    resolve_toplevel_configure_size
      (current_width    => current_width,
       current_height   => current_height,
       suggested_width  => width,
       suggested_height => height,
       resolved_width   => resolved_width,
       resolved_height  => resolved_height,
       resolution       => resolution);

    case resolution is
      when Configure_Size_Invalid =>
        fail_callback_boundary (ctx);
        return;
      when Configure_Size_Unavailable =>
        return;
      when Configure_Size_Resolved =>
        null;
    end case;

    publish_surface_observation
      (ctx, window, resolved_width, resolved_height, scale);
  exception
    when others =>
      fail_callback_boundary (ctx);
  end handle_toplevel_configure;

  procedure handle_surface_scale
    (ctx_ptr     : System.Address;
     handle      : Interfaces.Unsigned_64;
     numerator   : Interfaces.Unsigned_32;
     denominator : Interfaces.Unsigned_32)
  is
    ctx     : constant Context_Access := to_context_ptr (ctx_ptr);
    window  : constant Guiyom.Window_Handle := Guiyom.Window_Handle(handle);
    lease   : Guiyom.Display.Resource_Lease;
    surface : Surface_Context_Access;
    scale   : Guiyom.Rational_Scale;
    logical_width  : Integer := 0;
    logical_height : Integer := 0;
    changed : Boolean := False;
    configured : Boolean := False;
  begin
    if ctx = null or else window = Guiyom.NULL_WINDOW_HANDLE then
      return;
    end if;

    scale := normalized_surface_scale (numerator, denominator);
    ctx.acquire_resource_lease (window, lease);
    if not Guiyom.Display.is_valid (lease) then
      return;
    end if;
    begin
      surface := to_surface_ctx (Guiyom.Display.device_context (lease));
      if surface = null or else surface.mapping_state = Surface_Unmapped then
        Guiyom.Display.release (lease);
        return;
      end if;
      if surface.content_enabled then
        if not Boolean(surface.admission_closed) and then scale /= Guiyom.UNIT_SCALE then
          Host_Binding.close_content_target(ctx,lease.res);
        end if;
        Guiyom.Display.release(lease);
        return;
      end if;
      changed := surface.preferred_scale /= scale;
      surface.preferred_scale := scale;
      logical_width  := surface.logical_width;
      logical_height := surface.logical_height;
      configured     := surface.has_toplevel_configure;
    exception
      when others =>
        Guiyom.Display.release (lease);
        raise;
    end;
    Guiyom.Display.release (lease);

    if changed and then configured and then
       logical_width > 0 and then logical_height > 0
    then
      publish_surface_observation
        (ctx, window, logical_width, logical_height, scale);
    end if;
  exception
    when others =>
      fail_callback_boundary (ctx);
  end handle_surface_scale;

  procedure handle_toplevel_close
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64)
  is
    ctx    : constant Context_Access := to_context_ptr (ctx_ptr);
    window : constant Guiyom.Window_Handle := Guiyom.Window_Handle(handle);
  begin
    if ctx /= null and then window /= Guiyom.NULL_WINDOW_HANDLE then
      ingest_native_event
        (ctx,
         (kind        => Guiyom.Events.Window_Close,
          source      => Guiyom.Events.Native_Input,
          window_id   => window,
          timestamp   => 0,
          text_service_consumed => False,
          presentation_revision => 0,
          sequence_id => 0));
    end if;
  exception
    when others =>
      fail_callback_boundary (ctx);
  end handle_toplevel_close;

  function wayland_pointer_button
    (button : Interfaces.Unsigned_32) return Guiyom.Events.Mouse_Button_Kind is
  begin
    case button is
      when 16#110# => return Guiyom.Events.Left;
      when 16#111# => return Guiyom.Events.Right;
      when 16#112# => return Guiyom.Events.Middle;
      when others  => return Guiyom.Events.Other;
    end case;
  end wayland_pointer_button;

  -- Pool membership is established before any Surface or C-record inspection.
  -- Caller holds pool_mutex; the existing target self-pin then protects the
  -- returned record through this serialized host callback, without a new lease
  -- family or host callback under the pool mutex.
  function borrowed_pointer_resource_ready
    (ctx : Context_Access; res : Window_Resource_Access;
     slot : Slot_Index; handle : Interfaces.Unsigned_64) return Boolean
  is
    surface : Surface_Context_Access;
  begin
    if res = null or else res.res_index /= slot or else
       res.generation = 0 or else ctx.pool(slot).res /= res or else
       Interfaces.Unsigned_64(ctx.pool(slot).state) /=
         (Interfaces.Shift_Left(Interfaces.Unsigned_64(res.generation), 32) or 1) or else
       handle /= (Interfaces.Shift_Left(Interfaces.Unsigned_64(res.generation), 32) or
                  Interfaces.Unsigned_64(slot)) or else
       not res.construction_prepared or else
       not res.prepared_fixed_configuration or else
       res.prepared_policy.role /= Guiyom.Non_Activating_Auxiliary_Window or else
       res.prepared_source_display /= ctx.all'Address or else
       res.prepared_source_session /= ctx.anchor_source_session or else
       res.prepared_source_generation = 0 or else
       res.prepared_source_generation /= ctx.anchor_source_generation or else
       res.creation_disposition /= Guiyom.Display.Creation_Completed or else
       res.creation_attempt = 0 or else
       res.native_handle = System.Null_Address or else
       res.device_context = System.Null_Address
    then
      return False;
    end if;
    surface := to_surface_ctx(res.device_context);
    if surface.origin /= Host_Selected or else not surface.content_enabled or else
       res.prepared_closed /= surface.admission_closed'Unchecked_Access or else
       Boolean(surface.admission_closed) or else
       surface.host_native /= Native_Pending or else
       surface.surface_data = System.Null_Address or else
       surface.target_return = null or else
       not Guiyom.Display.is_valid(surface.target_hold) or else
       surface.target_hold.res /= res or else
       surface.target_return.kind /= Host_Content or else
       surface.target_return.key.identity /= ctx.borrowed_host.config.identity or else
       surface.target_return.key.target = 0 or else
       surface.target_return.key.activation_epoch = 0 or else
       surface.target_return.key.request = 0 or else
       surface.target_return.detached_after_return or else
       surface.target_return.attempted or else
       not surface.target_return.role_assignment_attempted or else
       surface.target_return.role_assignment.result /= Role_Acquired or else
       surface.target_return.role_assignment.cookie = System.Null_Address or else
       surface.target_return.role_retirement_attempted or else
       surface.host_input_revision = 0 or else
       res.last_control_revision /= surface.host_input_revision or else
       not surface.visible_requested or else
       not surface.content_mapped or else
       surface.logical_width <= 0 or else surface.logical_height <= 0 or else
       res.native_width /= surface.logical_width or else
       res.native_height /= surface.logical_height or else
       surface.preferred_scale /= Guiyom.UNIT_SCALE
    then
      return False;
    end if;
    return True;
  end borrowed_pointer_resource_ready;

  function host_pointer_turn_admitted (ctx : Context_Access) return Boolean is
    view : Host_Release_View;
  begin
    if ctx = null or else not ctx.borrowed_host.config.enabled or else
       Boolean(ctx.shutdown_requested) or else
       ctx.display = System.Null_Address or else
       ctx.display /= ctx.borrowed_host.config.display
    then
      return False;
    end if;
    view := ctx.borrowed_host.receipt.value.snapshot;
    -- Native pointer callbacks belong to the admitted dispatch Turn, not to
    -- host_work's operation borrow. Do not recursively acquire that borrow.
    if view.phase /= Host_Running then return False; end if;
    if not view.turn_active or else view.retirement_turn or else
       view.operation_borrowed or else view.native_settled
    then
      raise Program_Error with "Wayland: pointer callback outside host dispatch Turn";
    end if;
    return True;
  end host_pointer_turn_admitted;

  function resolve_host_pointer
    (ctx_ptr, native_surface : System.Address;
     expected_handle, expected_attempt : Interfaces.Unsigned_64;
     handle_out, attempt_out : access Interfaces.Unsigned_64;
     record_out : access System.Address) return Interfaces.C.int
  with Export, Convention => C,
       External_Name => "guiyom_wayland_host_resolve_pointer";

  function resolve_host_pointer
    (ctx_ptr, native_surface : System.Address;
     expected_handle, expected_attempt : Interfaces.Unsigned_64;
     handle_out, attempt_out : access Interfaces.Unsigned_64;
     record_out : access System.Address) return Interfaces.C.int
  is
    ctx : constant Context_Access := to_context_ptr(ctx_ptr);
    locked : Boolean := False;
    first, last : Slot_Index := 1;
    raw_slot : Interfaces.Unsigned_64;
    found : Boolean := False;
  begin
    if handle_out = null or else attempt_out = null or else record_out = null then
      raise Program_Error with "Wayland: missing borrowed pointer result storage";
    end if;
    handle_out.all := 0;
    attempt_out.all := 0;
    record_out.all := System.Null_Address;
    if not host_pointer_turn_admitted(ctx) or else
       native_surface = System.Null_Address or else
       ((expected_handle = 0) /= (expected_attempt = 0))
    then
      return 1;
    end if;
    -- Only a fresh enter scans the fixed active pool. Following observations
    -- resolve their captured generated handle in O(1), never a latest target.
    if expected_handle = 0 then
      first := ctx.pool'First;
      last := ctx.pool'Last;
    else
      raw_slot := expected_handle and 16#FFFF_FFFF#;
      if raw_slot = 0 or else raw_slot > Interfaces.Unsigned_64(ctx.pool'Last) then
        return 1;
      end if;
      first := Slot_Index(raw_slot);
      last := first;
    end if;
    ctx.pool_mutex.lock;
    locked := True;
    for slot in first .. last loop
      declare
        res : constant Window_Resource_Access := ctx.pool(slot).res;
        handle : Interfaces.Unsigned_64 := 0;
      begin
        -- Never inspect incoming wl_surface userdata, including for a foreign
        -- or already-destroyed object argument passed by libwayland.
        if res /= null and then res.native_handle = native_surface then
          handle := Interfaces.Shift_Left(Interfaces.Unsigned_64(res.generation), 32)
            or Interfaces.Unsigned_64(slot);
          if (expected_handle = 0 or else expected_handle = handle) and then
             (expected_attempt = 0 or else expected_attempt = res.creation_attempt) and then
             borrowed_pointer_resource_ready(ctx, res, slot, handle)
          then
            handle_out.all := handle;
            attempt_out.all := res.creation_attempt;
            record_out.all := to_surface_ctx(res.device_context).surface_data;
            found := True;
          end if;
          exit;
        end if;
      end;
    end loop;
    ctx.pool_mutex.unlock;
    locked := False;
    return (if found then 0 else 1);
  exception
    when others =>
      if locked then ctx.pool_mutex.unlock; end if;
      if handle_out /= null then handle_out.all := 0; end if;
      if attempt_out /= null then attempt_out.all := 0; end if;
      if record_out /= null then record_out.all := System.Null_Address; end if;
      fail_callback_boundary(ctx);
      return 1;
  end resolve_host_pointer;

  procedure capture_pointer_revision
    (ctx : Context_Access; window : Guiyom.Window_Handle;
     revision : out Guiyom.Window_Control.Control_Revision;
     admitted : out Boolean)
  is
    raw : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64(window);
    raw_slot : constant Interfaces.Unsigned_64 := raw and 16#FFFF_FFFF#;
    locked : Boolean := False;
  begin
    revision := 0;
    admitted := ctx /= null and then window /= Guiyom.NULL_WINDOW_HANDLE;
    if not admitted or else not ctx.borrowed_host.config.enabled then return; end if;
    admitted := False;
    if not host_pointer_turn_admitted(ctx) or else raw_slot = 0 or else
       raw_slot > Interfaces.Unsigned_64(ctx.pool'Last)
    then
      return;
    end if;
    ctx.pool_mutex.lock;
    locked := True;
    declare
      slot : constant Slot_Index := Slot_Index(raw_slot);
      res : constant Window_Resource_Access := ctx.pool(slot).res;
    begin
      if borrowed_pointer_resource_ready(ctx, res, slot, raw) then
        revision := to_surface_ctx(res.device_context).host_input_revision;
        admitted := True;
      end if;
    end;
    ctx.pool_mutex.unlock;
    locked := False;
  exception
    when others =>
      if locked then ctx.pool_mutex.unlock; end if;
      raise;
  end capture_pointer_revision;

  procedure handle_pointer_focus
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64;
     focused : Interfaces.C.int;
     x       : Interfaces.C.int;
     y       : Interfaces.C.int)
  is
    pragma unreferenced (x, y);
    ctx    : constant Context_Access := to_context_ptr (ctx_ptr);
    window : constant Guiyom.Window_Handle := Guiyom.Window_Handle(handle);
    revision : Guiyom.Window_Control.Control_Revision;
    admitted : Boolean;
  begin
    capture_pointer_revision(ctx, window, revision, admitted);
    if not admitted then return; end if;
    if ctx = null or else window = Guiyom.NULL_WINDOW_HANDLE then
      return;
    end if;

    if focused > 0 then
      ingest_native_event
        (ctx,
         (kind        => Guiyom.Events.Mouse_Enter,
          source      => Guiyom.Events.Native_Input,
          window_id   => window,
          timestamp   => 0,
          text_service_consumed => False,
          presentation_revision => revision,
          sequence_id => 0));
    elsif focused = 0 then
      ingest_native_event
        (ctx,
         (kind        => Guiyom.Events.Mouse_Leave,
          source      => Guiyom.Events.Native_Input,
          window_id   => window,
          timestamp   => 0,
          text_service_consumed => False,
          presentation_revision => revision,
          sequence_id => 0));
    else
      ingest_native_event
        (ctx,
         (kind        => Guiyom.Events.Mouse_Cancel,
          source      => Guiyom.Events.Native_Input,
          window_id   => window,
          timestamp   => 0,
          text_service_consumed => False,
          presentation_revision => revision,
          sequence_id => 0));
    end if;
  exception
    when others =>
      fail_callback_boundary (ctx);
  end handle_pointer_focus;

  procedure handle_pointer_motion
    (ctx_ptr   : System.Address;
     handle    : Interfaces.Unsigned_64;
     x         : Interfaces.C.int;
     y         : Interfaces.C.int;
     timestamp : Interfaces.Unsigned_32)
  is
    ctx    : constant Context_Access := to_context_ptr (ctx_ptr);
    window : constant Guiyom.Window_Handle := Guiyom.Window_Handle(handle);
    revision : Guiyom.Window_Control.Control_Revision;
    admitted : Boolean;
  begin
    capture_pointer_revision(ctx, window, revision, admitted);
    if not admitted then return; end if;
    if ctx /= null and then window /= Guiyom.NULL_WINDOW_HANDLE then
      ingest_native_event
        (ctx,
         (kind        => Guiyom.Events.Mouse_Motion,
          source      => Guiyom.Events.Native_Input,
          window_id   => window,
          timestamp   => Long_Long_Integer(timestamp),
          text_service_consumed => False,
          presentation_revision => revision,
          sequence_id => 0,
          motion      => (x => Guiyom.Coord(x), y => Guiyom.Coord(y))));
    end if;
  exception
    when others =>
      fail_callback_boundary (ctx);
  end handle_pointer_motion;

  function build_modifier_data
    (standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64;
     state_position  : Guiyom.Events.Modifier_State_Position)
     return Guiyom.Events.Modifier_Observation
  is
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

  procedure handle_pointer_button
    (ctx_ptr         : System.Address;
     handle          : Interfaces.Unsigned_64;
     pressed         : Interfaces.C.int;
     button          : Interfaces.Unsigned_32;
     x               : Interfaces.C.int;
     y               : Interfaces.C.int;
     standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64;
     timestamp       : Interfaces.Unsigned_32)
  is
    subtype Button_Event_Kind is Guiyom.Events.Event_Type range
      Guiyom.Events.Mouse_Button_Press .. Guiyom.Events.Mouse_Button_Release;
    ctx    : constant Context_Access := to_context_ptr (ctx_ptr);
    window : constant Guiyom.Window_Handle := Guiyom.Window_Handle(handle);
    kind   : constant Button_Event_Kind :=
      (if pressed /= 0 then Guiyom.Events.Mouse_Button_Press
       else Guiyom.Events.Mouse_Button_Release);
    revision : Guiyom.Window_Control.Control_Revision;
    admitted : Boolean;
  begin
    capture_pointer_revision(ctx, window, revision, admitted);
    if not admitted then return; end if;
    if ctx /= null and then window /= Guiyom.NULL_WINDOW_HANDLE then
      ingest_native_event
        (ctx,
         (kind        => kind,
          source      => Guiyom.Events.Native_Input,
          window_id   => window,
          timestamp   => Long_Long_Integer(timestamp),
          text_service_consumed => False,
          presentation_revision => revision,
          sequence_id => 0,
          button      =>
            (x     => Guiyom.Coord(x),
             y     => Guiyom.Coord(y),
             which => wayland_pointer_button (button),
             modifiers => build_modifier_data
               (standard_known, standard_active, model_known, model_active,
                Guiyom.Events.Relation_Unspecified))));
    end if;
  exception
    when others =>
      fail_callback_boundary (ctx);
  end handle_pointer_button;

  procedure handle_pointer_axis
    (ctx_ptr   : System.Address;
     handle    : Interfaces.Unsigned_64;
     delta_x   : Interfaces.C.int;
     delta_y   : Interfaces.C.int;
     x         : Interfaces.C.int;
     y         : Interfaces.C.int;
     timestamp : Interfaces.Unsigned_32)
  is
    ctx    : constant Context_Access := to_context_ptr (ctx_ptr);
    window : constant Guiyom.Window_Handle := Guiyom.Window_Handle(handle);
    revision : Guiyom.Window_Control.Control_Revision;
    admitted : Boolean;
  begin
    capture_pointer_revision(ctx, window, revision, admitted);
    if not admitted then return; end if;
    if ctx /= null and then window /= Guiyom.NULL_WINDOW_HANDLE and then
       (delta_x /= 0 or else delta_y /= 0)
    then
      ingest_native_event
        (ctx,
         (kind        => Guiyom.Events.Mouse_Wheel,
          source      => Guiyom.Events.Native_Input,
          window_id   => window,
          timestamp   => Long_Long_Integer(timestamp),
          text_service_consumed => False,
          presentation_revision => revision,
          sequence_id => 0,
          wheel       =>
            (unit => Guiyom.Events.Scroll_Lines,
             x       => Guiyom.Coord(x),
             y       => Guiyom.Coord(y),
             delta_x => Guiyom.Coord(delta_x),
             delta_y => Guiyom.Coord(delta_y))));
    end if;
  exception
    when others =>
      fail_callback_boundary (ctx);
  end handle_pointer_axis;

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

  function build_keyboard_data
    (code            : Interfaces.Unsigned_32;
     keyval          : Interfaces.Unsigned_32;
     standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64) return Guiyom.Events.Key_Event
  is
  begin
    return
      (source_key =>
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
  end build_keyboard_data;

  procedure handle_keyboard_focus
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64;
     focused : Interfaces.C.int)
  is
    subtype Focus_Event_Kind is Guiyom.Events.Event_Type range
      Guiyom.Events.Focus_In .. Guiyom.Events.Focus_Out;
    ctx : constant Context_Access := to_context_ptr (ctx_ptr);
    window : constant Guiyom.Window_Handle := Guiyom.Window_Handle(handle);
    event_kind : constant Focus_Event_Kind :=
      (if focused /= 0 then Guiyom.Events.Focus_In
       else Guiyom.Events.Focus_Out);
    event : constant Guiyom.Events.Event :=
      (kind        => event_kind,
       source      => Guiyom.Events.Native_Input,
       window_id   => window,
       timestamp   => 0,
       presentation_revision => 0,
       sequence_id => 0,
       others      => <>);
  begin
    if ctx /= null and then ctx.clipboard_state /= System.NULL_ADDRESS then
      glue_clipboard_set_keyboard_focus (ctx.clipboard_state, focused);
      if focused = 0 then
        ctx.clipboard_serial       := 0;
        ctx.clipboard_serial_valid := False;
      end if;
    end if;

    if window /= Guiyom.NULL_WINDOW_HANDLE then
      ingest_native_event (ctx, event);
    end if;
  exception
    when others =>
      fail_callback_boundary (ctx);
  end handle_keyboard_focus;

  procedure handle_keyboard_key
    (ctx_ptr         : System.Address;
     handle          : Interfaces.Unsigned_64;
     pressed         : Interfaces.C.int;
     code            : Interfaces.Unsigned_32;
     keyval          : Interfaces.Unsigned_32;
     standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64;
     timestamp       : Interfaces.Unsigned_32)
  is
    subtype Key_Event_Kind is Guiyom.Events.Event_Type range
      Guiyom.Events.Key_Press .. Guiyom.Events.Key_Release;
    ctx : constant Context_Access := to_context_ptr (ctx_ptr);
    window : constant Guiyom.Window_Handle := Guiyom.Window_Handle(handle);
    key_data : constant Guiyom.Events.Key_Event :=
      build_keyboard_data
        (code, keyval, standard_known, standard_active,
         model_known, model_active);
    event_kind : constant Key_Event_Kind :=
      (if pressed /= 0 then Guiyom.Events.Key_Press
       else Guiyom.Events.Key_Release);
    event : constant Guiyom.Events.Event :=
      (kind        => event_kind,
       source      => Guiyom.Events.Native_Input,
       window_id   => window,
       timestamp   => Long_Long_Integer(timestamp),
       text_service_consumed => False,
       presentation_revision => 0,
       sequence_id => 0,
       key         => key_data);
  begin
    if window /= Guiyom.NULL_WINDOW_HANDLE then
      ingest_native_event (ctx, event);
    end if;
  exception
    when others =>
      fail_callback_boundary (ctx);
  end handle_keyboard_key;


  -----------------------------------------------------------------------------
  -- Clipboard backend and transfer helpers
  -----------------------------------------------------------------------------
  procedure ensure_clipboard_attachment (ctx : Context_Access) is
    attach_result : Interfaces.C.int;
  begin
    if ctx = null or else ctx.data_device_manager = System.NULL_ADDRESS then
      return;
    end if;

    if ctx.clipboard_state = System.NULL_ADDRESS then
      ctx.clipboard_state := glue_clipboard_create (to_ctx_addr (ctx));
      if ctx.clipboard_state = System.NULL_ADDRESS then
        ctx.clipboard_protocol_supported := False;
        Clair.Log.warning
          ("Wayland Clipboard: failed to allocate native clipboard state");
        return;
      end if;
    end if;

    ctx.clipboard_protocol_supported := True;
    if ctx.seat = System.NULL_ADDRESS then
      return;
    end if;

    attach_result := glue_clipboard_attach
      (ctx.clipboard_state, ctx.data_device_manager, ctx.seat);
    if attach_result /= 0 then
      ctx.clipboard_protocol_supported := False;
      Clair.Log.warning
        ("Wayland Clipboard: failed to attach wl_data_device to current seat");
    end if;
  end ensure_clipboard_attachment;

  procedure handle_input_serial
    (ctx_ptr : System.Address;
     serial  : Interfaces.Unsigned_32)
  is
    ctx : constant Context_Access := to_context_ptr (ctx_ptr);
  begin
    if ctx /= null and then ctx.seat /= System.NULL_ADDRESS and then serial /= 0
    then
      ctx.clipboard_serial       := serial;
      ctx.clipboard_serial_valid := True;
    end if;
  exception
    when others =>
      fail_callback_boundary (ctx);
  end handle_input_serial;

  procedure handle_clipboard_changed (ctx_ptr : System.Address)
  is
    ctx : constant Context_Access := to_context_ptr (ctx_ptr);
  begin
    if ctx /= null and then not Boolean(ctx.shutdown_requested) then
      Guiyom.Display.Clipboard.publish_changed (ctx.all);
    end if;
  exception
    when others =>
      fail_callback_boundary (ctx);
  end handle_clipboard_changed;

  overriding function capabilities (self : Context)
  return Guiyom.Protocol.Clipboard.Capabilities is
  begin
    if not self.clipboard_protocol_supported then
      return Guiyom.Protocol.Clipboard.NO_CAPABILITIES;
    end if;

    return
      (text_read            => True,
       text_write           => True,
       clear                => True,
       change_notifications => True,
       max_text_bytes       => Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES);
  end capabilities;

  overriding procedure set_text
    (self : in out Context;
     text : String) is
  begin
    if not Guiyom.Protocol.Clipboard.is_text_size_supported (text) then
      raise Constraint_Error with
        "Wayland Clipboard: text exceeds bounded transfer limit";
    end if;
    self.clipboard_desired_action := Clipboard_Set_Desired;
  end set_text;

  overriding procedure clear (self : in out Context) is
  begin
    self.clipboard_desired_action := Clipboard_Clear_Desired;
  end clear;

  overriding function request_processing (self : in out Context)
  return Clair.Status.Code is
  begin
    if self.channels = null or else self.channels.control_consumer = null then
      return Clair.Status.INVALID_STATE;
    end if;

    return Guiyom.Display_Commands.Channel.signal_checked
      (self.channels.control_consumer.all);
  end request_processing;

  procedure apply_desired_clipboard_selection (self : in out Context)
  is
    result       : Interfaces.C.int;
    text_address : System.Address := System.NULL_ADDRESS;
  begin
    if self.clipboard_desired_action = Clipboard_No_Desired_Action or else
       not self.clipboard_serial_valid or else
       self.clipboard_state = System.NULL_ADDRESS
    then
      return;
    end if;

    case self.clipboard_desired_action is
      when Clipboard_No_Desired_Action =>
        null;

      when Clipboard_Set_Desired =>
        if self.clipboard_owned_text = null then
          raise Program_Error with
            "Wayland Clipboard: pending native set has no Display-owned text";
        end if;
        if self.clipboard_owned_text.all'length > 0 then
          text_address := self.clipboard_owned_text.all
            (self.clipboard_owned_text.all'first)'address;
        end if;
        result := glue_clipboard_set_text
          (state  => self.clipboard_state,
           text   => text_address,
           length => Interfaces.C.size_t(self.clipboard_owned_text.all'length),
           serial => self.clipboard_serial);

        case result is
          when CLIPBOARD_SET_APPLIED =>
            self.clipboard_desired_action := Clipboard_No_Desired_Action;
            Guiyom.Display.Clipboard.publish_changed (self);
          when CLIPBOARD_SET_UNAVAILABLE =>
            null;
          when CLIPBOARD_SET_RESOURCE_LIMIT =>
            raise Program_Error with
              "Wayland Clipboard: native data-source allocation failed";
          when CLIPBOARD_SET_EXTERNAL_FAILURE =>
            raise Program_Error with
              "Wayland Clipboard: native data-source setup failed";
          when others =>
            raise Program_Error with
              "Wayland Clipboard: invalid native set result";
        end case;

      when Clipboard_Clear_Desired =>
        result := glue_clipboard_clear_own
          (self.clipboard_state, self.clipboard_serial);
        case result is
          when CLIPBOARD_SET_APPLIED =>
            self.clipboard_desired_action := Clipboard_No_Desired_Action;
            Guiyom.Display.Clipboard.publish_changed (self);
          when CLIPBOARD_SET_UNAVAILABLE =>
            null;
          when CLIPBOARD_CLEAR_NO_OWNERSHIP =>
            self.clipboard_desired_action := Clipboard_No_Desired_Action;
          when others =>
            raise Program_Error with
              "Wayland Clipboard: native conditional clear failed";
        end case;
    end case;
  end apply_desired_clipboard_selection;

  overriding procedure request_text
    (self       : in out Context;
     request_id : Guiyom.Protocol.Clipboard.Request_Id)
  is
    result : Interfaces.C.int;
  begin
    if request_id = Guiyom.Protocol.Clipboard.NO_REQUEST_ID then
      raise Program_Error with "Wayland Clipboard: invalid read request id";
    elsif self.clipboard_read_pending then
      raise Program_Error with "Wayland Clipboard: overlapping native read";
    elsif not self.clipboard_protocol_supported then
      Guiyom.Display.Clipboard.publish_failure
        (self, request_id, Guiyom.Protocol.Clipboard.Completion_Unsupported);
      return;
    elsif self.clipboard_state = System.NULL_ADDRESS then
      Guiyom.Display.Clipboard.publish_failure
        (self, request_id, Guiyom.Protocol.Clipboard.Completion_Unavailable);
      return;
    end if;

    if glue_clipboard_owns_selection (self.clipboard_state) /= 0 then
      if self.clipboard_owned_text = null then
        Guiyom.Display.Clipboard.publish_no_text (self, request_id);
      else
        Guiyom.Display.Clipboard.publish_text
          (self, request_id, self.clipboard_owned_text.all);
      end if;
      return;
    end if;

    result := glue_clipboard_begin_receive (self.clipboard_state);
    case result is
      when CLIPBOARD_RECEIVE_STARTED =>
        self.clipboard_read_pending    := True;
        self.clipboard_read_request_id := request_id;

      when CLIPBOARD_RECEIVE_NO_TEXT =>
        Guiyom.Display.Clipboard.publish_no_text (self, request_id);

      when CLIPBOARD_RECEIVE_UNAVAILABLE =>
        Guiyom.Display.Clipboard.publish_failure
          (self, request_id, Guiyom.Protocol.Clipboard.Completion_Unavailable);

      when CLIPBOARD_RECEIVE_RESOURCE_LIMIT =>
        Guiyom.Display.Clipboard.publish_failure
          (self, request_id,
           Guiyom.Protocol.Clipboard.Completion_Resource_Limit);

      when CLIPBOARD_RECEIVE_EXTERNAL_FAILURE =>
        Guiyom.Display.Clipboard.publish_failure
          (self, request_id,
           Guiyom.Protocol.Clipboard.Completion_External_Failure);

      when others =>
        Guiyom.Display.Clipboard.publish_failure
          (self, request_id,
           Guiyom.Protocol.Clipboard.Completion_External_Failure);
    end case;
  end request_text;

  function clipboard_c_slot (slot : Clipboard_Send_Slot)
  return Interfaces.C.unsigned is
  begin
    return Interfaces.C.unsigned(slot - Clipboard_Send_Slot'first);
  end clipboard_c_slot;

  function synchronize_clipboard_io
    (task_data : Task_Data_Access) return Clair.Status.Code
  is
    ctx    : Context_Access;
    fd     : Interfaces.C.int;
    status : Clair.Status.Code;
  begin
    if task_data = null or else task_data.task_loop = null then
      return Clair.Status.INVALID_STATE;
    end if;
    ctx := task_data.ctx;
    if ctx = null or else ctx.clipboard_state = System.NULL_ADDRESS then
      return Clair.Status.OK;
    end if;

    fd := glue_clipboard_incoming_fd (ctx.clipboard_state);
    if fd >= 0 and then
       task_data.clipboard_incoming_watch = Clair.Event_Loop.NULL_SOURCE
    then
      if task_data.clipboard_incoming_handler = null then
        return Clair.Status.INVALID_STATE;
      end if;
      status := Clair.Event_Loop.add_watch
        (self             => task_data.task_loop.all,
         fd               => Clair.IO.Descriptor(fd),
         events           => Clair.Event_Loop.EVENT_INPUT,
         callback         => on_io'access,
         callback_context => task_data.clipboard_incoming_handler.all'address,
         source           => task_data.clipboard_incoming_watch);
      if status /= Clair.Status.OK then
        return status;
      end if;
    end if;

    for slot in Clipboard_Send_Slot loop
      fd := glue_clipboard_outgoing_fd
        (ctx.clipboard_state, clipboard_c_slot (slot));
      if fd >= 0 and then
         task_data.clipboard_outgoing_watches(slot) =
           Clair.Event_Loop.NULL_SOURCE
      then
        if task_data.clipboard_outgoing_handlers(slot) = null then
          return Clair.Status.INVALID_STATE;
        end if;
        status := Clair.Event_Loop.add_watch
          (self             => task_data.task_loop.all,
           fd               => Clair.IO.Descriptor(fd),
           events           => Clair.Event_Loop.EVENT_OUTPUT,
           callback         => on_io'access,
           callback_context =>
             task_data.clipboard_outgoing_handlers(slot).all'address,
           source           => task_data.clipboard_outgoing_watches(slot));
        if status /= Clair.Status.OK then
          return status;
        end if;
      end if;
    end loop;

    return Clair.Status.OK;
  end synchronize_clipboard_io;

  function on_clipboard_incoming
    (task_data : Task_Data_Access) return Clair.Status.Code
  is
    ctx        : Context_Access;
    progress   : Interfaces.C.int;
    status     : Clair.Status.Code;
    request_id : Guiyom.Protocol.Clipboard.Request_Id;
  begin
    if task_data = null or else task_data.task_loop = null then
      return Clair.Status.INVALID_STATE;
    end if;
    ctx := task_data.ctx;
    if ctx = null or else ctx.clipboard_state = System.NULL_ADDRESS then
      return Clair.Status.INVALID_STATE;
    end if;

    progress := glue_clipboard_incoming_progress (ctx.clipboard_state);
    if progress = CLIPBOARD_PROGRESS_PENDING then
      return Clair.Status.OK;
    end if;

    status := Clair.Event_Loop.remove
      (task_data.task_loop.all, task_data.clipboard_incoming_watch);
    if status /= Clair.Status.OK then
      return status;
    end if;

    request_id := ctx.clipboard_read_request_id;
    ctx.clipboard_read_pending    := False;
    ctx.clipboard_read_request_id := Guiyom.Protocol.Clipboard.NO_REQUEST_ID;

    begin
      if request_id /= Guiyom.Protocol.Clipboard.NO_REQUEST_ID then
        case progress is
          when CLIPBOARD_PROGRESS_COMPLETE =>
            declare
              length : constant Interfaces.C.size_t :=
                glue_clipboard_incoming_length (ctx.clipboard_state);
              data : constant System.Address :=
                glue_clipboard_incoming_data (ctx.clipboard_state);
            begin
              if length > Interfaces.C.size_t
                   (Guiyom.Protocol.Clipboard.MAX_TEXT_BYTES)
              then
                Guiyom.Display.Clipboard.publish_failure
                  (ctx.all, request_id,
                   Guiyom.Protocol.Clipboard.Completion_Resource_Limit);
              elsif length = 0 then
                Guiyom.Display.Clipboard.publish_text (ctx.all, request_id, "");
              elsif data = System.NULL_ADDRESS then
                Guiyom.Display.Clipboard.publish_failure
                  (ctx.all, request_id,
                   Guiyom.Protocol.Clipboard.Completion_External_Failure);
              else
                declare
                  subtype Raw_Text is String (1 .. Natural(length));
                  text : Raw_Text;
                  for text'address use data;
                  pragma import (ada, text);
                begin
                  Guiyom.Display.Clipboard.publish_text
                    (ctx.all, request_id, text);
                end;
              end if;
            end;

          when CLIPBOARD_PROGRESS_RESOURCE_LIMIT =>
            Guiyom.Display.Clipboard.publish_failure
              (ctx.all, request_id,
               Guiyom.Protocol.Clipboard.Completion_Resource_Limit);

          when CLIPBOARD_PROGRESS_EXTERNAL_FAILURE =>
            Guiyom.Display.Clipboard.publish_failure
              (ctx.all, request_id,
               Guiyom.Protocol.Clipboard.Completion_External_Failure);

          when others =>
            Guiyom.Display.Clipboard.publish_failure
              (ctx.all, request_id,
               Guiyom.Protocol.Clipboard.Completion_External_Failure);
        end case;
      end if;
      glue_clipboard_incoming_release (ctx.clipboard_state);
    exception
      when others =>
        glue_clipboard_incoming_release (ctx.clipboard_state);
        raise;
    end;

    return Clair.Status.OK;
  end on_clipboard_incoming;

  function on_clipboard_outgoing
    (task_data : Task_Data_Access;
     slot      : Clipboard_Send_Slot) return Clair.Status.Code
  is
    ctx      : Context_Access;
    progress : Interfaces.C.int;
    status   : Clair.Status.Code;
  begin
    if task_data = null or else task_data.task_loop = null then
      return Clair.Status.INVALID_STATE;
    end if;
    ctx := task_data.ctx;
    if ctx = null or else ctx.clipboard_state = System.NULL_ADDRESS then
      return Clair.Status.INVALID_STATE;
    end if;

    progress := glue_clipboard_outgoing_progress
      (ctx.clipboard_state, clipboard_c_slot (slot));
    if progress = CLIPBOARD_PROGRESS_PENDING then
      return Clair.Status.OK;
    end if;

    status := Clair.Event_Loop.remove
      (task_data.task_loop.all, task_data.clipboard_outgoing_watches(slot));
    if status /= Clair.Status.OK then
      return status;
    end if;

    -- A paste peer closing its read end is not a Display failure. The transfer
    -- is bounded, independent of Clipboard ownership, and is simply retired.
    glue_clipboard_outgoing_release
      (ctx.clipboard_state, clipboard_c_slot (slot));
    return Clair.Status.OK;
  end on_clipboard_outgoing;

  -----------------------------------------------------------------------------
  -- Helper Logic
  -----------------------------------------------------------------------------
  function remove_repeat_source
    (task_loop : access Clair.Event_Loop.Context;
     source    : in out Clair.Event_Loop.Source_Handle) return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    if source = Clair.Event_Loop.NULL_SOURCE then
      return Clair.Status.OK;
    end if;
    if task_loop = null then
      return Clair.Status.INVALID_STATE;
    end if;

    status := Clair.Event_Loop.remove (task_loop.all, source);
    if status /= Clair.Status.OK then
      Clair.Log.error ("Wayland: repeat timer removal failed");
    end if;
    return status;
  end remove_repeat_source;

  function clear_repeat_timers
    (owner : in out Repeat_Owner) return Clair.Status.Code
  is
    loop_ref : constant access Clair.Event_Loop.Context := owner.task_loop;
    delay_source   : Clair.Event_Loop.Source_Handle := owner.delay_source;
    period_source  : Clair.Event_Loop.Source_Handle := owner.periodic_source;
    delay_status   : Clair.Status.Code;
    period_status  : Clair.Status.Code;
  begin
    -- Attempt both known removals even when the first one fails. Clair keeps a
    -- failed caller-owned source handle intact for bounded cleanup by the
    -- backend teardown path, so ownership is never fabricated as released.
    delay_status  := remove_repeat_source (loop_ref, delay_source);
    period_status := remove_repeat_source (loop_ref, period_source);
    owner.delay_source    := delay_source;
    owner.periodic_source := period_source;

    if delay_status /= Clair.Status.OK then
      return delay_status;
    elsif period_status /= Clair.Status.OK then
      return period_status;
    end if;

    owner.generation := 0;
    return Clair.Status.OK;
  end clear_repeat_timers;

  function synchronize_repeat_owner
    (owner : in out Repeat_Owner) return Clair.Status.Code
  is
    generation : aliased Interfaces.Unsigned_64 := 0;
    active     : aliased Interfaces.C.int := 0;
    started    : aliased Interfaces.C.int := 0;
    delay_ms   : aliased Interfaces.Unsigned_32 := 0;
    period_ms  : aliased Interfaces.Unsigned_32 := 0;
    result     : Interfaces.C.int;
    status     : Clair.Status.Code;
    loop_ref : constant access Clair.Event_Loop.Context := owner.task_loop;
  begin
    if owner.ctx = null or else owner.task_loop = null then
      return Clair.Status.INVALID_STATE;
    end if;

    if owner.ctx.input_state = System.NULL_ADDRESS then
      return clear_repeat_timers (owner);
    end if;

    result := glue_repeat_snapshot
      (owner.ctx.input_state, generation'access, active'access,
       started'access, delay_ms'access, period_ms'access);
    if result < 0 then
      -- The current C boundary returns a negative value only for an invalid
      -- snapshot contract. Do not reinterpret that as repeat being disabled.
      Clair.Log.error ("Wayland: repeat state snapshot failed");
      return Clair.Status.CONTRACT_VIOLATION;
    elsif result = 0 or else active = 0 then
      return clear_repeat_timers (owner);
    end if;

    if generation /= owner.generation then
      status := clear_repeat_timers (owner);
      if status /= Clair.Status.OK then
        return status;
      end if;
      owner.generation := generation;
    end if;

    if started = 0 then
      if owner.periodic_source /= Clair.Event_Loop.NULL_SOURCE then
        status := remove_repeat_source (loop_ref, owner.periodic_source);
        if status /= Clair.Status.OK then
          return status;
        end if;
      end if;
      if owner.delay_source = Clair.Event_Loop.NULL_SOURCE then
        status := Clair.Event_Loop.add_timer
          (self             => owner.task_loop.all,
           interval         => Clair.Event_Loop.Milliseconds (delay_ms),
           callback         => on_timer'access,
           callback_context => owner.delay_handler'address,
           one_shot         => True,
           source           => owner.delay_source);
        if status /= Clair.Status.OK then
          Clair.Log.error ("Wayland: repeat delay timer registration failed");
          return status;
        end if;
      end if;
    else
      if owner.delay_source /= Clair.Event_Loop.NULL_SOURCE then
        status := remove_repeat_source (loop_ref, owner.delay_source);
        if status /= Clair.Status.OK then
          return status;
        end if;
      end if;
      if owner.periodic_source = Clair.Event_Loop.NULL_SOURCE then
        status := Clair.Event_Loop.add_timer
          (self             => owner.task_loop.all,
           interval         => Clair.Event_Loop.Milliseconds (period_ms),
           callback         => on_timer'access,
           callback_context => owner.period_handler'address,
           one_shot         => False,
           source           => owner.periodic_source);
        if status /= Clair.Status.OK then
          Clair.Log.error ("Wayland: repeat period timer registration failed");
          return status;
        end if;
      end if;
    end if;

    return Clair.Status.OK;
  end synchronize_repeat_owner;

  function on_timer
    (source  : access constant Clair.Event_Loop.Source_Handle;
     context : System.Address) return Clair.Status.Code
  is
    handler : constant Repeat_Timer_Handler_Access :=
      to_repeat_timer_handler (context);
    result  : Interfaces.C.int := 0;
    status  : Clair.Status.Code;
  begin
    if source = null or else handler = null or else handler.owner = null then
      return Clair.Status.INVALID_STATE;
    end if;

    declare
      owner : constant Repeat_Owner_Access := handler.owner;
      timer : constant Clair.Event_Loop.Source_Handle := source.all;
    begin
      if owner.ctx = null or else owner.task_loop = null then
        return terminalize_repeat_failure
          (owner.ctx, Clair.Status.INVALID_STATE);
      end if;

      if handler.phase = Initial_Delay then
        if timer /= owner.delay_source then
          return Clair.Status.OK;
        end if;
      elsif timer /= owner.periodic_source then
        return Clair.Status.OK;
      end if;

    if owner.ctx.input_state /= System.NULL_ADDRESS then
      result := glue_repeat_fire (owner.ctx.input_state, owner.generation);
    end if;

    if handler.phase = Initial_Delay then
      status := remove_repeat_source (owner.task_loop, owner.delay_source);
      if status /= Clair.Status.OK then
        return terminalize_repeat_failure (owner.ctx, status);
      end if;
      status := synchronize_repeat_owner (owner.all);
      if status /= Clair.Status.OK then
        return terminalize_repeat_failure (owner.ctx, status);
      end if;
    elsif result = 0 then
      -- A zero fire result is the normal stale/cancel path: focus, generation,
      -- or repeat activity changed before this firing. Synchronize ownership
      -- without manufacturing a failure for canceled work.
      status := synchronize_repeat_owner (owner.all);
      if status /= Clair.Status.OK then
        return terminalize_repeat_failure (owner.ctx, status);
      end if;
    end if;

      return Clair.Status.OK;
    end;
  exception
    when others =>
      Clair.Log.error ("Wayland: repeat timer callback failed");
      return terminalize_repeat_failure
        (handler.owner.ctx, Clair.Status.CALLBACK_FAILED);
  end on_timer;

  procedure publish_wayland_terminal_failure
    (ctx  : Context_Access;
     code : Integer);

  procedure process_control_queue
    (ctx          : Context_Access;
     processed    : out Natural;
     rearm_posted : out Boolean)
  is
    cmd              : Guiyom.Display_Commands.Command_Access;
    found            : Boolean;
    execution_failed : Boolean;
    execution_error  : Ada.Exceptions.Exception_Occurrence;
    signal_status    : Clair.Status.Code;
  begin
    processed    := 0;
    rearm_posted := False;

    if ctx = null or else ctx.channels = null or else
       ctx.channels.control_consumer = null
    then
      raise Program_Error with
        "Wayland Display: control processing requires an active consumer";
    end if;

    for attempt in 1 .. WAYLAND_CONTROL_COMMAND_BUDGET loop
      Guiyom.Display_Commands.Channel.get
        (ctx.channels.control_consumer.all, cmd, found);
      exit when not found;
      processed := processed + 1;

      if cmd /= null then
        if not Boolean(ctx.shutdown_requested) and then
           ctx.display /= System.NULL_ADDRESS
        then
          Guiyom.Display.Command_Execution.execute_and_release
            (cmd, ctx.all, execution_failed, execution_error);
          if execution_failed then
            -- Commit the causal category before fallible diagnostic formatting.
            -- Explicit external failures alone enter the external domain;
            -- internal contract exceptions never acquire an external retry label.
            fail_wayland_backend
              (ctx,
               (if Ada.Exceptions.Exception_Identity(execution_error) =
                    Guiyom.Display.External_Failure'Identity
                then Clair.Status.from_errno(Clair.Errno.EIO)
                elsif Ada.Exceptions.Exception_Identity(execution_error) =
                    Storage_Error'Identity
                then Clair.Status.OUT_OF_MEMORY
                else Clair.Status.INTERNAL_ERROR));
            begin
              Clair.Log.error
              ("Wayland Display: command execution failed - " &
               Ada.Exceptions.exception_information (execution_error),
               destinations => (if ctx.surface_observed_for_test=2 then
                 Clair.Log.Standard_Error else Clair.Log.Native));
            exception
              when others => null; -- Diagnostics cannot replace committed cause.
            end;
            -- Consume the isolated diagnostic route after the primary log.
            if ctx.surface_observed_for_test=2 then
              ctx.surface_observed_for_test:=0;
            end if;
          end if;
        else
          Guiyom.Display_Commands.release (cmd);
        end if;
      end if;

      exit when Boolean(ctx.shutdown_requested);
    end loop;

    if not Boolean(ctx.shutdown_requested) and then
       Guiyom.Display_Commands.Channel.has_pending
         (ctx.channels.control_consumer.all)
    then
      signal_status := Guiyom.Display_Commands.Channel.signal_checked
        (ctx.channels.control_consumer.all);
      if signal_status = Clair.Status.OK then
        rearm_posted := True;
      else
        Clair.Log.error
          ("Wayland Display: bounded control rearm signal failed");
        fail_wayland_backend (ctx, signal_status);
      end if;
    end if;
  end process_control_queue;

  WAYLAND_NATIVE_INGRESS_OVERFLOW_ERROR : constant := 3;

  function native_input_blocked (ctx : Context_Access) return Boolean is
  begin
    return ctx /= null and then
      (ctx.native_staging.overflowed or else
       ctx.native_staging.batch_count > 0 or else
       Guiyom.Protocol.Event_Staging.discrete_delivery_blocked
         (ctx.native_staging.events));
  end native_input_blocked;

  procedure update_native_delivery_pending (ctx : Context_Access) is
  begin
    if ctx /= null then
      ctx.native_event_delivery_pending :=
        ctx.native_staging.batch_count > 0 or else
        Guiyom.Protocol.Event_Staging.delivery_pending
          (ctx.native_staging.events);
    end if;
  end update_native_delivery_pending;

  procedure publish_wayland_terminal_failure
    (ctx  : Context_Access;
     code : Integer)
  is
    is_new : Boolean := False;
    status : Clair.Status.Code;
  begin
    if ctx = null then
      return;
    end if;

    if ctx.borrowed_host.config.enabled then
      ctx.borrowed_host.receipt.value.request_stop (code);
      ctx.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
      return;
    end if;
    Guiyom.Display.record_terminal_failure
      (Guiyom.Display.Context'class(ctx.all), code, is_new);
    if is_new and then ctx.channels /= null and then
       ctx.channels.event_queue /= null
    then
      status := Guiyom.Events.Queue.signal (ctx.channels.event_queue.all);
      if status /= Clair.Status.OK then
        Clair.Log.error
          ("Wayland Display: terminal failure notification signal failed");
      end if;
    end if;
  exception
    when others =>
      null;
  end publish_wayland_terminal_failure;

  procedure fail_wayland_backend
    (ctx    : Context_Access;
     status : Clair.Status.Code)
  is
    failure_status : Clair.Status.Code := status;
  begin
    if ctx = null then
      return;
    end if;

    if failure_status = Clair.Status.OK then
      failure_status := Clair.Status.INTERNAL_ERROR;
    end if;
    publish_wayland_terminal_failure (ctx, Integer(failure_status));
    ctx.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
  exception
    when others =>
      if ctx /= null then
        ctx.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
      end if;
      publish_wayland_terminal_failure
        (ctx, Integer(Clair.Status.INTERNAL_ERROR));
  end fail_wayland_backend;

  overriding procedure ensure_current_display_exact_retirement
    (self : in out Context; handle : Guiyom.Window_Handle;
     revision : Guiyom.Window_Control.Control_Revision;
     result : out Guiyom.Display.Exact_Handle_Retirement_Result)
  is
    prepared : constant Boolean := self.borrowed_host.config.enabled and then
      Guiyom.Display.Resource_Pool.is_prepared_handle(self,handle);
    status : Clair.Status.Code;
  begin
    -- Existing scalar authority; explicit base helper avoids redispatch.
    Guiyom.Display.Resource_Pool.ensure_current_display_exact_retirement
      (Guiyom.Display.Context(self),handle,revision,result);
    if prepared and then result=Guiyom.Display.Retired_Active and then
       Boolean(self.shutdown_requested)
    then
      -- Exact Registry retirement can occur after closed command ingress.
      -- DR still pins this Context; publish only protected demand and fd wake.
      self.borrowed_host.receipt.value.request_stop(0);
      status:=Guiyom.Display_Commands.Channel.signal_checked
        (self.channels.control_consumer.all);
      if status=Clair.Status.OK then
        self.borrowed_host.receipt.value.wake_delivered;
      else
        fail_wayland_backend(self'unchecked_access,status);
      end if;
    end if;
  end ensure_current_display_exact_retirement;

  function terminalize_repeat_failure
    (ctx    : Context_Access;
     status : Clair.Status.Code) return Clair.Status.Code
  is
    failure_status : Clair.Status.Code := status;
  begin
    if failure_status = Clair.Status.OK then
      failure_status := Clair.Status.INTERNAL_ERROR;
    end if;
    fail_wayland_backend (ctx, failure_status);
    return failure_status;
  end terminalize_repeat_failure;

  procedure fail_wayland_transport
    (ctx    : Context_Access;
     status : Clair.Status.Code) is
  begin
    fail_wayland_backend (ctx, status);
  end fail_wayland_transport;

  procedure fail_callback_boundary (ctx : Context_Access) is
  begin
    record_callback_boundary_failure (ctx);
    fail_wayland_transport (ctx, Clair.Status.CALLBACK_FAILED);
  exception
    when others =>
      null;
  end fail_callback_boundary;

  procedure append_native_batch_event
    (ctx   : Context_Access;
     event : Guiyom.Events.Event)
  is
    tail : Positive;
  begin
    if ctx = null or else ctx.native_staging.overflowed then
      return;
    end if;

    if ctx.native_staging.batch_count >= WAYLAND_NATIVE_BATCH_CAPACITY then
      ctx.native_staging.overflowed := True;
      ctx.native_staging.capture_after_block := True;
      ctx.native_event_delivery_pending := True;
      publish_wayland_terminal_failure
        (ctx, WAYLAND_NATIVE_INGRESS_OVERFLOW_ERROR);
      return;
    end if;

    tail :=
      ((ctx.native_staging.batch_head - 1 + ctx.native_staging.batch_count)
       mod WAYLAND_NATIVE_BATCH_CAPACITY) + 1;
    ctx.native_staging.batch(tail) := event;
    ctx.native_staging.batch_count := ctx.native_staging.batch_count + 1;
    ctx.native_event_delivery_pending := True;
  end append_native_batch_event;

  function is_coalescible_native_event
    (kind : Guiyom.Events.Event_Type) return Boolean is
  begin
    return kind = Guiyom.Events.Mouse_Motion or else
      kind = Guiyom.Events.Window_Resize or else
      kind = Guiyom.Events.Window_Redraw_Needed;
  end is_coalescible_native_event;

  procedure stage_coalescible_native_event
    (ctx   : Context_Access;
     event : Guiyom.Events.Event) is
  begin
    case event.kind is
      when Guiyom.Events.Mouse_Motion =>
        Guiyom.Protocol.Event_Staging.stage_motion
          (ctx.native_staging.events, event);
      when Guiyom.Events.Window_Resize =>
        Guiyom.Protocol.Event_Staging.stage_resize
          (ctx.native_staging.events, event);
      when Guiyom.Events.Window_Redraw_Needed =>
        Guiyom.Protocol.Event_Staging.stage_expose
          (ctx.native_staging.events, event);
      when others =>
        raise Program_Error with
          "Wayland: non-coalescible event entered coalesced staging";
    end case;
  end stage_coalescible_native_event;

  procedure ingest_native_event
    (ctx   : Context_Access;
     event : Guiyom.Events.Event)
  is
    success : Boolean := False;
  begin
    if ctx = null or else Boolean(ctx.shutdown_requested) or else
       ctx.native_staging.overflowed
    then
      return;
    end if;

    if ctx.native_staging.capture_after_block or else
       ctx.native_staging.batch_count > 0
    then
      append_native_batch_event (ctx, event);
      return;
    end if;

    if is_coalescible_native_event (event.kind) then
      stage_coalescible_native_event (ctx, event);
    else
      Guiyom.Protocol.Event_Staging.process_discrete_event
        (ctx.native_staging.events,
         ctx.channels.event_queue.all,
         event,
         success);
      if not success and then
         Guiyom.Protocol.Event_Staging.discrete_delivery_blocked
           (ctx.native_staging.events)
      then
        -- libwayland may already have materialized more callbacks in this one
        -- dispatch. Preserve only that bounded remainder, then stop native
        -- input before the next display read.
        ctx.native_staging.capture_after_block := True;
      end if;
    end if;

    update_native_delivery_pending (ctx);
  exception
    when others =>
      fail_callback_boundary (ctx);
  end ingest_native_event;

  procedure drain_native_staging (ctx : Context_Access)
  is
    event   : Guiyom.Events.Event;
    success : Boolean := False;
  begin
    if ctx = null or else ctx.native_staging.overflowed or else
       ctx.channels = null or else ctx.channels.event_queue = null
    then
      update_native_delivery_pending (ctx);
      return;
    end if;

    Guiyom.Protocol.Event_Staging.flush
      (ctx.native_staging.events,
       ctx.channels.event_queue.all,
       clear_on_failed => False);
    if Guiyom.Protocol.Event_Staging.discrete_delivery_blocked
         (ctx.native_staging.events)
    then
      update_native_delivery_pending (ctx);
      return;
    end if;

    while ctx.native_staging.batch_count > 0 loop
      event := ctx.native_staging.batch(ctx.native_staging.batch_head);
      ctx.native_staging.batch(ctx.native_staging.batch_head) :=
        (kind => Guiyom.Events.None, others => <>);
      ctx.native_staging.batch_head :=
        (ctx.native_staging.batch_head mod WAYLAND_NATIVE_BATCH_CAPACITY) + 1;
      ctx.native_staging.batch_count := ctx.native_staging.batch_count - 1;

      if is_coalescible_native_event (event.kind) then
        stage_coalescible_native_event (ctx, event);
      else
        Guiyom.Protocol.Event_Staging.process_discrete_event
          (ctx.native_staging.events,
           ctx.channels.event_queue.all,
           event,
           success);
        if not success and then
           Guiyom.Protocol.Event_Staging.discrete_delivery_blocked
             (ctx.native_staging.events)
        then
          exit;
        end if;
      end if;
    end loop;

    if not Guiyom.Protocol.Event_Staging.discrete_delivery_blocked
             (ctx.native_staging.events)
    then
      Guiyom.Protocol.Event_Staging.flush
        (ctx.native_staging.events,
         ctx.channels.event_queue.all,
         clear_on_failed => False);
    end if;
    update_native_delivery_pending (ctx);
  end drain_native_staging;

  function refresh_display_watch
    (task_data : Task_Data_Access) return Clair.Status.Code
  is
    use type Clair.Event_Loop.Event_Mask;
    ctx     : Context_Access;
    desired : Clair.Event_Loop.Event_Mask := 0;
    status  : Clair.Status.Code;
  begin
    if task_data = null or else task_data.task_loop = null or else
       task_data.display_handler = null
    then
      return Clair.Status.INVALID_STATE;
    end if;

    ctx := task_data.ctx;
    if ctx = null then
      return Clair.Status.INVALID_STATE;
    end if;

    if not Boolean(ctx.shutdown_requested) and then not native_input_blocked (ctx) then
      desired := desired or Clair.Event_Loop.EVENT_INPUT;
    end if;
    if task_data.output_interest and then
       ctx.display /= System.NULL_ADDRESS
    then
      desired := desired or Clair.Event_Loop.EVENT_OUTPUT;
    end if;

    if desired = 0 then
      if task_data.display_watch /= Clair.Event_Loop.NULL_SOURCE then
        status := Clair.Event_Loop.remove
          (task_data.task_loop.all, task_data.display_watch);
        if status /= Clair.Status.OK then
          return status;
        end if;
        task_data.display_watch := Clair.Event_Loop.NULL_SOURCE;
      end if;
      return Clair.Status.OK;
    end if;

    if ctx.display = System.NULL_ADDRESS then
      return Clair.Status.INVALID_STATE;
    end if;

    if task_data.display_watch = Clair.Event_Loop.NULL_SOURCE then
      return Clair.Event_Loop.add_watch
        (self             => task_data.task_loop.all,
         fd               => Clair.IO.Descriptor (wl_display_get_fd (ctx.display)),
         events           => desired,
         callback         => on_io'access,
         callback_context => task_data.display_handler.all'address,
         source           => task_data.display_watch);
    end if;

    return Clair.Event_Loop.modify_watch
      (task_data.task_loop.all, task_data.display_watch, desired);
  end refresh_display_watch;

  -----------------------------------------------------------------------------
  -- Callback Implementations
  -----------------------------------------------------------------------------
  function flush_wayland_output
    (task_data : Task_Data_Access) return Clair.Status.Code
  is
    ctx    : constant Context_Access := task_data.ctx;
    result : Interfaces.C.int;
    err    : Interfaces.C.int;
  begin
    if ctx = null or else ctx.display = System.NULL_ADDRESS then
      return Clair.Status.OK;
    end if;

    result := wl_display_flush (ctx.display);
    if result >= 0 then
      task_data.output_interest := False;
      return refresh_display_watch (task_data);
    end if;

    err := Clair.Errno.get_errno;
    if err = Clair.Errno.EAGAIN then
      task_data.output_interest := True;
      return refresh_display_watch (task_data);
    end if;

    return Clair.Status.from_errno (err);
  end flush_wayland_output;

  function on_command_event
    (task_data : Task_Data_Access) return Clair.Status.Code
  is
    ctx               : constant Context_Access := task_data.ctx;
    status            : Clair.Status.Code;
    control_processed : Natural;
    control_rearmed   : Boolean;
  begin
    status := Guiyom.Display_Commands.Channel.consume_wakeup
      (ctx.channels.control_consumer.all);
    if status = Clair.Status.OK then
      if ctx.hold_command_callback_for_test then
        -- A real task-owned source callback borrows the Display until it
        -- returns. This bounded test-only gate exposes teardown overlap.
        ctx.command_callback_held_for_test := True;
        for attempt in 1 .. 5_000 loop
          exit when not ctx.hold_command_callback_for_test;
          delay 0.001;
        end loop;
        ctx.command_callback_held_for_test := False;
        if ctx.hold_command_callback_for_test then
          fail_wayland_transport (ctx, Clair.Status.INTERNAL_ERROR);
          return Clair.Status.CALLBACK_FAILED;
        end if;
      end if;
      if ctx.backend_loop_failure_requested_for_test then
        ctx.backend_loop_failure_requested_for_test := False;
        -- Return from the real task-owned callback. The event loop must
        -- terminalize through its ordinary error and cleanup path.
        return Clair.Status.CALLBACK_FAILED;
      end if;
      settle_released_buffer_holds (ctx.all);
      ctx.flush_pending_events;
      drain_native_staging (ctx);
      process_control_queue
        (ctx, control_processed, control_rearmed);
      Guiyom.Display.Clipboard.process_pending (ctx.all);
      apply_desired_clipboard_selection (ctx.all);
      status := synchronize_clipboard_io (task_data);
      if status /= Clair.Status.OK then
        fail_wayland_transport (ctx, status);
        return status;
      end if;
      if not Boolean(ctx.shutdown_requested) and then
         ctx.display /= System.NULL_ADDRESS
      then
        ctx.process_pending_presents;
      end if;

      if not Boolean(ctx.shutdown_requested) and then ctx.has_deferred_resources then
        prepare_buffer_retirement (ctx.all);
        ctx.cleanup_deferred_resources;
      end if;
    else
      Clair.Log.error ("Wayland Display: command wakeup consume failed");
    end if;

    if Boolean(ctx.shutdown_requested) then
      return Clair.Event_Loop.quit (task_data.task_loop.all);
    end if;

    status := flush_wayland_output (task_data);
    if status /= Clair.Status.OK then
      fail_wayland_transport (ctx, status);
      return status;
    end if;

    ctx.flush_pending_events;
    return Clair.Status.OK;
  exception
    when e : others =>
      Clair.Log.error
        ("Wayland command callback failed - " &
         Ada.Exceptions.exception_information (e));
      fail_wayland_transport (ctx, Clair.Status.INTERNAL_ERROR);
      return Clair.Status.INTERNAL_ERROR;
  end on_command_event;

  function on_wayland_event
    (task_data : Task_Data_Access;
     events    : Clair.Event_Loop.Event_Mask) return Clair.Status.Code
  is
    use type Clair.Event_Loop.Event_Mask;
    ctx    : constant Context_Access := task_data.ctx;
    result : Interfaces.C.int;
    status : Clair.Status.Code;
  begin
    if ctx.display = System.NULL_ADDRESS then
      return Clair.Status.OK;
    end if;

    if (events and Clair.Event_Loop.EVENT_INPUT) /= 0 then
      ctx.native_staging.capture_after_block := False;
      result := wl_display_dispatch (ctx.display);
      if result = -1 then
        status := Clair.Status.from_errno (Clair.Errno.get_errno);
        fail_wayland_transport (ctx, status);
        return status;
      end if;
      settle_released_buffer_holds (ctx.all);
      ctx.flush_pending_events;
      drain_native_staging (ctx);
      ctx.native_staging.capture_after_block := False;
      if Boolean(ctx.shutdown_requested) then
        return Clair.Status.CALLBACK_FAILED;
      end if;

      apply_desired_clipboard_selection (ctx.all);
      status := synchronize_clipboard_io (task_data);
      if status /= Clair.Status.OK then
        fail_wayland_transport (ctx, status);
        return status;
      end if;

      -- Wayland callbacks may enqueue protocol requests while dispatching
      -- (notably xdg_surface.ack_configure and xdg_wm_base.pong).  Flush those
      -- requests before returning to the wait loop.  EAGAIN is converted into
      -- writable interest by flush_wayland_output, preserving the backend
      -- task as the sole transport owner without relying on an unrelated
      -- future command wakeup.
      status := flush_wayland_output (task_data);
      if status /= Clair.Status.OK then
        fail_wayland_transport (ctx, status);
        return status;
      end if;
    end if;

    if (events and Clair.Event_Loop.EVENT_OUTPUT) /= 0 or else
       task_data.output_interest
    then
      status := flush_wayland_output (task_data);
      if status /= Clair.Status.OK then
        fail_wayland_transport (ctx, status);
        return status;
      end if;
    end if;

    if task_data.repeat_owner /= null then
      status := synchronize_repeat_owner (task_data.repeat_owner.all);
      if status /= Clair.Status.OK then
        return terminalize_repeat_failure (ctx, status);
      end if;
    end if;
    ctx.flush_pending_events;
    return Clair.Status.OK;
  exception
    when e : others =>
      Clair.Log.error
        ("Wayland display callback failed - " &
         Ada.Exceptions.exception_information (e));
      fail_wayland_transport (ctx, Clair.Status.INTERNAL_ERROR);
      return Clair.Status.INTERNAL_ERROR;
  end on_wayland_event;

  function on_shutdown_event
    (task_data : Task_Data_Access) return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    if task_data = null or else task_data.ctx = null or else
       task_data.task_loop = null
    then
      return Clair.Status.INVALID_STATE;
    end if;

    status := Guiyom.Wakeup.consume (task_data.ctx.shutdown_wakeup);
    if status /= Clair.Status.OK then
      fail_wayland_backend (task_data.ctx, status);
      return status;
    end if;

    return Clair.Event_Loop.quit (task_data.task_loop.all);
  end on_shutdown_event;

  function on_io
    (source  : access constant Clair.Event_Loop.Source_Handle;
     fd      : Clair.IO.Descriptor;
     events  : Clair.Event_Loop.Event_Mask;
     context : System.Address) return Clair.Status.Code
  is
    pragma unreferenced (source, fd);
    handler : constant Backend_IO_Handler_Access :=
      to_backend_io_handler (context);
  begin
    if handler = null then
      return Clair.Status.INVALID_STATE;
    end if;

    declare
      task_data : constant Task_Data_Access := to_task_data (handler.user_data);
    begin
      if task_data = null then
        return Clair.Status.INVALID_STATE;
      end if;

      case handler.kind is
      when Wayland_Display_Watch =>
        return on_wayland_event (task_data, events);
      when Command_Watch =>
        return on_command_event (task_data);
      when Shutdown_Watch =>
        return on_shutdown_event (task_data);
      when Clipboard_Incoming_Watch =>
        return on_clipboard_incoming (task_data);
        when Clipboard_Outgoing_Watch =>
          if handler.clipboard_slot not in Clipboard_Send_Slot then
            return Clair.Status.INVALID_STATE;
          end if;
          return on_clipboard_outgoing
            (task_data, Clipboard_Send_Slot(handler.clipboard_slot));
      end case;
    end;
  exception
    when others =>
      return Clair.Status.CALLBACK_FAILED;
  end on_io;

  -----------------------------------------------------------------------------
  -- Backend_Task Implementation
  -----------------------------------------------------------------------------
  task body Backend_Task is
    local_loop       : aliased Clair.Event_Loop.Context;
    watch_cmd        : Clair.Event_Loop.Source_Handle :=
      Clair.Event_Loop.NULL_SOURCE;
    watch_shutdown   : Clair.Event_Loop.Source_Handle :=
      Clair.Event_Loop.NULL_SOURCE;
    task_data        : aliased Task_Data_Record;
    repeat_state     : aliased Repeat_Owner;
    wayland_handler            : aliased Backend_IO_Handler;
    command_handler            : aliased Backend_IO_Handler;
    shutdown_handler           : aliased Backend_IO_Handler;
    clipboard_incoming_handler : aliased Backend_IO_Handler;
    clipboard_outgoing_handlers : Backend_IO_Handler_Array;
    status           : Clair.Status.Code;
    run_status       : Clair.Status.Code := Clair.Status.OK;
    loop_cleanup_status : Clair.Status.Code := Clair.Status.OK;
    loop_initialized : Boolean := False;
    startup_success  : Boolean := False;

    procedure record_task_failure (e : Ada.Exceptions.Exception_Occurrence) is
    begin
      if parent.backend_task_crash_count < Natural'last then
        parent.backend_task_crash_count := parent.backend_task_crash_count + 1;
      end if;
      Clair.Log.error
        ("Wayland backend task failure: " &
         Ada.Exceptions.exception_information (e));
    exception
      when others =>
        null;
    end record_task_failure;

    function cleanup_loop return Clair.Status.Code
    is
      result : Clair.Status.Code;
    begin
      if parent.backend_cleanup_refused_for_test then
        return Clair.Status.INTERNAL_ERROR;
      end if;
      if not loop_initialized then
        return Clair.Status.OK;
      end if;

      -- Clair.Event_Loop.finalize owns source cleanup and retains retryable
      -- source/backend state on failure. Do not clear local handles or abandon
      -- the loop until the complete cleanup succeeds.
      result := Clair.Event_Loop.finalize (local_loop);
      parent.teardown_diagnostics.value.record_cleanup_operation (result);
      if result /= Clair.Status.OK then
        Clair.Log.error ("Wayland: event loop cleanup remained pending");
        return result;
      end if;

      loop_initialized                := False;
      watch_cmd                       := Clair.Event_Loop.NULL_SOURCE;
      watch_shutdown                  := Clair.Event_Loop.NULL_SOURCE;
      task_data.display_watch         := Clair.Event_Loop.NULL_SOURCE;
      task_data.output_interest       := False;
      task_data.clipboard_incoming_watch := Clair.Event_Loop.NULL_SOURCE;
      for slot in Clipboard_Send_Slot loop
        task_data.clipboard_outgoing_watches(slot) :=
          Clair.Event_Loop.NULL_SOURCE;
      end loop;
      repeat_state.delay_source       := Clair.Event_Loop.NULL_SOURCE;
      repeat_state.periodic_source    := Clair.Event_Loop.NULL_SOURCE;
      repeat_state.generation         := 0;
      return Clair.Status.OK;
    exception
      when e : others =>
        record_task_failure (e);
        parent.teardown_diagnostics.value.record_cleanup_operation
          (Clair.Status.INTERNAL_ERROR);
        return Clair.Status.INTERNAL_ERROR;
    end cleanup_loop;

    procedure complete_post_loop_cleanup is
    begin
      -- Published only after run returned and cleanup_loop proved all sources
      -- released. Task termination alone is not this receipt.
      parent.backend_callbacks_quiescent := True;
      -- Event-loop source ownership is gone before closing Clipboard pipe fds.
      if parent.clipboard_state /= System.NULL_ADDRESS then
        glue_clipboard_abort_transfers (parent.clipboard_state);
      end if;
    end complete_post_loop_cleanup;
  begin
    accept start;

    begin
      status := Clair.Event_Loop.initialize (local_loop);
      if status /= Clair.Status.OK then
        raise Program_Error with "Wayland: event loop initialization failed";
      end if;
      loop_initialized := True;

      repeat_state.ctx                  := parent;
      repeat_state.task_loop            := local_loop'unchecked_access;
      repeat_state.delay_handler.owner  := repeat_state'unchecked_access;
      repeat_state.delay_handler.phase  := Initial_Delay;
      repeat_state.period_handler.owner := repeat_state'unchecked_access;
      repeat_state.period_handler.phase := Periodic;

      task_data.ctx          := parent;
      task_data.task_loop    := local_loop'unchecked_access;
      task_data.repeat_owner := repeat_state'unchecked_access;

      wayland_handler.kind      := Wayland_Display_Watch;
      wayland_handler.user_data := task_data'address;
      task_data.display_handler := wayland_handler'unchecked_access;
      command_handler.kind       := Command_Watch;
      command_handler.user_data  := task_data'address;
      shutdown_handler.kind      := Shutdown_Watch;
      shutdown_handler.user_data := task_data'address;
      clipboard_incoming_handler.kind := Clipboard_Incoming_Watch;
      clipboard_incoming_handler.user_data := task_data'address;
      task_data.clipboard_incoming_handler :=
        clipboard_incoming_handler'unchecked_access;
      for slot in Clipboard_Send_Slot loop
        clipboard_outgoing_handlers(slot).kind := Clipboard_Outgoing_Watch;
        clipboard_outgoing_handlers(slot).user_data := task_data'address;
        clipboard_outgoing_handlers(slot).clipboard_slot := slot;
        task_data.clipboard_outgoing_handlers(slot) :=
          clipboard_outgoing_handlers(slot)'unchecked_access;
      end loop;

      if parent.display = System.NULL_ADDRESS then
        raise Program_Error with
          "Wayland: display disappeared before task start";
      end if;

      status := refresh_display_watch (task_data'unchecked_access);
      if status /= Clair.Status.OK then
        raise Program_Error with "Wayland: failed to add display watch";
      end if;

      status := Clair.Event_Loop.add_watch
        (self             => local_loop,
         fd               => Guiyom.Display_Commands.Channel.get_event_fd
                               (parent.channels.control_consumer.all),
         events           => Clair.Event_Loop.EVENT_INPUT,
         callback         => on_io'access,
         callback_context => command_handler'address,
         source           => watch_cmd);
      if status /= Clair.Status.OK then
        raise Program_Error with "Wayland: failed to add command watch";
      end if;

      status := Clair.Event_Loop.add_watch
        (self             => local_loop,
         fd               => Guiyom.Wakeup.get_fd (parent.shutdown_wakeup),
         events           => Clair.Event_Loop.EVENT_INPUT,
         callback         => on_io'access,
         callback_context => shutdown_handler'address,
         source           => watch_shutdown);
      if status /= Clair.Status.OK then
        raise Program_Error with "Wayland: failed to add shutdown watch";
      end if;

      startup_success := True;
    exception
      when e : others =>
        record_task_failure (e);
        startup_success := False;
    end;

    accept started (success : out Boolean) do
      success := startup_success;
    end started;

    if startup_success then
      begin
        run_status := Clair.Event_Loop.run (local_loop);
        if run_status /= Clair.Status.OK then
          fail_wayland_transport (parent, run_status);
          Clair.Log.error ("Wayland: event loop exited with an error status");
        end if;
      exception
        when e : others =>
          run_status := Clair.Status.INTERNAL_ERROR;
          record_task_failure (e);
          fail_wayland_transport (parent, run_status);
      end;
    end if;

    if parent.backend_abort_before_cleanup_for_test then
      raise Program_Error with "Injected Wayland task exit before source cleanup";
    end if;
    loop_cleanup_status := cleanup_loop;
    if loop_cleanup_status = Clair.Status.OK then
      complete_post_loop_cleanup;
      if startup_success and then run_status /= Clair.Status.OK then
        -- The task still owns the stop rendezvous until Session teardown.
        -- This observation proves that no event-loop callback remains live.
        parent.backend_loop_error_seen_for_test := True;
      end if;
    end if;

    -- A failed Event_Loop finalization retains source/backend ownership in the
    -- task-local Context. Each stop rendezvous performs one bounded retry. The
    -- task does not terminate until that ownership is fully released.
    loop
      accept stop (cleanup_status : out Clair.Status.Code) do
        if loop_initialized then
          loop_cleanup_status := cleanup_loop;
        end if;
        if loop_cleanup_status = Clair.Status.OK then
          complete_post_loop_cleanup;
        end if;
        cleanup_status := loop_cleanup_status;
      end stop;
      exit when loop_cleanup_status = Clair.Status.OK;
    end loop;

  exception
    when e : others =>
      record_task_failure (e);
      parent.teardown_diagnostics.value.record_failure (Clair.Status.INTERNAL_ERROR);
  end Backend_Task;

  -----------------------------------------------------------------------------
  -- Connection & Registration
  -----------------------------------------------------------------------------
  procedure registry_handle_global
    (data           : System.Address;
     registry       : System.Address;
     name           : Interfaces.C.unsigned;
     interface_name : Interfaces.C.Strings.chars_ptr;
     version        : Interfaces.C.unsigned)
  with export, convention => c,
       external_name => "guiyom_wayland_on_registry_global";

  procedure handle_registry_callback_failure (ctx : Context_Access) is
  begin
    if ctx = null then
      return;
    end if;

    if ctx.backend_task = null then
      ctx.startup_callback_failed := True;
      record_callback_boundary_failure (ctx);
    else
      fail_callback_boundary (ctx);
    end if;
  exception
    when others =>
      null;
  end handle_registry_callback_failure;

  procedure registry_handle_global
    (data           : System.Address;
     registry       : System.Address;
     name           : Interfaces.C.unsigned;
     interface_name : Interfaces.C.Strings.chars_ptr;
     version        : Interfaces.C.unsigned)
  is
    ctx : constant Context_Access := to_context_ptr (data);
  begin
    if ctx = null or else interface_name = Interfaces.C.Strings.Null_Ptr then
      handle_registry_callback_failure (ctx);
      return;
    end if;

    declare
      if_name : constant String := Interfaces.C.Strings.value (interface_name);
    begin
      if if_name = "wl_compositor" and then
         ctx.compositor = System.NULL_ADDRESS
      then
        ctx.compositor := glue_bind_compositor (registry, name, version);
        if ctx.compositor = System.NULL_ADDRESS then
          handle_registry_callback_failure (ctx);
        end if;

      elsif if_name = "wl_shm" and then ctx.shm = System.NULL_ADDRESS then
        ctx.shm := glue_bind_shm (registry, name, version);
        if ctx.shm = System.NULL_ADDRESS then
          handle_registry_callback_failure (ctx);
        end if;

      elsif if_name = "xdg_wm_base" and then
            ctx.xdg_wm_base = System.NULL_ADDRESS
      then
        ctx.xdg_wm_base := glue_bind_wm_base (registry, name, version);
        if ctx.xdg_wm_base = System.NULL_ADDRESS or else
           glue_add_wm_base_listener (ctx.xdg_wm_base) /= 0
        then
          handle_registry_callback_failure (ctx);
        end if;

      elsif if_name = "wp_viewporter" and then
            ctx.viewporter = System.NULL_ADDRESS
      then
        ctx.viewporter := glue_bind_viewporter (registry, name, version);
        if ctx.viewporter /= System.NULL_ADDRESS then
          ctx.viewporter_name := name;
        end if;

      elsif if_name = "wp_fractional_scale_manager_v1" and then
            ctx.fractional_scale_manager = System.NULL_ADDRESS
      then
        ctx.fractional_scale_manager :=
          glue_bind_fractional_scale_manager (registry, name, version);
        if ctx.fractional_scale_manager /= System.NULL_ADDRESS then
          ctx.fractional_scale_manager_name := name;
        end if;

      elsif if_name = "zxdg_decoration_manager_v1" and then
            ctx.decoration_manager = System.NULL_ADDRESS
      then
        ctx.decoration_manager :=
          glue_bind_decoration_manager (registry, name, version);
        if ctx.decoration_manager /= System.NULL_ADDRESS then
          ctx.decoration_manager_name := name;
        end if;

      elsif if_name = "wp_cursor_shape_manager_v1" and then
            ctx.cursor_shape_manager = System.NULL_ADDRESS
      then
        ctx.cursor_shape_manager :=
          glue_bind_cursor_shape_manager (registry, name, version);
        if ctx.cursor_shape_manager /= System.NULL_ADDRESS then
          ctx.cursor_shape_manager_name := name;
          if ctx.input_state /= System.NULL_ADDRESS then
            glue_input_set_cursor_shape_manager
              (ctx.input_state, ctx.cursor_shape_manager);
          end if;
        end if;

      elsif if_name = "wl_data_device_manager" and then
            ctx.data_device_manager = System.NULL_ADDRESS
      then
        ctx.data_device_manager :=
          glue_bind_data_device_manager (registry, name, version);
        if ctx.data_device_manager /= System.NULL_ADDRESS then
          ctx.data_device_manager_name := name;
          ctx.clipboard_protocol_supported := True;
          ensure_clipboard_attachment (ctx);
        end if;

      elsif if_name = "wl_seat" and then ctx.seat = System.NULL_ADDRESS then
        ctx.seat := glue_bind_seat (registry, name, version);
        if ctx.seat = System.NULL_ADDRESS then
          handle_registry_callback_failure (ctx);
        else
          ctx.input_state := glue_input_create (ctx.seat, data);
          if ctx.input_state = System.NULL_ADDRESS then
            handle_registry_callback_failure (ctx);
            glue_seat_destroy (ctx.seat);
            ctx.seat := System.NULL_ADDRESS;
          else
            ctx.seat_name := name;
            glue_input_set_cursor_shape_manager
              (ctx.input_state, ctx.cursor_shape_manager);
            ctx.clipboard_serial       := 0;
            ctx.clipboard_serial_valid := False;
            ensure_clipboard_attachment (ctx);
          end if;
        end if;
      end if;
    end;
  exception
    when others =>
      handle_registry_callback_failure (ctx);
  end registry_handle_global;

  procedure registry_handle_global_remove
    (data     : System.Address;
     registry : System.Address;
     name     : Interfaces.C.unsigned)
  with export, convention => c,
       external_name => "guiyom_wayland_on_registry_global_remove";

  procedure registry_handle_global_remove
    (data     : System.Address;
     registry : System.Address;
     name     : Interfaces.C.unsigned)
  is
    pragma unreferenced (registry);
    ctx : constant Context_Access := to_context_ptr (data);
  begin
    if ctx /= null and then
       ctx.viewporter /= System.NULL_ADDRESS and then
       name = ctx.viewporter_name
    then
      glue_viewporter_destroy (ctx.viewporter);
      ctx.viewporter      := System.NULL_ADDRESS;
      ctx.viewporter_name := 0;
    end if;

    if ctx /= null and then
       ctx.fractional_scale_manager /= System.NULL_ADDRESS and then
       name = ctx.fractional_scale_manager_name
    then
      glue_fractional_scale_manager_destroy (ctx.fractional_scale_manager);
      ctx.fractional_scale_manager      := System.NULL_ADDRESS;
      ctx.fractional_scale_manager_name := 0;
    end if;

    if ctx /= null and then
       ctx.decoration_manager /= System.NULL_ADDRESS and then
       name = ctx.decoration_manager_name
    then
      glue_decoration_manager_destroy (ctx.decoration_manager);
      ctx.decoration_manager      := System.NULL_ADDRESS;
      ctx.decoration_manager_name := 0;
    end if;

    if ctx /= null and then
       ctx.cursor_shape_manager /= System.NULL_ADDRESS and then
       name = ctx.cursor_shape_manager_name
    then
      if ctx.input_state /= System.NULL_ADDRESS then
        glue_input_set_cursor_shape_manager
          (ctx.input_state, System.NULL_ADDRESS);
      end if;
      glue_cursor_shape_manager_destroy (ctx.cursor_shape_manager);
      ctx.cursor_shape_manager      := System.NULL_ADDRESS;
      ctx.cursor_shape_manager_name := 0;
    end if;

    if ctx /= null and then
       ctx.data_device_manager /= System.NULL_ADDRESS and then
       name = ctx.data_device_manager_name
    then
      if ctx.clipboard_state /= System.NULL_ADDRESS then
        glue_clipboard_detach (ctx.clipboard_state);
      end if;
      glue_data_device_manager_destroy (ctx.data_device_manager);
      ctx.data_device_manager          := System.NULL_ADDRESS;
      ctx.data_device_manager_name     := 0;
      ctx.clipboard_protocol_supported := False;
      ctx.clipboard_serial             := 0;
      ctx.clipboard_serial_valid       := False;
      Guiyom.Display.Clipboard.publish_changed (ctx.all);
    end if;

    if ctx /= null and then ctx.seat /= System.NULL_ADDRESS and then
       name = ctx.seat_name
    then
      if ctx.clipboard_state /= System.NULL_ADDRESS then
        glue_clipboard_detach (ctx.clipboard_state);
      end if;
      if ctx.input_state /= System.NULL_ADDRESS then
        glue_input_detach (ctx.input_state);
        ctx.input_state := System.NULL_ADDRESS;
      end if;
      glue_seat_destroy (ctx.seat);
      ctx.seat                   := System.NULL_ADDRESS;
      ctx.seat_name              := 0;
      ctx.clipboard_serial       := 0;
      ctx.clipboard_serial_valid := False;
      Guiyom.Display.Clipboard.publish_changed (ctx.all);
    end if;
  exception
    when others =>
      handle_registry_callback_failure (ctx);
  end registry_handle_global_remove;

  procedure reset_native_staging (self : in out Context) is
  begin
    self.native_staging.events := (others => <>);
    for index in self.native_staging.batch'range loop
      self.native_staging.batch(index) :=
        (kind => Guiyom.Events.None, others => <>);
    end loop;
    self.native_staging.batch_head          := 1;
    self.native_staging.batch_count         := 0;
    self.native_staging.capture_after_block := False;
    self.native_staging.overflowed          := False;
    self.native_event_delivery_pending      := False;
  end reset_native_staging;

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

  procedure settle_released_buffer_holds (self : in out Context) is
    released : Boolean := False;
    procedure settle (res : Guiyom.Display.Window_Resource_Access) is
      surface : Surface_Context_Access;
    begin
      if res = null then return; end if;
      surface := to_surface_ctx (res.device_context);
      if surface = null then return; end if;
      for slot in surface.cache'range loop
        if surface.cache(slot).busy = 0 and then
           Guiyom.Display.is_valid (surface.cache(slot).hold)
        then
          Guiyom.Display.release (surface.cache(slot).hold);
          released := True;
        end if;
      end loop;
    end settle;
    res : Guiyom.Display.Window_Resource_Access;
  begin
    if self.borrowed_host.config.enabled and then
       self.borrowed_host.receipt.value.snapshot.turn_active
    then
      raise Program_Error with "Wayland: slot settlement requires outer return";
    end if;
    if not self.buffer_release_pending then return; end if;
    -- No callback can overlap this owner opportunity. Existing fixed owner
    -- arrays bound the dirty-only scan; no cursor can miss moved resources.
    for slot in self.pool'range loop
      self.pool_mutex.lock;
      res := self.pool(slot).res;
      self.pool_mutex.unlock;
      settle (res);
    end loop;
    for slot in 1 .. self.deferred_resources.count loop
      settle (self.deferred_resources.items(slot));
    end loop;
    self.buffer_release_pending := False;
    if released then signal_buffer_progress (self); end if;
  end settle_released_buffer_holds;

  procedure retire_owned_native_proxies (self : in out Context) is
    procedure retire (res : Guiyom.Display.Window_Resource_Access) is
      surface : Surface_Context_Access;
    begin
      if res = null then return; end if;
      surface := to_surface_ctx (res.device_context);
      if surface /= null then
        if surface.surface_data /= System.Null_Address then
          glue_retire_surface_proxies (surface.surface_data);
        end if;
        for slot in surface.cache'range loop
          if surface.cache(slot).wl_buffer /= System.Null_Address then
            wl_proxy_destroy (surface.cache(slot).wl_buffer);
            surface.cache(slot).wl_buffer := System.Null_Address;
          end if;
          if surface.cache(slot).pool /= System.Null_Address then
            wl_proxy_destroy (surface.cache(slot).pool);
            surface.cache(slot).pool := System.Null_Address;
          end if;
          -- Source callbacks returned and buffer proxy authority is gone.
          surface.cache(slot).busy := 0;
          if Guiyom.Display.is_valid (surface.cache(slot).hold) then
            Guiyom.Display.release (surface.cache(slot).hold);
          end if;
        end loop;
      end if;
      if res.native_handle /= System.Null_Address then
        wl_proxy_destroy (res.native_handle);
        res.native_handle := System.Null_Address;
      end if;
      -- Listener storage, Renderer, mmap/fd and raster reservations remain with
      -- this exact Resource. Common pool teardown consumes them later.
    end retire;
    res : Guiyom.Display.Window_Resource_Access;
  begin
    if self.borrowed_host.config.enabled or else
       not Boolean(self.shutdown_requested) or else not self.backend_callbacks_quiescent or else
       self.backend_task /= null
    then
      raise Program_Error with "Wayland: owned proxy retirement lacks authority";
    end if;
    if self.display = System.Null_Address then return; end if;
    -- Backend joined; this is the sole Display reclamation executor. Session
    -- WF/DR excludes concurrent shutdown. Snapshot only under the pool lock;
    -- native library calls never execute while that lock is held.
    for slot in self.pool'range loop
      self.pool_mutex.lock;
      res := self.pool(slot).res;
      self.pool_mutex.unlock;
      retire (res);
    end loop;
    for slot in 1 .. self.deferred_resources.count loop
      retire (self.deferred_resources.items(slot));
    end loop;
  end retire_owned_native_proxies;

  overriding procedure startup_backend (self : in out Context)
  is
    task_started : Boolean := False;
    status       : Clair.Status.Code;
  begin
    if self.borrowed_host.config.enabled then
      Host_Binding.startup (self);
      return;
    end if;
    if not self.is_shutdown or else
       self.display /= System.NULL_ADDRESS or else
       self.backend_task /= null
    then
      raise Program_Error with "Wayland Display: duplicate startup";
    end if;

    self.teardown_diagnostics.value.reset;
    self.is_shutdown             := False;
    self.shutdown_requested      := Guiyom.Display.Resource_Pool.Admission_Flag'(False);
    self.startup_callback_failed := False;
    self.backend_loop_failure_requested_for_test := False;
    self.backend_loop_error_seen_for_test := False;
    self.hold_command_callback_for_test := False;
    self.command_callback_held_for_test := False;
    self.surface_fault_for_test := 0;
    self.surface_pause_for_test := False;
    self.surface_observed_for_test := 0;
    self.surface_watermark_for_test := 0;
    self.surface_release_for_test := 0;
    self.surface_cleanup_refused_for_test := False;
    self.surface_refusals_for_test := False;
    reset_native_staging (self);
    self.clipboard_protocol_supported := False;
    self.clipboard_serial             := 0;
    self.clipboard_serial_valid       := False;
    self.clipboard_desired_action     := Clipboard_No_Desired_Action;
    self.clipboard_read_pending       := False;
    self.clipboard_read_request_id    :=
      Guiyom.Protocol.Clipboard.NO_REQUEST_ID;

    self.display := wl_display_connect (System.NULL_ADDRESS);
    if self.display = System.NULL_ADDRESS then
      raise Guiyom.Display.External_Failure with
        "Wayland Display: failed to connect server";
    end if;

    self.registry := wl_display_get_registry (self.display);
    if self.registry = System.NULL_ADDRESS then
      raise Guiyom.Display.External_Failure with
        "Wayland Display: failed to create registry";
    end if;

    if glue_registry_add_listener
         (self.registry, to_ctx_addr (self'unchecked_access)) /= 0
    then
      -- wl_registry_add_listener rejects invalid or duplicate listener
      -- registration; those are local ownership/contract faults, not server
      -- outages eligible for Session reconnect retry.
      raise Program_Error with "Wayland: failed to add registry listener";
    end if;

    if wl_display_roundtrip (self.display) = -1 then
      raise Guiyom.Display.External_Failure with
        "Wayland: initial registry roundtrip failed";
    end if;

    if self.startup_callback_failed then
      raise Program_Error with "Wayland: registry callback failed";
    end if;

    if self.compositor = System.NULL_ADDRESS or else
       self.shm = System.NULL_ADDRESS or else
       self.xdg_wm_base = System.NULL_ADDRESS
    then
      raise Guiyom.Display.External_Failure with
        "Wayland: compositor, wl_shm, or xdg_wm_base is unavailable";
    end if;

    status := Guiyom.Wakeup.initialize (self.shutdown_wakeup);
    if status /= Clair.Status.OK then
      raise Program_Error with "Wayland: shutdown wakeup initialization failed";
    end if;

    -- A failed allocation/activation cannot manufacture a no-task receipt.
    self.backend_callbacks_quiescent := False;
    self.backend_task := new Backend_Task (self'unchecked_access);
    self.backend_task.start;
    self.backend_task.started (task_started);
    if not task_started then
      raise Program_Error with "Wayland: backend task startup failed";
    end if;
  exception
    when others =>
      if not self.borrowed_host.config.enabled then
        begin
          self.shutdown;
        exception
          when others => null;
        end;
      end if;
      raise;
  end startup_backend;

  function signal_backend_shutdown
    (self : in out Context) return Clair.Status.Code
  is
    primary_status  : Clair.Status.Code;
    fallback_status : Clair.Status.Code;
  begin
    if self.backend_shutdown_wakeup_refused_for_test then
      return Clair.Status.INTERNAL_ERROR;
    end if;
    primary_status := Guiyom.Wakeup.signal (self.shutdown_wakeup);
    if primary_status = Clair.Status.OK then
      return Clair.Status.OK;
    end if;

    if self.channels = null or else self.channels.control_consumer = null then
      return primary_status;
    end if;

    fallback_status := Guiyom.Display_Commands.Channel.signal_checked
      (self.channels.control_consumer.all);
    if fallback_status = Clair.Status.OK then
      return Clair.Status.OK;
    end if;

    return primary_status;
  end signal_backend_shutdown;

  overriding procedure shutdown_backend (self : in out Context)
  is
    procedure free_task is new Ada.Unchecked_Deallocation
      (Backend_Task, Backend_Task_Access);

    signal_status  : Clair.Status.Code := Clair.Status.OK;
    cleanup_status : Clair.Status.Code := Clair.Status.OK;
    wakeup_status  : Clair.Status.Code := Clair.Status.OK;
    stop_accepted  : Boolean := False;
    had_owned_state : constant Boolean :=
      not self.is_shutdown or else
      self.backend_task /= null or else
      self.display /= System.NULL_ADDRESS or else
      self.registry /= System.NULL_ADDRESS or else
      self.compositor /= System.NULL_ADDRESS or else
      self.shm /= System.NULL_ADDRESS or else
      self.xdg_wm_base /= System.NULL_ADDRESS or else
      self.viewporter /= System.NULL_ADDRESS or else
      self.fractional_scale_manager /= System.NULL_ADDRESS or else
      self.decoration_manager /= System.NULL_ADDRESS or else
      self.cursor_shape_manager /= System.NULL_ADDRESS or else
      self.data_device_manager /= System.NULL_ADDRESS or else
      self.clipboard_state /= System.NULL_ADDRESS or else
      self.seat /= System.NULL_ADDRESS or else
      self.input_state /= System.NULL_ADDRESS or else
      Guiyom.Wakeup.is_initialized (self.shutdown_wakeup);
  begin
    if self.borrowed_host.config.enabled then
      Host_Binding.complete_backend_shutdown (self);
      return;
    end if;
    if not had_owned_state then
      return;
    end if;

    self.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);

    if self.backend_task /= null then
      if not self.backend_task'terminated then
        -- A task that already left Event_Loop.run may be waiting at stop. Try
        -- that rendezvous first so shutdown does not depend on any descriptor
        -- merely to discover already-quiescent backend execution.
        select
          self.backend_task.stop (cleanup_status);
          stop_accepted := True;
        else
          null;
        end select;

        if not stop_accepted then
          signal_status := signal_backend_shutdown (self);
          if signal_status /= Clair.Status.OK then
            self.teardown_diagnostics.value.record_failure (signal_status);
            publish_wayland_terminal_failure
              (self'unchecked_access, Integer(signal_status));
            raise Program_Error with
              "Wayland: unable to wake backend task for shutdown";
          end if;

          begin
            self.backend_task.stop (cleanup_status);
            stop_accepted := True;
          exception
            when Tasking_Error =>
              cleanup_status := Clair.Status.INTERNAL_ERROR;
          end;
        end if;

        if cleanup_status /= Clair.Status.OK then
          self.teardown_diagnostics.value.record_failure (cleanup_status);
          raise Program_Error with
            "Wayland: backend event-loop cleanup remained pending";
        end if;
      end if;

      -- A successful stop releases native Event_Loop ownership, but the
      -- discriminated task still has to finish before either owner is freed.
      while not self.backend_task'terminated loop
        delay 0.001;
      end loop;
      if not self.backend_callbacks_quiescent then
        raise Program_Error with
          "Wayland: terminated backend retains unknown source ownership";
      end if;
      free_task (self.backend_task);
    end if;
    if not self.backend_callbacks_quiescent then
      raise Program_Error with
        "Wayland: native source release has no quiescence receipt";
    end if;

    -- Wakeup cleanup failure is retryable and owner-local. The backend task is
    -- already joined, so continue all independent native cleanup while
    -- retaining only the failed Wakeup ownership for the next bounded shutdown
    -- attempt.
    if Guiyom.Wakeup.is_initialized (self.shutdown_wakeup) then
      wakeup_status := Guiyom.Wakeup.finalize (self.shutdown_wakeup);
      self.teardown_diagnostics.value.record_cleanup_operation (wakeup_status);
    end if;

    retire_owned_native_proxies (self);

    if self.clipboard_state /= System.NULL_ADDRESS then
      glue_clipboard_destroy_local (self.clipboard_state);
      self.clipboard_state := System.NULL_ADDRESS;
    end if;
    self.clipboard_protocol_supported := False;
    self.clipboard_serial             := 0;
    self.clipboard_serial_valid       := False;
    self.clipboard_desired_action     := Clipboard_No_Desired_Action;
    self.clipboard_read_pending       := False;
    self.clipboard_read_request_id    :=
      Guiyom.Protocol.Clipboard.NO_REQUEST_ID;

    if self.input_state /= System.NULL_ADDRESS then
      glue_input_destroy_local (self.input_state);
      self.input_state := System.NULL_ADDRESS;
    end if;

    if self.seat /= System.NULL_ADDRESS then
      wl_proxy_destroy (self.seat);
      self.seat      := System.NULL_ADDRESS;
      self.seat_name := 0;
    end if;

    if self.data_device_manager /= System.NULL_ADDRESS then
      wl_proxy_destroy (self.data_device_manager);
      self.data_device_manager      := System.NULL_ADDRESS;
      self.data_device_manager_name := 0;
    end if;

    if self.cursor_shape_manager /= System.NULL_ADDRESS then
      wl_proxy_destroy (self.cursor_shape_manager);
      self.cursor_shape_manager      := System.NULL_ADDRESS;
      self.cursor_shape_manager_name := 0;
    end if;

    if self.decoration_manager /= System.NULL_ADDRESS then
      wl_proxy_destroy (self.decoration_manager);
      self.decoration_manager      := System.NULL_ADDRESS;
      self.decoration_manager_name := 0;
    end if;

    if self.fractional_scale_manager /= System.NULL_ADDRESS then
      wl_proxy_destroy (self.fractional_scale_manager);
      self.fractional_scale_manager      := System.NULL_ADDRESS;
      self.fractional_scale_manager_name := 0;
    end if;

    if self.viewporter /= System.NULL_ADDRESS then
      wl_proxy_destroy (self.viewporter);
      self.viewporter      := System.NULL_ADDRESS;
      self.viewporter_name := 0;
    end if;

    if self.xdg_wm_base /= System.NULL_ADDRESS then
      wl_proxy_destroy (self.xdg_wm_base);
      self.xdg_wm_base := System.NULL_ADDRESS;
    end if;

    if self.shm /= System.NULL_ADDRESS then
      wl_proxy_destroy (self.shm);
      self.shm := System.NULL_ADDRESS;
    end if;

    if self.compositor /= System.NULL_ADDRESS then
      wl_proxy_destroy (self.compositor);
      self.compositor := System.NULL_ADDRESS;
    end if;

    if self.registry /= System.NULL_ADDRESS then
      wl_proxy_destroy (self.registry);
      self.registry := System.NULL_ADDRESS;
    end if;

    if self.display /= System.NULL_ADDRESS then
      wl_display_disconnect (self.display);
      self.display := System.NULL_ADDRESS;
    end if;

    reset_native_staging (self);

    if wakeup_status /= Clair.Status.OK then
      raise Program_Error with
        "Wayland: shutdown wakeup cleanup remained pending";
    end if;

  end shutdown_backend;

  overriding procedure complete_shutdown (self : in out Context) is
  begin
    self.shutdown_requested      := Guiyom.Display.Resource_Pool.Admission_Flag'(False);
    self.startup_callback_failed := False;
    self.is_shutdown             := True;
    self.teardown_diagnostics.value.mark_completed;
  end complete_shutdown;

  overriding function get_native_window_capabilities (self : Context)
     return Guiyom.Display.Native_Window_Capabilities
  is
  begin
    return
      (absolute_position_request => False,
       undecorated_creation      => False,
       non_activating_auxiliary_creation => False,
       ordinary_menu_creation => False,
       active_focus_request      => False,
       client_size_request       => False,
       size_limits               => not self.borrowed_host.config.enabled,
       resizable_control         => not self.borrowed_host.config.enabled,
       transient_relationship    => not self.borrowed_host.config.enabled);
  end get_native_window_capabilities;

  procedure resolve_size_control_for_native
    (snapshot       : Guiyom.Window_Control.Size_Control_Snapshot;
     minimum_width  : out Interfaces.C.int;
     minimum_height : out Interfaces.C.int;
     maximum_width  : out Interfaces.C.int;
     maximum_height : out Interfaces.C.int)
  is
    function to_c_extent (value : Guiyom.Extent) return Interfaces.C.int is
    begin
      if value > Guiyom.Extent(Interfaces.C.int'last) then
        raise Program_Error with
          "Guiyom.Display.Wayland: size limit exceeds xdg-shell range";
      end if;
      return Interfaces.C.int(value);
    end to_c_extent;

    procedure resolve_axis
      (limits        : Guiyom.Client_Axis_Limits;
       fixed_value   : Guiyom.Extent;
       resizable     : Boolean;
       minimum_value : out Interfaces.C.int;
       maximum_value : out Interfaces.C.int)
    is
    begin
      if not resizable then
        minimum_value := to_c_extent (fixed_value);
        maximum_value := minimum_value;
        return;
      end if;

      minimum_value := to_c_extent (limits.minimum);
      case limits.maximum.kind is
        when Guiyom.Unbounded_Client_Maximum =>
          maximum_value := 0;
        when Guiyom.Finite_Client_Maximum =>
          maximum_value := to_c_extent (limits.maximum.value);
      end case;
    end resolve_axis;

    fixed_width  : Guiyom.Extent := 0;
    fixed_height : Guiyom.Extent := 0;
  begin
    Guiyom.Protocol.Window_Control.validate (snapshot);

    if snapshot.requested_size.present then
      raise Program_Error with
        "Guiyom.Display.Wayland: exact client-size request is unsupported";
    end if;

    if not snapshot.resizable then
      if not snapshot.fixed_anchor.present then
        raise Program_Error with
          "Guiyom.Display.Wayland: fixed Window requires a size anchor";
      end if;
      fixed_width  := snapshot.fixed_anchor.value.width;
      fixed_height := snapshot.fixed_anchor.value.height;
    end if;

    resolve_axis
      (snapshot.limits.horizontal, fixed_width, snapshot.resizable,
       minimum_width, maximum_width);
    resolve_axis
      (snapshot.limits.vertical, fixed_height, snapshot.resizable,
       minimum_height, maximum_height);
  end resolve_size_control_for_native;

  overriding procedure apply_window_size_control
    (self          : in out Context;
     native_handle : System.Address;
     snapshot      :
       Guiyom.Window_Control.Size_Control_Snapshot)
  is
    minimum_width  : Interfaces.C.int;
    minimum_height : Interfaces.C.int;
    maximum_width  : Interfaces.C.int;
    maximum_height : Interfaces.C.int;
    result          : Interfaces.C.int;
  begin
    if native_handle = System.NULL_ADDRESS then
      raise Program_Error with
        "Guiyom.Display.Wayland: size limits require a native surface";
    end if;

    if self.borrowed_host.config.enabled then
      -- The immutable fixed initial extent is separate from mutable controls.
      -- A default snapshot is absence of a request, even at a newer revision;
      -- revision zero alone is never proof that its payload is default.
      Guiyom.Protocol.Window_Control.validate(snapshot);
      declare
        lease : Guiyom.Display.Resource_Lease;
        surface : Surface_Context_Access;
        view : constant Host_Release_View := self.borrowed_host.receipt.value.snapshot;
      begin
        self.acquire_resource_lease(snapshot.handle,lease);
        if not Guiyom.Display.is_valid(lease) then
          raise Program_Error with "Wayland host: size state lacks exact Resource";
        end if;
        begin
          surface := to_surface_ctx(Guiyom.Display.device_context(lease));
          if view.phase /= Host_Running or else not view.turn_active or else
             view.retirement_turn or else not view.operation_borrowed or else
             Boolean(self.shutdown_requested) or else
             not Guiyom.Display.native_admission_open(lease) or else
             Guiyom.Display.creation_state(lease) /= Guiyom.Display.Creation_Completed or else
             not Guiyom.Display.supports_resource_creation
               (self,lease,(role=>Guiyom.Non_Activating_Auxiliary_Window)) or else
             not lease.res.prepared_fixed_configuration or else
             surface = null or else not surface.content_enabled or else
             surface.origin /= Host_Selected or else
             native_handle /= Guiyom.Display.native_handle(lease) or else
             surface.host_native /= Native_Pending or else
             surface.target_return = null or else surface.target_return.kind /= Host_Content or else
             surface.content_initial_size.width = 0 or else surface.content_initial_size.height = 0 or else
             surface.logical_width /= Integer(surface.content_initial_size.width) or else
             surface.logical_height /= Integer(surface.content_initial_size.height) or else
             Guiyom.Display.native_width(lease) /= surface.logical_width or else
             Guiyom.Display.native_height(lease) /= surface.logical_height or else
             surface.preferred_scale /= Guiyom.UNIT_SCALE
          then
            raise Program_Error with "Wayland host: size state lacks fixed content qualification";
          end if;
          if snapshot.requested_size.present or else
             snapshot.limits /= Guiyom.DEFAULT_CLIENT_SIZE_LIMITS or else
             not snapshot.resizable or else snapshot.fixed_anchor.present
          then
            raise Program_Error with "Wayland host: mutable size control is unsupported";
          end if;
        exception
          when others => Guiyom.Display.release(lease); raise;
        end;
        Guiyom.Display.release(lease);
      end;
      return; -- No xdg request and no mutation of client-owned fixed geometry.
    end if;

    resolve_size_control_for_native
      (snapshot, minimum_width, minimum_height,
       maximum_width, maximum_height);

    result := glue_surface_apply_size_limits
      (native_handle, minimum_width, minimum_height,
       maximum_width, maximum_height,
       (if snapshot.resizable then 1 else 0));
    if result /= 0 then
      raise Program_Error with
        "Guiyom.Display.Wayland: failed to apply xdg-shell size limits";
    end if;
  end apply_window_size_control;

  type Native_Disposal_Mode is
    (Live_Protocol, Terminal_Local_Proxy, Owned_Disconnected);


  function native_disposal_for
    (self : Context; role_data : System.Address) return Native_Disposal_Mode
  is
    view : Host_Release_View;
  begin
    if not self.borrowed_host.config.enabled then
      if self.display = System.Null_Address then return Owned_Disconnected; end if;
      if Boolean(self.shutdown_requested) or else wl_display_get_error (self.display) /= 0 then
        raise Program_Error with
          "Wayland: stopped native owner awaits quiescent proxy retirement";
      end if;
      return Live_Protocol;
    end if;
    view := self.borrowed_host.receipt.value.snapshot;
    if view.phase /= Host_Returned_Stop or else not view.turn_active or else
       not view.retirement_turn or else self.display = System.Null_Address
    then
      raise Program_Error with
        "Wayland host: native disposal requires returned retirement authority";
    end if;
    -- No borrowed Window/xdg role is admitted by the present private slice.
    if role_data /= System.Null_Address then
      raise Program_Error with "Wayland host: borrowed xdg disposal is unsupported";
    end if;
    if view.terminal_disposal then return Terminal_Local_Proxy; end if;
    if wl_display_get_error (self.display) /= 0 then
      raise Program_Error with
        "Wayland host: dead connection awaits terminal disposal receipt";
    end if;
    return Live_Protocol;
  end native_disposal_for;

  function native_disposal_for
    (self : Context; surface : Surface_Context) return Native_Disposal_Mode
  is
    view : Host_Release_View;
  begin
    if not self.borrowed_host.config.enabled or else
       surface.origin /= Host_Selected or else not surface.content_enabled
    then
      return native_disposal_for(self, surface.surface_data);
    end if;
    view := self.borrowed_host.receipt.value.snapshot;
    if not view.turn_active or else not view.operation_borrowed or else
       self.display = System.Null_Address or else
       (if view.phase = Host_Running then view.retirement_turn
        else view.phase /= Host_Returned_Stop or else not view.retirement_turn)
    then
      raise Program_Error with "Wayland host: content disposal lacks exact executor authority";
    end if;
    if view.terminal_disposal then
      if view.phase /= Host_Returned_Stop or else not view.retirement_turn then
        raise Program_Error with "Wayland host: terminal content disposal lacks returned stop";
      end if;
      return Terminal_Local_Proxy;
    end if;
    if wl_display_get_error(self.display) /= 0 then
      raise Program_Error with "Wayland host: content disposal awaits terminal receipt";
    end if;
    return Live_Protocol;
  end native_disposal_for;

  procedure prepare_host_content_buffer_retirement
    (self : in out Context; res : Guiyom.Display.Window_Resource_Access)
  is
    surface : Surface_Context_Access;
    view : Host_Release_View;
    disposal : Native_Disposal_Mode;
    published : Boolean;
  begin
    -- Caller owns the existing serialized active/deferred Resource traversal.
    -- No pool lock is held over protocol operations or lease settlement.
    if res = null then
      raise Program_Error with "Wayland host: missing content retirement Resource";
    end if;
    surface := to_surface_ctx(res.device_context);
    if not self.borrowed_host.config.enabled or else surface = null or else
       surface.origin /= Host_Selected or else not surface.content_enabled or else
       not Boolean(surface.admission_closed)
    then
      raise Program_Error with "Wayland host: content retirement lacks exact closed owner";
    end if;
    view := self.borrowed_host.receipt.value.snapshot;
    if not view.turn_active or else not view.operation_borrowed or else
       (if view.phase = Host_Running then view.retirement_turn
        else view.phase /= Host_Returned_Stop or else not view.retirement_turn)
    then
      raise Program_Error with "Wayland host: content retirement lacks admitted operation";
    end if;
    if self.display = System.Null_Address then
      raise Program_Error with "Wayland host: content retirement lost borrowed display";
    end if;
    if not view.terminal_disposal and then wl_display_get_error(self.display) /= 0 then
      return; -- Known retained; connection error does not settle callbacks.
    end if;
    disposal := native_disposal_for(self, surface.all);
    if disposal = Terminal_Local_Proxy then
      for slot in surface.cache'range loop
        if surface.cache(slot).wl_buffer /= System.Null_Address then
          wl_proxy_destroy(surface.cache(slot).wl_buffer);
          surface.cache(slot).wl_buffer := System.Null_Address;
        end if;
        surface.cache(slot).busy := 0;
        if Guiyom.Display.is_valid(surface.cache(slot).hold) then
          Guiyom.Display.release(surface.cache(slot).hold);
        end if;
      end loop;
      surface.retirement_detached := True;
      complete_unmap(surface.all);
      return;
    end if;
    published := surface.content_mapped;
    for slot of surface.cache loop
      published := published or else slot.busy /= 0 or else
        Guiyom.Display.is_valid(slot.hold);
    end loop;
    if published and then not surface.retirement_detached then
      if res.native_handle = System.Null_Address then
        raise Program_Error with "Wayland host: content lost surface before detach";
      end if;
      wl_surface_attach(res.native_handle, System.Null_Address, 0, 0);
      if self.buffer_retirement_failed_for_test then
        raise Program_Error with "Wayland: injected failure after retirement attach";
      end if;
      wl_surface_commit(res.native_handle);
      surface.retirement_detached := True;
      complete_unmap(surface.all);
    end if;
  exception
    when others =>
      -- Ambiguous cleanup is terminal, never retried merely on a new Turn.
      self.borrowed_host.receipt.value.uncertain;
      self.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
      raise;
  end prepare_host_content_buffer_retirement;

  procedure prepare_buffer_retirement (self : in out Context) is
    terminal : Boolean := False;
    include_active : Boolean := False;
    view : Host_Release_View;
    procedure retire (res : Guiyom.Display.Window_Resource_Access) is
      surface : Surface_Context_Access;
      disposal : Native_Disposal_Mode;
      published : Boolean := False;
    begin
      if res = null then return; end if;
      surface := to_surface_ctx (res.device_context);
      if surface = null then return; end if;
      if self.borrowed_host.config.enabled and then surface.origin=Host_Selected then
        if surface.content_enabled then
          prepare_host_content_buffer_retirement(self, res);
          return;
        end if;
        -- Exact prepared no-role/role-only targets have their own native
        -- consumption barrier and admit no buffers. Do not infer xdg authority
        -- from their retained common listener allocation.
        for slot of surface.cache loop
          if slot.initialized or else slot.wl_buffer/=System.Null_Address or else
             Guiyom.Display.is_valid(slot.hold)
          then
            raise Program_Error with "Wayland host: prepared target has unsupported buffers";
          end if;
        end loop;
        return;
      end if;
      disposal := native_disposal_for (self, surface.all);
      published := surface.content_mapped;
      for slot in surface.cache'range loop
        published := published or else Guiyom.Display.is_valid(surface.cache(slot).hold);
      end loop;
      if terminal then
        if disposal /= Terminal_Local_Proxy then
          raise Program_Error with "Wayland: terminal slot disposal mismatch";
        end if;
        for slot in surface.cache'range loop
          if surface.cache(slot).wl_buffer /= System.Null_Address then
            wl_proxy_destroy (surface.cache(slot).wl_buffer);
            surface.cache(slot).wl_buffer := System.Null_Address;
          end if;
          surface.cache(slot).busy := 0;
          if Guiyom.Display.is_valid (surface.cache(slot).hold) then
            Guiyom.Display.release (surface.cache(slot).hold);
          end if;
        end loop;
      elsif published and then not surface.retirement_detached and then
            res.native_handle /= System.Null_Address
      then
        -- Cleanup commit BEFORE waiting for slot leases. Content stays closed.
        wl_surface_attach (res.native_handle, System.Null_Address, 0, 0);
        if self.buffer_retirement_failed_for_test then
          raise Program_Error with "Wayland: injected failure after retirement attach";
        end if;
        wl_surface_commit (res.native_handle);
        surface.retirement_detached := True;
        complete_unmap (surface.all);
      end if;
    end retire;
    res : Guiyom.Display.Window_Resource_Access;
  begin
    if self.borrowed_host.config.enabled then
      view := self.borrowed_host.receipt.value.snapshot;
      if not Boolean(self.shutdown_requested) or else not view.turn_active or else
         view.phase /= Host_Returned_Stop or else not view.retirement_turn
      then
        raise Program_Error with "Wayland: slot retirement lacks exact Turn";
      end if;
      terminal := view.terminal_disposal;
      include_active := Boolean(self.shutdown_requested);
    elsif Boolean(self.shutdown_requested) then
      raise Program_Error with "Wayland: stopped owned slots require joined proxy phase";
    end if;
    if not terminal and then
       (self.display = System.Null_Address or else wl_display_get_error(self.display) /= 0)
    then
      return; -- Retention, not terminal lifetime proof.
    end if;
    if include_active then
      for slot in self.pool'range loop
        self.pool_mutex.lock;
        res := self.pool(slot).res;
        self.pool_mutex.unlock;
        retire (res);
      end loop;
    end if;
    for slot in 1 .. self.deferred_resources.count loop
      retire (self.deferred_resources.items(slot));
    end loop;
  end prepare_buffer_retirement;



  procedure rollback_failed_native_creation
    (self : in out Context; lease : Guiyom.Display.Resource_Lease)
  is
    surface : constant Surface_Context_Access :=
      to_surface_ctx (Guiyom.Display.device_context (lease));
    cleanup_started : Boolean := False;
  begin
    -- Check every native admission precondition before even Renderer disposal.
    declare
      disposal : constant Native_Disposal_Mode := native_disposal_for
        (self, (if surface = null then System.Null_Address else surface.surface_data));
      pragma Unreferenced (disposal);
    begin
      null;
    end;
    if self.surface_cleanup_refused_for_test then
      self.surface_cleanup_refused_for_test := False;
      raise Program_Error with "Wayland: injected pre-effect surface cleanup refusal";
    end if;
    cleanup_started := True;
    Guiyom.Display.free_renderer (lease);
    self.destroy_native_window
      (Guiyom.Display.native_handle (lease), Guiyom.Display.device_context (lease));
    if Guiyom.Display.creation_state(lease) = Guiyom.Display.Creation_Completed then
      self.invalidate_creation_incarnation(lease);
    end if;
    Guiyom.Display.clear_native_resource (lease);
  exception
    when others =>
      if cleanup_started and then self.borrowed_host.config.enabled then
        self.borrowed_host.receipt.value.uncertain;
        self.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
      end if;
      -- Keep the exact surviving native/context owner. The caller retains and
      -- reraises its primary occurrence; secondary diagnostics cannot replace it.
      begin
        Clair.Log.error ("Wayland: failed creation cleanup retained native ownership",
          destinations => (if self.surface_observed_for_test=1 then
            Clair.Log.Standard_Error else Clair.Log.Native));
      exception
        when others => null;
      end;
  end rollback_failed_native_creation;

  function create_host_content_window
    (self : in out Context;
     attempt : Guiyom.Display.Native_Creation_Attempt;
     initial_client_size : Guiyom.Size;
     policy : Guiyom.Window_Creation_Policy)
    return Guiyom.Display.Native_Creation_Outcome
  is
    function initialize_host_geometry
      (state : System.Address; width, height : Interfaces.C.int)
      return Interfaces.C.int with Import, Convention => C,
      External_Name => "guiyom_wayland_initialize_host_geometry";
    lease : Guiyom.Display.Resource_Lease;
    view : constant Host_Release_View := self.borrowed_host.receipt.value.snapshot;
    surface : Surface_Context_Access;
    qualification : Host_Target_Qualification;
    role_result : Host_Binding.Role_Realization_Result;
    sequence : Guiyom.Protocol.Window_Control.Surface_Observation_Sequence;
    observation : Guiyom.Events.Event;
    outcome : Guiyom.Display.Native_Creation_Outcome := Guiyom.Display.Creation_Complete;
    use type Host_Binding.Role_Realization_Result;
  begin
    -- A missing/stale handle is only an expected result under the existing
    -- host operation authority. Reject direct calls outside that executor
    -- before examining request freshness or native acquisition.
    if not view.turn_active or else not view.operation_borrowed or else
       view.retirement_turn
    then
      raise Program_Error with "Wayland host: content creation lacks admitted operation";
    end if;
    if view.phase /= Host_Running or else Boolean(self.shutdown_requested) then
      return Guiyom.Display.Creation_Stale;
    end if;
    self.acquire_resource_lease(attempt.handle,lease);
    if not Guiyom.Display.is_valid(lease) then
      return Guiyom.Display.Creation_Stale;
    end if;
    begin
      surface := to_surface_ctx(Guiyom.Display.device_context(lease));
      if surface = null or else not surface.content_enabled or else
         surface.origin /= Host_Selected or else surface.target_return = null or else
         surface.target_return.kind /= Host_Content or else
         not Guiyom.Display.supports_resource_creation(self,lease,policy) or else
         initial_client_size /= surface.content_initial_size or else
         policy.role /= Guiyom.Non_Activating_Auxiliary_Window or else
         attempt.source_generation /= self.anchor_source_generation or else
         attempt.serial = 0 or else attempt.serial /= lease.res.creation_attempt or else
         Guiyom.Display.creation_state(lease) /= Guiyom.Display.Creation_Executing
      then
        raise Program_Error with "Wayland host: native creation lacks exact content preparation";
      end if;
      qualification := Host_Binding.qualify_content_target(self'unchecked_access,lease);
      if qualification /= Current then
        Host_Binding.close_content_target(self'unchecked_access,lease.res);
        outcome := (if qualification=Stale then Guiyom.Display.Creation_Stale
                    else Guiyom.Display.Creation_Unsupported);
      else
        -- host_work owns the one operation borrow. This child helper never
        -- acquires another borrow and freshly qualifies before role marshal.
        Host_Binding.realize_content_role(self'unchecked_access,lease,role_result);
        if role_result /= Host_Binding.Ready then
          outcome := (if role_result=Host_Binding.Unavailable then Guiyom.Display.Creation_Stale
                      else Guiyom.Display.Creation_Unsupported);
        else
          if initialize_host_geometry(surface.surface_data,
               Interfaces.C.int(initial_client_size.width),
               Interfaces.C.int(initial_client_size.height)) /= 0
          then
            raise Program_Error with "Wayland host: invalid initial common geometry";
          end if;
          surface.logical_width := Integer(initial_client_size.width);
          surface.logical_height := Integer(initial_client_size.height);
          surface.preferred_scale := Guiyom.UNIT_SCALE;
          surface.decoration_mode := Decoration_Host_None;
          surface.mapping_state := Surface_Configured;
          Guiyom.Display.create_renderer(lease,surface.logical_width,surface.logical_height);
          Guiyom.Display.set_native_size(lease,surface.logical_width,surface.logical_height);

          qualification := Host_Binding.qualify_content_target(self'unchecked_access,lease);
          if qualification /= Current then
            Host_Binding.close_content_target(self'unchecked_access,lease.res);
            outcome := (if qualification=Stale then Guiyom.Display.Creation_Stale
                        else Guiyom.Display.Creation_Unsupported);
          else
          -- Client-owned fixed geometry is native evidence for this explicitly
          -- qualified role. It is not an xdg configure or a mutable resize API.
          self.issue_surface_observation(attempt.handle,Guiyom.UNIT_SCALE,sequence);
          if sequence = 0 then
            raise Program_Error with "Wayland host: initial observation lost exact Resource";
          end if;
          observation :=
            (kind => Guiyom.Events.Window_Resize,
             source => Guiyom.Events.Native_Input,
             window_id => attempt.handle,
             resize => (observation =>
               (source_generation => 0, rejected_show_revision => 0,
                sequence => sequence,
                display_scale_numerator => 1, display_scale_denominator => 1,
                text_scale_factor_numerator => 1, text_scale_factor_denominator => 1,
                logical_extent_available => True,
                logical_width => Interfaces.Integer_64(surface.logical_width),
                logical_height => Interfaces.Integer_64(surface.logical_height),
                physical_extent_available => True,
                physical_width => Interfaces.Integer_64(surface.logical_width),
                physical_height => Interfaces.Integer_64(surface.logical_height),
                presentation_available => True,
                applied_size_control_revision => 0)),
             others => <>);
          self.qualify_surface_observation(attempt.handle,observation.resize.observation);
          self.defer_window_event(attempt.handle,observation);
          -- One executor owns this interval: no callback/dispatch occurs between
          -- role qualification and local geometry/Renderer/observation publication.
          -- Complete commits Realized first; the existing resource slots deliver
          -- its durable Resize afterward, including capacity/wakeup failure.
          if Guiyom.Display.complete_window_creation(self,attempt) /=
             Guiyom.Display.Completion_Committed
          then
            raise Program_Error with "Wayland host: exact content completion was rejected";
          end if;
          end if;
        end if;
      end if;
    exception
      when others =>
        -- Do not apply owned xdg rollback to host receipts. Partial native work
        -- survives in its existing Resource; ordered role/common return owns it.
        -- Completed is historical even if later notification throws.
        if Guiyom.Display.creation_state(lease) /= Guiyom.Display.Creation_Completed then
          begin
            Host_Binding.close_content_target(self'unchecked_access,lease.res);
          exception
            when others =>
              self.borrowed_host.receipt.value.uncertain;
              self.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
          end;
        end if;
        Guiyom.Display.release(lease);
        raise;
    end;
    Guiyom.Display.release(lease);
    return outcome;
  end create_host_content_window;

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
    width         : constant Integer := Integer(initial_client_size.width);
    height        : constant Integer := Integer(initial_client_size.height);
    lease         : Guiyom.Display.Resource_Lease;
    native_handle : System.Address := System.NULL_ADDRESS;
    s_ctx         : Surface_Context_Access := null;
    fault : Interfaces.C.int := 0;
    pause : Boolean := False;

    procedure check_setup (status : Interfaces.C.int; stage : String) is
    begin
      case status is
        when 0 => null;
        when 1 =>
          raise Program_Error with "Wayland: invalid native surface " & stage & " state";
        when 2 =>
          raise External_Failure with "Wayland: native surface " & stage &
            " setup failed at stage" & Interfaces.C.int'Image(fault);
        when others =>
          raise Program_Error with "Wayland: invalid native surface helper result";
      end case;
    end check_setup;

    procedure pause_failed_construction (stage : Interfaces.C.int) is
      function executor_watermark (display : System.Address)
        return Interfaces.Unsigned_32
      with Import, Convention => C,
        External_Name => "guiyom_wayland_surface_watermark_for_test";
      procedure isolated_test_exit (code : Interfaces.C.int)
      with Import, Convention => C, External_Name => "_Exit", No_Return;
      procedure fail_observation is
      begin
        self.surface_observed_for_test := -1;
        -- Only an explicitly armed isolated probe enters this path. Never
        -- unwind a live task or turn an observation timeout into safe cleanup.
        begin
          Clair.Log.error("Wayland: FAIL isolated surface pause/flush observation",
            destinations => Clair.Log.Standard_Error);
        exception
          when others => null;
        end;
        isolated_test_exit(87);
      end fail_observation;
    begin
      if not pause then return; end if;
      -- The actual executor remains the sole client writer/dispatcher.
      self.surface_watermark_for_test := executor_watermark(self.display);
      if self.surface_watermark_for_test = 0 then fail_observation; end if;
      self.surface_observed_for_test := stage;
      for attempt in 1 .. 5_000 loop
        if self.surface_release_for_test >= stage then return; end if;
        delay 0.001;
      end loop;
      fail_observation;
    end pause_failed_construction;
  begin
    if self.borrowed_host.config.enabled then
      return create_host_content_window(self,attempt,initial_client_size,policy);
    end if;
    if not Guiyom.Display.supports_creation_policy
      (self.get_native_window_capabilities, policy)
    then
      raise Program_Error with
        "Guiyom.Display: unsupported Window creation policy reached backend";
    end if;

    fault := self.surface_fault_for_test;
    pause := self.surface_pause_for_test;
    self.surface_fault_for_test := 0;
    self.surface_pause_for_test := False;

    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "Guiyom.Display.Wayland: create_window requires a valid handle";
    end if;

    begin
      if self.is_shutdown or else
         self.compositor = System.NULL_ADDRESS or else
         self.xdg_wm_base = System.NULL_ADDRESS
      then
        raise Program_Error with
          "Guiyom.Display.Wayland: create_window requires an active backend";
      end if;

      native_handle := wl_compositor_create_surface (self.compositor);
      if native_handle = System.NULL_ADDRESS then
        raise Program_Error with "Wayland: wl_surface creation failed";
      end if;
      Guiyom.Display.set_native_handle (lease, native_handle);

      s_ctx := new Surface_Context;
      s_ctx.logical_width  := width;
      s_ctx.logical_height := height;
      s_ctx.preferred_scale := Guiyom.UNIT_SCALE;
      Guiyom.Display.set_device_context (lease, to_addr (s_ctx));

      Guiyom.Display.create_renderer (lease, width, height);
      Guiyom.Display.set_native_size (lease, width, height);

      declare
        c_title : Interfaces.C.Strings.chars_ptr :=
          Interfaces.C.Strings.new_string (title);
      begin
        begin
          s_ctx.decoration_mode :=
            (if self.decoration_manager = System.NULL_ADDRESS then
               Decoration_Client_Side
             else
               Decoration_Unknown);
          -- The returned inert pointer is published before every fallible
          -- listener/role acquisition. Helpers retain partial fields on error.
          s_ctx.surface_data := glue_allocate_surface_state
            ((if fault=1 then 1 else 0));
          if s_ctx.surface_data = System.Null_Address then
            raise Storage_Error with "Wayland: native surface state allocation failed";
          end if;
          if fault=22 then
            -- Inert storage cannot select a role or commit before common setup.
            raise External_Failure with "Wayland: inert surface order refusal probe";
          end if;
          check_setup
            (glue_initialize_common_surface
               (s_ctx.surface_data, self.compositor, native_handle,
                self.viewporter, self.fractional_scale_manager,
                to_ctx_addr(self'unchecked_access), Interfaces.Unsigned_64(handle), fault),
             "common");
          check_setup
            (glue_initialize_xdg_role
               (s_ctx.surface_data, self.xdg_wm_base, self.decoration_manager, c_title, fault),
             "xdg");
          if fault=19 then
            raise External_Failure with "Wayland: native surface precommit failure";
          end if;
          check_setup(glue_commit_initial_xdg(s_ctx.surface_data), "initial commit");
          if fault=20 then
            raise External_Failure with "Wayland: native surface postcommit failure";
          end if;
          if fault=21 then
            if glue_initialize_common_surface
                 (s_ctx.surface_data, self.compositor, native_handle,
                  self.viewporter, self.fractional_scale_manager,
                  to_ctx_addr(self'unchecked_access), Interfaces.Unsigned_64(handle), 0) /= 1 or else
               glue_initialize_xdg_role
                 (s_ctx.surface_data, self.xdg_wm_base, self.decoration_manager, c_title, 0) /= 1 or else
               glue_commit_initial_xdg(s_ctx.surface_data) /= 1
            then
              raise Program_Error with "Wayland: duplicate surface stage was accepted";
            end if;
            raise External_Failure with "Wayland: duplicate surface stages refused";
          end if;
          Interfaces.C.Strings.free (c_title);
        exception
          when others =>
            Interfaces.C.Strings.free (c_title);
            raise;
        end;
      end;

      if s_ctx.decoration_mode /= Decoration_Unknown then
        apply_surface_decoration_geometry (s_ctx);
      end if;
      s_ctx.mapping_state := Surface_Configure_Pending;

      if Guiyom.Display.complete_window_creation(self, attempt) /=
         Guiyom.Display.Completion_Committed
      then
        raise Program_Error with "Display: exact native completion was rejected";
      end if;
    exception
      when others =>
        -- A notification failure after completion does not revoke native
        -- ownership or authorize a fresh creation attempt. Existing Display
        -- teardown settles the committed Surface/Renderer and retained event.
        if Guiyom.Display.is_valid (lease) and then
           Guiyom.Display.creation_state (lease) /= Guiyom.Display.Creation_Completed
        then
          if pause then
            self.surface_refusals_for_test := s_ctx /= null;
            if s_ctx /= null and then s_ctx.surface_data /= System.Null_Address then
              self.surface_refusals_for_test :=
                (fault=22 or else glue_initialize_common_surface
                  (s_ctx.surface_data, self.compositor, native_handle,
                   self.viewporter, self.fractional_scale_manager,
                   to_ctx_addr(self'unchecked_access), Interfaces.Unsigned_64(handle), 0)=1)
                and then glue_initialize_xdg_role
                  (s_ctx.surface_data, self.xdg_wm_base, self.decoration_manager,
                   Interfaces.C.Strings.Null_Ptr, 0)=1
                and then (fault=19 or else glue_commit_initial_xdg(s_ctx.surface_data)=1);
            end if;
          end if;
          pause_failed_construction(1);
          rollback_failed_native_creation (self, lease);
          pause_failed_construction(2);
        end if;
        Guiyom.Display.release (lease);
        raise;
    end;

    Guiyom.Display.release (lease);
    return Guiyom.Display.Creation_Complete;
  end create_window;

  overriding procedure apply_native_transient_for
    (self : in out Context;
     target, transient_for : Guiyom.Display.Resource_Lease)
  is
    child : constant Surface_Context_Access :=
      to_surface_ctx (Guiyom.Display.device_context (target));
    parent : Surface_Context_Access := null;
  begin
    if self.display = System.NULL_ADDRESS then
      if Guiyom.Display.is_valid(transient_for) then
        raise Program_Error with "Wayland transient install requires a live connection";
      end if;
      -- Proxy abandonment after disconnect must not marshal another request.
      return;
    end if;
    if child = null or else glue_xdg_role_ready(child.surface_data) /= 1 then
      raise Program_Error with "Transient child has no Wayland toplevel";
    end if;
    if Guiyom.Display.is_valid (transient_for) then
      parent := to_surface_ctx (Guiyom.Display.device_context (transient_for));
      if parent = null or else glue_xdg_role_ready(parent.surface_data) /= 1 then
        raise Program_Error with "Transient target has no Wayland toplevel";
      end if;
    end if;
    if glue_set_toplevel_parent
      (child.surface_data,
       (if parent = null then System.NULL_ADDRESS else parent.surface_data)) /= 0
    then
      raise Program_Error with "Wayland: invalid xdg transient role state";
    end if;
  end apply_native_transient_for;

  overriding procedure show_window
    (self            : in out Context;
     handle          : Guiyom.Window_Handle;
     is_modal        : Boolean := False;
     parent_handle   : Guiyom.Window_Handle
                     := Guiyom.NULL_WINDOW_HANDLE;
     activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
     input_revision : Guiyom.Window_Control.Control_Revision := 0)
  is
    child_lease  : Guiyom.Display.Resource_Lease;
    child_ctx    : Surface_Context_Access;
    native       : System.Address := System.NULL_ADDRESS;
    redraw       : Boolean := False;
  begin
    if not self.borrowed_host.config.enabled and then
       Guiyom.Window_Control.Control_Revision'Pos(input_revision) /= 0 then
      raise Program_Error with "backend does not support anchored input admission";
    end if;
    if not self.borrowed_host.config.enabled then
      self.prepare_transient_for (handle, parent_handle);
    end if;
    self.acquire_resource_lease (handle, child_lease);
    if not Guiyom.Display.is_valid (child_lease) then
      return;
    end if;

    begin
      child_ctx := to_surface_ctx
        (Guiyom.Display.device_context (child_lease));
      native := Guiyom.Display.native_handle (child_lease);
      if child_ctx = null or else
         child_ctx.surface_data = System.NULL_ADDRESS or else
         native = System.NULL_ADDRESS
      then
        Guiyom.Display.release (child_lease);
        return;
      end if;

      if self.borrowed_host.config.enabled then
        if not child_ctx.content_enabled then
          raise Program_Error with "Wayland host: Show lacks content qualification";
        end if;
        if is_modal or else parent_handle /= Guiyom.NULL_WINDOW_HANDLE or else
           activation_mode /= Guiyom.No_Activate or else input_revision = 0
        then
          raise Program_Error with "Wayland host: unsupported content Show policy";
        end if;
        if Boolean(child_ctx.admission_closed) then
          Guiyom.Display.release(child_lease);
          return;
        end if;
        if child_ctx.host_input_revision /= 0 and then
           input_revision /= child_ctx.host_input_revision
        then
          if input_revision > child_ctx.host_input_revision then
            Host_Binding.close_content_target(self'Unchecked_Access,child_lease.res);
          end if;
          Guiyom.Display.release(child_lease);
          return;
        end if;
        if child_ctx.mapping_state /= Surface_Configured or else
           child_ctx.decoration_mode /= Decoration_Host_None or else
           child_ctx.target_return = null or else
           child_ctx.target_return.role_assignment.result /= Role_Acquired
        then
          raise Program_Error with "Wayland host: Show lacks complete content construction";
        end if;
        if Host_Binding.qualify_content_target(self'Unchecked_Access,child_lease) /= Current then
          Host_Binding.close_content_target(self'Unchecked_Access,child_lease.res);
          Guiyom.Display.release(child_lease);
          return;
        end if;
        -- The first actually admitted Show fixes native input chronology.
        -- Initial strict-readiness rejection never enters this branch.
        child_ctx.host_input_revision := input_revision;
        child_ctx.visible_requested := True;
        redraw := True;
      else
      if glue_xdg_role_ready(child_ctx.surface_data) /= 1 then
        raise Program_Error with "Wayland: Show requires complete xdg setup";
      end if;

      child_ctx.visible_requested := True;
      case child_ctx.mapping_state is
        when Surface_Configured =>
          redraw := child_ctx.decoration_mode /= Decoration_Unknown;
        when Surface_Unmapped =>
          if self.display /= System.NULL_ADDRESS and then
             not Boolean(self.shutdown_requested)
          then
            -- A previously unmapped xdg_surface repeats the initial null-buffer
            -- commit/configure handshake before content can be mapped again.
            wl_surface_commit (native);
            child_ctx.mapping_state := Surface_Configure_Pending;
          end if;
        when Surface_Configure_Pending =>
          null;
      end case;
      end if;

      Guiyom.Display.release (child_lease);
    exception
      when others =>
        if Guiyom.Display.is_valid(child_lease) then
          Guiyom.Display.release (child_lease);
        end if;
        raise;
    end;

    if redraw then
      self.request_window_redraw (handle);
    end if;
  end show_window;

  overriding procedure restack_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle) is
  begin
    pragma unreferenced (self, handle);
    -- xdg-shell deliberately leaves ordinary toplevel stacking to compositor
    -- policy. Do not emulate restack by requesting activation or focus.
    null;
  end restack_window;

  procedure complete_content_mapping
    (self : in out Guiyom.Display.Context'class;
     surface : in out Surface_Context;
     lease : Guiyom.Display.Resource_Lease) is
  begin
    if not surface.content_mapped then
      if not surface.content_enabled then self.restore_transient_dependents(lease); end if;
      surface.content_mapped := True;
    end if;
  end complete_content_mapping;

  procedure complete_unmap (surface : in out Surface_Context) is
  begin
    surface.mapping_state := Surface_Unmapped;
    surface.content_mapped := False;
  end complete_unmap;

  overriding procedure hide_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  is
    lease       : Guiyom.Display.Resource_Lease;
    native      : System.Address;
    surface     : Surface_Context_Access;
    was_visible : Boolean := False;
  begin
    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      return;
    end if;

    begin
      native  := Guiyom.Display.native_handle (lease);
      surface := to_surface_ctx (Guiyom.Display.device_context (lease));
      if surface /= null and then surface.content_enabled then
        if surface.host_input_revision /= 0 then
          Host_Binding.close_content_target(self'Unchecked_Access,lease.res);
        else
          -- Hidden construction and recovery before first Show do not revoke.
          surface.visible_requested := False;
        end if;
        Guiyom.Display.release(lease);
        return;
      end if;
      if surface /= null then
        was_visible := surface.visible_requested;
        surface.visible_requested := False;
      end if;

      if surface /= null and then was_visible and then
         surface.mapping_state = Surface_Configured and then
         native /= System.NULL_ADDRESS and then
         self.display /= System.NULL_ADDRESS and then
         not Boolean(self.shutdown_requested)
      then
        wl_surface_attach (native, System.NULL_ADDRESS, 0, 0);
        wl_surface_commit (native);
        complete_unmap(surface.all);
      end if;
    exception
      when others =>
        Guiyom.Display.release (lease);
        raise;
    end;
    Guiyom.Display.release (lease);
  end hide_window;

  overriding procedure request_active_focus
    (self      : in out Context;
     handle    : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0)
  is
    pragma unreferenced (self, handle, timestamp);
  begin
    raise Program_Error with
      "Guiyom.Display.Wayland: active-focus request is unsupported";
  end request_active_focus;

  function try_set_shm_cache_reservation
    (self   : in out Context;
     amount : Guiyom.Raster_Allocation_Byte_Count;
     token  : in out Guiyom.Raster_Allocation.Reservation) return Boolean
  is
    waiter  : aliased Guiyom.Raster_Allocation.Waiter;
    result  : Guiyom.Raster_Allocation.Reservation_Attempt_Result;
    current : Guiyom.Raster_Allocation_Byte_Count := 0;
  begin
    if not self.raster_budget_bound or else self.raster_budget = null then
      raise Program_Error with
        "Wayland: raster budget must bind before SHM allocation";
    end if;

    if Guiyom.Raster_Allocation.is_active (token) then
      current := Guiyom.Raster_Allocation.reserved_bytes (token);
      if amount = current then
        return True;
      elsif amount = 0 then
        Guiyom.Raster_Allocation.release (token);
        return True;
      end if;

      result := Guiyom.Raster_Allocation.try_resize
        (token, amount, waiter'unchecked_access);
    else
      if amount = 0 then
        return True;
      end if;

      result := Guiyom.Raster_Allocation.try_reserve
        (self.raster_budget, amount, token, waiter'unchecked_access);
    end if;

    case result is
      when Guiyom.Raster_Allocation.Reservation_Acquired =>
        return True;

      when Guiyom.Raster_Allocation.Reservation_Waiting =>
        -- Display backend progress owns native input/command processing, so it
        -- cannot sleep on the Session renderer capacity channel. Withdraw the
        -- exact queue entry synchronously and fail this native allocation.
        Guiyom.Raster_Allocation.abandon_wait
          (self.raster_budget, waiter);
        return False;

      when Guiyom.Raster_Allocation.Reservation_Limit_Exceeded =>
        return False;
    end case;
  end try_set_shm_cache_reservation;

  function shm_cache_required_bytes
    (surface          : Surface_Context;
     target_slot_size : Guiyom.Raster_Allocation_Byte_Count)
     return Guiyom.Raster_Allocation_Byte_Count
  is
    required : Guiyom.Raster_Allocation_Byte_Count := 0;
  begin
    -- Each Surface owns a fixed four-slot composition cache. Admission covers
    -- the larger of each slot's still-owned storage and the target storage
    -- that may replace it, so growth cannot allocate a partial cache set and
    -- shrink returns only concretely retired bytes.
    for index in surface.cache'range loop
      declare
        item_bytes : Guiyom.Raster_Allocation_Byte_Count := target_slot_size;
      begin
        if surface.cache(index).size < 0 then
          raise Program_Error with
            "Wayland: SHM cache published a negative byte count";
        elsif surface.cache(index).size > 0 then
          declare
            live_bytes : constant Guiyom.Raster_Allocation_Byte_Count :=
              Guiyom.Raster_Allocation_Byte_Count(surface.cache(index).size);
          begin
            if live_bytes > item_bytes then
              item_bytes := live_bytes;
            end if;
          end;
        end if;

        if item_bytes >
             Guiyom.Raster_Allocation_Byte_Count'last - required
        then
          raise Storage_Error with
            "Wayland: SHM cache reservation arithmetic overflow";
        end if;
        required := required + item_bytes;
      end;
    end loop;
    return required;
  end shm_cache_required_bytes;

  function try_prepare_shm_cache_target
    (self             : in out Context;
     surface          : in out Surface_Context;
     target_slot_size : Guiyom.Raster_Allocation_Byte_Count) return Boolean
  is
    required : constant Guiyom.Raster_Allocation_Byte_Count :=
      shm_cache_required_bytes (surface, target_slot_size);
  begin
    if not Guiyom.Raster_Allocation.is_active (surface.raster_reservation) then
      for index in surface.cache'range loop
        if surface.cache(index).size /= 0 then
          raise Program_Error with
            "Wayland: live SHM cache storage escaped raster accounting";
        end if;
      end loop;
    end if;

    return try_set_shm_cache_reservation
      (self, required, surface.raster_reservation);
  end try_prepare_shm_cache_target;

  function shm_errno_failure_status return Clair.Status.Code is
    status : constant Clair.Status.Code :=
      Clair.Status.from_errno (Clair.Errno.get_errno);
  begin
    return
      (if status = Clair.Status.OK then Clair.Status.INTERNAL_ERROR else status);
  end shm_errno_failure_status;

  function destroy_cache_entry
    (item : in out Cached_Buffer;
     disposal : Native_Disposal_Mode) return Clair.Status.Code
  is
    result       : Interfaces.C.int;
    status       : Clair.Status.Code :=
      (if item.cleanup_uncertain then item.cleanup_failure_status
       else Clair.Status.OK);
    current      : Clair.Status.Code;
  begin
    if item.busy /= 0 or else Guiyom.Display.is_valid(item.hold) then
      return Clair.Status.CONTRACT_VIOLATION; -- Pre-effect retained slot owner.
    end if;
    if item.wl_buffer /= System.NULL_ADDRESS then
      case disposal is
        when Live_Protocol => wl_buffer_destroy (item.wl_buffer);
        when Terminal_Local_Proxy => wl_proxy_destroy (item.wl_buffer);
        when Owned_Disconnected => null;
      end case;
      item.wl_buffer := System.NULL_ADDRESS;
    end if;
    if item.listener /= System.NULL_ADDRESS then
      glue_buffer_listener_destroy (item.listener);
      item.listener := System.NULL_ADDRESS;
    end if;
    if item.pool /= System.NULL_ADDRESS then
      case disposal is
        when Live_Protocol => wl_shm_pool_destroy (item.pool);
        when Terminal_Local_Proxy => wl_proxy_destroy (item.pool);
        when Owned_Disconnected => null;
      end case;
      item.pool := System.NULL_ADDRESS;
    end if;

    if item.addr /= System.NULL_ADDRESS and then item.addr /= MAP_FAILED then
      result := munmap (item.addr, Interfaces.C.size_t(item.size));
      if result = 0 then
        item.addr := System.NULL_ADDRESS;
      elsif status = Clair.Status.OK then
        status := shm_errno_failure_status;
      end if;
    end if;

    if item.fd /= -1 then
      result  := close (item.fd);
      item.fd := -1;
      if result /= 0 then
        current := shm_errno_failure_status;
        -- A failed close has platform-specific descriptor ownership semantics;
        -- retrying the numeric descriptor could close an unrelated later fd.
        -- Forget the descriptor, but retain the Surface raster reservation so
        -- Runtime teardown quarantines the uncertain backing ownership.
        item.cleanup_uncertain      := True;
        item.cleanup_failure_status := current;
        if status = Clair.Status.OK then
          status := current;
        end if;
      end if;
    end if;

    item.initialized := False;
    item.busy        := 0;

    if status = Clair.Status.OK and then
       item.addr = System.NULL_ADDRESS and then
       item.fd = -1 and then
       not item.cleanup_uncertain
    then
      item.w    := 0;
      item.h    := 0;
      item.size := 0;
    end if;

    return status;
  end destroy_cache_entry;

  procedure rollback_shm_cache_allocation
    (self           : in out Context;
     surface        : in out Surface_Context;
     item           : in out Cached_Buffer;
     primary_status : Clair.Status.Code)
  is
    cleanup_status : constant Clair.Status.Code := destroy_cache_entry
      (item, native_disposal_for (self, surface));
  begin
    if cleanup_status /= Clair.Status.OK then
      Clair.Log.error ("Wayland: SHM rollback cleanup failed");
    end if;

    -- Publish the causative native/resource failure before any accounting
    -- reconciliation so a secondary cleanup invariant cannot replace it.
    fail_wayland_backend (self'unchecked_access, primary_status);

    if cleanup_status = Clair.Status.OK then
      -- The backend is terminal after this allocation failure, so no future
      -- fixed-set capacity is needed. Retain only storage still concretely
      -- owned by other cache slots; zero releases the token when none remains.
      if not try_prepare_shm_cache_target (self, surface, 0) then
        raise Program_Error with
          "Wayland: SHM rollback reservation reconciliation was rejected";
      end if;
    end if;
  end rollback_shm_cache_allocation;

  function publish_buffer_slot
    (self : in out Context;
     lease : Guiyom.Display.Resource_Lease;
     handle : Guiyom.Window_Handle;
     slot, frame_index : Guiyom.Frame_Index;
     width, height : Interfaces.C.int) return Boolean
  is
    surface : Surface_Context_Access;
    native : System.Address;
    publication_started : Boolean := False;
    view : Host_Release_View;
    before_qualification, after_qualification : Guiyom.Display.Resource_Frame_Snapshot;
    qualification : Host_Target_Qualification;
  begin
    if not Guiyom.Display.is_valid(lease) or else width <= 0 or else height <= 0 then
      raise Program_Error with "Wayland: invalid slot publication owner/geometry";
    end if;
    if Boolean(self.shutdown_requested) or else self.display = System.Null_Address then
      return False;
    end if;
    surface := to_surface_ctx(Guiyom.Display.device_context(lease));
    if surface /= null and then surface.content_enabled and then
       not Guiyom.Display.native_admission_open(lease) then return False; end if;
    if self.borrowed_host.config.enabled then
      view := self.borrowed_host.receipt.value.snapshot;
      if surface /= null and then surface.content_enabled and then
         view.phase /= Host_Running then return False; end if;
      if view.phase /= Host_Running or else not view.turn_active or else
         view.retirement_turn
      then
        raise Program_Error with "Wayland: slot publication lacks Running Turn";
      end if;
    end if;
    surface := to_surface_ctx(Guiyom.Display.device_context(lease));
    native := Guiyom.Display.native_handle(lease);
    if surface = null or else native = System.Null_Address or else
       surface.retirement_detached or else not surface.cache(slot).initialized or else
       surface.cache(slot).wl_buffer = System.Null_Address or else
       surface.cache(slot).listener = System.Null_Address
    then
      raise Program_Error with "Wayland: slot publication lacks native owner";
    end if;
    if surface.cache(slot).busy /= 0 or else
       Guiyom.Display.is_valid(surface.cache(slot).hold)
    then
      return False;
    end if;
    if surface.content_enabled then
      if not self.borrowed_host.config.enabled or else
         surface.origin /= Host_Selected or else not view.operation_borrowed
      then
        raise Program_Error with "Wayland: content publication lacks host operation";
      end if;
      if not Guiyom.Display.native_admission_open(lease) then return False; end if;
      if Guiyom.Display.creation_state(lease) /= Guiyom.Display.Creation_Completed or else
         surface.target_return = null or else
         surface.target_return.role_assignment.result /= Role_Acquired or else
         surface.target_return.role_assignment.cookie = System.Null_Address or else
         surface.target_return.role_retirement_attempted or else
         surface.host_input_revision = 0 or else
         lease.res.last_control_revision /= surface.host_input_revision or else
         not surface.visible_requested or else
         surface.mapping_state /= Surface_Configured or else
         surface.decoration_mode /= Decoration_Host_None or else
         width /= Interfaces.C.int(surface.logical_width) or else
         height /= Interfaces.C.int(surface.logical_height) or else
         surface.cache(slot).w /= width or else surface.cache(slot).h /= height or else
         surface.preferred_scale /= Guiyom.UNIT_SCALE
      then
        raise Program_Error with "Wayland: content publication lost fixed target geometry";
      end if;
      before_qualification := Guiyom.Display.snapshot_present_frame(lease,frame_index);
      if not before_qualification.valid then return False; end if;
      if before_qualification.width /= Integer(width) or else
         before_qualification.height /= Integer(height) or else
         before_qualification.configuration.scales.display_scale /= Guiyom.UNIT_SCALE or else
         not before_qualification.configuration.logical_client_size.present or else
         Integer(before_qualification.configuration.logical_client_size.value.width) /= Integer(width) or else
         Integer(before_qualification.configuration.logical_client_size.value.height) /= Integer(height)
      then
        raise Program_Error with "Wayland: content slot/frame geometry mismatch";
      end if;
      -- This callback runs off DR/pool/LCBS locks. It may close or stop the
      -- target despite returning Current; the helper rechecks exact ownership,
      -- phase, key and attempt after return. No native dispatch follows it.
      qualification := Host_Binding.qualify_content_target(self'Unchecked_Access,lease);
      if qualification /= Current then
        Host_Binding.close_content_target(self'Unchecked_Access,lease.res);
        return False;
      end if;
      if lease.res.last_control_revision /= surface.host_input_revision then
        raise Program_Error with "Wayland: host qualifier changed native control epoch";
      end if;
      after_qualification := Guiyom.Display.snapshot_present_frame(lease,frame_index);
      if not after_qualification.valid or else
         after_qualification /= before_qualification or else
         not Guiyom.Display.native_admission_open(lease) or else
         not surface.visible_requested or else surface.retirement_detached
      then
        return False;
      end if;
      -- Unit scale needs no scale/viewport request. From this final qualification
      -- through attach/commit there is no foreign callback, dispatch or yield.
    end if;
    self.acquire_resource_lease(handle, surface.cache(slot).hold);
    if not Guiyom.Display.is_valid(surface.cache(slot).hold) then return False; end if;
    begin
      if surface.cache(slot).hold.res /= lease.res then
        raise Program_Error with "Wayland: slot publication owner mismatch";
      end if;
      -- From the first attach onward pending/native publication is uncertain
      -- on failure. Keep the hold even if commit or mapping bookkeeping raises.
      surface.cache(slot).busy := 1;
      publication_started := True;
      wl_surface_attach(native, surface.cache(slot).wl_buffer, 0, 0);
      if self.buffer_publication_failed_for_test then
        raise Program_Error with "Wayland: injected failure after attach";
      end if;
      wl_surface_damage(native, 0, 0, width, height);
      wl_surface_commit(native);
      complete_content_mapping(self, surface.all, lease);
    exception
      when others =>
        if publication_started then
          fail_wayland_backend(self'unchecked_access, Clair.Status.CALLBACK_FAILED);
        else
          Guiyom.Display.release(surface.cache(slot).hold);
        end if;
        raise;
    end;
    return True;
  end publish_buffer_slot;

  overriding procedure present
    (self       : in out Context;
     handle     : Guiyom.Window_Handle;
     buffer_idx : Guiyom.Frame_Index)
  is
    lease       : Guiyom.Display.Resource_Lease;
    frame       : Guiyom.Display.Resource_Frame_Snapshot;
    native      : System.Address;
    dev_ctx     : System.Address;
    physical_client_w : Interfaces.C.int;
    physical_client_h : Interfaces.C.int;
    logical_client_w  : Interfaces.C.int;
    logical_client_h  : Interfaces.C.int;
    surface_w         : aliased Interfaces.C.int := 0;
    surface_h         : aliased Interfaces.C.int := 0;
    client_x          : aliased Interfaces.C.int := 0;
    client_y          : aliased Interfaces.C.int := 0;
    logical_surface_w : aliased Interfaces.C.int := 0;
    logical_surface_h : aliased Interfaces.C.int := 0;
    scale_numerator   : Interfaces.Unsigned_32 := 1;
    scale_denominator : Interfaces.Unsigned_32 := 1;
    stride      : Interfaces.C.int;
    size_bytes  : Interfaces.C.int;
    name_str    : Interfaces.C.Strings.chars_ptr;
    res_ign        : Interfaces.C.int;
    failure_status : Clair.Status.Code;
    cleanup_status : Clair.Status.Code;
    s_ctx          : Surface_Context_Access;
    published      : Boolean;
    native_slot    : Guiyom.Frame_Index := buffer_idx;
  begin
    if self.borrowed_host.config.enabled then
      declare
        view : constant Host_Release_View := self.borrowed_host.receipt.value.snapshot;
      begin
        if not view.turn_active or else view.retirement_turn or else
           not view.operation_borrowed or else view.native_settled
        then
          raise Program_Error with "Wayland host: presentation lacks native operation";
        end if;
        if view.phase /= Host_Running then
          return;
        end if;
      end;
    end if;
    if Boolean(self.shutdown_requested) or else self.display = System.NULL_ADDRESS then
      return;
    end if;

    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      return;
    end if;

    begin
      s_ctx := to_surface_ctx(Guiyom.Display.device_context(lease));
      if self.borrowed_host.config.enabled then
        if s_ctx = null or else not s_ctx.content_enabled or else
           s_ctx.origin /= Host_Selected or else
           not Guiyom.Display.supports_resource_creation(self,lease,
             (role => Guiyom.Non_Activating_Auxiliary_Window))
        then
          raise Program_Error with "Wayland host: presentation requires exact content preparation";
        end if;
        if not Guiyom.Display.native_admission_open(lease) then
          Guiyom.Display.release(lease);
          return;
        end if;
        declare
          view : constant Host_Release_View := self.borrowed_host.receipt.value.snapshot;
        begin
          if view.phase /= Host_Running then
            Guiyom.Display.release(lease);
            return;
          end if;
          if not view.turn_active or else view.retirement_turn or else
             not view.operation_borrowed or else view.native_settled
          then
            raise Program_Error with "Wayland host: presentation lacks native operation";
          end if;
        end;
        if self.shm = System.Null_Address or else
           self.shm /= self.borrowed_host.config.shm or else
           not self.borrowed_host.config.shm_argb8888_observed
        then
          raise Program_Error with "Wayland host: presentation lost qualified SHM binding";
        end if;
      end if;
      frame   := Guiyom.Display.snapshot_present_frame (lease, buffer_idx);
      native  := Guiyom.Display.native_handle  (lease);
      dev_ctx := Guiyom.Display.device_context (lease);

      if not frame.valid or else native = System.NULL_ADDRESS then
        Guiyom.Display.release (lease);
        return;
      end if;

      s_ctx := to_surface_ctx (dev_ctx);
      if s_ctx = null then
        raise Program_Error with
          "Wayland: present requires an initialized surface context";
      end if;

      if not s_ctx.visible_requested or else
         s_ctx.mapping_state /= Surface_Configured or else
         s_ctx.decoration_mode = Decoration_Unknown
      then
        Guiyom.Display.release (lease);
        return;
      end if;

      if not frame.configuration.logical_client_size.present or else
         not frame.configuration.physical_render_size.present
      then
        raise Program_Error with
          "Wayland: present frame lacks complete Surface geometry";
      end if;

      if frame.configuration.scales.display_scale.numerator <= 0 or else
         frame.configuration.scales.display_scale.numerator >
           Interfaces.Integer_64(Interfaces.Unsigned_32'last) or else
         Interfaces.Integer_64
           (frame.configuration.scales.display_scale.denominator) >
           Interfaces.Integer_64(Interfaces.Unsigned_32'last)
      then
        raise Program_Error with
          "Wayland: present scale cannot cross the native protocol boundary";
      end if;

      physical_client_w := Interfaces.C.int(frame.width);
      physical_client_h := Interfaces.C.int(frame.height);
      logical_client_w := Interfaces.C.int
        (frame.configuration.logical_client_size.value.width);
      logical_client_h := Interfaces.C.int
        (frame.configuration.logical_client_size.value.height);
      scale_numerator := Interfaces.Unsigned_32
        (frame.configuration.scales.display_scale.numerator);
      scale_denominator := Interfaces.Unsigned_32
        (frame.configuration.scales.display_scale.denominator);

      if physical_client_w <= 0 or else physical_client_h <= 0 or else
         logical_client_w <= 0 or else logical_client_h <= 0
      then
        Guiyom.Display.release (lease);
        return;
      end if;

      if s_ctx.content_enabled and then
         (s_ctx.decoration_mode /= Decoration_Host_None or else
          s_ctx.preferred_scale /= Guiyom.UNIT_SCALE or else
          frame.configuration.scales.display_scale /= Guiyom.UNIT_SCALE or else
          logical_client_w /= Interfaces.C.int(s_ctx.content_initial_size.width) or else
          logical_client_h /= Interfaces.C.int(s_ctx.content_initial_size.height) or else
          logical_client_w /= Interfaces.C.int(s_ctx.logical_width) or else
          logical_client_h /= Interfaces.C.int(s_ctx.logical_height) or else
          physical_client_w /= logical_client_w or else
          physical_client_h /= logical_client_h)
      then
        raise Program_Error with "Wayland host: presentation exceeds fixed unit-scale extent";
      end if;

      if glue_window_scaled_buffer_metrics
           (s_ctx.surface_data,
            logical_client_w, logical_client_h,
            physical_client_w, physical_client_h,
            scale_numerator, scale_denominator,
            surface_w'access, surface_h'access,
            client_x'access, client_y'access,
            logical_surface_w'access, logical_surface_h'access) /= 0 or else
         surface_w <= 0 or else surface_h <= 0 or else
         logical_surface_w <= 0 or else logical_surface_h <= 0 or else
         client_x < 0 or else client_y < 0
      then
        raise Program_Error with
          "Wayland: invalid scaled surface metrics for presentation";
      end if;

      declare
        stride_value : constant Long_Long_Integer :=
          Long_Long_Integer(surface_w) * 4;
        size_value : constant Long_Long_Integer :=
          stride_value * Long_Long_Integer(surface_h);
      begin
        if stride_value <= 0 or else size_value <= 0 or else
           stride_value > Long_Long_Integer(Interfaces.C.int'last) or else
           size_value > Long_Long_Integer(Interfaces.C.int'last)
        then
          raise Program_Error with
            "Wayland: decorated surface buffer extent exceeds wl_shm bounds";
        end if;
        stride     := Interfaces.C.int(stride_value);
        size_bytes := Interfaces.C.int(size_value);
      end;

      -- Renderer frame identity qualifies pixels/configuration; it does not
      -- own a particular copied Wayland SHM allocation. Prefer that index, but
      -- reuse another already initialized, fully settled allocation if needed.
      -- Never manufacture an additional slot merely to avoid backpressure.
      if s_ctx.cache(native_slot).initialized and then
         (s_ctx.cache(native_slot).busy /= 0 or else
          Guiyom.Display.is_valid(s_ctx.cache(native_slot).hold))
      then
        for candidate in s_ctx.cache'Range loop
          if s_ctx.cache(candidate).initialized and then
             s_ctx.cache(candidate).busy = 0 and then
             not Guiyom.Display.is_valid(s_ctx.cache(candidate).hold)
          then
            native_slot := candidate;
            exit;
          end if;
        end loop;
      end if;

      declare
        cache : Cached_Buffer renames s_ctx.cache(native_slot);
      begin
        if cache.initialized and then
           (cache.busy /= 0 or else Guiyom.Display.is_valid(cache.hold))
        then
          -- Any actual release can supply the missing native allocation.
          -- Bounded listener-local debt uses the existing Window redraw owner.
          for item of s_ctx.cache loop
            if item.busy /= 0 and then item.listener /= System.NULL_ADDRESS then
              glue_buffer_listener_set_redraw (item.listener, 1);
            end if;
          end loop;
          Guiyom.Display.release (lease);
          return;
        end if;

        if (not cache.initialized) or else
           cache.w /= surface_w or else
           cache.h /= surface_h
        then
          -- Reserve the complete fixed composition set before any SHM
          -- allocation or replacement. Mixed old/new slots are covered by
          -- shm_cache_required_bytes, so growth cannot allocate first and
          -- discover aggregate exhaustion later.
          if not try_prepare_shm_cache_target
            (self,
             s_ctx.all,
             Guiyom.Raster_Allocation_Byte_Count(size_bytes))
          then
            Clair.Log.error ("Wayland: raster allocation budget exhausted");
            fail_wayland_backend
              (self'unchecked_access, Clair.Status.OUT_OF_MEMORY);
            Guiyom.Display.release (lease);
            return;
          end if;
        end if;

        if cache.initialized and then
           (cache.w /= surface_w or else cache.h /= surface_h)
        then
          cleanup_status := destroy_cache_entry
            (cache, native_disposal_for (self, s_ctx.all));
          if cleanup_status /= Clair.Status.OK then
            Clair.Log.error ("Wayland: SHM cache retirement failed");
            fail_wayland_backend
              (self'unchecked_access, cleanup_status);
            Guiyom.Display.release (lease);
            return;
          end if;

          -- A shrink returns only the bytes proven retired above. Growth was
          -- already fully admitted before destruction.
          if not try_prepare_shm_cache_target
            (self,
             s_ctx.all,
             Guiyom.Raster_Allocation_Byte_Count(size_bytes))
          then
            raise Program_Error with
              "Wayland: SHM cache reservation shrink was rejected";
          end if;
        end if;

        if not cache.initialized then
          if not Guiyom.Raster_Allocation.is_active
                   (s_ctx.raster_reservation)
          then
            raise Program_Error with
              "Wayland: SHM allocation lacks fixed-set raster reservation";
          end if;

          cache.w    := surface_w;
          cache.h    := surface_h;
          cache.size := size_bytes;

          name_str := Interfaces.C.Strings.new_string ("guiyom-wayland-pool");
          begin
            cache.fd := memfd_create (name_str, 1);
            Interfaces.C.Strings.free (name_str);
          exception
            when others =>
              Interfaces.C.Strings.free (name_str);
              raise;
          end;

          if cache.fd < 0 then
            failure_status := shm_errno_failure_status;
            Clair.Log.error ("Wayland: memfd_create failed");
            rollback_shm_cache_allocation
              (self, s_ctx.all, cache, failure_status);
            Guiyom.Display.release (lease);
            return;
          end if;

          if ftruncate (cache.fd, Interfaces.C.long(size_bytes)) < 0 then
            failure_status := shm_errno_failure_status;
            Clair.Log.error ("Wayland: ftruncate failed");
            rollback_shm_cache_allocation
              (self, s_ctx.all, cache, failure_status);
            Guiyom.Display.release (lease);
            return;
          end if;

          cache.addr := mmap
            (System.NULL_ADDRESS, Interfaces.C.size_t(size_bytes),
             PROT_READ + PROT_WRITE, MAP_SHARED, cache.fd, 0);
          if cache.addr = MAP_FAILED then
            failure_status := shm_errno_failure_status;
            Clair.Log.error ("Wayland: mmap failed");
            cache.addr := System.NULL_ADDRESS;
            rollback_shm_cache_allocation
              (self, s_ctx.all, cache, failure_status);
            Guiyom.Display.release (lease);
            return;
          end if;

          if s_ctx.content_enabled then
            -- Write child ownership directly into the durable cache before
            -- interpreting status. The temporary wrapper selects the host
            -- queue before acquisition; borrowed globals remain untouched.
            res_ign := glue_borrowed_shm_create_pool
              (self.display,self.shm,
               (if self.borrowed_host.config.queue.kind = Supplied_Queue then
                  self.borrowed_host.config.queue.address else System.Null_Address),
               cache.fd,size_bytes,cache.pool'Address);
            if res_ign = 3 and then cache.pool = System.Null_Address then
              rollback_shm_cache_allocation
                (self,s_ctx.all,cache,Clair.Status.OUT_OF_MEMORY);
              Guiyom.Display.release(lease);
              return;
            elsif res_ign /= 0 or else cache.pool = System.Null_Address then
              raise Program_Error with "Wayland host: invalid qualified SHM acquisition";
            end if;
          else
            cache.pool := wl_shm_create_pool (self.shm, cache.fd, size_bytes);
          end if;
          if cache.pool = System.NULL_ADDRESS then
            Clair.Log.error ("Wayland: wl_shm pool creation failed");
            rollback_shm_cache_allocation
              (self, s_ctx.all, cache, Clair.Status.OUT_OF_MEMORY);
            Guiyom.Display.release (lease);
            return;
          end if;

          cache.wl_buffer := wl_shm_pool_create_buffer
            (cache.pool, 0, surface_w, surface_h, stride,
             WL_SHM_FORMAT_ARGB8888);
          if cache.wl_buffer = System.NULL_ADDRESS then
            Clair.Log.error ("Wayland: wl_buffer creation failed");
            rollback_shm_cache_allocation
              (self, s_ctx.all, cache, Clair.Status.OUT_OF_MEMORY);
            Guiyom.Display.release (lease);
            return;
          end if;

          cache.listener := glue_buffer_listener_create
            (cache.wl_buffer, cache.busy'address,
             to_ctx_addr (self'unchecked_access),
             Interfaces.Unsigned_64(handle));
          if cache.listener = System.NULL_ADDRESS then
            Clair.Log.error ("Wayland: wl_buffer listener creation failed");
            rollback_shm_cache_allocation
              (self, s_ctx.all, cache, Clair.Status.OUT_OF_MEMORY);
            Guiyom.Display.release (lease);
            return;
          end if;

          -- The pool proxy and original backing fd are only construction
          -- authority. wl_buffer and the client mmap retain the resources
          -- needed after create_buffer, so keeping one pool and fd per cached
          -- frame would multiply transient kernel/protocol ownership by every
          -- Window and frame-in-flight slot.
          wl_shm_pool_destroy (cache.pool);
          cache.pool := System.NULL_ADDRESS;
          res_ign := close (cache.fd);
          if res_ign /= 0 then
            failure_status := shm_errno_failure_status;
            cache.cleanup_uncertain      := True;
            cache.cleanup_failure_status := failure_status;
          end if;
          cache.fd := -1;
          if res_ign /= 0 then
            Clair.Log.error
              ("Wayland: transient SHM backing fd close failed");
            rollback_shm_cache_allocation
              (self, s_ctx.all, cache, failure_status);
            Guiyom.Display.release (lease);
            return;
          end if;

          cache.initialized := True;
        end if;

        if glue_window_compose_buffer_scaled
             (s_ctx.surface_data, cache.addr, frame.pixels,
              logical_client_w, logical_client_h,
              physical_client_w, physical_client_h,
              scale_numerator, scale_denominator) /= 0
        then
          raise Program_Error with
            "Wayland: failed to compose scaled decoration buffer";
        end if;

        if not s_ctx.content_enabled and then glue_window_apply_scale
             (s_ctx.surface_data, scale_numerator, scale_denominator,
              logical_surface_w, logical_surface_h) /= 0
        then
          raise Program_Error with
            "Wayland: failed to apply Surface buffer scale";
        end if;

        published := publish_buffer_slot
          (self, lease, handle, native_slot, buffer_idx,
           logical_surface_w, logical_surface_h);
        if not published then
          Guiyom.Display.release(lease);
          return;
        end if;
        -- This current publication satisfied blocked-presentation debt. Native
        -- execution is still exclusive; clearing cannot run a callback or
        -- erase a later logical invalidation. Failed publication never clears.
        for item of s_ctx.cache loop
          if item.listener /= System.NULL_ADDRESS then
            glue_buffer_listener_set_redraw (item.listener, 0);
          end if;
        end loop;
      end;
    exception
      when others =>
        Guiyom.Display.release (lease);
        raise;
    end;

    Guiyom.Display.release (lease);
  end present;

  overriding procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address)
  is
    s_ctx : Surface_Context_Access := to_surface_ctx (device_context);
    disposal : Native_Disposal_Mode;
  begin
    if s_ctx /= null and then s_ctx.origin = Host_Selected and then
       s_ctx.host_native = Native_Consumed
    then
      -- Native proof survives external target receipt detachment. Only local
      -- target storage is admitted here; never infer owned XDG from receipt absence.
      if native_handle /= System.Null_Address or else
         s_ctx.target_return /= null or else
         Guiyom.Display.is_valid(s_ctx.target_hold) or else
         not Boolean(s_ctx.admission_closed)
      then
        raise Program_Error with "Wayland host: local cleanup lacks consumed target proof";
      end if;
      if s_ctx.content_enabled then
        -- The target return waited for all exact slot holds and their callbacks.
        -- Renderer destruction remains with zero-ref Resource cleanup before us.
        for slot of s_ctx.cache loop
          if slot.busy /= 0 or else Guiyom.Display.is_valid(slot.hold) or else
             slot.cleanup_uncertain
          then
            raise Program_Error with "Wayland host: content cleanup retains unsettled buffer ownership";
          end if;
        end loop;
        disposal := native_disposal_for(self, s_ctx.all);
        declare
          first_failure : Clair.Status.Code := Clair.Status.OK;
          status : Clair.Status.Code;
        begin
          for slot in s_ctx.cache'range loop
            status := destroy_cache_entry(s_ctx.cache(slot), disposal);
            if first_failure = Clair.Status.OK and then status /= Clair.Status.OK then
              first_failure := status;
            end if;
          end loop;
          if first_failure /= Clair.Status.OK then
            raise Program_Error with "Wayland host: content cache cleanup retained raster ownership";
          end if;
          if not try_prepare_shm_cache_target(self, s_ctx.all, 0) then
            raise Program_Error with "Wayland host: content raster release refused";
          end if;
        exception
          when others =>
            self.borrowed_host.receipt.value.uncertain;
            self.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
            raise;
        end;
      else
        for slot of s_ctx.cache loop
          if slot.initialized or else slot.wl_buffer /= System.Null_Address or else
             Guiyom.Display.is_valid(slot.hold)
          then
            raise Program_Error with "Wayland host: no-role local cleanup retains native buffers";
          end if;
        end loop;
      end if;
      if s_ctx.surface_data/=System.Null_Address then
        if glue_free_retired_surface_state(s_ctx.surface_data)/=0 then
          raise Program_Error with "Wayland host: local common record retains native ownership";
        end if;
        s_ctx.surface_data := System.Null_Address;
      end if;
      free_surface_ctx(s_ctx);
      return;
    end if;
    disposal := native_disposal_for
      (self, (if s_ctx = null then System.Null_Address else s_ctx.surface_data));
    if s_ctx /= null then
      if s_ctx.surface_data /= System.NULL_ADDRESS then
        case disposal is
          when Live_Protocol => glue_destroy_surface_state (s_ctx.surface_data);
          when Owned_Disconnected => glue_abandon_surface_state (s_ctx.surface_data);
          when Terminal_Local_Proxy =>
            raise Program_Error with "Wayland host: unqualified xdg disposal";
        end case;
        s_ctx.surface_data := System.NULL_ADDRESS;
      end if;
      declare
        first_failure : Clair.Status.Code := Clair.Status.OK;
        status        : Clair.Status.Code;
      begin
        for i in s_ctx.cache'range loop
          status := destroy_cache_entry (s_ctx.cache(i), disposal);
          if first_failure = Clair.Status.OK and then status /= Clair.Status.OK then
            first_failure := status;
          end if;
        end loop;

        if first_failure /= Clair.Status.OK then
          -- Preserve the aggregate reservation and Surface_Context. Runtime
          -- finalization will quarantine rather than advertise uncertain SHM
          -- backing storage as free.
          raise Program_Error with
            "Wayland: SHM cache cleanup retained uncertain raster ownership";
        end if;

        if not try_prepare_shm_cache_target (self, s_ctx.all, 0) then
          raise Program_Error with
            "Wayland: final SHM cache reservation release was rejected";
        end if;
      end;
      free_surface_ctx (s_ctx);
    end if;

    if native_handle /= System.NULL_ADDRESS then
      case disposal is
        when Live_Protocol => wl_surface_destroy (native_handle);
        when Terminal_Local_Proxy => wl_proxy_destroy (native_handle);
        when Owned_Disconnected => null;
      end case;
    end if;
  exception
    when others =>
      if s_ctx /= null and then s_ctx.origin = Host_Selected and then
         s_ctx.content_enabled
      then
        self.borrowed_host.receipt.value.uncertain;
        self.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
      end if;
      raise;
  end destroy_native_window;

  overriding function get_backend_crash_count
    (self : Context) return Natural is
  begin
    return self.backend_task_crash_count;
  end get_backend_crash_count;

  overriding function get_callback_boundary_failure_count
    (self : Context) return Natural is
  begin
    return self.callback_failure_count;
  end get_callback_boundary_failure_count;

  overriding function get_teardown_diagnostics (self : Context)
  return Guiyom.Display.Teardown_Diagnostic_Snapshot is
    use type Teardown_Storage.Control_Access;
  begin
    if self.teardown_diagnostics.value = null then
      return (others => <>);
    end if;
    return self.teardown_diagnostics.value.snapshot;
  end get_teardown_diagnostics;

  overriding function get_fd (self : Context) return Clair.IO.Descriptor is
  begin
    if self.borrowed_host.config.enabled then
      return Clair.IO.INVALID_DESCRIPTOR;
    end if;
    if self.display /= System.NULL_ADDRESS then
      return Clair.IO.Descriptor (wl_display_get_fd (self.display));
    else
      return Clair.IO.INVALID_DESCRIPTOR;
    end if;
  end get_fd;

  overriding procedure dispatch_events (self : in out Context) is
  begin
    -- The managed backend task is the sole Wayland display reader.  This
    -- compatibility hook only republishes already-owned deferred Guiyom events
    -- and never dispatches the native connection from a second execution path.
    self.flush_pending_events;
  end dispatch_events;

  overriding procedure rearm_native_event_ingress
    (self : in out Context) is
  begin
    if self.native_event_delivery_pending and then
       not Boolean(self.shutdown_requested) and then
       self.display /= System.NULL_ADDRESS
    then
      self.send_wake_up_signal;
    end if;
  end rearm_native_event_ingress;

  overriding procedure request_shutdown (self : in out Context) is
  begin
    if self.borrowed_host.config.enabled then
      self.borrowed_host.receipt.value.request_stop (0);
    end if;
    self.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
  end request_shutdown;

  overriding procedure sever_connection (self : in out Context) is
    status : Clair.Status.Code;
  begin
    if self.borrowed_host.config.enabled then
      self.borrowed_host.receipt.value.request_stop (Integer(Clair.Status.INTERNAL_ERROR));
      self.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
      return;
    end if;
    -- Circuit-breaker ingress can run on a native command callback stack.
    -- Close admission now; only shutdown_backend may retire proxies/disconnect.
    self.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
    if self.backend_task /= null and then not self.backend_task'terminated then
      status := signal_backend_shutdown (self);
      if status /= Clair.Status.OK then
        self.teardown_diagnostics.value.record_failure (status);
        -- The circuit-breaker caller publishes its causal terminal failure
        -- after this request. Wake failure is secondary, never a replacement.
      end if;
    end if;
  end sever_connection;

end Guiyom.Display.Wayland;

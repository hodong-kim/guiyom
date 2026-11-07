with Ada.Exceptions;
with Ada.Real_Time;
with Ada.Text_IO;
with GNAT.OS_Lib;
with Interfaces.C;
with System.Address_To_Access_Conversions;
with Guiyom.Actions;
with Guiyom.Default_Runtime;
with Guiyom.Menus;
with Guiyom.Runtime;
with Guiyom.Session;
with Guiyom.Theme;
with Guiyom.Wayland_Host;
with Guiyom.Widget.Menu_View;
with Guiyom.Widget.Window;
package body Sway_Host_Probe is
  package Host renames Guiyom.Wayland_Host;
  package C renames Host.Contracts;
  package MV renames Guiyom.Widget.Menu_View;
  use type Ada.Real_Time.Time;
  use type System.Address;
  use type Interfaces.C.int;
  use type Interfaces.Unsigned_64;
  use type Interfaces.Integer_64;
  use type Guiyom.Runtime.Status_Code;
  use type Guiyom.Session.Descriptor;
  use type Guiyom.Session.Dispatcher_Callback;
  use type C.Host_Phase;
  use type C.Host_Target_Key;
  use type C.Host_Target_Qualification;
  use type C.Host_Queue_Kind;
  use type C.Host_Role_Disposal;
  use type C.Host_Target_Return_Result;

  function native_open (socket_name, artifact_directory : Interfaces.C.char_array;
    foreign_queue_tags, constrained_output : Interfaces.C.int)
    return System.Address with Import, Convention => C, External_Name => "guiyom_sway_open";
  function native_wait (context : System.Address; command_fd, session_fd, timeout_ms : Interfaces.C.int)
    return Interfaces.C.int with Import, Convention => C, External_Name => "guiyom_sway_wait";
  function dispatch_host (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_dispatch_host";
  function native_ready (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_ready";
  function native_display (context : System.Address) return System.Address
    with Import, Convention => C, External_Name => "guiyom_sway_display";
  function native_seat (context : System.Address) return System.Address
    with Import, Convention => C, External_Name => "guiyom_sway_seat";
  function native_compositor (context : System.Address) return System.Address
    with Import, Convention => C, External_Name => "guiyom_sway_compositor";
  function native_shm (context : System.Address) return System.Address
    with Import, Convention => C, External_Name => "guiyom_sway_shm";
  function native_pointer (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_pointer";
  function native_argb (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_argb";
  function native_epoch (context : System.Address) return Interfaces.Unsigned_64
    with Import, Convention => C, External_Name => "guiyom_sway_epoch";
  function native_request (context : System.Address) return Interfaces.Unsigned_64
    with Import, Convention => C, External_Name => "guiyom_sway_request";
  function native_current (context : System.Address; epoch, request : Interfaces.Unsigned_64)
    return Interfaces.C.int with Import, Convention => C, External_Name => "guiyom_sway_current";
  function native_assign (context, surface : System.Address;
    epoch, request : Interfaces.Unsigned_64; cookie : out System.Address)
    return Interfaces.C.int with Import, Convention => C, External_Name => "guiyom_sway_assign";
  function native_retire (cookie : System.Address; terminal : Interfaces.C.int)
    return Interfaces.C.int with Import, Convention => C, External_Name => "guiyom_sway_retire";
  function capture (context : System.Address; index : Interfaces.C.int)
    return Interfaces.C.int with Import, Convention => C, External_Name => "guiyom_sway_capture";
  function captured (context : System.Address; index : Interfaces.C.int)
    return Interfaces.C.int with Import, Convention => C, External_Name => "guiyom_sway_captured";
  function capture_matches (context : System.Address; index : Interfaces.C.int)
    return Interfaces.C.int with Import, Convention => C, External_Name => "guiyom_sway_capture_matches";
  function verify_capture (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_verify_capture";
  function deactivate (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_deactivate";
  function native_active (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_active";
  function can_close (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_can_close";
  function native_close (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_close";

  function key_witness (context : System.Address; phase : Interfaces.C.int)
    return Interfaces.C.int with Import, Convention => C, External_Name => "guiyom_sway_key_witness";
  function key_witness_done (context : System.Address; phase : Interfaces.C.int)
    return Interfaces.C.int with Import, Convention => C, External_Name => "guiyom_sway_key_witness_done";
  function select_captured_row (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_select_captured_row";

  procedure save_diagnostic (context : System.Address)
    with Import, Convention => C, External_Name => "guiyom_sway_save_diagnostic";
  function focus_capture_ready (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_focus_capture_ready";

  function scroll_input_request (context : System.Address; stage, kind : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_scroll_input_request";
  function wheel_fence (context : System.Address; admit_host : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_wheel_fence";
  function wheel_sample (context : System.Address; stage : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_wheel_sample";

  function press_request (context : System.Address; stage : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_press_request";
  function fd_ready (context : System.Address; fd : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_fd_ready";
  function pressed_hold (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_pressed_hold";
  function pressed_ready (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_pressed_ready";
  function pressed_dispatch (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_pressed_dispatch";
  function pressed_live (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_pressed_live";
  function press_sample (context : System.Address; stage : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_press_sample";
  function press_app_buttons (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_press_app_buttons";

  function begin_late (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_begin_late";
  function late_ready (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_late_ready";
  function invalidate_late (context : System.Address; epoch, request : Interfaces.Unsigned_64)
    return Interfaces.C.int with Import, Convention => C, External_Name => "guiyom_sway_invalidate_late";
  function dispatch_late (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_dispatch_late";
  function finish_hold (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_finish_hold";

  function begin_buffer_fence (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_begin_buffer_fence";
  function buffer_fenced (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_buffer_fenced";
  function hold_buffer (context : System.Address; epoch, request : Interfaces.Unsigned_64)
    return Interfaces.C.int with Import, Convention => C, External_Name => "guiyom_sway_hold_buffer";
  function arm_buffer_barrier (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_arm_buffer_barrier";
  function buffer_ready (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_buffer_ready";
  function dispatch_buffer (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_dispatch_buffer";

  function arm_loss (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_arm_loss";
  function loss_state (context : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sway_loss_state";

  type State is limited record
    context : System.Address := System.Null_Address;
    port : aliased Host.Port;
    key : C.Host_Target_Key;
    work : C.Host_Work_Callback := null;
    work_data : System.Address := System.Null_Address;
    command_fd, session_fd : Guiyom.Session.Descriptor := Guiyom.Session.INVALID_DESCRIPTOR;
    session_events : Integer := 0;
    session_data : System.Address := System.Null_Address;
    session_dispatch : Guiyom.Session.Dispatcher_Callback := null;
    source_live, session_source_live, pending : Boolean := False;
    assignments, retirements, returns, actions, action_destroyed : Natural := 0;
    stale_effects, observed_id, action_attempts, work_calls : Natural := 0;
    allow_stale_effects : Boolean := False;
  end record;
  package States is new System.Address_To_Access_Conversions (State);
  procedure require (condition : Boolean; message : String) is
  begin
    if not condition then raise Program_Error with message; end if;
  end require;
  procedure okay (value : Guiyom.Runtime.Status_Code) is
  begin
    require (value = Guiyom.Runtime.OK, "Sway host owner status");
  end okay;

  procedure install (registration : in out C.Host_Registration;
    command_fd : Guiyom.Session.Descriptor; work : C.Host_Work_Callback; data : System.Address)
  is self : constant States.Object_Pointer := States.To_Pointer (registration.identity.owner);
  begin
    require (not self.source_live and then command_fd /= Guiyom.Session.INVALID_DESCRIPTOR,
      "One exact host poll entry");
    self.command_fd := command_fd;
    self.work := work;
    self.work_data := data;
    self.source_live := True;
    registration.native_token := self.all'Address;
    registration.pointer_available := native_pointer (self.context) = 1;
    registration.result := C.Host_Installed;
  end install;

  procedure register_session (registration_context : System.Address;
    fd : Guiyom.Session.Descriptor; events : Integer; data : System.Address;
    handler : Guiyom.Session.Dispatcher_Callback) with Convention => C;
  procedure register_session (registration_context : System.Address;
    fd : Guiyom.Session.Descriptor; events : Integer; data : System.Address;
    handler : Guiyom.Session.Dispatcher_Callback)
  is self : constant States.Object_Pointer := States.To_Pointer (registration_context);
  begin
    require (not self.session_source_live and then fd /= Guiyom.Session.INVALID_DESCRIPTOR
      and then events /= 0 and then data /= System.Null_Address and then handler /= null,
      "One exact Session poll entry");
    self.session_fd := fd;
    self.session_events := events;
    self.session_data := data;
    self.session_dispatch := handler;
    self.session_source_live := True;
  end register_session;

  function qualify (key : C.Host_Target_Key; token : System.Address)
    return C.Host_Target_Qualification
  is
    self : constant States.Object_Pointer := States.To_Pointer (token);
    result : Interfaces.C.int;
  begin
    require (key = self.key, "Exact host request key");
    result := native_current (self.context, key.activation_epoch, key.request);
    return (if result = 0 then C.Current elsif result = 1 then C.Stale else C.Unsupported);
  end qualify;

  procedure assign_role (key : C.Host_Target_Key; token, surface : System.Address;
    queue : C.Host_Queue_Selection; receipt : in out C.Host_Role_Assignment_Receipt;
    qualification : out C.Host_Target_Qualification)
  is
    self : constant States.Object_Pointer := States.To_Pointer (token);
    result : Interfaces.C.int;
  begin
    require (queue.kind = C.Default_Queue, "Exact default queue test scope");
    qualification := qualify (key, token);
    if qualification /= C.Current then
      receipt.result := C.Role_No_Acquisition;
      return;
    end if;
    -- Neither side dispatches, flushes or yields between qualification and the
    -- role marshal. The C adapter rechecks the same committed epoch/request.
    result := native_assign (self.context, surface, key.activation_epoch,
      key.request, receipt.cookie);
    receipt.result := (if result = 0 then C.Role_Acquired
      elsif result = 1 then C.Role_No_Acquisition else C.Role_Acquisition_Unknown);
    require (result = 0, "Real compositor role acquired");
    self.assignments := self.assignments + 1;
  end assign_role;

  procedure retire_role (key : C.Host_Target_Key; token, cookie : System.Address;
    disposal : C.Host_Role_Disposal; receipt : in out C.Host_Role_Retirement_Receipt)
  is self : constant States.Object_Pointer := States.To_Pointer (token);
  begin
    require (key = self.key, "Exact native role retirement");
    require (native_retire (cookie, (if disposal = C.Role_Terminal_Local then 1 else 0)) = 0,
      "Native role consumption");
    self.retirements := self.retirements + 1;
    receipt.result := C.Role_Consumed;
  end retire_role;

  procedure return_target (key : C.Host_Target_Key; token : System.Address;
    receipt : in out C.Host_Target_Return_Receipt)
  is self : constant States.Object_Pointer := States.To_Pointer (token);
  begin
    require (key = self.key, "Exact target return");
    self.returns := self.returns + 1;
    receipt.result := C.Target_Consumed;
  end return_target;

  procedure action (token : System.Address) is
    self : constant States.Object_Pointer := States.To_Pointer (token);
  begin
    self.action_attempts := self.action_attempts + 1;
    declare current : constant C.Host_Target_Qualification := qualify (self.key, token); begin
      if current /= C.Current then
        require (current = C.Stale and then self.allow_stale_effects
          and then self.stale_effects < 2, "Only expected stale effect probes");
        self.stale_effects := self.stale_effects + 1;
        return;
      end if;
    end;
    require (self.pending and then self.actions = 0, "Exactly one current Action");
    self.actions := self.actions + 1;
    self.pending := False;
  end action;
  procedure destroyed (token : System.Address) is
    self : constant States.Object_Pointer := States.To_Pointer (token);
  begin
    self.action_destroyed := self.action_destroyed + 1;
  end destroyed;

  type Action_Payload is record
    owner : System.Address;
    identity : Positive;
  end record;
  package Payloads is new System.Address_To_Access_Conversions (Action_Payload);
  procedure scroll_action (token : System.Address) is
    payload : constant Payloads.Object_Pointer := Payloads.To_Pointer (token);
    self : constant States.Object_Pointer := States.To_Pointer (payload.owner);
  begin
    action (payload.owner);
    require (self.observed_id = 0, "Independent callback identity delivered once");
    self.observed_id := payload.identity;
  end scroll_action;
  procedure scroll_destroyed (token : System.Address) is
  begin
    destroyed (Payloads.To_Pointer (token).owner);
  end scroll_destroyed;

  procedure run (socket_name, artifact_directory : String; mode : Probe_Mode := Capture_Cancel;
    expected_id : Natural := 0) is
    scroll_select : constant Boolean := mode = Sway_Host_Probe.Scroll_Select;
    scroll_wheel : constant Boolean := mode = Sway_Host_Probe.Scroll_Wheel;
    scroll_negative : constant Boolean := mode = Sway_Host_Probe.Scroll_Negative;
    clipped_hit : constant Boolean := mode = Sway_Host_Probe.Clipped_Hit;
    scroll_clipping : constant Boolean := mode = Sway_Host_Probe.Scroll_Clipping;
    scroll_sentinel : constant Boolean := scroll_wheel or else scroll_negative or else scroll_clipping or else clipped_hit;
    press_cancel : constant Boolean := mode = Sway_Host_Probe.Press_Cancel;
    press_late : constant Boolean := mode = Sway_Host_Probe.Press_Late;
    pressed_model : constant Boolean := press_cancel or else press_late;
    pressed_held : Boolean := False;
    held_work : Natural := 0;
    held_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    scroll_model : constant Boolean := scroll_select or else scroll_sentinel or else pressed_model;
    press_routing_ok : Boolean := True;
    reveal_id : constant Natural := (if clipped_hit then 3 elsif pressed_model then 1 else expected_id);
    pointer_select : constant Boolean := mode in Sway_Host_Probe.Pointer_Select | Sway_Host_Probe.Scroll_Select | Sway_Host_Probe.Clipped_Hit;
    late_input : constant Boolean := mode = Sway_Host_Probe.Late_Input;
    late_armed, late_delivered : Boolean := False;
    buffer_retirement : constant Boolean := mode = Sway_Host_Probe.Buffer_Retirement;
    buffer_armed, buffer_delivered : Boolean := False;
    live_deactivate : constant Boolean := mode = Sway_Host_Probe.Live_Deactivate;
    deactivation_armed, deactivation_revoked : Boolean := False;
    compositor_loss : constant Boolean := mode = Sway_Host_Probe.Compositor_Loss;
    loss_armed, loss_observed : Boolean := False;
    transport_error : Interfaces.C.int := 0;
    self : aliased State;
    owner : Host.Provider_Owner;
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    profile_owner : Guiyom.Default_Runtime.Owner;
    target : aliased Host.Prepared_Target;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    model : Guiyom.Menus.Menu_Model_Access;
    item : Guiyom.Actions.Action_Access := null;
    payloads : array (1 .. 258) of aliased Action_Payload;
    actions : array (1 .. 258) of Guiyom.Actions.Action_Access := [others => null];
    identity : C.Host_Identity;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;

    procedure observe_loss is
    begin
      require (compositor_loss and then loss_armed and then not loss_observed,
        "Only the deliberately armed owned-compositor loss");
      transport_error := loss_state (self.context);
      require (transport_error > 0, "Stopped dispatch, balanced reads, actual transport error");
      Host.request_stop (self.port, failure => Integer (transport_error));
      Host.progress_after_return (self.port);
      require (Host.snapshot (self.port).phase = C.Host_Returned_Stop
        and then not Host.snapshot (self.port).turn_active,
        "Native call and exact Turn returned before terminal authority");
      loss_observed := True;
    end observe_loss;

    procedure pump is
      mask, dispatched : Interfaces.C.int;
      permit : Host.Turn;
      phase : C.Host_Phase;
    begin
      -- C prepares/reads/cancels the three displays and dispatches only its
      -- independent app/control clients. Borrowed-host dispatch remains here.
      mask := native_wait (self.context, Interfaces.C.int (self.command_fd),
        Interfaces.C.int (self.session_fd), 10);
      if mask = -2 then
        observe_loss;
        return;
      end if;
      require (mask in 0 .. 7, "Bounded native readiness");
      require (not loss_observed or else mask mod 2 = 0,
        "Stopped connection permits local readiness only");
      if not Host.is_bound (self.port) then
        if mask mod 2 = 1 then
          require (dispatch_host (self.context) >= 0, "Bootstrap host dispatch");
        end if;
        return;
      end if;
      require (self.source_live and then self.session_source_live,
        "Caller registrations outlive every dispatch");
      if mask mod 2 = 1 then
        phase := Host.snapshot (self.port).phase;
        require (phase = C.Host_Running or else phase = C.Host_Returned_Stop,
          "Dispatch admitted only in exact host phase");
        require (Host.try_begin_turn (self.port, phase = C.Host_Returned_Stop, permit),
          "Exact native dispatch Turn");
        dispatched := dispatch_host (self.context);
        if dispatched = -2 then
          Host.end_turn (permit);
          observe_loss;
          return;
        end if;
        require (dispatched >= 0, "Sole borrowed connection dispatch");
        if late_armed and then not late_delivered then
          declare ready : constant Interfaces.C.int := late_ready (self.context); begin
            require (ready in 0 .. 1, "Private barrier/default pending witness");
            if ready = 1 then
              require (self.retirements = 0 and then self.returns = 0
                and then not Host.snapshot (target).detached_after_return
                and then self.actions = 0 and then window.is_visible
                and then qualify (self.key, self'Address) = C.Current,
                "Exact live target retained throughout native queue hold");
              require (invalidate_late (self.context, self.key.activation_epoch, self.key.request) = 0,
                "Invalidate only exact held request");
              Host.revoke_target (self.port, permit, target, self.key);
              self.pending := False;
              require (self.retirements = 1 and then self.returns = 0
                and then not Host.snapshot (target).detached_after_return
                and then qualify (self.key, self'Address) = C.Stale,
                "First role outer return retains common surface until Turn returns");
              Ada.Text_IO.Put_Line ("SWAY_LATE_REVOKE role_retired=1 target_returned=0");
              Ada.Text_IO.Flush;
              require (dispatch_late (self.context) = 0, "Actual queued native pointer dispatch after revoke");
              require (self.actions = 0 and then self.returns = 0
                and then not Host.snapshot (target).detached_after_return,
                "Stale native callbacks cannot act or consume common owner");
              late_delivered := True;
            end if;
          end;
        end if;
        if buffer_armed and then not buffer_delivered then
          declare ready : constant Interfaces.C.int := buffer_ready (self.context); begin
            require (ready in 0 .. 1, "Retired-buffer barrier/default pending witness");
            if ready = 1 then
              Host.progress_target_retirement (self.port, permit, target, self.key);
              require (not Host.snapshot (target).return_attempted and then self.returns = 0,
                "Native owners returned but busy buffer still retains target");
              require (dispatch_buffer (self.context) = 0, "Actual pending-only buffer release dispatch");
              Host.progress_target_retirement (self.port, permit, target, self.key);
              require (not Host.snapshot (target).return_attempted and then self.returns = 0
                and then self.retirements = 1 and then self.actions = 0,
                "Released slot hold cannot settle inside callback Turn");
              Ada.Text_IO.Put_Line ("SWAY_BUFFER_IN_TURN_HELD target_returned=0");
              Ada.Text_IO.Flush;
              buffer_delivered := True;
            end if;
          end;
        end if;
        if deactivation_armed and then not deactivation_revoked
          and then native_active (self.context) = 0
        then
          require (native_epoch (self.context) > self.key.activation_epoch
            and then qualify (self.key, self'Address) = C.Stale,
            "Committed inactive epoch precedes host-policy revocation");
          require (window.is_visible and then self.actions = 0,
            "Deactivation observed while facade remains live");
          Host.revoke_target (self.port, permit, target, self.key);
          deactivation_revoked := True;
          self.pending := False;
          Ada.Text_IO.Put_Line ("SWAY_HOST_REVOKE inactive_epoch="
            & Interfaces.Unsigned_64'Image (native_epoch (self.context)));
        end if;
        if native_pointer (self.context) /= 1 then
          Host.request_stop (self.port, failure => 1);
        end if;
        Host.end_turn (permit);
        Host.progress_after_return (self.port);
        require (native_pointer (self.context) = 1, "Required pointer capability removed");
      end if;
      if (late_armed and then not late_delivered)
        or else (buffer_armed and then not buffer_delivered) or else pressed_held
      then
        return; -- No command/Session/explicit target work while queue is held.
      end if;
      if (mask / 2) mod 2 = 1 and then Host.snapshot (self.port).phase = C.Host_Running then
        declare work_turn : Host.Turn; begin
          require (Host.try_begin_turn (self.port, False, work_turn), "Exact work Turn");
          self.work_calls := self.work_calls + 1;
          self.work (self.work_data);
          Host.end_turn (work_turn);
        end;
        Host.progress_after_return (self.port);
      end if;
      if (mask / 4) mod 2 = 1 then
        self.session_dispatch (self.session_fd, self.session_events, self.session_data);
      end if;
      Host.progress_after_return (self.port);
      if Host.snapshot (self.port).phase = C.Host_Returned_Stop then
        declare retirement_turn : Host.Turn; begin
          require (Host.try_begin_turn (self.port, True, retirement_turn), "Binding retirement Turn");
          Host.progress_retirement (self.port, retirement_turn);
          Host.end_turn (retirement_turn);
        end;
        Host.progress_after_return (self.port);
      end if;
    end pump;

    procedure capture_scene (index : Interfaces.C.int) is
      deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10);
      completed, matches : Interfaces.C.int;
    begin
      loop
        require (capture (self.context, index) = 0, "Start one owned compositor capture");
        loop
          pump;
          completed := captured (self.context, index);
          require (completed in 0 .. 1, "Compositor capture completion");
          exit when completed = 1;
          require (Ada.Real_Time.Clock < deadline, "Compositor capture deadline");
        end loop;
        matches := capture_matches (self.context, index);
        require (matches in 0 .. 1, "Captured scene classification");
        exit when matches = 1;
        require (Ada.Real_Time.Clock < deadline, "Expected compositor scene deadline");
      end loop;
    end capture_scene;

    procedure run_wheel is
    begin
      for stage in Interfaces.C.int range 0 .. (if clipped_hit then 3 else 2) loop
        declare
          deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10);
          state, result : Interfaces.C.int;
          accepted : Boolean := False;
        begin
          require (scroll_input_request (self.context, stage, (if clipped_hit then 4 elsif scroll_negative then 1 elsif scroll_clipping then 2 else 0)) = 0, "One bounded native wheel stage");
          loop
            pump;
            state := wheel_fence (self.context, 0);
            require (state in 1 .. 4, "Owned wheel delivery fence");
            if state = 2 then
              declare permit : Host.Turn; begin
                require (Host.try_begin_turn (self.port, False, permit), "Wheel HOST sync Turn");
                require (wheel_fence (self.context, 1) = 3, "HOST sync after CONTROL receipt");
                Host.end_turn (permit);
              end;
              Host.progress_after_return (self.port);
            end if;
            exit when state = 4;
            require (Ada.Real_Time.Clock < deadline, "Wheel delivery deadline");
          end loop;
          for attempt in 1 .. 64 loop
            require (capture (self.context, 1) = 0, "One bounded wheel capture");
            loop
              pump;
              result := captured (self.context, 1);
              require (result in 0 .. 1, "Wheel capture completion");
              exit when result = 1;
              require (Ada.Real_Time.Clock < deadline, "Wheel capture deadline");
            end loop;
            result := wheel_sample (self.context, stage);
            require (result in 0 .. 1, "Unambiguous contained wheel motif");
            require (self.actions = 0 and then self.pending and then window.is_visible
              and then qualify (self.key, self'Address) = C.Current
              and then Host.snapshot (self.port).phase = C.Host_Running,
              "Native wheel preserves pending menu without selection");
            accepted := result = 1;
            exit when accepted;
            require (Ada.Real_Time.Clock < deadline, "Automatic wheel publication deadline");
          end loop;
          require (accepted and then Ada.Real_Time.Clock < deadline,
            "Automatic wheel publication within capture and time budget");
          if scroll_clipping or else clipped_hit then
            declare scale : constant Guiyom.Scale_Set := window.get_scales; begin
              require (scale.display_scale.numerator = 1 and then scale.display_scale.denominator = 1,
                "Pinned unit display scale for viewport boundary");
              Ada.Text_IO.Put_Line ("SWAY_CLIP_SCALE stage=" & Interfaces.C.int'Image (stage)
                & " display=1/1 flat=1 back=0");
              Ada.Text_IO.Flush;
            end;
          end if;
          if clipped_hit then
            require (self.action_attempts = 0, "Clipped negative path has no callback attempt");
            Ada.Text_IO.Put_Line ("SWAY_CLIPPED_CONFIRMED stage=" & Interfaces.C.int'Image (stage)
              & " attempts=0 effects=0 pending=1 visible=1 current=1");
            Ada.Text_IO.Flush;
          end if;
          if scroll_negative and then stage > 0 then
            Ada.Text_IO.Put_Line ("SWAY_NEGATIVE_CONFIRMED stage=" & Interfaces.C.int'Image (stage)
              & " actions=0 pending=1 visible=1 current=1");
            Ada.Text_IO.Flush;
          end if;
        end;
      end loop;
    end run_wheel;

    procedure run_press_stage (stage : Interfaces.C.int) is
      deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10);
      state, result : Interfaces.C.int;
      accepted : Boolean := False;
    begin
      require (press_request (self.context, stage) = 0, "One bounded native press routing stage");
      loop
        pump;
        state := wheel_fence (self.context, 0);
        require (state in 1 .. 4, "Native press delivery fence state");
        if state = 2 then
          declare permit : Host.Turn; begin
            require (Host.try_begin_turn (self.port, False, permit), "Press HOST delivery Turn");
            require (wheel_fence (self.context, 1) = 3, "HOST and APP delivery fences admitted");
            Host.end_turn (permit);
          end;
          Host.progress_after_return (self.port);
        end if;
        exit when state = 4;
        require (Ada.Real_Time.Clock < deadline, "Press routing delivery deadline");
      end loop;
      for attempt in 1 .. 64 loop
        if stage in 1 .. 2 then
          require (capture (self.context, 1) = 0, "Pressed appearance capture");
          loop
            pump;
            result := captured (self.context, 1);
            require (result in 0 .. 1, "Pressed capture completion");
            exit when result = 1;
            require (Ada.Real_Time.Clock < deadline, "Pressed capture deadline");
          end loop;
        end if;
        result := press_sample (self.context, stage);
        require (result in 0 .. 1, "Exact pressed appearance or routing receipt");
        accepted := result = 1;
        exit when accepted;
        require (Ada.Real_Time.Clock < deadline, "Pressed appearance deadline");
      end loop;
      require (accepted and then Ada.Real_Time.Clock < deadline, "Bounded press routing stage");
      require (self.actions = 0 and then self.action_attempts = 0, "No Action attempt during press routing");
    end run_press_stage;

    procedure check_pressed_owner is
      use type Guiyom.Window_Handle;
    begin
      require (Host.snapshot (self.port).phase = C.Host_Running
        and then Host.snapshot (self.port).first_failure = 0
        and then not Host.snapshot (self.port).failure_pending
        and then qualify (self.key, self'Address) = C.Current
        and then pressed_live (self.context) = 1
        and then self.retirements = 0 and then self.returns = 0
        and then not Host.snapshot (target).detached_after_return
        and then window.get_handle = held_handle
        and then self.actions = 0 and then self.action_attempts = 0,
        "Exact retained pressed target without sticky failure");
    end check_pressed_owner;

    function observed_ready (fd : Guiyom.Session.Descriptor) return Boolean is
      result : constant Interfaces.C.int := fd_ready (self.context, Interfaces.C.int (fd));
    begin
      require (result in 0 .. 1, "Valid owned readiness, never a failed poll");
      return result = 1;
    end observed_ready;

    procedure drain_pressed_session (name : String; count : out Natural) is
      deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10);
    begin
      count := 0;
      while observed_ready (self.session_fd) loop
        require (count < 512 and then Ada.Real_Time.Clock < deadline,
          "Bounded outcome-driven Session drain");
        self.session_dispatch (self.session_fd, self.session_events, self.session_data);
        count := count + 1;
        check_pressed_owner;
      end loop;
      require (Ada.Real_Time.Clock < deadline, "Session drain completion deadline");
      Ada.Text_IO.Put_Line ("SWAY_PRESSED_DRAIN name=" & name & " count="
        & Natural'Image (count) & " ready=0 work=" & Natural'Image (self.work_calls));
      Ada.Text_IO.Flush;
    end drain_pressed_session;

    procedure hold_pressed_release is
      count : Natural;
      settled : Boolean := False;
      deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10);
    begin
      held_handle := window.get_handle;
      check_pressed_owner;
      drain_pressed_session ("initial", count);
      -- One real installed work callback is mandatory even when its fd is idle.
      -- Its source-pinned staging flush precedes the final empty Session proof.
      for round in 1 .. 64 loop
        declare permit : Host.Turn; begin
          require (Host.try_begin_turn (self.port, False, permit), "Quiescence work Turn");
          self.work_calls := self.work_calls + 1;
          self.work (self.work_data);
          Host.end_turn (permit);
        end;
        Host.progress_after_return (self.port);
        check_pressed_owner;
        Ada.Text_IO.Put_Line ("SWAY_PRESSED_WORK count=" & Natural'Image (self.work_calls));
        Ada.Text_IO.Flush;
        drain_pressed_session ("quiesce", count);
        settled := not observed_ready (self.command_fd) and then not observed_ready (self.session_fd);
        exit when settled;
        require (Ada.Real_Time.Clock < deadline, "Quiescence deadline");
      end loop;
      require (settled and then Ada.Real_Time.Clock < deadline, "Positive joint quiescence");
      held_work := self.work_calls;
      Ada.Text_IO.Put_Line ("SWAY_PRESSED_QUIET work=" & Natural'Image (held_work)
        & " handle=" & Guiyom.Window_Handle'Image (held_handle) & " session=0 command=0");
      Ada.Text_IO.Flush;
      require (pressed_hold (self.context) = 0, "Hold only post-press release");
      pressed_held := True;
      loop
        pump;
        declare ready : constant Interfaces.C.int := pressed_ready (self.context); begin
          require (ready in 0 .. 1, "Held release barrier refuses native errors");
          exit when ready = 1;
        end;
        require (Ada.Real_Time.Clock < deadline, "Materialize held release deadline");
      end loop;
      check_pressed_owner;
      require (self.work_calls = held_work, "No work after release request");
      Ada.Text_IO.Put_Line ("SWAY_PRESSED_BARRIER pending=1 work=" & Natural'Image (held_work));
      Ada.Text_IO.Flush;
    end hold_pressed_release;

    procedure consume_pressed_release is
      count : Natural;
    begin
      check_pressed_owner;
      require (not window.is_visible and then pressed_held, "Dismiss before original release dispatch");
      drain_pressed_session ("hidden", count);
      require (self.work_calls = held_work, "Hidden Session drain invokes no HOST work");
      Ada.Text_IO.Put_Line ("SWAY_PRESSED_PREQUEUE ready=0 hidden=1 native=1 work="
        & Natural'Image (held_work));
      Ada.Text_IO.Flush;
      declare permit : Host.Turn; begin
        require (Host.try_begin_turn (self.port, False, permit), "Held release dispatch Turn");
        require (pressed_dispatch (self.context) = 0, "Original native release callback");
        Host.end_turn (permit);
      end;
      Host.progress_after_return (self.port);
      check_pressed_owner;
      require (self.work_calls = held_work and then observed_ready (self.session_fd),
        "Source-qualified release admission has positive readiness");
      Ada.Text_IO.Put_Line ("SWAY_PRESSED_ENQUEUED ready=1 hidden=1 native=1 work="
        & Natural'Image (held_work));
      Ada.Text_IO.Flush;
      drain_pressed_session ("release", count);
      check_pressed_owner;
      require (count > 0 and then self.work_calls = held_work and then not window.is_visible,
        "Admitted release completed before native or facade destruction");
      Ada.Text_IO.Put_Line ("SWAY_PRESSED_CONSUMED count=" & Natural'Image (count)
        & " ready=0 hidden=1 native=1 attempts=0 effects=0 work=" & Natural'Image (held_work));
      Ada.Text_IO.Flush;
      require (finish_hold (self.context) = 0, "Return sole private barrier queue");
      pressed_held := False;
    end consume_pressed_release;

    procedure witness_keyboard (phase : Interfaces.C.int) is
      deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10);
      completed : Interfaces.C.int;
    begin
      require (key_witness (self.context, phase) = 0, "Start exact app keyboard witness");
      loop
        pump;
        completed := key_witness_done (self.context, phase);
        require (completed in 0 .. 1, "App keyboard focus and ordered key pair");
        exit when completed = 1;
        require (Ada.Real_Time.Clock < deadline, "App keyboard witness deadline");
      end loop;
    end witness_keyboard;

    procedure progress_target is
      permit : Host.Turn;
    begin
      require (Host.try_begin_turn (self.port, False, permit), "Target retirement Turn");
      Host.progress_target_retirement (self.port, permit, target, self.key);
      Host.end_turn (permit);
      Host.progress_after_return (self.port);
    end progress_target;
  begin
    self.allow_stale_effects := live_deactivate;
    self.context := native_open (Interfaces.C.To_C (socket_name), Interfaces.C.To_C (artifact_directory),
      (if buffer_retirement then 1 else 0), (if scroll_model then 1 else 0));
    require (self.context /= System.Null_Address, "Owned isolated protocol clients");
    declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10); begin
      loop
        pump;
        exit when native_ready (self.context) = 1;
        require (Ada.Real_Time.Clock < deadline, "Committed text-input/IME activation deadline");
      end loop;
    end;
    require (native_active (self.context) = 1 and then native_pointer (self.context) = 1
      and then native_argb (self.context) = 1, "Actual committed host capabilities");
    capture_scene (0);
    if pointer_select or else late_input or else buffer_retirement or else scroll_sentinel or else pressed_model then witness_keyboard (1); end if;
    identity := (self'Address, 1, 1);
    okay (Host.create_provider (owner, native_display (self.context), native_seat (self.context),
      identity, install'Access, self.port, native_compositor (self.context),
      (kind => C.Default_Queue), native_shm (self.context), True));
    okay (Guiyom.Default_Runtime.initialize (profile_owner));
    okay (Guiyom.Runtime.initialize (runtime, Host.get_provider (owner),
      Guiyom.Runtime.get_rendering_profile (Guiyom.Default_Runtime.get_runtime (profile_owner).all)));
    Guiyom.Session.initialize (session, runtime);
    Guiyom.Session.register_event_sources (session, self'Address, register_session'Access);
    require (Host.is_bound (self.port) and then self.source_live and then self.session_source_live,
      "Public host and Session registration");
    self.key := (identity, 1, native_epoch (self.context), native_request (self.context));
    require (self.key.activation_epoch /= 0 and then self.key.request /= 0,
      "Fresh committed context-correlated host request");
    self.pending := True;
    Host.prepare_content_target (target, self.key, self'Address, return_target'Access,
      qualify'Access, assign_role'Access, retire_role'Access, (240, 192));
    model := Guiyom.Menus.create;
    if scroll_model then
      require (not scroll_select or else expected_id in 1 .. 256, "Bounded independent expected identity");
      for id in actions'Range loop
        payloads (id) := (self'Address, id);
        actions (id) := Guiyom.Actions.create ("Item" & Positive'Image (id),
          scroll_action'Access, payloads (id)'Address, scroll_destroyed'Access);
        Guiyom.Actions.retain (actions (id).all);
        if id > 256 then Guiyom.Actions.set_enabled (actions (id).all, False); end if;
      end loop;
      for id in 1 .. 256 loop
        Guiyom.Menus.append_item (model.all, "Item" & Positive'Image (id), actions (id));
        if id = 1 or else id = 128 then
          declare disabled_id : constant Positive := (if id = 1 then 257 else 258); begin
            Guiyom.Menus.append_item (model.all, "Disabled" & Positive'Image (disabled_id),
              actions (disabled_id));
            Guiyom.Menus.append_separator (model.all);
          end;
        end if;
      end loop;
    else
      item := Guiyom.Actions.create ("Choose item", action'Access, self'Address, destroyed'Access);
      Guiyom.Actions.retain (item.all);
      Guiyom.Menus.append_item (model.all, "Choose item", item);
    end if;
    declare permit : aliased Host.Turn; begin
      require (Host.try_begin_turn (self.port, False, permit), "Public Menu construction Turn");
      declare view : aliased Host.Creation_View :=
        Host.borrow_creation_qualification (self.port, permit, target);
      begin
        window := MV.create_window (session'Unchecked_Access, model, (240, 192),
          "Sway public host menu",
          overflow => (if scroll_model then MV.Scroll_Overflow else MV.Reject_Overflow),
          qualification => view'Access);
      end;
      Host.end_turn (permit);
      Host.progress_after_return (self.port);
    end;
    Guiyom.Menus.destroy (model);
    definition.palette.background := Guiyom.COLOR_WHITE;
    definition.palette.item_fg := [others => Guiyom.COLOR_BLACK];
    if scroll_select or else pressed_model or else clipped_hit then
      definition.palette.focus_ring := (255, 0, 255, 255);
      definition.metrics.focus_ring_width := 2;
      definition.metrics.control_corner_radius := 0;
    end if;
    if scroll_sentinel then
      definition.palette.divider := (0, 255, 0, 255);
      definition.palette.item_fg (Guiyom.Theme.Disabled) := (0, 255, 255, 255);
      definition.palette.item_bg := [others => Guiyom.COLOR_WHITE];
    end if;
    if pressed_model then
      definition.palette.item_bg := [others => Guiyom.COLOR_WHITE];
      definition.palette.item_bg (Guiyom.Theme.Pressed) := (255, 255, 0, 255);
    end if;
    window.set_theme (definition);
    window.set_visible (True);
    capture_scene (1);
    if scroll_select or else pressed_model or else clipped_hit then
      -- Caller semantics only: never native keyboard input or Activate_Current.
      require (MV.navigate (window, (if reveal_id <= 128 then MV.First_Item else MV.Last_Item)),
        "Public finite-list initial reveal");
      for step in 1 .. (if reveal_id <= 128 then reveal_id - 1 else 256 - reveal_id) loop
        require (MV.navigate (window, (if reveal_id <= 128 then MV.Next_Item else MV.Previous_Item)),
          "Public finite-list reveal skips disabled rows and separators");
      end loop;
      declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10); begin
        loop
          capture_scene (1);
          declare ready : constant Interfaces.C.int := focus_capture_ready (self.context); begin
            require (ready in 0 .. 1, "Captured cue classification");
            exit when ready = 1;
          end;
          require (Ada.Real_Time.Clock < deadline, "Complete captured focus cue deadline");
        end loop;
      end;
    end if;
    if clipped_hit then
      Ada.Text_IO.Put_Line ("SWAY_CLIPPED_IDENTITY expected=3 first=1 next=2");
      Ada.Text_IO.Flush;
    end if;
    require (self.assignments = 1 and then self.actions = 0 and then self.pending
      and then qualify (self.key, self'Address) = C.Current,
      "Real mapped menu still has exact current authority");
    if compositor_loss then
      require (window.is_visible and then self.retirements = 0 and then self.returns = 0,
        "Owned loss armed only with live target");
      loss_armed := True;
      require (arm_loss (self.context) = 0, "Publish exact owned-compositor loss readiness");
      declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10); begin
        while not loss_observed loop
          pump;
          require (Ada.Real_Time.Clock < deadline, "Actual owned-compositor loss deadline");
        end loop;
      end;
      -- This attempts only known-pending retirement; no terminal receipt exists.
      pump;
      require (not Host.snapshot (self.port).terminal_disposal
        and then not Host.snapshot (self.port).native_settled
        and then not Host.snapshot (target).detached_after_return
        and then self.retirements = 0 and then self.returns = 0
        and then self.actions = 0 and then loss_state (self.context) = transport_error,
        "Transport error alone retains exact native target");
      self.pending := False;
      Ada.Text_IO.Put_Line ("SWAY_LOSS_PENDING error="
        & Interfaces.C.int'Image (transport_error) & " role_retired=0 target_returned=0");
    elsif live_deactivate then
      require (window.is_visible and then native_active (self.context) = 1,
        "Real popup remains live before deactivation request");
      deactivation_armed := True;
      Ada.Text_IO.Put_Line ("SWAY_LIVE_DEACTIVATE_REQUEST");
      require (deactivate (self.context) = 0, "App disables context while popup is live");
      declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10); begin
        loop
          pump;
          if deactivation_revoked and then not Host.snapshot (target).detached_after_return then
            progress_target;
          end if;
          exit when deactivation_revoked and then Host.snapshot (target).detached_after_return;
          require (Ada.Real_Time.Clock < deadline, "Live deactivation and target retirement deadline");
        end loop;
      end;
      require (native_active (self.context) = 0 and then native_request (self.context) = 0
        and then qualify (self.key, self'Address) = C.Stale
        and then self.actions = 0 and then self.stale_effects = 0,
        "Committed stale context refuses fresh request and effects");
      -- No Dismiss/Hide/destroy can cause this restoration.
      capture_scene (2);
      Ada.Text_IO.Put_Line ("SWAY_LIVE_WITHDRAW facade_visible="
        & Boolean'Image (window.is_visible) & " detached=TRUE");
      Guiyom.Actions.execute (item.all);
      require (self.stale_effects = 1 and then self.actions = 0,
        "Retained Action rejects old context before facade destruction");
    elsif buffer_retirement then
      witness_keyboard (2);
      declare permit : Host.Turn; begin
        require (Host.try_begin_turn (self.port, False, permit), "Mapped-buffer default fence Turn");
        require (begin_buffer_fence (self.context) = 0, "Fence mapped original SHM with foreign IDs frozen");
        Host.end_turn (permit);
        Host.progress_after_return (self.port);
      end;
      declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10); begin
        loop
          pump;
          require (buffer_fenced (self.context) in 0 .. 1, "Mapped-buffer fence state");
          exit when buffer_fenced (self.context) = 1;
          require (Ada.Real_Time.Clock < deadline, "Mapped-buffer default fence deadline");
        end loop;
      end;
      require (self.retirements = 0 and then self.returns = 0 and then self.actions = 0,
        "Mapped-buffer fence retains current target");
      declare permit : Host.Turn; begin
        require (Host.try_begin_turn (self.port, False, permit), "Exact buffer hold/revocation Turn");
        require (hold_buffer (self.context, self.key.activation_epoch, self.key.request) = 0,
          "Hold default queue and invalidate exact buffer request");
        buffer_armed := True;
        Host.revoke_target (self.port, permit, target, self.key);
        self.pending := False;
        require (self.retirements = 1 and then self.returns = 0, "First role consumed");
        Host.end_turn (permit);
        Host.progress_after_return (self.port);
      end;
      Ada.Text_IO.Put_Line ("SWAY_BUFFER_ROLE_RETURNED target_returned=0");
      Ada.Text_IO.Flush;
      progress_target;
      require (self.returns = 0 and then not Host.snapshot (target).return_attempted,
        "Common native outer return precedes buffer settlement");
      Ada.Text_IO.Put_Line ("SWAY_BUFFER_NATIVE_RETURNED target_returned=0");
      Ada.Text_IO.Flush;
      progress_target;
      require (self.returns = 0 and then not Host.snapshot (target).return_attempted,
        "Nonvacuous busy/hold gate after both native outer returns");
      Ada.Text_IO.Put_Line ("SWAY_BUFFER_PRE_RELEASE_HELD target_returned=0");
      Ada.Text_IO.Flush;
      declare permit : Host.Turn; begin
        require (Host.try_begin_turn (self.port, False, permit), "Arm post-native buffer barrier Turn");
        require (arm_buffer_barrier (self.context) = 0, "Post-destroy same-HOST barrier authority");
        Host.end_turn (permit);
        Host.progress_after_return (self.port);
      end;
      declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10); begin
        while not buffer_delivered loop
          pump;
          require (Ada.Real_Time.Clock < deadline, "Actual held buffer release deadline");
        end loop;
      end;
      require (finish_hold (self.context) = 0, "Consume empty buffer barrier queue");
      progress_target;
      require (self.returns = 1 and then Host.snapshot (target).detached_after_return
        and then self.actions = 0 and then self.stale_effects = 0,
        "Only callback outer return enables exact target settlement");
      Ada.Text_IO.Put_Line ("SWAY_BUFFER_TARGET_RETURNED count=1");
      Ada.Text_IO.Flush;
    elsif late_input then
      witness_keyboard (2);
      declare permit : Host.Turn; begin
        require (Host.try_begin_turn (self.port, False, permit), "Exact late-input hold Turn");
        require (begin_late (self.context) = 0, "Queue captured-row input behind private barrier");
        late_armed := True;
        Host.end_turn (permit);
      end;
      declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10); begin
        while not late_delivered loop
          pump;
          require (Ada.Real_Time.Clock < deadline, "Actual late native input deadline");
        end loop;
      end;
      require (finish_hold (self.context) = 0, "Consume empty test-only barrier queue");
      require (self.actions = 0 and then self.stale_effects = 0,
        "Native rejection without synthetic Action probe");
    elsif pointer_select then
      witness_keyboard (2);
      if clipped_hit then run_wheel; end if;
      require (window.is_visible and then self.actions = 0,
        "App receives keys while menu remains live");
      require (select_captured_row (self.context) = 0, "Real captured-row pointer injection");
      declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10); begin
        loop
          pump;
          require (self.actions <= 1, "No duplicate pointer Action");
          exit when self.actions = 1 and then not window.is_visible;
          require (Ada.Real_Time.Clock < deadline, "Actual pointer selection deadline");
        end loop;
      end;
      require (not self.pending, "Selection consumes request once");
      if scroll_select or else clipped_hit then
        require (self.observed_id = reveal_id, "Actual callback identity equals independent expected Action");
        Ada.Text_IO.Put_Line ("SWAY_SCROLL_SELECTED expected=" & Natural'Image (reveal_id)
          & " observed=" & Natural'Image (self.observed_id) & " count=1 hidden=1");
      end if;
    else
      if pressed_model then
        witness_keyboard (2);
        for stage in Interfaces.C.int range 0 .. 2 loop run_press_stage (stage); end loop;
      end if;
      if scroll_sentinel then
        witness_keyboard (2);
        run_wheel;
      end if;
      if press_late then hold_pressed_release; end if;
      require (MV.navigate (window, MV.Dismiss), "Explicit menu cancellation");
      self.pending := False;
      require (not window.is_visible and then self.actions = 0, "Cancellation selects nothing");
      if pressed_model then
        Ada.Text_IO.Put_Line ("SWAY_PRESS_DISMISS visible=0 attempts=0 effects=0");
        Ada.Text_IO.Flush;
      end if;
    end if;
    if press_late then consume_pressed_release; end if;
    if not live_deactivate and then not compositor_loss and then not late_input and then not buffer_retirement then
      declare permit : Host.Turn; begin
        require (Host.try_begin_turn (self.port, False, permit), "Exact revocation Turn");
        Host.revoke_target (self.port, permit, target, self.key);
        Host.end_turn (permit);
        Host.progress_after_return (self.port);
      end;
    end if;
    window.destroy;
    if compositor_loss then
      require (loss_state (self.context) = transport_error
        and then not Host.snapshot (self.port).turn_active,
        "Irreversible callback quiescence with borrowed display still live");
      Host.acknowledge_terminal_disposal (self.port, (identity, True, True));
      Ada.Text_IO.Put_Line ("SWAY_TERMINAL_AUTHORITY callbacks_returned=TRUE displays_live=TRUE");
    end if;
    if live_deactivate then
      Guiyom.Actions.execute (item.all);
      require (self.stale_effects = 2 and then self.actions = 0,
        "Retained Action rejects old context after facade destruction");
    end if;
    -- Retire before the third witness; keep the real app input context active.
    declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10); begin
      while not Host.snapshot (target).detached_after_return loop
        pump;
        if not compositor_loss and then not Host.snapshot (target).detached_after_return then
          progress_target;
        end if;
        require (Ada.Real_Time.Clock < deadline, "Target release before keyboard witness");
      end loop;
    end;
    if press_cancel then
      require (self.retirements = 1 and then self.returns = 1 and then self.action_attempts = 0,
        "Actual target retirement precedes native release");
      Ada.Text_IO.Put_Line ("SWAY_PRESS_RETIRED role=1 target=1 attempts=0");
      Ada.Text_IO.Flush;
      capture_scene (2);
      run_press_stage (3);
      press_routing_ok := press_app_buttons (self.context) = 0;
      -- A routing failure is latched now; complete bounded owned cleanup before
      -- reporting failure, rather than disconnecting a pressed IME abruptly.
    end if;
    if pointer_select or else late_input or else buffer_retirement or else scroll_sentinel or else pressed_model then witness_keyboard (3); end if;
    if not compositor_loss then
      if not live_deactivate then
        require (deactivate (self.context) = 0, "Real text-input disable/commit");
      end if;
      declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10); begin
        loop
          pump;
          if not Host.snapshot (target).detached_after_return then progress_target; end if;
          exit when Host.snapshot (target).detached_after_return and then native_active (self.context) = 0;
          require (Ada.Real_Time.Clock < deadline, "Actual deactivation and target release deadline");
        end loop;
      end;
    end if;
    require (Host.snapshot (target).return_result = C.Target_Consumed and then self.returns = 1
      and then self.retirements = 1 and then self.actions = (if pointer_select then 1 else 0),
      "Exact native and outer-return target retirement");
    if not compositor_loss then
      if not live_deactivate then capture_scene (2); end if;
      require (verify_capture (self.context) = 0, "Captured baseline/menu/restored compositor output");
    end if;
    if scroll_model then
      for id in actions'Range loop Guiyom.Actions.release (actions (id)); end loop;
    else
      Guiyom.Actions.release (item);
    end if;
    declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10); begin
      while self.action_destroyed /= (if scroll_model then 258 else 1) loop
        pump;
        require (Ada.Real_Time.Clock < deadline, "Action lifetime settlement deadline");
      end loop;
    end;
    Host.request_stop (self.port);
    Host.progress_after_return (self.port);
    declare deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10); begin
      while not Host.snapshot (self.port).native_settled loop
        pump;
        require (Ada.Real_Time.Clock < deadline, "Binding retirement deadline");
      end loop;
    end;
    self.source_live := False;
    self.work := null;
    self.work_data := System.Null_Address;
    self.command_fd := Guiyom.Session.INVALID_DESCRIPTOR;
    Host.acknowledge_removal (self.port, (identity, True, True, False));
    require (not Host.is_bound (self.port), "Caller-owned poll entry removed after quiescence");
    self.session_source_live := False;
    self.session_dispatch := null;
    self.session_data := System.Null_Address;
    self.session_fd := Guiyom.Session.INVALID_DESCRIPTOR;
    Guiyom.Session.finalize (session);
    okay (Guiyom.Runtime.shutdown (runtime));
    okay (Guiyom.Runtime.finalize (runtime));
    okay (Guiyom.Default_Runtime.finalize (profile_owner));
    okay (Host.destroy_provider (owner));
    require (self.actions = (if pointer_select then 1 else 0)
      and then self.stale_effects = (if live_deactivate then 2 else 0),
      "Exact successful and rejected effects after owner shutdown");
    if pointer_select or else late_input or else buffer_retirement or else scroll_sentinel or else pressed_model then
      require (key_witness_done (self.context, 3) = 1, "App focus preserved through shutdown");
    end if;
    Ada.Text_IO.Put_Line ("SWAY_ACTIONS count=" & Natural'Image (self.actions)
      & " destroyed=" & Natural'Image (self.action_destroyed)
      & " stale_rejected=" & Natural'Image (self.stale_effects));
    if clipped_hit then
      require (self.action_attempts = 1 and then self.actions = 1 and then self.observed_id = 3,
        "Clipped visible fragment selects exact Action once through finalization");
      Ada.Text_IO.Put_Line ("SWAY_CLIPPED_FINAL attempts=1 effects=1 observed=3");
      Ada.Text_IO.Flush;
    end if;
    if pressed_model then
      press_routing_ok := press_routing_ok and then press_app_buttons (self.context) = 0
        and then self.action_attempts = 0;
      Ada.Text_IO.Put_Line ("SWAY_PRESS_FINAL app_buttons=" & Interfaces.C.int'Image (press_app_buttons (self.context))
        & " attempts=" & Natural'Image (self.action_attempts) & " effects=" & Natural'Image (self.actions));
      Ada.Text_IO.Flush;
    end if;
    require (can_close (self.context) = 1, "Native host children and captures settled");
    require (native_close (self.context) = 0, "Host-owned protocol clients closed");
    self.context := System.Null_Address;
    require (press_routing_ok, "Post-cancellation native release must not reach owned APP or trigger an Action");
    Ada.Text_IO.Put_Line (if compositor_loss then "PASS sway-public-host compositor-loss default"
      elsif live_deactivate then "PASS sway-public-host live-deactivate default"
      elsif scroll_select then "PASS sway-public-host scroll-select default"
      elsif scroll_wheel then "PASS sway-public-host scroll-wheel default"
      elsif scroll_negative then "PASS sway-public-host scroll-negative default"
      elsif scroll_clipping then "PASS sway-public-host scroll-clipping default"
      elsif clipped_hit then "PASS sway-public-host clipped-hit default"
      elsif press_late then "PASS sway-public-host press-late default"
      elsif press_cancel then "PASS sway-public-host press-cancel default"
      elsif pointer_select then "PASS sway-public-host pointer-select-focus default"
      elsif late_input then "PASS sway-public-host late-input default"
      elsif buffer_retirement then "PASS sway-public-host buffer-retirement default"
      else "PASS sway-public-host capture-cancel default");
    Ada.Text_IO.Flush;
  exception
    when failure : others =>
      -- Preserve uncertain owner storage. The external bounded supervisor owns
      -- process settlement; a failure is never evidence of safe reclamation.
      begin
        if self.context /= System.Null_Address then save_diagnostic (self.context); end if;
        Ada.Text_IO.Put_Line ("FAIL sway-public-host " & Ada.Exceptions.Exception_Information (failure));
        Ada.Text_IO.Flush;
      exception when others => null; end;
      GNAT.OS_Lib.OS_Exit (87);
  end run;
end Sway_Host_Probe;

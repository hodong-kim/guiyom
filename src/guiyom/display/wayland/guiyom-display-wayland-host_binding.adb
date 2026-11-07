with Ada.Unchecked_Deallocation;
with Guiyom.Widget.Window.Construction;
-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System.Address_To_Access_Conversions;
with Guiyom.Display_Commands.Channel;
with Guiyom.Display_Channels;

package body Guiyom.Display.Wayland.Host_Binding is
  use type Clair.Status.Code;
  use type Guiyom.Display_Factory.Instance_Access;
  use type Interfaces.C.int;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Display_Channels.Bundle_Access;
  use type Guiyom.Display.Resource_Pool.Preparation_Disposition;

  package Conversions is new System.Address_To_Access_Conversions (Context);
  package Surface_Conversions is new System.Address_To_Access_Conversions (Surface_Context);

  function native_validate (display, seat : System.Address)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_borrowed_pointer_validate";
  function native_shm_validate (display, shm : System.Address)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_borrowed_shm_validate";
  function native_create
    (display, seat, queue, ctx : System.Address; result : out System.Address)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_borrowed_pointer_create";
  procedure native_destroy (input : System.Address; terminal : Interfaces.C.int)
    with Import, Convention => C,
    External_Name => "guiyom_wayland_borrowed_pointer_destroy";
  function display_error (display : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "wl_display_get_error";

  function native_surface_create
    (display, compositor, queue : System.Address; result : out System.Address)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_borrowed_surface_create";
  function allocate_common (fault : Interfaces.C.int) return System.Address
    with Import, Convention => C,
    External_Name => "guiyom_wayland_allocate_surface_state";
  function initialize_common
    (state, compositor, surface, viewporter, fractional, context : System.Address;
     handle : Interfaces.Unsigned_64; fault : Interfaces.C.int)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_initialize_common_surface";
  function retire_common
    (state, surface : System.Address; terminal : Interfaces.C.int)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_retire_roleless_surface";

  function queue_address (queue : Host_Queue_Selection) return System.Address is
    (if queue.kind = Default_Queue then System.Null_Address else queue.address);

  function require_port (host_port : Port) return Context_Access is
  begin
    if host_port.ctx = null or else
       host_port.identity /= Context_Access(host_port.ctx).borrowed_host.config.identity
    then
      raise Program_Error with "Wayland host: invalid or consumed Port";
    end if;
    return Context_Access(host_port.ctx);
  end require_port;

  function create_provider
    (owner : in out Provider_Owner;
     display, seat : System.Address;
     identity : Host_Identity;
     install : Host_Install_Callback;
     host_port : aliased in out Port;
     compositor : System.Address := System.Null_Address;
     queue : Queue_Selection := (kind => Default_Queue);
     shm : System.Address := System.Null_Address;
     shm_argb8888_observed : Boolean := False) return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    if display = System.Null_Address or else seat = System.Null_Address or else
       identity.owner = System.Null_Address or else identity.binding = 0 or else
       identity.registration = 0 or else install = null or else
       host_port.ctx /= null or else
       (queue.kind = Supplied_Queue and then queue.address = System.Null_Address) or else
       ((shm /= System.Null_Address) /= shm_argb8888_observed) or else
       (shm_argb8888_observed and then compositor = System.Null_Address)
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;
    status := Wayland.create_provider (owner);
    if status /= Clair.Status.OK then return status; end if;
    -- No Provider has escaped yet; the configuration never changes after here.
    Provider_Implementation_Access(owner.provider).host_config :=
      (enabled => True, display => display, seat => seat,
       compositor => compositor, shm => shm,
       shm_argb8888_observed => shm_argb8888_observed,
       queue => queue, identity => identity,
       install => install, port => host_port'unchecked_access);
    return Clair.Status.OK;
  end create_provider;

  procedure require_fresh_construction
    (host_port : Port; permit : Turn; preparation : Prepared_Target;
     session : not null Guiyom.Session.Context_Access;
     ctx : not null Context_Access)
  is
    current : constant Host_Release_View := ctx.borrowed_host.receipt.value.snapshot;
  begin
    -- Only existing owner receipts may establish admission. In particular a
    -- detached target may retain the address of an already reclaimed surface.
    -- Reject durable receipt/phase failures before any surface dereference.
    if permit.ctx /= Guiyom.Display_Factory.Instance_Access(ctx) or else permit.incarnation = 0 or else
       permit.incarnation /= current.turn_incarnation or else permit.retirement or else
       current.operation_borrowed or else not current.turn_active or else
       current.retirement_turn or else current.phase /= Host_Running or else
       Boolean(ctx.shutdown_requested) or else not preparation.configured or else
       preparation.invoked or else preparation.construction_active or else
       preparation.return_state.detached_after_return or else
       preparation.return_state.attempted or else preparation.surface = null or else
       preparation.return_state.key.identity /= host_port.identity or else
       session.all'Address /= ctx.anchor_source_session
    then
      raise Program_Error with "Wayland host: target construction lacks exact Turn";
    end if;
    if Boolean(Surface_Context_Access(preparation.surface).admission_closed) then
      raise Program_Error with "Wayland host: target construction lacks exact Turn";
    end if;
  end require_fresh_construction;

  function invoke_qualified_construction
    (qualification : in out Guiyom.Widget.Window.Creation_Qualification'Class;
     witness : Interfaces.Unsigned_64;
     context : not null Guiyom.Session.Context_Access;
     initial_client_size : Guiyom.Size;
     title : String;
     policy : Guiyom.Window_Creation_Policy;
     compose : not null access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size))
    return Guiyom.Widget.Window.Handle
  is
    borrowed_view : Creation_View renames Creation_View(qualification);
    host_port : Port renames borrowed_view.host_port.all;
    permit : Turn renames borrowed_view.permit.all;
    preparation : Prepared_Target renames borrowed_view.preparation.all;
    result : Guiyom.Widget.Window.Handle;
    ctx : constant Context_Access := require_port(host_port);
    current : constant Host_Release_View := ctx.borrowed_host.receipt.value.snapshot;
  begin
    -- Compare the immutable captured witness, not only the current permit in
    -- potentially reused storage. The full constructor below owns all other
    -- currentness checks, native callbacks, operation and transfer settlement.
    if witness = 0 or else witness /= permit.incarnation or else
       witness /= current.turn_incarnation or else permit.ctx /= Guiyom.Display_Factory.Instance_Access(ctx) or else
       permit.retirement or else not current.turn_active or else
       current.retirement_turn
    then
      raise Program_Error with "Wayland host: stale construction qualification Turn";
    end if;
    require_fresh_construction(host_port, permit, preparation, context, ctx);
    if preparation.return_state.kind /= Host_Content or else
       not Surface_Context_Access(preparation.surface).content_enabled or else
       policy /= Guiyom.Window_Creation_Policy'
         (role => Guiyom.Non_Activating_Auxiliary_Window)
    then
      raise Guiyom.Widget.Window.Unsupported_Creation_Policy;
    end if;
    if initial_client_size /= Surface_Context_Access(preparation.surface).content_initial_size then
      raise Constraint_Error with "Wayland host: construction qualification extent mismatch";
    end if;
    -- No catch/translation: Stale/Unsupported host outcomes and exceptional
    -- transfer receipts retain the existing complete constructor semantics.
    result := create_prepared_window
      (host_port, permit, preparation, context, title, compose);
    return result;
  end invoke_qualified_construction;

  procedure initialize_creation_qualification (view : in out Creation_View'Class) is
    host_port : Port renames view.host_port.all;
    permit : Turn renames view.permit.all;
    ctx : constant Context_Access := require_port(host_port);
    current : constant Host_Release_View := ctx.borrowed_host.receipt.value.snapshot;
  begin
    if permit.ctx /= Guiyom.Display_Factory.Instance_Access(ctx) or else permit.incarnation = 0 or else
       permit.incarnation /= current.turn_incarnation or else
       permit.retirement or else not current.turn_active or else
       current.retirement_turn or else current.operation_borrowed or else
       current.phase /= Host_Running or else Boolean(ctx.shutdown_requested)
    then
      raise Program_Error with "Wayland host: qualification borrow lacks exact Turn";
    end if;
    Guiyom.Widget.Window.Construction.initialize_qualification
      (view, invoke_qualified_construction'Access, permit.incarnation);
  end initialize_creation_qualification;

  function borrow_creation_qualification
    (host_port : aliased in out Port;
     permit : aliased in out Turn;
     preparation : aliased in out Prepared_Target) return Creation_View
  is
  begin
    return result : Creation_View
      (host_port'Access, permit'Access, preparation'Access) do
      initialize_creation_qualification(result);
    end return;
  end borrow_creation_qualification;

  procedure free_prepared_surface is new Ada.Unchecked_Deallocation
    (Surface_Context, Surface_Context_Access);

  procedure prepare_target
    (preparation : aliased in out Prepared_Target;
     key : Target_Key;
     token : System.Address; callback : not null Target_Return_Callback) is
  begin
    if preparation.configured or else key.identity.owner = System.Null_Address or else
        key.identity.binding = 0 or else key.identity.registration = 0 or else
        key.target = 0 or else key.activation_epoch = 0 or else key.request = 0 or else
        token = System.Null_Address
    then
      raise Program_Error with "Wayland host: invalid target preparation";
    end if;
    preparation.return_state.key := key;
    preparation.return_state.token := token;
    preparation.return_state.callback := callback;
    preparation.configured := True;
    preparation.surface := Guiyom.Wayland_Host_Storage.Surface_Access
      (Surface_Context_Access'(new Surface_Context));
    Surface_Context_Access(preparation.surface).origin := Host_Selected;
    Surface_Context_Access(preparation.surface).target_return := preparation.return_state'unchecked_access;
  end prepare_target;

  procedure prepare_target
    (preparation : aliased in out Prepared_Target;
     key : Target_Key; token : System.Address;
     callback : not null Target_Return_Callback;
     qualify : not null Host_Target_Qualifier;
     assign_role : not null Host_Role_Assigner;
     retire_role : not null Host_Role_Retirer) is
  begin
    prepare_target(preparation,key,token,callback);
    preparation.return_state.kind := Host_Role;
    preparation.return_state.qualify := qualify;
    preparation.return_state.assign_role := assign_role;
    preparation.return_state.retire_role := retire_role;
  end prepare_target;

  procedure prepare_content_target
    (preparation : aliased in out Prepared_Target;
     key : Target_Key; token : System.Address;
     callback : not null Target_Return_Callback;
     qualify : not null Host_Target_Qualifier;
     assign_role : not null Host_Role_Assigner;
     retire_role : not null Host_Role_Retirer;
     initial_client_size : Guiyom.Size) is
  begin
    if initial_client_size.width = 0 or else initial_client_size.height = 0 or else
       initial_client_size.width > Guiyom.Extent(MAX_RENDER_FRAME_EXTENT) or else
       initial_client_size.height > Guiyom.Extent(MAX_RENDER_FRAME_EXTENT)
    then
      raise Constraint_Error with "Wayland host: invalid fixed content extent";
    end if;
    prepare_target(preparation,key,token,callback,qualify,assign_role,retire_role);
    preparation.return_state.kind := Host_Content;
    Surface_Context_Access(preparation.surface).content_enabled := True;
    Surface_Context_Access(preparation.surface).content_initial_size := initial_client_size;
  end prepare_content_target;

  function can_cancel_unadopted_target (preparation : Prepared_Target) return Boolean is
    state : constant Guiyom.Display.Resource_Pool.Preparation_Disposition :=
      Guiyom.Display.Resource_Pool.disposition(preparation.allocation);
  begin
    return not preparation.construction_active and then
      state in Guiyom.Display.Resource_Pool.Empty |
               Guiyom.Display.Resource_Pool.Caller_Owned;
  end can_cancel_unadopted_target;

  procedure cancel_unadopted_target (preparation : in out Prepared_Target) is
  begin
    if not can_cancel_unadopted_target(preparation) then
      raise Program_Error with "Wayland host: target is not caller-owned";
    end if;
    -- This frees only Guiyom's exact empty local staging allocation. The host
    -- still owns its target and performs any host cleanup outside Guiyom.
    if preparation.surface /= null then
      declare
        specific : Surface_Context_Access :=
          Surface_Context_Access(preparation.surface);
      begin
        free_prepared_surface(specific);
        -- Retain the original owner slot if the existing free raises.
        preparation.surface := Guiyom.Wayland_Host_Storage.Surface_Access(specific);
      end;
    end if;
  end cancel_unadopted_target;

  function snapshot (preparation : Prepared_Target) return Target_View is
  begin
    return
      (allocation => Guiyom.Display.Resource_Pool.disposition(preparation.allocation),
       return_attempted => preparation.return_state.attempted,
       callback_returned => preparation.return_state.callback_returned,
        detached_after_return => preparation.return_state.detached_after_return,
       return_result => preparation.return_state.receipt.result);
  end snapshot;

  function create_prepared_window
    (host_port : in out Port; permit : in out Turn;
     preparation : aliased in out Prepared_Target;
     session : not null Guiyom.Session.Context_Access;
     title : String;
     compose : not null access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size);
     fault_after_for_test : Natural := 0) return Guiyom.Widget.Window.Handle
  is
    ctx : constant Context_Access := require_port(host_port);
    view : Host_Release_View;
    window : Guiyom.Widget.Window.Handle;
    borrowed : Boolean := False;
    policy : Guiyom.Window_Creation_Policy := Guiyom.DEFAULT_WINDOW_CREATION_POLICY;
    qualification : Host_Target_Qualification;
    key : constant Target_Key := preparation.return_state.key;
    -- Capture only the opaque reference here. Checked narrowing reads a tag;
    -- it must wait until durable admission proves the surface is still live.
    prepared_surface : constant Guiyom.Wayland_Host_Storage.Surface_Access :=
      preparation.surface;
    procedure compose_exact
      (widget : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size) is
    begin
      if Surface_Context_Access(preparation.surface).content_enabled then
        size := Surface_Context_Access(preparation.surface).content_initial_size;
      end if;
      compose.all(widget,size);
      if Surface_Context_Access(preparation.surface).content_enabled and then
         size /= Surface_Context_Access(preparation.surface).content_initial_size
      then
        raise Constraint_Error with "Wayland host: composition changed fixed extent";
      end if;
    end compose_exact;
  begin
    require_fresh_construction(host_port, permit, preparation, session, ctx);
    ctx.borrowed_host.receipt.value.try_borrow_operation(False, borrowed);
    if not borrowed then
      raise Program_Error with "Wayland host: target construction operation is busy";
    end if;
    preparation.construction_active := True;
    if Surface_Context_Access(preparation.surface).content_enabled then
      if preparation.return_state.kind /= Host_Content or else
         not ctx.borrowed_host.config.shm_argb8888_observed or else
         ctx.borrowed_host.config.shm = System.Null_Address
      then
        raise Guiyom.Widget.Window.Unsupported_Creation_Policy;
      end if;
      qualification := preparation.return_state.qualify.all
        (preparation.return_state.key,preparation.return_state.token);
      view := ctx.borrowed_host.receipt.value.snapshot;
      if preparation.return_state.key /= key or else preparation.surface /= prepared_surface or else
         view.phase /= Host_Running or else not view.operation_borrowed or else
         not view.turn_active or else permit.ctx /= Guiyom.Display_Factory.Instance_Access(ctx) or else
         permit.incarnation /= view.turn_incarnation or else
         view.retirement_turn or else Boolean(ctx.shutdown_requested) or else
         Boolean(Surface_Context_Access(preparation.surface).admission_closed) or else qualification = Stale
      then
        Surface_Context_Access(prepared_surface).admission_closed := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
        raise Target_Unavailable;
      elsif qualification = Unsupported then
        Surface_Context_Access(prepared_surface).admission_closed := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
        raise Guiyom.Widget.Window.Unsupported_Creation_Policy;
      end if;
      policy := (role => Guiyom.Non_Activating_Auxiliary_Window);
    end if;
    preparation.invoked := True;
    preparation.construction_active := True;
    Guiyom.Display.Resource_Pool.initialize_preparation
      (preparation.allocation, ctx.anchor_source_session, ctx.all'Address,
       ctx.anchor_source_generation, policy,
       Surface_Context_Access(preparation.surface).all'Address,
       Surface_Context_Access(preparation.surface).target_hold'unchecked_access,
       ctx.shutdown_requested'unchecked_access,
        Surface_Context_Access(preparation.surface).admission_closed'unchecked_access, fault_after_for_test,
       fixed_initial_configuration => Surface_Context_Access(preparation.surface).content_enabled);
    window := Guiyom.Widget.Window.Construction.create_measured
      (session, title, policy, compose_exact'access,
       preparation.allocation'access,
       require_fixed_size => Surface_Context_Access(preparation.surface).content_enabled);
    if fault_after_for_test = 10 then
      -- Test-only deterministic revocation after publication, before success.
      request_stop(host_port);
    end if;
    view := ctx.borrowed_host.receipt.value.snapshot;
    if view.phase /= Host_Running or else Boolean(ctx.shutdown_requested) or else
       Boolean(Surface_Context_Access(preparation.surface).admission_closed) then
      begin
        window.destroy;
      exception
        when others =>
          ctx.borrowed_host.receipt.value.uncertain;
          raise;
      end;
      raise Program_Error with "Wayland host: target construction was revoked";
    end if;
    preparation.construction_active := False;
    ctx.borrowed_host.receipt.value.return_operation;
    borrowed := False;
    return window;
  exception
    when others =>
      if borrowed then
        if Guiyom.Display.Resource_Pool.disposition(preparation.allocation) =
           Guiyom.Display.Resource_Pool.Transfer_Unknown
        then
          ctx.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
          ctx.borrowed_host.receipt.value.uncertain;
        end if;
        preparation.construction_active := False;
        ctx.borrowed_host.receipt.value.return_operation;
      end if;
      raise;
  end create_prepared_window;

  function is_bound (host_port : Port) return Boolean is
  begin
    return host_port.ctx /= null;
  end is_bound;

  function snapshot (host_port : Port) return Release_View is
    ctx : constant Context_Access := require_port (host_port);
  begin
    return ctx.borrowed_host.receipt.value.snapshot;
  end snapshot;

  procedure request_stop (host_port : in out Port; failure : Integer := 0) is
    ctx : constant Context_Access := require_port (host_port);
    status : Clair.Status.Code;
  begin
    ctx.borrowed_host.receipt.value.request_stop (failure);
    ctx.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
    -- Existing command wake owner, not a second event loop or host callback.
    status := Guiyom.Display_Commands.Channel.signal_checked
      (ctx.channels.control_consumer.all);
    if status = Clair.Status.OK then
      ctx.borrowed_host.receipt.value.wake_delivered;
    end if;
    -- A failed signal does not consume durable wake/failure demand.
  end request_stop;

  function try_begin_turn
    (host_port : Port; retirement : Boolean; permit : in out Turn) return Boolean
  is
    accepted : Boolean;
    ctx : Context_Access;
  begin
    if permit.ctx /= null or else host_port.ctx = null then return False; end if;
    ctx := require_port (host_port);
    ctx.borrowed_host.receipt.value.begin_turn (retirement, accepted, permit.incarnation);
    if accepted then
      permit.ctx := Guiyom.Display_Factory.Instance_Access(ctx);
      permit.retirement := retirement;
    end if;
    return accepted;
  end try_begin_turn;

  procedure end_turn (permit : in out Turn) is
    ctx : constant Context_Access := Context_Access(permit.ctx);
  begin
    if ctx = null then raise Program_Error with "Wayland host: consumed Turn"; end if;
    ctx.borrowed_host.receipt.value.end_turn (permit.incarnation);
    permit.ctx := null;
    permit.incarnation := 0;
    permit.retirement := False;
  end end_turn;

  procedure request_owner_work (ctx : Context_Access) is
    status : Clair.Status.Code;
    view : constant Host_Release_View := ctx.borrowed_host.receipt.value.snapshot;
  begin
    if view.phase = Host_Running then
      ctx.borrowed_host.receipt.value.request_work;
    elsif view.phase in Host_Stop_Requested | Host_Returned_Stop then
      ctx.borrowed_host.receipt.value.request_stop(0);
    else
      return;
    end if;
    -- Join an already retained host demand without retrying its failed
    -- signal from another settlement in this same outer-return boundary.
    if view.wake_pending then return; end if;
    status := Guiyom.Display_Commands.Channel.signal_checked
      (ctx.channels.control_consumer.all);
    if status = Clair.Status.OK then
      ctx.borrowed_host.receipt.value.wake_delivered;
    else
      fail_wayland_backend(ctx,status);
    end if;
  end request_owner_work;

  procedure forget_pointer_surface (input, surface : System.Address)
    with Import, Convention => C,
    External_Name => "guiyom_wayland_borrowed_pointer_forget_surface";

  procedure close_content_target
    (ctx : Context_Access; res : Guiyom.Display.Window_Resource_Access)
  is
    surface : Surface_Context_Access;
    view : Host_Release_View;
  begin
    if ctx = null or else res = null or else
       not ctx.borrowed_host.config.enabled or else
       res.device_context = System.Null_Address
    then
      raise Program_Error with "Wayland host: content closure lacks exact owner";
    end if;
    surface := Surface_Context_Access(Surface_Conversions.To_Pointer(res.device_context));
    if surface.origin /= Host_Selected or else not surface.content_enabled or else
       not res.construction_prepared or else not res.prepared_fixed_configuration or else
       res.prepared_source_display /= ctx.all'Address or else
       res.prepared_source_session /= ctx.anchor_source_session or else
       res.prepared_source_generation /= ctx.anchor_source_generation or else
       res.prepared_closed /= surface.admission_closed'Unchecked_Access or else
       not Guiyom.Display.is_valid(surface.target_hold) or else
       surface.target_hold.res /= res or else surface.target_return = null or else
       surface.target_return.key.identity /= ctx.borrowed_host.config.identity
    then
      raise Program_Error with "Wayland host: closure is not content-qualified";
    end if;
    view := ctx.borrowed_host.receipt.value.snapshot;
    if not view.turn_active then
      raise Program_Error with "Wayland host: content closure lacks active Turn";
    end if;
    surface.admission_closed := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
    surface.visible_requested := False;
    if ctx.input_state /= System.Null_Address then
      forget_pointer_surface(ctx.input_state,res.native_handle);
    end if;
    -- Never borrow recursively from a qualifier or callback. A native dispatch
    -- callback may close admission, but retirement runs only under the existing
    -- operation. Stop_Requested waits for its actual returned-stop boundary.
    if view.phase = Host_Running and then view.operation_borrowed and then
       not view.retirement_turn
    then
      prepare_host_content_buffer_retirement(ctx.all,res);
    end if;
    request_owner_work(ctx);
  end close_content_target;

  function qualify_content_target
    (ctx : Context_Access; lease : Guiyom.Display.Resource_Lease)
    return Host_Target_Qualification
  is
    surface : Surface_Context_Access;
    target : Host_Target_Return_State_Access;
    key : Host_Target_Key;
    attempt, source : Interfaces.Unsigned_64;
    handle : Guiyom.Window_Handle;
    qualification : Host_Target_Qualification;
    function current_owner return Boolean is
      view : constant Host_Release_View := ctx.borrowed_host.receipt.value.snapshot;
      current : Guiyom.Display.Resource_Lease;
      matches : Boolean;
    begin
      if view.phase /= Host_Running or else Boolean(ctx.shutdown_requested) or else
         Boolean(surface.admission_closed) then
        return False;
      end if;
      if not view.turn_active or else view.retirement_turn or else
         not view.operation_borrowed then
        raise Program_Error with "Wayland host: qualification lacks admitted operation";
      end if;
      if ctx.anchor_source_generation /= source or else surface.target_return /= target or else
         target.key /= key or else lease.res.creation_attempt /= attempt then
        raise Program_Error with "Wayland host: immutable content witness changed";
      end if;
      Guiyom.Display.acquire_resource_lease(ctx.all,handle,current);
      matches := Guiyom.Display.is_valid(current) and then current.res = lease.res;
      if Guiyom.Display.is_valid(current) then
        Guiyom.Display.release(current);
      end if;
      return matches;
    end current_owner;
  begin
    if ctx = null or else not Guiyom.Display.is_valid(lease) or else
       not ctx.borrowed_host.config.enabled or else
       lease.res.device_context = System.Null_Address
    then
      raise Program_Error with "Wayland host: content qualification lacks Resource";
    end if;
    surface := Surface_Context_Access(Surface_Conversions.To_Pointer(lease.res.device_context));
    if surface.origin /= Host_Selected or else not surface.content_enabled or else
       not lease.res.prepared_fixed_configuration or else
       lease.res.prepared_closed /= surface.admission_closed'Unchecked_Access or else
       not Guiyom.Display.supports_resource_creation(ctx.all,lease,
         (role => Guiyom.Non_Activating_Auxiliary_Window))
    then
      raise Program_Error with "Wayland host: content qualification lacks exact preparation";
    end if;
    if Boolean(surface.admission_closed) or else Boolean(ctx.shutdown_requested) then
      return Stale;
    end if;
    target := surface.target_return;
    if target = null or else target.kind /= Host_Content or else
       target.key.identity /= ctx.borrowed_host.config.identity or else
       target.detached_after_return or else target.attempted or else
       target.qualify = null or else not Guiyom.Display.is_valid(surface.target_hold) or else
       surface.target_hold.res /= lease.res or else surface.host_native /= Native_Pending
    then
      raise Program_Error with "Wayland host: content qualification lost attached target";
    end if;
    key := target.key;
    source := ctx.anchor_source_generation;
    attempt := lease.res.creation_attempt;
    handle := Guiyom.Window_Handle
      (Interfaces.Shift_Left(Interfaces.Unsigned_64(lease.res.generation),32) or
       Interfaces.Unsigned_64(lease.res.res_index));
    if not current_owner then return Stale; end if;
    qualification := target.qualify.all(key,target.token);
    if not current_owner then return Stale; end if;
    return qualification;
  end qualify_content_target;

  procedure settle_target_returns (ctx : Context_Access) is
    advanced : Boolean := False;
    procedure settle (res : Guiyom.Display.Window_Resource_Access) is
      surface : Surface_Context_Access;
    begin
      if res = null or else res.device_context = System.Null_Address then return; end if;
      surface := Surface_Context_Access(Surface_Conversions.To_Pointer(res.device_context));
      if surface.origin /= Host_Selected or else surface.target_return = null then return; end if;
      if surface.target_return.role_outer_return_pending and then
         surface.target_return.role_callback_returned
      then
        surface.target_return.role_outer_return_pending := False;
        -- Only an actual newly unblocked phase requests progress. Retained
        -- role callbacks still require explicit readiness, never an auto retry.
        if Boolean(surface.admission_closed) and then
           (not surface.target_return.role_retirement_attempted or else
            surface.target_return.role_retirement.result=Role_Consumed)
        then
          advanced := True;
        end if;
      end if;
      if surface.host_native = Native_Retired_Awaiting_Return then
        if not Boolean(surface.admission_closed) or else
           not Guiyom.Display.is_valid(surface.target_hold)
        then
          raise Program_Error with "Wayland host: native settlement lost exact hold";
        end if;
        surface.host_native := Native_Consumed;
        advanced := True;
      end if;
      if surface.target_return.callback_returned then
        surface.target_return.outer_return_pending := False;
      end if;
      if surface.target_return.attempted and then
         surface.target_return.callback_returned and then
         surface.target_return.receipt.result = Target_Consumed and then
         Guiyom.Display.is_valid(surface.target_hold)
      then
        if surface.host_native /= Native_Consumed then
          raise Program_Error with "Wayland host: target returned before native settlement";
        end if;
        -- Last external receipt access precedes release. The host may reclaim
        -- its preparation only after this whole after-return boundary returns.
        if surface.content_enabled then
          for slot of surface.cache loop
            if slot.busy /= 0 or else Guiyom.Display.is_valid(slot.hold) then
              raise Program_Error with "Wayland host: target return retained content holds";
            end if;
          end loop;
        end if;
        surface.target_return.detached_after_return := True;
        surface.target_return := null;
        Guiyom.Display.release(surface.target_hold);
        advanced := True;
      end if;
    end settle;
    res : Guiyom.Display.Window_Resource_Access;
  begin
    if ctx.borrowed_host.receipt.value.snapshot.turn_active then
      raise Program_Error with "Wayland host: target settlement before return";
    end if;
    if not ctx.target_return_pending then return; end if;
    for slot in ctx.pool'range loop
      ctx.pool_mutex.lock;
      res := ctx.pool(slot).res;
      ctx.pool_mutex.unlock;
      settle(res);
    end loop;
    for slot in 1 .. ctx.deferred_resources.count loop
      settle(ctx.deferred_resources.items(slot));
    end loop;
    ctx.target_return_pending := False;
    if advanced then request_owner_work(ctx); end if;
  end settle_target_returns;

  procedure progress_target
    (ctx : Context_Access; res : Guiyom.Display.Window_Resource_Access;
     close_admission, allow_retry : Boolean)
  is
    surface : Surface_Context_Access;
    procedure reject (message : String) is
    begin
      ctx.borrowed_host.receipt.value.uncertain;
      raise Program_Error with message;
    end reject;
  begin
    if res = null or else res.device_context = System.Null_Address then return; end if;
    surface := Surface_Context_Access(Surface_Conversions.To_Pointer(res.device_context));
    if surface.origin /= Host_Selected or else surface.target_return = null then return; end if;
    if surface.target_return.key.identity /= ctx.borrowed_host.config.identity or else
       surface.target_return.detached_after_return or else
       not Guiyom.Display.is_valid(surface.target_hold) or else
       surface.content_enabled /= (surface.target_return.kind = Host_Content) or else
       surface.target_hold.res /= res
    then
      reject("Wayland host: target retirement lost exact resource ownership");
    end if;
    if close_admission then
      surface.admission_closed := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
    end if;
    if not Boolean(surface.admission_closed) then return; end if;
    if surface.content_enabled then
      -- Revocation can originate in logical retirement or host stop rather than
      -- Show/Hide. Forget the physical pointer owner before its surface proxy
      -- is consumed; do not synthesize a new input epoch or schedule polling.
      surface.visible_requested := False;
      if ctx.input_state /= System.Null_Address then
        forget_pointer_surface(ctx.input_state,res.native_handle);
      end if;
      -- Cleanup detach does not wait for release and does not admit new content.
      -- Exact terminal authority may break retained slot cycles here, including
      -- after role/common consumption. The target self-pin remains authoritative.
      prepare_host_content_buffer_retirement(ctx.all, res);
    end if;
    if surface.host_native = Native_Pending then
      if not surface.content_enabled then
        for slot of surface.cache loop
          if slot.initialized or else slot.wl_buffer /= System.Null_Address or else
             Guiyom.Display.is_valid(slot.hold)
          then
            reject("Wayland host: role-only target has native buffer ownership");
          end if;
        end loop;
      end if;
      if surface.target_return.kind in Host_Role | Host_Content then
        declare
          target : Host_Target_Return_State renames surface.target_return.all;
          view : constant Host_Release_View := ctx.borrowed_host.receipt.value.snapshot;
          mode : Host_Role_Disposal := Role_Live_Protocol;
          status : Interfaces.C.int;
        begin
          if target.role_outer_return_pending then
            if allow_retry and then target.role_retirement_attempted and then
               target.role_retirement.result=Role_Retained
            then
              raise Program_Error with "Wayland host: role retry before outer return";
            end if;
            return;
          end if;
          if ctx.display=System.Null_Address then
            reject("Wayland host: role target lost borrowed display");
          end if;
          if view.terminal_disposal then
            if view.phase/=Host_Returned_Stop or else not view.retirement_turn then
              reject("Wayland host: role target lacks terminal Turn");
            end if;
            mode := Role_Terminal_Local;
          elsif display_error(ctx.display)/=0 then
            return; -- Native connection loss is not terminal lifetime authority.
          end if;
          if target.role_assignment_attempted then
            if target.role_assignment.result=Role_Acquisition_Unknown then
              reject("Wayland host: uncertain assigned role");
            elsif target.role_assignment.result in Role_Acquired | Role_Acquisition_Retained then
              if target.role_assignment.cookie=System.Null_Address or else target.retire_role=null then
                reject("Wayland host: assigned role lost exact retirement owner");
              end if;
              if target.role_retirement_attempted then
                if target.role_retirement.result=Role_Unknown then
                  reject("Wayland host: uncertain role retirement");
                elsif target.role_retirement.result=Role_Retained and then not allow_retry then
                  return;
                end if;
              end if;
              if not target.role_retirement_attempted or else
                 target.role_retirement.result=Role_Retained
              then
                target.role_retirement_attempted := True;
                target.role_callback_returned := False;
                target.role_outer_return_pending := True;
                target.role_retirement.result := Role_Unknown;
                begin
                  target.retire_role.all(target.key,target.token,target.role_assignment.cookie,
                    mode,target.role_retirement);
                exception
                  when others =>
                    target.role_callback_returned := True;
                    ctx.target_return_pending := True;
                    if target.role_retirement.result=Role_Unknown then
                      ctx.borrowed_host.receipt.value.uncertain;
                    end if;
                    raise;
                end;
                target.role_callback_returned := True;
                ctx.target_return_pending := True;
                if target.role_retirement.result=Role_Unknown then
                  reject("Wayland host: role retirement outcome unknown");
                end if;
                return; -- Preserve native/common owners through role outer return.
              end if;
            elsif target.role_assignment.cookie/=System.Null_Address then
              reject("Wayland host: empty role receipt retained a cookie");
            end if;
          end if;
          if surface.surface_data/=System.Null_Address then
            status := retire_common(surface.surface_data,res.native_handle,
              (if mode=Role_Terminal_Local then 1 else 0));
            if status/=0 then reject("Wayland host: common role retirement refused"); end if;
            Guiyom.Display.set_native_handle(surface.target_hold,System.Null_Address);
          elsif res.native_handle/=System.Null_Address then
            reject("Wayland host: native roleless surface lost common owner");
          end if;
        end;
      elsif res.native_handle /= System.Null_Address or else
            surface.surface_data /= System.Null_Address
      then
        reject("Wayland host: no-role target has unsupported native content");
      end if;
      surface.host_native := Native_Retired_Awaiting_Return;
      ctx.target_return_pending := True;
      return;
    elsif surface.host_native = Native_Retired_Awaiting_Return then
      return;
    end if;
    -- Native role/common consumption deliberately precedes this wait: a server
    -- may not release buffers until the role or surface has been destroyed.
    -- Callback-return settlement, not busy=0 alone, releases the exact hold.
    if surface.content_enabled then
      for slot of surface.cache loop
        if slot.busy /= 0 or else Guiyom.Display.is_valid(slot.hold) then
          return;
        end if;
      end loop;
    end if;
    declare
      target : Host_Target_Return_State renames surface.target_return.all;
    begin
      if target.callback = null then reject("Wayland host: missing target return callback"); end if;
      if target.attempted then
        if target.receipt.result = Target_Consumed then return; end if;
        if not target.callback_returned or else target.receipt.result = Target_Unknown then
          reject("Wayland host: uncertain target return");
        end if;
        -- An unrelated command wake is not authority to repeat foreign work.
        if not allow_retry then return; end if;
        if target.outer_return_pending then
          raise Program_Error with "Wayland host: target retry before outer return";
        end if;
      end if;
      target.attempted := True;
      target.callback_returned := False;
      target.outer_return_pending := True;
      target.receipt.result := Target_Unknown;
      begin
        target.callback.all(target.key, target.token, target.receipt);
      exception
        when others =>
          target.callback_returned := True;
          ctx.target_return_pending := True;
          if target.receipt.result = Target_Unknown then ctx.borrowed_host.receipt.value.uncertain; end if;
          raise;
      end;
      target.callback_returned := True;
      ctx.target_return_pending := True;
      if target.receipt.result = Target_Unknown then
        reject("Wayland host: target return outcome unknown");
      end if;
    end;
  end progress_target;

  procedure progress_prepared_targets (ctx : Context_Access; stopping : Boolean) is
    res : Guiyom.Display.Window_Resource_Access;
    logically_retired : Boolean;
  begin
    for slot in ctx.pool'range loop
      ctx.pool_mutex.lock;
      res := ctx.pool(slot).res;
      logically_retired := res /= null and then
        (ctx.pool(slot).state and 1) = 0 and then
        res.owner_identity = Guiyom.NULL_WINDOW_IDENTITY;
      ctx.pool_mutex.unlock;
      progress_target(ctx,res,stopping or else logically_retired,False);
    end loop;
    for slot in 1 .. ctx.deferred_resources.count loop
      -- Deferred placement proves logical retirement; close target admission
      -- even if the caller destroyed its Window before explicit host revoke.
      progress_target(ctx,ctx.deferred_resources.items(slot),True,False);
    end loop;
  end progress_prepared_targets;

  function require_prepared_target
    (host_port : in out Port; permit : in out Turn;
     preparation : aliased in out Prepared_Target; key : Target_Key)
     return Surface_Context_Access
  is
    ctx : constant Context_Access := require_port(host_port);
    view : constant Host_Release_View := ctx.borrowed_host.receipt.value.snapshot;
    surface : Surface_Context_Access;
  begin
    if permit.ctx /= Guiyom.Display_Factory.Instance_Access(ctx) or else permit.incarnation = 0 or else
       permit.incarnation /= view.turn_incarnation or else
       not view.turn_active or else view.operation_borrowed or else
       permit.retirement /= view.retirement_turn or else
       (if permit.retirement then view.phase /= Host_Returned_Stop else view.phase /= Host_Running) or else
       not preparation.configured or else not preparation.invoked or else preparation.construction_active or else
       preparation.return_state.detached_after_return or else preparation.return_state.key /= key or else
       key.identity /= host_port.identity or else
       Guiyom.Display.Resource_Pool.disposition(preparation.allocation) /=
         Guiyom.Display.Resource_Pool.Resource_Owned
    then
      raise Program_Error with "Wayland host: target retirement lacks exact admission";
    end if;
    -- No preparation.surface dereference is permitted after receipt detachment.
    surface := Surface_Context_Access(preparation.surface);
    if surface = null or else surface.target_return /= preparation.return_state'unchecked_access or else
       not Guiyom.Display.is_valid(surface.target_hold)
    then
      raise Program_Error with "Wayland host: target is not an attached retirement owner";
    end if;
    return surface;
  end require_prepared_target;

  procedure realize_role_in_operation
    (ctx : Context_Access; surface : Surface_Context_Access;
     handle : Guiyom.Window_Handle; key : Target_Key;
     result : out Role_Realization_Result;
     fault_stage_for_test : Natural := 0)
  is
    target : Host_Target_Return_State renames surface.target_return.all;
    admitted : Boolean := False;
    attempt : constant Interfaces.Unsigned_64 := surface.target_hold.res.creation_attempt;
    source : constant Interfaces.Unsigned_64 := ctx.anchor_source_generation;
    qualification : Host_Target_Qualification;
    native : System.Address := System.Null_Address;
    status : Interfaces.C.int;
    function current_owner return Boolean is
      view : constant Host_Release_View := ctx.borrowed_host.receipt.value.snapshot;
      current : Guiyom.Display.Resource_Lease;
      matches : Boolean;
    begin
      if view.phase /= Host_Running or else not view.turn_active or else
         view.retirement_turn or else not view.operation_borrowed or else
         Boolean(ctx.shutdown_requested) or else Boolean(surface.admission_closed) or else
         surface.host_native /= Native_Pending or else
         ctx.anchor_source_generation /= source or else
         target.key /= key or else key.identity /= ctx.borrowed_host.config.identity or else
         not Guiyom.Display.is_valid(surface.target_hold) or else
         surface.target_hold.res.creation_attempt /= attempt
      then
        return False;
      end if;
      Guiyom.Display.acquire_resource_lease(ctx.all,handle,current);
      matches := Guiyom.Display.is_valid(current) and then
        current.res = surface.target_hold.res and then
        current.res.device_context = surface.all'Address;
      if Guiyom.Display.is_valid(current) then
        Guiyom.Display.release(current);
      end if;
      return matches;
    end current_owner;
    function assignment_known return Boolean is
      (case target.role_assignment.result is
         when Role_No_Acquisition =>
           target.role_assignment.cookie=System.Null_Address,
         when Role_Acquired | Role_Acquisition_Retained =>
           target.role_assignment.cookie/=System.Null_Address,
         when Role_Acquisition_Unknown => False);
    procedure close_target is
    begin
      surface.admission_closed := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
    end close_target;
    procedure unknown_role is
    begin
      close_target;
      ctx.borrowed_host.receipt.value.uncertain;
      ctx.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
    end unknown_role;
  begin
    if not current_owner or else target.kind not in Host_Role | Host_Content or else
       target.qualify = null or else target.assign_role = null or else
       target.retire_role = null or else Boolean(surface.admission_closed) or else
       surface.host_native /= Native_Pending or else
       surface.surface_data /= System.Null_Address or else
       surface.target_hold.res.native_handle /= System.Null_Address or else
       target.role_assignment_attempted or else fault_stage_for_test > 8
    then
      raise Program_Error with "Wayland host: role experiment lacks fresh exact target";
    end if;
    admitted := True;
    qualification := target.qualify.all(target.key,target.token);
    -- A callback may revoke the operation and still return Current. Its scalar
    -- result never overrides the exact owner/phase after the callback returns.
    if not current_owner then
      close_target;
      result := Unavailable;
    elsif qualification /= Current or else
       ctx.borrowed_host.config.compositor = System.Null_Address
    then
      close_target;
      result := (if qualification = Stale then Unavailable else Unsupported);
    else
      surface.surface_data := allocate_common
        ((if fault_stage_for_test=1 then 1 else 0));
      if surface.surface_data = System.Null_Address then
        raise Storage_Error with "Wayland host: common role storage allocation failed";
      end if;
      status := native_surface_create
        (ctx.display,ctx.borrowed_host.config.compositor,
         queue_address(ctx.borrowed_host.config.queue),native);
      -- Store any returned acquisition before interpreting status.
      if native /= System.Null_Address then
        Guiyom.Display.set_native_handle(surface.target_hold,native);
      end if;
      if status=1 and then native=System.Null_Address then
        close_target;
        result := Unsupported;
      elsif status/=0 or else native=System.Null_Address then
        if status=3 and then native=System.Null_Address then
          raise Storage_Error with "Wayland host: roleless surface allocation failed";
        end if;
        unknown_role;
        raise Program_Error with "Wayland host: invalid surface acquisition receipt";
      else
        status := initialize_common
          (surface.surface_data,ctx.borrowed_host.config.compositor,native,
           System.Null_Address,System.Null_Address,ctx.all'Address,
           Interfaces.Unsigned_64(handle),
           Interfaces.C.int(fault_stage_for_test));
        if status=2 then
          raise External_Failure with "Wayland host: common role setup failed";
        elsif status/=0 then
          raise Program_Error with "Wayland host: invalid common role setup result";
        end if;
        target.role_assignment_attempted := True;
        target.role_callback_returned := False;
        target.role_outer_return_pending := True;
        target.role_assignment.result := Role_Acquisition_Unknown;
        begin
          target.assign_role.all(target.key,target.token,native,
            ctx.borrowed_host.config.queue,target.role_assignment,qualification);
        exception
          when others =>
            target.role_callback_returned := True;
            ctx.target_return_pending := True;
            if not assignment_known then unknown_role; end if;
            raise;
        end;
        target.role_callback_returned := True;
        ctx.target_return_pending := True;
        if not assignment_known        then
          unknown_role;
          raise Program_Error with "Wayland host: unknown role acquisition";
        end if;
        if qualification/=Current then
          close_target;
          if target.role_assignment.result/=Role_No_Acquisition then
            fail_wayland_backend(ctx,Clair.Status.CONTRACT_VIOLATION);
            raise Program_Error with "Wayland host: refusal acquired a role";
          end if;
          result := (if qualification=Stale then Unavailable else Unsupported);
        elsif target.role_assignment.result=Role_Acquisition_Retained then
          raise External_Failure with "Wayland host: role assignment retained";
        elsif target.role_assignment.result/=Role_Acquired then
          fail_wayland_backend(ctx,Clair.Status.CONTRACT_VIOLATION);
          raise Program_Error with "Wayland host: current role assignment acquired nothing";
        elsif not current_owner then
          if target.kind = Host_Content then
            -- A known acquired receipt survives normal stop/logical retirement.
            -- It is not new content authority and remains for ordered cleanup.
            close_target;
            result := Unavailable;
          else
            raise External_Failure with "Wayland host: role assignment was revoked";
          end if;
        else
          result := Ready;
        end if;
      end if;
    end if;
    if Boolean(surface.admission_closed) then request_owner_work(ctx); end if;
  exception
    when others =>
      if admitted then
        close_target;
        -- Notification failure cannot overwrite a callback/allocation cause.
        begin request_owner_work(ctx);
        exception when others => ctx.borrowed_host.receipt.value.uncertain; end;
      end if;
      raise;
  end realize_role_in_operation;

  procedure realize_content_role
    (ctx : Context_Access; lease : Guiyom.Display.Resource_Lease;
     result : out Role_Realization_Result)
  is
    surface : Surface_Context_Access;
    handle : Guiyom.Window_Handle;
  begin
    if ctx = null or else not Guiyom.Display.is_valid(lease) then
      raise Program_Error with "Wayland host: content role lacks Resource";
    end if;
    surface := Surface_Context_Access(Surface_Conversions.To_Pointer
      (Guiyom.Display.device_context(lease)));
    if surface = null or else not surface.content_enabled or else
       surface.target_return = null or else surface.target_return.kind /= Host_Content or else
       not Guiyom.Display.is_valid(surface.target_hold) or else surface.target_hold.res /= lease.res
    then
      raise Program_Error with "Wayland host: content role lacks exact preparation";
    end if;
    handle := Guiyom.Window_Handle
      (Interfaces.Shift_Left(Interfaces.Unsigned_64(lease.res.generation),32) or
       Interfaces.Unsigned_64(lease.res.res_index));
    realize_role_in_operation(ctx,surface,handle,surface.target_return.key,result);
  end realize_content_role;

  procedure realize_target_role
    (host_port : in out Port; permit : in out Turn;
     preparation : aliased in out Prepared_Target; key : Target_Key;
     result : out Role_Realization_Result;
     fault_stage_for_test : Natural := 0)
  is
    ctx : constant Context_Access := require_port(host_port);
    surface : constant Surface_Context_Access :=
      require_prepared_target(host_port,permit,preparation,key);
    borrowed : Boolean := False;
  begin
    if permit.retirement or else surface.target_return.kind /= Host_Role then
      raise Program_Error with "Wayland host: role creation needs Running Turn";
    end if;
    ctx.borrowed_host.receipt.value.try_borrow_operation(False,borrowed);
    if not borrowed then
      raise Program_Error with "Wayland host: role operation busy";
    end if;
    realize_role_in_operation(ctx,surface,
      Guiyom.Display.Resource_Pool.allocated_handle(preparation.allocation),
      key,result,fault_stage_for_test);
    ctx.borrowed_host.receipt.value.return_operation;
    borrowed := False;
  exception
    when others =>
      if borrowed then ctx.borrowed_host.receipt.value.return_operation; end if;
      raise;
  end realize_target_role;

  procedure progress_exact_target
    (host_port : in out Port; permit : in out Turn;
     preparation : aliased in out Prepared_Target; key : Target_Key;
     close_admission : Boolean)
  is
    ctx : constant Context_Access := require_port(host_port);
    surface : constant Surface_Context_Access :=
      require_prepared_target(host_port,permit,preparation,key);
    borrowed : Boolean := False;
  begin
    if not close_admission and then not Boolean(surface.admission_closed) then
      raise Program_Error with "Wayland host: target is not an attached retirement owner";
    end if;
    ctx.borrowed_host.receipt.value.try_borrow_operation(permit.retirement,borrowed);
    if not borrowed then raise Program_Error with "Wayland host: target operation busy"; end if;
    progress_target(ctx,surface.target_hold.res,close_admission,True);
    ctx.borrowed_host.receipt.value.return_operation;
  exception
    when others =>
      if borrowed then ctx.borrowed_host.receipt.value.return_operation; end if;
      raise;
  end progress_exact_target;

  procedure revoke_target
    (host_port : in out Port; permit : in out Turn;
     preparation : aliased in out Prepared_Target; key : Target_Key) is
  begin
    progress_exact_target(host_port,permit,preparation,key,True);
  end revoke_target;

  procedure progress_target_retirement
    (host_port : in out Port; permit : in out Turn;
     preparation : aliased in out Prepared_Target; key : Target_Key) is
  begin
    progress_exact_target(host_port,permit,preparation,key,False);
  end progress_target_retirement;

  procedure progress_after_return (host_port : in out Port) is
    ctx : constant Context_Access := require_port (host_port);
    entry_view : constant Host_Release_View := ctx.borrowed_host.receipt.value.snapshot;
    view : Host_Release_View;
    is_new : Boolean;
    status : Clair.Status.Code;
  begin
    ctx.borrowed_host.receipt.value.after_return;
    -- Retry only demand already present on entry, before settlement can create
    -- another failed wake. Newly failed settlement waits for a later explicit
    -- outer-return opportunity; Session notification cannot discharge host work.
    if entry_view.wake_pending then
      status := Guiyom.Display_Commands.Channel.signal_checked
        (ctx.channels.control_consumer.all);
      if status = Clair.Status.OK then
        ctx.borrowed_host.receipt.value.wake_delivered;
      else
        fail_wayland_backend(ctx,status);
      end if;
    end if;
    settle_released_buffer_holds(ctx.all);
    settle_target_returns(ctx);
    -- Settlement may itself expose a failed notification and request stop.
    ctx.borrowed_host.receipt.value.after_return;
    view := ctx.borrowed_host.receipt.value.snapshot;
    if view.phase = Host_Returned_Stop and then view.failure_pending then
      Guiyom.Display.record_terminal_failure
        (Guiyom.Display.Context'class(ctx.all), view.first_failure, is_new);
      -- Retrying only notification is safe even after sticky publication.
      status := Guiyom.Events.Queue.signal (ctx.channels.event_queue.all);
      if status = Clair.Status.OK then
        ctx.borrowed_host.receipt.value.failure_delivered;
      end if;
    end if;
  end progress_after_return;

  procedure host_work (data : System.Address) with Convention => C;
  procedure host_work (data : System.Address) is
    ctx : constant Context_Access := Context_Access(Conversions.To_Pointer (data));
    view : Host_Release_View;
    status : Clair.Status.Code;
    processed : Natural;
    rearmed : Boolean;
    borrowed : Boolean := False;
    deferred_before_cleanup : Natural;
    orphan_present : Boolean := False;
  begin
    view := ctx.borrowed_host.receipt.value.snapshot;
    if not view.turn_active or else view.operation_borrowed then
      fail_wayland_backend (ctx, Clair.Status.CONTRACT_VIOLATION);
      return;
    end if;
    if view.phase /= Host_Running or else view.retirement_turn then return; end if;
    ctx.borrowed_host.receipt.value.try_borrow_operation(False, borrowed);
    if not borrowed then
      fail_wayland_backend(ctx, Clair.Status.CONTRACT_VIOLATION);
      return;
    end if;
    status := Guiyom.Display_Commands.Channel.consume_wakeup
      (ctx.channels.control_consumer.all);
    if status /= Clair.Status.OK then
      fail_wayland_backend (ctx, status);
      ctx.borrowed_host.receipt.value.return_operation;
      borrowed := False;
      return;
    end if;
    ctx.flush_pending_events;
    drain_native_staging (ctx);
    process_control_queue (ctx, processed, rearmed);
    -- A host may request work again in the same dispatch Turn. Released busy
    -- flags are not reuse authority until explicit outer-return settlement.
    -- Keep the existing pending-present masks; settlement signals ordinary work.
    if not Boolean(ctx.shutdown_requested) and then not ctx.buffer_release_pending then
      ctx.process_pending_presents;
    end if;
    if not Boolean(ctx.shutdown_requested) then
      -- Exact prepared self-pins keep every nonconsumed target above refcount
      -- zero. This is ordinary owner cleanup, not native disposal permission.
      ctx.reap_orphaned_windows;
      -- Pressure can synchronously request stop during reaping. The admitted
      -- ordinary Turn is not a returned stop-retirement Turn.
      if not Boolean(ctx.shutdown_requested) then
      progress_prepared_targets(ctx,False);
      deferred_before_cleanup := ctx.deferred_resources.count;
      if ctx.has_deferred_resources then ctx.cleanup_deferred_resources; end if;
      if ctx.deferred_resources.count < deferred_before_cleanup then
        ctx.pool_mutex.lock;
        for slot of ctx.pool loop
          if slot.res /= null and then (slot.state and 1) = 0 and then
             slot.res.owner_identity = Guiyom.NULL_WINDOW_IDENTITY
          then
            orphan_present := True;
            exit;
          end if;
        end loop;
        ctx.pool_mutex.unlock;
        if orphan_present then request_owner_work(ctx); end if;
      end if;
      end if;
    end if;
    ctx.borrowed_host.receipt.value.return_operation;
    borrowed := False;
  exception
    when others =>
      if borrowed then ctx.borrowed_host.receipt.value.return_operation; end if;
      fail_wayland_backend (ctx, Clair.Status.CALLBACK_FAILED);
  end host_work;

  procedure startup (self : in out Context) is
    cfg : Host_Configuration renames self.borrowed_host.config;
    result : Interfaces.C.int;

    procedure settle_install_result (failed : Boolean) is
      disposition : Host_Registration_Result :=
        self.borrowed_host.registration.result;
    begin
      if self.borrowed_host.registration.identity /= cfg.identity or else
         self.borrowed_host.registration.seat /= cfg.seat
      then
        disposition := Host_Unknown;
      elsif failed and then disposition = Host_Installed then
        disposition := Host_Known_Retained;
      end if;
      if disposition = Host_No_Acquisition then
        -- Invalidate before publishing the fact that permits Context release.
        cfg.port.ctx := null;
        cfg.port.identity := (others => <>);
      end if;
      self.borrowed_host.receipt.value.installed (disposition);
      self.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag
        (self.borrowed_host.receipt.value.snapshot.phase /= Host_Running);
    end settle_install_result;
  begin
    if self.borrowed_host.receipt.value.snapshot.phase /= Host_Unbound or else
       cfg.port = null or else cfg.port.ctx /= null
    then
      raise Program_Error with "Wayland host: duplicate or invalid startup";
    end if;
    -- These are trusted live proxies, not an arbitrary-address validation API.
    if native_validate (cfg.display, cfg.seat) /= 0 then
      raise Program_Error with "Wayland host: unsupported connection or seat";
    end if;
    if cfg.shm_argb8888_observed and then native_shm_validate(cfg.display,cfg.shm) /= 0 then
      raise Program_Error with "Wayland host: unsupported borrowed SHM binding";
    end if;
    self.teardown_diagnostics.value.reset;
    self.display := cfg.display;
    self.seat := cfg.seat;
    self.shm := cfg.shm; -- Borrowed; never destroy or replace its host listener.
    self.is_shutdown := False;
    self.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(False);
    self.borrowed_host.registration.identity := cfg.identity;
    self.borrowed_host.registration.seat := cfg.seat;
    cfg.port.identity := cfg.identity;
    cfg.port.ctx := self'unchecked_access;
    begin
      cfg.install.all
        (self.borrowed_host.registration,
         Guiyom.Display_Commands.Channel.get_event_fd
           (self.channels.control_consumer.all),
         host_work'access, self'address);
    exception
      when others =>
        settle_install_result (True);
        raise;
    end;
    settle_install_result (False);
    if self.borrowed_host.receipt.value.snapshot.phase /= Host_Running then
      raise Guiyom.Display.External_Failure with
        "Wayland host: command registration was not installed";
    end if;
    if not self.borrowed_host.registration.pointer_available then
      self.borrowed_host.receipt.value.request_stop (0);
      self.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
      raise Program_Error with "Wayland host: pointer capability was not qualified";
    end if;
    result := native_create
      (cfg.display, cfg.seat, queue_address(cfg.queue), self'address, self.input_state);
    if result /= 0 then
      self.borrowed_host.receipt.value.request_stop (0);
      self.shutdown_requested := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
      if result = 3 then
        raise Storage_Error with "Wayland host: pointer allocation failed";
      end if;
      raise Program_Error with "Wayland host: pointer creation failed";
    end if;
  end startup;

  procedure progress_retirement (host_port : in out Port; permit : in out Turn) is
    ctx : constant Context_Access := require_port (host_port);
    view : constant Host_Release_View := ctx.borrowed_host.receipt.value.snapshot;
    processed : Natural;
    rearmed, resources_present, orphan_present : Boolean := False;
    deferred_before_cleanup : Natural;
    status : Clair.Status.Code;
    borrowed : Boolean := False;
    procedure perform_retirement is
    begin
    begin
    status := Guiyom.Display_Commands.Channel.consume_wakeup
      (ctx.channels.control_consumer.all);
    if status /= Clair.Status.OK then
      fail_wayland_backend (ctx, status);
      return;
    end if;
    -- Existing command release owner discards commands after stop. This stays
    -- bounded even if a producer has not yet observed the Session stop gate.
    for opportunity in 1 .. WAYLAND_CONTROL_COMMAND_BUDGET loop
      process_control_queue (ctx, processed, rearmed);
      exit when processed = 0 or else not
        Guiyom.Display_Commands.Channel.has_pending
          (ctx.channels.control_consumer.all);
    end loop;
    if Guiyom.Display_Commands.Channel.has_pending
      (ctx.channels.control_consumer.all)
    then
      ctx.borrowed_host.receipt.value.request_stop (0);
      status := Guiyom.Display_Commands.Channel.signal_checked
        (ctx.channels.control_consumer.all);
      if status = Clair.Status.OK then
        ctx.borrowed_host.receipt.value.wake_delivered;
      end if;
      return;
    end if;
    -- No Renderer/native/resource cleanup before terminal disposal authority.
    -- An observed dead connection is known pending, not destructive ambiguity.
    if not view.terminal_disposal and then display_error (ctx.display) /= 0 then
      return;
    end if;
    -- Exact cancelled owners may remain in inactive pool slots after stopped
    -- transport discards Destroy commands. Move only proven orphans, retaining
    -- excess in the pool when the durable deferred destination is full.
    ctx.reap_orphaned_windows;
    exception
      when others =>
        ctx.borrowed_host.receipt.value.uncertain;
        raise;
    end;

    -- Foreign callback errors with a proven receipt must not enter the broad
    -- native-cleanup uncertainty handler below. The helper classifies missing
    -- or Unknown ownership itself, then preserves the original exception.
    progress_prepared_targets(ctx,True);

    begin
    prepare_buffer_retirement(ctx.all);
    deferred_before_cleanup := ctx.deferred_resources.count;
    if ctx.has_deferred_resources then ctx.cleanup_deferred_resources; end if;
    ctx.pool_mutex.lock;
    begin
      for slot of ctx.pool loop
        if slot.res /= null then
          resources_present := True;
          if (slot.state and 1) = 0 and then
             slot.res.owner_identity = Guiyom.NULL_WINDOW_IDENTITY
          then
            orphan_present := True;
          end if;
        end if;
      end loop;
    exception
      when others => ctx.pool_mutex.unlock; raise;
    end;
    ctx.pool_mutex.unlock;
    if orphan_present and then
       ctx.deferred_resources.count < deferred_before_cleanup
    then
      -- Real cleanup returned destination capacity after the first bounded reap.
      -- Retain/rearm one owner opportunity; never spin when all entries are held.
      ctx.borrowed_host.receipt.value.request_stop(0);
      status := Guiyom.Display_Commands.Channel.signal_checked
        (ctx.channels.control_consumer.all);
      if status = Clair.Status.OK then
        ctx.borrowed_host.receipt.value.wake_delivered;
      else
        fail_wayland_backend(ctx,status);
      end if;
    end if;
    if resources_present or else ctx.has_deferred_resources then return; end if;
    if ctx.input_state /= System.Null_Address then
      if not view.terminal_disposal and then display_error (ctx.display) /= 0 then
        return; -- Error is not proof that host dispatch/callbacks have ended.
      end if;
      native_destroy (ctx.input_state, (if view.terminal_disposal then 1 else 0));
      ctx.input_state := System.Null_Address;
      ctx.teardown_diagnostics.value.record_cleanup_operation (Clair.Status.OK);
    end if;
    ctx.borrowed_host.receipt.value.seal_native_settled;
    exception
      when others =>
        ctx.borrowed_host.receipt.value.uncertain;
        raise;
    end;
    end perform_retirement;
  begin
    if permit.ctx /= Guiyom.Display_Factory.Instance_Access(ctx) or else permit.incarnation = 0 or else
       permit.incarnation /= view.turn_incarnation or else
       view.operation_borrowed or else not permit.retirement or else
       view.phase /= Host_Returned_Stop or else not view.turn_active or else
       not view.retirement_turn or else view.native_settled
    then
      raise Program_Error with "Wayland host: retirement requires exact Turn";
    end if;
    ctx.borrowed_host.receipt.value.try_borrow_operation(True, borrowed);
    if not borrowed then
      raise Program_Error with "Wayland host: retirement operation is busy";
    end if;
    perform_retirement;
    ctx.borrowed_host.receipt.value.return_operation;
    borrowed := False;
  exception
    when others =>
      if borrowed then ctx.borrowed_host.receipt.value.return_operation; end if;
      raise;
  end progress_retirement;

  procedure acknowledge_terminal_disposal
    (host_port : in out Port; receipt : Terminal_Disposal_Receipt)
  is
    ctx : constant Context_Access := require_port (host_port);
  begin
    if receipt.identity /= host_port.identity or else
       not receipt.display_dispatch_stopped or else not receipt.callbacks_returned
    then
      raise Program_Error with "Wayland host: invalid terminal disposal receipt";
    end if;
    ctx.borrowed_host.receipt.value.permit_terminal_disposal;
  end acknowledge_terminal_disposal;

  procedure acknowledge_removal
    (host_port : in out Port; removal : Removal_Receipt)
  is
    ctx : constant Context_Access := require_port (host_port);
    view : constant Host_Release_View := ctx.borrowed_host.receipt.value.snapshot;
  begin
    if removal.identity /= host_port.identity then
      raise Program_Error with "Wayland host: foreign removal receipt";
    end if;
    if view.phase /= Host_Returned_Stop or else view.turn_active or else
       not view.native_settled
    then
      raise Program_Error with "Wayland host: removal before native settlement";
    end if;
    if removal.ambiguous then
      ctx.borrowed_host.receipt.value.uncertain;
      return;
    end if;
    if not removal.removed or else not removal.callbacks_returned then
      raise Program_Error with "Wayland host: removal has not returned";
    end if;
    ctx.borrowed_host.receipt.value.complete_removal (host_port);
    -- FINAL ACTION. No Context/Provider access, callbacks or finalizers follow.
  end acknowledge_removal;

  procedure complete_backend_shutdown (self : in out Context) is
    view : constant Host_Release_View := self.borrowed_host.receipt.value.snapshot;
  begin
    if view.phase not in Host_Unbound | Host_Quiescent or else
       self.input_state /= System.Null_Address
    then
      raise Program_Error with "Wayland host: shutdown before native quiescence";
    end if;
    -- Host owns these proxies and connection. Never destroy or disconnect them.
    self.display := System.Null_Address;
    self.seat := System.Null_Address;
    self.shm := System.Null_Address; -- All child buffers already settled.
  end complete_backend_shutdown;

end Guiyom.Display.Wayland.Host_Binding;

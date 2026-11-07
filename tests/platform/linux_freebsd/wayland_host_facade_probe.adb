-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
with Ada.Exceptions;
with Ada.Text_IO;
with Ada.Real_Time;
with GNAT.OS_Lib;
with System.Address_To_Access_Conversions;
with Interfaces.C;
with Guiyom.Wayland_Host;
with Guiyom.Runtime;
with Guiyom.Session;
with Guiyom.Menus;
with Guiyom.Actions;
with Guiyom.Theme;
with Guiyom.Widget.Window;
with Guiyom.Widget.Menu_View;
with Guiyom.Default_Runtime;
package body Wayland_Host_Facade_Probe is
  package Host renames Guiyom.Wayland_Host;
  package C renames Host.Contracts;
  package MV renames Guiyom.Widget.Menu_View;
  use type System.Address;
  use type Interfaces.C.int;
  use type Interfaces.Unsigned_32;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Runtime.Status_Code;
  use type C.Host_Phase;
  use type C.Host_Target_Key;
  use type C.Host_Target_Qualification;
  use type C.Host_Queue_Kind;
  use type C.Host_Role_Disposal;
  use type C.Host_Target_Return_Result;
  use type Guiyom.Session.Dispatcher_Callback;
  use type Guiyom.Session.Descriptor;
  type Stats is record
    created, live, released, surfaces, keyboards : Interfaces.C.int;
    surface_live, pool_live, buffer_live, callback_created : Interfaces.C.int;
  end record with Convention => C;
  function host_fd_count return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_fd_count";

  function host_poll_pair (command_fd, session_fd : Interfaces.C.int)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_host_fixture_poll_pair";

  type Resources is record
    rss_bytes, virtual_bytes, peak_rss_bytes, user_us, system_us :
      Interfaces.Unsigned_64 := 0;
  end record with Convention => C;
  function host_resources (result : out Resources) return Interfaces.C.int
    with Import, Convention => C,
    External_Name => "guiyom_wayland_host_fixture_resources";

  procedure host_close (fixture : System.Address)
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_close";
  function host_display (fixture : System.Address) return System.Address
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_display";
  function host_seat (fixture : System.Address) return System.Address
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_seat";

  function host_capability (fixture : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_capability";
  function host_sync (fixture : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_sync";
  function host_command
    (fixture : System.Address; command : Interfaces.C.int; result : out Stats)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_host_fixture_command";

  type Role_Observation is record
    epoch, request, done_count : Interfaces.Unsigned_64;
    active, pending_active, pending_transitions, failed : Interfaces.Unsigned_32;
    role_callbacks, host_surface_callbacks, host_pointer_callbacks, client_roles : Interfaces.Unsigned_32;
  end record with Convention=>C;

  function role_open(selected:Interfaces.C.int) return System.Address
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_open";
  function role_compositor(f:System.Address) return System.Address
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_compositor";
  function role_queue(f:System.Address) return System.Address
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_queue";
  function role_control(f:System.Address;op:Interfaces.C.int) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_control";
  function role_snapshot(f:System.Address;o:out Role_Observation) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_snapshot";
  function role_request(f:System.Address) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_request";
  function content_current(f:System.Address;epoch,request:Interfaces.Unsigned_64;surface:System.Address) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_content_fixture_current";
  function role_dispatch(f:System.Address;pending:Interfaces.C.int) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_dispatch_selected";
  function role_assign(f,surface,queue:System.Address;epoch,request:Interfaces.Unsigned_64;
    cookie:out System.Address;fault:Interfaces.C.int) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_assign";
  function role_retire(cookie:System.Address;terminal:Interfaces.C.int) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_retire";

  type Content_Request is record
    signature : Interfaces.Unsigned_32 := 16#434e5451#;
    payload_bytes : Interfaces.Unsigned_32 := 32;
    operation,surface_id,surface_instance,width,height,pixel : Interfaces.Unsigned_32 := 0;
  end record with Convention=>C;
  type Content_Buffer_Ids is array(1..4) of Interfaces.Unsigned_32 with Convention=>C;
  type Content_Observation is record
    signature,payload_bytes,failed,enabled,surface_id,surface_instance,surface_live,role_live : Interfaces.Unsigned_32;
    commits,detaches,releases,held,width,height,stride,format,pixel,pixels_checked : Interfaces.Unsigned_32;
    buffers : Content_Buffer_Ids;
  end record with Convention=>C;
  function content_shm(f:System.Address) return System.Address
    with Import,Convention=>C,External_Name=>"guiyom_wayland_content_fixture_shm";
  function content_format(f:System.Address) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_content_fixture_format_observed";
  function content_control(f:System.Address;q:Content_Request;r:out Content_Observation) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_content_fixture_control";
  function content_surface_id(surface:System.Address) return Interfaces.Unsigned_32
    with Import,Convention=>C,External_Name=>"guiyom_wayland_content_fixture_surface_id";

  type Aged_Request is record
    cycle,epoch,request : Interfaces.Unsigned_64;
    signature,payload_bytes,host_id,role_id,surface_id,instance : Interfaces.Unsigned_32;
  end record with Convention=>C;
  type Aged_Observation is record
    echoed : Aged_Request;
    cycles,objects,last_request,last_instance,sequence : Interfaces.Unsigned_64;
    signature,payload_bytes,failed,consumed : Interfaces.Unsigned_32;
  end record with Convention=>C;
  function aged_checkpoint(f:System.Address;epoch,request:Interfaces.Unsigned_64;
    id,instance:Interfaces.Unsigned_32;cycle:Interfaces.Unsigned_64;
    result:out Aged_Observation) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_aged_checkpoint";
  function role_verify(f:System.Address;surfaces,roles:Interfaces.C.int) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_verify";
  type Menu_ROI is record
    x,y,width,height:Interfaces.Unsigned_32:=0;
  end record with Convention=>C;
  type Menu_ROIs is array(1..4) of Menu_ROI with Convention=>C;
  type Menu_Pixels is record
    pixels,opaque,nonbackground,digest:Interfaces.Unsigned_32;
  end record with Convention=>C;
  type Menu_Pixel_ROIs is array(1..4) of Menu_Pixels with Convention=>C;
  type Menu_Request is record
    signature:Interfaces.Unsigned_32:=16#4d4e5551#;
    version:Interfaces.Unsigned_32:=1;
    payload_bytes:Interfaces.Unsigned_32:=112;
    operation,surface_id,surface_instance,width,height,background:Interfaces.Unsigned_32:=0;
    x,y:Interfaces.Integer_32:=0;
    roi_count:Interfaces.Unsigned_32:=0;
    rois:Menu_ROIs;
  end record with Convention=>C;
  type Menu_Observation is record
    signature,version,payload_bytes,failed,enabled,surface_id,surface_instance:Interfaces.Unsigned_32;
    commits,width,height,stride,format,pixels,opaque,nonbackground,digest,roi_count:Interfaces.Unsigned_32;
    rois:Menu_Pixel_ROIs;
  end record with Convention=>C;
  function menu_control(f:System.Address;q:Menu_Request;r:out Menu_Observation) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_menu_fixture_control";

  type State is limited record
    fixture : System.Address := System.Null_Address;
    port : aliased Host.Port;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    key : C.Host_Target_Key;
    work : C.Host_Work_Callback;
    work_data : System.Address := System.Null_Address;
    command_fd : Guiyom.Session.Descriptor := Guiyom.Session.INVALID_DESCRIPTOR;
    session_fd : Guiyom.Session.Descriptor := Guiyom.Session.INVALID_DESCRIPTOR;
    session_events : Integer := 0;
    session_data : System.Address := System.Null_Address;
    session_dispatch : Guiyom.Session.Dispatcher_Callback := null;
    source_live, session_source_live, pending : Boolean := False;
    assignments, retirements, returns, actions, action_destroyed : Natural := 0;
    surface : System.Address := System.Null_Address;
    surface_id, surface_instance : Interfaces.Unsigned_32 := 0;
  end record;
  package States is new System.Address_To_Access_Conversions(State);
  procedure require (value : Boolean; message : String) is
  begin
    if not value then raise Program_Error with message; end if;
  end require;
  procedure okay (value : Guiyom.Runtime.Status_Code) is
  begin require(value = Guiyom.Runtime.OK,"Facade owner status"); end okay;
  procedure service_work (self : in out State) is
    turn : Host.Turn;
  begin
    if Host.snapshot(self.port).phase = C.Host_Running then
      require(Host.try_begin_turn(self.port,False,turn),"Registered host work Turn");
      self.work(self.work_data); Host.end_turn(turn);
    end if;
    -- The caller publishes after-return only after this complete callback.
  end service_work;

  Session_Registration_Failed : exception;
  procedure register_session
    (registration_context : System.Address;
     fd : Guiyom.Session.Descriptor; events : Integer; data : System.Address;
     handler : Guiyom.Session.Dispatcher_Callback) with Convention => C;
  procedure register_session
    (registration_context : System.Address;
     fd : Guiyom.Session.Descriptor; events : Integer; data : System.Address;
     handler : Guiyom.Session.Dispatcher_Callback)
  is self : constant States.Object_Pointer := States.To_Pointer(registration_context);
  begin
    require(not self.session_source_live and then fd /= Guiyom.Session.INVALID_DESCRIPTOR
      and then events /= 0 and then data /= System.Null_Address and then handler /= null,
      "Exact host Session registration");
    self.session_fd := fd; self.session_events := events;
    self.session_data := data; self.session_dispatch := handler;
    self.session_source_live := True;
    -- The external caller owns this captured poll entry even when its callback
    -- throws. The same exception occurrence must cross the actual SAL intact.
    raise Session_Registration_Failed with "expected host registration failure";
  end register_session;

  procedure install
    (registration : in out C.Host_Registration; command_fd : Guiyom.Session.Descriptor;
     work : C.Host_Work_Callback; data : System.Address)
  is
    self : constant States.Object_Pointer := States.To_Pointer(registration.identity.owner);
  begin
    require(not self.source_live,"One durable host source");
    self.command_fd := command_fd; self.work := work; self.work_data := data;
    -- The sole host poll set is this explicit caller-owned registration.
    -- No native OS watch or second Event Loop is created.
    self.source_live := True;
    registration.native_token := self.all'Address;
    registration.pointer_available := host_capability(self.fixture) /= 0;
    registration.result := C.Host_Installed;
  end install;
  function qualify (key : C.Host_Target_Key; token : System.Address)
    return C.Host_Target_Qualification
  is
    self : constant States.Object_Pointer := States.To_Pointer(token);
    value : Interfaces.C.int;
  begin
    require(key = self.key,"Facade exact host key");
    value := content_current(self.fixture,key.activation_epoch,key.request,self.surface);
    return (if value = 0 then C.Current elsif value = 1 then C.Stale else C.Unsupported);
  end qualify;
  procedure assign_role
    (key : C.Host_Target_Key; token, surface : System.Address;
     queue : C.Host_Queue_Selection; receipt : in out C.Host_Role_Assignment_Receipt;
     qualification : out C.Host_Target_Qualification)
  is
    self : constant States.Object_Pointer := States.To_Pointer(token);
    value : Interfaces.C.int;
  begin
    qualification := qualify(key,token);
    require(qualification = C.Current,"Final host currentness before role marshal");
    self.assignments := self.assignments + 1;
    self.surface := surface;
    self.surface_id := content_surface_id(surface);
    value := role_assign(self.fixture,surface,
      (if queue.kind = C.Default_Queue then System.Null_Address else queue.address),
      key.activation_epoch,key.request,receipt.cookie,0);
    receipt.result := (if value = 0 then C.Role_Acquired
      elsif value = 1 then C.Role_No_Acquisition
      elsif value = 2 then C.Role_Acquisition_Retained else C.Role_Acquisition_Unknown);
    require(value = 0,"Exact native role acquisition");
  end assign_role;
  procedure retire_role
    (key : C.Host_Target_Key; token, cookie : System.Address;
     disposal : C.Host_Role_Disposal; receipt : in out C.Host_Role_Retirement_Receipt)
  is self : constant States.Object_Pointer := States.To_Pointer(token);
  begin
    require(key = self.key,"Exact role retirement key");
    self.retirements := self.retirements + 1;
    require(role_retire(cookie,(if disposal = C.Role_Terminal_Local then 1 else 0)) = 0,
      "Actual native role consumption");
    receipt.result := C.Role_Consumed;
  end retire_role;
  procedure return_target
    (key : C.Host_Target_Key; token : System.Address;
     receipt : in out C.Host_Target_Return_Receipt)
  is self : constant States.Object_Pointer := States.To_Pointer(token);
  begin
    require(key = self.key,"Exact target return key");
    self.returns := self.returns + 1; self.surface := System.Null_Address;
    receipt.result := C.Target_Consumed;
  end return_target;
  procedure action (token : System.Address) is
    self : constant States.Object_Pointer := States.To_Pointer(token);
    observed : Role_Observation;
  begin
    require(role_snapshot(self.fixture,observed) = 0,"Committed effect context observation");
    require(not self.window.is_visible and then self.pending and then observed.active /= 0 and then
      observed.epoch = self.key.activation_epoch and then observed.request = self.key.request,
      "Hide precedes exact once-only host effect");
    self.pending := False; self.actions := self.actions + 1;
  end action;
  procedure destroyed (token : System.Address) is
    self : constant States.Object_Pointer := States.To_Pointer(token);
  begin self.action_destroyed := self.action_destroyed + 1; end destroyed;

  procedure run_case (identity_number : Interfaces.Unsigned_64;
                      selected_queue, select_item : Boolean;
                      cycles : Positive := 1; progress_every : Natural := 0;
                      rss_limit_bytes : Interfaces.Unsigned_64 := 0) is
    self : aliased State;
    owner : Host.Provider_Owner;
    turn : aliased Host.Turn;
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    profile_owner : Guiyom.Default_Runtime.Owner;
    identity : C.Host_Identity;
    role : Role_Observation;
    content : Content_Observation;
    pixels : Menu_Observation;
    final_stats, initial_stats : Stats;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    aged : constant Boolean := cycles > 1;
    process_fd : constant Interfaces.C.int := host_fd_count;
    active_fd : Interfaces.C.int := -1;
    started : Ada.Real_Time.Time;
    initial_resources : Resources;
    previous_request : Interfaces.Unsigned_64 := 0;
    previous_instance : Interfaces.Unsigned_32 := 0;
    previous_objects,previous_sequence : Interfaces.Unsigned_64 := 0;
    use type Ada.Real_Time.Time;
    procedure enter_turn is
    begin
      require(Host.try_begin_turn(self.port,
        Host.snapshot(self.port).phase = C.Host_Returned_Stop,turn),"Facade exact Turn");
    end enter_turn;
    procedure leave_turn is
    begin
      Host.end_turn(turn); Host.progress_after_return(self.port);
    end leave_turn;
    procedure pump is
      ready : Interfaces.C.int;
    begin
      -- The one host pump owns both descriptor opportunities and native
      -- dispatch/flush. poll only observes readiness; callbacks drain their
      -- own descriptors. Neither registration cookie is reinterpreted.
      require(self.source_live and then self.session_source_live,
        "Poll set remains registered");
      ready := host_poll_pair(Interfaces.C.int(self.command_fd),
                              Interfaces.C.int(self.session_fd));
      require(ready in 0..3,"Native host readiness observation");
      if ready mod 2 = 1 then service_work(self); end if;
      if ready / 2 = 1 then
        self.session_dispatch(self.session_fd,self.session_events,self.session_data);
      end if;
      Host.progress_after_return(self.port);
      enter_turn;
      if Host.snapshot(self.port).phase = C.Host_Returned_Stop then
        Host.progress_retirement(self.port,turn);
      end if;
      require(host_sync(self.fixture) >= 0,"Host sole default dispatch/flush");
      if selected_queue then require(role_dispatch(self.fixture,1) >= 0,"Host selected queue dispatch"); end if;
      leave_turn;
    end pump;
    procedure query is
      request : Content_Request;
    begin
      request.operation := 1; request.surface_id := self.surface_id;
      request.surface_instance := self.surface_instance;
      require(content_control(self.fixture,request,content) = 0,"Exact peer content observation");
      if self.surface_instance = 0 then self.surface_instance := content.surface_instance; end if;
      require(content.failed = 0 and then content.surface_instance = self.surface_instance,
        "Exact server instance remains immutable");
    end query;
    procedure run_cycle(number : Positive; select_this : Boolean) is
      target : aliased Host.Prepared_Target;
      model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
      item : Guiyom.Actions.Action_Access;
      rejected : Boolean := False;
      base_assignments : constant Natural := self.assignments;
      base_retirements : constant Natural := self.retirements;
      base_returns : constant Natural := self.returns;
      base_actions : constant Natural := self.actions;
      base_destroyed : constant Natural := self.action_destroyed;
      sample : Resources;
      receipt,rejected_receipt : Aged_Observation;
    begin
      -- Prior callback storage is reused only after exact target return and
      -- Action destruction; Port, connection and identity counters never reset.
      self.window := Guiyom.Widget.Window.NULL_HANDLE;
      self.surface_id := 0; self.surface_instance := 0;
    enter_turn;
    require(role_control(self.fixture,1) = 0 and then role_control(self.fixture,2) = 0 and then
      host_sync(self.fixture) >= 0,"Actual active-context commit");
    require(role_request(self.fixture) = 0 and then role_snapshot(self.fixture,role) = 0,"Exact menu request");
    require(role.request > previous_request,"Fresh monotonically increasing request, never reset");
    previous_request := role.request;
    self.key := (identity,81,role.epoch,role.request); self.pending := True;
    require(Host.snapshot(target).cancel_available,"Default empty target is cancelable observation");
    Host.prepare_content_target(target,self.key,self'Address,return_target'Access,
      qualify'Access,assign_role'Access,retire_role'Access,(240,192));
    item := Guiyom.Actions.create("Facade Action",action'Access,self'Address,destroyed'Access);
    Guiyom.Actions.retain(item.all);
    Guiyom.Menus.append_item(model.all,"Facade Action",item);
    declare stale : aliased Host.Creation_View := Host.borrow_creation_qualification(self.port,turn,target); begin
      leave_turn; enter_turn;
      begin
        self.window := MV.create_window(session'Unchecked_Access,model,(240,192),"Stale facade view",
          qualification => stale'Access);
      exception when failure : Program_Error =>
        require(Ada.Exceptions.Exception_Message(failure) =
          "Wayland host: stale construction qualification Turn", "Exact stale witness failure");
        rejected := True; end;
      require(rejected and then self.window.is_null and then self.assignments = base_assignments and then
        Host.snapshot(target).cancel_available and then not Host.snapshot(self.port).operation_borrowed,
        "Old view rejects fresh target after same Turn storage reuse");
      declare fresh : aliased Host.Creation_View := Host.borrow_creation_qualification(self.port,turn,target); begin
        self.window := MV.create_window(session'Unchecked_Access,model,(240,192),"Native facade menu",
          qualification => fresh'Access);
      end;
    end;
    require(not Host.snapshot(target).cancel_available,"Consumed target is never caller-cancelable");
    Guiyom.Menus.destroy(model); leave_turn;
    definition.palette.background := Guiyom.COLOR_WHITE;
    definition.palette.item_fg := [others => Guiyom.COLOR_BLACK];
    self.window.set_theme(definition); self.window.set_visible(True);
    for attempt in 1..2000 loop
      pump;
      if self.surface_id /= 0 then query; exit when content.commits > 0; end if;
      delay 0.001;
    end loop;
    require(self.surface_id /= 0 and then content.commits > 0 and then content.held > 0,
      "Actual facade Menu Renderer and SHM publication");
    declare request : Menu_Request; begin
      request.operation := 1; request.surface_id := self.surface_id;
      request.surface_instance := self.surface_instance;
      require(menu_control(self.fixture,request,pixels) = 0 and then pixels.failed = 0 and then
        pixels.width = 240 and then pixels.height = 192 and then pixels.pixels = 240*192 and then
        pixels.opaque = 240*192 and then pixels.nonbackground > 0,"Actual opaque nonempty menu pixels");
    end;
    require(self.surface_instance > previous_instance,"Fresh server incarnation, never reset");
    previous_instance := self.surface_instance;
    if aged and then number=1 then
      require(aged_checkpoint(self.fixture,self.key.activation_epoch,self.key.request,
        self.surface_id,self.surface_instance,Interfaces.Unsigned_64(number),rejected_receipt)=1,
        "Live role evidence cannot be consumed");
    end if;
    if select_this then
      require(MV.navigate(self.window,MV.First_Item),"Semantic first item");
      require(MV.navigate(self.window,MV.Activate_Current),"Semantic action admission");
      for attempt in 1..64 loop pump; exit when self.actions = base_actions + 1; end loop;
      require(self.actions = base_actions + 1 and then not MV.navigate(self.window,MV.Activate_Current),"Exactly-once effect");
    else
      require(MV.navigate(self.window,MV.Dismiss),"Explicit cancellation");
      self.pending := False; require(self.actions = base_actions,"Cancel has no selection");
    end if;
    enter_turn; Host.revoke_target(self.port,turn,target,self.key); leave_turn;
    for attempt in 1..64 loop
      pump;
      enter_turn; Host.progress_target_retirement(self.port,turn,target,self.key); leave_turn;
      query; exit when content.surface_live = 0 and then content.role_live = 0;
    end loop;
    require(content.surface_live = 0 and then content.role_live = 0 and then content.held > 0 and then
      self.returns = base_returns,"Native role/common retirement precedes held buffer release");
    if aged and then number=1 then
      require(aged_checkpoint(self.fixture,self.key.activation_epoch,self.key.request,
        self.surface_id,self.surface_instance,Interfaces.Unsigned_64(number),rejected_receipt)=1 and then
        rejected_receipt.signature=16#41474552# and then rejected_receipt.failed=1 and then
        rejected_receipt.cycles=0 and then rejected_receipt.objects=0 and then
        rejected_receipt.consumed=0 and then rejected_receipt.sequence>0,
        "Server refuses exact dead-role evidence while real buffers remain held");
      query;
      require(content.held>0 and then self.returns=base_returns,
        "Rejected checkpoint consumes neither held buffers nor target authority");
    end if;
    self.window.destroy;
    declare request : Content_Request; begin
      request.operation := 3; request.surface_id := self.surface_id;
      request.surface_instance := self.surface_instance;
      enter_turn;
      require(content_control(self.fixture,request,content) = 0,"Actual delayed buffer release");
      leave_turn;
    end;
    for attempt in 1..64 loop
      pump;
      exit when Host.snapshot(target).detached_after_return;
      enter_turn; Host.progress_target_retirement(self.port,turn,target,self.key); leave_turn;
      exit when Host.snapshot(target).detached_after_return;
    end loop;
    require(Host.snapshot(target).detached_after_return and then
      Host.snapshot(target).return_result = C.Target_Consumed and then self.returns = base_returns + 1 and then
      self.assignments = base_assignments + 1 and then self.retirements = base_retirements + 1,"Exact separate native and outer return settlement");
    Guiyom.Actions.release(item);
    for attempt in 1..64 loop pump; exit when self.action_destroyed = base_destroyed + 1; delay 0.001; end loop;
    require(self.action_destroyed = base_destroyed + 1,"Action storage released exactly once");
      if aged then
        require(host_sync(self.fixture)>=0 and then
          host_command(self.fixture,Character'Pos('S'),final_stats)=0 and then
          role_snapshot(self.fixture,role)=0,"Aged exact quiescent wire ledger");
        require(final_stats.surface_live=initial_stats.surface_live and then final_stats.buffer_live=0 and then
          final_stats.pool_live=0 and then final_stats.keyboards=0 and then
          role.client_roles=0 and then self.surface=System.Null_Address and then
          Host.snapshot(self.port).phase=C.Host_Running and then self.source_live and then
          self.session_source_live,"Aged native children settled while original owners stay live");
        if number=1 then
          require(aged_checkpoint(self.fixture,self.key.activation_epoch,self.key.request,
            self.surface_id,0,Interfaces.Unsigned_64(number),rejected_receipt)=1 and then
            rejected_receipt.cycles=0 and then rejected_receipt.objects=0 and then
            rejected_receipt.consumed=0,"Wrong incarnation preserves dead evidence and totals");
        end if;
        require(aged_checkpoint(self.fixture,self.key.activation_epoch,self.key.request,
          self.surface_id,self.surface_instance,Interfaces.Unsigned_64(number),receipt)=0 and then
          receipt.cycles=Interfaces.Unsigned_64(number) and then
          receipt.objects>previous_objects and then receipt.sequence>previous_sequence,
          "Exact completed-cycle evidence receipt before history reuse");
        previous_objects:=receipt.objects;previous_sequence:=receipt.sequence;
        if number=1 then
          require(aged_checkpoint(self.fixture,self.key.activation_epoch,self.key.request,
            self.surface_id,self.surface_instance,Interfaces.Unsigned_64(number),rejected_receipt)=1,
            "Consumed old cycle cannot consume evidence twice");
          require(role_verify(self.fixture,1,1)=-1,
            "Consumed streaming history cannot masquerade as complete legacy history");
        end if;
        -- The raw receipt is emitted before the next cycle can reuse history.
        Ada.Text_IO.Put_Line("FACADE_AGED_LEDGER CYCLE" & number'Image &
          " REQUEST" & self.key.request'Image & " INSTANCE" & self.surface_instance'Image &
          " OBJECTS" & receipt.objects'Image & " SEQUENCE" & receipt.sequence'Image &
          " EPOCH" & self.key.activation_epoch'Image & " HOST" & receipt.echoed.host_id'Image &
          " ROLE" & receipt.echoed.role_id'Image & " SURFACE" & receipt.echoed.surface_id'Image);
        Ada.Text_IO.Flush;
        if number=1 then active_fd:=host_fd_count; end if;
        require(active_fd>=0 and then host_fd_count=active_fd,"Aged persistent-owner FD balance");
        Ada.Text_IO.Put_Line("PASS native-facade-aged " &
          (if select_this then "select" else "cancel") & " selected");
        if number=1 or else number mod progress_every=0 or else number=cycles then
          require(host_resources(sample)=0 and then sample.rss_bytes<=rss_limit_bytes and then
            sample.peak_rss_bytes<=rss_limit_bytes,"Aged process resource ceiling");
          require(sample.user_us>=initial_resources.user_us and then
            sample.system_us>=initial_resources.system_us,"Aged monotonic CPU counters");
          Ada.Text_IO.Put_Line("FACADE_AGED_RESOURCE ITERATIONS" & number'Image &
            " CASES" & number'Image & " ELAPSED_US" & Interfaces.Unsigned_64'Image(
              Interfaces.Unsigned_64(Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-started)*1_000_000)) &
            " FD" & active_fd'Image & " RSS" & sample.rss_bytes'Image &
            " VSIZE" & sample.virtual_bytes'Image & " PEAK_RSS" & sample.peak_rss_bytes'Image &
            " USER_US" & Interfaces.Unsigned_64'Image(sample.user_us-initial_resources.user_us) &
            " SYSTEM_US" & Interfaces.Unsigned_64'Image(sample.system_us-initial_resources.system_us));
          Ada.Text_IO.Flush;
        end if;
      end if;
    end run_cycle;
  begin
    require(Aged_Request'Size=48*8 and then Aged_Observation'Size=104*8 and then
      Menu_Request'Size = 112*8 and then Menu_Observation'Size = 132*8,"Fixture menu ABI");
    self.fixture := role_open((if selected_queue then 1 else 0));
    require(self.fixture /= System.Null_Address,"Facade native peer fixture");
    identity := (self'Address,identity_number,identity_number);
    declare request : Menu_Request; begin
      request.width := 240; request.height := 192; request.background := 16#ffffffff#;
      require(menu_control(self.fixture,request,pixels) = 0,"Enable native menu raster oracle");
    end;
    okay(Host.create_provider(owner,host_display(self.fixture),host_seat(self.fixture),
      identity,install'Access,self.port,role_compositor(self.fixture),
      (if selected_queue then (C.Supplied_Queue,role_queue(self.fixture)) else (kind => C.Default_Queue)),
      content_shm(self.fixture),content_format(self.fixture) = 1));
    -- Reuse the public default composition's profile. No default Session is
    -- created, so its extra setup owner opens no native display connection.
    -- It outlives all borrowed Runtime leases; no test-only provider is staged.
    okay(Guiyom.Default_Runtime.initialize(profile_owner));
    okay(Guiyom.Runtime.initialize(runtime,Host.get_provider(owner),
      Guiyom.Runtime.get_rendering_profile(
        Guiyom.Default_Runtime.get_runtime(profile_owner).all)));
    Guiyom.Session.initialize(session,runtime);
    begin
      Guiyom.Session.register_event_sources(session,self'Address,register_session'Access);
      raise Program_Error with "Throwing host registration was swallowed";
    exception when failure : Session_Registration_Failed =>
      require(Ada.Exceptions.Exception_Message(failure) = "expected host registration failure"
        and then self.session_source_live and then self.session_dispatch /= null,
        "Original registration exception and exact caller capture survive SAL boundary");
    end;
    require(self.source_live and then Host.is_bound(self.port),"Public registrations and exact binding");
    started := Ada.Real_Time.Clock;
    if aged then
      require(selected_queue and then progress_every>0 and then progress_every<=cycles and then
        rss_limit_bytes>0 and then process_fd>=0,"Explicit bounded aged owner plan");
      require(host_resources(initial_resources)=0,"Initial aged resources");
      require(host_sync(self.fixture)>=0 and then
        host_command(self.fixture,Character'Pos('S'),initial_stats)=0 and then
        initial_stats.surface_live>0 and then initial_stats.pool_live=0 and then
        initial_stats.buffer_live=0,"Exact persistent host-only native baseline");
    end if;
    for number in 1..cycles loop
      run_cycle(number,(if aged then number mod 2=0 else select_item));
    end loop;
    Host.request_stop(self.port); Host.progress_after_return(self.port);
    for attempt in 1..64 loop exit when Host.snapshot(self.port).native_settled; pump; end loop;
    require(Host.snapshot(self.port).native_settled,"Facade native stop settlement");
    self.source_live := False; self.work := null; self.work_data := System.Null_Address;
    self.command_fd := Guiyom.Session.INVALID_DESCRIPTOR;
    Host.acknowledge_removal(self.port,(identity,True,True,False));
    require(not Host.is_bound(self.port),"Exact source removal consumes Port");
    -- All dispatch calls returned. Removing this sole caller-owned poll-set
    -- entry prevents future opportunities before Session descriptor teardown.
    self.session_source_live := False; self.session_dispatch := null;
    self.session_data := System.Null_Address;
    self.session_fd := Guiyom.Session.INVALID_DESCRIPTOR;
    Guiyom.Session.finalize(session);
    okay(Guiyom.Runtime.shutdown(runtime)); okay(Guiyom.Runtime.finalize(runtime));
    okay(Guiyom.Default_Runtime.finalize(profile_owner)); okay(Host.destroy_provider(owner));
    require(host_sync(self.fixture) >= 0,"Final host wire settlement before disconnect");
    require(host_command(self.fixture,Character'Pos('S'),final_stats) = 0,
      "Final native stats reply");
    require(final_stats.buffer_live = 0 and then final_stats.pool_live = 0 and then final_stats.keyboards = 0,
      "Native child balance and no Guiyom keyboard acquisition");
    host_close(self.fixture);
    if aged then
      require(host_fd_count=process_fd,"Aged final process descriptor balance");
      Ada.Text_IO.Put_Line("PASS native-facade-aged-repeat" & cycles'Image & " CASES" & cycles'Image &
        " ACTIVE_FD" & active_fd'Image & " FD" & process_fd'Image & "->" & host_fd_count'Image);
    else
      Ada.Text_IO.Put_Line("PASS native-facade " & (if select_item then "select" else "cancel") &
        (if selected_queue then " selected" else " default"));
    end if;
  exception when failure : others =>
    -- Unknown native ownership is contained, not speculatively finalized.
    begin
      Ada.Text_IO.Put_Line("FAIL native-facade " & Ada.Exceptions.Exception_Information(failure));
      Ada.Text_IO.Flush;
    exception when others => null; end;
    GNAT.OS_Lib.OS_Exit(87);
  end run_case;
  procedure run
    (iterations : Positive := 1;
     progress_every : Natural := 0;
     rss_limit_bytes : Interfaces.Unsigned_64 := 0)
  is
    use type Ada.Real_Time.Time;
    baseline, final_count : Interfaces.C.int;
    next_identity : Interfaces.Unsigned_64 := 0;
    cases : Natural := 0;
    started : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
    initial_resources : Resources;
    procedure observe (iteration : Positive) is
      sample : Resources;
      descriptors : constant Interfaces.C.int := host_fd_count;
      elapsed_us : constant Interfaces.Unsigned_64 :=
        Interfaces.Unsigned_64
          (Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-started)*1_000_000);
    begin
      require(host_resources(sample)=0,"Quiescent resource observation failed");
      require(descriptors=baseline,"Quiescent descriptor growth");
      require(sample.rss_bytes<=rss_limit_bytes and then
              sample.peak_rss_bytes<=rss_limit_bytes,"Explicit process RSS ceiling");
      require(sample.user_us>=initial_resources.user_us and then
              sample.system_us>=initial_resources.system_us,"Monotonic CPU counters");
      Ada.Text_IO.Put_Line("FACADE_RESOURCE ITERATIONS" & iteration'Image &
        " CASES" & cases'Image & " ELAPSED_US" & elapsed_us'Image &
        " FD" & descriptors'Image & " RSS" & sample.rss_bytes'Image &
        " VSIZE" & sample.virtual_bytes'Image & " PEAK_RSS" & sample.peak_rss_bytes'Image &
        " USER_US" & Interfaces.Unsigned_64'Image(sample.user_us-initial_resources.user_us) &
        " SYSTEM_US" & Interfaces.Unsigned_64'Image(sample.system_us-initial_resources.system_us));
      Ada.Text_IO.Flush;
    end observe;
  begin
    require(iterations<=50_000,"Explicit bounded facade repetition");
    require(progress_every<=iterations and then
      ((progress_every=0 and then rss_limit_bytes=0) or else
       (progress_every>0 and then rss_limit_bytes>0)),"Explicit bounded observation");
    if progress_every>0 then
      require(host_resources(initial_resources)=0,"Initial resource observation failed");
      require(initial_resources.rss_bytes<=rss_limit_bytes and then
              initial_resources.peak_rss_bytes<=rss_limit_bytes,"Initial RSS ceiling");
    end if;
    for iteration in 1..iterations loop
      for selected in Boolean loop
        for select_item in Boolean loop
          next_identity := next_identity + 1;
          run_case(next_identity,selected,select_item); cases := cases + 1;
        end loop;
      end loop;
      if iteration = 1 then baseline := host_fd_count; require(baseline >= 0,"Warmed FD observation"); end if;
      if progress_every>0 and then
        (iteration=1 or else iteration mod progress_every=0 or else iteration=iterations)
      then
        observe(iteration);
      end if;
    end loop;
    final_count := host_fd_count;
    require(cases = 4*iterations and then final_count = baseline,"Exact facade case count/descriptor balance");
    Ada.Text_IO.Put_Line("PASS native-facade-repeat" & iterations'Image & " CASES" & cases'Image &
      " FD" & baseline'Image & "->" & final_count'Image);
  end run;
  procedure run_aged(cycles : Positive; progress_every : Positive;
    rss_limit_bytes : Interfaces.Unsigned_64) is
  begin
    require(cycles in 2..50_000,"Bounded same-owner cycle count");
    run_case(1,True,False,cycles,progress_every,rss_limit_bytes);
  end run_aged;
end Wayland_Host_Facade_Probe;

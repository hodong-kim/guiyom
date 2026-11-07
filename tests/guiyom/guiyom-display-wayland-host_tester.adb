with Clair.Errno;
with Guiyom.Widget.Menu_View;
with Guiyom.Widget.Menu_View.Construction;
with Guiyom.Widget.Menu_View.Wire_Tester;
with Guiyom.Menus;
with Guiyom.Actions;
with Guiyom.Theme;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Session_Internals;
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Ada.Real_Time;
with Ada.Text_IO;
with GNAT.OS_Lib;
with System.Address_To_Access_Conversions;
with Guiyom.Display.Wayland.Host_Binding;
with Guiyom.Display.Wayland.Host_Binding.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Construction;
with Guiyom.Widget.Window.Tester;
with Guiyom.Display_Commands.Channel;
with Guiyom.Display.Command_Execution;
with Guiyom.Protocol.Window_Control;
with Guiyom.Runtime;
with Guiyom.Raster_Allocation;
with Guiyom.Renderer;
with Guiyom.Render_Commands;
with Guiyom.Events;
with Guiyom.Window_Control;
with Guiyom.Session;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.Tester;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;

package body Guiyom.Display.Wayland.Host_Tester is
  package HB renames Guiyom.Display.Wayland.Host_Binding;
  package ST renames Guiyom.Session.Tester;
  package PF renames Guiyom.Rendering_Profile.Skia.Test_Fixture;
  use type Interfaces.C.int;
  use type Clair.Status.Code;
  use type Guiyom.Session.Session_Lifecycle_State;
  use type Clair.IO.Descriptor;
  use type Guiyom.Renderer.Renderer_Access;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Display_Factory.Terminal_Failure_Policy;
  use type Guiyom.Display_Factory.Release_Preparation_Outcome;

  type Stats is record
    created, live, released, surfaces, keyboards : Interfaces.C.int;
    surface_live, pool_live, buffer_live, callback_created : Interfaces.C.int;
  end record with Convention => C;
  function host_fd_count return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_fd_count";
  function host_abi_supported return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_abi_supported";
  function host_open (version, capability : Interfaces.C.int) return System.Address
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_open";
  procedure host_close (fixture : System.Address)
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_close";
  function host_display (fixture : System.Address) return System.Address
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_display";
  function host_seat (fixture : System.Address) return System.Address
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_seat";
  function host_surface (fixture : System.Address) return System.Address
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_surface";
  function host_capability (fixture : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_capability";
  function host_sync (fixture : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_sync";
  function host_command
    (fixture : System.Address; command : Interfaces.C.int; result : out Stats)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_host_fixture_command";
  function host_events (fixture : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_events";
  function host_ready (fd, timeout_ms : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_ready";
  type Disposal_Objects is record
    surface, pool, buffer, address : System.Address := System.Null_Address;
    fd : Interfaces.C.int := -1;
    size : Interfaces.C.int := 0;
  end record with Convention => C;
  type Slot_Observation is record
    enabled,held,commits,detaches,releases,failed : Interfaces.C.int;
  end record with Convention=>C;
  function slot_control(fixture:System.Address; operation:Interfaces.C.int;
    id:Interfaces.Unsigned_32; result:out Slot_Observation) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_slot_fixture_control";
  function slot_proxy_id(proxy:System.Address) return Interfaces.Unsigned_32
    with Import,Convention=>C,External_Name=>"guiyom_wayland_slot_fixture_proxy_id";
  function slot_dispatch(fixture:System.Address) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_slot_fixture_dispatch";
  function native_display_error(display:System.Address) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"wl_display_get_error";
  function slot_display_fd(fixture:System.Address) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_slot_fixture_display_fd";
  function slot_allocate(fixture,surface:System.Address; objects:out Disposal_Objects)
    return Interfaces.C.int with Import,Convention=>C,
    External_Name=>"guiyom_wayland_slot_fixture_allocate";
  function allocate_disposal
    (fixture : System.Address; objects : out Disposal_Objects; minimum_fd : Interfaces.C.int)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_host_fixture_allocate_disposal";
  function flush_barrier (fixture : System.Address; result : out Stats)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_host_fixture_flush_barrier";
  function bad_fd_errno return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_host_fixture_bad_fd_errno";
  function invalidate_fd (fd : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_invalidate_fd";
  function sentinel_fd (fd : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_sentinel";
  function fd_alive (fd : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_fd_alive";
  function mapping_alive (address : System.Address; size : Interfaces.C.int)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_host_fixture_mapping_alive";
  procedure disconnect_owned (fixture : System.Address; objects : Disposal_Objects)
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_disconnect";
  function create_buffer_listener
    (buffer, busy, ctx : System.Address; handle : Interfaces.Unsigned_64)
    return System.Address with Import, Convention => C,
    External_Name => "guiyom_wayland_buffer_listener_create";
  package Surface_Conversions is new
    System.Address_To_Access_Conversions (Surface_Context);
  type Event_Hook is access procedure (data : System.Address; kind : Interfaces.C.int)
    with Convention => C;
  procedure host_hook (fixture : System.Address; hook : Event_Hook; data : System.Address)
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_hook";

  type Mode is (Normal, No_Acquisition, Retained, Stop_During_Install,
                Work_During_Install, No_Capability, Capability_Removed,
                Connection_Lost, Install_Unknown, Removal_Unknown,
                Wrong_Class, Wrong_Connection, Unsupported_ABI);
  Install_Error : exception;
  -- Fixture-host issuer only, not a production Guiyom registry/counter. Repeated
  -- fixtures reuse stack addresses, so their host-issued IDs must not repeat.
  type Campaign_Owner is limited record
    next_identity : Interfaces.Unsigned_64 := 0;
  end record;
  type Host_State is limited record
    fixture : System.Address := System.Null_Address;
    session : access Guiyom.Session.Context := null;
    port : aliased HB.Port;
    mode : Host_Tester.Mode := Normal;
    fd : Clair.IO.Descriptor := Clair.IO.INVALID_DESCRIPTOR;
    work : Host_Work_Callback := null;
    data : System.Address := System.Null_Address;
    installs : Natural := 0;
    source_live : Boolean := False;
    callback_failed, stopped, finalize_rejected, nested_rejected : Boolean := False;
    install_progress_rejected : Boolean := False;
  end record;
  package State_Conversions is new System.Address_To_Access_Conversions (Host_State);

  procedure require (condition : Boolean; message : String) is
  begin
    if not condition then raise Program_Error with message; end if;
  end require;
  procedure okay (status : Clair.Status.Code) is
  begin
    require (status = Clair.Status.OK, "Host fixture owner operation failed");
  end okay;
  procedure command (state : Host_State; value : Character; result : out Stats) is
  begin
    require (host_command (state.fixture, Character'Pos(value), result) = 0,
             "Synthetic host control failed");
  end command;

  procedure install
    (registration : in out Host_Registration;
     command_fd : Clair.IO.Descriptor;
     work : Host_Work_Callback; data : System.Address)
  is
    state : constant State_Conversions.Object_Pointer :=
      State_Conversions.To_Pointer (registration.identity.owner);
    permit : HB.Turn;
  begin
    state.installs := state.installs + 1;
    state.fd := command_fd;
    state.work := work;
    state.data := data;
    registration.native_token := state.all'address;
    registration.pointer_available := host_capability (state.fixture) /= 0;
    if state.mode = No_Acquisition then
      registration.result := Host_No_Acquisition;
      raise Install_Error with "original install failure";
    end if;
    state.source_live := True;
    if state.mode = Install_Unknown then
      registration.result := Host_Unknown;
      raise Install_Error with "original install failure";
    end if;
    registration.result := Host_Installed;
    if state.mode in Stop_During_Install | Work_During_Install then
      if state.mode = Stop_During_Install then HB.request_stop (state.port);
      else work.all (data); end if;
      begin
        HB.progress_after_return (state.port);
      exception
        when Program_Error => state.install_progress_rejected := True;
      end;
      require (state.install_progress_rejected and then
        not HB.try_begin_turn (state.port, True, permit),
        "Pending install must reject premature after-return/native turn");
      raise Install_Error with "original install failure";
    elsif state.mode = Retained then
      registration.result := Host_Known_Retained;
      raise Install_Error with "original install failure";
    end if;
  end install;

  procedure on_event (data : System.Address; kind : Interfaces.C.int)
    with Convention => C;
  procedure on_event (data : System.Address; kind : Interfaces.C.int) is
    state : constant State_Conversions.Object_Pointer := State_Conversions.To_Pointer(data);
    nested : HB.Turn;
  begin
    if state.stopped or else not HB.is_bound (state.port) then return; end if;
    if (state.mode = Normal and then kind = 1) or else
       (state.mode = Capability_Removed and then kind = 2 and then
        host_capability (state.fixture) = 0)
    then
      HB.request_stop (state.port);
      state.stopped := True;
      state.nested_rejected := not HB.try_begin_turn (state.port, False, nested);
      begin
        Guiyom.Session.finalize (state.session.all);
      exception
        when failure : Program_Error =>
          state.finalize_rejected :=
            Ada.Exceptions.Exception_Message(failure) =
            "Wayland host: Session finalize requires the after-return stop boundary";
      end;
    end if;
  exception
    when others => state.callback_failed := True;
  end on_event;

  procedure expect_retry (session : in out Guiyom.Session.Context) is
    rejected : Boolean := False;
  begin
    begin
      Guiyom.Session.finalize (session);
    exception
      when failure : others =>
        require (Ada.Exceptions.Exception_Message (failure) =
          "Guiyom.Session: teardown remains retryable at PREPARE_DISPLAY_RELEASE: " &
          "Guiyom.Session: Display release preparation is retryable",
          "Expected exact known-retained Factory release");
        rejected := True;
    end;
    require (rejected and then not ST.session_is_quarantined_for_test (session),
             "Pending host registration must remain known-retained");
  end expect_retry;

  procedure run_case
    (campaign : in out Campaign_Owner; version : Positive; selected : Mode;
     prior : access Host_Identity := null) is
    state : aliased Host_State;
    other_fixture : System.Address := System.Null_Address;
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    owner : Provider_Owner;
    profile : PF.Context;
    turn : HB.Turn;
    identity : Host_Identity;
    stats_before, stats_after : Stats;
    primary_seen, rejected : Boolean := False;
    returned : Guiyom.Display.Native_Creation_Outcome;
    display, seat : System.Address;
    retirement_opportunities : Natural := 0;
    previous_events : Interfaces.C.int;
    unsupported : constant Boolean :=
      version not in 3 .. 7 or else selected in Wrong_Class | Wrong_Connection | Unsupported_ABI;

    procedure check_lifecycle_observation
      (expected : Guiyom.Session.Session_Lifecycle_State)
    is
      saved_status : constant Guiyom.Runtime.Status_Code :=
        Guiyom.Session.get_lifecycle_failure_status (session);
      saved_installs : constant Natural := state.installs;
      saved_source_live : constant Boolean := state.source_live;
      saved_leases : constant Natural :=
        Guiyom.Runtime.get_active_session_count (runtime);
      saved_instances : constant Natural :=
        Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total;
      was_bound : constant Boolean := HB.is_bound (state.port);
      first, second : Guiyom.Session.Session_Lifecycle_State;
    begin
      -- All calls are after the lifecycle attempt has returned to this owner.
      -- An enum observation cannot consume or advance a native Host receipt.
      if was_bound then
        declare
          saved_view : constant Host_Release_View := HB.snapshot (state.port);
        begin
          first := Guiyom.Session.get_lifecycle_state (session);
          second := Guiyom.Session.get_lifecycle_state (session);
          require (HB.snapshot (state.port) = saved_view,
            "Lifecycle observations preserve the complete borrowed Host receipt");
        end;
      else
        first := Guiyom.Session.get_lifecycle_state (session);
        second := Guiyom.Session.get_lifecycle_state (session);
      end if;
      require (first = expected and then second = expected and then
        Guiyom.Session.get_lifecycle_failure_status (session) = saved_status and then
        HB.is_bound (state.port) = was_bound and then
        state.installs = saved_installs and then
        state.source_live = saved_source_live and then
        Guiyom.Runtime.get_active_session_count (runtime) = saved_leases and then
        Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total = saved_instances,
        "Repeated lifecycle observations preserve error, registration and exact owners");
    end check_lifecycle_observation;
  begin
    state.mode := selected;
    state.session := session'unchecked_access;
    state.fixture := host_open (Interfaces.C.int(version),
                                (if selected = No_Capability then 0 else 1));
    require (state.fixture /= System.Null_Address, "Native fixture initialization");
    if campaign.next_identity=Interfaces.Unsigned_64'Last then
      raise Program_Error with "Fixture host identity exhausted";
    end if;
    campaign.next_identity := campaign.next_identity + 1;
    identity := (owner => state'address, binding => campaign.next_identity,
                 registration => campaign.next_identity);
    display := host_display (state.fixture);
    seat := host_seat (state.fixture);
    if selected = Wrong_Class then seat := host_surface (state.fixture);
    elsif selected = Wrong_Connection then
      other_fixture := host_open (Interfaces.C.int(version), 1);
      require (other_fixture /= System.Null_Address, "Second exact connection");
      seat := host_seat (other_fixture);
    end if;
    okay (HB.create_provider (owner, display, seat, identity, install'access, state.port));
    okay (PF.initialize (profile));
    okay (Guiyom.Runtime.initialize
      (runtime, get_provider(owner), PF.get_profile(profile)));
    require (Provider_Implementation_Access(owner.provider).get_terminal_failure_policy = Guiyom.Display_Factory.Retire_Only,
             "Borrowed Provider policy is immutable Retire_Only");
    command (state, 'S', stats_before);
    check_lifecycle_observation (Guiyom.Session.Session_Closed);
    begin
      Guiyom.Session.initialize (session, runtime);
    exception
      when failure : Install_Error =>
        require (Ada.Exceptions.Exception_Message(failure) = "original install failure",
                 "Cleanup must preserve original installation occurrence");
        primary_seen := True;
      when failure : Program_Error =>
        require (unsupported or else selected = No_Capability,
                 "Unexpected startup contract failure: " & Ada.Exceptions.Exception_Message(failure));
        primary_seen := True;
    end;
    if selected = Install_Unknown then
      check_lifecycle_observation (Guiyom.Session.Session_Quarantined);
      require (primary_seen and then HB.is_bound(state.port) and then
        HB.snapshot(state.port).phase = Host_Uncertain and then
        ST.session_is_quarantined_for_test(session) and then
        Guiyom.Runtime.get_active_session_count(runtime) = 1 and then
        Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total = 1,
        "Unknown installation must retain exact Port/Context/Provider/Runtime");
      for attempt in 1 .. 8 loop
        begin Guiyom.Session.finalize(session);
        exception when Program_Error => null; end;
      end loop;
      require (state.installs = 1 and then state.source_live and then
        Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total = 1,
        "Unknown installation cannot retry or remove registration");
      check_lifecycle_observation (Guiyom.Session.Session_Quarantined);
      Ada.Text_IO.Put_Line("PASS borrowed-host-install-unknown retained no-retry");
      Ada.Text_IO.Flush; GNAT.OS_Lib.OS_Exit(86);
    end if;
    if unsupported or else selected = No_Acquisition then
      check_lifecycle_observation (Guiyom.Session.Session_Closed);
      require (primary_seen and then not HB.is_bound(state.port) and then
        Guiyom.Session.is_closed(session) and then
        state.installs = (if unsupported then 0 else 1),
        "Unsupported/no-acquisition startup must not retain registration");
    else
      require (HB.is_bound(state.port), "Adopted host Port must remain available");
      if selected in Normal | Capability_Removed | Connection_Lost | Removal_Unknown then
        check_lifecycle_observation (Guiyom.Session.Session_Open);
        require (not primary_seen and then Context_Access(state.port.ctx).backend_task = null and then
          Context_Access(state.port.ctx).registry = System.Null_Address and then
          Context_Access(state.port.ctx).clipboard_state = System.Null_Address and then
          Context_Access(state.port.ctx).get_fd = Clair.IO.INVALID_DESCRIPTOR,
          "Borrowed startup must not create an independent connection executor");
        declare
          second : Guiyom.Session.Context;
          second_rejected : Boolean := False;
        begin
          begin Guiyom.Session.initialize(second,runtime);
          exception
            when failure : Program_Error =>
              require(Ada.Exceptions.Exception_Message(failure)=
                "Guiyom.Session: Runtime display creation failed",
                "Second borrowed instance must reject at existing creation reservation");
              second_rejected := True;
          end;
          require(second_rejected and then Guiyom.Session.is_closed(second) and then
            Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=1 and then
            Guiyom.Runtime.get_active_session_count(runtime)=1 and then state.installs=1,
            "Single borrowed instance rejection preserves original registration and lease");
        end;
        require (HB.try_begin_turn(state.port, False, turn), "Initial host turn");
        declare
          first : constant Interfaces.Unsigned_64 := turn.incarnation;
          second : Interfaces.Unsigned_64;
          other, stale : HB.Turn;
          refused : Boolean;
          procedure reject_stale_end is
          begin
            refused := False;
            begin
              HB.end_turn(stale);
            exception
              when failure : Program_Error =>
                require(Ada.Exceptions.Exception_Message(failure)=
                  "Wayland host: no unborrowed admitted turn",
                  "Stale Turn rejection must be exact protected-owner admission");
                refused := True;
            end;
            require(refused and then HB.snapshot(state.port).turn_active,
              "Old Turn cannot end the replacement's actual owner Turn");
          end reject_stale_end;
        begin
          require(first /= 0 and then first=HB.snapshot(state.port).turn_incarnation,
            "Admitted Turn captures exact receipt-owner incarnation");
          require(not HB.try_begin_turn(state.port,False,other) and then
            other.incarnation=0 and then HB.snapshot(state.port).turn_incarnation=first,
            "Busy begin preserves both owner witness and unadmitted permit");
          stale.ctx := turn.ctx;
          stale.incarnation := first;
          HB.end_turn(turn);
          require(turn.incarnation=0,"End consumes local Turn witness");
          require(HB.try_begin_turn(state.port,False,turn),"Same-storage replacement Turn");
          second := turn.incarnation;
          require(second=first+1,"Same-storage reuse receives a new incarnation");
          reject_stale_end;
          require(HB.snapshot(state.port).turn_incarnation=second,
            "Stale end preserves same-storage replacement witness");
          HB.end_turn(turn);
          require(HB.try_begin_turn(state.port,False,other),"Distinct-storage replacement Turn");
          stale.incarnation := second;
          require(other.incarnation=second+1,"Different storage shares exact owner sequence");
          reject_stale_end;
          require(HB.snapshot(state.port).turn_incarnation=other.incarnation,
            "Stale end preserves distinct-storage replacement witness");
          HB.end_turn(other);
          require(HB.try_begin_turn(state.port,False,turn),"Resume initial native work Turn");
          Ada.Text_IO.Put_Line("PASS borrowed-host-turn-incarnation");
        end;
        require (host_sync(state.fixture) >= 0, "Host flush/dispatch pointer acquisition");
        HB.end_turn(turn);
        ST.queue_cleanup_commands_for_test (session, 1, stopped => False);
        require (host_ready(Interfaces.C.int(state.fd),1000)=1,
                 "Running work must be driven by the registered command fd");
        require (HB.try_begin_turn(state.port,False,turn),"Running source turn");
        state.work.all(state.data);
        HB.end_turn(turn);
        require (host_ready(Interfaces.C.int(state.fd),0)=0 and then
          HB.snapshot(state.port).phase=Host_Running,
          "Actual registered work callback consumes published inert command");
        command(state, 'S', stats_after);
        require (stats_after.created = stats_before.created + 1 and then
          stats_after.keyboards = 0 and then stats_after.surfaces = stats_before.surfaces,
          "Exactly one owned pointer child; no keyboard or Window");
        begin
          returned := Context_Access(state.port.ctx).create_window
            ((others => <>), (10,10), "forbidden");
        exception when Program_Error => rejected := True; end;
        require (rejected, "NoWindow binding rejects create before native acquisition");
        declare
          measured:Guiyom.Widget.Window.Handle:=Guiyom.Widget.Window.NULL_HANDLE;
          compose_calls:Natural:=0;
          fixed_rejected:Boolean:=False;
          before_measured,after_measured:Stats;
          procedure compose_measured(widget:Guiyom.Widget.Widget_Access;size:in out Guiyom.Size) is
            pragma Unreferenced(widget);
          begin compose_calls:=compose_calls+1;size:=(10,10);end compose_measured;
        begin
          require(not Context_Access(state.port.ctx).get_native_window_capabilities.resizable_control,
            "Borrowed NoWindow capability remains honestly non-resizable");
          command(state,'S',before_measured);
          require(HB.try_begin_turn(state.port,False,turn),"Unprepared measured-construction Turn");
          begin
            -- Deliberately omit preparation and require_fixed_size: measured
            -- construction still defaults to requiring native fixed size.
            -- Only exact internal role-only callers may explicitly opt out.
            measured:=Guiyom.Widget.Window.Construction.create_measured
              (context=>session'Unchecked_Access,title=>"Forbidden unprepared measured Window",
               policy=>Guiyom.DEFAULT_WINDOW_CREATION_POLICY,compose=>compose_measured'access);
          exception when failure:Guiyom.Session.Widget_Bridge.Initial_Fixed_Size_Unsupported=>
            require(Ada.Exceptions.Exception_Message(failure)=
              "Initial fixed-size control unavailable",
              "Exact initial fixed-size preflight rejection");
            fixed_rejected:=True;
          end;
          if not measured.is_null then measured.destroy;end if;
          require(fixed_rejected and then compose_calls=0 and then
            HB.snapshot(state.port).turn_active and then not HB.snapshot(state.port).operation_borrowed and then
            HB.snapshot(state.port).phase=Host_Running,
            "Unprepared default measured construction rejects before compose without borrowing/stopping host");
          require(host_sync(state.fixture)>=0,"Observe no native acquisition inside exact measured Turn");
          HB.end_turn(turn);HB.progress_after_return(state.port);
          require(not HB.snapshot(state.port).turn_active and then not HB.snapshot(state.port).operation_borrowed,
            "Measured rejection leaves exact Turn and operation ownership returned");
          command(state,'S',after_measured);
          -- The explicit host_sync contributes one wl_display callback.
          require(after_measured.surfaces=before_measured.surfaces and then
            after_measured.surface_live=before_measured.surface_live and then
            after_measured.buffer_live=before_measured.buffer_live and then
            after_measured.pool_live=before_measured.pool_live and then
            after_measured.callback_created=before_measured.callback_created+1 and then
            not Context_Access(state.port.ctx).get_native_window_capabilities.resizable_control and then
            Guiyom.Runtime.get_active_session_count(runtime)=1 and then
            Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=1,
            "No native/Renderer backing acquisition or capability/provider bypass for unprepared measured Window");
        end;
        rejected := False;
        begin
          Context_Access(state.port.ctx).present(Guiyom.NULL_WINDOW_HANDLE,0);
        exception when Program_Error => rejected := True; end;
        require(rejected,"Borrowed presentation rejects missing handle outside host operation");
        pragma Unreferenced(returned);
        ST.queue_cleanup_commands_for_test
          (session, WAYLAND_CONTROL_COMMAND_BUDGET * 3 + 1);
        host_hook(state.fixture, on_event'access, state'address);
        if selected in Normal | Capability_Removed then
          command(state, (if selected = Normal then 'E' else 'N'), stats_after);
          require (HB.try_begin_turn(state.port, False, turn), "Real callback outer turn");
          require (host_sync(state.fixture) >= 0, "Real native event dispatch");
          require (state.stopped and then state.finalize_rejected and then
            state.nested_rejected and then not state.callback_failed,
            "Callback stop rejects nested dispatch and direct Session finalize");
          HB.end_turn(turn);
        else
          if selected = Connection_Lost then
            require(HB.try_begin_turn(state.port,False,turn),"Loss dispatch turn");
            command(state,'L',stats_after);
            require(host_sync(state.fixture)<0,"Host must observe actual transport loss");
            HB.request_stop(state.port,Integer(Clair.Status.INTERNAL_ERROR));
            require(not Context_Access(state.port.ctx).get_terminal_failure.pending,
                    "Callback/native turn cannot publish terminal failure early");
            HB.end_turn(turn);
          else
            HB.request_stop(state.port);
          end if;
        end if;
        host_hook(state.fixture, null, System.Null_Address);
        if selected=Normal then
          -- Queue another real native delivery BEFORE owned proxy retirement.
          -- The later host dispatch must not call the destroyed child listener.
          command(state,'E',stats_after);
        end if;
        rejected := False;
        begin Guiyom.Session.finalize(session);
        exception when Program_Error => rejected := True; end;
        require(rejected,"End_Turn alone is not the after-return stop proof");
      else
        require(primary_seen,"Partial installation must preserve startup failure");
        check_lifecycle_observation (Guiyom.Session.Session_Closing);
        HB.request_stop(state.port);
      end if;
      HB.progress_after_return(state.port);
      if selected = Connection_Lost then
        require(Context_Access(state.port.ctx).get_terminal_failure.pending and then
          Context_Access(state.port.ctx).get_terminal_failure.code=Integer(Clair.Status.INTERNAL_ERROR),
          "After-return publishes the first transport failure through existing ingress");
      end if;
      expect_retry(session);
      check_lifecycle_observation (Guiyom.Session.Session_Closing);
      if selected = Connection_Lost then
        -- Host terminates all future display dispatch, after the old turn returned.
        HB.acknowledge_terminal_disposal
          (state.port, (identity, True, True));
      end if;
      loop
        require(host_ready(Interfaces.C.int(state.fd),1000)=1,
                "Pending retirement must retain real command-fd readiness");
        require(HB.try_begin_turn(state.port,True,turn),"Retirement turn admission");
        if retirement_opportunities=0 then
          declare
            stale : HB.Turn;
            before : Host_Release_View;
            refused : Boolean := False;
          begin
            stale.ctx:=turn.ctx;stale.incarnation:=turn.incarnation;stale.retirement:=True;
            HB.end_turn(turn);
            require(HB.try_begin_turn(state.port,True,turn),"Replacement retirement Turn");
            before:=HB.snapshot(state.port);
            begin HB.progress_retirement(state.port,stale);
            exception when failure:Program_Error=>
              require(Ada.Exceptions.Exception_Message(failure)=
                "Wayland host: retirement requires exact Turn","Exact stale retirement guard");
              refused:=True;
            end;
            require(refused and then HB.snapshot(state.port)=before,
              "Stale retirement preserves complete current receipt before native work");
          end;
        end if;
        HB.progress_retirement(state.port,turn);
        HB.end_turn(turn);
        retirement_opportunities := retirement_opportunities + 1;
        exit when HB.snapshot(state.port).native_settled;
        require(retirement_opportunities <= 32,"Bounded host retirement must advance");
      end loop;
      if selected in Normal | Capability_Removed | Connection_Lost | Removal_Unknown then
        require(retirement_opportunities >= 4,
                "More-than-budget real commands must need multiple readiness turns");
      end if;
      expect_retry(session); -- Native empty is not registration-removal proof.
      check_lifecycle_observation (Guiyom.Session.Session_Closing);
      if selected = Removal_Unknown then
        HB.acknowledge_removal(state.port,(identity,False,False,True));
        begin Guiyom.Session.finalize(session); exception when Program_Error => null; end;
        check_lifecycle_observation (Guiyom.Session.Session_Quarantined);
        require(ST.session_is_quarantined_for_test(session) and then HB.is_bound(state.port)
          and then Guiyom.Runtime.get_active_session_count(runtime)=1 and then state.installs=1,
          "Ambiguous host removal must retain exact owners");
        Ada.Text_IO.Put_Line("PASS borrowed-host-removal-unknown retained no-retry");
        Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(86);
      end if;
      if prior /= null and then prior.owner /= System.Null_Address then
        rejected := False;
        begin
          HB.acknowledge_removal(state.port,(prior.all,True,True,False));
        exception when Program_Error => rejected := True; end;
        require(rejected and then HB.is_bound(state.port),
                "A completed earlier binding receipt cannot consume a fresh binding");
      end if;
      declare
        wrong : Host_Identity := identity;
      begin
        wrong.registration := wrong.registration + 1;
        rejected := False;
        begin HB.acknowledge_removal(state.port,(wrong,True,True,False));
        exception when Program_Error => rejected := True; end;
        require(rejected and then HB.is_bound(state.port),"Foreign receipt rejected before consume");
      end;
      -- Host source owner is serialized: every dispatch/work frame has returned.
      state.source_live := False;state.work := null;state.data := System.Null_Address;
      HB.acknowledge_removal(state.port,(identity,True,True,False));
      require(not HB.is_bound(state.port),"Final exact receipt consumes Port");
      Guiyom.Session.finalize(session);
      check_lifecycle_observation (Guiyom.Session.Session_Closed);
      require(Guiyom.Session.is_closed(session),"Quiescent Factory storage released");
    end if;
    if selected /= Connection_Lost then
      require(host_sync(state.fixture)>=0,"Host remains connected after Guiyom cleanup");
      command(state,'S',stats_after);
      require(stats_after.live=stats_before.live and then
        stats_after.surfaces=stats_before.surfaces and then stats_after.keyboards=0,
        "Owned child release preserves host globals, pointer and surface");
      previous_events:=host_events(state.fixture);
      command(state,'E',stats_after);
      require(host_sync(state.fixture)>=0 and then
        host_events(state.fixture)=previous_events+(if selected in No_Capability | Capability_Removed then 0 else 1),
        "Host input listener survives Guiyom detach");
    end if;
    require(Guiyom.Runtime.get_active_session_count(runtime)=0,"No leaked Runtime lease");
    -- The same immutable binding may not be recreated after successful
    -- release (including No_Acquisition). This prevents stale-receipt ABA.
    declare
      later : Guiyom.Session.Context;
      saved_installs : constant Natural := state.installs;
      refused : Boolean := False;
    begin
      begin Guiyom.Session.initialize(later,runtime);
      exception
        when failure : Program_Error =>
          require(Ada.Exceptions.Exception_Message(failure)=
            "Guiyom.Session: Runtime display creation failed",
            "Consumed binding must reject before new startup/installation");
          refused := True;
      end;
      require(refused and then Guiyom.Session.is_closed(later) and then
        state.installs=saved_installs and then not HB.is_bound(state.port) and then
        Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=0 and then
        Guiyom.Runtime.get_active_session_count(runtime)=0,
        "Consumed identity cannot be revived by sequential Session creation");
    end;
    okay(Guiyom.Runtime.shutdown(runtime));okay(Guiyom.Runtime.finalize(runtime));
    if selected=Normal and then version=7 then
      declare
        later_runtime : aliased Guiyom.Runtime.Context;
        later_session : Guiyom.Session.Context;
        refused : Boolean := False;
      begin
        okay(Guiyom.Runtime.initialize
          (later_runtime,get_provider(owner),PF.get_profile(profile)));
        begin Guiyom.Session.initialize(later_session,later_runtime);
        exception
          when failure : Program_Error =>
            require(Ada.Exceptions.Exception_Message(failure)=
              "Guiyom.Session: Runtime display creation failed",
              "Provider reacquire must preserve consumed binding authority");
            refused := True;
        end;
        require(refused and then Guiyom.Session.is_closed(later_session) and then
          state.installs=1 and then Guiyom.Runtime.get_active_session_count(later_runtime)=0,
          "Release/reacquire cannot reset the one-shot native binding");
        okay(Guiyom.Runtime.shutdown(later_runtime));
        okay(Guiyom.Runtime.finalize(later_runtime));
      end;
    end if;
    okay(PF.finalize(profile));okay(destroy_provider(owner));
    host_close(state.fixture);
    if other_fixture/=System.Null_Address then host_close(other_fixture);end if;
    if prior /= null then prior.all := identity; end if;
  exception
    when failure : others =>
      Ada.Text_IO.Put_Line("FAIL borrowed host " & Mode'Image(selected) & " v" &
        Positive'Image(version) & ": " & Ada.Exceptions.Exception_Information(failure));
      Ada.Text_IO.Flush;
      -- Never guess whether failed owner cleanup is retryable in a fixture.
      GNAT.OS_Lib.OS_Exit(87);
  end run_case;

  type Disposal_Case is (Live_Disposal, Terminal_Disposal, Lost_Disposal,
                         Disconnected_Disposal, Unknown_Disposal, Deferred_Unknown_Disposal);

  procedure run_disposal_case
    (campaign : in out Campaign_Owner; selected : Disposal_Case)
  is
    state : aliased Host_State;
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    owner : Provider_Owner;
    profile : PF.Context;
    owned : aliased Context;
    target : access Context;
    identity : Host_Identity;
    turn : HB.Turn;
    objects : Disposal_Objects;
    surface : Surface_Context_Access;
    resource : Guiyom.Display.Window_Resource_Access;
    lease : Guiyom.Display.Resource_Lease;
    handle : Guiyom.Window_Handle;
    before, after : Stats;
    primary_seen : Boolean := False;
    sentinel : Interfaces.C.int := -1;
    original_fd : Interfaces.C.int;

    procedure stop_binding is
    begin
      HB.request_stop(state.port);
      HB.progress_after_return(state.port);
    end stop_binding;

    procedure finish_binding is
    begin
      require(HB.snapshot(state.port).native_settled,"Disposal native owner settled");
      state.source_live:=False;state.work:=null;state.data:=System.Null_Address;
      HB.acknowledge_removal(state.port,(identity,True,True,False));
      Guiyom.Session.finalize(session);
      require(Guiyom.Session.is_closed(session),"Disposal Session closed");
    end finish_binding;

    procedure run_primary_rollback is
    begin
      begin
        raise Install_Error with "original disposal creation failure";
      exception
        when others =>
          rollback_failed_native_creation(target.all,lease);
          raise;
      end;
    exception
      when failure : Install_Error =>
        require(Ada.Exceptions.Exception_Message(failure)=
          "original disposal creation failure","Rollback primary occurrence");
        primary_seen:=True;
    end run_primary_rollback;
  begin
    state.fixture:=host_open(7,1);
    require(state.fixture/=System.Null_Address,"Disposal fixture initialization");
    state.session:=session'unchecked_access;
    require(campaign.next_identity<Interfaces.Unsigned_64'Last,"Disposal identity exhaustion");
    campaign.next_identity:=campaign.next_identity+1;
    identity:=(state'address,campaign.next_identity,campaign.next_identity);
    okay(HB.create_provider(owner,host_display(state.fixture),host_seat(state.fixture),
                           identity,install'access,state.port));
    okay(PF.initialize(profile));
    okay(Guiyom.Runtime.initialize(runtime,get_provider(owner),PF.get_profile(profile)));
    Guiyom.Session.initialize(session,runtime);
    target:=Context_Access(state.port.ctx);
    if selected=Disconnected_Disposal then
      -- The owned-mode oracle borrows the still-live Runtime dependencies only.
      -- It is not an owned backend startup/dispatch acceptance fixture.
      prepare_control_storage (owned);
      owned.raster_budget:=target.raster_budget;
      owned.raster_budget_waiter:=target.raster_budget_waiter;
      owned.raster_budget_bound:=True;
      owned.renderer_factory:=target.renderer_factory;
      owned.display:=host_display(state.fixture);
      target:=owned'unchecked_access;
    end if;
    handle:=target.allocate_handle(Guiyom.Window_Identity(campaign.next_identity));
    target.acquire_resource_lease(handle,lease);
    require(Guiyom.Display.is_valid(lease),"Disposal resource acquisition");
    resource:=lease.res;
    Guiyom.Display.create_renderer(lease,4,4);
    require(resource.renderer/=null,"Real renderer owner before disposal");
    surface:=new Surface_Context;
    require(try_set_shm_cache_reservation(target.all,64,surface.raster_reservation),
      "Reserve physical SHM bytes before allocation");
    require(allocate_disposal(state.fixture,objects,
      (if selected in Unknown_Disposal | Deferred_Unknown_Disposal then 64 else 0))=0
      and then objects.size=64,"Real native disposal allocations");
    if selected in Unknown_Disposal | Deferred_Unknown_Disposal then
      require(objects.fd>=64,"Own the actual high-floor backing descriptor before adoption");
    end if;
    original_fd:=objects.fd;
    surface.cache(0).initialized:=True;
    surface.cache(0).w:=4;surface.cache(0).h:=4;
    surface.cache(0).fd:=objects.fd;surface.cache(0).size:=objects.size;
    surface.cache(0).addr:=objects.address;surface.cache(0).pool:=objects.pool;
    surface.cache(0).wl_buffer:=objects.buffer;
    surface.cache(0).listener:=create_buffer_listener
      (objects.buffer,surface.cache(0).busy'address,target.all'address,
       Interfaces.Unsigned_64(handle));
    require(surface.cache(0).listener/=System.Null_Address,"Real native listener");
    Guiyom.Display.set_native_handle(lease,objects.surface);
    Guiyom.Display.set_device_context(lease,Surface_Conversions.To_Address
      (Surface_Conversions.Object_Pointer(surface)));
    require(host_sync(state.fixture)>=0,"Server receives physical SHM allocations");
    command(state,'S',before);
    require(before.surface_live=2 and then before.pool_live=1 and then before.buffer_live=1
      and then fd_alive(original_fd)=1 and then mapping_alive(objects.address,objects.size)=1,
      "Exact native allocation provenance");

    if selected=Live_Disposal then
      -- A preeffect authority refusal must not consume Renderer/native owners
      -- or turn known retained state into destructive ambiguity.
      run_primary_rollback;
      require(primary_seen and then resource.renderer/=null and then
        resource.native_handle=objects.surface and then
        surface.cache(0).wl_buffer=objects.buffer and then
        HB.snapshot(state.port).phase=Host_Running,
        "Admission refusal retains exact original owners");
    end if;

    if selected=Lost_Disposal then
      require(HB.try_begin_turn(state.port,False,turn),"Connection-loss turn");
      command(state,'L',after);
      require(host_sync(state.fixture)<0,"Actual server connection loss");
      HB.request_stop(state.port,Integer(Clair.Status.INTERNAL_ERROR));
      HB.end_turn(turn);HB.progress_after_return(state.port);
    else
      stop_binding;
    end if;

    if selected in Unknown_Disposal | Deferred_Unknown_Disposal then
      require(HB.try_begin_turn(state.port,True,turn),"Unknown rollback turn");
      require(invalidate_fd(original_fd)=0 and then fd_alive(original_fd)=0,
              "Invalidate only exact fixture-owned fd before production close");
      run_primary_rollback;
      HB.end_turn(turn);
      require(primary_seen and then HB.snapshot(state.port).phase=Host_Uncertain
        and then resource.renderer=null and then
        resource.native_handle=objects.surface and then
        resource.device_context=Surface_Conversions.To_Address
          (Surface_Conversions.Object_Pointer(surface)) and then
        surface.cache(0).wl_buffer=System.Null_Address and then
        surface.cache(0).pool=System.Null_Address and then
        surface.cache(0).listener=System.Null_Address and then
        surface.cache(0).addr=System.Null_Address and then surface.cache(0).fd=-1
        and then surface.cache(0).cleanup_uncertain and then
        surface.cache(0).cleanup_failure_status=Clair.Status.from_errno(bad_fd_errno)
        and then mapping_alive(objects.address,objects.size)=0 and then
        Guiyom.Raster_Allocation.reserved_bytes(surface.raster_reservation)=64,
        "Partial rollback preserves exact surviving owner and consumed fields");
      sentinel:=sentinel_fd(original_fd);
      require(sentinel=original_fd,"Serial reused descriptor sentinel");
      Guiyom.Display.release(lease);
      if selected=Deferred_Unknown_Disposal then
        target.invalidate_handle(handle);
        target.confirm_destruction(handle,Guiyom.Window_Control.Control_Revision'Last);
        require(target.deferred_resources.count=1 and then
          target.deferred_resources.items(1)=resource and then
          target.pool(Guiyom.Display.Slot_Index
            (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#)).res=null,
          "Unknown exact owner moved from active slot to deferred pool");
      end if;
      require(flush_barrier(state.fixture,after)=0 and then
        after.surface_live=2 and then after.pool_live=0 and then after.buffer_live=0,
        "Partial rollback consumed children but retained surface");
      for attempt in 1 .. 8 loop
        begin Guiyom.Session.finalize(session);exception when Program_Error=>null;end;
      end loop;
      require(ST.session_is_quarantined_for_test(session) and then
        Guiyom.Runtime.get_active_session_count(runtime)=1 and then
        Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=1 and then
        HB.is_bound(state.port) and then resource.native_handle=objects.surface
        and then resource.renderer=null and then fd_alive(sentinel)=1
        and then Guiyom.Raster_Allocation.reserved_bytes(surface.raster_reservation)=64,
        "Unknown cannot retry native children or force pool release");
      require
        ((if selected=Deferred_Unknown_Disposal then
            target.deferred_resources.count=1 and then
            target.deferred_resources.items(1)=resource and then
            target.pool(Guiyom.Display.Slot_Index
              (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#)).res=null
          else target.deferred_resources.count=0 and then
            target.pool(Guiyom.Display.Slot_Index
              (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#)).res=resource),
         "Exact Unknown owner location survives forced-cleanup rejection");
      Ada.Text_IO.Put_Line
        (if selected=Deferred_Unknown_Disposal then
           "PASS borrowed-disposal-deferred-unknown retained no-retry"
         else "PASS borrowed-disposal-unknown retained no-retry");
      Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(86);
    end if;

    if selected/=Terminal_Disposal then Guiyom.Display.release(lease);end if;
    target.invalidate_handle(handle);
    target.confirm_destruction(handle,Guiyom.Window_Control.Control_Revision'Last);
    require(target.has_deferred_resources,"Exact resource transferred to deferred owner");
    expect_retry(session);
    require(resource.renderer/=null and then surface.cache(0).wl_buffer=objects.buffer,
            "Factory preflight cannot force Renderer/native pool disposal");

    if selected=Disconnected_Disposal then
      -- The borrowed binding has no resources; close it before disconnect.
      require(HB.try_begin_turn(state.port,True,turn),"Empty borrowed retirement");
      HB.progress_retirement(state.port,turn);HB.end_turn(turn);finish_binding;
      disconnect_owned(state.fixture,objects);
      owned.display:=System.Null_Address;
      owned.cleanup_deferred_resources;
    else
      if selected=Lost_Disposal then
        require(HB.try_begin_turn(state.port,True,turn),"Known pending dead connection");
        HB.progress_retirement(state.port,turn);HB.end_turn(turn);
        require(not HB.snapshot(state.port).native_settled and then
          HB.snapshot(state.port).phase=Host_Returned_Stop and then
          resource.renderer/=null and then surface.cache(0).wl_buffer=objects.buffer,
          "Error without host barrier leaves resources untouched and retained");
        expect_retry(session);
      end if;
      if selected in Terminal_Disposal | Lost_Disposal then
        HB.acknowledge_terminal_disposal(state.port,(identity,True,True));
      end if;
      if selected=Terminal_Disposal then
        -- Retain the original exact lease across logical retirement; never
        -- manufacture or reacquire a lease from an invalidated numeric handle.
        run_primary_rollback;
        require(primary_seen and then resource.renderer/=null and then
          resource.native_handle=objects.surface and then
          HB.snapshot(state.port).phase=Host_Returned_Stop,
          "Terminal receipt without retirement Turn cannot authorize cleanup");
      end if;
      require(HB.try_begin_turn(state.port,True,turn),"Authorized disposal turn");
      if selected=Terminal_Disposal then
        surface.surface_data:=System'To_Address(1);
        run_primary_rollback;
        require(resource.renderer/=null and then resource.native_handle=objects.surface
          and then surface.cache(0).wl_buffer=objects.buffer and then
          HB.snapshot(state.port).phase=Host_Returned_Stop,
          "Unsupported role shape refuses before cleanup or Unknown");
        surface.surface_data:=System.Null_Address;
        Guiyom.Display.release(lease);
      end if;
      HB.progress_retirement(state.port,turn);HB.end_turn(turn);
      require(not target.has_deferred_resources,"Disposed resource left deferred pool");
      finish_binding;
    end if;
    -- Saved raw pointers no longer designate owners after successful cleanup.
    surface:=null;resource:=null;
    require(fd_alive(original_fd)=0 and then mapping_alive(objects.address,objects.size)=0,
            "Owned SHM descriptor and physical mapping consumed");
    if selected=Live_Disposal then
      require(host_sync(state.fixture)>=0,"Live cleanup server barrier");
      command(state,'S',after);
      require(after.surface_live=1 and then after.pool_live=0 and then after.buffer_live=0,
              "Live cleanup emits exact protocol destruction");
    elsif selected=Terminal_Disposal then
      require(flush_barrier(state.fixture,after)=0 and then
        after.surface_live=2 and then after.pool_live=1 and then after.buffer_live=1,
        "Terminal local disposal emits no native destructor requests");
    end if;
    require(Guiyom.Runtime.get_active_session_count(runtime)=0,"Disposal Runtime lease released");
    okay(Guiyom.Runtime.shutdown(runtime));okay(Guiyom.Runtime.finalize(runtime));
    okay(PF.finalize(profile));okay(destroy_provider(owner));
    host_close(state.fixture);
  exception
    when failure : others =>
      Ada.Text_IO.Put_Line("FAIL borrowed-disposal " & Disposal_Case'Image(selected) & " " &
        Ada.Exceptions.Exception_Information(failure));
      Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(87);
  end run_disposal_case;

  procedure run_disposal_unknown (deferred : Boolean := False) is
    campaign : Campaign_Owner;
  begin
    run_disposal_case(campaign,
      (if deferred then Deferred_Unknown_Disposal else Unknown_Disposal));
  end run_disposal_unknown;

  type Slot_Case is
    (Slot_Live, Slot_Terminal, Slot_Attach_Failed, Slot_Wake_Failed,
     Slot_Unknown_Active, Slot_Unknown_Deferred);

  procedure run_slot_case(campaign : in out Campaign_Owner; selected : Slot_Case) is
    type Objects_Array is array(Guiyom.Frame_Index) of Disposal_Objects;
    type IDs_Array is array(Guiyom.Frame_Index) of Interfaces.Unsigned_32;
    state : aliased Host_State;
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    owner : Provider_Owner;
    profile : PF.Context;
    turn : HB.Turn;
    identity : Host_Identity;
    target : Context_Access;
    lease : Guiyom.Display.Resource_Lease;
    resource : Guiyom.Display.Window_Resource_Access;
    surface : Surface_Context_Access;
    handle : Guiyom.Window_Handle;
    objects : Objects_Array;
    ids : IDs_Array;
    observation : Slot_Observation;
    stats : Host_Tester.Stats;
    rejected : Boolean;
    expected_holds : Natural := 4;
    order : constant array(Positive range 1..4) of Guiyom.Frame_Index := [2,0,3,1];

    procedure observe(operation : Interfaces.C.int := 2;
                      id : Interfaces.Unsigned_32 := 0) is
    begin
      require(slot_control(state.fixture,operation,id,observation)=0 and then
        observation.failed=0,"Exact delayed-release server control");
    end observe;
    procedure barrier is
    begin
      require(flush_barrier(state.fixture,stats)=0,"Slot FIFO server barrier");
    end barrier;
    procedure progress is
    begin
      require(HB.try_begin_turn(state.port,True,turn),"Slot retirement Turn");
      HB.progress_retirement(state.port,turn);
      if selected/=Slot_Terminal and then
         not HB.snapshot(state.port).terminal_disposal
      then barrier;end if;
      HB.end_turn(turn);HB.progress_after_return(state.port);
    end progress;
    procedure release_wire(slot : Guiyom.Frame_Index; retirement : Boolean) is
    begin
      observe(1,ids(slot));
      -- Server release alone is not client callback return or hold settlement.
      require(Guiyom.Display.is_valid(surface.cache(slot).hold) and then
        surface.cache(slot).busy=1,"Stalled dispatcher retains committed hold");
      require(host_ready(slot_display_fd(state.fixture),1000)>0,
              "Actual display fd reports release readiness");
      require(HB.try_begin_turn(state.port,retirement,turn),"Release dispatch Turn");
      for attempt in 1..8 loop
        require(slot_dispatch(state.fixture)>=0,"Actual native buffer release dispatch");
        exit when surface.cache(slot).busy=0;
        require(host_ready(slot_display_fd(state.fixture),1000)>0,
                "Further release dispatch requires actual fd readiness");
      end loop;
      require(surface.cache(slot).busy=0 and then
        Guiyom.Display.is_valid(surface.cache(slot).hold) and then
        Natural(resource.ref_count)=expected_holds,
        "Callback only marks release; exact hold survives callback stack");
      rejected:=False;
      begin HB.progress_after_return(state.port);
      exception when Program_Error=>rejected:=True;end;
      require(rejected,"Active outer Turn cannot settle buffer holds");
      HB.end_turn(turn);
      if selected=Slot_Wake_Failed and then slot=2 then
        okay(Guiyom.Display_Commands.Channel.consume_wakeup(
          target.channels.control_consumer.all));
        ST.fail_next_control_wakeup_for_test(session);
      end if;
      HB.progress_after_return(state.port);
      if selected=Slot_Wake_Failed and then slot=2 then
        require(HB.snapshot(state.port).wake_pending and then
          not HB.snapshot(state.port).failure_pending and then
          host_ready(Interfaces.C.int(state.fd),0)=0,
          "Buffer settlement joins failed entry signal without retry or lost demand");
        target.buffer_wake_refused_for_test:=False;
        HB.progress_after_return(state.port);
        require(not HB.snapshot(state.port).wake_pending and then
          host_ready(Interfaces.C.int(state.fd),0)=1,
          "Later explicit return signals retained buffer work");
      end if;
      expected_holds:=expected_holds-1;
      require(not Guiyom.Display.is_valid(surface.cache(slot).hold) and then
        Natural(resource.ref_count)=expected_holds,
        "Returned executor consumes exact slot hold once");
    end release_wire;
  begin
    state.session:=session'unchecked_access;
    state.fixture:=host_open(7,1);
    require(state.fixture/=System.Null_Address,"Slot host fixture");
    require(campaign.next_identity<Interfaces.Unsigned_64'Last,"Slot host ID bound");
    campaign.next_identity:=campaign.next_identity+1;
    identity:=(owner=>state'address,binding=>campaign.next_identity,
               registration=>campaign.next_identity);
    okay(HB.create_provider(owner,host_display(state.fixture),host_seat(state.fixture),
      identity,install'access,state.port));
    okay(PF.initialize(profile));
    okay(Guiyom.Runtime.initialize(runtime,get_provider(owner),PF.get_profile(profile)));
    Guiyom.Session.initialize(session,runtime);
    target:=Context_Access(state.port.ctx);
    require(HB.try_begin_turn(state.port,False,turn),"Slot initial Turn");
    require(host_sync(state.fixture)>=0,"Slot initial host dispatch");
    HB.end_turn(turn);HB.progress_after_return(state.port);
    observe(0);
    handle:=target.allocate_handle(Guiyom.Window_Identity(7001));
    target.acquire_resource_lease(handle,lease);
    require(Guiyom.Display.is_valid(lease),"Slot exact Resource lease");
    resource:=lease.res;
    Guiyom.Display.create_renderer(lease,4,4);
    surface:=new Surface_Context;
    Guiyom.Display.set_device_context(lease,surface.all'address);
    require(try_set_shm_cache_reservation(target.all,256,surface.raster_reservation),
            "Four-slot raster reservation before allocations");
    require(HB.try_begin_turn(state.port,False,turn),"Slot allocation/publication Turn");
    for slot in Guiyom.Frame_Index loop
      require(slot_allocate(state.fixture,
        (if slot=0 then System.Null_Address else objects(0).surface),objects(slot))=0,
        "Four actual SHM slot allocations");
      if slot=0 then Guiyom.Display.set_native_handle(lease,objects(0).surface);end if;
      surface.cache(slot).initialized:=True;
      surface.cache(slot).w:=4;surface.cache(slot).h:=4;
      surface.cache(slot).fd:=objects(slot).fd;
      surface.cache(slot).size:=objects(slot).size;
      surface.cache(slot).addr:=objects(slot).address;
      surface.cache(slot).pool:=objects(slot).pool;
      surface.cache(slot).wl_buffer:=objects(slot).buffer;
      surface.cache(slot).listener:=create_buffer_listener
        (objects(slot).buffer,surface.cache(slot).busy'address,target.all'address,
         Interfaces.Unsigned_64(handle));
      require(surface.cache(slot).listener/=System.Null_Address,"Real slot listener");
      ids(slot):=slot_proxy_id(objects(slot).buffer);
    end loop;
    if selected=Slot_Attach_Failed then
      target.buffer_publication_failed_for_test:=True;
      rejected:=False;
      begin
        require(publish_buffer_slot(target.all,lease,handle,0,0,4,4),
                "Unexpected pre-publication refusal in failure probe");
      exception
        when failure : Program_Error=>
          require(Ada.Exceptions.Exception_Message(failure)=
            "Wayland: injected failure after attach","Exact post-attach primary failure");
          rejected:=True;
      end;
      target.buffer_publication_failed_for_test:=False;
      require(rejected and then surface.cache(0).busy=1 and then
        Guiyom.Display.is_valid(surface.cache(0).hold),
        "Possible pending publication retains exact hold");
      expected_holds:=1;
    else
      for slot in Guiyom.Frame_Index loop
        require(publish_buffer_slot(target.all,lease,handle,slot,slot,4,4),
                "Publish each physical slot once");
      end loop;
      require(not publish_buffer_slot(target.all,lease,handle,0,0,4,4),
              "Fifth outstanding submission refuses busy slot without replacement");
    end if;
    barrier;observe;
    require(observation.commits=(if selected=Slot_Attach_Failed then 0 else 4)
      and then observation.held=(if selected=Slot_Attach_Failed then 0 else 4),
      "Real server observes exact committed slot set");
    HB.end_turn(turn);HB.progress_after_return(state.port);
    -- Drop transient producer ownership; only slot holds retain this resource.
    Guiyom.Display.release(lease);
    require(Natural(resource.ref_count)=expected_holds,"One exact hold per publication");

    if selected=Slot_Wake_Failed then
      target.buffer_wake_refused_for_test:=True;
      release_wire(2,False);
      require(HB.snapshot(state.port).phase=Host_Returned_Stop and then
        HB.snapshot(state.port).first_failure=Integer(Clair.Status.INTERNAL_ERROR),
        "Wake refusal is fresh visible returned stop, not silent Running");
      target.buffer_wake_refused_for_test:=False;
    else
      HB.request_stop(state.port);HB.progress_after_return(state.port);
    end if;
    if selected/=Slot_Unknown_Active then
      target.invalidate_handle(handle);target.confirm_destruction(handle,Guiyom.Window_Control.Control_Revision'Last);
      require(target.has_deferred_resources,"Exact physical owner moved to deferred pool");
    end if;
    expect_retry(session);
    require(resource.renderer/=null and then resource.device_context/=
      System.Null_Address and then Natural(resource.ref_count)=expected_holds,
      "Factory retention precedes Renderer/native/pool destruction");

    if selected in Slot_Unknown_Active | Slot_Unknown_Deferred then
      target.buffer_retirement_failed_for_test:=True;
      require(HB.try_begin_turn(state.port,True,turn),"Unknown slot retirement Turn");
      rejected:=False;
      begin HB.progress_retirement(state.port,turn);
      exception when Program_Error=>rejected:=True;end;
      HB.end_turn(turn);
      require(rejected and then HB.snapshot(state.port).phase=Host_Uncertain,
              "Partial retirement failure becomes Unknown");
      for attempt in 1..8 loop
        begin Guiyom.Session.finalize(session);
        exception when Program_Error=>null;end;
      end loop;
      require(ST.session_is_quarantined_for_test(session) and then
        Guiyom.Runtime.get_active_session_count(runtime)=1 and then
        Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=1 and then
        resource.renderer/=null and then Natural(resource.ref_count)=4 and then
        resource.device_context=surface.all'address,
        "Unknown retains exact active/deferred Resource and all four slot holds");
      for slot in Guiyom.Frame_Index loop
        require(Guiyom.Display.is_valid(surface.cache(slot).hold) and then
          surface.cache(slot).busy=1 and then mapping_alive(objects(slot).address,64)=1,
          "Unknown never retries native child or frees busy storage");
      end loop;
      Ada.Text_IO.Put_Line("PASS borrowed-slot unknown " & Slot_Case'Image(selected));
      Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(86);
    end if;

    if selected=Slot_Terminal then
      command(state,'L',stats);
      require(HB.try_begin_turn(state.port,True,turn),"Observe transport loss Turn");
      for attempt in 1..8 loop
        require(host_ready(slot_display_fd(state.fixture),1000)>0,
                "Observed loss requires actual display fd readiness");
        exit when slot_dispatch(state.fixture)<0;
      end loop;
      require(native_display_error(host_display(state.fixture))/=0,
        "Client observes real dead transport before pending retirement");
      HB.request_stop(state.port,Integer(native_display_error(host_display(state.fixture))));
      HB.end_turn(turn);HB.progress_after_return(state.port);
      require(HB.snapshot(state.port).first_failure/=
        0,"Observed host transport failure remains sticky");
      progress;
      require(Natural(resource.ref_count)=4 and then resource.renderer/=null,
              "Dead connection without terminal receipt retains all four slots");
      expect_retry(session);
    else
      progress;observe;
      require(observation.detaches=1 and then Natural(resource.ref_count)=expected_holds,
              "One live null detach precedes waiting for retained slot holds");
      progress;observe;
      require(observation.detaches=1,"Repeated progress cannot repeat detach commits");
    end if;

    if selected in Slot_Terminal | Slot_Attach_Failed then
      HB.acknowledge_terminal_disposal(state.port,
        (identity=>identity,display_dispatch_stopped=>True,callbacks_returned=>True));
      progress;
    else
      for slot of order loop
        if selected/=Slot_Wake_Failed or else slot/=2 then
          release_wire(slot,True);
          require(host_ready(Interfaces.C.int(state.fd),1000)>0,
                  "Release with no redraw produces actual cleanup readiness");
          progress;
          exit when HB.snapshot(state.port).native_settled;
        end if;
      end loop;
    end if;
    require(HB.snapshot(state.port).native_settled and then
      not target.has_deferred_resources,"All exact slot owners settled before native receipt");
    surface:=null;resource:=null;
    for slot in Guiyom.Frame_Index loop
      require(fd_alive(objects(slot).fd)=0 and then mapping_alive(objects(slot).address,64)=0,
              "All four real SHM backing owners reclaimed");
    end loop;
    state.source_live:=False;
    HB.acknowledge_removal(state.port,
      (identity=>identity,removed=>True,callbacks_returned=>True,ambiguous=>False));
    Guiyom.Session.finalize(session);
    okay(Guiyom.Runtime.shutdown(runtime));okay(Guiyom.Runtime.finalize(runtime));
    okay(PF.finalize(profile));okay(destroy_provider(owner));
    host_close(state.fixture);
    Ada.Text_IO.Put_Line("PASS borrowed-slot case " & Slot_Case'Image(selected));
  exception
    when failure : others=>
      Ada.Text_IO.Put_Line("FAIL borrowed-slot " & Slot_Case'Image(selected) & " " &
        Ada.Exceptions.Exception_Information(failure));
      Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(87);
  end run_slot_case;

  procedure run_slot_unknown(deferred : Boolean) is
    campaign : Campaign_Owner;
  begin
    run_slot_case(campaign,
      (if deferred then Slot_Unknown_Deferred else Slot_Unknown_Active));
  end run_slot_unknown;

  procedure run_slot_scan is
    use Ada.Real_Time;
    type Handle_Array is array(Positive range <>) of Guiyom.Window_Handle;
    type Lease_Array is array(Positive range <>) of Guiyom.Display.Resource_Lease;
    active_count : constant Positive := Guiyom.MAX_WINDOW_HANDLES;
    deferred_count : constant Positive := Guiyom.GC_THRESHOLD-1;
    total : constant Positive := active_count+deferred_count;
    handles : Handle_Array(1..total);
    leases : Lease_Array(1..total);
    state : aliased Host_State;
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    owner : Provider_Owner;
    profile : PF.Context;
    turn : HB.Turn;
    identity : Host_Identity;
    target : Context_Access;
    surface : Surface_Context_Access;
    objects : Disposal_Objects;
    observation : Slot_Observation;
    stats : Host_Tester.Stats;
    start : Time;
    held_elapsed,empty_elapsed,zero_elapsed,sparse_elapsed : Duration;
    rejected : Boolean;
    new_index : Positive := total;
    batch : Natural := 0;

    procedure add_owner(index : Positive) is
    begin
      handles(index):=target.allocate_handle(Guiyom.Window_Identity(100000+index));
      target.acquire_resource_lease(handles(index),leases(index));
      require(Guiyom.Display.is_valid(leases(index)),"Real scan population lease");
      surface:=new Surface_Context;
      Guiyom.Display.set_device_context(leases(index),surface.all'address);
      -- Scan mechanics only: actual existing Resource_Lease increments, not
      -- protocol-publication or callback evidence. No native proxy is fabricated.
      for slot in Guiyom.Frame_Index loop
        target.acquire_resource_lease(handles(index),surface.cache(slot).hold);
        require(Guiyom.Display.is_valid(surface.cache(slot).hold),
                "Real released-state scan slot lease");
      end loop;
    end add_owner;
    procedure progress is
    begin
      require(HB.try_begin_turn(state.port,True,turn),"Scan cleanup retirement Turn");
      HB.progress_retirement(state.port,turn);
      HB.end_turn(turn);HB.progress_after_return(state.port);
    end progress;
  begin
    state.session:=session'unchecked_access;
    state.fixture:=host_open(7,1);
    require(state.fixture/=System.Null_Address,"Scan host fixture");
    identity:=(owner=>state'address,binding=>1,registration=>1);
    okay(HB.create_provider(owner,host_display(state.fixture),host_seat(state.fixture),
      identity,install'access,state.port));
    okay(PF.initialize(profile));
    okay(Guiyom.Runtime.initialize(runtime,get_provider(owner),PF.get_profile(profile)));
    Guiyom.Session.initialize(session,runtime);target:=Context_Access(state.port.ctx);
    require(HB.try_begin_turn(state.port,False,turn),"Scan setup Turn");
    require(host_sync(state.fixture)>=0,"Scan initial native dispatch");
    HB.end_turn(turn);HB.progress_after_return(state.port);
    require(slot_control(state.fixture,0,0,observation)=0,"Scan native negative oracle");
    target.buffer_release_pending:=True;
    start:=Clock;HB.progress_after_return(state.port);zero_elapsed:=To_Duration(Clock-start);
    add_owner(1);
    target.buffer_release_pending:=True;
    start:=Clock;HB.progress_after_return(state.port);sparse_elapsed:=To_Duration(Clock-start);
    require(Natural(leases(1).res.ref_count)=1,"Sparse scan releases four real holds");
    surface:=Surface_Context_Access(Surface_Conversions.To_Pointer
      (Guiyom.Display.device_context(leases(1))));
    for slot in Guiyom.Frame_Index loop
      require(not Guiyom.Display.is_valid(surface.cache(slot).hold),"Sparse exact settlement");
      target.acquire_resource_lease(handles(1),surface.cache(slot).hold);
      require(Guiyom.Display.is_valid(surface.cache(slot).hold),"Restore population scan hold");
    end loop;
    for i in 2..active_count loop add_owner(i);end loop;
    -- One exact old Resource has real publication prerequisites for the ABA test.
    surface:=Surface_Context_Access(Surface_Conversions.To_Pointer
      (Guiyom.Display.device_context(leases(1))));
    Guiyom.Display.create_renderer(leases(1),4,4);
    require(try_set_shm_cache_reservation(target.all,64,surface.raster_reservation),
            "Generation oracle real raster admission");
    require(HB.try_begin_turn(state.port,False,turn),"Generation native allocation Turn");
    require(slot_allocate(state.fixture,System.Null_Address,objects)=0,"Generation real buffer");
    Guiyom.Display.set_native_handle(leases(1),objects.surface);
    surface.cache(0).initialized:=True;surface.cache(0).w:=4;surface.cache(0).h:=4;
    surface.cache(0).fd:=objects.fd;surface.cache(0).size:=objects.size;
    surface.cache(0).addr:=objects.address;surface.cache(0).pool:=objects.pool;
    surface.cache(0).wl_buffer:=objects.buffer;
    surface.cache(0).listener:=create_buffer_listener
      (objects.buffer,surface.cache(0).busy'address,target.all'address,
       Interfaces.Unsigned_64(handles(1)));
    require(surface.cache(0).listener/=System.Null_Address,"Generation real listener");
    require(flush_barrier(state.fixture,stats)=0,"Generation setup FIFO");
    HB.end_turn(turn);HB.progress_after_return(state.port);
    for i in 1..deferred_count loop
      target.invalidate_handle(handles(i));
      target.confirm_destruction(handles(i),Guiyom.Window_Control.Control_Revision'Last);
    end loop;
    for i in active_count+1..total loop add_owner(i);end loop;
    require(target.deferred_resources.count=deferred_count and then
      not target.circuit_breaker_tripped,"Highest admitted population without threshold bypass");
    declare count : Natural:=0;begin
      for item of target.pool loop if item.res/=null then count:=count+1;end if;end loop;
      require(count=active_count,"Exact full active population");
    end;
    target.buffer_release_pending:=True;
    start:=Clock;HB.progress_after_return(state.port);held_elapsed:=To_Duration(Clock-start);
    for i in leases'range loop
      surface:=Surface_Context_Access(Surface_Conversions.To_Pointer
        (Guiyom.Display.device_context(leases(i))));
      require(Natural(leases(i).res.ref_count)=1,"Scan releases exactly four slot leases");
      for slot in Guiyom.Frame_Index loop
        require(not Guiyom.Display.is_valid(surface.cache(slot).hold),
                "Full populated scan missed no released hold");
      end loop;
    end loop;
    target.buffer_release_pending:=True;
    start:=Clock;HB.progress_after_return(state.port);empty_elapsed:=To_Duration(Clock-start);
    for i in active_count+1..total loop
      if (Interfaces.Unsigned_64(handles(i)) and 16#FFFF_FFFF#)=
         (Interfaces.Unsigned_64(handles(1)) and 16#FFFF_FFFF#)
      then new_index:=i;exit;end if;
    end loop;
    require((Interfaces.Unsigned_64(handles(new_index)) and 16#FFFF_FFFF#)=
      (Interfaces.Unsigned_64(handles(1)) and 16#FFFF_FFFF#) and then
      handles(new_index)/=handles(1),"Actual same-slot generation reuse");
    surface:=Surface_Context_Access(Surface_Conversions.To_Pointer
      (Guiyom.Display.device_context(leases(1))));
    require(HB.try_begin_turn(state.port,False,turn),"Generation admission Turn");
    require(not publish_buffer_slot(target.all,leases(1),handles(1),0,0,4,4),
            "Invalidated exact handle cannot acquire a new slot hold");
    rejected:=False;
    begin
      require(publish_buffer_slot(target.all,leases(1),handles(new_index),0,0,4,4),
              "Unexpected generation acceptance result");
    exception
      when failure : Program_Error=>
        require(Ada.Exceptions.Exception_Message(failure)=
          "Wayland: slot publication owner mismatch","Exact resource mismatch refusal");
        rejected:=True;
    end;
    require(rejected and then surface.cache(0).busy=0 and then
      not Guiyom.Display.is_valid(surface.cache(0).hold) and then
      Natural(leases(new_index).res.ref_count)=1,
      "Generation mismatch rolls back only pre-publication second lease");
    require(flush_barrier(state.fixture,stats)=0 and then
      slot_control(state.fixture,2,0,observation)=0 and then observation.commits=0,
      "Stale admission emits no real native content publication");
    HB.end_turn(turn);HB.progress_after_return(state.port);
    for i in leases'range loop Guiyom.Display.release(leases(i));end loop;
    HB.request_stop(state.port);HB.progress_after_return(state.port);
    progress; -- Drain the existing 511 before invalidating any more active owner.
    require(not target.has_deferred_resources,"Drain before bounded active retirement");
    for i in deferred_count+1..total loop
      target.invalidate_handle(handles(i));
      target.confirm_destruction(handles(i),Guiyom.Window_Control.Control_Revision'Last);
      batch:=batch+1;
      if batch=128 then progress;batch:=0;end if;
    end loop;
    if batch/=0 then progress;end if;
    require(HB.snapshot(state.port).native_settled and then
      not target.has_deferred_resources,"Population retired without deferred overflow");
    require(fd_alive(objects.fd)=0 and then mapping_alive(objects.address,64)=0,
            "Generation oracle real backing reclaimed");
    state.source_live:=False;
    HB.acknowledge_removal(state.port,
      (identity=>identity,removed=>True,callbacks_returned=>True,ambiguous=>False));
    Guiyom.Session.finalize(session);
    okay(Guiyom.Runtime.shutdown(runtime));okay(Guiyom.Runtime.finalize(runtime));
    okay(PF.finalize(profile));okay(destroy_provider(owner));host_close(state.fixture);
    Ada.Text_IO.Put_Line("PASS borrowed-slot scan-small zero-seconds" &
      Duration'Image(zero_elapsed) & " sparse-seconds" & Duration'Image(sparse_elapsed));
    Ada.Text_IO.Put_Line("PASS borrowed-slot generation exact-reuse");
    Ada.Text_IO.Put_Line("PASS borrowed-slot scan active" & Positive'Image(active_count) &
      " deferred" & Positive'Image(deferred_count) & " released-holds" &
      Positive'Image(total*4) & " held-seconds" & Duration'Image(held_elapsed) &
      " cleared-seconds" & Duration'Image(empty_elapsed));
  exception
    when failure : others=>
      Ada.Text_IO.Put_Line("FAIL borrowed-slot scan " & Ada.Exceptions.Exception_Information(failure));
      Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(87);
  end run_slot_scan;

  type Target_Case is
    (Target_Normal, Target_Reentry, Target_Work_Reentry, Target_Return_Work_Reentry,
     Target_Compose_Stop, Target_Compose_Revoke, Target_Compose_Failure,
     Target_Native_Stop, Target_Return_Retained, Target_Return_Consumed_Throw,
     Target_Return_Retained_Throw, Target_Late_Destroy, Target_Capacity, Target_Return_Wake, Target_Snapshot, Target_Generation,
     Target_Fault, Target_Return_Unknown, Target_Return_Unknown_Throw);
  Target_Error : exception;
  type Target_State is limited record
    identity : Host_Identity;
    selected : Target_Case := Target_Normal;
    target_number : Interfaces.Unsigned_64 := 91;
    epoch : Interfaces.Unsigned_64 := 1;
    request_number : Interfaces.Unsigned_64 := 37;
    preparation : access HB.Prepared_Target;
    calls : Natural := 0;
    port : access HB.Port;
    turn : access HB.Turn;
    session : access Guiyom.Session.Context;
    host : access Host_State;
  end record;
  package Target_Conversions is new System.Address_To_Access_Conversions(Target_State);

  procedure return_target_for_test
    (key : Host_Target_Key; token : System.Address;
     receipt : in out Host_Target_Return_Receipt)
  is
    state : constant Target_Conversions.Object_Pointer :=
      Target_Conversions.To_Pointer(token);
    end_refused, progress_refused, finalize_refused, retirement_refused : Boolean := False;
  begin
    require(key.identity=state.identity and then key.target=state.target_number and then
      key.activation_epoch=state.epoch and then key.request=state.request_number,
            "Exact prepared target return identity");
    state.calls:=state.calls+1;
    if state.selected=Target_Return_Work_Reentry then
      state.host.work(state.host.data);
      require(HB.snapshot(state.port.all).operation_borrowed and then
        HB.snapshot(state.port.all).first_failure=Integer(Clair.Status.CONTRACT_VIOLATION)
        and then state.calls=1,
        "Return callback work reentry preserves exact outer operation and stops");
    end if;
    begin HB.end_turn(state.turn.all);
    exception when Program_Error=>end_refused:=True;end;
    begin HB.progress_retirement(state.port.all,state.turn.all);
    exception when Program_Error=>retirement_refused:=True;end;
    begin HB.progress_after_return(state.port.all);
    exception when Program_Error=>progress_refused:=True;end;
    begin Guiyom.Session.finalize(state.session.all);
    exception when Program_Error=>finalize_refused:=True;end;
    require(end_refused and then progress_refused and then finalize_refused and then
      retirement_refused,
            "Target callback cannot consume Turn or finalize Context");
    if state.preparation /= null then
      declare
        revoke_refused, exact_progress_refused : Boolean := False;
      begin
        begin HB.revoke_target(state.port.all,state.turn.all,state.preparation.all,key);
        exception when Program_Error=>revoke_refused:=True;end;
        begin HB.progress_target_retirement(state.port.all,state.turn.all,state.preparation.all,key);
        exception when Program_Error=>exact_progress_refused:=True;end;
        require(revoke_refused and then exact_progress_refused,
          "Exact Running/stop target operations refuse callback reentry");
      end;
    end if;
    receipt.result:=
      (if state.selected in Target_Return_Unknown | Target_Return_Unknown_Throw
       then Target_Unknown
       elsif state.calls=1 and then state.selected in
        Target_Return_Retained | Target_Return_Retained_Throw | Target_Generation
       then Target_Known_Retained else Target_Consumed);
    if state.calls=1 and then state.selected in
      Target_Return_Consumed_Throw | Target_Return_Retained_Throw | Target_Return_Unknown_Throw
    then
      raise Target_Error with "original target return failure";
    end if;
  end return_target_for_test;

  procedure run_target_case
    (campaign : in out Campaign_Owner; selected : Target_Case;
     fault : Natural := 0)
  is
    package HT renames Guiyom.Display.Wayland.Host_Binding.Tester;
    use type Guiyom.Display.Resource_Pool.Preparation_Disposition;
    use type Ada.Real_Time.Time;
    use type Guiyom.Display_Commands.Command_Access;
    use type Guiyom.Display_Commands.Kind;
    use type Guiyom.Protocol.Window_Control.Control_Revision;
    host : aliased Host_State;
    target : aliased Target_State;
    preparation : aliased HB.Prepared_Target;
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    owner : Provider_Owner;
    profile : PF.Context;
    turn : aliased HB.Turn;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    identity : Host_Identity;
    resource : Window_Resource_Access;
    surface : Surface_Context_Access;
    handle : Guiyom.Window_Handle;
    before, after : Stats;
    primary_seen, cancel_refused, end_refused : Boolean := False;
    deadline : Ada.Real_Time.Time;
    compose_calls : Natural := 0;
    view : HB.Target_View;
    type Dummy_Handle_Array is array(1..1534) of Guiyom.Window_Handle;
    type Dummy_Lease_Array is array(1..1534) of Guiyom.Display.Resource_Lease;
    dummy_handles : Dummy_Handle_Array := [others=>Guiyom.NULL_WINDOW_HANDLE];
    dummy_leases : Dummy_Lease_Array;
    next_dummy_identity : Natural := 1;

    procedure add_dummy(index : Positive) is
      actual_identity : constant Guiyom.Window_Identity := resource.owner_identity;
    begin
      if Guiyom.Window_Identity(next_dummy_identity)=actual_identity then
        next_dummy_identity:=next_dummy_identity+1;
      end if;
      dummy_handles(index):=Context_Access(host.port.ctx).allocate_handle
        (Guiyom.Window_Identity(next_dummy_identity));
      next_dummy_identity:=next_dummy_identity+1;
      Context_Access(host.port.ctx).acquire_resource_lease(dummy_handles(index),dummy_leases(index));
      require(Guiyom.Display.is_valid(dummy_leases(index)),"Exact dummy physical lease");
    end add_dummy;

    procedure advance_native_return is
    begin
      require(HB.try_begin_turn(host.port,True,turn),"No-role native retirement Turn");
      HB.progress_retirement(host.port,turn);
      require(target.calls=0 and then surface.host_native=Native_Retired_Awaiting_Return and then
        Guiyom.Display.is_valid(surface.target_hold),"Native phase retains exact target before return");
      HB.end_turn(turn);HB.progress_after_return(host.port);
      require(target.calls=0 and then surface.host_native=Native_Consumed and then
        Guiyom.Display.is_valid(surface.target_hold),"Native consumption crosses outer return first");
      if selected=Target_Capacity then
        declare
          use Interfaces;
          slot : constant Slot_Index := Slot_Index(Unsigned_64(handle) and 16#FFFF_FFFF#);
        begin
          require(Context_Access(host.port.ctx).deferred_resources.count=1024 and then
            Context_Access(host.port.ctx).pool(slot).res=resource and then
            (Context_Access(host.port.ctx).pool(slot).state and 1)=0,
            "Full stopped destination does not block exact inactive pool target progression");
        end;
      end if;
    end advance_native_return;
    procedure consume_return_and_wake is
    begin
      advance_native_return;
      require(HB.try_begin_turn(host.port,True,turn),"Early target retirement");
      HB.progress_retirement(host.port,turn);
      require(target.calls=1 and then Guiyom.Display.is_valid(surface.target_hold),
              "Prepared target remains held through early return callback");
      HB.end_turn(turn);HB.progress_after_return(host.port);
      require(not Guiyom.Display.is_valid(surface.target_hold),
              "Early Consumed target settles only after return");
      surface:=null;resource:=null;
      require(host_ready(Interfaces.C.int(host.fd),0)=1,"Target settlement wake exists");
      require(HB.try_begin_turn(host.port,True,turn),"Consume prior target wake");
      HB.progress_retirement(host.port,turn);HB.end_turn(turn);
      HB.progress_after_return(host.port);
      require(not HB.snapshot(host.port).native_settled and then
        host_ready(Interfaces.C.int(host.fd),0)=0,
        "Held or active owners do not spin after prior wake is drained");
    end consume_return_and_wake;
    procedure compose (widget : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size) is
      pragma Unreferenced(widget);
      old_surface : constant Surface_Context_Access := HT.surface(preparation);
    begin
      compose_calls:=compose_calls+1;
      size:=(64,48);
      if selected=Target_Reentry then
        begin HB.cancel_unadopted_target(preparation);
        exception when Program_Error=>cancel_refused:=True;end;
        begin HB.end_turn(turn);
        exception when Program_Error=>end_refused:=True;end;
        require(cancel_refused and then end_refused and then
          HT.surface(preparation)=old_surface and then
          not Guiyom.Display.is_valid(old_surface.target_hold),
          "Compose cancellation cannot free borrowed preparation storage");
      elsif selected=Target_Work_Reentry then
        ST.queue_cleanup_commands_for_test(session,1,stopped=>False);
        ST.queue_cleanup_commands_for_test(session,1,stopped=>False);
        require(ST.control_channel_has_ready_and_staged_for_test(session),
                "Work reentry starts with exact pending transport owners");
        host.work(host.data);
        require(ST.control_channel_has_ready_and_staged_for_test(session) and then
          HB.snapshot(host.port).operation_borrowed and then
          HB.snapshot(host.port).first_failure=Integer(Clair.Status.CONTRACT_VIOLATION),
          "Compose work reentry cannot drain commands or consume outer borrow");
      elsif selected=Target_Compose_Revoke then
        HT.close_admission_for_test(preparation);
        require(HB.snapshot(host.port).phase=Host_Running and then
          not Boolean(Context_Access(host.port.ctx).shutdown_requested),
          "Exact target allocation gate closes independently of binding stop");
      elsif selected=Target_Compose_Stop then
        HB.request_stop(host.port);
      elsif selected=Target_Compose_Failure then
        raise Target_Error with "original target compose failure";
      end if;
    end compose;
  begin
    host.fixture:=host_open(7,1);
    require(host.fixture/=System.Null_Address,"Target fixture initialization");
    host.session:=session'unchecked_access;
    require(campaign.next_identity<Interfaces.Unsigned_64'Last,"Target identity exhaustion");
    campaign.next_identity:=campaign.next_identity+1;
    identity:=(host'address,campaign.next_identity,campaign.next_identity);
    target.identity:=identity;target.selected:=selected;
    target.port:=host.port'unchecked_access;target.turn:=turn'unchecked_access;
    target.session:=session'unchecked_access;
    target.host:=host'unchecked_access;
    target.preparation:=preparation'unchecked_access;
    okay(HB.create_provider(owner,host_display(host.fixture),host_seat(host.fixture),
                           identity,install'access,host.port));
    okay(PF.initialize(profile));
    okay(Guiyom.Runtime.initialize(runtime,get_provider(owner),PF.get_profile(profile)));
    Guiyom.Session.initialize(session,runtime);
    command(host,'S',before);
    HB.prepare_target(preparation,(identity,91,1,37),target'address,return_target_for_test'access);
    if selected=Target_Snapshot then ST.saturate_next_creation_for_test(session);end if;
    require(HB.try_begin_turn(host.port,False,turn),"Target construction Turn");
    declare
      stale : HB.Turn;
      refused : Boolean := False;
      duplicate : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    begin
      stale.ctx:=turn.ctx;stale.incarnation:=turn.incarnation;
      HB.end_turn(turn);
      require(HB.try_begin_turn(host.port,False,turn),"Replacement construction Turn");
      begin
        duplicate:=HB.create_prepared_window(host.port,stale,preparation,
          session'Unchecked_Access,"Stale Turn",compose'access);
      exception when failure:Program_Error=>
        require(Ada.Exceptions.Exception_Message(failure)=
          "Wayland host: target construction lacks exact Turn","Exact stale creation guard");
        refused:=True;
      end;
      require(refused and then duplicate.is_null and then compose_calls=0 and then
        HT.resource(preparation)=null and then
        HB.snapshot(host.port).turn_active and then not HB.snapshot(host.port).operation_borrowed and then
        HB.snapshot(host.port).turn_incarnation=turn.incarnation,
        "Stale creation preserves current Turn and unused valid preparation");
    end;
    begin
      window:=HB.create_prepared_window(host.port,turn,preparation,session'unchecked_access,
                                       "Private prepared target",compose'access,fault);
    exception
      when failure : Target_Error =>
        require(selected=Target_Compose_Failure and then
          Ada.Exceptions.Exception_Message(failure)="original target compose failure",
          "Preserve primary compose occurrence");
        primary_seen:=True;
      when failure : Program_Error =>
        require(selected in Target_Compose_Stop | Target_Compose_Revoke | Target_Work_Reentry | Target_Fault,
          "Unexpected prepared constructor failure: " &
          Ada.Exceptions.Exception_Message(failure));
        primary_seen:=True;
    end;
    if selected=Target_Reentry then
      declare
        rejected : Boolean := False;
        duplicate : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
        stale : aliased HB.Prepared_Target;
        old_identity : Host_Identity := identity;
        original : constant Window_Resource_Access := HT.resource(preparation);
      begin
        begin
          duplicate:=HB.create_prepared_window(host.port,turn,preparation,
            session'unchecked_access,"Duplicate",compose'access);
        exception when Program_Error=>rejected:=True;end;
        require(rejected and then duplicate.is_null and then compose_calls=1 and then
          HT.resource(preparation)=original,"Single-use preparation cannot republish");
        require(identity.binding>1,"Earlier fixture identity exists");
        old_identity.binding:=identity.binding-1;
        old_identity.registration:=identity.registration-1;
        HB.prepare_target(stale,(old_identity,91,1,37),target'address,return_target_for_test'access);
        rejected:=False;
        begin
          duplicate:=HB.create_prepared_window(host.port,turn,stale,
            session'unchecked_access,"Stale binding",compose'access);
        exception when Program_Error=>rejected:=True;end;
        require(rejected and then compose_calls=1 and then HT.resource(stale)=null,
                "Old binding identity refuses before construction/adoption");
        HB.cancel_unadopted_target(stale);
      end;
    end if;
    if selected=Target_Snapshot then
      declare
        cmd : Guiyom.Display_Commands.Command_Access;
        found, failed : Boolean;
        error : Ada.Exceptions.Exception_Occurrence;
        snapshots : Natural := 0;
        original : constant Window_Resource_Access := HT.resource(preparation);
      begin
        require(ST.snapshot_recovery_publish_success_count(session)>0,
                "Actual construction saturation publishes recovery snapshot");
        ST.publish_control_commands_for_test(session);
        loop
          ST.take_control_command_for_test(session,cmd,found);
          exit when not found;
          if cmd/=null then
            if cmd.kind=Guiyom.Display_Commands.Snapshot_Recovery then
              require(cmd.system_snapshot.count=1 and then
                cmd.system_snapshot.windows(1).handle=HT.handle(preparation) and then
                cmd.system_snapshot.windows(1).owner_identity=original.owner_identity,
                "Recovery carries exact same prepared Window authority");
              Guiyom.Display.Command_Execution.execute_and_release
                (cmd,Context_Access(host.port.ctx).all,failed,error);
              require(not failed,"Hidden prepared snapshot reconciliation succeeds");
              snapshots:=snapshots+1;
            else
              Guiyom.Display_Commands.release(cmd);
            end if;
          end if;
        end loop;
        require(snapshots=1 and then HT.resource(preparation)=original and then
          original.device_context=HT.surface(preparation).all'Address and then
          Guiyom.Display.is_valid(HT.surface(preparation).target_hold) and then
          target.calls=0,"Snapshot reuses durable target, never reacquires newest");
      end;
    end if;
    HB.end_turn(turn);
    view:=HB.snapshot(preparation);
    resource:=HT.resource(preparation);surface:=HT.surface(preparation);
    handle:=HT.handle(preparation);
    if selected=Target_Capacity then
      -- One prepared Window plus real scalar physical owners, not protocol
      -- surfaces. Allocate before threshold closes admission; never fake counts.
      for index in 1..1023 loop add_dummy(index);end loop;
      for index in 1..511 loop
        Context_Access(host.port.ctx).invalidate_handle(dummy_handles(index));
        Context_Access(host.port.ctx).confirm_destruction(dummy_handles(index),1);
      end loop;
      require(Context_Access(host.port.ctx).deferred_resources.count=511 and then
        HB.snapshot(host.port).phase=Host_Running,"Highest reachable Running pressure occupancy");
      for index in 1024..1534 loop add_dummy(index);end loop;
      for index in 512..1024 loop
        Context_Access(host.port.ctx).invalidate_handle(dummy_handles(index));
        Context_Access(host.port.ctx).confirm_destruction(dummy_handles(index),1);
        if index=512 then
          require(HB.snapshot(host.port).phase=Host_Stop_Requested and then
            Context_Access(host.port.ctx).circuit_breaker_tripped,
            "Actual threshold stops before full deferred capacity");
        end if;
      end loop;
      require(Context_Access(host.port.ctx).deferred_resources.count=1024 and then
        Context_Access(host.port.ctx).circuit_breaker_tripped,"Actual full deferred pressure");
      for index in 1025..1534 loop
        Context_Access(host.port.ctx).invalidate_handle(dummy_handles(index));
      end loop;
    end if;
    if fault in 2..7 then
      require(primary_seen and then resource/=null and then
        view.allocation=Guiyom.Display.Resource_Pool.Transfer_Unknown and then
        HB.snapshot(host.port).phase=Host_Uncertain,
        "Partial adoption keeps exact durable unpublished allocation");
      for attempt in 1..8 loop
        begin Guiyom.Session.finalize(session);
        exception when Program_Error=>null;end;
      end loop;
      require(ST.session_is_quarantined_for_test(session) and then
        HT.resource(preparation)=resource and then target.calls=0 and then
        Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=1 and then
        Guiyom.Runtime.get_active_session_count(runtime)=1,
        "Unknown preparation cannot enter forced cleanup or host return");
      Ada.Text_IO.Put_Line("PASS borrowed-target-unknown stage" & Natural'Image(fault));
      Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(86);
    end if;
    if view.allocation in Guiyom.Display.Resource_Pool.Empty |
      Guiyom.Display.Resource_Pool.Caller_Owned
    then
      require(primary_seen and then resource=null,"Preadoption failure retains host authority");
      if selected=Target_Compose_Revoke then
        require(HB.snapshot(host.port).phase=Host_Running and then
          Boolean(surface.admission_closed) and then
          not Guiyom.Display.is_valid(surface.target_hold),
          "Closed target gate refuses actual allocation without stopping binding");
      end if;
      HB.cancel_unadopted_target(preparation);
      require(HT.surface(preparation)=null and then target.calls=0,
              "Unadopted local staging cancelled without host callback");
      surface:=null;
    else
      require(view.allocation=Guiyom.Display.Resource_Pool.Resource_Owned and then
        resource/=null and then resource.device_context=surface.all'Address and then
        resource.native_handle=System.Null_Address and then
        Guiyom.Display.is_valid(surface.target_hold),
        "Prepared target owner is durable before native creation");
      if selected in Target_Native_Stop | Target_Late_Destroy then
        HB.request_stop(host.port,77);HB.progress_after_return(host.port);
        deadline:=Ada.Real_Time.Clock+Ada.Real_Time.To_Time_Span(5.0);
        loop
          ST.process_event_queue_opportunity_for_test(session);
          ST.process_maintenance_opportunity_for_test(session);
          exit when ST.native_stopping_for_test(session) or else Ada.Real_Time.Clock>=deadline;
          delay 0.001;
        end loop;
        require(ST.native_stopping_for_test(session),"Actual Native_Stopping before logical destroy");
      end if;
      if selected=Target_Late_Destroy then consume_return_and_wake;end if;
      if not window.is_null then window.destroy;end if;
      -- Constructor abort queues cleanup, unlike synchronous Window.destroy.
      -- Drive only the established logical maintenance opportunity until its
      -- exact terminal authority becomes visible; never pump native host work.
      deadline:=Ada.Real_Time.Clock+Ada.Real_Time.To_Time_Span(5.0);
      declare
        stale : Guiyom.Display.Resource_Lease;
        retired : Boolean := False;
      begin
        loop
          ST.process_maintenance_opportunity_for_test(session);
          Context_Access(host.port.ctx).acquire_resource_lease(handle,stale);
          retired:=not Guiyom.Display.is_valid(stale);
          if not retired then Guiyom.Display.release(stale); end if;
          exit when retired or else Ada.Real_Time.Clock>=deadline;
          delay 0.001;
        end loop;
        require(retired,"Actual Registry cancellation retires exact prepared handle");
      end;
    end if;
    if selected=Target_Capacity then
      HB.request_stop(host.port);HB.progress_after_return(host.port);
      consume_return_and_wake;
      require(Context_Access(host.port.ctx).deferred_resources.count=1024,
              "Target release cannot free held dummy deferred capacity");
      for lease of dummy_leases loop Guiyom.Display.release(lease);end loop;
      -- Seed exactly one explicit fixture-owner progress notification. Arbitrary
      -- lease release is not claimed to notify automatically. Subsequent host
      -- progress must be solely readiness driven, including capacity rearm.
      okay(Guiyom.Display_Commands.Channel.signal_checked
        (Context_Access(host.port.ctx).channels.control_consumer.all));
    elsif selected/=Target_Late_Destroy then
      HB.request_stop(host.port);HB.progress_after_return(host.port);
    end if;
    if selected=Target_Generation then
      advance_native_return;
      require(HB.try_begin_turn(host.port,True,turn),"First retained generation retirement");
      HB.progress_retirement(host.port,turn);HB.end_turn(turn);HB.progress_after_return(host.port);
      require(target.calls=1 and then Context_Access(host.port.ctx).deferred_resources.count=1 and then
        Guiyom.Display.is_valid(surface.target_hold),"Old prepared Resource remains retained");
      require(HB.try_begin_turn(host.port,True,turn),"Scalar-only generated owner oracle");
      -- Ordinary C1 Window admission stays closed. Populate real scalar dummy
      -- owners through the existing pool until its natural allocator wraps;
      -- no next_free/state/generation edit obtains the old slot.
      for index in 1..1024 loop add_dummy(index);end loop;
      declare
        use Interfaces;
        slot : constant Slot_Index := Slot_Index(Unsigned_64(handle) and 16#FFFF_FFFF#);
        newer : constant Window_Resource_Access := Context_Access(host.port.ctx).pool(slot).res;
        newer_state : constant Atomic_State := Context_Access(host.port.ctx).pool(slot).state;
        newer_revision : constant Guiyom.Protocol.Window_Control.Control_Revision :=
          Context_Access(host.port.ctx).pool(slot).retirement_revision;
        cmd : aliased Guiyom.Display_Commands.Command :=
          (kind=>Guiyom.Display_Commands.Destroy_Window,
           destroy_window=>(handle=>handle,revision=>99));
        missing : Boolean;
      begin
        require(newer/=null and then newer/=resource and then
          newer.generation/=resource.generation and then not newer.construction_prepared and then
          not Guiyom.Display.Resource_Pool.is_prepared_handle(Context_Access(host.port.ctx).all,handle),
          "Natural slot reuse does not inherit prepared authority");
        Guiyom.Display.Command_Execution.execute(cmd'access,Context_Access(host.port.ctx).all);
        Context_Access(host.port.ctx).restore_snapshot_resource(handle,Guiyom.Window_Identity(91),missing);
        require(not missing and then Context_Access(host.port.ctx).pool(slot).res=newer and then
          Context_Access(host.port.ctx).pool(slot).state=newer_state and then
          Context_Access(host.port.ctx).pool(slot).retirement_revision=newer_revision and then
          HT.resource(preparation)=resource and then
          Guiyom.Display.is_valid(surface.target_hold) and then target.calls=1,
          "Old prepared Destroy/snapshot cannot touch replacement generation");
      end;
      for index in 1..1024 loop
        Context_Access(host.port.ctx).invalidate_handle(dummy_handles(index));
        Guiyom.Display.release(dummy_leases(index));
      end loop;
      HB.end_turn(turn);HB.progress_after_return(host.port);
    end if;
    if selected in Target_Return_Unknown | Target_Return_Unknown_Throw then
      advance_native_return;
      require(HB.try_begin_turn(host.port,True,turn),"Unknown return Turn");
      begin
        HB.progress_retirement(host.port,turn);
      exception
        when failure : Target_Error =>
          require(selected=Target_Return_Unknown_Throw and then
            Ada.Exceptions.Exception_Message(failure)="original target return failure",
            "Unknown callback preserves primary throw");
          primary_seen:=True;
        when failure : Program_Error =>
          require(selected=Target_Return_Unknown and then
            Ada.Exceptions.Exception_Message(failure)="Wayland host: target return outcome unknown",
            "Missing return receipt is explicit Unknown");
          primary_seen:=True;
      end;
      HB.end_turn(turn);
      require(primary_seen and then HB.snapshot(host.port).phase=Host_Uncertain and then
        HB.snapshot(preparation).callback_returned and then
        HB.snapshot(preparation).return_result=Target_Unknown and then
        Guiyom.Display.is_valid(surface.target_hold),
        "Unknown target return retains exact hold after callback");
      for attempt in 1..8 loop
        begin Guiyom.Session.finalize(session);
        exception when Program_Error=>null;end;
      end loop;
      require(ST.session_is_quarantined_for_test(session) and then
        HT.resource(preparation)=resource and then target.calls=1 and then
        Guiyom.Display.is_valid(surface.target_hold) and then
        Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=1 and then
        not HB.try_begin_turn(host.port,True,turn),
        "Unknown returned callback cannot be retried or forced reclaimed");
      Ada.Text_IO.Put_Line("PASS borrowed-target-return-unknown " & Target_Case'Image(selected));
      Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(86);
    end if;
    for opportunity in 1..8 loop
      exit when HB.snapshot(host.port).native_settled;
      if not (selected in Target_Return_Retained | Target_Return_Retained_Throw | Target_Generation
        and then target.calls=1)
      then
        require(host_ready(Interfaces.C.int(host.fd),1000)=1,
                "Prepared cleanup progresses only on reported fd readiness");
      end if;
      require(HB.try_begin_turn(host.port,True,turn),"Prepared retirement Turn");
      begin
        if selected in Target_Return_Retained | Target_Return_Retained_Throw | Target_Generation
          and then target.calls=1
        then
          HB.progress_target_retirement(host.port,turn,preparation,(identity,91,1,37));
        end if;
        HB.progress_retirement(host.port,turn);
      exception
        when failure : Target_Error =>
          require(Ada.Exceptions.Exception_Message(failure)="original target return failure",
                  "Preserve primary return occurrence");
          require(HB.snapshot(host.port).phase=Host_Returned_Stop,
                  "Proven callback disposition is not Unknown");
      end;
      if target.calls>0 and then surface/=null then
        require(Guiyom.Display.is_valid(surface.target_hold),
                "Target hold survives callback and active Turn");
      end if;
      if selected=Target_Return_Wake and then target.calls=1 and then surface/=null then
        ST.fail_next_control_wakeup_for_test(session);
      end if;
      HB.end_turn(turn);HB.progress_after_return(host.port);
      if selected=Target_Return_Wake and then target.calls=1 and then surface/=null then
        require(HB.snapshot(host.port).first_failure/=0 and then
          HB.snapshot(host.port).phase=Host_Returned_Stop and then
          HB.snapshot(preparation).return_result=Target_Consumed and then
          HB.snapshot(host.port).wake_pending and then
          not HB.snapshot(host.port).failure_pending and then
          host_ready(Interfaces.C.int(host.fd),0)=0,
          "Failed target-release wake preserves consumed owner and visible causal stop");
        HB.progress_after_return(host.port);
        require(not HB.snapshot(host.port).wake_pending and then
          host_ready(Interfaces.C.int(host.fd),0)=1,
          "Explicit after-return restores real retirement descriptor readiness");
      end if;
      view:=HB.snapshot(preparation);
      if target.calls>0 and then surface/=null then
        require(Guiyom.Display.is_valid(surface.target_hold)=
          (view.return_result/=Target_Consumed),"Only returned Consumed releases target hold");
        if view.return_result=Target_Consumed then
          surface:=null;resource:=null; -- no raw access after next cleanup
        end if;
      end if;
    end loop;
    require(HB.snapshot(host.port).native_settled,"Prepared owners settle without forced purge");
    require(target.calls=(if view.allocation in
      Guiyom.Display.Resource_Pool.Empty | Guiyom.Display.Resource_Pool.Caller_Owned then 0
      elsif selected in Target_Return_Retained | Target_Return_Retained_Throw | Target_Generation then 2 else 1),
      "Exact target return count");
    host.source_live:=False;host.work:=null;host.data:=System.Null_Address;
    HB.acknowledge_removal(host.port,(identity,True,True,False));
    Guiyom.Session.finalize(session);
    require(Guiyom.Session.is_closed(session),"Prepared Session closes after owner settlement");
    require(host_sync(host.fixture)>=0,"Prepared cleanup wire barrier");
    command(host,'S',after);
    require(after.surfaces=before.surfaces and then after.pool_live=before.pool_live and then
      after.buffer_live=before.buffer_live,"C1 does not acquire native Surface or buffer");
    okay(Guiyom.Runtime.shutdown(runtime));okay(Guiyom.Runtime.finalize(runtime));
    okay(PF.finalize(profile));okay(destroy_provider(owner));host_close(host.fixture);
    Ada.Text_IO.Put_Line("PASS borrowed-target " & Target_Case'Image(selected) &
                        " stage" & Natural'Image(fault));
  exception
    when failure : others =>
      Ada.Text_IO.Put_Line("FAIL borrowed-target " & Target_Case'Image(selected) &
        " stage" & Natural'Image(fault) & " " & Ada.Exceptions.Exception_Information(failure));
      Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(87);
  end run_target_case;

  procedure run_running_target_case
    (campaign : in out Campaign_Owner; selected : Target_Case)
  is
    package HT renames Guiyom.Display.Wayland.Host_Binding.Tester;
    type Preparation_Access is access all HB.Prepared_Target;
    procedure free_preparation is new Ada.Unchecked_Deallocation
      (HB.Prepared_Target,Preparation_Access);
    type Preparation_Array is array(1..2) of Preparation_Access;
    type State_Array is array(1..2) of aliased Target_State;
    type Window_Array is array(1..2) of Guiyom.Widget.Window.Handle;
    type Surface_Array is array(1..2) of Surface_Context_Access;
    type Resource_Array is array(1..2) of Window_Resource_Access;
    type Pressure_Handle_Array is array(1..511) of Guiyom.Window_Handle;
    type Pressure_Lease_Array is array(1..511) of Guiyom.Display.Resource_Lease;
    pressure_handles : Pressure_Handle_Array := [others=>Guiyom.NULL_WINDOW_HANDLE];
    pressure_leases : Pressure_Lease_Array;
    host : aliased Host_State;
    states : State_Array;
    preparations : Preparation_Array := [new HB.Prepared_Target,new HB.Prepared_Target];
    windows : Window_Array := [others=>Guiyom.Widget.Window.NULL_HANDLE];
    surfaces : Surface_Array := [others=>null];
    resources : Resource_Array := [others=>null];
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    owner : Provider_Owner;
    profile : PF.Context;
    turn : aliased HB.Turn;
    identity : Host_Identity;
    before, after : Stats;
    primary_seen : Boolean := False;
    diagnostics : Guiyom.Display.Release_Diagnostic_Snapshot;
    release_outcome : Guiyom.Display_Factory.Release_Preparation_Outcome;

    function key(index : Positive) return Host_Target_Key is
    begin
      return (identity,states(index).target_number,states(index).epoch,
              states(index).request_number);
    end key;
    procedure begin_owner_turn is
    begin
      require(HB.try_begin_turn(host.port,
        HB.snapshot(host.port).phase=Host_Returned_Stop,turn),"Exact target owner Turn");
    end begin_owner_turn;
    procedure end_owner_turn is
    begin
      HB.end_turn(turn);HB.progress_after_return(host.port);
    end end_owner_turn;
    procedure compose(widget : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size) is
      pragma Unreferenced(widget);
    begin size:=(64,48);end compose;
    procedure reject_key(bad : Host_Target_Key) is
      refused : Boolean := False;
    begin
      begin HB.revoke_target(host.port,turn,preparations(1).all,bad);
      exception when Program_Error=>refused:=True;end;
      require(refused and then not Boolean(surfaces(1).admission_closed) and then
        surfaces(1).host_native=Native_Pending and then states(1).calls=0,
        "Stale key refuses without closing exact target or native effects");
    end reject_key;
    procedure retire_native(index : Positive) is
      refused : Boolean := False;
    begin
      begin_owner_turn;
      HB.revoke_target(host.port,turn,preparations(index).all,key(index));
      require(Boolean(surfaces(index).admission_closed) and then
        surfaces(index).host_native=Native_Retired_Awaiting_Return and then
        Guiyom.Display.is_valid(surfaces(index).target_hold) and then states(index).calls=0,
        "Revocation closes admission before the first outer return");
      begin HB.progress_after_return(host.port);
      exception when Program_Error=>refused:=True;end;
      require(refused,"Native consumption cannot cross active outer Turn");
      if selected=Target_Native_Stop and then index=1 then HB.request_stop(host.port);end if;
      end_owner_turn;
      require(surfaces(index).host_native=Native_Consumed and then
        Guiyom.Display.is_valid(surfaces(index).target_hold) and then states(index).calls=0,
        "Native-consumed proof precedes target callback and preserves pin");
    end retire_native;
    procedure return_target(index : Positive) is
    begin
      begin_owner_turn;
      begin
        HB.progress_target_retirement(host.port,turn,preparations(index).all,key(index));
      exception
        when failure : Target_Error=>
          require(index=1 and then selected in
            Target_Return_Consumed_Throw | Target_Return_Retained_Throw and then
            Ada.Exceptions.Exception_Message(failure)="original target return failure",
            "Running return preserves exact primary callback occurrence");
          primary_seen:=True;
      end;
      require(Guiyom.Display.is_valid(surfaces(index).target_hold) and then
        not HB.snapshot(preparations(index).all).detached_after_return,
        "Callback disposition cannot detach while Turn is active");
      if index=1 and then states(index).calls=1 and then
        selected in Target_Return_Retained | Target_Return_Retained_Throw
      then
        for boundary in 1..2 loop
          declare
            refused : Boolean := False;
          begin
            begin
              HB.progress_target_retirement(host.port,turn,preparations(index).all,key(index));
            exception
              when Program_Error=>refused:=True;
            end;
            require(refused and then states(index).calls=1 and then
              HB.snapshot(preparations(index).all).return_result=Target_Known_Retained and then
              Guiyom.Display.is_valid(surfaces(index).target_hold) and then
              HB.snapshot(host.port).phase=Host_Running,
              "Retained retry requires actual outer return, not callback return or a fresh Turn");
          end;
          if boundary=1 then
            HB.end_turn(turn);
            begin_owner_turn; -- Deliberately omit progress_after_return.
          end if;
        end loop;
      end if;
      if selected=Target_Return_Wake and then index=1 then
        okay(Guiyom.Display_Commands.Channel.consume_wakeup(
          Context_Access(host.port.ctx).channels.control_consumer.all));
        ST.fail_next_control_wakeup_for_test(session);
      end if;
      end_owner_turn;
      if selected=Target_Return_Wake and then index=1 then
        declare
          first_failure : constant Integer := HB.snapshot(host.port).first_failure;
        begin
          require(first_failure/=0 and then
            HB.snapshot(host.port).phase=Host_Returned_Stop and then
            HB.snapshot(preparations(index).all).detached_after_return and then
            HB.snapshot(host.port).wake_pending and then
            not HB.snapshot(host.port).failure_pending and then
            host_ready(Interfaces.C.int(host.fd),0)=0,
            "New settlement wake failure survives Session delivery without same-boundary retry");
          begin_owner_turn;
          HB.revoke_target(host.port,turn,preparations(2).all,key(2));
          HB.end_turn(turn);
          ST.fail_next_control_wakeup_for_test(session);
          HB.progress_after_return(host.port);
          require(surfaces(2).host_native=Native_Consumed and then states(2).calls=0 and then
            Guiyom.Display.is_valid(surfaces(2).target_hold) and then
            HB.snapshot(host.port).wake_pending and then
            not HB.snapshot(host.port).failure_pending and then
            HB.snapshot(host.port).first_failure=first_failure and then
            host_ready(Interfaces.C.int(host.fd),0)=0,
            "Target advancement cannot retry failed entry signal or lose demand to Session delivery");
          HB.progress_after_return(host.port);
          require(not HB.snapshot(host.port).wake_pending and then
            HB.snapshot(host.port).first_failure=first_failure and then
            host_ready(Interfaces.C.int(host.fd),0)=1,
            "Later explicit return signals actual command descriptor before clearing demand");
          okay(Guiyom.Display_Commands.Channel.consume_wakeup(
            Context_Access(host.port.ctx).channels.control_consumer.all));
          for opportunity in 1..3 loop HB.progress_after_return(host.port);end loop;
          require(host_ready(Interfaces.C.int(host.fd),0)=0 and then
            not HB.snapshot(host.port).wake_pending and then states(index).calls=1,
            "Unchanged after-return opportunities do not rearm or repeat callbacks");
        end;
      end if;
    end return_target;
    procedure detach_storage(index : Positive) is
      refused : Boolean := False;
    begin
      require(HB.snapshot(preparations(index).all).detached_after_return and then
        surfaces(index).target_return=null and then
        not Guiyom.Display.is_valid(surfaces(index).target_hold) and then
        surfaces(index).host_native=Native_Consumed and then
        resources(index).device_context=surfaces(index).all'Address,
        "Returned target detaches while live logical Resource keeps local proof");
      begin_owner_turn;
      begin HB.revoke_target(host.port,turn,preparations(index).all,key(index));
      exception when Program_Error=>refused:=True;end;
      require(refused,"Detached receipt cannot reacquire target retirement authority");
      refused:=False;
      begin HB.progress_target_retirement(host.port,turn,preparations(index).all,key(index));
      exception when Program_Error=>refused:=True;end;
      require(refused,"Detached progress refuses before stale surface access");
      end_owner_turn;
      states(index).preparation:=null;
      free_preparation(preparations(index));
    end detach_storage;
    procedure run_work is
    begin
      if HB.snapshot(host.port).phase=Host_Stop_Requested then
        HB.progress_after_return(host.port);
      end if;
      begin_owner_turn;
      if HB.snapshot(host.port).phase=Host_Running then host.work(host.data);
      else HB.progress_retirement(host.port,turn);end if;
      end_owner_turn;
    end run_work;
  begin
    host.fixture:=host_open(7,1);
    require(host.fixture/=System.Null_Address,"Running target fixture");
    host.session:=session'unchecked_access;
    require(campaign.next_identity<Interfaces.Unsigned_64'Last,"Running identity exhaustion");
    campaign.next_identity:=campaign.next_identity+1;
    identity:=(host'Address,campaign.next_identity,campaign.next_identity);
    okay(HB.create_provider(owner,host_display(host.fixture),host_seat(host.fixture),
      identity,install'access,host.port));
    okay(PF.initialize(profile));
    okay(Guiyom.Runtime.initialize(runtime,get_provider(owner),PF.get_profile(profile)));
    Guiyom.Session.initialize(session,runtime);
    command(host,'S',before);
    for index in 1..2 loop
      states(index).identity:=identity;
      states(index).target_number:=Interfaces.Unsigned_64(90+index);
      states(index).epoch:=Interfaces.Unsigned_64(index);
      states(index).request_number:=Interfaces.Unsigned_64(36+index);
      states(index).selected:=(if index=1 then selected else Target_Normal);
      states(index).port:=host.port'unchecked_access;
      states(index).turn:=turn'unchecked_access;
      states(index).session:=session'unchecked_access;
      states(index).host:=host'unchecked_access;
      states(index).preparation:=preparations(index).all'unchecked_access;
      HB.prepare_target(preparations(index).all,key(index),states(index)'Address,
                        return_target_for_test'access);
      begin_owner_turn;
      windows(index):=HB.create_prepared_window(host.port,turn,preparations(index).all,
        session'unchecked_access,"Running private logical target",compose'access);
      end_owner_turn;
      surfaces(index):=HT.surface(preparations(index).all);
      resources(index):=HT.resource(preparations(index).all);
      require(resources(index)/=null and then surfaces(index)/=null and then
        Guiyom.Display.is_valid(surfaces(index).target_hold),"Real prepared target self-pin");
    end loop;
    okay(Provider_Implementation_Access(owner.provider).prepare_instance_release(
      Guiyom.Display_Factory.Instance_Access(Context_Access(host.port.ctx)),diagnostics,release_outcome));
    require(release_outcome=Guiyom.Display_Factory.Release_Retryable and then
      HB.snapshot(host.port).phase=Host_Running and then
      Guiyom.Display.is_valid(surfaces(1).target_hold),
      "Factory refuses forced Running release before all owner side effects");
    begin_owner_turn;
    declare
      bad : Host_Target_Key;
      refused : Boolean := False;
      empty_port : HB.Port;
      empty_turn, stale : HB.Turn;
    begin
      stale.ctx:=turn.ctx;stale.incarnation:=turn.incarnation;
      HB.end_turn(turn);
      require(HB.try_begin_turn(host.port,False,turn),"Replacement target admission Turn");
      begin HB.revoke_target(host.port,stale,preparations(1).all,key(1));
      exception when failure:Program_Error=>
        require(Ada.Exceptions.Exception_Message(failure)=
          "Wayland host: target retirement lacks exact admission","Exact stale revoke guard");
        refused:=True;
      end;
      require(refused and then not Boolean(surfaces(1).admission_closed),
        "Stale Turn cannot revoke valid attached target");
      refused:=False;
      begin HB.progress_target_retirement(host.port,stale,preparations(1).all,key(1));
      exception when failure:Program_Error=>
        require(Ada.Exceptions.Exception_Message(failure)=
          "Wayland host: target retirement lacks exact admission","Exact stale target progress guard");
        refused:=True;
      end;
      require(refused and then not Boolean(surfaces(1).admission_closed) and then
        states(1).calls=0 and then Guiyom.Display.is_valid(surfaces(1).target_hold) and then
        HB.snapshot(host.port).turn_incarnation=turn.incarnation and then
        HB.snapshot(host.port).turn_active and then not HB.snapshot(host.port).operation_borrowed,
        "Stale target progress preserves attached owner and current Turn");
      refused:=False;
      begin HB.revoke_target(empty_port,turn,preparations(1).all,key(1));
      exception when Program_Error=>refused:=True;end;
      require(refused and then not Boolean(surfaces(1).admission_closed),
        "Wrong Port refuses before target mutation");
      refused:=False;
      begin HB.revoke_target(host.port,empty_turn,preparations(1).all,key(1));
      exception when Program_Error=>refused:=True;end;
      require(refused and then not Boolean(surfaces(1).admission_closed),
        "Wrong Turn refuses before target mutation");
      refused:=False;
      bad:=key(1);bad.target:=bad.target+1;reject_key(bad);
      bad:=key(1);bad.activation_epoch:=bad.activation_epoch+1;reject_key(bad);
      bad:=key(1);bad.request:=bad.request+1;reject_key(bad);
      bad:=key(1);bad.identity.registration:=bad.identity.registration+1;reject_key(bad);
      begin HB.progress_target_retirement(host.port,turn,preparations(1).all,key(1));
      exception when Program_Error=>refused:=True;end;
      require(refused and then not Boolean(surfaces(1).admission_closed),
        "Open target progress refuses without implicit revoke");
    end;
    end_owner_turn;
    if selected=Target_Capacity then
      for index in pressure_handles'range loop
        pressure_handles(index):=Context_Access(host.port.ctx).allocate_handle(Guiyom.Window_Identity(10_000+index));
        Context_Access(host.port.ctx).acquire_resource_lease(pressure_handles(index),pressure_leases(index));
        require(Guiyom.Display.is_valid(pressure_leases(index)),"Real held Running pressure owner");
      end loop;
      for handle of pressure_handles loop
        Context_Access(host.port.ctx).invalidate_handle(handle);Context_Access(host.port.ctx).confirm_destruction(handle,1);
      end loop;
      require(Context_Access(host.port.ctx).deferred_resources.count=511 and then
        HB.snapshot(host.port).phase=Host_Running,"Target retirement starts at actual highest Running occupancy");
    end if;
    if selected=Target_Late_Destroy then
      for index in 1..2 loop windows(index).destroy;end loop;
      require(not Boolean(surfaces(1).admission_closed) and then states(1).calls=0,
        "Ordinary destroy uses existing logical retirement, not an explicit host revoke");
      run_work;
      for index in 1..2 loop
        require(Boolean(surfaces(index).admission_closed) and then
          surfaces(index).host_native=Native_Consumed and then states(index).calls=0 and then
          Guiyom.Display.is_valid(surfaces(index).target_hold),
          "Actual Running work closes logically retired target before native outer return");
      end loop;
      run_work;
      for index in 1..2 loop
        require(states(index).calls=1,"Initial eligible return progresses automatically once");
        detach_storage(index);surfaces(index):=null;resources(index):=null;
      end loop;
      run_work;
      require(HB.snapshot(host.port).phase=Host_Running,
        "No-revoke ordinary destruction reclaims through actual Running work");
    else
    retire_native(1);
    require(not Boolean(surfaces(2).admission_closed) and then
      surfaces(2).host_native=Native_Pending and then states(2).calls=0,
      "Independent target remains untouched by exact revocation");
    return_target(1);
    if selected not in Target_Return_Retained | Target_Return_Retained_Throw then
      detach_storage(1);
    end if;
    -- Wake-failure case already crossed target 2's native outer-return
    -- boundary while the failed entry signal and target progress coincided.
    if selected/=Target_Return_Wake then retire_native(2);end if;
    return_target(2);detach_storage(2);
    if selected not in Target_Return_Wake | Target_Native_Stop then
      require(HB.snapshot(host.port).phase=Host_Running,
        "Successful exact target return never stops the binding");
    end if;
    for index in 1..2 loop
      windows(index).destroy;
      -- No native creation has been admitted: only now drain stale Create.
      if preparations(index)=null then surfaces(index):=null;resources(index):=null;end if;
    end loop;
    if selected=Target_Capacity then
      for held of pressure_leases loop Guiyom.Display.release(held);end loop;
    end if;
    for opportunity in 1..8 loop
      exit when host_ready(Interfaces.C.int(host.fd),0)=0;
      run_work;
    end loop;
    if selected=Target_Capacity then
      require(HB.snapshot(host.port).phase=Host_Returned_Stop,
        "Ordinary destruction crosses real pressure threshold rather than fabricating full Running state");
    end if;
    if selected in Target_Return_Retained | Target_Return_Retained_Throw then
      require(states(1).calls=1 and then Context_Access(host.port.ctx).deferred_resources.count=1 and then
        Guiyom.Display.is_valid(surfaces(1).target_hold) and then
        HB.snapshot(host.port).phase=Host_Running and then
        host_ready(Interfaces.C.int(host.fd),0)=0,
        "Retained target does not prevent unrelated reclaim or spin");
      for opportunity in 1..4 loop
        okay(Guiyom.Display_Commands.Channel.signal_checked(
          Context_Access(host.port.ctx).channels.control_consumer.all));
        run_work;
        require(states(1).calls=1 and then Guiyom.Display.is_valid(surfaces(1).target_hold),
          "Unrelated work cannot retry Known_Retained foreign callback");
      end loop;
      return_target(1);detach_storage(1);
      surfaces(1):=null;resources(1):=null;
      for opportunity in 1..8 loop
        exit when host_ready(Interfaces.C.int(host.fd),0)=0;
        run_work;
      end loop;
    end if;
    end if;
    require(Context_Access(host.port.ctx).deferred_resources.count=0,
      "Actual Running/stop owner work reclaims settled local target storage");
    require(states(1).calls=(if selected in Target_Return_Retained |
      Target_Return_Retained_Throw then 2 else 1) and then states(2).calls=1,
      "Exact Running target callback cardinality");
    require(primary_seen=(selected in Target_Return_Consumed_Throw | Target_Return_Retained_Throw),
      "Primary callback error is independently observed");
    if HB.snapshot(host.port).phase=Host_Running then
      require(host.source_live,"Independent host registration remains installed");
      HB.request_stop(host.port);HB.progress_after_return(host.port);
    end if;
    for opportunity in 1..8 loop
      exit when HB.snapshot(host.port).native_settled;
      require(host_ready(Interfaces.C.int(host.fd),1000)=1,"Final binding retirement readiness");
      run_work;
    end loop;
    require(HB.snapshot(host.port).native_settled,"Final binding settles without forced purge");
    host.source_live:=False;host.work:=null;host.data:=System.Null_Address;
    HB.acknowledge_removal(host.port,(identity,True,True,False));
    Guiyom.Session.finalize(session);
    require(host_sync(host.fixture)>=0,"Running target wire barrier");
    command(host,'S',after);
    require(after.surfaces=before.surfaces and then after.pool_live=before.pool_live and then
      after.buffer_live=before.buffer_live,"Running prerequisite acquires no native role/surface/buffer");
    okay(Guiyom.Runtime.shutdown(runtime));okay(Guiyom.Runtime.finalize(runtime));
    okay(PF.finalize(profile));okay(destroy_provider(owner));host_close(host.fixture);
    Ada.Text_IO.Put_Line("PASS borrowed-target-running " & Target_Case'Image(selected));
  exception
    when failure : others=>
      Ada.Text_IO.Put_Line("FAIL borrowed-target-running " & Target_Case'Image(selected) & " " &
        Ada.Exceptions.Exception_Information(failure));
      Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(87);
  end run_running_target_case;


  type Role_Observation is record
    epoch, request, done_count : Interfaces.Unsigned_64;
    active, pending_active, pending_transitions, failed : Interfaces.Unsigned_32;
    role_callbacks, host_surface_callbacks, host_pointer_callbacks, client_roles : Interfaces.Unsigned_32;
  end record with Convention=>C;
  function role_exhaustion return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_exhaustion";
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
  function role_current(f:System.Address;epoch,request:Interfaces.Unsigned_64) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_current";
  function role_dispatch(f:System.Address;pending:Interfaces.C.int) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_dispatch_selected";
  function role_assign(f,surface,queue:System.Address;epoch,request:Interfaces.Unsigned_64;
    cookie:out System.Address;fault:Interfaces.C.int) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_assign";
  function role_retire(cookie:System.Address;terminal:Interfaces.C.int) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_retire";
  function role_verify(f:System.Address;surfaces,roles:Interfaces.C.int) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_verify";
  function role_proxy(cookie:System.Address) return System.Address
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_proxy";
  function role_terminal_verify(f:System.Address) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_role_fixture_terminal_verify";
  function observer_begin(display:System.Address) return System.Address
    with Import,Convention=>C,External_Name=>"guiyom_owned_proxy_observer_begin";
  function observer_expect(observer,proxy:System.Address) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_owned_proxy_observer_expect";
  function observer_snapshot(observer:System.Address;
    expected,consumed,disconnects,failures:out Interfaces.C.unsigned) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_owned_proxy_observer_snapshot";
  function observer_end(observer:System.Address) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_owned_proxy_observer_end";
  type Content_Fault_Case is (Content_No_Fault,Content_Qualifier_Stop,Content_Qualifier_Close,
    Content_Qualifier_Destroy,Content_Assign_Stop,Content_Assign_Close,Content_Assign_Destroy,
    Content_Commit_Stop,Content_Commit_Close,Content_Commit_Destroy);
  type Role_Case is (Role_Default,Role_Selected,Role_Pending,Role_Stale_Batch,
    Role_Stale_Two_Done,Role_Foreign_Compositor,Role_Assign_Throw,
    Role_No_Acq_Throw,Role_Assign_Retained,Role_Assign_Retained_Throw,
    Role_Retire_Retained,Role_Retire_Retained_Throw,Role_Retire_Consumed_Throw,
    Role_Wake_Failure,Role_Connection_Lost,Role_Terminal_Live,Role_Common_Fault,
    Role_Final_Stale,Role_Final_Unsupported,Role_Current_Empty,
    Role_Proxy_Fault,Role_Listener_Fault,Role_Stale_Acquired,Role_Qualifier_Stop,Role_Qualifier_Close,Role_Qualifier_Destroy,Role_Assign_Stop,Role_Assign_Destroy,
    Role_Assign_Unknown,Role_Retire_Unknown,
    Role_Acquired_Null,Role_Acquired_Null_Throw,
    Role_Retained_Null,Role_Retained_Null_Throw,
    Role_Empty_Cookie,Role_Empty_Cookie_Throw);
  Role_Error : exception;
  type Construction_Qualifier_Case is
    (Construction_Qualifier_Normal,Construction_Qualifier_Throw,
     Construction_Qualifier_Stale,Construction_Qualifier_Unsupported,
     Construction_Qualifier_Reentry);
  type Role_Test_State is limited record
    host : access Host_State;
    selected : Role_Case;
    surface : Surface_Context_Access := null;
    logical_window : access Guiyom.Widget.Window.Handle := null;
    logical_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    logical_destroyed : Boolean := False;
    key : Host_Target_Key;
    assignments, retirements, returns : Natural:=0;
    construction_qualifier:Construction_Qualifier_Case:=Construction_Qualifier_Normal;
    construction_turn:access HB.Turn;
    construction_preparation:access HB.Prepared_Target;
    construction_reentries:Natural:=0;
    content_fault:Content_Fault_Case:=Content_No_Fault;
    content_qualifications,content_trigger,content_fault_actions:Natural:=0;
    content_window:access Guiyom.Widget.Window.Handle;
  end record;
  package Role_Conversions is new System.Address_To_Access_Conversions(Role_Test_State);
  function qualify_role(key:Host_Target_Key;token:System.Address)
    return Host_Target_Qualification
  is
    state:constant Role_Conversions.Object_Pointer:=Role_Conversions.To_Pointer(token);
    value:Interfaces.C.int;
  begin
    require(key=state.key,"Exact host role key");
    value:=role_current(state.host.fixture,key.activation_epoch,key.request);
    if state.selected=Role_Qualifier_Stop then
      require(value=0,"Qualifier sees Current before requesting stop");
      HB.request_stop(state.host.port);
    elsif state.selected=Role_Qualifier_Close then
      require(value=0 and then state.surface/=null,"Current exact target before closure");
      state.surface.admission_closed := Guiyom.Display.Resource_Pool.Admission_Flag'(True);
    elsif state.selected=Role_Qualifier_Destroy then
      require(value=0 and then state.surface/=null and then state.logical_window/=null and then
        not state.logical_destroyed and then Guiyom.Display.is_valid(state.surface.target_hold),
        "Qualifier starts with exact live logical Window and target self-pin");
      -- Ordinary logical destruction is allowed while this host operation is
      -- borrowed. It does not recursively dispatch host work or revoke_target.
      state.logical_window.all.destroy;
      state.logical_destroyed:=True;
      require(not Guiyom.Display.Resource_Pool.is_current_handle
        (Context_Access(state.host.port.ctx).all,state.logical_handle) and then
        Guiyom.Display.is_valid(state.surface.target_hold) and then
        not Boolean(state.surface.admission_closed),
        "Logical destroy retires active handle while exact target pin survives");
    end if;
    return (if value=0 then Current elsif value=1 then Stale else Unsupported);
  end qualify_role;
  procedure assign_role_for_test(key:Host_Target_Key;token,surface:System.Address;
    queue:Host_Queue_Selection;receipt:in out Host_Role_Assignment_Receipt;
    qualification:out Host_Target_Qualification)
  is
    state:constant Role_Conversions.Object_Pointer:=Role_Conversions.To_Pointer(token);
    value:Interfaces.C.int;
  begin
    state.assignments:=state.assignments+1;
    qualification:=qualify_role(key,token);
    if state.selected=Role_Assign_Unknown then
      receipt.result:=Role_Acquisition_Unknown;return;
    elsif state.selected in Role_Acquired_Null..Role_Empty_Cookie_Throw then
      receipt.result := (if state.selected in Role_Acquired_Null | Role_Acquired_Null_Throw then Role_Acquired
        elsif state.selected in Role_Retained_Null | Role_Retained_Null_Throw then Role_Acquisition_Retained
        else Role_No_Acquisition);
      if state.selected in Role_Empty_Cookie | Role_Empty_Cookie_Throw then receipt.cookie:=token;end if;
      if state.selected in Role_Acquired_Null_Throw | Role_Retained_Null_Throw | Role_Empty_Cookie_Throw then
        raise Role_Error with "original role assignment failure";
      end if;
      return;
    elsif state.selected in Role_Final_Stale | Role_Final_Unsupported | Role_Current_Empty then
      qualification:=(if state.selected=Role_Final_Stale then Stale
        elsif state.selected=Role_Final_Unsupported then Unsupported else Current);
      receipt.result:=Role_No_Acquisition;return;
    elsif state.selected=Role_No_Acq_Throw then
      receipt.result:=Role_No_Acquisition;
      raise Role_Error with "original role assignment failure";
    end if;
    require(qualification=Current,"No marshal without final current proof");
    value:=role_assign(state.host.fixture,surface,
      (if queue.kind=Default_Queue then System.Null_Address else queue.address),
      key.activation_epoch,key.request,receipt.cookie,
      (if state.selected in Role_Assign_Retained | Role_Assign_Retained_Throw then 3
       elsif state.selected=Role_Proxy_Fault then 1 elsif state.selected=Role_Listener_Fault then 2 else 0));
    if value=3 then
      receipt.result:=Role_No_Acquisition;
      raise Role_Error with "original role assignment failure";
    end if;
    receipt.result:=(if value=0 then Role_Acquired elsif value=2 then Role_Acquisition_Retained
      elsif value=1 then Role_No_Acquisition else Role_Acquisition_Unknown);
    if state.selected=Role_Stale_Acquired then qualification:=Stale;end if;
    if state.selected=Role_Assign_Stop then HB.request_stop(state.host.port);end if;
    if state.selected=Role_Assign_Destroy then
      require(receipt.result=Role_Acquired and then state.logical_window/=null and then
        not state.logical_destroyed and then Guiyom.Display.is_valid(state.surface.target_hold),
        "Assignment acquired exact role before logical Window destruction");
      state.logical_window.all.destroy;
      state.logical_destroyed:=True;
      require(not Guiyom.Display.Resource_Pool.is_current_handle
        (Context_Access(state.host.port.ctx).all,state.logical_handle) and then
        Guiyom.Display.is_valid(state.surface.target_hold) and then
        not Boolean(state.surface.admission_closed),
        "Assignment logical destroy preserves acquired role and target self-pin");
    end if;
    if state.selected in Role_Assign_Throw | Role_Assign_Retained_Throw then
      raise Role_Error with "original role assignment failure";
    end if;
  end assign_role_for_test;
  procedure retire_role_for_test(key:Host_Target_Key;token,cookie:System.Address;
    disposal:Host_Role_Disposal;receipt:in out Host_Role_Retirement_Receipt)
  is
    state:constant Role_Conversions.Object_Pointer:=Role_Conversions.To_Pointer(token);
  begin
    require(key=state.key,"Exact role retirement identity independent of current activation");
    state.retirements:=state.retirements+1;
    if state.selected=Role_Retire_Unknown then receipt.result:=Role_Unknown;return;end if;
    if state.retirements=1 and then state.selected in Role_Retire_Retained | Role_Retire_Retained_Throw then
      receipt.result:=Role_Retained;
    else
      require(role_retire(cookie,(if disposal=Role_Terminal_Local then 1 else 0))=0,
        "Exact host role consumption");
      receipt.result:=Role_Consumed;
    end if;
    if state.retirements=1 and then state.selected in Role_Retire_Retained_Throw | Role_Retire_Consumed_Throw then
      raise Role_Error with "original role retirement failure";
    end if;
  end retire_role_for_test;
  procedure return_role_target(key:Host_Target_Key;token:System.Address;
    receipt:in out Host_Target_Return_Receipt)
  is state:constant Role_Conversions.Object_Pointer:=Role_Conversions.To_Pointer(token);
  begin
    require(key=state.key,"Exact role final target identity");
    state.returns:=state.returns+1;receipt.result:=Target_Consumed;
  end return_role_target;

  procedure run_role_case(campaign:in out Campaign_Owner;selected:Role_Case;fault:Natural:=0) is
    use type Interfaces.Unsigned_32;
    use type HB.Role_Realization_Result;
    use type Interfaces.C.unsigned;
    package HT renames Guiyom.Display.Wayland.Host_Binding.Tester;
    host:aliased Host_State;
    state:aliased Role_Test_State;
    preparation:aliased HB.Prepared_Target;
    window:aliased Guiyom.Widget.Window.Handle:=Guiyom.Widget.Window.NULL_HANDLE;
    surface:Surface_Context_Access;
    resource:Window_Resource_Access;
    runtime:aliased Guiyom.Runtime.Context;
    session:aliased Guiyom.Session.Context;
    owner:Provider_Owner;
    profile:PF.Context;
    turn:HB.Turn;
    identity:Host_Identity;
    observed,earlier:Role_Observation;
    stats_before,stats_after:Stats;
    result:HB.Role_Realization_Result;
    second_fixture:System.Address:=System.Null_Address;
    expected_surfaces,expected_roles:Interfaces.C.int:=1;
    assigned_error,retired_error:Boolean:=False;
    observer:System.Address:=System.Null_Address;
    native_expected,observed_native_consumed,native_disconnects,native_failures:Interfaces.C.unsigned;
    selected_queue:constant Boolean:=selected/=Role_Default;
    function key return Host_Target_Key is (state.key);
    procedure begin_turn is
    begin
      require(HB.try_begin_turn(host.port,HB.snapshot(host.port).phase=Host_Returned_Stop,turn),
        "Role exact owner Turn");
    end begin_turn;
    procedure end_turn is
    begin HB.end_turn(turn);HB.progress_after_return(host.port);end end_turn;
    procedure observe is
    begin
      require(role_snapshot(host.fixture,observed)=0 and then observed.failed=0,"Host committed role observation");
    end observe;
    procedure trace(op:Interfaces.C.int) is
    begin
      require(role_control(host.fixture,op)=0,"Real protocol activation trace");
      require(host_sync(host.fixture)>=0,"Host sole default dispatch");
      observe;
    end trace;
    procedure compose(widget:Guiyom.Widget.Widget_Access;size:in out Guiyom.Size) is
      pragma Unreferenced(widget);
    begin size:=(64,48);end compose;
    procedure successor(blocked:Boolean) is
      next_state:aliased Role_Test_State;
      next_preparation:aliased HB.Prepared_Target;
      next_window:Guiyom.Widget.Window.Handle;
      next_result:HB.Role_Realization_Result;
      before,after:Stats;
    begin
      next_state.host:=host'unchecked_access;next_state.selected:=Role_Selected;
      observe;
      next_state.key:=(identity,72,observed.epoch,observed.request);
      HB.prepare_target(next_preparation,next_state.key,next_state'Address,return_role_target'access,
        qualify_role'access,assign_role_for_test'access,retire_role_for_test'access);
      next_window:=HB.create_prepared_window(host.port,turn,next_preparation,session'unchecked_access,
        "Exact successor role",compose'access);
      command(host,'S',before);
      HB.realize_target_role(host.port,turn,next_preparation,next_state.key,next_result);
      require(next_result=(if blocked then HB.Unsupported else HB.Ready) and then
        next_state.assignments=(if blocked then 0 else 1),
        "Actual successor admission follows old-role ownership barrier");
      HB.revoke_target(host.port,turn,next_preparation,next_state.key);
      end_turn;
      for boundary in 1..6 loop
        exit when HB.snapshot(next_preparation).detached_after_return;
        begin_turn;
        HB.progress_target_retirement(host.port,turn,next_preparation,next_state.key);
        end_turn;
      end loop;
      require(HB.snapshot(next_preparation).detached_after_return and then next_state.returns=1,
        "Successor exact target receipt settled");
      next_window.destroy;
      begin_turn;
      require(host_sync(host.fixture)>=0,"Successor wire consumption");
      command(host,'S',after);
      require(after.surfaces=before.surfaces+(if blocked then 0 else 1),
        "Blocked successor has no native acquisition; accepted successor has one");
      require(role_control(host.fixture,8)=0,
        "Server wire observes old role destroy before successor constructor");
      if not blocked then expected_surfaces:=expected_surfaces+1;expected_roles:=expected_roles+1;end if;
      Ada.Text_IO.Put_Line("PASS borrowed-role successor " & (if blocked then "blocked" else "admitted"));
    end successor;
    procedure progress is
    begin
      begin HB.progress_target_retirement(host.port,turn,preparation,key);
      exception
        when failure:Role_Error=>
          require(Ada.Exceptions.Exception_Message(failure)="original role retirement failure",
            "Original retirement exception preserved");
          retired_error:=True;
        when failure:Program_Error=>
          if selected/=Role_Retire_Unknown then raise;end if;
          require(Ada.Exceptions.Exception_Message(failure)="Wayland host: role retirement outcome unknown",
            "Only expected role Unknown contract failure is contained");
      end;
    end progress;
    procedure reject_retry is
      rejected:Boolean:=False;
    begin
      begin progress;exception when Program_Error=>rejected:=True;end;
      require(rejected and then state.retirements=1,"Retained role cannot retry before actual outer return");
    end reject_retry;
    procedure work is
    begin
      begin_turn;
      if HB.snapshot(host.port).phase=Host_Running then host.work(host.data);
      else HB.progress_retirement(host.port,turn);end if;
      end_turn;
    end work;
    procedure unknown_exit is
      assignments:constant Natural:=state.assignments;
      retirements:constant Natural:=state.retirements;
      rejected:Boolean;
    begin
      require(HB.snapshot(host.port).phase=Host_Uncertain and then
        Guiyom.Display.is_valid(surface.target_hold) and then
        surface.target_return/=null and then not HB.snapshot(preparation).detached_after_return,
        "Unknown role preserves exact owner and pin");
      for attempt in 1..3 loop
        rejected:=False;
        begin HB.realize_target_role(host.port,turn,preparation,key,result);
        exception when Program_Error=>rejected:=True;end;
        require(rejected,"Unknown rejects native reassignment");
        rejected:=False;
        begin HB.progress_target_retirement(host.port,turn,preparation,key);
        exception when Program_Error=>rejected:=True;end;
        require(rejected,"Unknown rejects destructive retirement retry");
      end loop;
      HB.end_turn(turn);
      window.destroy;
      for attempt in 1..3 loop
        begin Guiyom.Session.finalize(session);exception when Program_Error=>null;end;
      end loop;
      require(ST.session_is_quarantined_for_test(session) and then
        HT.resource(preparation)=resource and then state.assignments=assignments and then
        state.retirements=retirements and then Guiyom.Display.is_valid(surface.target_hold) and then
        Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=1 and then not HB.try_begin_turn(host.port,True,turn),
        "Unknown role blocks forced Factory cleanup and retains exact owners without retry");
      Ada.Text_IO.Put_Line("PASS borrowed-role-unknown " & Role_Case'Image(selected));
      Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(86);
    end unknown_exit;
  begin
    host.fixture:=role_open((if selected_queue then 1 else 0));
    require(host.fixture/=System.Null_Address,"Role protocol fixture");
    host.session:=session'unchecked_access;
    campaign.next_identity:=campaign.next_identity+1;
    identity:=(host'Address,campaign.next_identity,campaign.next_identity);
    if selected=Role_Foreign_Compositor then
      second_fixture:=role_open(0);require(second_fixture/=System.Null_Address,"Second live display");
    end if;
    okay(HB.create_provider(owner,host_display(host.fixture),host_seat(host.fixture),
      identity,install'access,host.port,
      (if second_fixture/=System.Null_Address then role_compositor(second_fixture) else role_compositor(host.fixture)),
      (if selected_queue then (Supplied_Queue,role_queue(host.fixture)) else (kind=>Default_Queue))));
    okay(PF.initialize(profile));
    okay(Guiyom.Runtime.initialize(runtime,get_provider(owner),PF.get_profile(profile)));
    Guiyom.Session.initialize(session,runtime);
    begin_turn;
    trace(1);
    require(observed.active=0 and then observed.epoch=0 and then observed.pending_transitions=1,
      "Pending activate without done is not Current");
    if selected/=Role_Pending then
      trace(2);require(observed.active=1 and then observed.epoch=1 and then observed.done_count=1,
        "Only actual done commits activation");
      require(role_request(host.fixture)=0,"Host issues bounded current request");observe;
    end if;
    state.host:=host'unchecked_access;state.selected:=selected;
    state.key:=(identity,71,(if observed.epoch=0 then 1 else observed.epoch),(if observed.request=0 then 1 else observed.request));
    if selected in Role_Stale_Batch | Role_Stale_Two_Done then
      earlier:=observed;trace((if selected=Role_Stale_Batch then 3 else 4));
      require(observed.active=1 and then observed.epoch=earlier.epoch+2 and then observed.request=0 and then
        observed.done_count=earlier.done_count+(if selected=Role_Stale_Batch then 1 else 2),
        "Every committed activation transition invalidates old epoch even when final active is true");
      require(role_request(host.fixture)=0,"New request after transition");
    end if;
    HB.prepare_target(preparation,key,state'Address,return_role_target'access,
      qualify_role'access,assign_role_for_test'access,retire_role_for_test'access);
    window:=HB.create_prepared_window(host.port,turn,preparation,session'unchecked_access,
      "Private role experiment",compose'access);
    surface:=HT.surface(preparation);resource:=HT.resource(preparation);
    state.surface:=surface;
    state.logical_window:=window'Unchecked_Access;
    state.logical_handle:=HT.handle(preparation);
    require(surface/=null and then resource/=null and then Guiyom.Display.is_valid(surface.target_hold),
      "Existing Resource and Surface own role experiment");
    command(host,'S',stats_before);
    begin
      HB.realize_target_role(host.port,turn,preparation,key,result,fault);
    exception
      when failure:Role_Error=>
        require(Ada.Exceptions.Exception_Message(failure)="original role assignment failure",
          "Original assignment exception preserved");assigned_error:=True;
      when failure:Storage_Error | External_Failure=>
        require(selected in Role_Assign_Retained | Role_Listener_Fault | Role_Common_Fault |
          Role_Assign_Stop | Role_Assign_Destroy,"Expected bounded setup failure");
        if selected=Role_Assign_Destroy then
          require(Ada.Exceptions.Exception_Message(failure)="Wayland host: role assignment was revoked",
            "Logical destruction preserves exact role-only revocation failure");
        end if;
        assigned_error:=True;
      when Program_Error=>
        if selected=Role_Assign_Unknown or else selected in Role_Acquired_Null..Role_Empty_Cookie_Throw then unknown_exit;
        elsif selected in Role_Current_Empty | Role_Stale_Acquired then assigned_error:=True;
        else raise;end if;
    end;
    if selected=Role_Assign_Unknown or else selected in Role_Acquired_Null..Role_Empty_Cookie_Throw then unknown_exit;end if;
    if selected in Role_Pending | Role_Stale_Batch | Role_Stale_Two_Done | Role_Foreign_Compositor | Role_Qualifier_Stop | Role_Qualifier_Close | Role_Qualifier_Destroy then
      require(result=(if selected=Role_Foreign_Compositor then HB.Unsupported else HB.Unavailable) and then
        state.assignments=0,"Expected unavailable has no role request");
      expected_surfaces:=0;expected_roles:=0;
      if selected in Role_Qualifier_Stop | Role_Qualifier_Close | Role_Qualifier_Destroy then
        require(surface.surface_data=System.Null_Address and then
          resource.native_handle=System.Null_Address and then
          not surface.target_return.role_assignment_attempted and then
          not HB.snapshot(host.port).operation_borrowed,
          "Post-qualifier revocation closes before all acquisition and settles borrow");
      end if;
    elsif selected in Role_Final_Stale | Role_Final_Unsupported then
      require(result=(if selected=Role_Final_Stale then HB.Unavailable else HB.Unsupported)
        and then state.assignments=1,"Final qualification refusal retains no role");
      expected_roles:=0;
    elsif selected in Role_No_Acq_Throw | Role_Proxy_Fault | Role_Current_Empty | Role_Common_Fault then
      expected_roles:=0;
      if fault=1 then expected_surfaces:=0;end if;
    elsif not assigned_error then require(result=HB.Ready,"Exact role acquisition Ready");end if;
    declare refused:Boolean:=False;begin
      begin HB.realize_target_role(host.port,turn,preparation,key,result,fault);
      exception when Program_Error=>refused:=True;end;
      require(refused,"No duplicate construction from partial or assigned target");
    end;
    if state.assignments/=0 and then HB.snapshot(host.port).phase=Host_Running then
      HB.revoke_target(host.port,turn,preparation,key);
      require(state.retirements=0 and then surface.host_native=Native_Pending,
        "Assignment callback return does not authorize role retirement before outer return");
    end if;
    end_turn;

    -- After every construction path, the host alone transports requests/events.
    begin_turn;
    require(host_sync(host.fixture)>=0,"Role construction wire FIFO");
    command(host,'S',stats_after);
    require(stats_after.surfaces=stats_before.surfaces+expected_surfaces,
      "Exact role construction surface cardinality including zero-acquisition refusals");
    if expected_roles=1 and then selected/=Role_Listener_Fault then
      observe;
      require(observed.role_callbacks=(if selected_queue then 0 else 1),
        "Role child event inherits selected queue at construction");
      if selected_queue then
        require(role_dispatch(host.fixture,1)=1,"Only role rectangle is pending on selected queue");
        observe;require(observed.role_callbacks=1,"Selected queue invokes exact role listener");
      end if;
      earlier:=observed;
      require(role_control(host.fixture,7)=0,"Emit both original and selected surface event");
      command(host,'E',stats_after);
      require(host_sync(host.fixture)>=0,"Original global queue remains default");observe;
      require(observed.host_surface_callbacks=earlier.host_surface_callbacks+1 and then
        observed.host_pointer_callbacks=earlier.host_pointer_callbacks+1,
        "Original compositor and seat children remain on host default queue");
      if selected_queue then
        require(role_dispatch(host.fixture,1)=7,
          "Selected surface plus six borrowed pointer events inherit explicit queue");
      end if;
      if selected_queue then
        require(role_control(host.fixture,6)=0,"Queue a late rectangle before retirement");
        require(role_control(host.fixture,7)=0,"Queue a late common surface callback before retirement");
        require(host_sync(host.fixture)>=0,"Read late rectangle without selected dispatch");
      end if;
      require(role_request(host.fixture)=0,"Host next request may not bypass old role");
      observe;
      require(role_current(host.fixture,observed.epoch,observed.request)=2,
        "Known live or retained old role blocks replacement native admission");
      if selected=Role_Selected then successor(True);end if;
    end if;
    if selected=Role_Connection_Lost then
      command(host,'L',stats_after);
      require(host_sync(host.fixture)<0,"Actual transport loss");
    end if;
    if selected=Role_Terminal_Live then
      observer:=observer_begin(host_display(host.fixture));
      require(observer/=System.Null_Address and then
        observer_expect(observer,resource.native_handle)=0 and then
        observer_expect(observer,role_proxy(surface.target_return.role_assignment.cookie))=0,
        "Exact role and common surface addresses enter existing native observer");
      HB.request_stop(host.port);end_turn;
      HB.acknowledge_terminal_disposal(host.port,(identity,True,True));
      begin_turn;
    end if;
    if not Boolean(surface.admission_closed) then HB.revoke_target(host.port,turn,preparation,key);
    else progress;end if;
    if selected=Role_Retire_Unknown then unknown_exit;end if;
    if selected=Role_Connection_Lost then
      require(state.retirements=0,"Dead transport without host lifetime receipt retains role");
      HB.request_stop(host.port);
    elsif expected_roles=1 then
      require(state.retirements=1 and then surface.host_native=Native_Pending and then state.returns=0,
        "Role callback preserves native common owner until outer return");
      if selected in Role_Retire_Retained | Role_Retire_Retained_Throw then
        reject_retry;HB.end_turn(turn);begin_turn;reject_retry;
      end if;
    end if;
    if selected=Role_Terminal_Live then
      require(observer_snapshot(observer,native_expected,observed_native_consumed,native_disconnects,native_failures)=0 and then
        native_expected=2 and then observed_native_consumed=1 and then native_disconnects=0 and then native_failures=0,
        "Terminal role consumed once while common surface waits outer return");
    end if;
    if selected=Role_Wake_Failure then
      okay(Guiyom.Display_Commands.Channel.consume_wakeup(Context_Access(host.port.ctx).channels.control_consumer.all));
      ST.fail_next_control_wakeup_for_test(session);
    end if;
    end_turn;
    if selected=Role_Wake_Failure then
      require(HB.snapshot(host.port).wake_pending and then host_ready(Interfaces.C.int(host.fd),0)=0 and then
        not HB.snapshot(host.port).failure_pending,"Role settlement wake failure survives Session signal");
      ST.fail_next_control_wakeup_for_test(session);HB.progress_after_return(host.port);
      require(HB.snapshot(host.port).wake_pending and then host_ready(Interfaces.C.int(host.fd),0)=0,
        "Failed entry demand is not consumed or retried implicitly");
      HB.progress_after_return(host.port);
      require(not HB.snapshot(host.port).wake_pending and then host_ready(Interfaces.C.int(host.fd),0)=1,
        "Later explicit return delivers actual control FD");
    end if;
    if selected=Role_Connection_Lost then
      HB.acknowledge_terminal_disposal(host.port,(identity,True,True));
    end if;
    if selected in Role_Retire_Retained | Role_Retire_Retained_Throw then
      for attempt in 1..3 loop HB.progress_after_return(host.port);end loop;
      require(state.retirements=1,"No automatic retained callback spin");
    end if;
    for boundary in 1..6 loop
      exit when HB.snapshot(preparation).detached_after_return;
      begin_turn;progress;end_turn;
    end loop;
    require(HB.snapshot(preparation).detached_after_return and then state.returns=1 and then
      surface.host_native=Native_Consumed and then surface.target_return=null and then
      not Guiyom.Display.is_valid(surface.target_hold) and then resource.native_handle=System.Null_Address,
      "Role, common native and target receipts all settle before external detach");
    require(state.retirements=(if expected_roles=0 then 0 elsif selected in Role_Retire_Retained |
      Role_Retire_Retained_Throw then 2 else 1),"Exact role retirement cardinality");
    require(assigned_error=(selected in Role_Assign_Throw | Role_No_Acq_Throw | Role_Assign_Retained |
      Role_Assign_Retained_Throw | Role_Common_Fault | Role_Proxy_Fault | Role_Listener_Fault |
      Role_Current_Empty | Role_Stale_Acquired | Role_Assign_Stop | Role_Assign_Destroy) and then
      retired_error=(selected in Role_Retire_Retained_Throw | Role_Retire_Consumed_Throw),
      "All primary failures independently observed");
    if selected=Role_Selected then
      begin_turn;
      require(role_request(host.fixture)=0,"Fresh request after exact old-role settlement");
      successor(False);end_turn;
    end if;
    if not state.logical_destroyed then
      window.destroy; -- Invalidate ordinary Create without reporting Window_Realized.
    else
      require(selected in Role_Qualifier_Destroy | Role_Assign_Destroy and then
        state.assignments=(if selected=Role_Qualifier_Destroy then 0 else 1) and then
        state.retirements=(if selected=Role_Qualifier_Destroy then 0 else 1) and then state.returns=1,
        "Logical-destroy callback finishes exact acquired target cleanup once");
    end if;
    for opportunity in 1..8 loop
      exit when host_ready(Interfaces.C.int(host.fd),0)=0;work;
    end loop;
    require(Context_Access(host.port.ctx).deferred_resources.count=0,"Existing owner reclaims local common/Surface/Resource");
    if selected=Role_Terminal_Live then
      require(observer_snapshot(observer,native_expected,observed_native_consumed,native_disconnects,native_failures)=0 and then
        native_expected=2 and then observed_native_consumed=2 and then native_disconnects=0 and then native_failures=0,
        "Terminal role and surface consumed exactly once without disconnect");
      require(flush_barrier(host.fixture,stats_after)=0 and then role_terminal_verify(host.fixture)=0,
        "Server FIFO sees no protocol destructors for terminal local consumption");
      require(observer_end(observer)=0,"Native observation ends after all tracked calls return");
      observer:=System.Null_Address;
    elsif selected/=Role_Connection_Lost then
      if not HB.snapshot(host.port).native_settled then begin_turn;end if;
      require(host_sync(host.fixture)>=0,"Destructors observed before host disconnect");
      observe;earlier:=observed;
      require(role_dispatch(host.fixture,1)>=0,"Discard queued late events after native destruction");
      observe;require(observed.role_callbacks=earlier.role_callbacks,
        "Retired proxy cannot deliver its queued late rectangle");
      require(role_control(host.fixture,7)=0,"Host original surface remains usable after candidate free");
      command(host,'E',stats_after);
      require(host_sync(host.fixture)>=0,"Host callbacks survive candidate free");
      observe;
      require(observed.host_surface_callbacks=earlier.host_surface_callbacks+1 and then
        observed.host_pointer_callbacks=earlier.host_pointer_callbacks+1,
        "Original host callbacks remain usable after candidate reclamation");
      require(role_verify(host.fixture,expected_surfaces,expected_roles)=0,
        "Exact role destroy request precedes matching surface destroy, zero commits, original host surface live");
      command(host,'S',stats_after);
      require(stats_after.pool_live=0 and then stats_after.buffer_live=0 and then stats_after.keyboards=0,
        "Role-only operation allocates no buffer or keyboard focus grab");
      if not HB.snapshot(host.port).native_settled then end_turn;end if;
    end if;
    if HB.snapshot(host.port).phase=Host_Running then HB.request_stop(host.port);HB.progress_after_return(host.port);end if;
    for opportunity in 1..8 loop
      exit when HB.snapshot(host.port).native_settled;work;
    end loop;
    require(HB.snapshot(host.port).native_settled,"Role binding native stop settles");
    host.source_live:=False;host.work:=null;host.data:=System.Null_Address;
    HB.acknowledge_removal(host.port,(identity,True,True,False));
    Guiyom.Session.finalize(session);
    okay(Guiyom.Runtime.shutdown(runtime));okay(Guiyom.Runtime.finalize(runtime));
    okay(PF.finalize(profile));okay(destroy_provider(owner));
    host_close(host.fixture);if second_fixture/=System.Null_Address then host_close(second_fixture);end if;
    Ada.Text_IO.Put_Line("PASS borrowed-role " & Role_Case'Image(selected) & Natural'Image(fault));
  exception when failure:others=>
    Ada.Text_IO.Put_Line("FAIL borrowed-role " & Role_Case'Image(selected) & " " &
      Ada.Exceptions.Exception_Information(failure));
    Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(87);
  end run_role_case;
  function content_current(f:System.Address;epoch,request:Interfaces.Unsigned_64;
    native:System.Address) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_content_fixture_current";
  function qualify_content_for_test(key:Host_Target_Key;token:System.Address)
    return Host_Target_Qualification is
    use type Guiyom.Window_Control.Control_Revision;
    state:constant Role_Conversions.Object_Pointer:=Role_Conversions.To_Pointer(token);
    native:System.Address:=System.Null_Address;
    value:Interfaces.C.int;
    commit_ready:Boolean:=False;
  begin
    require(key=state.key,"Exact content qualifier host key");
    if state.surface/=null and then Guiyom.Display.is_valid(state.surface.target_hold) then
      native:=state.surface.target_hold.res.native_handle;
    end if;
    value:=content_current(state.host.fixture,key.activation_epoch,key.request,native);
    state.content_qualifications:=state.content_qualifications+1;
    case state.construction_qualifier is
      when Construction_Qualifier_Normal=>null;
      when Construction_Qualifier_Throw=>
        raise Role_Error with "original construction qualifier failure";
      when Construction_Qualifier_Stale=>return Stale;
      when Construction_Qualifier_Unsupported=>return Unsupported;
      when Construction_Qualifier_Reentry=>
        declare refused:Boolean:=False;begin
          begin
            declare nested:HB.Creation_View:=HB.borrow_creation_qualification
              (state.host.port,state.construction_turn.all,state.construction_preparation.all);
              pragma Unreferenced(nested);begin null;end;
          exception when Program_Error=>refused:=True;end;
          require(refused and then HB.snapshot(state.host.port).operation_borrowed,
            "Qualifier reentry cannot issue another view or release the outer operation");
          state.construction_reentries:=state.construction_reentries+1;
        end;
    end case;
    if state.surface/=null and then state.content_fault_actions=0 and then
       state.content_fault in Content_Commit_Stop..Content_Commit_Destroy and then
       state.surface.host_input_revision/=0 and then state.surface.visible_requested and then
       Guiyom.Display.creation_state(state.surface.target_hold)=Guiyom.Display.Creation_Completed
    then
      for cache of state.surface.cache loop
        commit_ready:=commit_ready or else cache.initialized;
      end loop;
    end if;
    if (state.content_qualifications=state.content_trigger and then state.content_fault in
        Content_Qualifier_Stop|Content_Qualifier_Close|Content_Qualifier_Destroy) or else commit_ready
    then
      require(value=0,"Content qualifier Current before deliberate callback revocation");
      state.content_fault_actions:=state.content_fault_actions+1;
      case state.content_fault is
        when Content_Qualifier_Stop|Content_Commit_Stop=>HB.request_stop(state.host.port);
        when Content_Qualifier_Close|Content_Commit_Close=>state.surface.admission_closed:=Guiyom.Display.Resource_Pool.Admission_Flag'(True);
        when Content_Qualifier_Destroy|Content_Commit_Destroy=>state.content_window.all.destroy;
        when others=>raise Program_Error;
      end case;
    end if;
    return (if value=0 then Current elsif value=1 then Stale else Unsupported);
  end qualify_content_for_test;

  procedure assign_content_for_test(key:Host_Target_Key;token,surface:System.Address;
    queue:Host_Queue_Selection;receipt:in out Host_Role_Assignment_Receipt;
    qualification:out Host_Target_Qualification) is
    state:constant Role_Conversions.Object_Pointer:=Role_Conversions.To_Pointer(token);
  begin
    assign_role_for_test(key,token,surface,queue,receipt,qualification);
    if state.content_fault in Content_Assign_Stop|Content_Assign_Close|Content_Assign_Destroy then
      require(receipt.result=Role_Acquired and then qualification=Current,
        "Real acquired role receipt precedes content assign callback revocation");
      state.content_fault_actions:=state.content_fault_actions+1;
      case state.content_fault is
        when Content_Assign_Stop=>HB.request_stop(state.host.port);
        when Content_Assign_Close=>state.surface.admission_closed:=Guiyom.Display.Resource_Pool.Admission_Flag'(True);
        when Content_Assign_Destroy=>state.content_window.all.destroy;
        when others=>raise Program_Error;
      end case;
    end if;
  end assign_content_for_test;

  -- C2b4 private content experiment: deliberately no menu/public API claim.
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

  type Content_Widget is new Guiyom.Widget.Object with null record;
  overriding function on_measure(self:in out Content_Widget;constraints:Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result;
  overriding procedure on_draw(self:in out Content_Widget;batch:in out Guiyom.Render_Commands.Batch);
  overriding function on_measure(self:in out Content_Widget;constraints:Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result is
    pragma Unreferenced(self,constraints);
  begin return (minimum=>(64,48),preferred=>(64,48));end on_measure;
  overriding procedure on_draw(self:in out Content_Widget;batch:in out Guiyom.Render_Commands.Batch) is
    pragma Unreferenced(self);
  begin
    -- Opaque white has the same 0xffffffff word in protocol ARGB8888 on
    -- either endian host; this is not an assumption about Skia N32 order.
    batch.commands.Append(Guiyom.Render_Commands.Command'
      (action=>Guiyom.Render_Commands.Clear,clear_color=>Guiyom.COLOR_WHITE));
  end on_draw;
  type Content_Counts is array(Guiyom.Events.Event_Type) of Natural;
  package Content_Count_Conversions is new System.Address_To_Access_Conversions(Content_Counts);
  function content_event(sender:access Guiyom.Widget.Object'Class;
    ev:access constant Guiyom.Events.Event;data:System.Address) return Boolean is
    pragma Unreferenced(sender);
    use type Guiyom.Events.Event_Source;
    use type Guiyom.Window_Control.Control_Revision;
    counts:constant Content_Count_Conversions.Object_Pointer:=Content_Count_Conversions.To_Pointer(data);
  begin
    if ev.kind in Guiyom.Events.Mouse_Enter | Guiyom.Events.Mouse_Leave and then
       ev.source=Guiyom.Events.Synthetic_Input
    then
      -- Window_Impl.update_hover_target and hover retirement publish local
      -- child hover transitions with Event defaults. These are not native
      -- ingress, and legitimate Hide/destroy cleanup can publish Leave.
      -- Exclude ONLY this documented pair from the native delivery counter.
      require(ev.presentation_revision=0,"Local hover notification has no native epoch");
      return False;
    end if;
    require(ev.source=Guiyom.Events.Native_Input and then ev.presentation_revision/=0,
      "Content listener sees native qualified pointer epoch: " & Guiyom.Events.Event_Type'Image(ev.kind) & " " & Guiyom.Events.Event_Source'Image(ev.source) & Guiyom.Window_Control.Control_Revision'Image(ev.presentation_revision));
    counts(ev.kind):=counts(ev.kind)+1;return False;
  end content_event;

  type Content_Control_Case is (Content_Normal,Content_First_Show,Content_Newer_Show,Content_Nonunit_Scale);
  procedure run_content_case(campaign:in out Campaign_Owner;selected_queue:Boolean;successor:Boolean:=False;
    controls:Content_Control_Case:=Content_Normal;qualified:Boolean:=False) is
    use type Interfaces.Unsigned_32;
    use type Guiyom.Widget.Window.Handle;
    use type Guiyom.Display.Resource_Pool.Preparation_Disposition;
    use type Guiyom.Display_Commands.Command_Access;
    use type Guiyom.Display_Commands.Kind;
    use type Guiyom.Window_Control.Control_Revision;
    package HT renames Guiyom.Display.Wayland.Host_Binding.Tester;
    host:aliased Host_State;
    state:aliased Role_Test_State;
    preparation:aliased HB.Prepared_Target;
    window:Guiyom.Widget.Window.Handle:=Guiyom.Widget.Window.NULL_HANDLE;
    runtime:aliased Guiyom.Runtime.Context;
    session:aliased Guiyom.Session.Context;
    owner:Provider_Owner;profile:PF.Context;turn:aliased HB.Turn;identity:Host_Identity;
    role:Role_Observation;observed:Content_Observation;
    counts:aliased Content_Counts:=[others=>0];before:Content_Counts;
    surface:Surface_Context_Access;id,instance:Interfaces.Unsigned_32:=0;
    next_state:aliased Role_Test_State;
    next_preparation:aliased HB.Prepared_Target;
    next_window:Guiyom.Widget.Window.Handle:=Guiyom.Widget.Window.NULL_HANDLE;
    next_surface:Surface_Context_Access;
    next_counts:aliased Content_Counts:=[others=>0];
    next_id,next_instance:Interfaces.Unsigned_32:=0;
    next_presented:Boolean:=False;
    rejected_revision:Guiyom.Window_Control.Control_Revision:=0;
    commits_before_close:Interfaces.Unsigned_32:=0;
    wire_stats:Stats;
    procedure begin_turn is
    begin require(HB.try_begin_turn(host.port,HB.snapshot(host.port).phase=Host_Returned_Stop,turn),
      "Content exact owner Turn");end begin_turn;
    procedure end_turn is
    begin HB.end_turn(turn);HB.progress_after_return(host.port);end end_turn;
    -- Deliberately malformed/replayed inert values enter the production
    -- command executor under a genuine Turn and receipt operation borrow.
    -- This is not a public setter or a replacement native event loop.
    procedure execute_fixture(cmd:not null access constant Guiyom.Display_Commands.Command) is
      borrowed:Boolean:=False;
    begin
      begin_turn;
      Context_Access(host.port.ctx).borrowed_host.receipt.value.try_borrow_operation(False,borrowed);
      require(borrowed,"Fixture command owns exact host operation");
      begin
        Guiyom.Display.Command_Execution.execute(cmd,Context_Access(host.port.ctx).all);
      exception when others=>
        Context_Access(host.port.ctx).borrowed_host.receipt.value.return_operation;end_turn;raise;
      end;
      Context_Access(host.port.ctx).borrowed_host.receipt.value.return_operation;end_turn;
    end execute_fixture;
    procedure drain_fixture(reject_show:Boolean:=False) is
      cmd:Guiyom.Display_Commands.Command_Access;
      found:Boolean;shows:Natural:=0;
    begin
      ST.publish_control_commands_for_test(session);
      for attempt in 1..32 loop
        ST.take_control_command_for_test(session,cmd,found);
        exit when not found;
        if cmd/=null then
          begin
            if reject_show and then cmd.kind=Guiyom.Display_Commands.Show_Window then
              shows:=shows+1;rejected_revision:=cmd.show_window.revision;
              cmd.show_window.content_readiness:=(required=>True,others=><>);
            end if;
            execute_fixture(cmd);
          exception when others=>Guiyom.Display_Commands.release(cmd);raise;end;
          Guiyom.Display_Commands.release(cmd);
        end if;
        require(attempt<32,"Bounded fixture command drain");
      end loop;
      if reject_show then require(shows=1,"One actual Session Show rejected by strict readiness");end if;
    end drain_fixture;
    procedure control(operation:Interfaces.Unsigned_32) is
      q:Content_Request;
    begin q.operation:=operation;q.surface_id:=id;q.surface_instance:=instance;
      require(content_control(host.fixture,q,observed)=0,"Typed exact content fixture reply");
      if instance=0 then instance:=observed.surface_instance;end if;
    end control;
    procedure compose(widget:Guiyom.Widget.Widget_Access;size:in out Guiyom.Size) is
      child:constant Guiyom.Widget.Widget_Access:=new Content_Widget;
    begin
      size:=(64,48);widget.add_child(child);
      for event in Guiyom.Events.Mouse_Button_Press..Guiyom.Events.Mouse_Leave loop
        child.add_listener(event,content_event'access,counts'Address);
      end loop;
    end compose;
    procedure compose_next(widget:Guiyom.Widget.Widget_Access;size:in out Guiyom.Size) is
      child:constant Guiyom.Widget.Widget_Access:=new Content_Widget;
    begin
      size:=(64,48);widget.add_child(child);
      for event in Guiyom.Events.Mouse_Button_Press..Guiyom.Events.Mouse_Leave loop
        child.add_listener(event,content_event'access,next_counts'Address);
      end loop;
    end compose_next;
    procedure create_through_qualification is
      package WC renames Guiyom.Widget.Window.Construction;
      subtype Qualification is Guiyom.Widget.Window.Creation_Qualification;
      type Rejection_Kind is (Contract_Error, Extent_Error, Policy_Error);
      compose_calls:Natural:=0;
      wrong_session:aliased Guiyom.Session.Context;
      default_qualification:Qualification;
      other_turn:aliased HB.Turn;
      wrong_port:aliased HB.Port;
      empty_target,wrong_target,role_target:aliased HB.Prepared_Target;
      wrong_key:HB.Target_Key:=state.key;
      procedure forbidden_compose(widget:Guiyom.Widget.Widget_Access;size:in out Guiyom.Size) is
        pragma Unreferenced(widget,size);
      begin compose_calls:=compose_calls+1;end forbidden_compose;
      procedure reject(view:in out Qualification'Class;kind:Rejection_Kind:=Contract_Error;
        extent:Guiyom.Size:=(64,48);
        policy:Guiyom.Window_Creation_Policy:=(role=>Guiyom.Non_Activating_Auxiliary_Window);
        context:not null Guiyom.Session.Context_Access:=session'Unchecked_Access) is
        rejected:Boolean:=False;
        unexpected:Guiyom.Widget.Window.Handle:=Guiyom.Widget.Window.NULL_HANDLE;
      begin
        begin
          unexpected:=WC.create_qualified(view,context,extent,"Rejected qualification",policy,
            forbidden_compose'access);
        exception
          when Program_Error=>rejected:=kind=Contract_Error;
          when Constraint_Error=>rejected:=kind=Extent_Error;
          when Guiyom.Widget.Window.Unsupported_Creation_Policy=>rejected:=kind=Policy_Error;
        end;
        require(rejected and then unexpected=Guiyom.Widget.Window.NULL_HANDLE and then compose_calls=0,
          "Qualification rejects before composition and Window publication");
      end reject;
    begin
      reject(default_qualification);
      for selected in Construction_Qualifier_Throw..Construction_Qualifier_Unsupported loop
        declare
          failed_state:aliased Role_Test_State;
          failed_target:aliased HB.Prepared_Target;
          failed_window:Guiyom.Widget.Window.Handle:=Guiyom.Widget.Window.NULL_HANDLE;
          caught:Boolean:=False;
        begin
          failed_state.host:=host'Unchecked_Access;failed_state.selected:=Role_Selected;
          failed_state.key:=(state.key.identity,900+Interfaces.Unsigned_64(Construction_Qualifier_Case'Pos(selected)),
            state.key.activation_epoch,state.key.request);
          failed_state.construction_qualifier:=selected;
          HB.prepare_content_target(failed_target,failed_state.key,failed_state'Address,return_role_target'access,
            qualify_content_for_test'access,assign_role_for_test'access,retire_role_for_test'access,(64,48));
          declare view:HB.Creation_View:=HB.borrow_creation_qualification(host.port,turn,failed_target);begin
            begin
              failed_window:=WC.create_qualified(view,session'Unchecked_Access,(64,48),
                "Qualifier failure",(role=>Guiyom.Non_Activating_Auxiliary_Window),forbidden_compose'access);
            exception
              when failure:Role_Error=>
                require(selected=Construction_Qualifier_Throw and then
                  Ada.Exceptions.Exception_Message(failure)="original construction qualifier failure",
                  "Original native qualifier exception is preserved");caught:=True;
              when HB.Target_Unavailable=>caught:=selected=Construction_Qualifier_Stale;
              when Guiyom.Widget.Window.Unsupported_Creation_Policy=>
                caught:=selected=Construction_Qualifier_Unsupported;
            end;
          end;
          require(caught and then failed_window.is_null and then compose_calls=0 and then
            failed_state.content_qualifications=1 and then failed_state.assignments=0 and then
            HB.snapshot(failed_target).allocation=Guiyom.Display.Resource_Pool.Empty and then
            not HB.snapshot(host.port).operation_borrowed and then HB.snapshot(host.port).phase=Host_Running,
            "Qualifier failure returns operation and leaves exact preparation caller-owned");
          require(Boolean(HT.surface(failed_target).admission_closed)=
            (selected/=Construction_Qualifier_Throw),"Stale/Unsupported close target; foreign throw preserves actual state");
          HB.cancel_unadopted_target(failed_target);
        end;
      end loop;
      declare stale:HB.Creation_View:=HB.borrow_creation_qualification(host.port,turn,preparation);begin
        end_turn;begin_turn;
        reject(stale);
        require(not HB.snapshot(host.port).operation_borrowed and then
          HB.snapshot(preparation).allocation=Guiyom.Display.Resource_Pool.Empty,
          "Actual captured view rejects same-storage Turn reuse without target consumption");
      end;
      declare stale:HB.Creation_View:=HB.borrow_creation_qualification(host.port,turn,preparation);begin
        end_turn;
        require(HB.try_begin_turn(host.port,False,other_turn),"Replacement Turn in different storage");
        reject(stale);
        require(HB.snapshot(host.port).turn_active and then not HB.snapshot(host.port).operation_borrowed,
          "Stale captured view cannot consume different-storage replacement Turn");
        HB.end_turn(other_turn);HB.progress_after_return(host.port);begin_turn;
      end;
      declare rejected:Boolean:=False;begin
        begin
          declare invalid:HB.Creation_View:=HB.borrow_creation_qualification(wrong_port,turn,preparation);
            pragma Unreferenced(invalid);begin null;end;
        exception when Program_Error=>rejected:=True;end;
        require(rejected,"Invalid Port cannot issue a construction view");
      end;
      declare rejected:Boolean:=False;begin
        begin
          declare invalid:HB.Creation_View:=HB.borrow_creation_qualification(host.port,other_turn,preparation);
            pragma Unreferenced(invalid);begin null;end;
        exception when Program_Error=>rejected:=True;end;
        require(rejected,"Ended Turn cannot issue a construction view");
      end;
      declare view:HB.Creation_View:=HB.borrow_creation_qualification(host.port,turn,empty_target);begin
        reject(view);
      end;
      wrong_key.identity.binding:=wrong_key.identity.binding+1;
      HB.prepare_content_target(wrong_target,wrong_key,state'Address,return_role_target'access,
        qualify_content_for_test'access,assign_role_for_test'access,retire_role_for_test'access,(64,48));
      declare view:HB.Creation_View:=HB.borrow_creation_qualification(host.port,turn,wrong_target);begin
        reject(view);
      end;
      HB.cancel_unadopted_target(wrong_target);
      HB.prepare_target(role_target,state.key,state'Address,return_role_target'access,
        qualify_content_for_test'access,assign_role_for_test'access,retire_role_for_test'access);
      declare view:HB.Creation_View:=HB.borrow_creation_qualification(host.port,turn,role_target);begin
        reject(view,Policy_Error);
      end;
      HB.cancel_unadopted_target(role_target);
      declare
        view:HB.Creation_View:=HB.borrow_creation_qualification(host.port,turn,preparation);
        procedure compose_once(widget:Guiyom.Widget.Widget_Access;size:in out Guiyom.Size) is
        begin
          reject(view);
          require(HB.snapshot(host.port).operation_borrowed,
            "Nested qualified constructor cannot release the outer operation");
          compose_calls:=compose_calls+1;
          compose(widget,size);
        end compose_once;
      begin
        reject(view,context=>wrong_session'Unchecked_Access);
        reject(view,Extent_Error,extent=>(65,48));
        reject(view,Policy_Error,policy=>Guiyom.DEFAULT_WINDOW_CREATION_POLICY);
        require(state.content_qualifications=0 and then state.assignments=0 and then
          HB.snapshot(preparation).allocation=Guiyom.Display.Resource_Pool.Empty and then
          not HB.snapshot(host.port).operation_borrowed,
          "All bridge preflight failures leave native qualifier and preparation untouched");
        state.construction_qualifier:=Construction_Qualifier_Reentry;
        state.construction_turn:=turn'Unchecked_Access;
        state.construction_preparation:=preparation'Unchecked_Access;
        window:=WC.create_qualified(view,session'Unchecked_Access,(64,48),
          "Qualified borrowed content",(role=>Guiyom.Non_Activating_Auxiliary_Window),compose_once'access);
        state.construction_qualifier:=Construction_Qualifier_Normal;
        state.construction_turn:=null;state.construction_preparation:=null;
        require(state.construction_reentries=1,"Exactly one foreign qualifier reentry is rejected");
        require(compose_calls=1 and then state.content_qualifications=1 and then
          not HB.snapshot(host.port).operation_borrowed,
          "One complete constructor owns qualification, composition and operation settlement");
        compose_calls:=0;
        reject(view);
        require(state.content_qualifications=1,"Spent view cannot requalify its consumed target");
      end;
    end create_through_qualification;
    procedure pump(dispatch_selected:Boolean:=True;retire:Boolean:=False) is
    begin
      ST.process_event_queue_opportunity_for_test(session);
      ST.publish_control_commands_for_test(session);
      begin_turn;
      if HB.snapshot(host.port).phase=Host_Running then host.work(host.data);
      else HB.progress_retirement(host.port,turn);end if;
      if retire and then not HB.snapshot(preparation).detached_after_return then
        HB.progress_target_retirement(host.port,turn,preparation,state.key);
      end if;
      require(host_sync(host.fixture)>=0,"Host alone reads/dispatches default queue");
      if selected_queue and dispatch_selected then
        require(role_dispatch(host.fixture,1)>=0,"Host alone dispatches selected pending queue");
      end if;
      end_turn;
    end pump;
  begin
    require(Content_Request'Size=32*8 and then Content_Observation'Size=88*8,
      "Exact typed content transport ABI");
    host.fixture:=role_open((if selected_queue then 1 else 0));
    require(host.fixture/=System.Null_Address,"Content existing synthetic host");
    host.session:=session'Unchecked_Access;
    campaign.next_identity:=campaign.next_identity+1;
    identity:=(host'Address,campaign.next_identity,campaign.next_identity);
    require(content_format(host.fixture)=1,"Host actually observed ARGB8888 advertisement");
    declare q:Content_Request;begin
      q.width:=64;q.height:=48;q.pixel:=16#ffffffff#;
      require(content_control(host.fixture,q,observed)=0,"Bounded content delayed-release setup");
    end;
    okay(HB.create_provider(owner,host_display(host.fixture),host_seat(host.fixture),identity,
      install'access,host.port,role_compositor(host.fixture),
      (if selected_queue then (Supplied_Queue,role_queue(host.fixture)) else (kind=>Default_Queue)),
      shm=>content_shm(host.fixture),shm_argb8888_observed=>True));
    okay(PF.initialize(profile));
    okay(Guiyom.Runtime.initialize(runtime,get_provider(owner),PF.get_profile(profile)));
    Guiyom.Session.initialize(session,runtime);
    begin_turn;
    require(role_control(host.fixture,1)=0 and then role_control(host.fixture,2)=0 and then
      host_sync(host.fixture)>=0 and then role_request(host.fixture)=0 and then
      role_snapshot(host.fixture,role)=0,"Actual activation/done/request");
    state.host:=host'Unchecked_Access;state.selected:=Role_Selected;
    state.key:=(identity,73,role.epoch,role.request);
    HB.prepare_content_target(preparation,state.key,state'Address,return_role_target'access,
      qualify_content_for_test'access,assign_role_for_test'access,retire_role_for_test'access,(64,48));
    if qualified then create_through_qualification;
    else
      window:=HB.create_prepared_window(host.port,turn,preparation,session'Unchecked_Access,
        "Private borrowed content",compose'access);
    end if;
    surface:=HT.surface(preparation);state.surface:=surface;
    end_turn;
    if controls=Content_First_Show then
      -- Real ordinary Create/configuration while the Window remains logically
      -- hidden. No initial Show epoch may be manufactured by recovery/Hide.
      for attempt in 1..32 loop
        pump;exit when Guiyom.Display.creation_state(surface.target_hold)=Guiyom.Display.Creation_Completed;
      end loop;
      require(Guiyom.Display.creation_state(surface.target_hold)=Guiyom.Display.Creation_Completed and then
        surface.host_input_revision=0 and then not Boolean(surface.admission_closed),"Initially hidden exact content creation");
      id:=content_surface_id(HT.resource(preparation).native_handle);control(1);
      require(observed.commits=0,"Hidden native creation has no content commit");
      declare
        snapshot:Guiyom.Display_Commands.Command_Access:=new Guiyom.Display_Commands.Command
          (Guiyom.Display_Commands.Snapshot_Recovery);
      begin
        snapshot.system_snapshot.count:=1;snapshot.system_snapshot.snapshot_id:=1;
        Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test(window,snapshot.system_snapshot.windows(1));
        require(not snapshot.system_snapshot.windows(1).is_visible,"Actual logical hidden snapshot");
        begin execute_fixture(snapshot);
        exception when others=>Guiyom.Display_Commands.release(snapshot);raise;end;
        Guiyom.Display_Commands.release(snapshot);
      end;
      require(surface.host_input_revision=0 and then not Boolean(surface.admission_closed) and then
        not surface.visible_requested,"Initial equal-revision recovery Hide is nonterminal");
      declare
        cmd:aliased Guiyom.Display_Commands.Command:=(kind=>Guiyom.Display_Commands.Apply_Window_Size_Control,
          size_control=>(handle=>HT.handle(preparation),others=><>));
        rejected:Boolean:=False;
      begin
        -- Valid control shape, unsupported nondefault payload at revision zero:
        -- minimum1 is valid with an unbounded maximum. It must reach backend
        -- rejection, not be mistaken for default solely by the zero revision.
        cmd.size_control.limits.horizontal.minimum:=1;
        Guiyom.Protocol.Window_Control.validate(cmd.size_control);
        begin execute_fixture(cmd'access);
        exception when failure:Program_Error=>
          require(Ada.Exceptions.Exception_Message(failure)="Wayland host: mutable size control is unsupported",
            "Forged zero-revision payload reaches exact backend rejection");rejected:=True;end;
        require(rejected and then Guiyom.Display.current_size_control_revision(surface.target_hold)=0 and then
          not Boolean(surface.admission_closed) and then not HB.snapshot(host.port).operation_borrowed,
          "Unsupported size state is rejected before acknowledgement with returned borrow");
        cmd.size_control.limits:=Guiyom.DEFAULT_CLIENT_SIZE_LIMITS;cmd.size_control.revision:=7;
        execute_fixture(cmd'access);
        require(Guiyom.Display.current_size_control_revision(surface.target_hold)=7 and then
          surface.logical_width=64 and then surface.logical_height=48 and then
          surface.preferred_scale=Guiyom.UNIT_SCALE and then not Boolean(surface.admission_closed),
          "Nonzero default size snapshot acknowledges absence of mutable request");
        control(1);require(observed.commits=0 and then observed.width=0 and then observed.height=0,
          "Size-only contract checks produce no native content/geometry commit");
      end;
      window.set_visible(True);drain_fixture(reject_show=>True);
      require(rejected_revision/=0 and then surface.host_input_revision=0 and then
        not Boolean(surface.admission_closed) and then not surface.visible_requested,
        "Strict readiness rejection does not capture one-shot input epoch or revoke target");
      window.set_visible(False);drain_fixture;
      require(surface.host_input_revision=0 and then not Boolean(surface.admission_closed),
        "Ordinary Hide after rejected initial Show remains nonterminal");
    end if;
    window.set_visible(True);
    for attempt in 1..2000 loop
      pump;
      if surface.surface_data/=System.Null_Address then
        id:=content_surface_id(HT.resource(preparation).native_handle);control(1);
        exit when observed.commits>0;
      end if;
      delay 0.001;
    end loop;
    require(id/=0 and then observed.commits>0 and then observed.held>0 and then
      observed.width=64 and then observed.height=48 and then observed.stride=256 and then
      observed.format=0 and then observed.pixels_checked=64*48 and then observed.pixel=16#ffffffff# and then
      observed.surface_live=1 and then observed.role_live=1,
      "Ordinary Create/configuration/Renderer/present yields actual exact SHM pixels");
    if controls/=Content_Normal then
      declare
        epoch:constant Guiyom.Window_Control.Control_Revision:=surface.host_input_revision;
        qualifiers:constant Natural:=state.content_qualifications;
        commits:constant Interfaces.Unsigned_32:=observed.commits;
        cmd:aliased Guiyom.Display_Commands.Command:=(kind=>Guiyom.Display_Commands.Show_Window,
          show_window=>(handle=>HT.handle(preparation),revision=>epoch,activation_mode=>Guiyom.No_Activate,others=><>));
      begin
        require(epoch/=0 and then (controls/=Content_First_Show or else epoch>rejected_revision),
          "First admitted Show, not earlier rejected revision, fixes input epoch");
        execute_fixture(cmd'access);control(1);
        require(surface.host_input_revision=epoch and then state.content_qualifications=qualifiers and then
          state.assignments=1 and then observed.commits=commits and then not Boolean(surface.admission_closed),
          "Same-revision Show replay is idempotent without requalification/acquisition/commit");
      end;
    end if;
    begin_turn;control(2);end_turn;
    for attempt in 1..8 loop pump;end loop;
    require(counts(Guiyom.Events.Mouse_Button_Press)>0 and then
      counts(Guiyom.Events.Mouse_Button_Release)>0 and then counts(Guiyom.Events.Mouse_Motion)>0,
      "Real wire pointer input reaches ordinary Widget routing");
    before:=counts;
    begin_turn;
    if controls=Content_Nonunit_Scale then
      require(selected_queue,"Scale FIFO case retains selected callbacks");
      -- Both server requests use the same serialized fixture channel. Emit
      -- scale2 FIRST, then pointer enter/motion/button/axis; read both without
      -- selected dispatch. The target is still wire-live until that dispatch.
      require(role_control(host.fixture,7)=0,"Queue real scale2 before stale pointer batch");
    end if;
    control(2);
    if selected_queue then
      require(host_sync(host.fixture)>=0,"Queue old native events without selected dispatch");
    end if;
    end_turn;
    if selected_queue then
      ST.process_event_queue_opportunity_for_test(session);
      require(counts=before,"Default roundtrip reads but does not dispatch selected native pointer queue");
    end if;
    control(1);commits_before_close:=observed.commits;
    if controls=Content_Newer_Show then
      declare cmd:aliased Guiyom.Display_Commands.Command:=(kind=>Guiyom.Display_Commands.Show_Window,
        show_window=>(handle=>HT.handle(preparation),revision=>surface.host_input_revision+1,
          activation_mode=>Guiyom.No_Activate,others=><>));
      begin execute_fixture(cmd'access);end;
      require(Boolean(surface.admission_closed) and then HB.snapshot(host.port).phase=Host_Running,
        "Newer Show terminally revokes this target rather than remapping or stopping binding");
    elsif controls=Content_Nonunit_Scale then
      begin_turn;
      require(role_dispatch(host.fixture,1)>=0,
        "Selected FIFO dispatch closes on scale2 before queued old pointer batch");end_turn;
      require(Boolean(surface.admission_closed) and then surface.preferred_scale=Guiyom.UNIT_SCALE and then
        HB.snapshot(host.port).phase=Host_Running,"Nonunit scale closes exact fixed target without applying scale");
    else
      window.set_visible(False);
    end if;
    for attempt in 1..16 loop
      pump(dispatch_selected=>False,retire=>True);control(1);
      exit when observed.surface_live=0 and then observed.role_live=0;
    end loop;
    require(observed.surface_live=0 and then observed.role_live=0 and then observed.detaches>0 and then
      observed.held>0 and then observed.releases=0 and then state.returns=0 and then
      not HB.snapshot(preparation).detached_after_return and then Guiyom.Display.is_valid(surface.target_hold),
      "Role/common consumed but true outstanding buffers retain exact target hold");
    if controls in Content_Newer_Show|Content_Nonunit_Scale then
      require(observed.commits=commits_before_close,"No late content commit after synchronous terminal closure");
    end if;
    -- The native target is terminal; its logical Window is deliberately alive
    -- while old queued input is dispatched below, including the successor case.
    require(Guiyom.Display.creation_state(surface.target_hold)=Guiyom.Display.Creation_Completed,
      "Terminal content admission preserves historical Completed fact");
    if successor then
      require(selected_queue,"Retag chronology requires selected pending queue");
      begin_turn;
      require(role_request(host.fixture)=0 and then role_snapshot(host.fixture,role)=0,
        "Fresh request after old role/common destruction while old buffers remain held");
      next_state.host:=host'Unchecked_Access;next_state.selected:=Role_Selected;
      next_state.key:=(identity,74,role.epoch,role.request);
      HB.prepare_content_target(next_preparation,next_state.key,next_state'Address,return_role_target'access,
        qualify_content_for_test'access,assign_role_for_test'access,retire_role_for_test'access,(64,48));
      next_window:=HB.create_prepared_window(host.port,turn,next_preparation,session'Unchecked_Access,
        "Fresh content successor",compose_next'access);
      next_surface:=HT.surface(next_preparation);next_state.surface:=next_surface;
      end_turn;
      next_window.set_visible(True);
      for attempt in 1..2000 loop
        -- Ordinary commands and Renderer may progress, but no selected native
        -- dispatch: the old enter/motion/button/axis remain genuinely queued.
        pump(dispatch_selected=>False);
        if HT.resource(next_preparation).native_handle/=System.Null_Address then
          next_id:=content_surface_id(HT.resource(next_preparation).native_handle);
          declare q:Content_Request;r:Content_Observation;begin
            q.operation:=1;q.surface_id:=next_id;q.surface_instance:=next_instance;
            require(content_control(host.fixture,q,r)=0,"Exact successor surface instance");
            next_instance:=r.surface_instance;
            next_presented:=r.commits>0;exit when next_presented;
          end;
        end if;
        delay 0.001;
      end loop;
      require(next_presented and then next_id/=0 and then next_instance/=0 and then next_instance/=instance and then
        next_surface.host_input_revision/=0 and then state.returns=0,
        "Distinct fresh presented target admitted while old exact buffer hold survives");
    end if;
    begin_turn;
    if selected_queue then require(role_dispatch(host.fixture,1)>=0,"Dispatch old selected queue after closure/successor");end if;
    end_turn;
    ST.process_event_queue_opportunity_for_test(session);
    require(counts=before and then next_counts=Content_Counts'(others=>0),
      "Closed but logically live old Window rejects queued native input; no successor retag");
    window.destroy;
    begin_turn;
    control(3);end_turn;
    for attempt in 1..32 loop
      pump(retire=>True);exit when HB.snapshot(preparation).detached_after_return;
    end loop;
    ST.process_event_queue_opportunity_for_test(session);
    require(counts=before and then state.returns=1 and then
      HB.snapshot(preparation).detached_after_return,"Late input dropped; real releases settle target exactly once");
    control(1);require(observed.held=0 and then observed.releases>0,"Actual release accounting");
    if qualified then
      begin_turn;
      declare
        spent:HB.Creation_View:=HB.borrow_creation_qualification(host.port,turn,preparation);
        rejected:Boolean:=False;
        duplicate:Guiyom.Widget.Window.Handle:=Guiyom.Widget.Window.NULL_HANDLE;
      begin
        begin
          duplicate:=Guiyom.Widget.Window.Construction.create_qualified
            (spent,session'Unchecked_Access,(64,48),"Detached target",
             (role=>Guiyom.Non_Activating_Auxiliary_Window),compose'access);
        exception when Program_Error=>rejected:=True;end;
        require(rejected and then duplicate=Guiyom.Widget.Window.NULL_HANDLE and then
          state.returns=1 and then not HB.snapshot(host.port).operation_borrowed,
          "Detached target rejects through durable receipt before former surface access");
        HT.require_detached_rejection_before_tag
          (host.port,turn,preparation,session'Unchecked_Access);
      end;
      end_turn;
    end if;
    if successor then
      -- Prove successor routing is live, so zero old delivery is not a vacuous
      -- globally disabled input path. Address exact fixture instance even if
      -- libwayland recycled the old numeric wl_surface object ID.
      declare q:Content_Request;r:Content_Observation;begin
        q.operation:=2;q.surface_id:=next_id;q.surface_instance:=next_instance;
        begin_turn;require(content_control(host.fixture,q,r)=0,"Fresh successor wire pointer batch");end_turn;
        for attempt in 1..8 loop pump;end loop;
        require(next_counts(Guiyom.Events.Mouse_Button_Press)>0 and then
          next_counts(Guiyom.Events.Mouse_Button_Release)>0 and then counts=before,
          "Only genuine successor input routes to successor Widget");
        next_window.set_visible(False);
        for attempt in 1..16 loop
          pump;
          if not HB.snapshot(next_preparation).detached_after_return then
            begin_turn;HB.progress_target_retirement(host.port,turn,next_preparation,next_state.key);end_turn;
          end if;
          q.operation:=1;require(content_control(host.fixture,q,r)=0,"Successor retirement observation");
          exit when r.surface_live=0 and then r.role_live=0;
        end loop;
        require(r.surface_live=0 and then r.role_live=0 and then r.held>0 and then next_state.returns=0,
          "Successor independently retains real buffer release obligation");
        next_window.destroy;
        q.operation:=3;begin_turn;require(content_control(host.fixture,q,r)=0,"Successor true buffer releases");end_turn;
        for attempt in 1..32 loop
          pump;
          if not HB.snapshot(next_preparation).detached_after_return then
            begin_turn;HB.progress_target_retirement(host.port,turn,next_preparation,next_state.key);end_turn;
          end if;
          exit when HB.snapshot(next_preparation).detached_after_return;
        end loop;
        require(next_state.returns=1 and then HB.snapshot(next_preparation).detached_after_return,
          "Successor exactly-once target return after real releases");
      end;
    end if;
    HB.request_stop(host.port);HB.progress_after_return(host.port);
    for attempt in 1..16 loop exit when HB.snapshot(host.port).native_settled;pump;end loop;
    require(HB.snapshot(host.port).native_settled,"Content host stop settles");
    host.source_live:=False;host.work:=null;host.data:=System.Null_Address;
    HB.acknowledge_removal(host.port,(identity,True,True,False));
    Guiyom.Session.finalize(session);
    okay(Guiyom.Runtime.shutdown(runtime));okay(Guiyom.Runtime.finalize(runtime));
    okay(PF.finalize(profile));okay(destroy_provider(owner));
    command(host,'S',wire_stats);
    require(wire_stats.buffer_live=0 and then wire_stats.pool_live=0 and then wire_stats.keyboards=0,
      "No leaked SHM or keyboard grab");
    host_close(host.fixture);
    Ada.Text_IO.Put_Line((if qualified then "PASS borrowed-qualification " else "PASS borrowed-content ") & (if successor then "successor-queued" elsif controls/=Content_Normal then Content_Control_Case'Image(controls)
      elsif selected_queue then "selected" else "default"));
  exception when failure:others=>
    Ada.Text_IO.Put_Line("FAIL borrowed-content " & Ada.Exceptions.Exception_Information(failure));
    Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(87);
  end run_content_case;
  procedure run_content_fault(campaign:in out Campaign_Owner;fault:Content_Fault_Case;
    destroy_before_work:Boolean:=False) is
    use type Interfaces.Unsigned_32;
    package HT renames Guiyom.Display.Wayland.Host_Binding.Tester;
    host:aliased Host_State;state,survivor:aliased Role_Test_State;
    preparation,next_preparation:aliased HB.Prepared_Target;
    window:aliased Guiyom.Widget.Window.Handle:=Guiyom.Widget.Window.NULL_HANDLE;
    next_window:Guiyom.Widget.Window.Handle:=Guiyom.Widget.Window.NULL_HANDLE;
    runtime:aliased Guiyom.Runtime.Context;session:aliased Guiyom.Session.Context;
    owner:Provider_Owner;profile:PF.Context;turn:HB.Turn;identity:Host_Identity;
    role:Role_Observation;before,after:Stats;
    stopped:constant Boolean:=fault in Content_Qualifier_Stop|Content_Assign_Stop|Content_Commit_Stop;
    at_commit:constant Boolean:=fault in Content_Commit_Stop..Content_Commit_Destroy;
    assigned:constant Boolean:=fault in Content_Assign_Stop|Content_Assign_Close|Content_Assign_Destroy|
      Content_Commit_Stop|Content_Commit_Close|Content_Commit_Destroy;
    q:Content_Request;r:Content_Observation;
    early_lease:Guiyom.Display.Resource_Lease;
    procedure begin_turn is
    begin require(HB.try_begin_turn(host.port,HB.snapshot(host.port).phase=Host_Returned_Stop,turn),
      "Content fault exact owner Turn");end begin_turn;
    procedure end_turn is
    begin HB.end_turn(turn);HB.progress_after_return(host.port);end end_turn;
    procedure compose(widget:Guiyom.Widget.Widget_Access;size:in out Guiyom.Size) is
    begin size:=(64,48);widget.add_child(new Content_Widget);end compose;
    procedure work is
    begin
      ST.process_event_queue_opportunity_for_test(session);
      ST.publish_control_commands_for_test(session);
      begin_turn;
      if HB.snapshot(host.port).phase=Host_Running then host.work(host.data);
      else HB.progress_retirement(host.port,turn);end if;
      require(host_sync(host.fixture)>=0 and then role_dispatch(host.fixture,1)>=0,
        "Content fault host-only native dispatch");end_turn;
    end work;
  begin
    require((destroy_before_work and then fault=Content_No_Fault) or else
      (not destroy_before_work and then fault/=Content_No_Fault),"Exact content regression mode");
    host.fixture:=role_open(1);require(host.fixture/=System.Null_Address,"Content fault fixture");
    host.session:=session'Unchecked_Access;campaign.next_identity:=campaign.next_identity+1;
    identity:=(host'Address,campaign.next_identity,campaign.next_identity);
    q.width:=64;q.height:=48;q.pixel:=16#ffffffff#;
    require(content_control(host.fixture,q,r)=0,"Content fault mode");
    okay(HB.create_provider(owner,host_display(host.fixture),host_seat(host.fixture),identity,
      install'access,host.port,role_compositor(host.fixture),(Supplied_Queue,role_queue(host.fixture)),
      shm=>content_shm(host.fixture),shm_argb8888_observed=>content_format(host.fixture)=1));
    okay(PF.initialize(profile));okay(Guiyom.Runtime.initialize(runtime,get_provider(owner),PF.get_profile(profile)));
    Guiyom.Session.initialize(session,runtime);
    begin_turn;
    require(role_control(host.fixture,1)=0 and then role_control(host.fixture,2)=0 and then
      host_sync(host.fixture)>=0 and then role_request(host.fixture)=0 and then role_snapshot(host.fixture,role)=0,
      "Content fault real activation");
    state.host:=host'Unchecked_Access;state.selected:=Role_Selected;
    state.key:=(identity,75,role.epoch,role.request);
    state.content_fault:=fault;state.content_trigger:=2;state.content_window:=window'Unchecked_Access;
    HB.prepare_content_target(preparation,state.key,state'Address,return_role_target'access,
      qualify_content_for_test'access,assign_content_for_test'access,retire_role_for_test'access,(64,48));
    window:=HB.create_prepared_window(host.port,turn,preparation,session'Unchecked_Access,
      "Content callback revocation",compose'access);
    state.surface:=HT.surface(preparation);
    require(state.content_qualifications=1 and then state.content_fault_actions=0,
      "Construction qualification precedes armed native Create callback");
    command(host,'S',before);
    if destroy_before_work then
      -- Observe the exact physical Resource across logical retirement. This
      -- real lease grants no current admission and prevents address reuse.
      Context_Access(host.port.ctx).acquire_resource_lease(HT.handle(preparation),early_lease);
      require(Guiyom.Display.is_valid(early_lease) and then early_lease.res.creation_attempt=0 and then
        early_lease.res.renderer=null and then state.returns=0,"Prepared resource before any host.work");
      -- Do not withdraw queued Create. The ordinary Session still publishes
      -- Create followed by Destroy; the real consumer must drop stale Create.
      window.destroy;
      require(not HB.snapshot(preparation).detached_after_return and then state.returns=0 and then
        state.assignments=0,"Logical destroy cannot consume target before actual outer return");
    end if;
    end_turn;
    if not destroy_before_work then window.set_visible(True);end if;
    ST.publish_control_commands_for_test(session);
    begin_turn;
    begin host.work(host.data);
    exception when External_Failure=>require(stopped,"Only deliberate stop may propagate External_Failure");end;
    if at_commit and then state.content_fault_actions=0 then
      end_turn;
      for attempt in 1..2000 loop
        work;exit when state.content_fault_actions=1;delay 0.001;
      end loop;
      begin_turn;
    end if;
    require(not HB.snapshot(host.port).operation_borrowed,
      "Callback revocation returns exact operation borrow");
    require(host_sync(host.fixture)>=0,"Observe callback acquisition cardinality");
    command(host,'S',after);end_turn;
    if destroy_before_work then
      require(state.content_fault_actions=0 and then state.content_qualifications=1 and then
        state.assignments=0 and then state.retirements=0 and then
        early_lease.res.creation_attempt=0 and then early_lease.res.renderer=null and then
        early_lease.res.native_handle=System.Null_Address and then
        after.surfaces=before.surfaces and then after.surface_live=before.surface_live and then
        -- The single explicit host_sync above creates one display callback;
        -- no Window/native frame callback is permitted in this interval.
        after.buffer_live=0 and then after.pool_live=0 and then after.callback_created=before.callback_created+1 and then
        HB.snapshot(host.port).phase=Host_Running,
        "Stale queued content Create is inert: no native/role/Renderer/SHM attempt, binding still Running");
      Guiyom.Display.release(early_lease);
    else
    require(state.content_fault_actions=1 and then
      state.assignments=(if assigned then 1 else 0) and then
      after.surfaces=before.surfaces+(if assigned then 1 else 0) and then
      (if at_commit then after.buffer_live>0 else after.buffer_live=0) and then after.pool_live=0,
      "Expected native acquisition stage before callback revocation");
    end if;
    if at_commit then
      q:=(others=><>);q.operation:=1;
      q.surface_id:=content_surface_id(HT.resource(preparation).native_handle);
      require(content_control(host.fixture,q,r)=0 and then r.commits=0 and then
        r.held=0 and then r.releases=0 and then r.detaches=0,
        "Current commit qualifier revoked: zero content attach/commit, held buffer or fabricated release");
      require(state.content_fault_actions=1 and then state.content_qualifications>2,
        "Fault reached actual present after creation, role and initial Show qualification");
    end if;
    if not stopped then require(HB.snapshot(host.port).phase=Host_Running,
      "Exact target callback revocation is not a binding-wide failure");end if;
    if not destroy_before_work and then
      fault not in Content_Qualifier_Destroy|Content_Assign_Destroy|Content_Commit_Destroy
    then window.destroy;end if;
    for attempt in 1..32 loop
      exit when HB.snapshot(preparation).detached_after_return;
      begin_turn;HB.progress_target_retirement(host.port,turn,preparation,state.key);end_turn;
      if not HB.snapshot(host.port).native_settled then work;end if;
    end loop;
    require(state.returns=1 and then HB.snapshot(preparation).detached_after_return and then
      state.retirements=(if assigned then 1 else 0),"Reentrant exact target role/return receipts settle once");
    if not stopped then
      -- Same binding, Session, queue and Renderer factory must still serve a
      -- genuinely independent target after local close/logical retirement.
      begin_turn;
      require(role_request(host.fixture)=0 and then role_snapshot(host.fixture,role)=0,"Independent content request");
      survivor.host:=host'Unchecked_Access;survivor.selected:=Role_Selected;
      survivor.key:=(identity,76,role.epoch,role.request);
      HB.prepare_content_target(next_preparation,survivor.key,survivor'Address,return_role_target'access,
        qualify_content_for_test'access,assign_content_for_test'access,retire_role_for_test'access,(64,48));
      next_window:=HB.create_prepared_window(host.port,turn,next_preparation,session'Unchecked_Access,
        "Independent surviving content",compose'access);
      survivor.surface:=HT.surface(next_preparation);end_turn;
      next_window.set_visible(True);q:=(others=><>);q.operation:=1;
      for attempt in 1..2000 loop
        work;
        if HT.resource(next_preparation).native_handle/=System.Null_Address then
          q.surface_id:=content_surface_id(HT.resource(next_preparation).native_handle);
          require(content_control(host.fixture,q,r)=0,"Observe independent content pixels");
          q.surface_instance:=r.surface_instance;exit when r.commits>0;
        end if;
        delay 0.001;
      end loop;
      require(r.commits>0 and then r.pixels_checked=64*48 and then r.held>0,
        "Independent target still creates Renderer and presents real SHM pixels");
      next_window.set_visible(False);
      for attempt in 1..16 loop
        work;
        if not HB.snapshot(next_preparation).detached_after_return then
          begin_turn;HB.progress_target_retirement(host.port,turn,next_preparation,survivor.key);end_turn;
        end if;
        require(content_control(host.fixture,q,r)=0,"Observe independent retirement");
        exit when r.surface_live=0 and then r.role_live=0;
      end loop;
      require(r.held>0 and then survivor.returns=0,"Independent outstanding buffer obligation");
      next_window.destroy;q.operation:=3;
      begin_turn;require(content_control(host.fixture,q,r)=0,"Independent actual release");end_turn;
      for attempt in 1..32 loop
        work;
        if not HB.snapshot(next_preparation).detached_after_return then
          begin_turn;HB.progress_target_retirement(host.port,turn,next_preparation,survivor.key);end_turn;
        end if;
        exit when HB.snapshot(next_preparation).detached_after_return;
      end loop;
      require(survivor.returns=1 and then HB.snapshot(next_preparation).detached_after_return,
        "Independent target return settles after release");
      HB.request_stop(host.port);HB.progress_after_return(host.port);
    end if;
    for attempt in 1..16 loop exit when HB.snapshot(host.port).native_settled;work;end loop;
    require(HB.snapshot(host.port).native_settled,"Content fault binding teardown");
    host.source_live:=False;host.work:=null;host.data:=System.Null_Address;
    HB.acknowledge_removal(host.port,(identity,True,True,False));
    Guiyom.Session.finalize(session);okay(Guiyom.Runtime.shutdown(runtime));
    okay(Guiyom.Runtime.finalize(runtime));okay(PF.finalize(profile));okay(destroy_provider(owner));
    command(host,'S',after);require(after.pool_live=0 and then after.buffer_live=0 and then after.keyboards=0,
      "Content fault has no leaked buffer/pool or keyboard grab");host_close(host.fixture);
    Ada.Text_IO.Put_Line((if destroy_before_work then "PASS borrowed-content-destroy-before-work"
      else "PASS borrowed-content-fault " & Content_Fault_Case'Image(fault)));
  exception when failure:others=>
    Ada.Text_IO.Put_Line((if destroy_before_work then "FAIL borrowed-content-destroy-before-work "
      else "FAIL borrowed-content-fault " & Content_Fault_Case'Image(fault) & " ") &
      Ada.Exceptions.Exception_Information(failure));Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(87);
  end run_content_fault;

  -- Optional per-proxy lifetime oracle; all storage is caller-owned until end.
  type Retained_Guard_Callback is access function(data:System.Address) return Interfaces.C.int
    with Convention=>C;
  function observer_expect_retained(observer,proxy:System.Address;
    guard:Retained_Guard_Callback;data:System.Address) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_owned_proxy_observer_expect_retained";
  type Content_Slot_Guard is record
    surface:Surface_Context_Access:=null;
    resource:Guiyom.Display.Window_Resource_Access:=null;
    slot:Guiyom.Frame_Index:=0;
    proxy,address:System.Address:=System.Null_Address;
    size:Interfaces.C.int:=0;
    checks:Natural:=0;
  end record;
  package Content_Guard_Conversions is new System.Address_To_Access_Conversions(Content_Slot_Guard);
  function content_slot_retained(data:System.Address) return Interfaces.C.int
    with Convention=>C;
  function content_slot_retained(data:System.Address) return Interfaces.C.int is
    use type Content_Guard_Conversions.Object_Pointer;
    guard:constant Content_Guard_Conversions.Object_Pointer:=Content_Guard_Conversions.To_Pointer(data);
  begin
    if guard=null or else guard.surface=null or else guard.resource=null or else
       guard.surface.cache(guard.slot).wl_buffer/=guard.proxy or else
       guard.surface.cache(guard.slot).busy/=1 or else
       not Guiyom.Display.is_valid(guard.surface.cache(guard.slot).hold) or else
       guard.surface.cache(guard.slot).hold.res/=guard.resource or else
       not Guiyom.Display.is_valid(guard.surface.target_hold)
    then return 0;end if;
    guard.checks:=guard.checks+1;return 1;
  exception when others=>return 0;end content_slot_retained;

  type Content_Terminal_Case is (Content_Transport_Lost, Content_Publication_Failed,
    Content_Detach_Unknown, Content_Snapshot_Pending_Lost);
  procedure run_content_terminal(campaign:in out Campaign_Owner;
    selected:Content_Terminal_Case:=Content_Transport_Lost;
    selected_queue:Boolean:=True) is
    use type Interfaces.Unsigned_32;
    use type Interfaces.C.unsigned;
    use type Ada.Real_Time.Time;
    package HT renames Guiyom.Display.Wayland.Host_Binding.Tester;
    host:aliased Host_State;state:aliased Role_Test_State;
    preparation:aliased HB.Prepared_Target;
    window:Guiyom.Widget.Window.Handle:=Guiyom.Widget.Window.NULL_HANDLE;
    runtime:aliased Guiyom.Runtime.Context;session:aliased Guiyom.Session.Context;
    owner:Provider_Owner;profile:PF.Context;turn:HB.Turn;identity:Host_Identity;
    role:Role_Observation;wire_stats:Stats;q:Content_Request;r:Content_Observation;
    surface:Surface_Context_Access;resource:Guiyom.Display.Window_Resource_Access;
    retained:Guiyom.Display.Resource_Lease;
    type Guard_Array is array(Guiyom.Frame_Index) of aliased Content_Slot_Guard;
    guards:Guard_Array;busy:Natural:=0;
    observer:System.Address:=System.Null_Address;
    expected,consumed,disconnects,failures:Interfaces.C.unsigned;
    rejected:Boolean:=False;
    budget:Guiyom.Raster_Allocation.Budget_Access;
    baseline:Guiyom.Raster_Allocation_Byte_Count;
    snapshot_pressure:constant Boolean:=selected=Content_Snapshot_Pending_Lost;
    C:constant Positive:=Guiyom.Display_Commands.Channel.MAX_COMMANDS_PER_BUFFER;
    B:constant Positive:=WAYLAND_CONTROL_COMMAND_BUDGET;
    pragma Compile_Time_Error(B>=C or else C mod B/=0,"Content pressure requires whole active batches");
    attempts_before,successes_before:Natural:=0;
    observed:ST.Control_Pressure_Observation;
    transport_error:Interfaces.C.int;
    procedure ledger(staged,ready,active:Natural) is
    begin
      observed:=ST.observe_control_pressure_for_test(session);
      require(observed.valid and then observed.staged=staged and then
        observed.ready=ready and then observed.active=active,
        "Physical-loss pressure ledger expected" & Natural'Image(staged) & "/" &
        Natural'Image(ready) & "/" & Natural'Image(active) & " observed" &
        Natural'Image(observed.staged) & "/" & Natural'Image(observed.ready) & "/" &
        Natural'Image(observed.active) & " valid=" & Boolean'Image(observed.valid));
    end;
    procedure retry_authority_closed is
    begin
      require(not ST.control_ingress_is_open_for_test(session) and then
        not ST.snapshot_recovery_is_pending(session) and then
        ST.snapshot_recovery_publish_attempt_count(session)=attempts_before+1 and then
        ST.snapshot_recovery_publish_success_count(session)=successes_before,
        "Physical connection loss cancels retry authority without new snapshot publication");
    end;
    procedure begin_turn is
    begin require(HB.try_begin_turn(host.port,HB.snapshot(host.port).phase=Host_Returned_Stop,turn),
      "Terminal content exact owner Turn");end begin_turn;
    procedure end_turn is
    begin HB.end_turn(turn);HB.progress_after_return(host.port);end end_turn;
    procedure compose(widget:Guiyom.Widget.Widget_Access;size:in out Guiyom.Size) is
    begin size:=(64,48);widget.add_child(new Content_Widget);end compose;
    procedure pump is
    begin
      ST.process_event_queue_opportunity_for_test(session);ST.publish_control_commands_for_test(session);
      begin_turn;host.work(host.data);
      require(host_sync(host.fixture)>=0,"Terminal content default host dispatch");
      if selected_queue then
        require(role_dispatch(host.fixture,1)>=0,"Terminal content selected host dispatch");
      end if;
      end_turn;
    end pump;
    procedure retire is
    begin
      ST.process_event_queue_opportunity_for_test(session);
      if not snapshot_pressure then ST.publish_control_commands_for_test(session);end if;
      begin_turn;HB.progress_retirement(host.port,turn);end_turn;
    end retire;
  begin
    host.fixture:=role_open((if selected_queue then 1 else 0));
    require(host.fixture/=System.Null_Address,"Terminal content fixture");
    require((if selected_queue then role_queue(host.fixture)/=System.Null_Address
      else role_queue(host.fixture)=System.Null_Address),
      "Terminal fixture owns the actual requested queue identity");
    host.session:=session'Unchecked_Access;campaign.next_identity:=campaign.next_identity+1;
    identity:=(host'Address,campaign.next_identity,campaign.next_identity);
    q.width:=64;q.height:=48;q.pixel:=16#ffffffff#;
    require(content_control(host.fixture,q,r)=0,"Terminal delayed-release content mode");
    okay(HB.create_provider(owner,host_display(host.fixture),host_seat(host.fixture),identity,
      install'access,host.port,role_compositor(host.fixture),
      (if selected_queue then (Supplied_Queue,role_queue(host.fixture)) else (kind=>Default_Queue)),
      shm=>content_shm(host.fixture),shm_argb8888_observed=>content_format(host.fixture)=1));
    okay(PF.initialize(profile));okay(Guiyom.Runtime.initialize(runtime,get_provider(owner),PF.get_profile(profile)));
    Guiyom.Session.initialize(session,runtime);
    require((if selected_queue then
      Context_Access(host.port.ctx).borrowed_host.config.queue.kind=Supplied_Queue and then
      Context_Access(host.port.ctx).borrowed_host.config.queue.address=role_queue(host.fixture)
      else Context_Access(host.port.ctx).borrowed_host.config.queue.kind=Default_Queue),
      "Actual binding queue matches fixture assignment and host dispatch owner");
    begin_turn;
    require(role_control(host.fixture,1)=0 and then role_control(host.fixture,2)=0 and then
      host_sync(host.fixture)>=0 and then role_request(host.fixture)=0 and then role_snapshot(host.fixture,role)=0,
      "Terminal content actual activation");
    state.host:=host'Unchecked_Access;state.selected:=(if selected_queue then Role_Selected else Role_Default);
    state.key:=(identity,77,role.epoch,role.request);
    HB.prepare_content_target(preparation,state.key,state'Address,return_role_target'access,
      qualify_content_for_test'access,assign_role_for_test'access,retire_role_for_test'access,(64,48));
    window:=HB.create_prepared_window(host.port,turn,preparation,session'Unchecked_Access,
      "Terminal content busy ownership",compose'access);
    surface:=HT.surface(preparation);state.surface:=surface;resource:=HT.resource(preparation);
    budget:=resource.raster_budget;baseline:=Guiyom.Raster_Allocation.snapshot(budget.all).reserved_bytes;
    end_turn;
    Context_Access(host.port.ctx).buffer_publication_failed_for_test:=selected=Content_Publication_Failed;
    window.set_visible(True);q:=(others=><>);q.operation:=1;
    for attempt in 1..2000 loop
      pump;
      if resource.native_handle/=System.Null_Address then
        q.surface_id:=content_surface_id(resource.native_handle);
        require(content_control(host.fixture,q,r)=0,"Terminal content real pixel observation");
        q.surface_instance:=r.surface_instance;
        exit when r.commits>0 or else
          (selected=Content_Publication_Failed and then HB.snapshot(host.port).phase=Host_Returned_Stop);
      end if;
      delay 0.001;
    end loop;
    Context_Access(host.port.ctx).buffer_publication_failed_for_test:=False;
    if selected=Content_Publication_Failed then
      require(HB.snapshot(host.port).phase=Host_Returned_Stop and then
        HB.snapshot(host.port).first_failure=Integer(Clair.Status.CALLBACK_FAILED) and then
        Boolean(Context_Access(host.port.ctx).shutdown_requested),
        "Post-attach publication failure is closed returned stop with exact classification");
      require(r.commits=0 and then r.held=0 and then r.releases=0,
        "Pending attach was never a server content commit or releasable buffer");
    else
      require(r.commits>0 and then r.held>0 and then r.releases=0,"Real content busy before transport loss");
    end if;
    Context_Access(host.port.ctx).acquire_resource_lease(Guiyom.Window_Handle(Interfaces.Shift_Left(Interfaces.Unsigned_64(resource.generation),32) or
      Interfaces.Unsigned_64(resource.res_index)),retained);
    require(Guiyom.Display.is_valid(retained) and then retained.res=resource,"Exact test observation lease");
    if snapshot_pressure then
      declare settled:Boolean:=False;begin
        for opportunity in 1..2000 loop
          pump;
          observed:=ST.observe_control_pressure_for_test(session);
          settled:=observed.valid and then observed.staged=0 and then
            observed.ready=0 and then observed.active=0 and then
            ST.capacity_probe_quiet_for_test(session);
          exit when settled;
          delay 0.001;
        end loop;
        require(settled and then not ST.snapshot_recovery_is_pending(session),
          "Physical-loss prelude starts with quiet original Session and consumer");
      end;
      attempts_before:=ST.snapshot_recovery_publish_attempt_count(session);
      successes_before:=ST.snapshot_recovery_publish_success_count(session);
      require(attempts_before<Natural'Last and then successes_before<Natural'Last,
        "Physical-loss diagnostic counts have finite increment room");
      require(not ST.finalized_control_storage_is_empty_for_test(session),
        "Live physical-loss channel is not finalized empty storage");
      for index in 1..C loop window.set_visible(False);end loop;
      ledger(0,C,0);
      begin_turn;host.work(host.data);end_turn;
      ledger(0,0,C-B);
      require(Boolean(surface.admission_closed) and then
        Guiyom.Display.is_valid(retained) and then retained.res=resource and then
        Guiyom.Display.is_valid(surface.target_hold),
        "First consumed Hide closes native admission while exact busy lifetime remains owned");
      for index in 1..C loop window.set_visible(False);end loop;
      ledger(0,C,C-B);
      for index in 1..C loop window.set_visible(False);end loop;
      ledger(C,C,C-B);
      ST.fail_next_snapshot_recovery_publish(session);window.set_visible(False);
      ledger(C,C,C-B);
      require(ST.snapshot_recovery_is_pending(session) and then
        not observed.publication_resume_ready and then
        ST.snapshot_recovery_publish_attempt_count(session)=attempts_before+1 and then
        ST.snapshot_recovery_publish_success_count(session)=successes_before,
        "Injected snapshot refusal is pending before actual socket loss");
      ST.process_event_queue_opportunity_for_test(session);
      ledger(C,C,C-B);
      require(ST.snapshot_recovery_is_pending(session) and then
        not observed.publication_resume_ready and then
        not ST.display_recovery_transition_is_active(session) and then
        ST.snapshot_recovery_publish_attempt_count(session)=attempts_before+1 and then
        ST.snapshot_recovery_publish_success_count(session)=successes_before,
        "Pre-loss ordinary opportunity without edge cannot retry");
    end if;
    -- Capture actual busy slots after the pressure prelude; never borrow an
    -- earlier server observation as evidence of current proxy ownership.
    observer:=observer_begin(host_display(host.fixture));require(observer/=System.Null_Address,"Finite proxy observer");
    for slot in Guiyom.Frame_Index loop
      if surface.cache(slot).busy/=0 then
        busy:=busy+1;
        guards(slot):=(surface,resource,slot,surface.cache(slot).wl_buffer,surface.cache(slot).addr,surface.cache(slot).size,0);
        require(observer_expect_retained(observer,guards(slot).proxy,content_slot_retained'access,guards(slot)'Address)=0,
          "Exact busy buffer destruction retains its slot and target holds");
      end if;
    end loop;
    require(busy>0,"At least one actual busy Renderer buffer tracked");
    if selected=Content_Detach_Unknown then
      declare
        native:constant System.Address:=resource.native_handle;
        assignments:constant Natural:=state.assignments;
        retirements:constant Natural:=state.retirements;
      begin
        HB.request_stop(host.port);HB.progress_after_return(host.port);
        Context_Access(host.port.ctx).buffer_retirement_failed_for_test:=True;
        begin_turn;
        begin HB.progress_retirement(host.port,turn);
        exception when failure:Program_Error=>
          require(Ada.Exceptions.Exception_Message(failure)=
            "Wayland: injected failure after retirement attach","Exact live null-detach failure");
          rejected:=True;
        end;
        HB.end_turn(turn);
        require(rejected and then HB.snapshot(host.port).phase=Host_Uncertain and then
          Boolean(surface.admission_closed) and then Boolean(Context_Access(host.port.ctx).shutdown_requested) and then
          not surface.retirement_detached,"Ambiguous detach closes admission without claiming detach completion");
        -- Neither receipt nor cleanup retry can manufacture the missing proof.
        window.destroy;
        for attempt in 1..3 loop
          require(not HB.try_begin_turn(host.port,True,turn),"Unknown refuses new native retirement admission");
          begin Guiyom.Session.finalize(session);exception when Program_Error=>null;end;
        end loop;
        require(ST.session_is_quarantined_for_test(session) and then
          Guiyom.Runtime.get_active_session_count(runtime)=1 and then
          Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=1 and then
          HT.resource(preparation)=resource and then resource.native_handle=native and then
          resource.device_context=surface.all'Address and then resource.renderer/=null and then
          state.assignments=assignments and then state.retirements=retirements and then state.returns=0 and then
          Guiyom.Display.is_valid(surface.target_hold) and then
          not HB.snapshot(preparation).detached_after_return,
          "Unknown Factory gate retains exact role, common owner, Renderer and target without retries");
        require(observer_snapshot(observer,expected,consumed,disconnects,failures)=0 and then
          expected=Interfaces.C.unsigned(busy) and then consumed=0 and then disconnects=0 and then failures=0,
          "Unknown never consumes a busy proxy or disconnects borrowed display");
        for slot in Guiyom.Frame_Index loop
          if guards(slot).proxy/=System.Null_Address then
            require(surface.cache(slot).wl_buffer=guards(slot).proxy and then surface.cache(slot).busy=1 and then
              Guiyom.Display.is_valid(surface.cache(slot).hold) and then surface.cache(slot).hold.res=resource and then
              guards(slot).checks=0 and then mapping_alive(guards(slot).address,guards(slot).size)=1,
              "Unknown retains exact busy storage and slot lease; not successful reclamation");
          end if;
        end loop;
        Ada.Text_IO.Put_Line("PASS borrowed-content-detach-unknown contained");
        Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(86);
      end;
    elsif selected=Content_Publication_Failed then
      -- Live null-detach may consume role/common but cannot synthesize release
      -- of a buffer which was only attached and never committed.
      retire;
      begin_turn;
      require(host_sync(host.fixture)>=0,
        "Live cleanup reaches actual server without manufacturing buffer release");
      if selected_queue then
        require(role_dispatch(host.fixture,1)>=0,"Live cleanup selected queue dispatch");
      end if;
      end_turn;
      require(content_control(host.fixture,q,r)=0 and then r.commits=0 and then
        r.detaches=1 and then r.releases=0 and then r.held=0,
        "Server confirms only one null detach, no content commit and no release obligation");
      require(observer_snapshot(observer,expected,consumed,disconnects,failures)=0 and then
        consumed=0 and then disconnects=0 and then failures=0,
        "Live publication-failure cleanup retains uncommitted busy proxy");
      for slot in Guiyom.Frame_Index loop
        if guards(slot).proxy/=System.Null_Address then
          require(surface.cache(slot).busy=1 and then Guiyom.Display.is_valid(surface.cache(slot).hold) and then
            mapping_alive(guards(slot).address,guards(slot).size)=1,"Live cleanup cannot infer missing release");
        end if;
      end loop;
      require(state.returns=0 and then Guiyom.Display.is_valid(surface.target_hold),
        "Publication failure target remains pinned until terminal lifetime proof");
    end if;
    begin_turn;command(host,'L',wire_stats);require(host_sync(host.fixture)<0,"Real transport loss with busy content");
    transport_error:=native_display_error(host_display(host.fixture));
    require(transport_error/=0,"Observed transport error is not a timeout");
    HB.request_stop(host.port,Integer(transport_error));end_turn;
    if snapshot_pressure then
      require(HB.snapshot(host.port).phase=Host_Returned_Stop and then
        HB.snapshot(host.port).first_failure=Integer(transport_error),
        "Returned-stop reports exact observed native transport error");
      declare
        deadline:constant Ada.Real_Time.Time:=Ada.Real_Time.Clock+Ada.Real_Time.To_Time_Span(5.0);
      begin
        loop
          ST.process_event_queue_opportunity_for_test(session);
          exit when ST.native_stopping_for_test(session) or else Ada.Real_Time.Clock>=deadline;
          delay 0.001;
        end loop;
      end;
      ledger(C,C,C-B);retry_authority_closed;
      require(ST.native_stopping_for_test(session) and then not observed.publication_resume_ready and then
        HB.snapshot(host.port).phase=Host_Returned_Stop and then host.source_live and then
        Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=1,
        "Actual Session terminal closure precedes every post-loss consumer drain");
      for batch in 1..C/B-1 loop
        retire;ledger(C,C,C-B-batch*B);retry_authority_closed;
        require(not observed.publication_resume_ready,"Lost active drain has no ready-claim edge");
      end loop;
      retire;ledger(C,0,C-B);retry_authority_closed;
      require(observed.publication_resume_ready,"Original lost-connection consumer returns real late capacity");
      for batch in 1..C/B-1 loop
        retire;ledger(C,0,C-B-batch*B);retry_authority_closed;
        require(observed.publication_resume_ready,"Closed lost-connection Session retains inert late edge");
      end loop;
      require(not HB.snapshot(host.port).native_settled and then
        not HB.snapshot(host.port).terminal_disposal,
        "Drained native backlog supplies no terminal proxy-disposal authority");
    else
      retire;
    end if;
    require(observer_snapshot(observer,expected,consumed,disconnects,failures)=0 and then
      expected=Interfaces.C.unsigned(busy) and then consumed=0 and then disconnects=0 and then failures=0,
      "Connection error alone consumes no tracked buffer proxy");
    for slot in Guiyom.Frame_Index loop
      if guards(slot).proxy/=System.Null_Address then
        require(surface.cache(slot).busy=1 and then Guiyom.Display.is_valid(surface.cache(slot).hold) and then
          mapping_alive(guards(slot).address,guards(slot).size)=1,"Connection error retains busy holds and mapping");
      end if;
    end loop;
    require(state.returns=0 and then Guiyom.Display.is_valid(surface.target_hold),"No receipt means exact target retained");
    window.destroy;
    if snapshot_pressure then ledger(C,0,0);retry_authority_closed;end if;
    HB.acknowledge_terminal_disposal(host.port,(identity,True,True));
    -- This is actual no-more-native-dispatch receipt; do not dispatch the dead
    -- display again. Local proxy consumption must precede each hold break.
    retire;
    require(observer_snapshot(observer,expected,consumed,disconnects,failures)=0 and then
      consumed=expected and then disconnects=0 and then failures=0,"Every tracked proxy consumed before disconnect");
    for slot in Guiyom.Frame_Index loop
      if guards(slot).proxy/=System.Null_Address then
        require(guards(slot).checks=2 and then surface.cache(slot).wl_buffer=System.Null_Address and then
          surface.cache(slot).busy=0 and then not Guiyom.Display.is_valid(surface.cache(slot).hold),
          "Pre/post actual proxy destroy saw exact holds; only then did terminal cycle break");
      end if;
    end loop;
    require(observer_end(observer)=0,"Observer guard callback and destroy calls returned");observer:=System.Null_Address;
    Guiyom.Display.release(retained);surface:=null;resource:=null;
    for attempt in 1..32 loop exit when HB.snapshot(host.port).native_settled;retire;end loop;
    require(HB.snapshot(host.port).native_settled and then state.returns=1 and then
      HB.snapshot(preparation).detached_after_return,"Terminal content target and native owners settled once");
    for guard of guards loop
      if guard.proxy/=System.Null_Address then
        require(mapping_alive(guard.address,guard.size)=0,"Real terminal SHM local mapping reclaimed");
      end if;
    end loop;
    require(Guiyom.Raster_Allocation.snapshot(budget.all).reserved_bytes=baseline,
      "Terminal Renderer and SHM raster reservations return exact baseline");
    host.source_live:=False;host.work:=null;host.data:=System.Null_Address;
    HB.acknowledge_removal(host.port,(identity,True,True,False));
    Guiyom.Session.finalize(session);
    if snapshot_pressure then
      require(ST.finalized_control_storage_is_empty_for_test(session) and then
        Guiyom.Runtime.get_active_session_count(runtime)=0 and then
        Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=0,
        "Physical-loss canonical finalization consumes retained staging and inert edge");
    end if;
    okay(Guiyom.Runtime.shutdown(runtime));okay(Guiyom.Runtime.finalize(runtime));
    okay(PF.finalize(profile));okay(destroy_provider(owner));host_close(host.fixture);
    Ada.Text_IO.Put_Line((if snapshot_pressure then "PASS borrowed-content-snapshot-pending-lost" &
      (if selected_queue then " selected" else " default")
      elsif selected=Content_Publication_Failed then
      "PASS borrowed-content-publication-failed-terminal" else "PASS borrowed-content-terminal-busy"));
  exception when failure:others=>
    Ada.Text_IO.Put_Line("FAIL borrowed-content-terminal " & Content_Terminal_Case'Image(selected) & " " & Ada.Exceptions.Exception_Information(failure));
    Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(87);
  end run_content_terminal;

  procedure run_content_detach_unknown is
    campaign:Campaign_Owner;
  begin
    run_content_terminal(campaign,Content_Detach_Unknown);
    raise Program_Error with "Unknown content detach unexpectedly returned";
  end run_content_detach_unknown;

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
  type Menu_Effect_State is limited record
    host:access Host_State;
    window:access Guiyom.Widget.Window.Handle;
    key:Host_Target_Key;
    pending:Boolean:=True;
    callbacks,effects,rejected,selected:Natural:=0;
    reenter:Boolean:=False;
  end record;
  type Menu_Action_Data is limited record
    effect:System.Address:=System.Null_Address;
    item:Positive:=1;
    destroyed:Natural:=0;
  end record;
  type Menu_Action_Data_Array is array(Positive range <>) of aliased Menu_Action_Data;
  type Menu_Action_Array is array(Positive range <>) of Guiyom.Actions.Action_Access;
  package Menu_Effect_Conversions is new System.Address_To_Access_Conversions(Menu_Effect_State);
  package Menu_Action_Conversions is new System.Address_To_Access_Conversions(Menu_Action_Data);
  procedure menu_effect(token:System.Address) is
    use type Interfaces.Unsigned_32;
    data:constant Menu_Action_Conversions.Object_Pointer:=Menu_Action_Conversions.To_Pointer(token);
    state:constant Menu_Effect_Conversions.Object_Pointer:=Menu_Effect_Conversions.To_Pointer(data.effect);
    observed:Role_Observation;
    accepted:Boolean;
  begin
    state.callbacks:=state.callbacks+1;
    require(not state.window.all.is_visible,"Menu hides logically before retained Action callback");
    require(role_snapshot(state.host.fixture,observed)=0,"Observe committed host request without dispatch reentry");
    if not state.pending or else observed.active=0 or else observed.epoch/=state.key.activation_epoch or else
      observed.request/=state.key.request then state.rejected:=state.rejected+1;return;end if;
    -- This is the test host's semantic effect contract, not Actions.execute's
    -- API and not native-target admission (legitimate selection already Hid).
    state.pending:=False;state.effects:=state.effects+1;state.selected:=data.item;
    if state.reenter then
      accepted:=Guiyom.Widget.Menu_View.navigate(state.window.all,Guiyom.Widget.Menu_View.Activate_Current);
      require(not accepted,"Reentrant same-request activation after accepted Hide is inert");
    end if;
  end menu_effect;
  procedure menu_action_destroyed(token:System.Address) is
    data:constant Menu_Action_Conversions.Object_Pointer:=Menu_Action_Conversions.To_Pointer(token);
  begin data.destroyed:=data.destroyed+1;require(data.destroyed=1,"Action owner released exactly once");end;
  type Foreign_Request is record
    signature:Interfaces.Unsigned_32:=16#46524751#;
    version:Interfaces.Unsigned_32:=1;
    payload_bytes:Interfaces.Unsigned_32:=24;
    operation,surface_id,surface_instance:Interfaces.Unsigned_32:=0;
  end record with Convention=>C;
  type Foreign_Observation is record
    signature,version,payload_bytes,failed,surface_id,surface_instance,surface_live,batches:Interfaces.Unsigned_32;
  end record with Convention=>C;
  type Foreign_Close_Observation is record
    signature,version,payload_bytes,failed,proxy_destroyed,display_disconnected,server_joined,guard_mapped:Interfaces.Unsigned_32;
  end record with Convention=>C;
  function foreign_guard_create(address:out System.Address;bytes:out Interfaces.C.size_t) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_foreign_guard_create";
  function foreign_guard_dispose(address:System.Address;bytes:Interfaces.C.size_t) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_foreign_guard_dispose";
  function foreign_create(f,guard:System.Address;bytes:Interfaces.C.size_t;surface_id:out Interfaces.Unsigned_32) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_foreign_fixture_create";
  function foreign_control(f:System.Address;q:Foreign_Request;r:out Foreign_Observation) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_foreign_fixture_control";
  function foreign_close(f,guard:System.Address;bytes:Interfaces.C.size_t;r:out Foreign_Close_Observation) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_foreign_fixture_close";
  type Burst_Gate_Observation is record
    signature,version,payload_bytes,failed,state,surface_id,surface_instance,generation:Interfaces.Unsigned_32;
    entered_count,release_count,flush_count,marker_count,dispatch_count:Interfaces.Unsigned_32;
    commits,detaches,buffer_releases,held,role_live,surface_live,pending_attached,pending_buffer_null:Interfaces.Unsigned_32;
  end record with Convention=>C;
  function burst_gate_arm(f:System.Address;id,instance:Interfaces.Unsigned_32;o:out Burst_Gate_Observation)
    return Interfaces.C.int with Import,Convention=>C,External_Name=>"guiyom_wayland_burst_gate_arm";
  function burst_marker_barrier(f:System.Address) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_burst_marker_barrier";
  function burst_dispatch_pending(f:System.Address) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_burst_dispatch_pending";
  function burst_flush_once(f:System.Address;id,instance,generation:Interfaces.Unsigned_32) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_burst_flush_once";
  function burst_gate_wait(f:System.Address;id,instance,generation:Interfaces.Unsigned_32;o:out Burst_Gate_Observation)
    return Interfaces.C.int with Import,Convention=>C,External_Name=>"guiyom_wayland_burst_gate_wait";
  function burst_gate_release(f:System.Address;id,instance,generation:Interfaces.Unsigned_32;o:out Burst_Gate_Observation)
    return Interfaces.C.int with Import,Convention=>C,External_Name=>"guiyom_wayland_burst_gate_release";
  type Burst_Hook_State is limited record
    host:access Host_State;
    turn:access HB.Turn;
    preparation:access HB.Prepared_Target;
    surface:Surface_Context_Access;
    key:Host_Target_Key;
    epoch,done_count:Interfaces.Unsigned_64:=0;
    calls:Natural:=0;
    failed,saved_failure:Boolean:=False;
    failure:Ada.Exceptions.Exception_Occurrence;
  end record;
  package Burst_Hook_Conversions is new System.Address_To_Access_Conversions(Burst_Hook_State);
  procedure burst_done(data:System.Address;kind:Interfaces.C.int) with Convention=>C;
  procedure burst_done(data:System.Address;kind:Interfaces.C.int) is
    use type Interfaces.Unsigned_32;
    state:constant Burst_Hook_Conversions.Object_Pointer:=Burst_Hook_Conversions.To_Pointer(data);
    observed:Role_Observation;
  begin
    if kind/=3 then return;end if;
    require(not state.failed and then state.calls<2 and then not HB.snapshot(state.host.port).operation_borrowed,
      "Post-done hook has outer native Turn without nested host operation");
    require(role_snapshot(state.host.fixture,observed)=0,"Post-done client-local committed snapshot");
    state.calls:=state.calls+1;
    require(observed.epoch=state.epoch+Interfaces.Unsigned_64(state.calls) and then
      observed.done_count=state.done_count+Interfaces.Unsigned_64(state.calls) and then observed.request=0,
      "Actual I4 commits two distinct epochs in one pending dispatch");
    if state.calls=1 then
      require(observed.active=0,"First done publishes deactivation");
      HB.revoke_target(state.host.port,state.turn.all,state.preparation.all,state.key);
    else
      require(observed.active=1,"Second done publishes fresh activation, not old remap");
    end if;
    require(Boolean(state.surface.admission_closed) and then not HB.snapshot(state.host.port).operation_borrowed,
      "Exact old admission closes before successor committed activation with borrow returned");
  exception when failure:others=>
    if not state.failed then
      state.failed:=True;
      -- Preserve the first callback failure; later done callbacks cannot
      -- replace it. Even diagnostic-storage failure must not cross C.
      begin
        Ada.Exceptions.Save_Occurrence(state.failure,failure);state.saved_failure:=True;
      exception when others=>null;end;
    end if;
  end burst_done;
  type Output_Request is record
    signature:Interfaces.Unsigned_32:=16#4f555451#;
    version:Interfaces.Unsigned_32:=1;
    payload_bytes:Interfaces.Unsigned_32:=36;
    operation:Interfaces.Unsigned_32:=1;
    generation,filler_id,filler_instance,target_id,target_instance:Interfaces.Unsigned_32:=0;
  end record with Convention=>C;
  type Output_Observation is record
    signature,version,payload_bytes,failed,phase,generation:Interfaces.Unsigned_32;
    filler_id,filler_instance,target_id,target_instance:Interfaces.Unsigned_32;
    commits,held,target_surface_live,target_role_live,damages_before,damages_observed:Interfaces.Unsigned_32;
    emitted,initial_flushes,initial_eagain,retry_polls,writable_observations,retry_flushes,retry_eagain:Interfaces.Unsigned_32;
    flush_completed,output_interest,last_errno,last_revents,pause_count,resume_count,final_observation_count:Interfaces.Unsigned_32;
  end record with Convention=>C;
  function output_pause(f:System.Address;q:Output_Request;o:out Output_Observation) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_output_pause";
  function output_fill_until_blocked(f:System.Address;generation:Interfaces.Unsigned_32;o:out Output_Observation) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_output_fill_until_blocked";
  function output_snapshot(f:System.Address;generation:Interfaces.Unsigned_32;o:out Output_Observation) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_output_snapshot";
  function output_resume(f:System.Address;generation:Interfaces.Unsigned_32;o:out Output_Observation) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_output_resume";
  function output_retry_writable(f:System.Address;generation:Interfaces.Unsigned_32;o:out Output_Observation) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_output_retry_writable";
  function output_verify(f:System.Address;q:Output_Request;o:out Output_Observation) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_output_verify";
  type Foreign_Mode is (No_Foreign,Foreign_Captured,Foreign_Queued_Successor);
  type Menu_Case is (Menu_Pointer_Select,Menu_Disable_Pressed,Menu_Navigate,Menu_Dismiss_Queued,
    Menu_Stale_Successor,Menu_Snapshot_Lifetime,Menu_Stale_Effect);
  type Scroll_Mode is (No_Scroll, Wheel_Coverage_Cancel,
    Select_First, Select_Middle, Select_Last);

  procedure run_menu_case(campaign:in out Campaign_Owner;selected:Menu_Case;selected_queue:Boolean;foreign:Foreign_Mode:=No_Foreign;capacity_pressure:Boolean:=False;activation_burst:Boolean:=False;busy_pressure:Boolean:=False;output_pressure:Boolean:=False;control_pressure:Boolean:=False;scroll:Scroll_Mode:=No_Scroll;qualified:Boolean:=False;single_credit:Integer:=-1;cancel_credit:Boolean:=False;control_retry:Boolean:=False;control_terminal:Boolean:=False) is
    use type Interfaces.Unsigned_32;
    use type Interfaces.C.size_t;
    use type Guiyom.Events.Event_Type;
    use type Guiyom.Events.Event_Source;
    use type Guiyom.Window_Control.Control_Revision;
    use type Guiyom.Actions.Action_Access;
    use type Guiyom.Widget.Menu_View.Menu_View_Access;
    use type Guiyom.Display.Resource_Pool.Preparation_Disposition;
    package MV renames Guiyom.Widget.Menu_View;
    package MW renames Guiyom.Widget.Menu_View.Wire_Tester;
    package HT renames Guiyom.Display.Wayland.Host_Binding.Tester;
    type Target is limited record
      state:aliased Role_Test_State;
      preparation:aliased HB.Prepared_Target;
      window:aliased Guiyom.Widget.Window.Handle:=Guiyom.Widget.Window.NULL_HANDLE;
      effect:aliased Menu_Effect_State;
      data:Menu_Action_Data_Array(1..(if scroll=No_Scroll then 3 else 258));
      actions:Menu_Action_Array(1..(if scroll=No_Scroll then 3 else 258)):=[others=>null];
      rows,labels:MW.Rectangles;
      id,instance,baseline_digest:Interfaces.Unsigned_32:=0;
    end record;
    menu_extent:constant Guiyom.Size:=(if scroll=No_Scroll then (240,192) else (256,256));
    -- Physical model ordinals are not semantic Action IDs. This immutable
    -- mapping is fixed before construction and never retagged by observations.
    function scroll_id(position:Positive) return Natural is
    begin
      case position is
        when 1=>return 1;
        when 2=>return 257;
        when 3 | 132=>return 0;
        when 4..130=>return position-2;
        when 131=>return 258;
        when 133..260=>return position-4;
        when others=>raise Program_Error with "Scroll physical row outside fixed model";
      end case;
    end;
    function scroll_position(id:Positive) return Positive is
    begin
      if id=1 then return 1;
      elsif id<=128 then return id+2;
      elsif id<=256 then return id+4;
      elsif id=257 then return 2;
      elsif id=258 then return 131;
      else raise Program_Error with "Scroll Action outside immutable table";end if;
    end;
    host:aliased Host_State;first,next:aliased Target;
    runtime:aliased Guiyom.Runtime.Context;session:aliased Guiyom.Session.Context;
    owner:Provider_Owner;profile:PF.Context;turn:aliased HB.Turn;identity:Host_Identity;
    role:Role_Observation;final_stats:Stats;observation:Menu_Observation;
    content:Content_Observation;accepted:Boolean;
    successor_case:constant Boolean:=selected=Menu_Stale_Successor or else foreign=Foreign_Queued_Successor or else activation_burst or else (control_pressure and then not control_terminal);
    guard:System.Address:=System.Null_Address;
    guard_bytes:Interfaces.C.size_t:=0;
    foreign_id,foreign_instance:Interfaces.Unsigned_32:=0;
    foreign_observed:Foreign_Observation;
    foreign_closed:Foreign_Close_Observation;
    pressure_sequence:Interfaces.Unsigned_64:=0;
    pressure_handle:Guiyom.Window_Handle:=Guiyom.NULL_WINDOW_HANDLE;
    pressure_revision:Guiyom.Window_Control.Control_Revision:=0;
    pressure_budget:Guiyom.Raster_Allocation.Budget_Access;
    pressure_raster_baseline:Guiyom.Raster_Allocation_Byte_Count;
    pressure_opportunities:Natural:=0;
    control_old_settled:Boolean:=False;
    burst_hook:aliased Burst_Hook_State;
    burst_gate:Burst_Gate_Observation;
    burst_armed,burst_release_attempted:Boolean:=False;
    procedure foreign_operation(operation:Interfaces.Unsigned_32) is
      q:Foreign_Request;
    begin
      q.operation:=operation;q.surface_id:=foreign_id;q.surface_instance:=foreign_instance;
      require(foreign_control(host.fixture,q,foreign_observed)=0,"Exact host-owned foreign proxy and protected userdata identity");
      require(foreign_observed.surface_id=foreign_id and then foreign_observed.surface_live=1 and then
        foreign_observed.surface_instance/=0 and then
        (foreign_instance=0 or else foreign_observed.surface_instance=foreign_instance),
        "Foreign server instance is not a Guiyom target or numeric-id-only identity");
      if foreign_instance=0 then foreign_instance:=foreign_observed.surface_instance;end if;
    end;

    procedure begin_turn is
    begin require(HB.try_begin_turn(host.port,HB.snapshot(host.port).phase=Host_Returned_Stop,turn),"Menu exact host Turn");end;
    procedure end_turn is
    begin HB.end_turn(turn);HB.progress_after_return(host.port);end;
    procedure pump(dispatch_selected:Boolean:=True) is
    begin
      ST.process_event_queue_opportunity_for_test(session);ST.publish_control_commands_for_test(session);
      begin_turn;
      if HB.snapshot(host.port).phase=Host_Running then host.work(host.data);else HB.progress_retirement(host.port,turn);end if;
      require(host_sync(host.fixture)>=0,"Menu host default queue ownership");
      if selected_queue and dispatch_selected then require(role_dispatch(host.fixture,1)>=0,"Menu selected queue ownership");end if;
      end_turn;
    end;
    procedure host_only is
    begin
      begin_turn;
      require(HB.snapshot(host.port).phase=Host_Running,"Capacity host work retains Running authority");
      host.work(host.data);
      end_turn;
    end;
    function host_quiet_except_staging return Boolean is
      -- The sole live prepared target holds this exact Resource physically
      -- throughout the capacity experiment; no accessor is called under pool.
      resource:constant Guiyom.Display.Window_Resource_Access:=HT.resource(first.preparation);
      pool_quiet:Boolean;
    begin
      if resource=null then return False;end if;
      -- Observe the cached event/creation hints under their existing owner
      -- mutex. No receipt/protected snapshot or other owner call is nested.
      Context_Access(host.port.ctx).pool_mutex.lock;
      begin
        pool_quiet:=not Context_Access(host.port.ctx).pending_window_event_delivery and then
          not Context_Access(host.port.ctx).creation_reconciliation_hint and then
          not resource.creation_reconciliation_pending;
        for mask of Context_Access(host.port.ctx).pending_present_masks loop
          if mask/=0 then pool_quiet:=False;end if;
        end loop;
      exception when others=>Context_Access(host.port.ctx).pool_mutex.unlock;raise;end;
      Context_Access(host.port.ctx).pool_mutex.unlock;
      return pool_quiet and then HB.snapshot(host.port).phase=Host_Running and then
        not Boolean(Context_Access(host.port.ctx).shutdown_requested) and then not Context_Access(host.port.ctx).get_terminal_failure.pending and then
        not Context_Access(host.port.ctx).buffer_release_pending and then not Context_Access(host.port.ctx).target_return_pending;
    end;
    function staging_empty return Boolean is
    begin
      return not Context_Access(host.port.ctx).native_event_delivery_pending and then
        not Context_Access(host.port.ctx).native_staging.events.has_pending_discrete and then
        not Context_Access(host.port.ctx).native_staging.events.has_pending_motion and then
        not Context_Access(host.port.ctx).native_staging.events.has_pending_resize and then
        not Context_Access(host.port.ctx).native_staging.events.has_pending_expose and then
        Context_Access(host.port.ctx).native_staging.batch_count=0 and then not Context_Access(host.port.ctx).native_staging.overflowed;
    end;
    function exact_cancellation_retained return Boolean is
      pending:Guiyom.Events.Event renames Context_Access(host.port.ctx).native_staging.events.pending_discrete;
    begin
      return Context_Access(host.port.ctx).native_event_delivery_pending and then
        Context_Access(host.port.ctx).native_staging.events.has_pending_discrete and then
        pending.kind=Guiyom.Events.Mouse_Cancel and then pending.source=Guiyom.Events.Native_Input and then
        pending.window_id=HT.handle(first.preparation) and then pending.presentation_revision=pressure_revision and then
        Context_Access(host.port.ctx).native_staging.capture_after_block and then
        not Context_Access(host.port.ctx).native_staging.events.has_pending_motion and then
        not Context_Access(host.port.ctx).native_staging.events.has_pending_resize and then
        not Context_Access(host.port.ctx).native_staging.events.has_pending_expose and then
        Context_Access(host.port.ctx).native_staging.batch_count=0 and then not Context_Access(host.port.ctx).native_staging.overflowed;
    end;
    procedure prepare_capacity_pressure is
      settled,saturated:Boolean:=False;
    begin
      -- This test task is the sole Session producer. Every preceding setter
      -- and submission has returned; no callback/native dispatch overlaps.
      for attempt in 1..2000 loop
        pump;
        if ST.capacity_probe_quiet_for_test(session) and then host_quiet_except_staging and then staging_empty then
          host_only;
          settled:=ST.capacity_probe_quiet_for_test(session) and then host_quiet_except_staging and then
            staging_empty and then host_ready(Interfaces.C.int(host.fd),0)=0;
          exit when settled;
        end if;
        delay 0.001;
      end loop;
      require(settled and then MW.first_item_pressed(first.window),"Exact quiet owner baseline after genuine pressed row");
      pressure_handle:=HT.handle(first.preparation);
      pressure_revision:=first.state.surface.host_input_revision;
      require(pressure_revision/=0,"Frozen admitted Show input epoch");
      require(ST.latest_event_sequence_for_test(session)<Interfaces.Unsigned_64'Last,"Capacity sentinel does not wrap");
      pressure_sequence:=ST.latest_event_sequence_for_test(session)+1;
      ST.saturate_event_queue_for_test(session,
        (kind=>Guiyom.Events.None,sequence_id=>pressure_sequence,others=><>),saturated,require_empty=>True);
      require(saturated and then ST.capacity_probe_quiet_for_test(session) and then host_quiet_except_staging and then
        staging_empty and then host_ready(Interfaces.C.int(host.fd),0)=0,
        "Actual empty-precondition FIFO saturates ordinary admission without unrelated host wake");
    end;
    procedure resume_capacity_cancellation is
    begin
      -- Read/dispatch the one real foreign burst with Session delivery still
      -- withheld. Only the old owned capture cancellation enters Guiyom.
      begin_turn;
      require(host_sync(host.fixture)>=0,"Capacity real foreign native dispatch");
      if selected_queue then require(role_dispatch(host.fixture,1)>=0,"Capacity selected native queue dispatch");end if;
      end_turn;
      require(exact_cancellation_retained and then MW.first_item_pressed(first.window) and then
        first.effect.callbacks=0 and then first.effect.effects=0,"Full Session FIFO retains exact single native cancellation");
      host_only;
      require(exact_cancellation_retained and then ST.capacity_probe_quiet_for_test(session) and then
        host_quiet_except_staging and then host_ready(Interfaces.C.int(host.fd),0)=0,
        "Blocked cancellation consumes stale wake without self-rearming");
      host_only; -- one bounded negative-control opportunity, no released capacity
      require(exact_cancellation_retained and then MW.first_item_pressed(first.window) and then
        ST.capacity_probe_quiet_for_test(session) and then host_quiet_except_staging and then
        host_ready(Interfaces.C.int(host.fd),0)=0,"Withheld credit leaves retained cancellation and no host readiness");
      ST.process_event_queue_opportunity_for_test(session);pressure_opportunities:=1;
      require(ST.latest_event_sequence_for_test(session)=pressure_sequence and then
        exact_cancellation_retained and then MW.first_item_pressed(first.window) and then
        ST.capacity_probe_quiet_for_test(session) and then host_quiet_except_staging and then
        host_ready(Interfaces.C.int(host.fd),0)=1,
        "Actual filler delivery returns credit and causally rearms existing host descriptor");
      host_only; -- deliberately no host_sync/role_dispatch or new wire event
      require(staging_empty and then MW.first_item_pressed(first.window) and then first.effect.callbacks=0,
        "Credit resumes retained cancellation into FIFO once without immediate Widget effect");
      for attempt in 1..Guiyom.MAX_EVENTS_PER_CYCLE*8+32 loop
        ST.process_event_queue_opportunity_for_test(session);
        pressure_opportunities:=pressure_opportunities+1;
        exit when not MW.first_item_pressed(first.window);
        if host_ready(Interfaces.C.int(host.fd),0)=1 then host_only;end if;
      end loop;
      require(not MW.first_item_pressed(first.window) and then staging_empty and then
        first.effect.callbacks=0 and then first.effect.effects=0 and then HB.snapshot(host.port).phase=Host_Running,
        "Real FIFO cancellation eventually clears pressed state without Action, reset or new wire input");
    end;
    procedure query(item:in out Target) is
      q:Content_Request;
    begin
      q.operation:=1;q.surface_id:=item.id;q.surface_instance:=item.instance;
      require(content_control(host.fixture,q,content)=0,"Menu exact content lifetime observation");
      if item.instance=0 then item.instance:=content.surface_instance;end if;
    end;
    procedure wire(item:Target;operation:Interfaces.Unsigned_32;row:Positive:=1) is
      q:Menu_Request;
    begin
      q.operation:=operation;q.surface_id:=item.id;q.surface_instance:=item.instance;
      q.x:=Interfaces.Integer_32(item.rows(row).x+item.rows(row).width/2);
      q.y:=Interfaces.Integer_32(item.rows(row).y+item.rows(row).height/2);
      require(menu_control(host.fixture,q,observation)=0,"Exact measured-row native pointer operation");
    end;
    function pixels_match(item:Target;hovered:Boolean:=False) return Boolean is
      q:Menu_Request;
      label:constant Guiyom.Rect:=item.labels(1);
    begin
      q.operation:=1;q.surface_id:=item.id;q.surface_instance:=item.instance;q.roi_count:=3;
      q.rois(1):=(1,1,1,1);
      q.rois(2):=(Interfaces.Unsigned_32(label.x),Interfaces.Unsigned_32(label.y),
        Interfaces.Unsigned_32(label.width),Interfaces.Unsigned_32(label.height));
      q.rois(3):=(Interfaces.Unsigned_32(item.rows(1).x+item.rows(1).width-2),
        Interfaces.Unsigned_32(item.rows(1).y+item.rows(1).height/2),1,1);
      require(menu_control(host.fixture,q,observation)=0,"Actual held SHM menu raster ROIs");
      return observation.width=240 and then observation.height=192 and then observation.stride=960 and then
        observation.format=0 and then observation.pixels=240*192 and then observation.opaque=240*192 and then
        observation.nonbackground>0 and then observation.rois(1).nonbackground=0 and then
        observation.rois(2).nonbackground>0 and then observation.rois(3).nonbackground=(if hovered then 1 else 0);
    end;
    procedure observe_pixels(item:Target;hovered:Boolean:=False) is
    begin
      require(pixels_match(item,hovered),
        "Real Menu background, glyph pixels, and hover interior without font-specific golden raster");
    end;
    procedure release_live_frames(item:in out Target) is
      slots:Slot_Observation;
    begin
      query(item);
      for id of content.buffers loop
        if id/=0 then require(slot_control(host.fixture,1,id,slots)=0,"Exact real live buffer release for menu repaint");end if;
      end loop;
    end;
    procedure composition_failure(after_attach:Boolean;wrong_extent:Boolean:=False) is
      Compose_Error:exception;
      model:Guiyom.Menus.Menu_Model_Access:=Guiyom.Menus.create;
      view:aliased MV.Menu_View_Access;
      data:aliased Menu_Action_Data;
      action:Guiyom.Actions.Action_Access:=Guiyom.Actions.create("rollback",null,data'Address,menu_action_destroyed'access);
      preparation:aliased HB.Prepared_Target;
      state:aliased Role_Test_State;
      window:Guiyom.Widget.Window.Handle:=Guiyom.Widget.Window.NULL_HANDLE;
      before,after:Stats;
      caught:Boolean:=False;
      procedure compose(widget:Guiyom.Widget.Widget_Access;size:in out Guiyom.Size) is
      begin
        if after_attach then Guiyom.Widget.Menu_View.Construction.attach_initial(widget,view);end if;
        if wrong_extent then size.width:=size.width+1;
        else raise Compose_Error with "original menu composition failure";end if;
      end;
    begin
      Guiyom.Actions.retain(action.all);Guiyom.Menus.append_item(model.all,"Rollback",action);
      view:=Guiyom.Widget.Menu_View.Construction.create_flat_root(model);Guiyom.Menus.destroy(model);
      begin_turn;require(role_request(host.fixture)=0 and then role_snapshot(host.fixture,role)=0,"Composition failure exact request");
      state.host:=host'Unchecked_Access;state.selected:=Role_Selected;state.key:=(identity,80,role.epoch,role.request);
      HB.prepare_content_target(preparation,state.key,state'Address,return_role_target'access,
        qualify_content_for_test'access,assign_role_for_test'access,retire_role_for_test'access,(240,192));
      command(host,'S',before);
      begin
        if qualified then
          declare view:HB.Creation_View:=HB.borrow_creation_qualification(host.port,turn,preparation);begin
            window:=Guiyom.Widget.Window.Construction.create_qualified(view,session'Unchecked_Access,
              (240,192),"Qualified rollback menu",(role=>Guiyom.Non_Activating_Auxiliary_Window),compose'access);
          end;
        else
          window:=HB.create_prepared_window(host.port,turn,preparation,session'Unchecked_Access,"Rollback menu",compose'access);
        end if;
      exception when failure:Compose_Error=>
        require(not wrong_extent and then Ada.Exceptions.Exception_Message(failure)="original menu composition failure",
          "Original compose failure preserved");caught:=True;
      when failure:Constraint_Error=>
        require(wrong_extent and then Ada.Exceptions.Exception_Message(failure)=
          "Wayland host: composition changed fixed extent","Final copy-back extent mismatch retains exact cause");caught:=True;
      end;
      require(caught and then window.is_null and then (if after_attach then view=null else view/=null) and then
        not HB.snapshot(host.port).operation_borrowed and then
        HB.snapshot(preparation).allocation in Guiyom.Display.Resource_Pool.Empty | Guiyom.Display.Resource_Pool.Caller_Owned,
        "Initial compose ownership transfer has exact known outcome before publication");
      HB.cancel_unadopted_target(preparation);end_turn;
      if view/=null then
        declare owned:Guiyom.Widget.Widget_Access:=Guiyom.Widget.Widget_Access(view);begin view:=null;Guiyom.Widget.destroy(owned);end;
      end if;
      Guiyom.Actions.release(action);
      for attempt in 1..16 loop pump;exit when data.destroyed=1;end loop;
      require(data.destroyed=1 and then state.assignments=0 and then state.returns=0 and then
        HB.snapshot(host.port).phase=Host_Running,"Failed unpublished menu returns Snapshot/Action locally without target acquisition");
      command(host,'S',after);require(after.surfaces=before.surfaces and then after.buffer_live=0 and then after.pool_live=0,
        "Composition failure has no native/Renderer buffer acquisition");
    end;
    procedure create_menu(item:aliased in out Target;target_id:Interfaces.Unsigned_64) is
      model:Guiyom.Menus.Menu_Model_Access:=Guiyom.Menus.create;
      view:aliased MV.Menu_View_Access;
      definition:Guiyom.Theme.Definition:=Guiyom.Theme.default_definition;
      procedure compose(widget:Guiyom.Widget.Widget_Access;size:in out Guiyom.Size) is
        pragma Unreferenced(size);
      begin
        if selected=Menu_Snapshot_Lifetime then
          declare
            use type Ada.Exceptions.Exception_Id;
            saved:constant MV.Menu_View_Access:=view;
            rejected,exact:Boolean:=False;
            task worker is
              entry attempt
                (owner:Guiyom.Widget.Widget_Access;candidate:aliased in out MV.Menu_View_Access;
                 refused,exact_error:out Boolean);
            end worker;
            task body worker is
            begin
              accept attempt
                (owner:Guiyom.Widget.Widget_Access;candidate:aliased in out MV.Menu_View_Access;
                 refused,exact_error:out Boolean)
              do
                refused:=False;exact_error:=False;
                begin
                  Guiyom.Widget.Menu_View.Construction.attach_initial(owner,candidate);
                exception when failure:others=>
                  refused:=True;
                  exact_error:=Ada.Exceptions.Exception_Identity(failure)=Program_Error'Identity and then
                    Ada.Exceptions.Exception_Message(failure)="Window: exact initial composition required";
                end;
              end attempt;
            end worker;
          begin
            -- The real callback blocks for the rendezvous. No concurrent
            -- owner/root access occurs; the dependent worker terminates
            -- before same-task attachment is attempted. If a broken guard
            -- admitted it, the in-out null transfer is preserved for rollback.
            worker.attempt(widget,view,rejected,exact);
            require(rejected and then exact and then view=saved,
              "Active compose rejects wrong task before detached-root transfer");
          end;
        end if;
        if scroll=No_Scroll then
          Guiyom.Widget.Menu_View.Construction.attach_initial(widget,view);
        else
          Guiyom.Widget.Menu_View.Construction.attach_initial_scroll(widget,view,menu_extent);
        end if;
        require(view=null,"Initial attachment consumes detached root ownership");
      end;
    begin
      item.effect.host:=host'Unchecked_Access;item.effect.window:=item.window'Unchecked_Access;
      for index in item.actions'Range loop
        item.data(index).effect:=item.effect'Address;item.data(index).item:=index;
        item.actions(index):=Guiyom.Actions.create("Menu action" & index'Image,menu_effect'access,
          item.data(index)'Address,menu_action_destroyed'access);
        Guiyom.Actions.retain(item.actions(index).all);
        if scroll=No_Scroll then
          Guiyom.Menus.append_item(model.all,(case index is when 1=>"Alpha",when 2=>"Disabled",when others=>"Omega"),item.actions(index));
          if index=2 then Guiyom.Menus.append_separator(model.all);end if;
        end if;
      end loop;
      if scroll=No_Scroll then
        Guiyom.Actions.set_enabled(item.actions(2).all,False);
        if not qualified then view:=Guiyom.Widget.Menu_View.Construction.create_flat_root(model);end if;
      else
        Guiyom.Actions.set_enabled(item.actions(257).all,False);
        Guiyom.Actions.set_enabled(item.actions(258).all,False);
        for position in 1..260 loop
          declare id:constant Natural:=scroll_id(position);begin
            if id=0 then Guiyom.Menus.append_separator(model.all);
            else
              Guiyom.Menus.append_item(model.all,"Entry" & Positive'Image(id),item.actions(id));
            end if;
          end;
        end loop;
        if not qualified then view:=Guiyom.Widget.Menu_View.Construction.create_flat_scroll_root(model,menu_extent);end if;
      end if;
      if not qualified then Guiyom.Menus.destroy(model);end if; -- raw Snapshot already owns Actions
      begin_turn;require(role_request(host.fixture)=0 and then role_snapshot(host.fixture,role)=0,"Exact menu request");
      item.state.host:=host'Unchecked_Access;item.state.selected:=Role_Selected;
      item.state.key:=(identity,target_id,role.epoch,role.request);item.effect.key:=item.state.key;
      HB.prepare_content_target(item.preparation,item.state.key,item.state'Address,return_role_target'access,
        qualify_content_for_test'access,assign_role_for_test'access,retire_role_for_test'access,menu_extent);
      if qualified then
        declare qualification:aliased HB.Creation_View:=
          HB.borrow_creation_qualification(host.port,turn,item.preparation);
        begin
          item.window:=MV.create_window(session'Unchecked_Access,model,menu_extent,"Qualified native menu",
            overflow=>(if scroll=No_Scroll then MV.Reject_Overflow else MV.Scroll_Overflow),
            qualification=>qualification'Access);
        end;
        -- Public factory owns its immutable Snapshot; source model dies before
        -- any later show/input/selection. No private root is allocated here.
        Guiyom.Menus.destroy(model);
      else
        item.window:=HB.create_prepared_window(host.port,turn,item.preparation,session'Unchecked_Access,
          "Private native menu",compose'access);
      end if;
      item.state.surface:=HT.surface(item.preparation);
      if capacity_pressure or else busy_pressure or else output_pressure or else scroll/=No_Scroll or else ((activation_burst or else control_pressure) and then target_id=81) then
        -- Budget storage belongs to Runtime, not this Resource. Runtime
        -- remains alive until after the post-disposal baseline assertion.
        pressure_budget:=HT.resource(item.preparation).raster_budget;
        pressure_raster_baseline:=Guiyom.Raster_Allocation.snapshot(pressure_budget.all).reserved_bytes;
      end if;
      end_turn;
      declare
        model:Guiyom.Menus.Menu_Model_Access:=Guiyom.Menus.create;
        detached:aliased MV.Menu_View_Access:=Guiyom.Widget.Menu_View.Construction.create_flat_root(model);
        saved:constant MV.Menu_View_Access:=detached;
        widget:Guiyom.Widget.Widget_Access;
        lease:Guiyom.Session_Internals.Window_Call_Lease;
        rejected:Boolean:=False;
      begin
        Guiyom.Menus.destroy(model);
        require(Guiyom.Widget.Window.Presentation.try_acquire_window(item.window,widget,lease),"Published Window phase probe");
        begin Guiyom.Widget.Menu_View.Construction.attach_initial(widget,detached);
        exception when failure:Program_Error=>require(Ada.Exceptions.Exception_Message(failure)="Window: exact initial composition required",
          "Exact wrong-phase attachment rejection");rejected:=True;end;
        Guiyom.Session.Widget_Bridge.release_window_call(lease);
        require(rejected and then detached=saved,"Wrong-phase preflight preserves detached root ownership");
        widget:=Guiyom.Widget.Widget_Access(detached);Guiyom.Widget.destroy(widget);
        -- The consumed nonowning local access is never used again.
      end;
      definition.palette.background:=Guiyom.COLOR_WHITE;definition.palette.border:=Guiyom.COLOR_BLACK;
      definition.palette.item_fg:=[others=>Guiyom.COLOR_BLACK];
      definition.palette.item_bg:=[others=>(128,128,128,255)];
      definition.metrics.control_corner_radius:=0;definition.metrics.control_border_width:=0;
      definition.metrics.item_inset_horizontal:=0;definition.metrics.item_inset_vertical:=0;
      if scroll/=No_Scroll then definition.metrics.focus_ring_width:=0;end if;
      item.window.set_theme(definition);item.window.set_visible(True);
    end;
    procedure ready(item:in out Target;dispatch_selected:Boolean:=True) is
    begin
      for attempt in 1..2000 loop
        pump(dispatch_selected);
        if HT.resource(item.preparation).native_handle/=System.Null_Address then
          item.id:=content_surface_id(HT.resource(item.preparation).native_handle);query(item);
          exit when content.commits>0;
        end if;
        delay 0.001;
      end loop;
      require(item.id/=0 and then content.commits>0 and then content.held>0,"Actual prepared Menu Renderer/present");
      if scroll=No_Scroll then
        MW.geometry(item.window,item.rows,item.labels);
        for row of item.rows loop require(row.width>0 and then row.height>0 and then row.x>=0 and then row.y>=0 and then
          row.x+row.width<=240 and then row.y+row.height<=192,"Every flat row fits finite target");end loop;
        observe_pixels(item);item.baseline_digest:=observation.digest;
      end if;
    end;
    procedure native_retired(item:in out Target;dispatch_selected:Boolean:=True;require_pending_return:Boolean:=True) is
    begin
      for attempt in 1..32 loop
        pump(dispatch_selected);
        if not HB.snapshot(item.preparation).detached_after_return then
          begin_turn;HB.progress_target_retirement(host.port,turn,item.preparation,item.state.key);end_turn;
        end if;
        query(item);exit when content.surface_live=0 and then content.role_live=0;
      end loop;
      require(content.surface_live=0 and then content.role_live=0 and then content.detaches>0 and then content.held>0 and then
        (if require_pending_return then item.state.returns=0 else item.state.returns<=1),
        "Menu native retirement retains real buffer obligations");
    end;
    procedure finish_target(item:in out Target) is
      q:Content_Request;
    begin
      if selected=Menu_Snapshot_Lifetime then
        declare
          model:Guiyom.Menus.Menu_Model_Access:=Guiyom.Menus.create;
          root:aliased MV.Menu_View_Access:=Guiyom.Widget.Menu_View.Construction.create_flat_root(model);
          widget:Guiyom.Widget.Widget_Access;
        begin
          Guiyom.Menus.destroy(model);
          MW.destroyed_owner_preflight(item.window,root);
          widget:=Guiyom.Widget.Widget_Access(root);Guiyom.Widget.destroy(widget);
          -- The consumed nonowning local access is never used again.
        end;
      else
        item.window.destroy;
      end if;
      q.operation:=3;q.surface_id:=item.id;q.surface_instance:=item.instance;
      begin_turn;require(content_control(host.fixture,q,content)=0,"Menu actual post-native buffer releases");end_turn;
      for attempt in 1..32 loop
        pump;
        if not HB.snapshot(item.preparation).detached_after_return then
          begin_turn;HB.progress_target_retirement(host.port,turn,item.preparation,item.state.key);end_turn;
        end if;
        exit when HB.snapshot(item.preparation).detached_after_return;
      end loop;
      require(item.state.returns=1 and then HB.snapshot(item.preparation).detached_after_return,"Menu target returns exactly once");
      for action of item.actions loop Guiyom.Actions.release(action);end loop;
    end;
    procedure run_scroll_case is
      use type Guiyom.Menus.Item_Kind;
      subtype Row_Position is Positive range 1..260;
      subtype Eligible_ID is Positive range 1..256;
      type Seen_Set is array(Eligible_ID) of Boolean;
      seen:Seen_Set:=[others=>False];
      negative_seen:array(1..4) of Boolean:=[others=>False];
      type Ink_Strip is record
        position:Row_Position;
        identity:System.Address;
        label_bounds,strip:Guiyom.Rect;
        offset:Guiyom.Coord;
      end record;
      type Ink_Strips is array(1..256) of Ink_Strip;
      strips:Ink_Strips;
      strip_count:Natural:=0;
      clip_proved:Boolean:=False;
      resource:Guiyom.Display.Window_Resource_Access;
      surface:Surface_Context_Access;
      resource_hold:Guiyom.Display.Resource_Lease;
      current:MW.Scroll_Row_Observation;
      frozen_handle:Guiyom.Window_Handle;
      frozen_revision:Guiyom.Window_Control.Control_Revision;
      samples,down_steps,up_steps:Natural:=0;

      function inside(a,b:Guiyom.Rect) return Boolean is
      begin
        return a.width>0 and then a.height>0 and then a.x>=b.x and then a.y>=b.y and then
          a.x+a.width<=b.x+b.width and then a.y+a.height<=b.y+b.height;
      end;
      function intersects(a,b:Guiyom.Rect) return Boolean is
      begin
        return a.width>0 and then a.height>0 and then b.width>0 and then b.height>0 and then
          a.x<b.x+b.width and then b.x<a.x+a.width and then
          a.y<b.y+b.height and then b.y<a.y+a.height;
      end;
      function same_layout(a,b:MW.Scroll_Row_Observation) return Boolean is
      begin
        return a.current and then b.current and then a.layout_revision=b.layout_revision and then
          a.horizontal_offset=b.horizontal_offset and then a.vertical_offset=b.vertical_offset and then
          a.horizontal_maximum=b.horizontal_maximum and then a.vertical_maximum=b.vertical_maximum and then
          a.viewport_bounds=b.viewport_bounds;
      end;
      function observe(position:Row_Position) return MW.Scroll_Row_Observation is
        result:constant MW.Scroll_Row_Observation:=MW.observe_scroll_row(first.window,position);
        id:Natural:=0;
      begin
        require(result.current and then result.row_position=position,
          "Exact Scroll row belongs to current strict Window layout");
        if result.action_identity/=System.Null_Address then
          for index in first.actions'Range loop
            require(first.actions(index)/=null,"Independent Action identity hold remains owned");
            if first.actions(index).all'Address=result.action_identity then
              require(id=0,"Observed Action identity resolves uniquely");id:=index;
            end if;
          end loop;
        end if;
        require(id=scroll_id(position),"Actual Snapshot/activation datum identity equals immutable row specification");
        if id=0 then
          require(result.kind=Guiyom.Menus.Separator and then not result.enabled,
            "Separator has no eligible Action identity");
        else
          require(result.kind=Guiyom.Menus.Action_Item and then result.enabled=(id<=256),
            "Actual enabled Snapshot state matches immutable eligible set");
        end if;
        return result;
      end;
      procedure exact_target is
      begin
        require(Guiyom.Display.is_valid(resource_hold) and then resource_hold.res=resource and then
          resource=HT.resource(first.preparation) and then surface=first.state.surface and then
          HB.snapshot(host.port).phase=Host_Running and then not HB.snapshot(host.port).operation_borrowed and then
          first.window.is_visible and then not Boolean(surface.admission_closed) and then
          surface.host_input_revision=frozen_revision and then HT.handle(first.preparation)=frozen_handle and then
          Context_Access(host.port.ctx).admits_native_observation(frozen_handle) and then
          first.effect.callbacks=0 and then first.effect.effects=0,
          "Single current visible Scroll request retains exact Resource/input authority");
      end;
      function no_redraw_or_present return Boolean is
        clear:Boolean;
      begin
        Context_Access(host.port.ctx).pool_mutex.lock;
        clear:=not resource.has_pending_redraw;
        Context_Access(host.port.ctx).pool_mutex.unlock;
        for index in Guiyom.Frame_Index loop
          if resource.configuration_gate.frame_is_presenting(index) then clear:=False;end if;
        end loop;
        return clear;
      end;
      function free_cache return Boolean is
      begin
        for slot of surface.cache loop
          if slot.busy/=0 or else Guiyom.Display.is_valid(slot.hold) then return False;end if;
        end loop;
        return True;
      end;
      function quiet return Boolean is
      begin
        -- Sequential owner observations are valid only with this sole producer
        -- stopped and every prior submission/host callback already returned.
        return ST.capacity_probe_quiet_for_test(session) and then host_quiet_except_staging and then
          staging_empty and then no_redraw_or_present and then
          not Guiyom.Widget.Window.Tester.is_layout_pending(first.window) and then
          not Guiyom.Widget.Window.Tester.is_paint_pending(first.window);
      end;
      procedure strict_empty is
        event:Guiyom.Events.Event;found:Boolean;
      begin
        ST.dequeue_raw_event_for_test(session,event,found);
        if found then
          require(False,"Causal Scroll baseline has genuinely empty FIFO; finding payload is fatal kind=" &
          Guiyom.Events.Event_Type'Image(event.kind) & " sequence=" &
          Interfaces.Unsigned_64'Image(event.sequence_id) & " completed_frames=" & Natural'Image(samples));
        end if;
        require(quiet and then host_ready(Interfaces.C.int(host.fd),0)=0,
          "Empty dequeue leaves no readiness or producer debt before repaint");
      end;
      procedure release_all is
        slots:Slot_Observation;
      begin
        query(first);
        for id of content.buffers loop
          if id/=0 then
            require(slot_control(host.fixture,1,id,slots)=0 and then slots.failed=0,
              "All prior held Scroll buffers receive real peer release");
          end if;
        end loop;
      end;
      procedure finish_session_delivery is
      begin
        -- Host work follows Session delivery in pump and can append input.
        -- Deliver that input through normal semantics, never raw dequeue/drop.
        -- This finite opportunity budget is not an emptiness proof: all owner
        -- predicates and the fail-stop empty dequeue remain mandatory below.
        for opportunity in 1..2*Guiyom.MAX_EVENTS_PER_CYCLE loop
          ST.process_event_queue_opportunity_for_test(session);
        end loop;
        ST.publish_control_commands_for_test(session);
        host_only; -- settle ordinary credit/control wakes; may expose new debt
      end;
      procedure causal_frame is
        baseline_commits:Interfaces.Unsigned_32;
        before,after:MW.Scroll_Row_Observation;
        settled:Boolean:=False;
      begin
        -- No old/latest held buffer is kept as a convenient pixel oracle.
        -- Real release consumes listener redraw_requested before Ada publishes
        -- redraw debt; all such debt and presenting scopes must then settle.
        for attempt in 1..2000 loop
          pump;exact_target;release_all;pump;exact_target;
          if quiet and then free_cache then
            host_only;finish_session_delivery;
            query(first);
            if content.held=0 and then quiet and then free_cache and then
              host_ready(Interfaces.C.int(host.fd),0)=0 then
              before:=observe(1);
              settled:=before.current and then not before.paint_pending;
              exit when settled;
            end if;
          end if;
          delay 0.001;
        end loop;
        require(settled,"Prior Scroll buffers/releases/redraw/retry/Renderer/Session debts fully settle");
        strict_empty;
        query(first);baseline_commits:=content.commits;
        require(content.held=0 and then free_cache and then no_redraw_or_present,
          "Zero-held causal baseline excludes old readable pixels and pending retry");
        first.window.repaint; -- ordinary repaint, not automatic wheel publication
        settled:=False;
        for attempt in 1..2000 loop
          pump;exact_target;query(first);
          if content.commits>baseline_commits and then quiet then
            host_only;finish_session_delivery;
            if quiet and then host_ready(Interfaces.C.int(host.fd),0)=0 then
              after:=observe(1);settled:=same_layout(before,after) and then not after.paint_pending;
              exit when settled;
            end if;
          end if;
          delay 0.001;
        end loop;
        require(settled,"Ordinary repaint reaches stable exact Scroll geometry and actual peer pixels");
        strict_empty;query(first);
        require(content.commits=baseline_commits+1 and then content.held=1 and then
          content.width=256 and then content.height=256 and then content.stride=1024 and then
          content.format=0 and then content.surface_id=first.id and then content.surface_instance=first.instance,
          "Exactly one new held 256-square ARGB transaction follows the empty causal baseline");
        current:=observe(1);
        require(same_layout(before,current),"Repaint does not change Scroll offset/layout witness");
        samples:=samples+1;
      end;
      procedure pixels(rect:Guiyom.Rect;ink:Boolean) is
        q:Menu_Request;
        after:MW.Scroll_Row_Observation;
      begin
        require(inside(rect,(0,0,256,256)),"Positive bounded Scroll ROI before unsigned conversion");
        q.operation:=1;q.surface_id:=first.id;q.surface_instance:=first.instance;q.roi_count:=1;
        q.rois(1):=(Interfaces.Unsigned_32(rect.x),Interfaces.Unsigned_32(rect.y),
          Interfaces.Unsigned_32(rect.width),Interfaces.Unsigned_32(rect.height));
        require(menu_control(host.fixture,q,observation)=0 and then observation.failed=0 and then
          observation.width=256 and then observation.height=256 and then observation.stride=1024 and then
          observation.format=0 and then observation.pixels=65_536 and then observation.opaque=65_536 and then
          observation.rois(1).pixels=Interfaces.Unsigned_32(rect.width*rect.height) and then
          observation.rois(1).opaque=observation.rois(1).pixels,
          "Actual latest causal held SHM has exact opaque bounded ROI");
        if ink then
          require(observation.rois(1).nonbackground>0 and then
            observation.rois(1).nonbackground<observation.rois(1).pixels,
            "Unhovered white label interior contains real glyph ink, not solid decoration");
        else
          require(observation.rois(1).nonbackground=0,"Projected ink is actually clipped to white padding");
        end if;
        after:=observe(1);require(same_layout(current,after),"Peer read preserves frozen geometry/offset witness");
      end;
      procedure input(operation:Interfaces.Unsigned_32;rect:Guiyom.Rect) is
        q:Menu_Request;
      begin
        require(inside(rect,(0,0,256,256)),"Native Scroll coordinates come from positive in-surface geometry");
        q.operation:=operation;q.surface_id:=first.id;q.surface_instance:=first.instance;
        q.x:=Interfaces.Integer_32(rect.x+rect.width/2);q.y:=Interfaces.Integer_32(rect.y+rect.height/2);
        require(menu_control(host.fixture,q,observation)=0,"Exact native Scroll input operation");
      end;
      procedure negative_click(rect:Guiyom.Rect) is
      begin
        begin_turn;input(2,rect);input(3,rect);input(4,rect);input(5,rect);end_turn;
        for attempt in 1..2*Guiyom.MAX_EVENTS_PER_CYCLE loop pump;end loop;
        exact_target;
        require(first.effect.callbacks=0 and then first.effect.effects=0,
          "Actual disabled/separator/clipped native click causes no Action and preserves visible request");
        causal_frame;
      end;
      procedure check_clip is
        row:MW.Scroll_Row_Observation;
        translated:Guiyom.Rect;
        eligible:MW.Scroll_Row_Observation;
      begin
        if clip_proved then return;end if;
        for index in 1..strip_count loop
          row:=observe(strips(index).position);
          require(same_layout(current,row) and then row.action_identity=strips(index).identity and then
            row.label_bounds.width=strips(index).label_bounds.width and then
            row.label_bounds.height=strips(index).label_bounds.height and then
            row.label_bounds.x=strips(index).label_bounds.x and then
            row.label_bounds.y-strips(index).label_bounds.y=strips(index).offset-row.vertical_offset,
            "Clipping witness retains actual row/Action identity and exact integral projection without reshaping");
          translated:=strips(index).strip;
          translated.y:=translated.y+row.label_bounds.y-strips(index).label_bounds.y;
          if inside(translated,row.label_bounds) and then inside(translated,(0,0,256,256)) and then
            not intersects(translated,row.viewport_bounds) then
            for position in Row_Position loop
              eligible:=observe(position);
              require(same_layout(current,eligible),"No mixed geometry while proving clip negative hit region");
              if eligible.enabled then
                require(not intersects(translated,eligible.visible_row),
                  "Clipped projected-ink strip intersects no eligible visible hit region");
              end if;
            end loop;
            pixels(translated,False);
            negative_click(translated);clip_proved:=True;exit;
          end if;
        end loop;
      end;
      procedure capture_ink_strips is
        row:MW.Scroll_Row_Observation;
        q:Menu_Request;
      begin
        strip_count:=0;
        if clip_proved then return;end if;
        for position in Row_Position loop
          row:=observe(position);
          require(same_layout(current,row),"Clipping source samples use one current layout");
          if row.action_identity/=System.Null_Address and then not row.hovered and then not row.pressed and then
            inside(row.label_bounds,row.viewport_bounds) and then inside(row.label_bounds,(0,0,256,256)) then
            for y in row.label_bounds.y..row.label_bounds.y+row.label_bounds.height-1 loop
              q:=(others=><>);q.operation:=1;q.surface_id:=first.id;q.surface_instance:=first.instance;q.roi_count:=1;
              q.rois(1):=(Interfaces.Unsigned_32(row.label_bounds.x),Interfaces.Unsigned_32(y),
                Interfaces.Unsigned_32(row.label_bounds.width),1);
              require(menu_control(host.fixture,q,observation)=0 and then observation.failed=0,
                "Real held frame supplies positive copied ink-strip evidence before release");
              if observation.rois(1).nonbackground>0 then
                require(strip_count<strips'Length,"Fixed256 strip proof bound cannot grow");
                strip_count:=strip_count+1;
                strips(strip_count):=(position,row.action_identity,row.label_bounds,
                  (row.label_bounds.x,y,row.label_bounds.width,1),row.vertical_offset);
              end if;
            end loop;
          end if;
        end loop;
        row:=observe(1);require(same_layout(current,row),"Ink-source strip observations preserve geometry");
      end;
      procedure coverage_sample is
        row:MW.Scroll_Row_Observation;
        id:Natural;
        negative_index:Natural;
      begin
        for position in Row_Position loop
          row:=observe(position);
          require(same_layout(current,row),"Visibility set never mixes layout/offset revisions");
          require(not row.hovered and then not row.pressed,"No hover/press fill contaminates wheel glyph evidence");
          id:=scroll_id(position);
          if row.enabled and then inside(row.row_bounds,row.viewport_bounds) and then
            inside(row.label_bounds,row.viewport_bounds) then
            pixels(row.label_bounds,True);seen(id):=True;
          elsif inside(row.row_bounds,row.viewport_bounds) and then (id>256 or else id=0) then
            negative_index:=(case position is when 2=>1,when 3=>2,when 131=>3,when 132=>4,when others=>0);
            require(negative_index/=0,"Only declared negative rows are ineligible");
            if not negative_seen(negative_index) then
              negative_click(row.row_bounds);negative_seen(negative_index):=True;
            end if;
          end if;
        end loop;
      end;
      procedure wheel(down:Boolean) is
        before:constant MW.Scroll_Row_Observation:=current;
      begin
        capture_ink_strips;
        begin_turn;
        input(2,before.viewport_bounds);input((if down then 6 else 7),before.viewport_bounds);
        input(5,before.viewport_bounds);end_turn;
        -- Leave is delivered and all old rendering/release debt drains before
        -- the repaint baseline. This is native wheel, never semantic reveal.
        causal_frame;
        require((if down then current.vertical_offset>before.vertical_offset else
          current.vertical_offset<before.vertical_offset),"Actual native wheel makes directed offset progress");
        check_clip;coverage_sample;
      end;
      procedure native_select(id:Eligible_ID) is
        row:MW.Scroll_Row_Observation;
        pressed:Boolean:=False;
      begin
        -- Caller navigation is deliberate semantic reveal, not native keyboard
        -- or part of the wheel-only coverage proof.
        require(MV.navigate(first.window,(if id=256 then MV.Last_Item else MV.First_Item)),
          "Representative selection uses existing caller-semantic reveal");
        if id=128 then
          for step in 2..128 loop
            require(MV.navigate(first.window,MV.Next_Item),"Semantic middle reveal skips actual disabled/separator rows");
          end loop;
        end if;
        causal_frame;
        row:=observe(scroll_position(id));
        require(same_layout(current,row) and then inside(row.row_bounds,row.viewport_bounds) and then
          inside(row.label_bounds,row.viewport_bounds),"Representative Action is fully visible with exact identity");
        pixels(row.label_bounds,True);
        begin_turn;input(2,row.row_bounds);end_turn;
        causal_frame;
        row:=observe(scroll_position(id));
        require(row.hovered and then not row.pressed,"Actual native hover precedes representative press");
        declare q:Menu_Request;begin
          q.operation:=1;q.surface_id:=first.id;q.surface_instance:=first.instance;q.roi_count:=1;
          q.rois(1):=(Interfaces.Unsigned_32(row.row_bounds.x+row.row_bounds.width-2),
            Interfaces.Unsigned_32(row.row_bounds.y+row.row_bounds.height/2),1,1);
          require(menu_control(host.fixture,q,observation)=0 and then observation.rois(1).nonbackground=1,
            "Actual native hover interior is painted in the causal held frame");
        end;
        begin_turn;input(3,row.row_bounds);end_turn;
        for attempt in 1..2*Guiyom.MAX_EVENTS_PER_CYCLE loop
          pump;row:=observe(scroll_position(id));pressed:=row.pressed;exit when pressed;
        end loop;
        require(pressed and then first.effect.callbacks=0,"Real representative press reaches Button capture before release");
        begin_turn;input(4,row.row_bounds);end_turn;
        for attempt in 1..2*Guiyom.MAX_EVENTS_PER_CYCLE loop
          pump;exit when first.effect.effects=1;
        end loop;
        require(first.effect.callbacks=1 and then first.effect.effects=1 and then first.effect.selected=id and then
          first.effect.rejected=0 and then not first.window.is_visible,
          "Exact representative native Action selects once after logical Hide");
        require(not MV.navigate(first.window,MV.Activate_Current),"Selected one-shot request cannot activate twice");
      end;
    begin
      Context_Access(host.port.ctx).acquire_resource_lease(HT.handle(first.preparation),resource_hold);
      require(Guiyom.Display.is_valid(resource_hold),"Scroll keeps exact Resource storage during every cache observation");
      resource:=resource_hold.res;surface:=first.state.surface;
      frozen_handle:=HT.handle(first.preparation);frozen_revision:=surface.host_input_revision;
      require(frozen_revision/=0,"Scroll uses first admitted one-shot input epoch");
      causal_frame;
      if scroll=Wheel_Coverage_Cancel then
        require(current.vertical_offset=0 and then current.vertical_maximum>0 and then
          current.horizontal_offset=0 and then current.horizontal_maximum=0,
          "Short-label large menu starts at actual finite vertical-only origin");
        coverage_sample;
        for step in 1..260*4 loop
          exit when current.vertical_offset=current.vertical_maximum;
          wheel(True);down_steps:=down_steps+1;
        end loop;
        require(current.vertical_offset=current.vertical_maximum and then down_steps>1,
          "Bounded real wheel traversal reaches actual maximum through intermediate offsets");
        for step in 1..260*4 loop
          exit when current.vertical_offset=0;
          wheel(False);up_steps:=up_steps+1;
        end loop;
        require(current.vertical_offset=0 and then up_steps>1,"Real reverse wheel returns to origin");
        for id in seen'Range loop require(seen(id),"Every exact eligible Action ID has actual fully visible glyph evidence");end loop;
        for negative of negative_seen loop require(negative,"Both disabled and both separator native negative clicks executed");end loop;
        require(clip_proved,"Previously positive ink is observed clipped outside the real viewport");
        declare row:MW.Scroll_Row_Observation:=observe(1);pressed:Boolean:=False;begin
          begin_turn;input(2,row.row_bounds);input(3,row.row_bounds);end_turn;
          for attempt in 1..2*Guiyom.MAX_EVENTS_PER_CYCLE loop
            pump;row:=observe(1);pressed:=row.pressed;exit when pressed;
          end loop;
          require(pressed and then first.effect.callbacks=0,"Cancellation starts with actually delivered captured press");
          require(MV.navigate(first.window,MV.Dismiss),"Existing Dismiss logically closes captured request");
          first.effect.pending:=False;
          -- No host work between Dismiss and this actual wire Release. The
          -- fixture still owns the real role/surface; normal dispatch follows.
          begin_turn;input(4,row.row_bounds);end_turn;
          for attempt in 1..2*Guiyom.MAX_EVENTS_PER_CYCLE loop pump;end loop;
          require(first.effect.callbacks=0 and then first.effect.effects=0 and then not first.window.is_visible,
            "Late real Release after delivered-press Dismiss produces no Action");
        end;
        Ada.Text_IO.Put_Line("SCROLL coverage eligible 256 negatives 4 clip 1 down" & Natural'Image(down_steps) &
          " up" & Natural'Image(up_steps) & " causal-frames" & Natural'Image(samples));
      else
        native_select((case scroll is when Select_First=>1,when Select_Middle=>128,when Select_Last=>256,
          when others=>raise Program_Error with "Invalid representative Scroll mode"));
      end if;
      Guiyom.Display.release(resource_hold); -- once; any uncertainty is outer fail-stop
    end run_scroll_case;

    procedure run_busy_pressure is
      use type Interfaces.Unsigned_8;
      subtype Active_Slot is Guiyom.Frame_Index range 0..2;
      subtype Byte_Index is Natural range 0..184_319;
      type SHM_Bytes is array(Byte_Index) of Interfaces.Unsigned_8;
      for SHM_Bytes'Component_Size use 8;
      type Copies is array(Active_Slot) of SHM_Bytes;
      type Copies_Access is access Copies;
      procedure free is new Ada.Unchecked_Deallocation(Copies,Copies_Access);
      package Bytes_Conversions is new System.Address_To_Access_Conversions(SHM_Bytes);
      type Slot_Witness is record
        id:Interfaces.Unsigned_32;
        address,pool,buffer,listener:System.Address;
        fd,size:Interfaces.C.int;
        resource:Guiyom.Display.Window_Resource_Access;
      end record;
      type Witnesses is array(Active_Slot) of Slot_Witness;
      saved:Witnesses;
      copies_owner:Copies_Access:=null;
      copies_owned:Boolean:=False;
      output_started,output_verified:Boolean:=False;
      lease:Guiyom.Display.Resource_Lease;
      lease_owned:Boolean:=False;
      surface:Surface_Context_Access;
      resource:Guiyom.Display.Window_Resource_Access;
      definition:Guiyom.Theme.Definition:=Guiyom.Theme.default_definition;
      slots:Slot_Observation;
      baseline_commits,baseline_pixel:Interfaces.Unsigned_32;
      release_count:Interfaces.C.int;
      baseline_reserved,baseline_shm:Guiyom.Raster_Allocation_Byte_Count;
      frozen_revision:Guiyom.Window_Control.Control_Revision;
      exact_handle:Guiyom.Window_Handle;
      final_pixel:constant Interfaces.Unsigned_32:=16#ff115395#;
      redraw:Boolean;
      procedure current_target is
      begin
        require(HB.snapshot(host.port).phase=Host_Running and then first.window.is_visible and then
          Guiyom.Display.is_valid(lease) and then lease.res=resource and then
          HT.resource(first.preparation)=resource and then first.state.surface=surface and then
          not Boolean(surface.admission_closed) and then surface.host_input_revision=frozen_revision and then
          HT.handle(first.preparation)=exact_handle and then Context_Access(host.port.ctx).admits_native_observation(exact_handle) and then
          first.effect.callbacks=0 and then first.effect.effects=0,"Busy exact current target and input epoch remain unchanged");
      end;
      function no_redraw return Boolean is
        quiet:Boolean;
      begin
        Context_Access(host.port.ctx).pool_mutex.lock;
        quiet:=not resource.has_pending_redraw and then not Context_Access(host.port.ctx).pending_window_event_delivery;
        Context_Access(host.port.ctx).pool_mutex.unlock;
        return quiet;
      end;
      procedure quiet is
        settled:Boolean:=False;
      begin
        for attempt in 1..2000 loop
          pump;current_target;
          if ST.capacity_probe_quiet_for_test(session) and then host_quiet_except_staging and then staging_empty and then no_redraw then
            host_only;
            settled:=ST.capacity_probe_quiet_for_test(session) and then host_quiet_except_staging and then
              staging_empty and then no_redraw and then host_ready(Interfaces.C.int(host.fd),0)=0;
            exit when settled;
          end if;
          delay 0.001;
        end loop;
        require(settled,"Busy fixture quiet owners exclude unrelated redraw and late wake producer");
      end;
      function all_busy return Boolean is
      begin
        for index in Active_Slot loop
          if not surface.cache(index).initialized or else surface.cache(index).busy/=1 or else
            not Guiyom.Display.is_valid(surface.cache(index).hold) then return False;end if;
        end loop;
        return True;
      end;
      procedure exact_geometry is
      begin
        require(content.width=240 and then content.height=192 and then content.stride=960 and then
          content.format=0 and then content.pixels_checked=46_080 and then content.surface_id=first.id and then
          content.surface_instance=first.instance and then content.surface_live=1 and then content.role_live=1,
          "Actual committed ARGB8888 exact extent has no row padding or uninitialized tail");
      end;
      procedure validate_slot(index:Active_Slot;compare_owner:Boolean) is
        item:Cached_Buffer renames surface.cache(index);
        id:Interfaces.Unsigned_32;
        matches:Natural:=0;
      begin
        current_target;exact_geometry;
        -- Pool proxy and backing fd are construction-only authority. Normal
        -- present consumes them before initialized=True; buffer/mmap/listener
        -- and the exact slot hold are the durable published owners.
        require(item.initialized and then item.busy=1 and then Guiyom.Display.is_valid(item.hold) and then
          item.hold.res=resource and then item.w=240 and then item.h=192 and then item.size=184_320 and then
          item.addr/=System.Null_Address and then item.fd=-1 and then
          item.pool=System.Null_Address and then item.wl_buffer/=System.Null_Address and then
          item.listener/=System.Null_Address and then not item.cleanup_uncertain,
          "Exact held allocation and Resource lease precede every SHM dereference");
        id:=slot_proxy_id(item.wl_buffer);
        for held_id of content.buffers loop if held_id=id then matches:=matches+1;end if;end loop;
        require(id/=0 and then matches=1 and then mapping_alive(item.addr,item.size)=1,
          "Actual peer-held unique buffer ID and live complete mapping");
        if compare_owner then
          require(id=saved(index).id and then item.addr=saved(index).address and then
            item.pool=saved(index).pool and then item.wl_buffer=saved(index).buffer and then
            item.listener=saved(index).listener and then item.fd=saved(index).fd and then
            item.size=saved(index).size and then item.hold.res=saved(index).resource,
            "Busy refusal never replaces exact native storage owner");
        end if;
      end;
      procedure release_copies is
      begin
        if copies_owned then copies_owned:=False;free(copies_owner);end if;
      end;
      procedure release_lease is
      begin
        if lease_owned then lease_owned:=False;Guiyom.Display.release(lease);end if;
      end;
      procedure run_output_transaction is
        package Pixel_Conversions is new System.Address_To_Access_Conversions(Interfaces.Unsigned_32);
        request:Output_Request;
        paused,blocked,observed:Output_Observation;
        filler:Content_Observation;
        qualifications_before:Natural;
        available,settled:Boolean:=False;
        function all_available return Boolean is
        begin
          for index in Active_Slot loop
            if surface.cache(index).busy/=0 or else Guiyom.Display.is_valid(surface.cache(index).hold) then return False;end if;
          end loop;
          return True;
        end;
        procedure stable_storage(index:Active_Slot) is
          item:Cached_Buffer renames surface.cache(index);
        begin
          current_target;
          require(item.initialized and then not item.cleanup_uncertain and then item.w=240 and then item.h=192 and then
            item.size=184_320 and then item.addr=saved(index).address and then item.addr/=System.Null_Address and then
            item.wl_buffer=saved(index).buffer and then item.wl_buffer/=System.Null_Address and then
            slot_proxy_id(item.wl_buffer)=saved(index).id and then item.listener=saved(index).listener and then
            item.listener/=System.Null_Address and then item.pool=System.Null_Address and then item.fd=-1 and then
            mapping_alive(item.addr,item.size)=1,"Output uses exact initialized prewarmed mapping without construction ownership");
        end;
        procedure exact_output(value:Output_Observation;phase:Interfaces.Unsigned_32) is
        begin
          require(value.signature=16#4f555452# and then value.version=1 and then value.payload_bytes=120 and then
            value.failed=0 and then value.phase=phase and then value.generation=1 and then
            value.filler_id=request.filler_id and then value.filler_instance=request.filler_instance and then
            value.target_id=request.target_id and then value.target_instance=request.target_instance and then
            value.target_surface_live=1 and then value.target_role_live=1 and then value.pause_count=1,
            "Exact typed output phase and immutable peer identities");
        end;
        procedure paused_baseline(value:Output_Observation) is
        begin
          require(value.commits=paused.commits and then value.held=0 and then
            value.damages_before=paused.damages_before and then value.damages_observed=paused.damages_before,
            "Copied peer commit and filler counts stay frozen while exact server handler is parked");
        end;
      begin
        require(Output_Request'Size=36*8 and then Output_Observation'Size=120*8,"Exact output fixture ABI");
        -- Capture only small scalar witnesses. Output never allocates C2g's heap copies.
        for index in Active_Slot loop
          validate_slot(index,False);
          declare item:Cached_Buffer renames surface.cache(index);begin
            saved(index):=(slot_proxy_id(item.wl_buffer),item.addr,item.pool,item.wl_buffer,item.listener,item.fd,item.size,item.hold.res);
          end;
        end loop;
        require(saved(0).id/=saved(1).id and then saved(0).id/=saved(2).id and then saved(1).id/=saved(2).id,
          "Output prewarm uses three distinct actual buffer identities");
        -- All peer operations here precede pause. Drain any already-requested
        -- release redraw naturally; never clear a private listener flag.
        for round in 1..4 loop
          query(first);
          begin_turn;
          for id of content.buffers loop
            if id/=0 then
              require(id=saved(0).id or else id=saved(1).id or else id=saved(2).id,"Prewarm release exact known buffer ID");
              require(slot_control(host.fixture,1,id,slots)=0 and then slots.failed=0,"Output prewarm actual peer release");
            end if;
          end loop;
          require(host_sync(host.fixture)>=0,"Output prewarm real release dispatch");
          if selected_queue then require(role_dispatch(host.fixture,1)>=0,"Output prewarm selected release dispatch");end if;
          end_turn;
          quiet;query(first);exact_geometry;
          available:=all_available and then content.held=0;
          exit when available;
        end loop;
        require(available,"Three actual initialized slots available before output pause");
        for index in Active_Slot loop stable_storage(index);end loop;
        baseline_commits:=content.commits;baseline_pixel:=content.pixel;
        require(baseline_pixel/=final_pixel,"Output intended new color differs from committed baseline");
        baseline_reserved:=Guiyom.Raster_Allocation.snapshot(pressure_budget.all).reserved_bytes;
        baseline_shm:=Guiyom.Raster_Allocation.reserved_bytes(surface.raster_reservation);
        declare q:Content_Request;begin
          q.operation:=1;q.surface_id:=content_surface_id(host_surface(host.fixture));
          require(content_control(host.fixture,q,filler)=0 and then filler.failed=0 and then filler.surface_live=1 and then
            filler.role_live=0 and then filler.commits=0 and then filler.surface_instance/=0,
            "Exact existing host-owned roleless filler surface before pause");
          request.filler_id:=q.surface_id;request.filler_instance:=filler.surface_instance;
        end;
        request.target_id:=first.id;request.target_instance:=first.instance;
        require(request.filler_id/=request.target_id,"Output filler never targets Guiyom content surface");
        require(role_snapshot(host.fixture,role)=0 and then role.active=1 and then
          role.epoch=first.state.key.activation_epoch and then role.request=first.state.key.request,
          "Output keeps actual committed-local host authority");
        declare event:Guiyom.Events.Event;found:Boolean;begin
          ST.dequeue_raw_event_for_test(session,event,found);
          require(not found,"Output strict empty FIFO precondition; found payload is fail-stop");
        end;
        require(ST.capacity_probe_quiet_for_test(session) and then host_quiet_except_staging and then staging_empty and then
          no_redraw and then host_ready(Interfaces.C.int(host.fd),0)=0 and then native_display_error(host_display(host.fixture))=0,
          "Output owner quiet and no host wake after strict empty dequeue");
        begin_turn;
        output_started:=True; -- unknown acknowledgment is not permission for cleanup
        require(output_pause(host.fixture,request,paused)=0,"Real output peer pause acknowledgment");
        exact_output(paused,1);
        require(paused.commits=baseline_commits and then paused.held=0 and then paused.emitted=0 and then
          paused.initial_flushes=0 and then paused.resume_count=0 and then paused.final_observation_count=0,
          "Peer parked before filler and before any new Guiyom content");
        require(output_fill_until_blocked(host.fixture,1,blocked)=0,"Bounded real host output fill reaches EAGAIN");
        exact_output(blocked,2);paused_baseline(blocked);
        require(blocked.initial_eagain=1 and then blocked.last_errno=Interfaces.Unsigned_32(Clair.Errno.EAGAIN) and then
          blocked.emitted in 16..65_536 and then blocked.emitted mod 16=0 and then
          blocked.initial_flushes=blocked.emitted/16 and then blocked.output_interest=1 and then
          blocked.retry_flushes=0 and then blocked.retry_polls=0 and then blocked.flush_completed=0,
          "Actual EAGAIN receipt precedes normal Guiyom publication, no explicit retry");
        end_turn;
        qualifications_before:=first.state.content_qualifications;
        definition.palette.background:=(red=>17,green=>83,blue=>149,alpha=>255);
        first.window.set_theme(definition);
        -- PARKED: never pump/query/sync/role_dispatch/control a peer here.
        -- Existing qualifier content_current/role_snapshot are client-local.
        for attempt in 1..2000 loop
          ST.process_event_queue_opportunity_for_test(session);ST.publish_control_commands_for_test(session);
          host_only;current_target;
          declare busy:Natural:=0;begin
            for index in Active_Slot loop
              stable_storage(index);
              if surface.cache(index).busy/=0 then
                require(surface.cache(index).busy=1 and then Guiyom.Display.is_valid(surface.cache(index).hold) and then
                  surface.cache(index).hold.res=resource,"Output publication retains exact native buffer Resource hold");
                require(Pixel_Conversions.To_Pointer(surface.cache(index).addr).all=final_pixel,
                  "Actual published SHM pixel is intended new color while peer remains parked");
                busy:=busy+1;
              end if;
            end loop;
            settled:=busy=1 and then first.state.content_qualifications>qualifications_before and then
              ST.capacity_probe_quiet_for_test(session) and then host_quiet_except_staging and then staging_empty and then no_redraw;
          end;
          require(native_display_error(host_display(host.fixture))=0,"No library error from normal blocked-output marshalling");
          exit when settled;
          delay 0.001;
        end loop;
        require(settled and then Guiyom.Raster_Allocation.snapshot(pressure_budget.all).reserved_bytes=baseline_reserved and then
          Guiyom.Raster_Allocation.reserved_bytes(surface.raster_reservation)=baseline_shm and then not surface.cache(3).initialized,
          "Normal exact content transaction marshals after EAGAIN using unchanged initialized storage");
        require(output_snapshot(host.fixture,1,observed)=0,"Copied parked output observation after real publication");
        exact_output(observed,2);paused_baseline(observed);
        require(observed.emitted=blocked.emitted and then observed.initial_flushes=blocked.initial_flushes and then
          observed.initial_eagain=1 and then observed.output_interest=1 and then observed.retry_flushes=0 and then
          observed.retry_polls=0 and then observed.flush_completed=0 and then observed.resume_count=0,
          "No explicit host flush retry or peer consumption while publishing Guiyom after EAGAIN");
        begin_turn;
        require(output_resume(host.fixture,1,observed)=0,"Dedicated condition resume without ordinary RPC");
        exact_output(observed,3);require(observed.resume_count=1,"One output peer resume");
        require(output_retry_writable(host.fixture,1,observed)=0,"Actual POLLOUT-qualified host output completion");
        exact_output(observed,4);
        require(observed.output_interest=0 and then observed.flush_completed=1 and then observed.last_errno=0 and then
          observed.retry_flushes>0 and then observed.retry_flushes=observed.writable_observations and then
          observed.retry_polls>=observed.retry_flushes and then observed.retry_polls<=65_536 and then
          observed.retry_eagain+1=observed.retry_flushes and then observed.initial_eagain=1 and then
          observed.emitted=blocked.emitted,"Every explicit retry has readiness and completion is distinct from initial refusal");
        -- Only now may a new sync request be marshalled. Independent control
        -- replies alone cannot prove earlier display-stream consumption.
        require(host_sync(host.fixture)>=0,"Ordered post-success DISPLAY stream sync acknowledgment");
        if selected_queue then require(role_dispatch(host.fixture,1)>=0,"Post-success original selected queue dispatch");end if;
        request.operation:=2;request.generation:=1;
        require(output_verify(host.fixture,request,observed)=0,"Final exact server output ledger after display barrier");
        exact_output(observed,5);
        require(observed.final_observation_count=1 and then observed.resume_count=1 and then
          observed.damages_observed=observed.damages_before+blocked.emitted and then
          observed.commits=baseline_commits+1 and then observed.held=1,
          "Exactly one new Guiyom peer commit and exact bounded host filler conservation");
        query(first);exact_geometry;
        require(content.commits=baseline_commits+1 and then content.pixel=final_pixel and then content.held=1,
          "Actual post-EAGAIN peer commit has intended exact opaque ARGB content");
        end_turn;
        current_target;
        require(Guiyom.Raster_Allocation.snapshot(pressure_budget.all).reserved_bytes=baseline_reserved and then
          Guiyom.Raster_Allocation.reserved_bytes(surface.raster_reservation)=baseline_shm,
          "Output recovery preserves fixed renderer and native storage reservation");
        output_verified:=True;
        release_lease;
        first.effect.pending:=False;
        require(MV.navigate(first.window,MV.Dismiss),"Verified output menu cancellation without Action");
      end run_output_transaction;
    begin
      exact_handle:=HT.handle(first.preparation);surface:=first.state.surface;
      Context_Access(host.port.ctx).acquire_resource_lease(exact_handle,lease);
      require(Guiyom.Display.is_valid(lease),"Busy snapshot explicit Resource lease");lease_owned:=True;
      resource:=lease.res;frozen_revision:=surface.host_input_revision;
      definition.palette.background:=Guiyom.COLOR_WHITE;definition.palette.border:=Guiyom.COLOR_BLACK;
      definition.palette.item_fg:=[others=>Guiyom.COLOR_BLACK];
      definition.palette.item_bg:=[others=>(128,128,128,255)];
      definition.metrics.control_corner_radius:=0;definition.metrics.control_border_width:=0;
      definition.metrics.item_inset_horizontal:=0;definition.metrics.item_inset_vertical:=0;
      quiet;query(first);exact_geometry;
      require(content.pixel=16#ffffffff#,"Initial actual root fill is intended opaque white");
      -- Fill only actual production indices through sequential ordinary paints.
      -- No native input, manually published slot, release or role-index mutation.
      for iteration in 1..12 loop
        exit when all_busy;
        declare
          old_count:constant Interfaces.Unsigned_32:=content.commits;
          old_pixel:constant Interfaces.Unsigned_32:=content.pixel;
          channel:constant Interfaces.Unsigned_8:=Interfaces.Unsigned_8(32+iteration*8);
          expected:constant Interfaces.Unsigned_32:=16#ff000000# or
            Interfaces.Shift_Left(Interfaces.Unsigned_32(channel),16) or 16#00004020#;
        begin
          definition.palette.background:=(red=>channel,green=>64,blue=>32,alpha=>255);
          first.window.set_theme(definition);quiet;query(first);exact_geometry;
          require((content.commits>old_count and then content.pixel=expected) or else
            (content.commits=old_count and then content.pixel=old_pixel),
            "Each real paint commit has intended color, refused paint preserves prior committed color");
        end;
      end loop;
      require(all_busy and then content.held=3 and then not surface.cache(3).initialized and then
        surface.cache(3).busy=0 and then not Guiyom.Display.is_valid(surface.cache(3).hold) and then
        surface.cache(3).size=0 and then surface.cache(3).addr=System.Null_Address and then
        surface.cache(3).pool=System.Null_Address and then surface.cache(3).wl_buffer=System.Null_Address and then
        surface.cache(3).listener=System.Null_Address and then surface.cache(3).fd=-1,
        "Three actual Renderer indices held; fourth representation slot not manufactured");
      if output_pressure then run_output_transaction;return;end if;
      baseline_commits:=content.commits;baseline_pixel:=content.pixel;
      require(baseline_pixel/=final_pixel,"Final color differs from retained setup pixels");
      baseline_reserved:=Guiyom.Raster_Allocation.snapshot(pressure_budget.all).reserved_bytes;
      baseline_shm:=Guiyom.Raster_Allocation.reserved_bytes(surface.raster_reservation);
      require(Copies'Size=552_960*8,"Exact finite test snapshot heap budget");
      copies_owner:=new Copies;copies_owned:=True;
      for index in Active_Slot loop
        validate_slot(index,False);
        declare
          item:Cached_Buffer renames surface.cache(index);
          bytes:constant Bytes_Conversions.Object_Pointer:=Bytes_Conversions.To_Pointer(item.addr);
        begin
          saved(index):=(slot_proxy_id(item.wl_buffer),item.addr,item.pool,item.wl_buffer,item.listener,item.fd,item.size,item.hold.res);
          for byte in Byte_Index loop copies_owner(index)(byte):=bytes.all(byte);end loop;
        end;
      end loop;
      require(saved(0).id/=saved(1).id and then saved(0).id/=saved(2).id and then saved(1).id/=saved(2).id,
        "Renderer slot identities match a distinct peer-held ID set, not server array positions");
      definition.palette.background:=(red=>17,green=>83,blue=>149,alpha=>255);
      first.window.set_theme(definition);quiet;query(first);exact_geometry;
      require(content.commits=baseline_commits and then content.pixel=baseline_pixel and then content.held=3 and then
        Guiyom.Raster_Allocation.snapshot(pressure_budget.all).reserved_bytes=baseline_reserved and then
        Guiyom.Raster_Allocation.reserved_bytes(surface.raster_reservation)=baseline_shm and then
        not surface.cache(3).initialized and then surface.cache(3).size=0 and then
        surface.cache(3).busy=0 and then not Guiyom.Display.is_valid(surface.cache(3).hold) and then
        surface.cache(3).addr=System.Null_Address and then surface.cache(3).pool=System.Null_Address and then
        surface.cache(3).wl_buffer=System.Null_Address and then surface.cache(3).listener=System.Null_Address and then
        surface.cache(3).fd=-1,
        "Busy normal present adds no commit, allocation, reservation or fourth cache entry");
      for index in Active_Slot loop
        validate_slot(index,True);
        declare bytes:constant Bytes_Conversions.Object_Pointer:=Bytes_Conversions.To_Pointer(surface.cache(index).addr);begin
          for byte in Byte_Index loop
            require(bytes.all(byte)=copies_owner(index)(byte),"Every peer-held SHM byte unchanged by refused present");
          end loop;
        end;
      end loop;
      -- Successful empty dequeue is a strict setup precondition, not a drain.
      -- Finding a payload consumes it and immediately fails this isolated test.
      declare event:Guiyom.Events.Event;found:Boolean;begin
        ST.dequeue_raw_event_for_test(session,event,found);
        require(not found,"Busy causal baseline has no already queued Session redraw");
      end;
      require(ST.capacity_probe_quiet_for_test(session) and then host_quiet_except_staging and then
        no_redraw and then host_ready(Interfaces.C.int(host.fd),0)=0,
        "After strict empty dequeue, no unrelated host wake precedes real releases");
      if single_credit<0 then release_copies;end if;
      require(slot_control(host.fixture,2,0,slots)=0 and then slots.failed=0 and then slots.held=3,"Observe actual release ledger before bounded live release batch");
      release_count:=slots.releases;
      begin_turn;
      if single_credit>=0 then
        require(single_credit in 0..2,"Single credit is an actual initialized native slot");
        require(slot_control(host.fixture,1,saved(Guiyom.Frame_Index(single_credit)).id,slots)=0 and then
          slots.failed=0 and then slots.held=2 and then slots.releases=release_count+1,
          "Exactly one real peer release preserves the other two outstanding buffers");
      else
        for index in Active_Slot loop
          require(slot_control(host.fixture,1,saved(index).id,slots)=0 and then slots.failed=0 and then
            slots.held=2-Interfaces.C.int(index) and then slots.releases=release_count+Interfaces.C.int(index)+1,
            "Release exact held busy buffer through real peer with exact global accounting");
        end loop;
        require(slots.releases=release_count+3,"Exactly three real buffer releases, no synthetic callback");
      end if;
      require(host_sync(host.fixture)>=0,"Read real busy-buffer release messages");
      if selected_queue then require(role_dispatch(host.fixture,1)>=0,"Dispatch real selected-queue buffer releases");end if;
      query(first);
      require(content.held=(if single_credit<0 then 0 else 2) and then
        content.commits=baseline_commits and then content.pixel=baseline_pixel,
        "C1 historical content unchanged while exact credit is released");
      if single_credit<0 then
        for id of content.buffers loop require(id=0,"C1 released held buffer ID set is empty");end loop;
      end if;
      -- Observe BEFORE end_turn/progress_after_return and before host work.
      Context_Access(host.port.ctx).pool_mutex.lock;
      redraw:=resource.has_pending_redraw and then Context_Access(host.port.ctx).pending_window_event_delivery and then
        resource.pending_redraw.kind=Guiyom.Events.Window_Redraw_Needed and then
        resource.pending_redraw.source=Guiyom.Events.Synthetic_Input and then
        resource.pending_redraw.window_id=exact_handle;
      Context_Access(host.port.ctx).pool_mutex.unlock;
      require(redraw and then Context_Access(host.port.ctx).buffer_release_pending and then host_ready(Interfaces.C.int(host.fd),0)=1,
        "Real busy-listener debt creates fresh exact Resource redraw and host wake before owner progress");
      for index in Active_Slot loop
        require(surface.cache(index).busy=(if single_credit<0 or else Integer(index)=single_credit then 0 else 1) and then
          Guiyom.Display.is_valid(surface.cache(index).hold),
          "Only released credit clears busy; all exact slot holds survive until outer return");
      end loop;
      if single_credit>=0 then
        declare pending,settled:Boolean:=False;begin
          -- Deliberately request ordinary work before callback-return settlement.
          -- Native dispatch is finished, but this exact Turn is still active.
          for attempt in 1..2000 loop
            host.work(host.data);
            ST.process_event_queue_opportunity_for_test(session);
            ST.publish_control_commands_for_test(session);
            host.work(host.data);
            Context_Access(host.port.ctx).pool_mutex.lock;
            pending:=False;
            for mask of Context_Access(host.port.ctx).pending_present_masks loop
              if mask/=0 then pending:=True;end if;
            end loop;
            Context_Access(host.port.ctx).pool_mutex.unlock;
            settled:=pending and then ST.capacity_probe_quiet_for_test(session);
            exit when settled;
            delay 0.001;
          end loop;
          require(settled and then Context_Access(host.port.ctx).buffer_release_pending,
            "Same-Turn work retains actual rendered present until outer return");
          query(first);
          require(content.commits=baseline_commits and then content.held=2,
            "Before outer return no reattach or commit consumes unsettled credit");
          for index in Active_Slot loop
            require(Guiyom.Display.is_valid(surface.cache(index).hold),
              "Same-Turn work cannot consume callback-owned slot holds");
            declare bytes:constant Bytes_Conversions.Object_Pointer:=Bytes_Conversions.To_Pointer(surface.cache(index).addr);begin
              for byte in Byte_Index loop
                require(bytes.all(byte)=copies_owner(index)(byte),"No SHM write before credit settlement");
              end loop;
            end;
          end loop;
        end;
      end if;
      end_turn;
      if cancel_credit then
        first.effect.pending:=False;
        require(MV.navigate(first.window,MV.Dismiss),"Cancel before deferred credit presentation");
        for attempt in 1..8 loop pump;end loop;
        query(first);
        require(content.commits=baseline_commits and then content.held=2 and then
          first.effect.callbacks=0 and then first.effect.effects=0,
          "Cancelled deferred credit never commits content or selects");
        for index in Active_Slot loop
          if Integer(index)/=single_credit then
            require(surface.cache(index).busy=1 and then Guiyom.Display.is_valid(surface.cache(index).hold) and then
              surface.cache(index).addr=saved(index).address and then
              surface.cache(index).wl_buffer=saved(index).buffer,
              "Cancelled credit retains exact still-held owners");
            declare bytes:constant Bytes_Conversions.Object_Pointer:=Bytes_Conversions.To_Pointer(surface.cache(index).addr);begin
              for byte in Byte_Index loop
                require(bytes.all(byte)=copies_owner(index)(byte),"Cancelled debt leaves held bytes unchanged");
              end loop;
            end;
          end if;
        end loop;
        release_copies;release_lease;
        Ada.Text_IO.Put_Line("CREDIT slot" & Integer'Image(single_credit) &
          (if selected_queue then " selected" else " default") & " cancelled");
        return;
      end if;
      for attempt in 1..2000 loop
        pump;current_target;query(first);exact_geometry;
        exit when content.commits>baseline_commits and then content.pixel=final_pixel;
        delay 0.001;
      end loop;
      require(content.commits>baseline_commits and then content.pixel=final_pixel and then content.held>0,
        "Only real release redraw produces a new commit with final intended opaque background");
      require(Guiyom.Raster_Allocation.snapshot(pressure_budget.all).reserved_bytes=baseline_reserved and then
        Guiyom.Raster_Allocation.reserved_bytes(surface.raster_reservation)=baseline_shm,
        "Release-driven recovery reuses bounded existing renderer and SHM reservations");
      if single_credit>=0 then
        require(content.held=3,"Single released slot alone supplies the new native commit");
        require(slot_proxy_id(surface.cache(Guiyom.Frame_Index(single_credit)).wl_buffer)=saved(Guiyom.Frame_Index(single_credit)).id and then
          surface.cache(Guiyom.Frame_Index(single_credit)).addr=saved(Guiyom.Frame_Index(single_credit)).address and then
          surface.cache(Guiyom.Frame_Index(single_credit)).busy=1 and then
          not surface.cache(3).initialized,
          "Recovery reuses the exact released native allocation without a fourth buffer");
        for index in Active_Slot loop
          if Integer(index)/=single_credit then
            validate_slot(index,True);
            declare bytes:constant Bytes_Conversions.Object_Pointer:=Bytes_Conversions.To_Pointer(surface.cache(index).addr);begin
              for byte in Byte_Index loop
                require(bytes.all(byte)=copies_owner(index)(byte),"Single-credit progress never changes still-held bytes");
              end loop;
            end;
          end if;
        end loop;
        release_copies;
        quiet;query(first);
        declare final_commits:constant Interfaces.Unsigned_32:=content.commits;begin
          begin_turn;
          for index in Active_Slot loop
            if Integer(index)/=single_credit then
              require(slot_control(host.fixture,1,saved(index).id,slots)=0 and then slots.failed=0,
                "Real post-recovery releases test cleared native redraw debt");
            end if;
          end loop;
          require(host_sync(host.fixture)>=0,"Read post-recovery release messages");
          if selected_queue then require(role_dispatch(host.fixture,1)>=0,"Dispatch post-recovery selected release messages");end if;
          require(no_redraw,"Successful publication cleared all old listener redraw debt");
          end_turn;
          quiet;query(first);
          require(content.commits=final_commits and then content.held=1,
            "Cleared debt creates no redundant commit after remaining releases");
        end;
        Ada.Text_IO.Put_Line("CREDIT slot" & Integer'Image(single_credit) &
          (if selected_queue then " selected" else " default") & " recovered");
      end if;
      release_lease;
      first.effect.pending:=False;
      require(MV.navigate(first.window,MV.Dismiss),"Busy case cancels semantic request without Action");
    exception when others=>
      -- Any published/unknown OUTPUT_PAUSE remains process-fatal until verified.
      -- Retain native/gate/lease owners; outer handler exits87 without recovery.
      if output_started and then not output_verified then raise;end if;
      -- Consume each known local cleanup right before calling it. The bare
      -- re-raise preserves this original failure without diagnostic allocation.
      -- Never retry uncertain free/lease release or native cleanup here.
      begin release_copies;exception when others=>null;end;
      begin release_lease;exception when others=>null;end;
      raise;
    end run_busy_pressure;
    procedure run_control_pressure is
      package WT renames Guiyom.Widget.Window.Tester;
      C:constant Positive:=Guiyom.Display_Commands.Channel.MAX_COMMANDS_PER_BUFFER;
      B:constant Positive:=WAYLAND_CONTROL_COMMAND_BUDGET;
      pragma Compile_Time_Error(C>(Natural'Last-2)/3,"Control repetition arithmetic exceeds Natural");
      pragma Compile_Time_Error(B>=C or else C mod B/=0,"Control retry requires whole bounded active batches");
      total:constant Positive:=(if control_retry then 3*C+2 else 2*C+1);
      baseline_revision:Guiyom.Window_Control.Control_Revision;
      frozen_epoch:Guiyom.Window_Control.Control_Revision;
      old_handle:Guiyom.Window_Handle;
      old_owner:Guiyom.Window_Identity;
      attempts_before,successes_before:Natural;
      observed:ST.Control_Pressure_Observation;
      lease:Guiyom.Display.Resource_Lease;
      lease_owned:Boolean:=False;
      resource:Guiyom.Display.Window_Resource_Access;
      surface:Surface_Context_Access;
      settled:Boolean:=False;
      native:System.Address;
      procedure release_observation is
      begin
        require(lease_owned,"Control observation release right is consumed once");
        lease_owned:=False;Guiyom.Display.release(lease);
      end;
      procedure ledger(staged,ready,active:Natural) is
      begin
        observed:=ST.observe_control_pressure_for_test(session);
        require(observed.valid and then observed.staged=staged and then
          observed.ready=ready and then observed.active=active,
          "Actual paused DCTR owners match bounded control pressure ledger: expected" &
          Natural'Image(staged) & "/" & Natural'Image(ready) & "/" & Natural'Image(active) &
          " observed" & Natural'Image(observed.staged) & "/" & Natural'Image(observed.ready) &
          "/" & Natural'Image(observed.active) & " valid=" & Boolean'Image(observed.valid));
      end;
      procedure unchanged_native(increments:Natural) is
      begin
        require(Guiyom.Display.is_valid(lease) and then lease.res=resource and then
          HT.resource(first.preparation)=resource and then first.state.surface=surface and then
          HT.handle(first.preparation)=old_handle and then resource.owner_identity=old_owner and then
          resource.native_handle=native and then native/=System.Null_Address and then
          HB.snapshot(host.port).phase=Host_Running and then
          not Boolean(surface.admission_closed) and then resource.prepared_closed/=null and then
          not Boolean(resource.prepared_closed.all) and then
          surface.host_input_revision=frozen_epoch and then
          Context_Access(host.port.ctx).admits_native_observation(old_handle) and then
          not first.window.is_visible and then
          WT.control_revision_for_test(first.window)=baseline_revision+Guiyom.Window_Control.Control_Revision(increments) and then
          first.state.returns=0 and then first.effect.callbacks=0 and then first.effect.effects=0,
          "Public Hide changes logical revision without withheld native consumption");
      end;
      procedure terminal_failure_with_pending_snapshot is
        use type Ada.Real_Time.Time;
        commits_before:Interfaces.Unsigned_32;
        deadline:Ada.Real_Time.Time;
      begin
        query(first);commits_before:=content.commits;
        require(content.held>0 and then first.state.returns=0 and then
          host.source_live and then not HB.snapshot(host.port).native_settled,
          "Pending retry retains real presented buffers and unremoved binding");
        require(not ST.finalized_control_storage_is_empty_for_test(session),
          "Live pressured channel is not a finalized empty ledger");
        HB.request_stop(host.port,77);HB.progress_after_return(host.port);
        require(HB.snapshot(host.port).phase=Host_Returned_Stop and then
          HB.snapshot(host.port).first_failure=77,
          "Exact injected host failure is recorded after returned stop");
        deadline:=Ada.Real_Time.Clock+Ada.Real_Time.To_Time_Span(5.0);
        loop
          ST.process_event_queue_opportunity_for_test(session);
          exit when ST.native_stopping_for_test(session) or else Ada.Real_Time.Clock>=deadline;
          delay 0.001;
        end loop;
        ledger(C,C,C-B);
        require(ST.native_stopping_for_test(session) and then
          not ST.control_ingress_is_open_for_test(session) and then
          not ST.snapshot_recovery_is_pending(session) and then
          not observed.publication_resume_ready and then
          ST.snapshot_recovery_publish_attempt_count(session)=attempts_before+1 and then
          ST.snapshot_recovery_publish_success_count(session)=successes_before,
          "Actual Retire_Only authority closure clears pending before any late edge");
        require(HB.snapshot(host.port).phase=Host_Returned_Stop and then
          not HB.snapshot(host.port).native_settled and then host.source_live and then
          Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=1,
          "Unremoved returned-stop binding keeps original channel storage retryably retained");
        -- Stopped process_control_queue returns after each discarded command;
        -- one retirement Turn therefore drains B commands, not B*B.
        -- Real original-consumer Turns exhaust active before claiming ready.
        for batch in 1..C/B-1 loop
          begin_turn;HB.progress_retirement(host.port,turn);end_turn;
          ledger(C,C,C-B-batch*B);
          require(not observed.publication_resume_ready,
            "Terminal active drain cannot manufacture a ready-claim edge");
        end loop;
        begin_turn;HB.progress_retirement(host.port,turn);end_turn;
        ledger(C,0,C-B);
        require(observed.publication_resume_ready and then
          HB.snapshot(host.port).phase=Host_Returned_Stop and then host.source_live and then
          Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=1,
          "Original retirement consumer publishes late edge before source removal");
        query(first);
        require(content.commits=commits_before and then content.held>0 and then
          first.effect.callbacks=0 and then first.effect.effects=0,
          "Terminal retirement may detach but cannot publish new content or select");
        for opportunity in 1..2 loop
          ST.process_event_queue_opportunity_for_test(session);
          ledger(C,0,C-B);
          require(observed.publication_resume_ready and then
            not ST.control_ingress_is_open_for_test(session) and then
            not ST.snapshot_recovery_is_pending(session) and then
            ST.snapshot_recovery_publish_attempt_count(session)=attempts_before+1 and then
            ST.snapshot_recovery_publish_success_count(session)=successes_before,
            "Late capacity edge cannot revive snapshot publication after terminal closure");
        end loop;
        for batch in 1..C/B-1 loop
          begin_turn;HB.progress_retirement(host.port,turn);end_turn;
          ledger(C,0,C-B-batch*B);
          require(observed.publication_resume_ready and then
            ST.snapshot_recovery_publish_attempt_count(session)=attempts_before+1 and then
            ST.snapshot_recovery_publish_success_count(session)=successes_before,
            "Remaining retired commands cannot recreate snapshot authority");
        end loop;
        release_observation;
        first.effect.pending:=False;
        native_retired(first,require_pending_return=>False);finish_target(first);
        query(first);
        control_old_settled:=content.surface_live=0 and then content.role_live=0 and then
          content.held=0 and then content.releases>0 and then first.state.returns=1 and then
          HB.snapshot(first.preparation).detached_after_return;
        require(control_old_settled and then content.commits=commits_before and then
          first.effect.callbacks=0 and then first.effect.effects=0,
          "Injected host failure settles actual target and buffers without content revival");
        ledger(C,0,0);
        -- Closed ingress consumes neither producer staging nor the inert
        -- late resume bit. Both remain Channel-owned until normal finalization.
      end terminal_failure_with_pending_snapshot;
    begin
      for attempt in 1..2000 loop
        pump;
        if ST.capacity_probe_quiet_for_test(session) and then host_quiet_except_staging and then staging_empty then
          host_only;
          settled:=ST.capacity_probe_quiet_for_test(session) and then host_quiet_except_staging and then
            staging_empty and then host_ready(Interfaces.C.int(host.fd),0)=0;
          exit when settled;
        end if;
        delay 0.001;
      end loop;
      require(settled and then MW.first_item_pressed(first.window),"Control baseline has genuine pressed row and quiet sole owners");
      ledger(0,0,0);
      require(not observed.single_window_snapshot and then not ST.snapshot_recovery_is_pending(session),
        "Control pressure begins without prior snapshot debt");
      baseline_revision:=WT.control_revision_for_test(first.window);
      frozen_epoch:=first.state.surface.host_input_revision;
      require(frozen_epoch/=0 and then baseline_revision=frozen_epoch and then
        baseline_revision<=Guiyom.Window_Control.Control_Revision'Last-Guiyom.Window_Control.Control_Revision(total),
        "Exact admitted epoch and finite logical revision range");
      old_handle:=HT.handle(first.preparation);resource:=HT.resource(first.preparation);
      old_owner:=resource.owner_identity;surface:=first.state.surface;native:=resource.native_handle;
      Context_Access(host.port.ctx).acquire_resource_lease(old_handle,lease);lease_owned:=Guiyom.Display.is_valid(lease);
      require(lease_owned and then lease.res=resource,"Control observation owns exact Resource lifetime");
      attempts_before:=ST.snapshot_recovery_publish_attempt_count(session);
      successes_before:=ST.snapshot_recovery_publish_success_count(session);
      require(attempts_before<Natural'Last-1 and then successes_before<Natural'Last,"Control diagnostic counters have finite increment room");
      query(first);
      require(content.role_live=1 and then content.surface_live=1 and then content.held>0,
        "Presented old target retains actual native and buffer owners");
      -- M4 emits a genuine old release, but no native dispatch follows until
      -- the original host consumer has applied the hidden recovery snapshot.
      begin_turn;wire(first,4);end_turn;
      for index in 1..C loop first.window.set_visible(False);end loop;
      ledger(0,C,0);unchanged_native(C);
      require(ST.snapshot_recovery_publish_attempt_count(session)=attempts_before and then
        ST.snapshot_recovery_publish_success_count(session)=successes_before,
        "One full ready batch is not snapshot recovery");
      if control_retry then
        -- The sole real host consumer leaves an unread active batch. Its first
        -- Hide closes native admission now, not when the later retry completes.
        host_only;ledger(0,0,C-B);
        require(Boolean(surface.admission_closed) and then resource.prepared_closed/=null and then
          Boolean(resource.prepared_closed.all) and then
          not Context_Access(host.port.ctx).admits_native_observation(old_handle),
          "Original consumer first Hide closes native target before injected retry");
        for index in 1..C loop first.window.set_visible(False);end loop;
        ledger(0,C,C-B);
        for index in 1..C loop first.window.set_visible(False);end loop;
        ledger(C,C,C-B);
        require(not observed.publication_resume_ready and then
          ST.snapshot_recovery_publish_attempt_count(session)=attempts_before,
          "Stable three-role pressure has no snapshot attempt or capacity edge");
        ST.fail_next_snapshot_recovery_publish(session);
        first.window.set_visible(False);
        ledger(C,C,C-B);
        require(not observed.publication_resume_ready and then
          ST.snapshot_recovery_is_pending(session) and then
          not ST.display_recovery_transition_is_active(session) and then
          ST.snapshot_recovery_publish_attempt_count(session)=attempts_before+1 and then
          ST.snapshot_recovery_publish_success_count(session)=successes_before and then
          WT.control_revision_for_test(first.window)=baseline_revision+Guiyom.Window_Control.Control_Revision(3*C+1),
          "Explicit injected refusal retains only retry obligation at refused revision");
        -- Existing setter readiness is not a capacity-return receipt. An
        -- ordinary Session opportunity must not rebuild or self-poll here.
        ST.process_event_queue_opportunity_for_test(session);
        ledger(C,C,C-B);
        require(not observed.publication_resume_ready and then
          ST.snapshot_recovery_is_pending(session) and then
          not ST.display_recovery_transition_is_active(session) and then
          ST.snapshot_recovery_publish_attempt_count(session)=attempts_before+1 and then
          ST.snapshot_recovery_publish_success_count(session)=successes_before,
          "No-edge ordinary Session opportunity cannot retry injected refusal");
        if control_terminal then
          terminal_failure_with_pending_snapshot;
          return;
        end if;
        for batch in 1..C/B-1 loop
          host_only;ledger(C,C,C-B-batch*B);
          require(not observed.publication_resume_ready and then
            ST.snapshot_recovery_publish_attempt_count(session)=attempts_before+1,
            "Draining original active batch alone does not fabricate ready-claim edge");
        end loop;
        host_only;ledger(C,0,C-B);
        require(observed.publication_resume_ready and then
          ST.snapshot_recovery_is_pending(session) and then
          not ST.display_recovery_transition_is_active(session) and then
          ST.snapshot_recovery_publish_attempt_count(session)=attempts_before+1,
          "Original native consumer claims next ready batch and publishes exact edge");
        -- Advance current state only AFTER witnessing the real edge. This
        -- publishes old full staging normally, then stages the newer Hide.
        -- It must not itself trigger another snapshot attempt.
        first.window.set_visible(False);
        ledger(1,C,C-B);
        require(observed.publication_resume_ready and then
          ST.snapshot_recovery_publish_attempt_count(session)=attempts_before+1 and then
          ST.snapshot_recovery_publish_success_count(session)=successes_before and then
          WT.control_revision_for_test(first.window)=baseline_revision+Guiyom.Window_Control.Control_Revision(total),
          "Newer public mutation preserves real edge without triggering retry");
        ST.process_event_queue_opportunity_for_test(session);
        ledger(0,1,C-B);
      else
        for index in 1..C loop first.window.set_visible(False);end loop;
        ledger(C,C,0);unchanged_native(2*C);
        require(ST.snapshot_recovery_publish_attempt_count(session)=attempts_before and then
          ST.snapshot_recovery_publish_success_count(session)=successes_before,
          "Full ready and staging are reached only by real public Hide controls");
        first.window.set_visible(False);
        ledger(0,1,0);unchanged_native(total);
      end if;
      require(observed.single_window_snapshot and then observed.snapshot_handle=old_handle and then
        observed.snapshot_owner=old_owner and then observed.snapshot_revision=baseline_revision+Guiyom.Window_Control.Control_Revision(total) and then
        not observed.snapshot_visible and then not observed.publication_resume_ready and then
        not ST.snapshot_recovery_is_pending(session) and then
          not ST.display_recovery_transition_is_active(session) and then
        ST.snapshot_recovery_publish_attempt_count(session)=attempts_before+(if control_retry then 2 else 1) and then
        ST.snapshot_recovery_publish_success_count(session)=successes_before+1,
        "Publication carries exact latest hidden snapshot and consumes retry edge once");
      if control_retry then
        ST.process_event_queue_opportunity_for_test(session);
        ledger(0,1,C-B);
        require(not observed.publication_resume_ready and then
          ST.snapshot_recovery_publish_attempt_count(session)=attempts_before+2 and then
          ST.snapshot_recovery_publish_success_count(session)=successes_before+1,
          "Later ordinary opportunity cannot duplicate successful snapshot retry");
        for batch in 1..C/B-1 loop
          host_only;ledger(0,1,C-B-batch*B);
        end loop;
      end if;
      -- No tester get/execute shortcut: only this original consumer owns it.
      host_only;ledger(0,0,0);
      require(HB.snapshot(host.port).phase=Host_Running and then
        Boolean(surface.admission_closed) and then resource.prepared_closed/=null and then
        Boolean(resource.prepared_closed.all) and then
        not Context_Access(host.port.ctx).admits_native_observation(old_handle) and then
        first.effect.callbacks=0 and then first.effect.effects=0 and then
        ST.snapshot_recovery_publish_success_count(session)=successes_before+1,
        "Actual host work consumes snapshot with exact old target terminally closed");
      begin_turn;require(host_sync(host.fixture)>=0,"Read old release only after native admission closes");
      if selected_queue then require(role_dispatch(host.fixture,1)>=0,"Dispatch old selected release before successor exists");end if;
      end_turn;
      for attempt in 1..8 loop pump;end loop;
      require(first.effect.callbacks=0 and then first.effect.effects=0 and then
        not Context_Access(host.port.ctx).admits_native_observation(old_handle),"Old real release cannot execute hidden menu or reopen native epoch");
      -- Consume the release right before crossing a potentially failing release;
      -- any failure escapes to the isolated outer fatal boundary, never retries.
      release_observation;
      first.effect.pending:=False;
      native_retired(first);finish_target(first);
      -- The peer may reuse its cleared surface record for the successor.
      -- Observe the exact old instance before any new native construction.
      query(first);
      control_old_settled:=content.surface_live=0 and then content.role_live=0 and then
        content.held=0 and then content.releases>0 and then first.state.returns=1 and then
        HB.snapshot(first.preparation).detached_after_return;
      require(control_old_settled,"Old control target exact peer and return ledgers settle before successor");
      create_menu(next,82);ready(next);
      require(next.instance/=first.instance and then HT.handle(next.preparation)/=old_handle and then
        Context_Access(host.port.ctx).admits_native_observation(HT.handle(next.preparation)) and then
        not Context_Access(host.port.ctx).admits_native_observation(old_handle),"Fresh successor has independent generated admission");
      begin_turn;wire(next,2);wire(next,3);wire(next,4);end_turn;
      for attempt in 1..2*Guiyom.MAX_EVENTS_PER_CYCLE loop pump;exit when next.effect.effects=1;end loop;
      require(next.effect.callbacks=1 and then next.effect.effects=1 and then next.effect.selected=1 and then
        first.effect.callbacks=0 and then first.effect.effects=0,"Fresh native request selects once after old saturated target retirement");
      native_retired(next);finish_target(next);ledger(0,0,0);
      -- Failures escape directly to the existing isolated fatal boundary;
      -- no implicit finalizer or exception path retries a Resource release.
    end run_control_pressure;
    procedure run_activation_burst is
      old_commits,old_detaches,generation:Interfaces.Unsigned_32;
      release_retained:Boolean;
      dispatch_result:Interfaces.C.int;
      function exact_old_release return Boolean is
        pending:Guiyom.Events.Event renames Context_Access(host.port.ctx).native_staging.events.pending_discrete;
      begin
        return Context_Access(host.port.ctx).native_staging.events.has_pending_discrete and then
          pending.kind=Guiyom.Events.Mouse_Button_Release and then pending.source=Guiyom.Events.Native_Input and then
          pending.window_id=pressure_handle and then pending.presentation_revision=pressure_revision and then
          Context_Access(host.port.ctx).native_staging.capture_after_block and then not Context_Access(host.port.ctx).native_staging.overflowed;
      end;
    begin
      require(Burst_Gate_Observation'Size=84*8,"Exact bounded burst gate ABI");
      require(MW.first_item_pressed(first.window),"Burst starts with genuine captured Menu press");
      prepare_capacity_pressure;
      begin_turn;wire(first,4);
      require(host_sync(host.fixture)>=0,"Read actual old release with full Session FIFO");
      if selected_queue then require(role_dispatch(host.fixture,1)>=0,"Stage actual selected-queue old release");end if;
      end_turn;
      require(exact_old_release and then first.effect.callbacks=0 and then first.effect.effects=0 and then
        MW.first_item_pressed(first.window),"Real old release retained under full FIFO before I4");
      query(first);old_commits:=content.commits;old_detaches:=content.detaches;
      require(content.role_live=1 and then content.surface_live=1 and then content.held>0 and then
        content.commits>0 and then content.detaches=0 and then not Boolean(first.state.surface.admission_closed),
        "Fixture content-presented role-live target has no prior terminal detach");
      require(role_snapshot(host.fixture,role)=0 and then role.active=1,"Old committed active epoch");
      burst_hook.host:=host'Unchecked_Access;burst_hook.turn:=turn'Unchecked_Access;
      burst_hook.preparation:=first.preparation'Unchecked_Access;burst_hook.surface:=first.state.surface;
      burst_hook.key:=first.state.key;burst_hook.epoch:=role.epoch;burst_hook.done_count:=role.done_count;
      host_hook(host.fixture,burst_done'access,burst_hook'Address);
      require(burst_gate_arm(host.fixture,first.id,first.instance,burst_gate)=0 and then burst_gate.state=1 and then
        burst_gate.generation/=0,"Arm exact one-shot null-commit gate before retirement");
      generation:=burst_gate.generation;burst_armed:=True;
      begin_turn;
      require(role_control(host.fixture,4)=0,"Real deactivation/done/reactivation/done wire burst");
      require(burst_marker_barrier(host.fixture)=0 and then burst_hook.calls=0,
        "Marker-only barrier queues whole IM burst without original callback dispatch");
      -- From here until gate release, no ordinary control, sync, Session work,
      -- successor construction or fixture-dependent retirement helper is legal.
      dispatch_result:=burst_dispatch_pending(host.fixture);
      if burst_hook.failed then
        if burst_hook.saved_failure then Ada.Exceptions.Reraise_Occurrence(burst_hook.failure);end if;
        raise Program_Error with "Burst callback failed; primary diagnostic storage unavailable";
      end if;
      require(dispatch_result>=0,"One default pending dispatch under existing native Turn");
      require(not burst_hook.failed and then burst_hook.calls=2 and then exact_old_release and then
        first.effect.callbacks=0 and then first.effect.effects=0,"Two done hooks close exact target without delivering old FIFO");
      end_turn;
      require(burst_flush_once(host.fixture,first.id,first.instance,burst_gate.generation)=0,"Send retirement once without roundtrip");
      require(burst_gate_wait(host.fixture,first.id,first.instance,burst_gate.generation,burst_gate)=0 and then
        burst_gate.signature=16#42525354# and then burst_gate.version=1 and then burst_gate.payload_bytes=84 and then
        burst_gate.failed=0 and then burst_gate.surface_id=first.id and then burst_gate.surface_instance=first.instance and then
        burst_gate.generation=generation and then burst_gate.state=2 and then burst_gate.entered_count=1 and then burst_gate.release_count=0 and then
        burst_gate.marker_count=1 and then burst_gate.dispatch_count=1 and then burst_gate.flush_count=1 and then
        burst_gate.commits=old_commits and then burst_gate.detaches=old_detaches and then
        burst_gate.role_live=1 and then burst_gate.surface_live=1 and then burst_gate.held>0 and then
        burst_gate.pending_attached=1 and then burst_gate.pending_buffer_null=1,
        "Copied ENTERED snapshot proves sent null commit parked before detach effects");
      burst_release_attempted:=True; -- an uncertain release must never be retried
      require(burst_gate_release(host.fixture,first.id,first.instance,burst_gate.generation,burst_gate)=0 and then
        burst_gate.signature=16#42525354# and then burst_gate.version=1 and then burst_gate.payload_bytes=84 and then
        burst_gate.failed=0 and then burst_gate.generation=generation and then
        burst_gate.surface_id=first.id and then burst_gate.surface_instance=first.instance and then
        burst_gate.state=4 and then burst_gate.entered_count=1 and then burst_gate.release_count=1 and then
        burst_gate.marker_count=1 and then burst_gate.dispatch_count=1 and then burst_gate.flush_count=1 and then
        burst_gate.held>0 and then burst_gate.role_live=1 and then burst_gate.surface_live=1 and then
        burst_gate.pending_attached=0 and then
        burst_gate.commits=old_commits and then burst_gate.detaches=old_detaches+1,
        "Copied APPLIED snapshot records effects but not callback return");
      burst_armed:=False;
      -- The handler and this control share one server thread. Its acknowledged
      -- response proves return, unlike the APPLIED record inside the handler.
      command(host,'S',final_stats);
      host_hook(host.fixture,null,System.Null_Address);
      for attempt in 1..32 loop
        begin_turn;
        HB.progress_target_retirement(host.port,turn,first.preparation,first.state.key);
        require(host_sync(host.fixture)>=0,"Post-release host-only native retirement");
        if selected_queue then require(role_dispatch(host.fixture,1)>=0,"Post-release selected native retirement");end if;
        end_turn;
        query(first);exit when content.role_live=0 and then content.surface_live=0;
      end loop;
      require(content.role_live=0 and then content.surface_live=0 and then content.held>0 and then
        content.commits=old_commits and then first.state.returns=0 and then exact_old_release and then
        first.effect.callbacks=0 and then first.effect.effects=0 and then
        not Context_Access(host.port.ctx).admits_native_observation(pressure_handle),
        "Old native owners consumed without Session FIFO delivery or busy-buffer return");
      first.effect.pending:=False;
      require(MV.navigate(first.window,MV.Dismiss) and then not first.window.is_visible,
        "Consumer semantic cancellation precedes every old FIFO opportunity");
      -- Adapter-only negative control, not a queued Action or a native click.
      Guiyom.Actions.execute(first.actions(1).all);
      require(first.effect.callbacks=1 and then first.effect.rejected=1 and then first.effect.effects=0,
        "Retained old request enters adapter but produces no protected host effect");
      for attempt in 1..Guiyom.MAX_EVENTS_PER_CYCLE*8+32 loop
        ST.process_event_queue_opportunity_for_test(session);host_only;
        release_retained:=Context_Access(host.port.ctx).native_staging.events.has_pending_discrete;
        if release_retained then require(exact_old_release,"Retained old input never retags as successor");end if;
      end loop;
      require(staging_empty and then not MW.first_item_pressed(first.window) and then
        first.effect.callbacks=1 and then first.effect.effects=0,
        "Cancelled old immutable input drains without Action or retagging");
      create_menu(next,82);ready(next);
      require(HT.handle(next.preparation)/=pressure_handle and then
        Context_Access(host.port.ctx).admits_native_observation(HT.handle(next.preparation)) and then
        not Context_Access(host.port.ctx).admits_native_observation(pressure_handle),"Distinct successor admission never reopens old handle");
      require(role_control(host.fixture,8)=0,"Actual old role destruction precedes successor constructor");
      query(first);require(content.held>0 and then first.state.returns=0,"Old buffers outlive independent fresh content");
      begin_turn;wire(next,2);wire(next,3);wire(next,4);end_turn;
      for attempt in 1..2*Guiyom.MAX_EVENTS_PER_CYCLE loop
        pump;exit when next.effect.effects=1;
      end loop;
      require(next.effect.callbacks=1 and then next.effect.effects=1 and then next.effect.selected=1 and then
        first.effect.callbacks=1 and then first.effect.effects=0,"Fresh exact request selects once, old request remains rejected");
      finish_target(first);native_retired(next);finish_target(next);
    end run_activation_burst;
  begin
    require(Menu_Request'Size=112*8 and then Menu_Observation'Size=132*8,"Exact typed menu fixture ABI");
    host.fixture:=role_open((if selected_queue then 1 else 0));require(host.fixture/=System.Null_Address,"Existing native menu fixture");
    host.session:=session'Unchecked_Access;campaign.next_identity:=campaign.next_identity+1;
    identity:=(host'Address,campaign.next_identity,campaign.next_identity);
    declare q:Menu_Request;begin q.width:=Interfaces.Unsigned_32(menu_extent.width);
      q.height:=Interfaces.Unsigned_32(menu_extent.height);q.background:=16#ffffffff#;
      require(menu_control(host.fixture,q,observation)=0,"Explicit menu pixel mode preserves solid-content oracle");end;
    okay(HB.create_provider(owner,host_display(host.fixture),host_seat(host.fixture),identity,install'access,host.port,
      role_compositor(host.fixture),(if selected_queue then (Supplied_Queue,role_queue(host.fixture)) else (kind=>Default_Queue)),
      shm=>content_shm(host.fixture),shm_argb8888_observed=>content_format(host.fixture)=1));
    okay(PF.initialize(profile));okay(Guiyom.Runtime.initialize(runtime,get_provider(owner),PF.get_profile(profile)));
    Guiyom.Session.initialize(session,runtime);
    begin_turn;require(role_control(host.fixture,1)=0 and then role_control(host.fixture,2)=0 and then host_sync(host.fixture)>=0,"Menu real activation/done");end_turn;
    if selected=Menu_Snapshot_Lifetime then
      composition_failure(False);composition_failure(True);
      if qualified then composition_failure(True,wrong_extent=>True);end if;
    end if;
    create_menu(first,81);ready(first);
    if foreign/=No_Foreign then
      require(Foreign_Request'Size=24*8 and then Foreign_Observation'Size=32*8 and then
        Foreign_Close_Observation'Size=32*8,"Exact foreign fixture ABI");
      require(foreign_guard_create(guard,guard_bytes)=0 and then guard/=System.Null_Address and then guard_bytes>0,
        "Separately owned inaccessible userdata page");
      begin_turn;
      require(foreign_create(host.fixture,guard,guard_bytes,foreign_id)=0 and then foreign_id/=0,
        "Host creates foreign proxy outside Guiyom Resource ownership");
      require(host_sync(host.fixture)>=0,"Host reads real foreign surface creation");
      foreign_operation(0);end_turn;
    end if;
    for data of first.data loop require(data.destroyed=0,"Model release preserves Snapshot-owned Actions");end loop;
    if selected=Menu_Snapshot_Lifetime then for action of first.actions loop Guiyom.Actions.release(action);end loop;end if;
    if scroll/=No_Scroll then
      run_scroll_case;
    elsif busy_pressure or else output_pressure then
      run_busy_pressure;
    elsif selected in Menu_Navigate | Menu_Stale_Effect then
      require(MV.navigate(first.window,MV.First_Item),"Existing Focus selects first eligible menu row");
      if selected=Menu_Navigate then require(MV.navigate(first.window,MV.Next_Item),"Existing Focus skips disabled row and separator");
      else
        begin_turn;require(role_request(host.fixture)=0,"Actual replacement host request before semantic command");end_turn;
      end if;
      accepted:=MV.navigate(first.window,MV.Activate_Current);require(accepted,"Caller semantic activation admitted by current Window");
      require(first.effect.callbacks=1 and then first.effect.effects=(if selected=Menu_Stale_Effect then 0 else 1) and then
        first.effect.rejected=(if selected=Menu_Stale_Effect then 1 else 0) and then
        first.effect.selected=(if selected=Menu_Stale_Effect then 0 else 3),"Callback entry and exact request-guard effect distinguished");
    else
      first.effect.reenter:=selected in Menu_Pointer_Select | Menu_Snapshot_Lifetime;
      begin_turn;wire(first,2);end_turn;
      release_live_frames(first);
      declare
        previous:constant Interfaces.Unsigned_32:=first.baseline_digest;
        changed:Boolean:=False;
      begin
        for attempt in 1..2000 loop
          pump;query(first);
          if content.held>0 then
            changed:=pixels_match(first,hovered=>True) and then observation.digest/=previous;
            exit when changed;
            -- A held frame may predate delivery/composition of the native
            -- hover. Release only actual fixture-owned buffers and allow
            -- the existing Renderer/host path to publish its next frame.
            release_live_frames(first);
          end if;
          delay 0.001;
        end loop;
        require(changed,"Actual native hover changes menu raster within finite pump bound");
        observe_pixels(first,hovered=>True);
        require(observation.digest/=previous,"Exact final held hover frame differs from unhovered frame");
      end;
      begin_turn;wire(first,3);end_turn;
      for attempt in 1..4 loop pump;end loop;
      if selected=Menu_Disable_Pressed then Guiyom.Actions.set_enabled(first.actions(1).all,False);end if;
      if control_pressure then
        run_control_pressure;
      elsif activation_burst then
        run_activation_burst;
      elsif foreign/=No_Foreign then
        require(MW.first_item_pressed(first.window),"Genuine native press established actual Menu row capture");
        if capacity_pressure then prepare_capacity_pressure;end if;
        begin_turn;foreign_operation(2);
        require(foreign_observed.batches=1,"One actual foreign wire batch");
        if foreign=Foreign_Queued_Successor then
          require(selected_queue and then host_sync(host.fixture)>=0,"Read foreign wire events without selected dispatch");
        end if;
        end_turn;
        if foreign=Foreign_Captured then
          if capacity_pressure then resume_capacity_cancellation;
          else for attempt in 1..8 loop pump;end loop;end if;
          require(not MW.first_item_pressed(first.window) and then first.effect.callbacks=0 and then first.effect.effects=0,
            "Foreign ingress cancels captured row without Action or host effect");
          begin_turn;foreign_operation(1);wire(first,2);wire(first,3);end_turn;
          if capacity_pressure then
            -- Borrowed capture-after-block retains subsequent real input in
            -- its bounded staging. Host drain and Session FIFO/targeted turns
            -- are separate opportunities; four pumps are not a delivery proof.
            for attempt in 1..2*Guiyom.MAX_EVENTS_PER_CYCLE loop
              pump;
              require(HB.snapshot(host.port).phase=Host_Running and then first.window.is_visible and then
                Guiyom.Display.is_valid(first.state.surface.target_hold) and then
                not Boolean(first.state.surface.admission_closed) and then
                HT.handle(first.preparation)=pressure_handle and then
                HT.resource(first.preparation).native_handle/=System.Null_Address and then
                first.state.surface.host_input_revision=pressure_revision and then
                first.effect.callbacks=0 and then first.effect.effects=0,
                "Bounded fresh Press wait preserves exact live target epoch and zero Action effects");
              exit when MW.first_item_pressed(first.window);
            end loop;
          else
            for attempt in 1..4 loop pump;end loop;
          end if;
          require(MW.first_item_pressed(first.window),"Genuine re-entry fresh press is still admitted");
          begin_turn;wire(first,4);end_turn;
        end if;
      else
        begin_turn;wire(first,4);
        if selected in Menu_Dismiss_Queued | Menu_Stale_Successor and then selected_queue then
          require(host_sync(host.fixture)>=0,"Read actual release without selected dispatch");
        end if;end_turn;
      end if;
      if activation_burst or else control_pressure then null;
      elsif selected=Menu_Dismiss_Queued then
        accepted:=MV.navigate(first.window,MV.Dismiss);require(accepted,"Caller Dismiss hides without action");first.effect.pending:=False;
      elsif successor_case then
        begin_turn;require(role_request(host.fixture)=0,"Actual host request replacement");
        HB.revoke_target(host.port,turn,first.preparation,first.state.key);end_turn;first.effect.pending:=False;
        native_retired(first,dispatch_selected=>False);
        create_menu(next,82);ready(next,dispatch_selected=>False);
        begin_turn;if selected_queue then require(role_dispatch(host.fixture,1)>=0,"Dispatch old release after fresh target");end if;end_turn;
        ST.process_event_queue_opportunity_for_test(session);
        require(first.effect.callbacks=0 and then next.effect.callbacks=0,"Old native release cannot select old or successor menu");
        if foreign=Foreign_Queued_Successor then
          require(not MW.first_item_pressed(next.window),
            "Queued foreign bytes cannot retag pressed state onto successor target");
          begin_turn;foreign_operation(1);end_turn;
        end if;
        finish_target(first);
        begin_turn;wire(next,2);wire(next,3);wire(next,4);end_turn;
        for attempt in 1..8 loop pump;end loop;
        require(next.effect.callbacks=1 and then next.effect.effects=1 and then next.effect.selected=1,"Genuine successor menu input still selects");
        native_retired(next);finish_target(next);
      end if;
      if not successor_case and then not control_pressure then
        for attempt in 1..8 loop pump;end loop;
        if selected in Menu_Pointer_Select | Menu_Snapshot_Lifetime then
          require(first.effect.callbacks=1 and then first.effect.effects=1 and then first.effect.selected=1,"Actual pointer selects intended Action exactly once");
          require(not MV.navigate(first.window,MV.Activate_Current),"Second activation after Hide cannot execute again");
        else
          require(first.effect.callbacks=0 and then first.effect.effects=0,"Disabled/cancelled release produces no Action");
          if selected=Menu_Disable_Pressed then require(MV.navigate(first.window,MV.Dismiss),"Dismiss disabled attempt");end if;
        end if;
      end if;
    end if;
    if not successor_case and then not control_pressure then native_retired(first);finish_target(first);end if;
    if capacity_pressure or else activation_burst or else busy_pressure or else output_pressure or else control_pressure or else scroll/=No_Scroll then
      for attempt in 1..32 loop
        exit when Guiyom.Raster_Allocation.snapshot(pressure_budget.all).reserved_bytes=pressure_raster_baseline;
        pump;
      end loop;
      require(Guiyom.Raster_Allocation.snapshot(pressure_budget.all).reserved_bytes=pressure_raster_baseline,
        "Capacity menu Renderer and SHM reservations return exact pre-create baseline");
      if control_pressure then
        require(control_old_settled and then first.state.returns=1 and then
          HB.snapshot(first.preparation).detached_after_return,
          "Copied exact old peer settlement remains valid after successor slot reuse");
        if not control_terminal then
          query(next);
          require(content.surface_live=0 and then content.role_live=0 and then content.held=0 and then content.releases>0 and then
            next.state.returns=1 and then HB.snapshot(next.preparation).detached_after_return,
            "Final successor exact peer and outer-return ledgers settle before any further creation");
        end if;
      else
        query(first);
        require(content.surface_live=0 and then content.role_live=0 and then content.held=0 and then content.releases>0 and then
          first.state.returns=1 and then HB.snapshot(first.preparation).detached_after_return,
          "Capacity target role surface real buffers and outer-return ownership settled once");
      end if;
    end if;
    if scroll/=No_Scroll then
      -- Table retains were consumed by finish_target. Callback storage remains
      -- alive here until all real Snapshot/row Action destruction settles.
      declare complete:Boolean:=False;begin
        for attempt in 1..2000 loop
          complete:=True;
          for data of first.data loop if data.destroyed/=1 then complete:=False;end if;end loop;
          exit when complete;
          pump;delay 0.001;
        end loop;
        require(complete,"All258 retained Action identities destroyed once before callback storage ends");
      end;
    end if;
    HB.request_stop(host.port);HB.progress_after_return(host.port);
    for attempt in 1..16 loop exit when HB.snapshot(host.port).native_settled;pump;end loop;
    require(HB.snapshot(host.port).native_settled,"Menu host native settlement");host.source_live:=False;host.work:=null;host.data:=System.Null_Address;
    HB.acknowledge_removal(host.port,(identity,True,True,False));Guiyom.Session.finalize(session);
    if control_terminal then
      require(ST.finalized_control_storage_is_empty_for_test(session) and then
        Guiyom.Runtime.get_active_session_count(runtime)=0 and then
        Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=0,
        "Canonical finalization consumes retained producer staging and all endpoint storage");
    end if;
    okay(Guiyom.Runtime.shutdown(runtime));okay(Guiyom.Runtime.finalize(runtime));okay(PF.finalize(profile));okay(destroy_provider(owner));
    for data of first.data loop require(data.destroyed=1,"Final menu Action destruction exactly once");end loop;
    if successor_case then for data of next.data loop require(data.destroyed=1,"Successor Action destruction exactly once");end loop;end if;
    command(host,'S',final_stats);require(final_stats.buffer_live=0 and then final_stats.pool_live=0 and then final_stats.keyboards=0,"Menu no SHM leak or native keyboard grab");
    if foreign=No_Foreign then
      host_close(host.fixture);
      if scroll/=No_Scroll then
        Ada.Text_IO.Put_Line((if qualified then "PASS borrowed-qualification-scroll " else "PASS borrowed-scroll ") & Scroll_Mode'Image(scroll) &
          (if selected_queue then " selected" else " default"));
      elsif control_pressure then
        Ada.Text_IO.Put_Line((if control_terminal then "PASS borrowed-control-terminal-pending" elsif control_retry then "PASS borrowed-control-injected-retry" else "PASS borrowed-control") & (if selected_queue then " selected" else " default"));
      elsif output_pressure then
        Ada.Text_IO.Put_Line("PASS borrowed-output" & (if selected_queue then " selected" else " default"));
      elsif busy_pressure then
        Ada.Text_IO.Put_Line("PASS borrowed-busy" & (if selected_queue then " selected" else " default"));
      elsif activation_burst then
        Ada.Text_IO.Put_Line("PASS borrowed-burst" & (if selected_queue then " selected" else " default"));
      else
        Ada.Text_IO.Put_Line((if qualified then "PASS borrowed-qualification-menu " else "PASS borrowed-menu ") & Menu_Case'Image(selected) & (if selected_queue then " selected" else " default"));
      end if;
    else
      foreign_operation(1);
      require(foreign_close(host.fixture,guard,guard_bytes,foreign_closed)=0 and then
        foreign_closed.proxy_destroyed=1 and then foreign_closed.display_disconnected=1 and then
        foreign_closed.server_joined=1 and then foreign_closed.guard_mapped=1,
        "Foreign proxy consumed before disconnect/join while protected userdata remains owned");
      require(foreign_guard_dispose(guard,guard_bytes)=0,"Protected userdata checked unmap only after host close");
      if capacity_pressure then
        Ada.Text_IO.Put_Line("CAPACITY delivered opportunities" & Natural'Image(pressure_opportunities));
        Ada.Text_IO.Put_Line("PASS borrowed-capacity" & (if selected_queue then " selected" else " default"));
      else
        Ada.Text_IO.Put_Line("PASS borrowed-foreign " & Foreign_Mode'Image(foreign) &
          (if selected_queue then " selected" else " default"));
      end if;
    end if;
  exception when failure:others=>
    -- Do not invoke normal cleanup while a server handler may be parked. One
    -- known release attempt is allowed; any uncertain attempt is contained by
    -- process exit without retry, join, target return or owner destruction.
    if burst_armed and then not burst_release_attempted then
      burst_release_attempted:=True;
      declare ignored:Interfaces.C.int;
        pragma Unreferenced(ignored);
      begin
        ignored:=burst_gate_release(host.fixture,first.id,first.instance,burst_gate.generation,burst_gate);
      end;
    end if;
    if scroll/=No_Scroll then
      Ada.Text_IO.Put_Line("FAIL borrowed-scroll " & Scroll_Mode'Image(scroll) & " " & Ada.Exceptions.Exception_Information(failure));
    else
      Ada.Text_IO.Put_Line("FAIL borrowed-menu " & Menu_Case'Image(selected) & " " & Ada.Exceptions.Exception_Information(failure));
    end if;
    Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(87);
  end run_menu_case;
  procedure run_scroll(iterations:Positive:=1) is
    campaign:Campaign_Owner;
    initial_count,baseline,final_count:Interfaces.C.int;
    cases:Natural:=0;
  begin
    require(iterations<=1_000,"Explicit finite Scroll repetition bound; campaign count chosen only after measurement");
    initial_count:=host_fd_count;
    require(initial_count>=0,"Initial Scroll descriptor observation");
    for iteration in 1..iterations loop
      for selected in Scroll_Mode range Wheel_Coverage_Cancel..Select_Last loop
        run_menu_case(campaign,Menu_Pointer_Select,False,scroll=>selected);cases:=cases+1;
        run_menu_case(campaign,Menu_Pointer_Select,True,scroll=>selected);cases:=cases+1;
      end loop;
      if iteration=1 then baseline:=host_fd_count;require(baseline>=0,"Warmed Scroll descriptor baseline");end if;
    end loop;
    final_count:=host_fd_count;
    require(cases=8*iterations and then final_count=baseline,"Exact full Scroll case count and warmed descriptor balance");
    Ada.Text_IO.Put_Line("SCROLL descriptors initial" & Interfaces.C.int'Image(initial_count) &
      " warmed" & Interfaces.C.int'Image(baseline) & " final" & Interfaces.C.int'Image(final_count));
    Ada.Text_IO.Put_Line("PASS borrowed-scroll-repeat" & Positive'Image(iterations) &
      " CASES" & Natural'Image(cases) & " FD" & Interfaces.C.int'Image(baseline) &
      "->" & Interfaces.C.int'Image(final_count));
  end run_scroll;

  procedure run_control(iterations:Positive:=1) is
    campaign:Campaign_Owner;
    baseline,final_count:Interfaces.C.int;
    total_cases:Natural:=0;
  begin
    require(iterations<=1_000,"Control pressure repetition bound");
    for iteration in 1..iterations loop
      run_menu_case(campaign,Menu_Pointer_Select,False,control_pressure=>True);total_cases:=total_cases+1;
      run_menu_case(campaign,Menu_Pointer_Select,True,control_pressure=>True);total_cases:=total_cases+1;
      run_menu_case(campaign,Menu_Pointer_Select,False,control_pressure=>True,control_retry=>True);total_cases:=total_cases+1;
      run_menu_case(campaign,Menu_Pointer_Select,True,control_pressure=>True,control_retry=>True);total_cases:=total_cases+1;
      run_menu_case(campaign,Menu_Pointer_Select,False,control_pressure=>True,control_retry=>True,control_terminal=>True);total_cases:=total_cases+1;
      run_menu_case(campaign,Menu_Pointer_Select,True,control_pressure=>True,control_retry=>True,control_terminal=>True);total_cases:=total_cases+1;
      if iteration=1 then baseline:=host_fd_count;require(baseline>=0,"Warmed control descriptor baseline");end if;
    end loop;
    final_count:=host_fd_count;
    require(final_count=baseline and then total_cases=6*iterations,"Control exact cardinality and descriptor balance");
    Ada.Text_IO.Put_Line("PASS borrowed-control-repeat" & Positive'Image(iterations) &
      " CASES" & Natural'Image(total_cases) & " FD" & Interfaces.C.int'Image(baseline) &
      "->" & Interfaces.C.int'Image(final_count));
  end run_control;

  procedure run_output(iterations:Positive:=1) is
    campaign:Campaign_Owner;
    baseline,final_count:Interfaces.C.int;
    total_cases:Natural:=0;
  begin
    require(iterations<=1_000,"Output pressure repetition bound");
    for iteration in 1..iterations loop
      run_menu_case(campaign,Menu_Pointer_Select,False,output_pressure=>True);total_cases:=total_cases+1;
      run_menu_case(campaign,Menu_Pointer_Select,True,output_pressure=>True);total_cases:=total_cases+1;
      if iteration=1 then baseline:=host_fd_count;require(baseline>=0,"Warmed output descriptor baseline");end if;
    end loop;
    final_count:=host_fd_count;
    require(final_count=baseline and then total_cases=2*iterations,"Output exact cardinality and descriptor balance");
    Ada.Text_IO.Put_Line("PASS borrowed-output-repeat" & Positive'Image(iterations) &
      " CASES" & Natural'Image(total_cases) & " FD" & Interfaces.C.int'Image(baseline) &
      "->" & Interfaces.C.int'Image(final_count));
  end run_output;

  procedure run_busy(iterations:Positive:=1) is
    campaign:Campaign_Owner;
    baseline,final_count:Interfaces.C.int;
    total_cases:Natural:=0;
  begin
    require(iterations<=1_000,"Busy SHM repetition bound");
    for iteration in 1..iterations loop
      run_menu_case(campaign,Menu_Pointer_Select,False,busy_pressure=>True);total_cases:=total_cases+1;
      run_menu_case(campaign,Menu_Pointer_Select,True,busy_pressure=>True);total_cases:=total_cases+1;
      if iteration=1 then baseline:=host_fd_count;require(baseline>=0,"Warmed busy descriptor baseline");end if;
    end loop;
    final_count:=host_fd_count;
    require(final_count=baseline and then total_cases=2*iterations,"Busy exact cardinality and descriptor balance");
    Ada.Text_IO.Put_Line("PASS borrowed-busy-repeat" & Positive'Image(iterations) &
      " CASES" & Natural'Image(total_cases) & " FD" & Interfaces.C.int'Image(baseline) &
      "->" & Interfaces.C.int'Image(final_count));
  end run_busy;

  procedure run_single_credit(slot:Natural;selected_queue:Boolean;cancel_pending:Boolean:=False) is
    campaign:Campaign_Owner;
  begin
    require(slot<=2,"Single-credit slot bound");
    run_menu_case(campaign,Menu_Pointer_Select,selected_queue,busy_pressure=>True,single_credit=>slot,cancel_credit=>cancel_pending);
    Ada.Text_IO.Put_Line((if cancel_pending then "PASS borrowed-single-credit-cancel" else "PASS borrowed-single-credit") & Natural'Image(slot) &
      (if selected_queue then " selected" else " default"));
  end run_single_credit;

  procedure run_burst(iterations:Positive:=1) is
    campaign:Campaign_Owner;
    baseline,final_count:Interfaces.C.int;
    total_cases:Natural:=0;
  begin
    require(iterations<=1_000,"Activation burst repetition bound");
    for iteration in 1..iterations loop
      run_menu_case(campaign,Menu_Pointer_Select,False,activation_burst=>True);total_cases:=total_cases+1;
      run_menu_case(campaign,Menu_Pointer_Select,True,activation_burst=>True);total_cases:=total_cases+1;
      if iteration=1 then baseline:=host_fd_count;require(baseline>=0,"Warmed burst descriptor baseline");end if;
    end loop;
    final_count:=host_fd_count;
    require(final_count=baseline and then total_cases=2*iterations,"Burst exact cardinality and descriptor balance");
    Ada.Text_IO.Put_Line("PASS borrowed-burst-repeat" & Positive'Image(iterations) &
      " CASES" & Natural'Image(total_cases) & " FD" & Interfaces.C.int'Image(baseline) &
      "->" & Interfaces.C.int'Image(final_count));
  end run_burst;

  procedure run_capacity(iterations:Positive:=1) is
    campaign:Campaign_Owner;
    baseline,final_count:Interfaces.C.int;
    total_cases:Natural:=0;
  begin
    require(iterations<=1_000,"Capacity cancellation repetition bound");
    for iteration in 1..iterations loop
      run_menu_case(campaign,Menu_Pointer_Select,False,Foreign_Captured,capacity_pressure=>True);
      total_cases:=total_cases+1;
      run_menu_case(campaign,Menu_Pointer_Select,True,Foreign_Captured,capacity_pressure=>True);
      total_cases:=total_cases+1;
      if iteration=1 then baseline:=host_fd_count;require(baseline>=0,"Warmed capacity descriptor baseline");end if;
    end loop;
    final_count:=host_fd_count;
    require(final_count=baseline and then total_cases=2*iterations,"Capacity exact cardinality and descriptor balance");
    Ada.Text_IO.Put_Line("PASS borrowed-capacity-repeat" & Positive'Image(iterations) &
      " CASES" & Natural'Image(total_cases) & " FD" & Interfaces.C.int'Image(baseline) &
      "->" & Interfaces.C.int'Image(final_count));
  end run_capacity;

  procedure run_foreign(iterations:Positive:=1) is
    campaign:Campaign_Owner;
    baseline,final_count:Interfaces.C.int;
    total_cases:Natural:=0;
  begin
    require(iterations<=1_000,"Foreign ingress repetition bound");
    for iteration in 1..iterations loop
      run_menu_case(campaign,Menu_Pointer_Select,False,Foreign_Captured);total_cases:=total_cases+1;
      run_menu_case(campaign,Menu_Pointer_Select,True,Foreign_Captured);total_cases:=total_cases+1;
      run_menu_case(campaign,Menu_Pointer_Select,True,Foreign_Queued_Successor);total_cases:=total_cases+1;
      if iteration=1 then baseline:=host_fd_count;require(baseline>=0,"Warmed foreign descriptor baseline");end if;
    end loop;
    final_count:=host_fd_count;
    require(final_count=baseline and then total_cases=3*iterations,"Foreign exact cardinality and descriptor balance");
    Ada.Text_IO.Put_Line("PASS borrowed-foreign-repeat" & Positive'Image(iterations) &
      " CASES" & Natural'Image(total_cases) & " FD" & Interfaces.C.int'Image(baseline) &
      "->" & Interfaces.C.int'Image(final_count));
  end run_foreign;

  procedure run_menus(iterations:Positive:=1) is
    campaign:Campaign_Owner;
    baseline,final_count:Interfaces.C.int;
    total_cases:Natural:=0;
  begin
    require(iterations<=1_000,"Menu repetition bound");
    for iteration in 1..iterations loop
      for selected in Menu_Case loop
        run_menu_case(campaign,selected,False);total_cases:=total_cases+1;
        run_menu_case(campaign,selected,True);total_cases:=total_cases+1;
      end loop;
      if iteration=1 then baseline:=host_fd_count;require(baseline>=0,"Warmed menu descriptor baseline");end if;
    end loop;
    final_count:=host_fd_count;
    require(final_count=baseline,"Repeated menu descriptor balance");
    require(total_cases=14*iterations,"Exact completed menu case cardinality");
    Ada.Text_IO.Put_Line("PASS borrowed-menu-repeat" & Positive'Image(iterations) &
      " CASES" & Natural'Image(total_cases) & " FD" & Interfaces.C.int'Image(baseline) &
      "->" & Interfaces.C.int'Image(final_count));
  end run_menus;

  procedure run_qualification_menu(iterations:Positive:=1) is
    campaign:Campaign_Owner;
    baseline,final_count:Interfaces.C.int;
  begin
    require(iterations<=1_000,"Qualified menu repetition bound");
    for iteration in 1..iterations loop
      run_menu_case(campaign,Menu_Snapshot_Lifetime,False,qualified=>True);
      run_menu_case(campaign,Menu_Snapshot_Lifetime,True,qualified=>True);
      for selected in Scroll_Mode range Wheel_Coverage_Cancel..Select_Last loop
        run_menu_case(campaign,Menu_Pointer_Select,False,scroll=>selected,qualified=>True);
        run_menu_case(campaign,Menu_Pointer_Select,True,scroll=>selected,qualified=>True);
      end loop;
      if iteration=1 then
        baseline:=host_fd_count;require(baseline>=0,"Warmed qualified menu descriptor baseline");
      end if;
    end loop;
    final_count:=host_fd_count;
    require(final_count=baseline,"Qualified menu descriptor balance");
    Ada.Text_IO.Put_Line("PASS borrowed-qualification-menu-repeat" & Positive'Image(iterations) &
      " CASES" & Natural'Image(10*iterations) & " FD" & Interfaces.C.int'Image(baseline) &
      "->" & Interfaces.C.int'Image(final_count));
  end run_qualification_menu;

  procedure run_qualification(iterations:Positive:=1) is
    campaign:Campaign_Owner;
    baseline,final_count:Interfaces.C.int;
  begin
    require(iterations<=1_000,"Qualification repetition bound");
    for iteration in 1..iterations loop
      run_content_case(campaign,False,qualified=>True);
      run_content_case(campaign,True,qualified=>True);
      if iteration=1 then
        baseline:=host_fd_count;require(baseline>=0,"Warmed qualification descriptor baseline");
      end if;
    end loop;
    final_count:=host_fd_count;
    require(final_count=baseline,"Qualification descriptor balance");
    Ada.Text_IO.Put_Line("PASS borrowed-qualification-repeat" & Positive'Image(iterations) &
      " CASES" & Natural'Image(2*iterations) & " FD" & Interfaces.C.int'Image(baseline) &
      "->" & Interfaces.C.int'Image(final_count));
  end run_qualification;

  procedure run_content(iterations:Positive:=1) is
    campaign:Campaign_Owner;
    baseline,final_count:Interfaces.C.int;
    case_count,total_cases:Natural:=0;
    expected_cases:constant Positive:=3 +
      (Content_Control_Case'Pos(Content_Nonunit_Scale)-Content_Control_Case'Pos(Content_First_Show)+1) +
      (Content_Fault_Case'Pos(Content_Commit_Destroy)-Content_Fault_Case'Pos(Content_Qualifier_Stop)+1) + 5;
  begin
    require(iterations<=1_000,"Content repetition bound");
    for iteration in 1..iterations loop
      case_count:=0;
      run_content_case(campaign,False);case_count:=case_count+1;
      run_content_case(campaign,True);case_count:=case_count+1;
      run_content_case(campaign,True,successor=>True);case_count:=case_count+1;
      for controls in Content_First_Show..Content_Nonunit_Scale loop
        run_content_case(campaign,True,controls=>controls);case_count:=case_count+1;
      end loop;
      for fault in Content_Qualifier_Stop..Content_Commit_Destroy loop
        run_content_fault(campaign,fault);case_count:=case_count+1;
      end loop;
      run_content_fault(campaign,Content_No_Fault,destroy_before_work=>True);case_count:=case_count+1;
      run_content_terminal(campaign);case_count:=case_count+1;
      run_content_terminal(campaign,Content_Publication_Failed);case_count:=case_count+1;
      run_content_terminal(campaign,Content_Snapshot_Pending_Lost);case_count:=case_count+1;
      run_content_terminal(campaign,Content_Snapshot_Pending_Lost,selected_queue=>False);case_count:=case_count+1;
      require(case_count=expected_cases,"All declared content cases returned successfully");
      total_cases:=total_cases+case_count;
      -- The complete first campaign includes actual terminal transport cleanup
      -- and warms renderer/runtime one-time descriptors. No process-wide FD
      -- model, extra event loop, or arbitrary settling sleep is introduced.
      if iteration=1 then
        baseline:=host_fd_count;require(baseline>=0,"Warmed content descriptor baseline");
      end if;
    end loop;
    final_count:=host_fd_count;
    require(final_count=baseline,"Repeated content campaign descriptor balance");
    require(total_cases=expected_cases*iterations,"Exact completed content case cardinality");
    Ada.Text_IO.Put_Line("PASS borrowed-content-repeat" & Positive'Image(iterations) &
      " CASES" & Natural'Image(total_cases) & " FD" & Interfaces.C.int'Image(baseline) &
      "->" & Interfaces.C.int'Image(final_count));
  end run_content;

  procedure run_roles(iterations:Positive:=1) is
    campaign:Campaign_Owner;
    baseline,final_count:Interfaces.C.int;
  begin
    require(iterations<=10_000,"Role repetition bound");
    require(role_exhaustion=0,"Host request, epoch and done identities refuse exhaustion without wrap");
    Ada.Text_IO.Put_Line("PASS borrowed-role issuer-exhaustion");
    for iteration in 1..iterations loop
      for selected in Role_Default..Role_Connection_Lost loop run_role_case(campaign,selected);end loop;
      run_role_case(campaign,Role_Terminal_Live);
      for extra in Role_Final_Stale..Role_Assign_Destroy loop run_role_case(campaign,extra);end loop;
      for stage in 1..3 loop run_role_case(campaign,Role_Common_Fault,stage);end loop;
      if iteration=1 then baseline:=host_fd_count;require(baseline>=0,"Role baseline descriptors");end if;
    end loop;
    final_count:=host_fd_count;
    require(final_count=baseline,"Repeated role campaign descriptor balance");
    Ada.Text_IO.Put_Line("PASS borrowed-role-repeat" & Positive'Image(iterations) &
      " FD" & Interfaces.C.int'Image(baseline) & "->" & Interfaces.C.int'Image(final_count));
  end run_roles;
  procedure run_role_shape_unknown(stage:Positive) is campaign:Campaign_Owner;
  begin
    require(stage<=6,"Receipt shape fault bound");
    run_role_case(campaign,Role_Case'Val(Role_Case'Pos(Role_Acquired_Null)+stage-1));
  end run_role_shape_unknown;
  procedure run_role_unknown(retirement:Boolean) is campaign:Campaign_Owner;
  begin run_role_case(campaign,(if retirement then Role_Retire_Unknown else Role_Assign_Unknown));end run_role_unknown;

  procedure run_targets (iterations : Positive := 1) is
    campaign : Campaign_Owner;
    baseline, final_count : Interfaces.C.int := -1;
  begin
    if iterations>10_000 then raise Program_Error with "Target repeat bound exceeded"; end if;
    for iteration in 1..iterations loop
      for selected in Target_Normal..Target_Generation loop
        run_target_case(campaign,selected);
      end loop;
      for stage in 1..10 loop
        if stage=1 or else stage>=8 then run_target_case(campaign,Target_Fault,stage);end if;
      end loop;
      for selected in Target_Case loop
        if selected in Target_Normal | Target_Return_Retained | Target_Return_Consumed_Throw |
          Target_Return_Retained_Throw | Target_Return_Wake | Target_Native_Stop | Target_Late_Destroy | Target_Capacity
        then
          run_running_target_case(campaign,selected);
        end if;
      end loop;
      Ada.Text_IO.Put_Line("PASS borrowed-target-regular");
      if iteration=1 then
        baseline:=host_fd_count;
        require(baseline>=0,"Target warmed descriptor inventory succeeds");
      end if;
    end loop;
    if iterations>1 then
      final_count:=host_fd_count;
      require(final_count>=0 and then final_count=baseline,
              "Target repetition preserves warmed descriptor baseline");
      Ada.Text_IO.Put_Line("PASS borrowed-target-fd-baseline" &
        Interfaces.C.int'Image(baseline) & Interfaces.C.int'Image(final_count));
      Ada.Text_IO.Put_Line("PASS borrowed-target-repeat" & Positive'Image(iterations));
    end if;
  end run_targets;

  procedure run_target_return_unknown(throws : Boolean) is
    campaign : Campaign_Owner;
  begin
    run_target_case(campaign,
      (if throws then Target_Return_Unknown_Throw else Target_Return_Unknown));
    raise Program_Error with "Unknown target return unexpectedly completed";
  end run_target_return_unknown;

  procedure run_target_unknown(stage : Positive) is
    campaign : Campaign_Owner;
  begin
    require(stage in 2..7,"Unknown target stage must be 2..7");
    run_target_case(campaign,Target_Fault,stage);
    raise Program_Error with "Unknown target unexpectedly returned";
  end run_target_unknown;

  procedure run_regular (iterations : Positive := 1) is
    campaign : Campaign_Owner;
    prior : aliased Host_Identity;
    descriptors_before, descriptors_after : Interfaces.C.int := -1;
  begin
    require (iterations <= 10_000, "Repeat bound exceeded");
    declare
      value : Interfaces.Unsigned_64 := Interfaces.Unsigned_64'Last - 1;
      exhausted : Boolean := False;
    begin
      require(next_host_turn_incarnation(0)=1,"Zero Turn witness advances to first");
      value := next_host_turn_incarnation(value);
      require(value=Interfaces.Unsigned_64'Last,"Last Turn witness remains representable");
      begin
        value := next_host_turn_incarnation(value);
      exception
        when failure : Program_Error =>
          require(Ada.Exceptions.Exception_Message(failure)=
            "Wayland host: Turn incarnation exhausted","Exact witness exhaustion cause");
          exhausted := True;
      end;
      require(exhausted and then value=Interfaces.Unsigned_64'Last,
        "Checked successor rejects wrap without changing the caller's scalar");
    end;
    if host_abi_supported=0 then
      run_case(campaign,7,Unsupported_ABI);
      Ada.Text_IO.Put_Line("PASS borrowed-host-wire unsupported-abi");
      return;
    end if;
    for iteration in 1 .. iterations loop
      for version in 3 .. 7 loop
        run_case(campaign,version,Normal,prior'access);
      end loop;
      run_case(campaign,1,Normal);run_case(campaign,2,Normal);
      run_case(campaign,8,Normal);
      for selected in No_Acquisition .. Connection_Lost loop
        run_case(campaign,7,selected,prior'access);
      end loop;
      run_case(campaign,7,Wrong_Class);run_case(campaign,7,Wrong_Connection);
      for selected in Live_Disposal .. Disconnected_Disposal loop
        run_disposal_case(campaign,selected);
      end loop;
      for selected in Slot_Live..Slot_Wake_Failed loop
        run_slot_case(campaign,selected);
      end loop;
      Ada.Text_IO.Put_Line("PASS borrowed-slot regular");
      Ada.Text_IO.Put_Line("PASS borrowed-disposal regular");
      Ada.Text_IO.Put_Line("PASS borrowed-host-wire regular");
      if iteration=1 and then iterations>1 then
        descriptors_before := host_fd_count;
        require (descriptors_before>=0, "Fixture descriptor observation unsupported");
      end if;
    end loop;
    if iterations>1 then
      descriptors_after := host_fd_count;
      require (descriptors_after=descriptors_before,
               "Repeated fixture retained process descriptors");
      Ada.Text_IO.Put_Line("PASS borrowed-host-fd-baseline" &
        Interfaces.C.int'Image(descriptors_before) &
        Interfaces.C.int'Image(descriptors_after));
    end if;
  end run_regular;

  procedure run_unknown (removal : Boolean) is
    campaign : Campaign_Owner;
  begin
    run_case(campaign,7,(if removal then Removal_Unknown else Install_Unknown));
  end run_unknown;
end Guiyom.Display.Wayland.Host_Tester;

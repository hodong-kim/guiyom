-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
with Ada.Environment_Variables;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Text_IO;
with GNAT.OS_Lib;
with Clair.Errno;
with Guiyom.Events;
with Guiyom.Display_Channels;
with Guiyom.Display_Commands;
with Ada.Strings.Unbounded;
with System.Address_To_Access_Conversions;
with Guiyom.Display.Wayland.Tester;
with Guiyom.Runtime;
with Guiyom.Raster_Allocation;
with Guiyom.Renderer;
with Guiyom.Session;
with Guiyom.Session.Tester;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Snapshot;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;

package body Guiyom.Display.Wayland.Owned_Tester is
  package ST renames Guiyom.Session.Tester;
  package WT renames Guiyom.Widget.Window.Tester;
  package PF renames Guiyom.Rendering_Profile.Skia.Test_Fixture;
  use type Interfaces.C.int;
  use type Interfaces.C.unsigned;
  use type Interfaces.Unsigned_64;
  use type Clair.Status.Code;
  use type Guiyom.Renderer.Renderer_Access;

  type Stats is record
    created, live, released, surfaces, keyboards : Interfaces.C.int;
    surface_live, pool_live, buffer_live, callback_created : Interfaces.C.int;
  end record with Convention => C;
  type Slot_Observation is record
    enabled,held,commits,detaches,releases,failed : Interfaces.C.int;
  end record with Convention=>C;
  function slot_control(fixture:System.Address; operation:Interfaces.C.int;
    id:Interfaces.Unsigned_32; result:out Slot_Observation) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"guiyom_wayland_slot_fixture_control";
  function slot_proxy_id(proxy:System.Address) return Interfaces.Unsigned_32
    with Import,Convention=>C,External_Name=>"guiyom_wayland_slot_fixture_proxy_id";
  type Wire_Observation is record
    requests, callbacks, client_alive, last_callback_id : Interfaces.Unsigned_64;
  end record with Convention => C;
  type Disposal_Objects is record
    surface, pool, buffer, address : System.Address := System.Null_Address;
    fd : Interfaces.C.int := -1;
    size : Interfaces.C.int := 0;
  end record with Convention => C;
  type Address_Array is array (Interfaces.C.unsigned range <>) of System.Address
    with Convention => C;
  function fd_count return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_host_fixture_fd_count";
  function fixture_open (shell : Interfaces.C.int; fd : out Interfaces.C.int)
    return System.Address with Import, Convention => C,
    External_Name => "guiyom_wayland_owned_fixture_open";
  procedure fixture_close (fixture : System.Address) with Import, Convention => C,
    External_Name => "guiyom_wayland_host_fixture_close";
  function fixture_command (fixture : System.Address; command : Interfaces.C.int;
                            result : out Stats) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_command";
  function wire_snapshot (fixture : System.Address; result : out Wire_Observation)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_owned_fixture_wire";
  function wire_barrier (fixture, display : System.Address; result : out Wire_Observation)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_owned_fixture_barrier";
  function allocate_disposal (compositor, shm : System.Address; objects : out Disposal_Objects)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_owned_fixture_allocate_disposal";
  function listener_create (buffer, busy, ctx : System.Address; handle : Interfaces.Unsigned_64)
    return System.Address with Import, Convention => C,
    External_Name => "guiyom_wayland_buffer_listener_create";
  function fd_alive (fd : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_wayland_host_fixture_fd_alive";
  function mapping_alive (address : System.Address; size : Interfaces.C.int)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_host_fixture_mapping_alive";
  function mapping_probe return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_wayland_host_fixture_mapping_probe";
  function observer_begin (display : System.Address) return System.Address
    with Import, Convention => C, External_Name => "guiyom_owned_proxy_observer_begin";
  function observer_expect (observer, proxy : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_owned_proxy_observer_expect";
  function observer_snapshot (observer : System.Address;
    expected, consumed, disconnects, failures : out Interfaces.C.unsigned)
    return Interfaces.C.int with Import, Convention => C,
    External_Name => "guiyom_owned_proxy_observer_snapshot";
  function observer_end (observer : System.Address) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_owned_proxy_observer_end";
  function optional_proxies (factory, input, window : System.Address;
    clipboard, cursor_manager, data_manager : in out System.Address;
    limit : Interfaces.C.unsigned) return Interfaces.C.int
    with Import, Convention => C,
    External_Name => "guiyom_wayland_owned_optional_proxies_for_test";
  function child_addresses (input, window, clipboard : System.Address;
    output : System.Address; capacity : Interfaces.C.unsigned) return Interfaces.C.int
    with Import, Convention => C,
    External_Name => "guiyom_wayland_owned_proxy_addresses_for_test";
  package Surface_Conversions is new System.Address_To_Access_Conversions (Surface_Context);
  use type Surface_Conversions.Object_Pointer;
  type Case_Kind is (Normal, Deferred, Lost, Held, Refused, Session_Finalize,
                     Held_Frames, Unknown_Task, Partial_Startup);
  type Lease_Array is array (Positive range <>) of Guiyom.Display.Resource_Lease;

  procedure require (condition : Boolean; message : String) is
  begin
    if not condition then
      -- Ownership assertions run only in the isolated probe. Report before
      -- controlled-object/task unwinding can obscure the failing boundary.
      Ada.Text_IO.Put_Line("FAIL owned-proxy assertion: " & message);
      Ada.Text_IO.Flush;
      GNAT.OS_Lib.OS_Exit(1);
    end if;
  end require;
  procedure okay (status : Clair.Status.Code; stage : String := "owner operation") is
  begin
    require(status=Clair.Status.OK,"Owned fixture " & stage & " failed: " & status'Image);
  end okay;

  procedure run_case (selected : Case_Kind; optional_count : Interfaces.C.unsigned := 0;
                      real_optional : Boolean := False) is
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    owner : Provider_Owner;
    profile : PF.Context;
    fixture, observer : System.Address := System.Null_Address;
    fd : Interfaces.C.int;
    ctx : Context_Access;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    snapshot : Guiyom.Snapshot.Window_Snapshot;
    window_lease, storage_lease : Guiyom.Display.Resource_Lease;
    circuit_holds : Lease_Array(1 .. Guiyom.GC_THRESHOLD);
    circuit_hold_count : Natural := 0;
    window_surface, storage_surface : Surface_Conversions.Object_Pointer;
    storage_resource : Guiyom.Display.Window_Resource_Access;
    storage_handle : Guiyom.Window_Handle;
    objects : Disposal_Objects;
    status : Clair.Status.Code;
    stats_now : Stats;
    before_wire, after_wire : Wire_Observation;
    expected, consumed, disconnects, failures : Interfaces.C.unsigned;
    addresses : aliased Address_Array(0 .. 31);
    address_count : Interfaces.C.int;
    rejected : Boolean := False;
    old_listener : System.Address;

    procedure expect (proxy : System.Address) is
    begin
      if proxy /= System.Null_Address then
        require(observer_expect(observer,proxy)=0,"Exact proxy ledger duplicate/capacity");
      end if;
    end expect;
    procedure observe_resource (res : Guiyom.Display.Window_Resource_Access) is
      surface : Surface_Conversions.Object_Pointer;
    begin
      if res=null then return; end if;
      expect(res.native_handle);
      surface:=Surface_Conversions.To_Pointer(res.device_context);
      if surface/=null then
        address_count:=child_addresses(System.Null_Address,surface.surface_data,
                                      System.Null_Address,addresses'address,32);
        require(address_count>=0,"C role address observation");
        for i in 0 .. address_count-1 loop expect(addresses(Interfaces.C.unsigned(i))); end loop;
        for slot in surface.cache'range loop
          expect(surface.cache(slot).wl_buffer);expect(surface.cache(slot).pool);
        end loop;
      end if;
    end observe_resource;
    procedure arm_observer is
    begin
      observer:=observer_begin(ctx.display);
      require(observer/=System.Null_Address,"Begin exact production proxy observation");
      expect(ctx.registry);expect(ctx.compositor);expect(ctx.shm);expect(ctx.xdg_wm_base);
      expect(ctx.viewporter);expect(ctx.fractional_scale_manager);expect(ctx.decoration_manager);
      expect(ctx.cursor_shape_manager);expect(ctx.data_device_manager);expect(ctx.seat);
      address_count:=child_addresses(ctx.input_state,System.Null_Address,ctx.clipboard_state,
                                     addresses'address,32);
      require(address_count>=0,"C input/Clipboard address observation");
      for i in 0 .. address_count-1 loop expect(addresses(Interfaces.C.unsigned(i))); end loop;
      for slot in ctx.pool'range loop observe_resource(ctx.pool(slot).res); end loop;
      for slot in 1 .. ctx.deferred_resources.count loop
        observe_resource(ctx.deferred_resources.items(slot));
      end loop;
    end arm_observer;
    procedure observe is
    begin
      require(observer_snapshot(observer,expected,consumed,disconnects,failures)=0,
              "Read exact production proxy observation");
    end observe;
    procedure trip_real_circuit_breaker is
      handle : Guiyom.Window_Handle;
      failure : Guiyom.Display.Terminal_Failure_Snapshot;
      diagnostic : Guiyom.Display.Teardown_Diagnostic_Snapshot;
    begin
      ctx.backend_shutdown_wakeup_refused_for_test:=True;
      for i in circuit_holds'range loop
        -- Physical-only fixture identities are not Window Registry claims.
        -- Prove noncollision with this Context's one actual logical Window.
        require(Guiyom.Window_Identity(10000+i)/=window_lease.res.owner_identity,
                "Synthetic circuit owner must differ from actual Window identity");
        handle:=ctx.allocate_handle(Guiyom.Window_Identity(10000+i));
        ctx.acquire_resource_lease(handle,circuit_holds(i));
        require(Guiyom.Display.is_valid(circuit_holds(i)),"Circuit-breaker original lease");
        circuit_hold_count:=i;
        ctx.invalidate_handle(handle);
        ctx.confirm_destruction(handle,Guiyom.Window_Control.Control_Revision'Last);
      end loop;
      failure:=ctx.get_terminal_failure;
      diagnostic:=ctx.get_teardown_diagnostics;
      require(ctx.circuit_breaker_tripped and then failure.valid and then
        failure.code=2 and then diagnostic.valid and then diagnostic.teardown_had_failure and then
        diagnostic.native_cleanup_code=Integer(Clair.Status.INTERNAL_ERROR),
        "Causal circuit breaker2 remains primary; injected wake refusal is secondary");
      ctx.backend_shutdown_wakeup_refused_for_test:=False;
    end trip_real_circuit_breaker;
    procedure await_task_return is
    begin
      for attempt in 1 .. 2000 loop
        exit when ctx.backend_task'terminated;
        delay 0.001;
      end loop;
      require(ctx.backend_task'terminated,"Owned task return deadline");
    end await_task_return;
  begin
    -- Standalone child only: never borrow the desktop socket/environment.
    require(not Ada.Environment_Variables.Exists("WAYLAND_SOCKET"),
            "Owned probe requires a fresh isolated socket environment");
    fixture:=fixture_open((if selected=Partial_Startup then 0 elsif real_optional then 2 else 1),fd);
    require(fixture/=System.Null_Address and then fd>=0,"Owned server-only initialization");
    okay(create_provider(owner),"create Provider");okay(PF.initialize(profile),"initialize Profile");
    okay(Guiyom.Runtime.initialize(runtime,get_provider(owner),PF.get_profile(profile)),"initialize Runtime");
    Ada.Environment_Variables.Set("WAYLAND_SOCKET",
      Ada.Strings.Fixed.Trim(Interfaces.C.int'Image(fd),Ada.Strings.Both));
    -- Irrevocable handoff. Unexpected pre-connect failure is isolated fail-stop,
    -- never blind close of a numeric descriptor that production may have reused.
    begin
      Guiyom.Session.initialize(session,runtime);
    exception
      when failure : Guiyom.Display.External_Failure =>
        require(selected=Partial_Startup and then
          Ada.Exceptions.Exception_Message(failure)=
            "Wayland: compositor, wl_shm, or xdg_wm_base is unavailable",
          "Expected exact partial owned startup failure");
        rejected:=True;
    end;
    Ada.Environment_Variables.Clear("WAYLAND_SOCKET");
    if selected=Partial_Startup then
      require(rejected and then Guiyom.Session.is_closed(session) and then
        Guiyom.Runtime.get_active_session_count(runtime)=0 and then
        Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=0,
        "Partial startup returns all durable Session/Provider owners");
      okay(Guiyom.Runtime.shutdown(runtime),"shutdown Runtime");
      okay(Guiyom.Runtime.finalize(runtime),"finalize Runtime");okay(destroy_provider(owner),"destroy Provider");
      okay(PF.finalize(profile),"finalize Profile");fixture_close(fixture);
      Ada.Text_IO.Put_Line("PASS owned-proxy partial-startup");return;
    end if;
    ctx:=Context_Access(Guiyom.Session.Widget_Bridge.get_display(session));
    require(ctx/=null and then ctx.backend_task/=null and then
      not ctx.backend_callbacks_quiescent,"Actual owned backend task/source ownership");
    if selected=Held_Frames then
      declare observation : Slot_Observation;begin
        require(slot_control(fixture,0,0,observation)=0,"Owned delayed-release mode");
      end;
    end if;
    window:=Guiyom.Widget.Window.create(session'unchecked_access,(64,64),"Owned proxy retirement");
    window.set_visible(True);
    ST.publish_control_commands_for_test(session);
    for attempt in 1 .. 2000 loop
      ST.process_event_queue_opportunity_for_test(session);
      exit when WT.is_realized(window);
      delay 0.001;
    end loop;
    require(WT.is_realized(window),"Real owned xdg Window realization");
    WT.capture_recovery_snapshot_for_test(window,snapshot);
    ctx.acquire_resource_lease(snapshot.handle,window_lease);
    require(Guiyom.Display.is_valid(window_lease),"Hold original Window resource lease");
    window_surface:=Surface_Conversions.To_Pointer(window_lease.res.device_context);
    require(window_surface/=null and then window_surface.surface_data/=System.Null_Address,
            "Actual role owner from production creation");
    if selected=Held_Frames then
      declare
        observation : Slot_Observation;
        ids : array(Guiyom.Frame_Index) of Interfaces.Unsigned_32;
        mappings : array(Guiyom.Frame_Index) of System.Address;
        sizes : array(Guiyom.Frame_Index) of Interfaces.C.int;
      begin
        for attempt in 1..2000 loop
          window.repaint;
          ST.process_event_queue_opportunity_for_test(session);
          ST.publish_control_commands_for_test(session);
          require(slot_control(fixture,2,0,observation)=0 and then observation.failed=0,
                  "Observe real owned Renderer/present commits");
          exit when observation.held=3;
          delay 0.001;
        end loop;
        Ada.Text_IO.Put_Line("Owned held-frame diagnostic held" & observation.held'Image &
          " commits" & observation.commits'Image & " detaches" & observation.detaches'Image &
          " shutdown " & ctx.shutdown_requested'Image & " mapping " & window_surface.mapping_state'Image);
        require(observation.held=3 and then observation.commits=3,
                "Actual owned Renderer/present fills its three rotating slots");
        Guiyom.Display.Wayland.Tester.hold_next_command_callback_for_test(ctx.all);
        for attempt in 1..2000 loop
          exit when ctx.command_callback_held_for_test;delay 0.001;
        end loop;
        require(ctx.command_callback_held_for_test,"Owned slot inspection callback barrier");
        for slot in Guiyom.Frame_Index range 0..2 loop
          require(window_surface.cache(slot).busy=1 and then
            Guiyom.Display.is_valid(window_surface.cache(slot).hold),
            "Each actual owned presentation retains its exact slot lease");
          ids(slot):=slot_proxy_id(window_surface.cache(slot).wl_buffer);
          mappings(slot):=window_surface.cache(slot).addr;
          sizes(slot):=window_surface.cache(slot).size;
        end loop;
        require(window_surface.cache(3).busy=0 and then
          not Guiyom.Display.is_valid(window_surface.cache(3).hold) and then
          window_surface.cache(3).wl_buffer=System.Null_Address and then
          window_surface.cache(3).addr=System.Null_Address,
          "Fourth backend cache slot is outside the three-role Renderer rotation");
        require(Natural(window_lease.res.ref_count)>=4,
                "Three actual owned slot pins plus original observer lease");
        Guiyom.Display.Wayland.Tester.release_command_callback_for_test(ctx.all);
        Ada.Text_IO.Put_Line("Owned held-frame phase: logical destroy");
        Guiyom.Widget.Window.destroy(window);
        ST.publish_control_commands_for_test(session);
        Guiyom.Display.release(window_lease);
        Ada.Text_IO.Put_Line("Owned held-frame phase: await live detach");
        for attempt in 1..2000 loop
          require(slot_control(fixture,2,0,observation)=0,"Observe owned cleanup detach");
          exit when observation.detaches>0;
          delay 0.001;
        end loop;
        Ada.Text_IO.Put_Line("Owned detach observation: held" & observation.held'Image &
          " detaches" & observation.detaches'Image & " failed" & observation.failed'Image &
          " shutdown " & ctx.shutdown_requested'Image);
        require(observation.detaches=1 and then observation.held=3 and then
          not Boolean(ctx.shutdown_requested),
          "Owned live per-Window detach occurs before waiting on three Renderer buffers");
        for slot in Guiyom.Frame_Index range 0..2 loop
          require(mapping_alive(mappings(slot),sizes(slot))=1,
                  "Withheld owned slot retains physical storage after logical Window destroy");
          require(slot_control(fixture,1,ids(slot),observation)=0,
                  "Release actual owned frame from server");
        end loop;
        for attempt in 1..2000 loop
          require(fixture_command(fixture,Character'Pos('S'),stats_now)=0,
                  "Observe automatic owned resource cleanup");
          exit when stats_now.buffer_live=0 and then stats_now.surface_live=0;
          delay 0.001;
        end loop;
        require(stats_now.buffer_live=0 and then stats_now.surface_live=0 and then
          not Boolean(ctx.shutdown_requested),
          "Owned release notifications drive cleanup without Session teardown or polling work");
        Guiyom.Display.Wayland.Tester.hold_next_command_callback_for_test(ctx.all);
        for attempt in 1..2000 loop
          exit when ctx.command_callback_held_for_test;delay 0.001;
        end loop;
        require(ctx.command_callback_held_for_test,
                "Local cleanup return precedes mapping and owner observation");
        for slot in Guiyom.Frame_Index range 0..2 loop
          require(mapping_alive(mappings(slot),sizes(slot))=0,"Owned frame mapping reclaimed");
        end loop;
        Ada.Text_IO.Put_Line("Owned held-frame phase: cleanup returned");
        window_surface:=null;
        -- Only observation polls above; production task alone dispatched,
        -- settled holds and reclaimed the retired Window.
        ctx.request_shutdown;
        arm_observer;
        Guiyom.Display.Wayland.Tester.release_command_callback_for_test(ctx.all);
        Guiyom.Session.finalize(session);
        observe;
        require(consumed=expected and then disconnects=1 and then failures=0,
                "Owned delayed-frame cleanup preserves final proxy ordering");
        require(observer_end(observer)=0,"Owned delayed-frame observation release");
        okay(Guiyom.Runtime.shutdown(runtime));okay(Guiyom.Runtime.finalize(runtime));
        okay(destroy_provider(owner));okay(PF.finalize(profile));fixture_close(fixture);
        Ada.Text_IO.Put_Line("PASS owned-proxy held-frames");
        return;
      end;
    end if;
    if selected=Session_Finalize then
      Guiyom.Display.Wayland.Tester.hold_next_command_callback_for_test(ctx.all);
      for attempt in 1 .. 2000 loop
        exit when ctx.command_callback_held_for_test;delay 0.001;
      end loop;
      require(ctx.command_callback_held_for_test,"Session-finalize native snapshot barrier");
      ctx.request_shutdown;
      arm_observer;
      Guiyom.Display.release(window_lease);
      Guiyom.Widget.Window.destroy(window);
      Guiyom.Display.Wayland.Tester.release_command_callback_for_test(ctx.all);
      -- No private stop rendezvous or direct backend shutdown in this case.
      Guiyom.Session.finalize(session);
      observe;
      require(expected>=8 and then consumed=expected and then disconnects=1 and then
        failures=0 and then Guiyom.Session.is_closed(session),
        "Actual Session finalization owns stop/join/proxy/common teardown ordering");
      require(observer_end(observer)=0,"Session finalization observation release");
      okay(Guiyom.Runtime.shutdown(runtime),"shutdown Runtime");
      okay(Guiyom.Runtime.finalize(runtime),"finalize Runtime");okay(destroy_provider(owner),"destroy Provider");
      okay(PF.finalize(profile),"finalize Profile");fixture_close(fixture);
      Ada.Text_IO.Put_Line("PASS owned-proxy session-finalize");return;
    end if;
    if selected=Unknown_Task then
      ctx.backend_abort_before_cleanup_for_test:=True;
      Guiyom.Display.Wayland.Tester.trigger_backend_loop_error_for_test(ctx.all);
      await_task_return;
      require(not ctx.backend_callbacks_quiescent,"Actual abnormal task lacks source receipt");
      arm_observer;
      begin
        Guiyom.Session.finalize(session);
      exception
        when failure : Program_Error =>
          require(Ada.Exceptions.Exception_Message(failure)=
            "Guiyom.Session: active Window lifetime blocks finalization",
            "Live Widget preflight must precede Factory teardown");
          rejected:=True;
      end;
      require(rejected and then not ST.session_is_quarantined_for_test(session),
              "Logical Window preflight is known-retained, not native Unknown");
      -- Close the logical Widget, but retain the original native Resource lease.
      -- Only now does real Session teardown reach the Factory/source-proof gate.
      Guiyom.Widget.Window.destroy(window);
      for attempt in 1 .. 8 loop
        begin Guiyom.Session.finalize(session);exception when Program_Error=>null;end;
      end loop;
      observe;
      require(ST.session_is_quarantined_for_test(session) and then
        Guiyom.Runtime.get_active_session_count(runtime)=1 and then
        Provider_Implementation_Access(owner.provider).lifecycle_state.live_instance_total=1 and then
        ctx.display/=System.Null_Address and then ctx.backend_task/=null and then
        consumed=0 and then disconnects=0 and then failures=0 and then
        window_lease.res.renderer/=null,
        "Unknown task retains exact proxy/task/Resource/Runtime owners without retry");
      Ada.Text_IO.Put_Line("PASS owned-proxy unknown-task retained no-retry");
      Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(86);
    end if;
    if selected=Held then
      Guiyom.Display.Wayland.Tester.hold_next_command_callback_for_test(ctx.all);
      for attempt in 1 .. 2000 loop
        exit when ctx.command_callback_held_for_test;delay 0.001;
      end loop;
      require(ctx.command_callback_held_for_test,"Actual command callback held");
      trip_real_circuit_breaker;
      require(ctx.display/=System.Null_Address and then not ctx.backend_callbacks_quiescent
        and then window_lease.res.native_handle/=System.Null_Address,
        "Stop ingress cannot sweep while command callback is active");
      Guiyom.Display.Wayland.Tester.release_command_callback_for_test(ctx.all);
    elsif selected=Lost then
      require(fixture_command(fixture,Character'Pos('L'),stats_now)=0,"Real peer connection loss");
    else
      if selected=Refused then ctx.backend_cleanup_refused_for_test:=True;end if;
      ctx.request_shutdown;okay(signal_backend_shutdown(ctx.all),"signal stop");
    end if;
    ctx.backend_task.stop(status);
    if selected=Refused then
      require(status/=Clair.Status.OK and then not ctx.backend_callbacks_quiescent and then
        not ctx.backend_task'terminated and then ctx.display/=System.Null_Address,
        "Preeffect source refusal retains live task/connection");
      ctx.backend_cleanup_refused_for_test:=False;
      ctx.backend_task.stop(status);
    end if;
    okay(status,"task stop");await_task_return;
    require(ctx.backend_callbacks_quiescent,"Successful source cleanup receipt");
    for i in 1 .. circuit_hold_count loop Guiyom.Display.release(circuit_holds(i));end loop;

    if selected not in Lost | Held then
      require(Guiyom.Window_Identity(9001)/=window_lease.res.owner_identity,
              "Synthetic storage owner must differ from actual Window identity");
      storage_handle:=ctx.allocate_handle(Guiyom.Window_Identity(9001));
      ctx.acquire_resource_lease(storage_handle,storage_lease);
      require(Guiyom.Display.is_valid(storage_lease),"Exact storage owner lease");
      storage_resource:=storage_lease.res;
      Guiyom.Display.create_renderer(storage_lease,4,4);
      storage_surface:=new Surface_Context;
      require(try_set_shm_cache_reservation(ctx.all,64,storage_surface.raster_reservation),
              "SHM reservation precedes allocation");
      require(allocate_disposal(ctx.compositor,ctx.shm,objects)=0,"Real owned SHM allocation");
      storage_surface.cache(0).initialized:=True;
      storage_surface.cache(0).w:=4;storage_surface.cache(0).h:=4;
      storage_surface.cache(0).fd:=objects.fd;storage_surface.cache(0).size:=objects.size;
      storage_surface.cache(0).addr:=objects.address;
      storage_surface.cache(0).pool:=objects.pool;
      storage_surface.cache(0).wl_buffer:=objects.buffer;
      storage_surface.cache(0).listener:=listener_create
        (objects.buffer,storage_surface.cache(0).busy'address,ctx.all'address,
         Interfaces.Unsigned_64(storage_handle));
      old_listener:=storage_surface.cache(0).listener;
      require(old_listener/=System.Null_Address,"Actual SHM buffer listener");
      Guiyom.Display.set_native_handle(storage_lease,objects.surface);
      Guiyom.Display.set_device_context(storage_lease,
        Surface_Conversions.To_Address(storage_surface));
      if selected=Deferred then
        ctx.invalidate_handle(storage_handle);
        ctx.confirm_destruction(storage_handle,Guiyom.Window_Control.Control_Revision'Last);
        require(ctx.deferred_resources.count=1 and then
          ctx.deferred_resources.items(1)=storage_resource,"Exact deferred owner with original lease");
      end if;
    end if;
    if selected/=Lost then
      require(wire_barrier(fixture,ctx.display,before_wire)=0,"Callback-free server FIFO watermark");
      -- Local-only proxy IDs are deliberately not introduced to the server.
      -- No client protocol request (including sync) may follow their creation.
      if selected/=Held then
        require(optional_proxies(ctx.registry,ctx.input_state,window_surface.surface_data,
          ctx.clipboard_state,ctx.cursor_shape_manager,ctx.data_device_manager,optional_count)=0,
          "Qualified optional valid-local-proxy construction");
      end if;
    else
      require(wire_snapshot(fixture,before_wire)=0,"Loss wire watermark");
    end if;
    arm_observer;
    ctx.shutdown_backend;
    observe;
    require(expected>=8 and then consumed=expected and then disconnects=1 and then failures=0,
            "Actual production symbols locally destroy each expected proxy before disconnect");
    require(ctx.display=System.Null_Address and then window_lease.res.renderer/=null and then
      window_surface.surface_data/=System.Null_Address,"Proxy-only phase preserves role/Renderer storage");
    if selected not in Lost | Held then
      require(storage_resource.renderer/=null and then
        storage_resource.device_context=Surface_Conversions.To_Address(storage_surface) and then
        storage_surface.cache(0).wl_buffer=System.Null_Address and then
        storage_surface.cache(0).pool=System.Null_Address and then
        storage_surface.cache(0).listener=old_listener and then
        fd_alive(objects.fd)=1 and then mapping_alive(objects.address,objects.size)=1 and then
        Guiyom.Raster_Allocation.reserved_bytes(storage_surface.raster_reservation)=64,
        "Retained original lease owns exact Renderer/listener/mmap/fd/reservation after proxy retirement");
      Guiyom.Display.release(storage_lease);
    end if;
    Guiyom.Display.release(window_lease);
    Guiyom.Widget.Window.destroy(window);
    Guiyom.Session.finalize(session);
    observe;
    require(consumed=expected and then disconnects=1 and then failures=0,
            "Ordinary common teardown cannot destroy consumed proxies again");
    for attempt in 1 .. 1000 loop
      require(wire_snapshot(fixture,after_wire)=0,"Observe server disconnect completion");
      exit when after_wire.client_alive=0;
      delay 0.001;
    end loop;
    require(after_wire.client_alive=0 and then after_wire.requests=before_wire.requests,
            "Zero observed cleanup wire requests through actual server disconnect");
    if selected not in Lost | Held then
      require(fd_alive(objects.fd)=0 and then mapping_alive(objects.address,objects.size)=0,
              "Ordinary local storage reclamation follows original lease release");
    end if;
    require(observer_end(observer)=0,"Release inactive test observation");
    okay(Guiyom.Runtime.shutdown(runtime),"shutdown Runtime");
      okay(Guiyom.Runtime.finalize(runtime),"finalize Runtime");okay(destroy_provider(owner),"destroy Provider");
    okay(PF.finalize(profile),"finalize Profile");fixture_close(fixture);
    Ada.Text_IO.Put_Line("PASS owned-proxy case " & Case_Kind'Image(selected) &
                        Interfaces.C.unsigned'Image(optional_count));
  end run_case;

  procedure run_surface_case (fault : Interfaces.C.int; refuse_cleanup : Boolean := False) is
    use type Interfaces.Unsigned_32;
    type Surface_Entry is record
      id, kind, created, destroy_requests, gone, commits,
      destroy_order, gone_after_disconnect : Interfaces.Unsigned_32;
    end record with Convention => C;
    type Entries is array (Natural range 0 .. 31) of Surface_Entry with Convention => C;
    type Ledger is record
      signature, payload_bytes : Interfaces.Unsigned_32;
      alive, failed, count, sequence : Interfaces.Unsigned_32;
      items : Entries;
    end record with Convention => C;
    function read_ledger (fixture : System.Address; result : out Ledger)
      return Interfaces.C.int with Import, Convention => C,
      External_Name => "guiyom_wayland_owned_surface_ledger";
    function phase (state : System.Address) return Interfaces.C.int
      with Import, Convention => C,
      External_Name => "guiyom_wayland_surface_state_phase_for_test";
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    owner : Provider_Owner;
    profile : PF.Context;
    fixture : System.Address := System.Null_Address;
    fd : Interfaces.C.int;
    ctx : Context_Access;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    snapshot : Guiyom.Snapshot.Window_Snapshot;
    lease : Guiyom.Display.Resource_Lease;
    surface : Surface_Conversions.Object_Pointer;
    native, state : System.Address;
    before, after : Ledger;
    wire : Wire_Observation;
    stats_now : Stats;
    procedure check_framing (value : Ledger; surfaces : Interfaces.C.int) is
    begin
      require(value.signature=16#53555246# and then
        value.payload_bytes=Interfaces.Unsigned_32(Ledger'Size/System.Storage_Unit),
        "Exact typed surface ledger reply discriminator and size");
      require(fixture_command(fixture,Character'Pos('S'),stats_now)=0 and then
        stats_now.surface_live=surfaces and then stats_now.buffer_live=0,
        "Interleaved legacy S preserves its exact host_stats reply");
      require(wire_snapshot(fixture,wire)=0 and then wire.client_alive=1 and then
        wire.last_callback_id=Interfaces.Unsigned_64(ctx.surface_watermark_for_test),
        "Interleaved G/S/W responses preserve exact control framing");
    end check_framing;
    addresses : aliased Address_Array(0 .. 31);
    ids : array (Natural range 0 .. 5) of Interfaces.Unsigned_32 := [others=>0];
    child_count : Interfaces.C.int;
    expected : constant Natural :=
      (if fault=22 or else fault<=4 then 1 elsif fault=5 then 2 elsif fault<=9 then 3
       elsif fault<=12 then 4 elsif fault<=15 then 5 else 6);
    status : Clair.Status.Code;
    procedure await_pause (stage : Interfaces.C.int) is
    begin
      for attempt in 1 .. 3_000 loop
        exit when ctx.surface_observed_for_test=stage;
        delay 0.001;
      end loop;
      require(ctx.surface_observed_for_test=stage,"Actual construction pause deadline");
      for attempt in 1 .. 1_000 loop
        require(wire_snapshot(fixture,wire)=0,"Out-of-band executor watermark");
        exit when wire.last_callback_id=Interfaces.Unsigned_64(ctx.surface_watermark_for_test);
        delay 0.001;
      end loop;
      require(wire.client_alive=1 and then
        wire.last_callback_id=Interfaces.Unsigned_64(ctx.surface_watermark_for_test),
        "Executor sync reached server while connection live (not callback-return proof)");
    end await_pause;
  begin
    require(not Ada.Environment_Variables.Exists("WAYLAND_SOCKET"),"Fresh surface probe socket");
    fixture:=fixture_open(2,fd);
    require(fixture/=System.Null_Address and then fd>=0,"Real optional-protocol peer");
    okay(create_provider(owner));okay(PF.initialize(profile));
    okay(Guiyom.Runtime.initialize(runtime,get_provider(owner),PF.get_profile(profile)));
    Ada.Environment_Variables.Set("WAYLAND_SOCKET",
      Ada.Strings.Fixed.Trim(Interfaces.C.int'Image(fd),Ada.Strings.Both));
    Guiyom.Session.initialize(session,runtime);
    Ada.Environment_Variables.Clear("WAYLAND_SOCKET");
    ctx:=Context_Access(Guiyom.Session.Widget_Bridge.get_display(session));
    require(ctx.backend_task/=null and then ctx.viewporter/=System.Null_Address and then
      ctx.fractional_scale_manager/=System.Null_Address and then
      ctx.decoration_manager/=System.Null_Address,"Actual owned optional globals");
    ctx.surface_fault_for_test:=fault;
    ctx.surface_pause_for_test:=True;
    ctx.surface_cleanup_refused_for_test:=refuse_cleanup;
    window:=Guiyom.Widget.Window.create(session'unchecked_access,(64,64),"Surface rollback");
    WT.capture_recovery_snapshot_for_test(window,snapshot);
    ctx.acquire_resource_lease(snapshot.handle,lease);
    require(Guiyom.Display.is_valid(lease),"Exact logical Resource before command publication");
    ST.publish_control_commands_for_test(session);
    await_pause(1);
    surface:=Surface_Conversions.To_Pointer(lease.res.device_context);
    native:=lease.res.native_handle;
    require(surface/=null and then native/=System.Null_Address and then lease.res.renderer/=null,
      "Native/Surface/Renderer ownership durable before rollback");
    state:=surface.surface_data;
    require(ctx.surface_refusals_for_test,"Executor rejects repeated/out-of-order stages before effects");
    require((state=System.Null_Address)=(fault=1),"Inert allocation acquisition is exact");
    require(surface.mapping_state=Surface_Unmapped and then not surface.content_mapped and then
      not WT.is_realized(window),"Partial setup never publishes usable realization");
    if fault/=1 then
      require(phase(state)=(if fault=22 then 0 elsif fault<=8 then 1 elsif fault<=18 then 3
        elsif fault=19 then 4 else 5),"Exact single-use construction phase");
    end if;
    ids(0):=slot_proxy_id(native);
    child_count:=child_addresses(System.Null_Address,state,System.Null_Address,addresses'Address,32);
    require(child_count=Interfaces.C.int(expected-1),"Exact durably retained native child count");
    for i in 1 .. expected-1 loop ids(i):=slot_proxy_id(addresses(Interfaces.C.unsigned(i-1)));end loop;
    require(read_ledger(fixture,before)=0 and then before.alive=1 and then before.failed=0
      and then before.count=Interfaces.Unsigned_32(expected),"Exact server acquisition ledger");
    check_framing(before,1);
    for i in 0 .. expected-1 loop
      require(before.items(i).kind=Interfaces.Unsigned_32(i+1) and then
        before.items(i).created=1 and then before.items(i).gone=0 and then
        before.items(i).destroy_requests=0,"Real child acquired with no early cleanup");
      declare matched : Boolean := False;begin
        for id of ids loop matched:=matched or else id=before.items(i).id;end loop;
        require(matched,"Server exact ID belongs to durable production owner");
      end;
      require(before.items(i).commits=(if i=0 and then fault in 20 .. 21 then 1 else 0),
        "Stage-specific initial commit count after executor FIFO watermark");
    end loop;
    ctx.surface_release_for_test:=1;
    await_pause(2);
    require(read_ledger(fixture,after)=0 and then after.alive=1 and then after.failed=0 and then
      after.count=before.count,"Live rollback ledger after exact second watermark");
    check_framing(after,(if refuse_cleanup then 1 else 0));
    for i in 0 .. expected-1 loop
      require(after.items(i).id=before.items(i).id and then
        after.items(i).commits=before.items(i).commits and then
        after.items(i).destroy_requests=(if refuse_cleanup then 0 else 1) and then
        after.items(i).gone=(if refuse_cleanup then 0 else 1) and then
        after.items(i).gone_after_disconnect=0,"Exact live destructor once, never disconnect evidence");
      if not refuse_cleanup and then i>0 then
        require(after.items(i).destroy_order<after.items(0).destroy_order,
          "Every native child retired before its surface");
      end if;
    end loop;
    if not refuse_cleanup and then expected=6 then
      require(after.items(5).destroy_order<after.items(4).destroy_order and then
        after.items(4).destroy_order<after.items(3).destroy_order,"Decoration/toplevel/xdg order");
    end if;
    if refuse_cleanup then
      require(lease.res.native_handle=native and then
        lease.res.device_context=Surface_Conversions.To_Address(surface) and then
        surface.surface_data=state and then lease.res.renderer/=null,
        "Preeffect cleanup refusal retains exact owners and original failure");
    else
      require(lease.res.native_handle=System.Null_Address and then
        lease.res.device_context=System.Null_Address and then lease.res.renderer=null,
        "Successful rollback consumes owners before native failure publication");
    end if;
    require(not WT.is_realized(window),"Failed construction never realized");
    ctx.surface_release_for_test:=2;
    for attempt in 1 .. 3_000 loop
      exit when Boolean(ctx.shutdown_requested);
      delay 0.001;
    end loop;
    require(Boolean(ctx.shutdown_requested),"Actual command failure closes native admission");
    require(ctx.get_terminal_failure.valid and then ctx.get_terminal_failure.code =
      Integer((if fault=1 then Clair.Status.OUT_OF_MEMORY
               else Clair.Status.from_errno(Clair.Errno.EIO))),
      "Original allocation/external construction category remains causal");
    ctx.backend_task.stop(status);okay(status,"failed construction task stop");
    for attempt in 1 .. 3_000 loop exit when ctx.backend_task'terminated;delay 0.001;end loop;
    require(ctx.backend_task'terminated and then ctx.backend_callbacks_quiescent,
      "Actual task/source return before final ownership cleanup");
    ctx.shutdown_backend;
    Guiyom.Display.release(lease);
    Guiyom.Widget.Window.destroy(window);
    Guiyom.Session.finalize(session);
    okay(Guiyom.Runtime.shutdown(runtime));okay(Guiyom.Runtime.finalize(runtime));
    okay(destroy_provider(owner));okay(PF.finalize(profile));
    fixture_close(fixture);
    Ada.Text_IO.Put_Line("PASS owned-surface stage" & fault'Image & " retained " & refuse_cleanup'Image);
  end run_surface_case;

  procedure run_completion_delivery_failure is
    use type Guiyom.Events.Event_Type;
    use type Guiyom.Display_Channels.Bundle_Access;
    function c_dup (fd : Interfaces.C.int) return Interfaces.C.int
      with Import, Convention => C, External_Name => "dup";
    function c_dup2 (source, target : Interfaces.C.int) return Interfaces.C.int
      with Import, Convention => C, External_Name => "dup2";
    function c_open (path : System.Address; flags : Interfaces.C.int)
      return Interfaces.C.int
      with Import, Convention => C, External_Name => "open";
    function c_close (fd : Interfaces.C.int) return Interfaces.C.int
      with Import, Convention => C, External_Name => "close";
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    owner : Provider_Owner;
    profile : PF.Context;
    fixture : System.Address := System.Null_Address;
    fd : Interfaces.C.int;
    endpoint, backup, readonly_fd : Interfaces.C.int := -1;
    null_path : aliased Interfaces.C.char_array := Interfaces.C.To_C("/dev/null");
    ctx : Context_Access;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    snapshot : Guiyom.Snapshot.Window_Snapshot;
    lease : Guiyom.Display.Resource_Lease;
    surface : Surface_Conversions.Object_Pointer;
    event : Guiyom.Events.Event;
    found : Boolean := False;
    status : Clair.Status.Code;
    wire : Wire_Observation;
    stats_now : Stats;
    failure : Guiyom.Display.Terminal_Failure_Snapshot;
  begin
    require(not Ada.Environment_Variables.Exists("WAYLAND_SOCKET"),
            "Fresh completion-fault socket");
    fixture := fixture_open(2, fd);
    require(fixture /= System.Null_Address and then fd >= 0,
            "Actual optional-protocol peer for completion fault");
    okay(create_provider(owner)); okay(PF.initialize(profile));
    okay(Guiyom.Runtime.initialize(runtime, get_provider(owner), PF.get_profile(profile)));
    Ada.Environment_Variables.Set("WAYLAND_SOCKET",
      Ada.Strings.Fixed.Trim(Interfaces.C.int'Image(fd), Ada.Strings.Both));
    Guiyom.Session.initialize(session, runtime);
    Ada.Environment_Variables.Clear("WAYLAND_SOCKET");
    ctx := Context_Access(Guiyom.Session.Widget_Bridge.get_display(session));
    require(ctx.backend_task /= null and then ctx.channels /= null and then
      ctx.channels.event_queue /= null, "Actual sole executor and owning Session queue");

    -- Hold the existing native callback BEFORE any Window publication. The
    -- test is the sole Session driver, never pumps visual/event delivery, and
    -- performs no lifecycle/recovery concurrently. Rendering has no work.
    Guiyom.Display.Wayland.Tester.hold_next_command_callback_for_test(ctx.all);
    for attempt in 1 .. 3000 loop
      exit when ctx.command_callback_held_for_test; delay 0.001;
    end loop;
    require(ctx.command_callback_held_for_test, "Exact native callback held before creation");
    for attempt in 1 .. 4096 loop
      okay(Guiyom.Events.Queue.dequeue(ctx.channels.event_queue.all, event, found));
      exit when not found;
    end loop;
    require(not found, "Startup queue drained with producer callback quiesced");
    window := Guiyom.Widget.Window.create(session'unchecked_access, (64,64),
                                           "Owned native completion delivery failure");
    WT.capture_recovery_snapshot_for_test(window, snapshot);
    ctx.acquire_resource_lease(snapshot.handle, lease);
    require(Guiyom.Display.is_valid(lease), "Original physical owner held before publication");
    ST.publish_control_commands_for_test(session);

    -- Preserve the original open-file description. Only the event queue's
    -- endpoint is replaced; native control/shutdown wakeups stay untouched.
    endpoint := Interfaces.C.int(Guiyom.Events.Queue.get_event_fd(ctx.channels.event_queue.all));
    require(endpoint >= 0, "Actual Session queue endpoint");
    backup := c_dup(endpoint); require(backup >= 0, "Retain original eventfd");
    readonly_fd := c_open(null_path'Address, 0);
    require(readonly_fd >= 0, "Own O_RDONLY fault endpoint");
    require(c_dup2(readonly_fd, endpoint) = endpoint, "Install actual write EBADF");
    Guiyom.Display.Wayland.Tester.release_command_callback_for_test(ctx.all);
    for attempt in 1 .. 3000 loop
      exit when Boolean(ctx.shutdown_requested); delay 0.001;
    end loop;
    require(Boolean(ctx.shutdown_requested), "Hard completion delivery error closes native admission");
    -- No Session pumping: the exact original Context cannot be replaced.
    ctx.backend_task.stop(status); okay(status, "completion fault task stop");
    for attempt in 1 .. 3000 loop
      exit when ctx.backend_task'terminated; delay 0.001;
    end loop;
    require(ctx.backend_task'terminated and then ctx.backend_callbacks_quiescent,
            "Exact source return before endpoint restoration and owner inspection");
    require(c_dup2(backup, endpoint) = endpoint, "Restore original queue endpoint");
    require(c_close(backup) = 0, "Release retained endpoint duplicate"); backup := -1;
    require(c_close(readonly_fd) = 0, "Release read-only fault endpoint"); readonly_fd := -1;

    failure := ctx.get_terminal_failure;
    require(failure.valid and then failure.code = Integer(Clair.Status.from_errno(Clair.Errno.EIO)),
            "Original external completion notification failure remains causal");
    require(Guiyom.Display.creation_state(lease) = Guiyom.Display.Creation_Completed and then
      lease.res.native_handle /= System.Null_Address and then
      lease.res.device_context /= System.Null_Address and then lease.res.renderer /= null,
      "Completed native/Surface/Renderer owners survive hard delivery exception");
    surface := Surface_Conversions.To_Pointer(lease.res.device_context);
    require(surface /= null and then surface.surface_data /= System.Null_Address and then
      surface.mapping_state = Surface_Configure_Pending,
      "Actual completed xdg construction survives; no precompletion rollback");
    require(lease.res.has_pending_realize and then
      lease.res.pending_realize.kind = Guiyom.Events.Window_Realized and then
      lease.res.pending_realize.window_id = snapshot.handle and then
      lease.res.pending_realize.realized.attempt = lease.res.creation_attempt and then
      lease.res.pending_realize.realized.source_generation = ctx.anchor_source_generation,
      "Exact committed realization remains durable, not silently erased or retried");
    require(not WT.is_realized(window), "Failed transfer never falsely realizes logical Window");
    -- Existing callback-free fixture barrier is used only AFTER source return.
    require(wire_barrier(fixture, ctx.display, wire) = 0 and then wire.client_alive = 1,
            "Actual construction reached live native peer before teardown");
    require(fixture_command(fixture, Character'Pos('S'), stats_now) = 0 and then
      stats_now.surface_live = 1, "Native surface not rolled back after committed completion");
    ctx.shutdown_backend;
    require(ctx.display = System.Null_Address and then lease.res.renderer /= null and then
      surface.surface_data /= System.Null_Address,
      "Existing proxy teardown preserves held physical storage until lease release");
    Guiyom.Display.release(lease);
    Guiyom.Widget.Window.destroy(window);
    Guiyom.Session.finalize(session);
    okay(Guiyom.Runtime.shutdown(runtime)); okay(Guiyom.Runtime.finalize(runtime));
    okay(destroy_provider(owner)); okay(PF.finalize(profile)); fixture_close(fixture);
    Ada.Text_IO.Put_Line("PASS owned-surface completion-notification-failure");
  exception
    when primary : others =>
      -- Isolated fail-stop native fixture, matching require above. Do not try
      -- lifecycle cleanup if executor return or endpoint restoration is unknown.
      -- OS process exit releases fault descriptors without risking stale-fd close
      -- or implicit retry; retain the original exception in the probe receipt.
      Ada.Text_IO.Put_Line("FAIL owned completion probe unexpected: " &
                           Ada.Exceptions.Exception_Information(primary));
      Ada.Text_IO.Flush;
      GNAT.OS_Lib.OS_Exit(1);
  end run_completion_delivery_failure;

  procedure run_internal_command_failure is
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    owner : Provider_Owner;
    profile : PF.Context;
    fixture : System.Address := System.Null_Address;
    fd : Interfaces.C.int;
    ctx : Context_Access;
    status : Clair.Status.Code;
    failure : Guiyom.Display.Terminal_Failure_Snapshot;
    stats_now : Stats;
    policy : constant Guiyom.Window_Creation_Policy :=
      (role => Guiyom.Non_Activating_Auxiliary_Window);
  begin
    require(not Ada.Environment_Variables.Exists("WAYLAND_SOCKET"),
            "Fresh internal command-failure socket");
    fixture := fixture_open(2, fd);
    require(fixture /= System.Null_Address and then fd >= 0,
            "Actual owned peer for internal command failure");
    okay(create_provider(owner)); okay(PF.initialize(profile));
    okay(Guiyom.Runtime.initialize(runtime, get_provider(owner), PF.get_profile(profile)));
    Ada.Environment_Variables.Set("WAYLAND_SOCKET",
      Ada.Strings.Fixed.Trim(Interfaces.C.int'Image(fd), Ada.Strings.Both));
    Guiyom.Session.initialize(session, runtime);
    Ada.Environment_Variables.Clear("WAYLAND_SOCKET");
    ctx := Context_Access(Guiyom.Session.Widget_Bridge.get_display(session));
    require(ctx.backend_task /= null and then
      not Guiyom.Display.supports_creation_policy(ctx.get_native_window_capabilities, policy),
      "Actual owned executor rejects unsupported auxiliary policy");
    -- Deliberately violate the command producer's capability obligation through
    -- its existing internal ingress. No application API changes, no synthetic
    -- callback execution: actual Command_Execution rejects policy before handle
    -- admission and the actual native command owner classifies Program_Error.
    Guiyom.Session.Widget_Bridge.append_command(session,
      new Guiyom.Display_Commands.Command'
        (kind => Guiyom.Display_Commands.Create_Window,
         create_window =>
           (handle => Guiyom.NULL_WINDOW_HANDLE,
            initial_client_size => (64,64),
            title => Ada.Strings.Unbounded.To_Unbounded_String("Invalid admitted policy"),
            policy => policy)));
    ST.publish_control_commands_for_test(session);
    for attempt in 1 .. 3000 loop
      exit when Boolean(ctx.shutdown_requested); delay 0.001;
    end loop;
    require(Boolean(ctx.shutdown_requested), "Actual internal command error closes native admission");
    ctx.backend_task.stop(status); okay(status, "internal error task stop");
    for attempt in 1 .. 3000 loop
      exit when ctx.backend_task'terminated; delay 0.001;
    end loop;
    require(ctx.backend_task'terminated and then ctx.backend_callbacks_quiescent,
            "Internal failure source returns before cleanup");
    failure := ctx.get_terminal_failure;
    require(failure.valid and then failure.code = Integer(Clair.Status.INTERNAL_ERROR),
            "Internal contract violation remains internal, never external or OOM");
    require(fixture_command(fixture, Character'Pos('S'), stats_now) = 0,
            "Observe peer after internal command failure");
    require(stats_now.surface_live = 0,
            "Rejected malformed command never acquires native surface");
    ctx.shutdown_backend;
    Guiyom.Session.finalize(session);
    okay(Guiyom.Runtime.shutdown(runtime)); okay(Guiyom.Runtime.finalize(runtime));
    okay(destroy_provider(owner)); okay(PF.finalize(profile)); fixture_close(fixture);
    Ada.Text_IO.Put_Line("PASS owned-surface internal-command-failure");
  exception
    when primary : others =>
      Ada.Text_IO.Put_Line("FAIL owned internal command probe unexpected: " &
                           Ada.Exceptions.Exception_Information(primary));
      Ada.Text_IO.Flush;
      GNAT.OS_Lib.OS_Exit(1);
  end run_internal_command_failure;

  procedure run_surfaces (iterations : Positive := 1) is
    baseline, final_count : Interfaces.C.int := -1;
  begin
    require(iterations<=10000,"Bounded surface repetition");
    for iteration in 1 .. iterations loop
      run_completion_delivery_failure;
      run_internal_command_failure;
      for fault in Interfaces.C.int range 1 .. 22 loop run_surface_case(fault);end loop;
      run_surface_case(20,True);
      run_case(Held_Frames,real_optional=>True);
      Ada.Text_IO.Put_Line("PASS owned-surface optional-renderer");
      Ada.Text_IO.Put_Line("PASS owned-surface regular");
      if iteration=1 then baseline:=fd_count;require(baseline>=0,"Surface FD baseline");end if;
    end loop;
    final_count:=fd_count;
    require(final_count=baseline,"Surface repeated FD baseline");
    Ada.Text_IO.Put_Line("PASS owned-surface fd-baseline" & baseline'Image & final_count'Image);
    Ada.Text_IO.Put_Line("PASS owned-surface repeat" & iterations'Image);
  end run_surfaces;

  procedure run_regular (iterations : Positive := 1) is
    baseline, after_repeat : Interfaces.C.int := -1;
  begin
    require(iterations<=10000,"Bounded owned fixture repetition");
    require(mapping_probe=0,"Bounded multi-page mapping observer regression");
    Ada.Text_IO.Put_Line("PASS owned-proxy mapping-observer");
    for iteration in 1 .. iterations loop
      run_case(Normal,11);
      run_case(Deferred,3);
      run_case(Lost);
      run_case(Held);
      run_case(Refused,7);
      run_case(Session_Finalize);
      run_case(Held_Frames);
      run_case(Partial_Startup);
      Ada.Text_IO.Put_Line("PASS owned-proxy regular");
      if iterations>1 and then iteration=1 then
        baseline:=fd_count;
        require(baseline>=0,"Bounded warmed-up descriptor observation supported");
      end if;
    end loop;
    if iterations>1 then
      after_repeat:=fd_count;
      require(after_repeat=baseline,"Owned repeated descriptor baseline");
      Ada.Text_IO.Put_Line("PASS owned-proxy fd-baseline" &
        baseline'Image & after_repeat'Image);
      Ada.Text_IO.Put_Line("PASS owned-proxy repeat" & iterations'Image);
    end if;
  end run_regular;
  procedure run_unknown is
  begin
    run_case(Unknown_Task);
  end run_unknown;
end Guiyom.Display.Wayland.Owned_Tester;

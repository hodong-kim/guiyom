with Ada.Text_IO;
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Interfaces.C;
with GNAT.OS_Lib;
with System;
with Clair.Status;
with Guiyom.C.DRM_Callbacks;
pragma Elaborate_All (Guiyom.C.DRM_Callbacks);
with Guiyom.Session;
with Guiyom.Runtime;
with Guiyom.Default_Runtime;
with Guiyom.Diagnostics;
with Guiyom.Raster_Allocation;
with Guiyom.Display;
with Guiyom.Display.Wayland;
with Guiyom.Display_Factory;
with Guiyom.Display_Provider;
with Guiyom.Rendering_Profile;
procedure Native_Control_Storage is
  use type Interfaces.C.int;
  use type System.Address;
  use type Clair.Status.Code;
  use type Guiyom.Runtime.State;
  use type Guiyom.Runtime.Generation;
  use type Guiyom.Diagnostics.Epoch;
  use type Guiyom.Raster_Allocation.Budget_Epoch;
  use type Guiyom.Display_Provider.Provider_Access;
  use type Guiyom.Rendering_Profile.Profile_Access;
  type Kind is (Diagnostics_Setup, Runtime_Setup, Budget_Setup,
                Wayland_Setup, Session_Admission);
  type Session_Access is access Guiyom.Session.Context;
  type Runtime_Access is access Guiyom.Runtime.Context;
  type Diagnostics_Access is access Guiyom.Diagnostics.Context;
  type Budget_Access is access Guiyom.Raster_Allocation.Budget_Control;
  procedure Free_Session is new Ada.Unchecked_Deallocation
    (Guiyom.Session.Context, Session_Access);
  procedure Free_Runtime is new Ada.Unchecked_Deallocation
    (Guiyom.Runtime.Context, Runtime_Access);
  procedure Free_Diagnostics is new Ada.Unchecked_Deallocation
    (Guiyom.Diagnostics.Context, Diagnostics_Access);
  procedure Free_Budget is new Ada.Unchecked_Deallocation
    (Guiyom.Raster_Allocation.Budget_Control, Budget_Access);
  procedure Free_Display is new Ada.Unchecked_Deallocation
    (Guiyom.Display.Context'Class, Guiyom.Display_Factory.Instance_Access);
  function Begin_Probe(a,m:Interfaces.C.int) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"control_probe_begin";
  function Arm(a,m:Interfaces.C.int) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"control_probe_arm";
  function Default_Checkpoint return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"control_probe_default";
  function Baseline return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"control_probe_baseline";
  function Resume_Capture return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"control_probe_resume";
  function End_Probe(label:Interfaces.C.int) return Interfaces.C.int
    with Import,Convention=>C,External_Name=>"control_probe_end";
  procedure Check(okay:Boolean; message:String) is
  begin if not okay then raise Program_Error with message; end if; end Check;

  provider_owner : Guiyom.Default_Runtime.Owner;
  provider_runtime : Guiyom.Default_Runtime.Runtime_Access;
  invalid_runtime : aliased Guiyom.Runtime.Context;
  idle_waiter : aliased Guiyom.Raster_Allocation.Waiter;
  session : Session_Access;
  runtime : Runtime_Access;
  diagnostics : Diagnostics_Access;
  budget : Budget_Access;
  display : Guiyom.Display_Factory.Instance_Access;
  label : Interfaces.C.int := 0;

  procedure Create_Root(selected:Kind) is
  begin
    case selected is
      when Diagnostics_Setup => diagnostics:=new Guiyom.Diagnostics.Context;
      when Runtime_Setup => runtime:=new Guiyom.Runtime.Context;
      when Budget_Setup => budget:=new Guiyom.Raster_Allocation.Budget_Control;
      when Wayland_Setup => display:=new Guiyom.Display.Wayland.Context;
      when Session_Admission => session:=new Guiyom.Session.Context;
    end case;
  end Create_Root;
  function Root_Address(selected:Kind) return System.Address is
  begin
    case selected is
      when Diagnostics_Setup => return diagnostics.all'Address;
      when Runtime_Setup => return runtime.all'Address;
      when Budget_Setup => return budget.all'Address;
      when Wayland_Setup => return display.all'Address;
      when Session_Admission => return session.all'Address;
    end case;
  end Root_Address;
  procedure Check_Default(selected:Kind) is
    lease : Guiyom.Runtime.Session_Lease;
    view : Guiyom.Raster_Allocation.Budget_Snapshot;
  begin
    case selected is
      when Diagnostics_Setup =>
        Check(Guiyom.Diagnostics.capture(diagnostics.all).epoch_id=0,
              "Empty diagnostic snapshot");
        Guiyom.Diagnostics.record_maintenance_signal_failure
          (diagnostics.all,Clair.Status.OK);
      when Runtime_Setup =>
        Check(Guiyom.Runtime.get_state(runtime.all)=Guiyom.Runtime.Uninitialized
          and then Guiyom.Runtime.get_generation(runtime.all)=0
          and then Guiyom.Runtime.get_active_session_count(runtime.all)=0
          and then not Guiyom.Runtime.has_fault(runtime.all)
          and then Guiyom.Runtime.get_display_provider(runtime.all)=null
          and then Guiyom.Runtime.get_rendering_profile(runtime.all)=null,
          "Empty Runtime snapshot");
        Check(Guiyom.Runtime.initialize(runtime.all,null,null)=Clair.Status.INVALID_ARGUMENT
          and then Guiyom.Runtime.shutdown(runtime.all)=Clair.Status.INVALID_STATE
          and then Guiyom.Runtime.finalize(runtime.all)=Clair.Status.INVALID_STATE
          and then Guiyom.Runtime.acquire_session_lease(runtime.all,lease)=Clair.Status.INVALID_STATE
          and then Guiyom.Runtime.release_session_lease(runtime.all,lease)=Clair.Status.CONTRACT_VIOLATION,
          "Default Runtime rejection precedence");
      when Budget_Setup =>
        view:=Guiyom.Raster_Allocation.snapshot(budget.all);
        Check(not view.active and then view.epoch=0,"Empty Budget snapshot");
        Guiyom.Raster_Allocation.cancel_wait
          (budget.all'Unchecked_Access,idle_waiter);
        Guiyom.Raster_Allocation.abandon_wait
          (budget.all'Unchecked_Access,idle_waiter);
      when Wayland_Setup =>
        Check(not Guiyom.Display.get_terminal_failure(display.all).valid,
          "Empty terminal snapshot");
        Guiyom.Display.acknowledge_terminal_failure(display.all,0);
        Check(Guiyom.Display.Wayland.Context(display.all).display=System.Null_Address,
          "No native connection before publication");
      when Session_Admission =>
        Check(Guiyom.Session.is_closed(session.all) and then
          Guiyom.Session.get_diagnostics_snapshot(session.all).epoch_id=0,
          "Unadmitted Session default");
    end case;
  end Check_Default;
  procedure Acquire(selected:Kind; failed:out Boolean) is
    status : Clair.Status.Code;
  begin
    failed:=False;
    case selected is
      when Diagnostics_Setup =>
        Guiyom.Diagnostics.start_epoch(diagnostics.all);
      when Runtime_Setup =>
        status:=Guiyom.Runtime.initialize(runtime.all,
          Guiyom.Runtime.get_display_provider(provider_runtime.all),
          Guiyom.Runtime.get_rendering_profile(provider_runtime.all));
        Check(status=Clair.Status.OK or else status=Clair.Status.OUT_OF_MEMORY,
          "Original Runtime setup status");
        failed:=status=Clair.Status.OUT_OF_MEMORY;
      when Budget_Setup =>
        Guiyom.Raster_Allocation.activate(budget.all,4096);
      when Wayland_Setup =>
        Guiyom.Display.prepare_control_storage(display.all);
      when Session_Admission =>
        begin
          Guiyom.Session.initialize(session.all,invalid_runtime);
          raise Program_Error with "Invalid Runtime unexpectedly activated Session";
        exception
          when error : Program_Error =>
            Check(Ada.Exceptions.Exception_Message(error)=
              "Guiyom.Session: Runtime lease acquisition failed",
              "Only deliberate post-admission lease failure is accepted");
        end;
        Check(Guiyom.Session.is_closed(session.all) and then
          Guiyom.Session.get_diagnostics_snapshot(session.all).epoch_id=1,
          "Session admission reusable, not successful activation");
    end case;
  exception
    when Storage_Error =>
      if selected=Runtime_Setup then raise; end if;
      failed:=True;
  end Acquire;
  procedure Destroy_Root(selected:Kind) is
  begin
    case selected is
      when Diagnostics_Setup => Free_Diagnostics(diagnostics);
      when Runtime_Setup =>
        if Guiyom.Runtime.get_state(runtime.all)=Guiyom.Runtime.Ready then
          Check(Guiyom.Runtime.shutdown(runtime.all)=Clair.Status.OK,"Runtime shutdown");
          Check(Guiyom.Runtime.finalize(runtime.all)=Clair.Status.OK,"Runtime finalize");
        end if;
        Free_Runtime(runtime);
      when Budget_Setup =>
        if Guiyom.Raster_Allocation.snapshot(budget.all).active then
          Guiyom.Raster_Allocation.deactivate(budget.all);
        end if;
        Free_Budget(budget);
      when Wayland_Setup => Free_Display(display);
      when Session_Admission =>
        Check(Guiyom.Session.is_closed(session.all),"Session remains closed");
        Free_Session(session);
    end case;
  end Destroy_Root;
  procedure Run_Case(selected:Kind; fail_alloc,fail_mutex:Natural) is
    failed:Boolean;
    address:System.Address;
  begin
    Check(Begin_Probe(0,0)=0,"Begin fixed heap/native ledger");
    Create_Root(selected);
    address:=Root_Address(selected);
    Check(Arm(Interfaces.C.int(fail_alloc),Interfaces.C.int(fail_mutex))=0,
      "Arm only after complete root ownership");
    Check_Default(selected);
    Check(Default_Checkpoint=0,"Queries/status rejections allocated no storage");
    Acquire(selected,failed);
    Check(failed=(fail_alloc>0 or fail_mutex>0),"Exact one-shot acquisition failure");
    if failed then
      Check(Root_Address(selected)=address,"Same owned root after failure");
      Check_Default(selected);
      Check(Baseline=0,"Exact root address/size/native baseline restored");
      Check(Resume_Capture=0,"Resume only after exception handler exit");
      Acquire(selected,failed);
      Check(not failed and then Root_Address(selected)=address,"Same root retry");
    end if;
    Destroy_Root(selected);
    Check(End_Probe(label)=0,"Exact final heap/native zero");
    Ada.Text_IO.Put_Line("CONTROL_STORAGE_RESULT CASE" & label'Image &
      " KIND " & selected'Image & " FAULT " &
      (if fail_alloc>0 or fail_mutex>0 then "RECOVERED" else "NONE"));
    label:=label+1;
  end Run_Case;
  failed:Boolean;
begin
  Check(Guiyom.C.DRM_Callbacks.on_key'Address/=System.Null_Address,
    "Native callback semantic closure");
  Check(Guiyom.Default_Runtime.initialize(provider_owner)=Clair.Status.OK,
    "Shared profile/provider owner");
  provider_runtime:=Guiyom.Default_Runtime.get_runtime(provider_owner);
  for selected in Kind loop
    Create_Root(selected);Acquire(selected,failed);
    Check(not failed,"Warm exact constructor/acquisition path");
    Destroy_Root(selected);
  end loop;
  for selected in Kind loop
    Run_Case(selected,0,0);
    for point in 1..(if selected=Budget_Setup then 1
                    elsif selected=Wayland_Setup then 3 else 2) loop
      Run_Case(selected,point,0);
      Run_Case(selected,0,point);
    end loop;
  end loop;
  Check(label=25,"Exact bounded owned-root matrix");
  Check(Guiyom.Default_Runtime.finalize(provider_owner)=Clair.Status.OK,
    "Provider owner final cleanup");
  Ada.Text_IO.Put_Line("PASS native-control-storage cases 25");
exception
  when error:others =>
    Ada.Text_IO.Put_Line("FAIL native-control-storage " &
      Ada.Exceptions.Exception_Information(error));
    Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(87);
end Native_Control_Storage;

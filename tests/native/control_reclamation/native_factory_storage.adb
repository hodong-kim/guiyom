with Ada.Text_IO;
with Ada.Exceptions;
with Interfaces.C;
with GNAT.OS_Lib;
with System;
with Clair.Status;
with Guiyom.C.DRM_Callbacks;
pragma Elaborate_All (Guiyom.C.DRM_Callbacks);
with Guiyom.Display;
with Guiyom.Display.Wayland;
with Guiyom.Display_Factory;
with Guiyom.Display_Provider;
procedure Native_Factory_Storage is
  use type Interfaces.C.int;
  use type System.Address;
  use type Clair.Status.Code;
  use type Guiyom.Display_Factory.Instance_Access;
  use type Guiyom.Display_Factory.Release_Preparation_Outcome;
  use type Guiyom.Display_Factory.Storage_Release_Outcome;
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
  owner : Guiyom.Display.Wayland.Provider_Owner;
  provider : Guiyom.Display_Provider.Provider_Access;
  factory : Guiyom.Display_Factory.Factory_Access;
  instance : Guiyom.Display_Factory.Instance_Access;
  label : Interfaces.C.int := 0;
  procedure Release_Instance is
    diagnostics : Guiyom.Display.Release_Diagnostic_Snapshot;
    preparation : Guiyom.Display_Factory.Release_Preparation_Outcome;
    consumption : Guiyom.Display_Factory.Storage_Release_Outcome;
  begin
    Check(Guiyom.Display_Factory.prepare_instance_release
      (factory.all,instance,diagnostics,preparation)=Clair.Status.OK and then
      preparation=Guiyom.Display_Factory.Release_Prepared,"Exact prepared release");
    Check(Guiyom.Display_Factory.release_instance_storage
      (factory.all,instance,consumption)=Clair.Status.OK and then
      consumption=Guiyom.Display_Factory.Storage_Consumed and then instance=null,
      "Exact instance storage consumption");
  end Release_Instance;
  procedure Run_Case(a,m:Interfaces.C.int) is
    status : Clair.Status.Code;
  begin
    Check(Begin_Probe(0,0)=0 and then Arm(a,m)=0,"Arm empty factory baseline");
    Check(Default_Checkpoint=0,"Exact empty initial ledger");
    status:=Guiyom.Display_Factory.create_instance(factory.all,instance);
    if a/=0 or m/=0 then
      Check(status=Clair.Status.OUT_OF_MEMORY and then instance=null,
        "Factory failure preserves OOM and null unpublished instance");
      Check(Baseline=0,"Failed factory reclaimed exact root and controls");
      Check(Resume_Capture=0,"Resume after returned failure status");
      status:=Guiyom.Display_Factory.create_instance(factory.all,instance);
    end if;
    Check(status=Clair.Status.OK and then instance/=null,
      "Same provider creation reservation reusable");
    Check(Guiyom.Display.Wayland.Context(instance.all).display=System.Null_Address,
      "Factory creation never opened native connection");
    Release_Instance;
    Check(End_Probe(label)=0,"Exact factory final heap/native balance");
    Ada.Text_IO.Put_Line("FACTORY_STORAGE_RESULT CASE" & label'Image &
      " FAULT " & (if a/=0 or m/=0 then "RECOVERED" else "NONE"));
    label:=label+1;
  end Run_Case;
begin
  Check(Guiyom.C.DRM_Callbacks.on_key'Address/=System.Null_Address,"Callback closure");
  Check(Guiyom.Display.Wayland.create_provider(owner)=Clair.Status.OK,"Provider owner");
  provider:=Guiyom.Display.Wayland.get_provider(owner);
  Check(Guiyom.Display_Provider.acquire(provider.all)=Clair.Status.OK,"Provider acquire");
  factory:=Guiyom.Display_Factory.from_provider(provider);
  Check(Guiyom.Display_Factory.create_instance(factory.all,instance)=Clair.Status.OK,
    "Warm factory allocation collection");
  Release_Instance;
  Run_Case(0,0);
  for point in 2..4 loop
    Run_Case(Interfaces.C.int(point),0);
    Run_Case(0,Interfaces.C.int(point));
  end loop;
  Check(label=7,"Exact factory fault matrix");
  Check(Guiyom.Display_Provider.release(provider.all)=Clair.Status.OK,"Provider release");
  Check(Guiyom.Display.Wayland.destroy_provider(owner)=Clair.Status.OK,"Provider destroy");
  Ada.Text_IO.Put_Line("PASS factory-control-storage cases 7");
exception
  when error:others =>
    Ada.Text_IO.Put_Line("FAIL factory-control-storage " &
      Ada.Exceptions.Exception_Information(error));
    Ada.Text_IO.Flush;GNAT.OS_Lib.OS_Exit(87);
end Native_Factory_Storage;

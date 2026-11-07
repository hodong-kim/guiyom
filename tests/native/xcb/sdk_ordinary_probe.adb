-- Public SDK fixture callbacks carry explicit owner state, never trampolines.
with Ada.Real_Time;
with Ada.Text_IO;
with Guiyom;
with Guiyom.Actions;
with Guiyom.Default_Runtime;
with Guiyom.Menus;
with Guiyom.Runtime;
with Guiyom.Session;
with Guiyom.Widget.Menu_View;
with Guiyom.Widget.Window;
with Interfaces.C;
with System;
with System.Address_To_Access_Conversions;
package body SDK_Ordinary_Probe is
  use type Ada.Real_Time.Time;
  use type Guiyom.Runtime.Status_Code;
  use type Guiyom.Session.Descriptor;
  use type Guiyom.Session.Dispatcher_Callback;
  use type Interfaces.C.int;
  use type System.Address;
  type Owner_State is limited record
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    count, destroyed : Natural := 0;
    hidden_before_action : Boolean := False;
    fd : Guiyom.Session.Descriptor := Guiyom.Session.INVALID_DESCRIPTOR;
    events : Integer := 0;
    cookie : System.Address := System.Null_Address;
    handler : Guiyom.Session.Dispatcher_Callback := null;
  end record;
  package States is new System.Address_To_Access_Conversions(Owner_State);
  function poll (fd : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "guiyom_sdk_poll";
  procedure require (condition : Boolean; message : String) is
  begin
    if not condition then raise Program_Error with message; end if;
  end;
  procedure say (message : String) is
  begin Ada.Text_IO.Put_Line(message); Ada.Text_IO.Flush; end;
  procedure activated (data : System.Address) is
    state : constant States.Object_Pointer := States.To_Pointer(data);
  begin
    state.count:=state.count+1;
    state.hidden_before_action:=not state.window.is_visible;
  end;
  procedure released (data : System.Address) is
    state : constant States.Object_Pointer := States.To_Pointer(data);
  begin state.destroyed:=state.destroyed+1; end;
  procedure add_watch
    (registration : System.Address; new_fd : Guiyom.Session.Descriptor;
     new_events : Integer; data : System.Address;
     dispatch : Guiyom.Session.Dispatcher_Callback) with Convention => C;
  procedure add_watch
    (registration : System.Address; new_fd : Guiyom.Session.Descriptor;
     new_events : Integer; data : System.Address;
     dispatch : Guiyom.Session.Dispatcher_Callback)
  is
    state : constant States.Object_Pointer := States.To_Pointer(registration);
  begin
    require(state.handler=null and then dispatch/=null and then
      new_fd/=Guiyom.Session.INVALID_DESCRIPTOR and then new_events/=0 and then
      data/=System.Null_Address, "Exact one-watch public Session registration");
    state.fd:=new_fd; state.events:=new_events; state.cookie:=data; state.handler:=dispatch;
  end;
  procedure run (selecting : Boolean) is
    owner : Guiyom.Default_Runtime.Owner;
    session : aliased Guiyom.Session.Context;
    state : aliased Owner_State;
    window : Guiyom.Widget.Window.Handle renames state.window;
    count : Natural renames state.count;
    destroyed : Natural renames state.destroyed;
    hidden_before_action : Boolean renames state.hidden_before_action;
    fd : Guiyom.Session.Descriptor renames state.fd;
    events : Integer renames state.events;
    cookie : System.Address renames state.cookie;
    handler : Guiyom.Session.Dispatcher_Callback renames state.handler;
    model : Guiyom.Menus.Menu_Model_Access := null;
    action : Guiyom.Actions.Action_Access := null;
    function pump return Boolean is
      ready : constant Interfaces.C.int := poll(Interfaces.C.int(fd));
    begin
      require(handler/=null and then ready in 0..3, "Host readiness");
      if ready mod 2=1 then handler(fd,events,cookie); end if;
      return ready/2=1;
    end;
    procedure command (expected : String) is
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.Seconds(15);
    begin
      loop
        if pump then
          require(Ada.Text_IO.Get_Line=expected, "Unexpected supervisor command");
          return;
        end if;
        require(Ada.Real_Time.Clock<deadline, "Supervisor command deadline");
      end loop;
    end;
    procedure await_terminal is
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
    begin
      while window.is_visible or else (selecting and then count=0) loop
        require(not pump, "Early supervisor command during terminal observation");
        require(Ada.Real_Time.Clock<deadline, "Public menu terminal deadline");
      end loop;
      require(count=(if selecting then 1 else 0), "Exact public selection count");
      require(not selecting or else hidden_before_action, "Action must follow Hide");
    end;
  begin
    require(Guiyom.Default_Runtime.initialize(owner)=Guiyom.Runtime.OK, "Runtime initialize");
    Guiyom.Session.initialize(session,Guiyom.Default_Runtime.get_runtime(owner).all);
    Guiyom.Session.register_event_sources(session,state'Address,add_watch'Access);
    model:=Guiyom.Menus.create;
    action:=Guiyom.Actions.create("sdk-one",activated'Access,user_data=>state'Address,
      destroy_cb=>released'Access);
    Guiyom.Menus.append_item(model.all,"SDK ordinary item",action); action:=null;
    window:=Guiyom.Widget.Menu_View.create_measured_window
      (session'Unchecked_Access,model,(260,120),title=>"Guiyom SDK ordinary probe",
       policy=>(role=>Guiyom.Ordinary_Menu_Window));
    Guiyom.Menus.destroy(model);
    require(window.request_position(180,160), "Public X11 placement");
    say("BOOT"); command("SHOW"); window.set_visible(True); say("READY");
    if selecting then
      command("ARM");
      require(Guiyom.Widget.Menu_View.navigate(window,Guiyom.Widget.Menu_View.First_Item),
        "Public first-item navigation");
      say("ARMED"); command("CHECK_SELECT"); await_terminal; say("SELECTED");
    else
      command("CHECK_CANCEL"); await_terminal; say("CANCELLED");
    end if;
    command("DESTROY"); window.destroy;
    require(window.is_null,"Public Window terminal owner"); say("DESTROY_REQUESTED");
    -- Continue the same host pump while the observer verifies real DestroyNotify
    -- and complete native grab retirement, including a held outside release.
    command("QUIT");
    handler:=null; fd:=Guiyom.Session.INVALID_DESCRIPTOR; cookie:=System.Null_Address;
    -- Single-threaded host: removing the sole poll entry also quiesces dispatch.
    Guiyom.Session.finalize(session);
    require(Guiyom.Session.is_closed(session), "Session closed");
    require(Guiyom.Default_Runtime.finalize(owner)=Guiyom.Runtime.OK and then
      Guiyom.Default_Runtime.is_empty(owner), "Runtime settled");
    require(destroyed=1 and then count=(if selecting then 1 else 0),
      "Exactly one Action owner destruction and terminal outcome");
  end run;
end SDK_Ordinary_Probe;

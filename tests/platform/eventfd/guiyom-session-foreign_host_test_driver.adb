-- Test-only foreign host integration; no Clair.Event_Loop dependency.
with System;
with Clair.IO;
package body Guiyom.Session.Foreign_Host_Test_Driver is
  -- Intentionally imports no Clair.Event_Loop package. The host provides a
  -- plain descriptor callback and owns its processing opportunity.
  procedure foreign_host_add_watch
    (registration_context : System.Address;
     fd      : Clair.IO.Descriptor;
     events  : Integer;
     data    : System.Address;
     handler : Guiyom.Session.Dispatcher_Callback)
  with Convention => C;

  procedure foreign_host_add_watch
    (registration_context : System.Address;
     fd      : Clair.IO.Descriptor;
     events  : Integer;
     data    : System.Address;
     handler : Guiyom.Session.Dispatcher_Callback)
  is
    pragma Unreferenced (registration_context);
    use type Clair.IO.Descriptor;
    use type System.Address;
  begin
    if fd = Clair.IO.INVALID_DESCRIPTOR or else events = 0 or else
       data = System.Null_Address or else handler = null
    then
      raise Program_Error with "Foreign host received invalid Session watch";
    end if;
    -- One serialized host-owned opportunity, without a Clair loop.
    handler (fd, events, data);
  end foreign_host_add_watch;

  procedure dispatch (self : in out Guiyom.Session.Context) is
  begin
    register_event_sources (self, System.Null_Address, foreign_host_add_watch'Access);
  end dispatch;
end Guiyom.Session.Foreign_Host_Test_Driver;

-- Test-only foreign host integration; no Clair.Event_Loop dependency.
with System;
with Interfaces.C;
package body Guiyom.Session.Foreign_Host_Test_Driver is
  procedure dispatch (self : in out Guiyom.Session.Context) is
    use type System.Address;
    use type Interfaces.C.unsigned_long;
    function WaitForSingleObject
      (handle : System.Address; milliseconds : Interfaces.C.unsigned_long)
       return Interfaces.C.unsigned_long
      with Import, Convention => Stdcall, External_Name => "WaitForSingleObject";
    handle : constant System.Address := get_event_queue_native_handle (self);
    result : Interfaces.C.unsigned_long;
  begin
    if handle = System.Null_Address then
      raise Program_Error with "Foreign host received invalid Session HANDLE";
    end if;
    -- Borrow the native HANDLE. Session alone owns clearing and lifetime.
    result := WaitForSingleObject (handle, 0);
    if result /= 0 and then result /= 258 then
      raise Program_Error with "Foreign host Session HANDLE wait failed";
    end if;
    -- Serialized stale opportunities are permitted, including the peer call
    -- after the first Session closes. Do not require a new signal each time.
    process_event_queue_opportunity (self);
  end dispatch;
end Guiyom.Session.Foreign_Host_Test_Driver;

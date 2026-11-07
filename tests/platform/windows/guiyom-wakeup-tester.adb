-- ============================================================================
-- guiyom-wakeup-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Interfaces.C;
with System;

package body Guiyom.Wakeup.Tester is

  use type Clair.Status.Code;
  use type Interfaces.C.unsigned_long;
  use type System.Address;

  WAIT_OBJECT_0 : constant Interfaces.C.unsigned_long := 0;
  WAIT_TIMEOUT  : constant Interfaces.C.unsigned_long := 258;

  function wait_for_single_object
    (handle       : System.Address;
     milliseconds : Interfaces.C.unsigned_long)
  return Interfaces.C.unsigned_long
  with import, convention => stdcall, external_name => "WaitForSingleObject";

  procedure try_consume
    (self  : in out Context;
     found : out Boolean)
  is
    wait_status : Interfaces.C.unsigned_long;
    status      : Clair.Status.Code;
  begin
    found := False;

    if not Guiyom.Wakeup.is_initialized (self) or else
       self.native_handle = System.NULL_ADDRESS
    then
      raise Program_Error with "Wakeup tester requires an initialized HANDLE";
    end if;

    wait_status := wait_for_single_object (self.native_handle, 0);
    if wait_status = WAIT_TIMEOUT then
      return;
    elsif wait_status /= WAIT_OBJECT_0 then
      raise Program_Error with "Wakeup tester wait failed";
    end if;

    status := Guiyom.Wakeup.consume (self);
    if status /= Clair.Status.OK then
      raise Program_Error with "Wakeup tester failed to consume HANDLE signal";
    end if;

    found := True;
  end try_consume;

end Guiyom.Wakeup.Tester;

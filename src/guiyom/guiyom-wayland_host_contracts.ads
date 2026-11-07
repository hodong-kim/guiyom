-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
with Interfaces;
with Clair.IO;
package Guiyom.Wayland_Host_Contracts is
  -- Native host values and limited callback receipts, shared by the existing
  -- backend and narrow Linux/FreeBSD native facade.
  -- This package owns no lifecycle, registration, target or execution state.
  type Host_Registration_Result is
    (Host_Installed, Host_No_Acquisition, Host_Known_Retained, Host_Unknown);
  type Host_Identity is record
    owner : System.Address := System.Null_Address;
    binding, registration : Interfaces.Unsigned_64 := 0;
  end record;
  type Host_Registration is limited record
    identity : Host_Identity;
    seat : System.Address := System.Null_Address;
    -- Host's current capability observation for this exact installation.
    pointer_available : Boolean := False;
    native_token : System.Address := System.Null_Address;
    result : Host_Registration_Result := Host_Unknown;
  end record;
  type Host_Work_Callback is access procedure (data : System.Address)
    with Convention => C;
  type Host_Install_Callback is access procedure
    (registration : in out Host_Registration;
     command_fd : Clair.IO.Descriptor;
     work : Host_Work_Callback; data : System.Address);
  type Host_Queue_Kind is (Default_Queue, Supplied_Queue);
  type Host_Queue_Selection (kind : Host_Queue_Kind := Default_Queue) is record
    case kind is
      when Default_Queue => null;
      when Supplied_Queue => address : System.Address := System.Null_Address;
    end case;
  end record;
  type Host_Phase is
    (Host_Unbound, Host_Running, Host_Stop_Requested, Host_Returned_Stop,
     Host_Quiescent, Host_Uncertain);
  type Host_Release_View is record
    phase : Host_Phase := Host_Unbound;
    turn_incarnation : Interfaces.Unsigned_64 := 0;
    turn_active, retirement_turn, native_settled : Boolean := False;
    terminal_disposal, operation_borrowed : Boolean := False;
    first_failure : Integer := 0;
    wake_pending, failure_pending : Boolean := False;
  end record;
  type Host_Target_Key is record
    identity : Host_Identity;
    target, activation_epoch, request : Interfaces.Unsigned_64 := 0;
  end record;

  type Host_Target_Return_Result is
    (Target_Consumed, Target_Known_Retained, Target_Unknown);
  type Host_Target_Return_Receipt is limited record
    result : Host_Target_Return_Result := Target_Unknown;
  end record;
  type Host_Target_Return_Callback is access procedure
    (key : Host_Target_Key; token : System.Address;
     receipt : in out Host_Target_Return_Receipt);
  type Host_Target_Qualification is (Current, Stale, Unsupported);
  type Host_Role_Acquisition is
    (Role_No_Acquisition, Role_Acquired, Role_Acquisition_Retained,
     Role_Acquisition_Unknown);
  type Host_Role_Assignment_Receipt is limited record
    result : Host_Role_Acquisition := Role_Acquisition_Unknown;
    cookie : System.Address := System.Null_Address;
  end record;
  type Host_Role_Release is (Role_Consumed, Role_Retained, Role_Unknown);
  type Host_Role_Retirement_Receipt is limited record
    result : Host_Role_Release := Role_Unknown;
  end record;
  type Host_Role_Disposal is (Role_Live_Protocol, Role_Terminal_Local);
  type Host_Target_Qualifier is access function
    (key : Host_Target_Key; token : System.Address) return Host_Target_Qualification;
  type Host_Role_Assigner is access procedure
    (key : Host_Target_Key; token, surface : System.Address;
     queue : Host_Queue_Selection;
     receipt : in out Host_Role_Assignment_Receipt;
     qualification : out Host_Target_Qualification);
  type Host_Role_Retirer is access procedure
    (key : Host_Target_Key; token, cookie : System.Address;
     disposal : Host_Role_Disposal;
     receipt : in out Host_Role_Retirement_Receipt);
  type Removal_Receipt is record
    identity : Host_Identity;
    removed, callbacks_returned : Boolean := False;
    ambiguous : Boolean := False;
  end record;
  type Terminal_Disposal_Receipt is record
    identity : Host_Identity;
    display_dispatch_stopped, callbacks_returned : Boolean := False;
  end record;
  Target_Unavailable : exception;
  type Target_View is record
    cancel_available : Boolean := False;
    return_attempted, callback_returned, detached_after_return : Boolean := False;
    return_result : Host_Target_Return_Result := Target_Unknown;
  end record;
end Guiyom.Wayland_Host_Contracts;

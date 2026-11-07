with Guiyom.Widget.Window;
-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
with Guiyom.Display_Factory;
with Guiyom.Display_Provider;
with Guiyom.Display.Resource_Pool;
with Guiyom.Wayland_Host_Contracts;
with Interfaces;
package Guiyom.Wayland_Host_Storage is
  -- Implementation-only representations of the existing owners, not a second
  -- lifetime family or a supported SDK. No native Context/Surface definition
  -- enters this spec. Backend operations use checked specific access conversions.
  -- Stable caller storage and host executor/outer-return contracts still apply.
  use Guiyom.Wayland_Host_Contracts;
  subtype Context_Access is Guiyom.Display_Factory.Instance_Access;
  type Surface_Representation is abstract tagged limited null record;
  type Surface_Access is access all Surface_Representation'Class;
  pragma No_Strict_Aliasing (Surface_Access);
  type Provider_Owner is limited record
    provider : Guiyom.Display_Provider.Provider_Access := null;
  end record;
  type Host_Port is limited record
    ctx : Context_Access := null;
    identity : Host_Identity;
  end record;
  type Host_Port_Access is access all Host_Port;
  type Host_Turn is limited record
    ctx : Context_Access := null;
    incarnation : Interfaces.Unsigned_64 := 0;
    retirement : Boolean := False;
  end record;
  type Host_Target_Kind is (Logical_Only, Host_Role, Host_Content);
  type Host_Target_Return_State is limited record
    key : Host_Target_Key;
    kind : Host_Target_Kind := Logical_Only;
    qualify : Host_Target_Qualifier := null;
    assign_role : Host_Role_Assigner := null;
    retire_role : Host_Role_Retirer := null;
    role_assignment : Host_Role_Assignment_Receipt;
    role_retirement : Host_Role_Retirement_Receipt;
    role_assignment_attempted, role_retirement_attempted : Boolean := False;
    role_callback_returned, role_outer_return_pending : Boolean := False;
    token : System.Address := System.Null_Address;
    callback : Host_Target_Return_Callback := null;
    receipt : Host_Target_Return_Receipt;
    attempted, callback_returned : Boolean := False;
    outer_return_pending : Boolean := False;
    detached_after_return : Boolean := False;
  end record;
  type Host_Target_Return_State_Access is access all Host_Target_Return_State;

  type Prepared_Target is limited record
    allocation : aliased Guiyom.Display.Resource_Pool.Window_Preparation;
    surface : Surface_Access := null;
    return_state : aliased Host_Target_Return_State;
    configured, invoked : Boolean := False;
    construction_active : Boolean := False;
  end record;
  type Creation_View
    (host_port : not null access Guiyom.Wayland_Host_Storage.Host_Port;
     permit : not null access Host_Turn;
     preparation : not null access Prepared_Target) is new
    Guiyom.Widget.Window.Creation_Qualification with null record;
end Guiyom.Wayland_Host_Storage;

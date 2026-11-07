-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
with Clair.Status;
with Guiyom.Display_Provider;
with Guiyom.Wayland_Host_Contracts;
with Guiyom.Wayland_Host_Storage;
package Guiyom.Display.Wayland.Host_Adapter is
  package Contracts renames Guiyom.Wayland_Host_Contracts;
  subtype Provider_Owner is Guiyom.Wayland_Host_Storage.Provider_Owner;
  subtype Port is Guiyom.Wayland_Host_Storage.Host_Port;
  subtype Turn is Guiyom.Wayland_Host_Storage.Host_Turn;
  subtype Prepared_Target is Guiyom.Wayland_Host_Storage.Prepared_Target;
  procedure initialize_creation_qualification
    (view : in out Guiyom.Wayland_Host_Storage.Creation_View'Class);
  function create_provider
    (owner : in out Provider_Owner;
     display, seat : System.Address;
     identity : Contracts.Host_Identity;
     install : Contracts.Host_Install_Callback;
     host_port : aliased in out Port;
     compositor : System.Address := System.Null_Address;
     queue : Contracts.Host_Queue_Selection := (kind => Contracts.Default_Queue);
     shm : System.Address := System.Null_Address;
     shm_argb8888_observed : Boolean := False) return Clair.Status.Code;
  function get_provider
    (owner : Provider_Owner) return Guiyom.Display_Provider.Provider_Access;
  function destroy_provider
    (owner : in out Provider_Owner) return Clair.Status.Code;
  function is_bound
    (host_port : Port) return Boolean;
  function snapshot
    (host_port : Port) return Contracts.Host_Release_View;
  procedure request_stop
    (host_port : in out Port; failure : Integer := 0);
  function try_begin_turn
    (host_port : Port; retirement : Boolean; permit : in out Turn) return Boolean;
  procedure end_turn
    (permit : in out Turn);
  procedure progress_after_return
    (host_port : in out Port);
  procedure progress_retirement
    (host_port : in out Port; permit : in out Turn);
  procedure acknowledge_removal
    (host_port : in out Port; removal : Contracts.Removal_Receipt);
  procedure acknowledge_terminal_disposal
    (host_port : in out Port; receipt : Contracts.Terminal_Disposal_Receipt);
  procedure prepare_content_target
    (preparation : aliased in out Prepared_Target;
     key : Contracts.Host_Target_Key; token : System.Address;
     callback : not null Contracts.Host_Target_Return_Callback;
     qualify : not null Contracts.Host_Target_Qualifier;
     assign_role : not null Contracts.Host_Role_Assigner;
     retire_role : not null Contracts.Host_Role_Retirer;
     initial_client_size : Guiyom.Size);
  procedure cancel_unadopted_target
    (preparation : in out Prepared_Target);
  function snapshot
    (preparation : Prepared_Target) return Contracts.Target_View;
  procedure revoke_target
    (host_port : in out Port; permit : in out Turn; preparation : aliased in out Prepared_Target; key : Contracts.Host_Target_Key);
  procedure progress_target_retirement
    (host_port : in out Port; permit : in out Turn; preparation : aliased in out Prepared_Target; key : Contracts.Host_Target_Key);
end Guiyom.Display.Wayland.Host_Adapter;

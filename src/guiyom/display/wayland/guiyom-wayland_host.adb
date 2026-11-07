-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display.Wayland.Host_Adapter;
package body Guiyom.Wayland_Host is
  package Adapter renames Guiyom.Display.Wayland.Host_Adapter;
  function borrow_creation_qualification
    (host_port : aliased in out Port; permit : aliased in out Turn;
     preparation : aliased in out Prepared_Target) return Creation_View is
  begin
    return view : Creation_View
      (host_port.owner'Access, permit.owner'Access, preparation.owner'Access) do
      Adapter.initialize_creation_qualification(view);
    end return;
  end borrow_creation_qualification;
  function create_provider
    (owner : in out Provider_Owner;
     display, seat : System.Address;
     identity : Contracts.Host_Identity;
     install : Contracts.Host_Install_Callback;
     host_port : aliased in out Port;
     compositor : System.Address := System.Null_Address;
     queue : Contracts.Host_Queue_Selection := (kind => Contracts.Default_Queue);
     shm : System.Address := System.Null_Address;
     shm_argb8888_observed : Boolean := False) return Guiyom.Runtime.Status_Code is
  begin
    return Adapter.create_provider(owner.owner, display, seat, identity, install, host_port.owner, compositor, queue, shm, shm_argb8888_observed);
  end create_provider;
  function get_provider
    (owner : Provider_Owner) return Guiyom.Display_Provider.Provider_Access is
  begin
    return Adapter.get_provider(owner.owner);
  end get_provider;
  function destroy_provider
    (owner : in out Provider_Owner) return Guiyom.Runtime.Status_Code is
  begin
    return Adapter.destroy_provider(owner.owner);
  end destroy_provider;
  function is_bound
    (host_port : Port) return Boolean is
  begin
    return Adapter.is_bound(host_port.owner);
  end is_bound;
  function snapshot
    (host_port : Port) return Contracts.Host_Release_View is
  begin
    return Adapter.snapshot(host_port.owner);
  end snapshot;
  procedure request_stop
    (host_port : in out Port; failure : Integer := 0) is
  begin
    Adapter.request_stop(host_port.owner, failure);
  end request_stop;
  function try_begin_turn
    (host_port : Port; retirement : Boolean; permit : in out Turn) return Boolean is
  begin
    return Adapter.try_begin_turn(host_port.owner, retirement, permit.owner);
  end try_begin_turn;
  procedure end_turn
    (permit : in out Turn) is
  begin
    Adapter.end_turn(permit.owner);
  end end_turn;
  procedure progress_after_return
    (host_port : in out Port) is
  begin
    Adapter.progress_after_return(host_port.owner);
  end progress_after_return;
  procedure progress_retirement
    (host_port : in out Port; permit : in out Turn) is
  begin
    Adapter.progress_retirement(host_port.owner, permit.owner);
  end progress_retirement;
  procedure acknowledge_removal
    (host_port : in out Port; removal : Contracts.Removal_Receipt) is
  begin
    Adapter.acknowledge_removal(host_port.owner, removal);
  end acknowledge_removal;
  procedure acknowledge_terminal_disposal
    (host_port : in out Port; receipt : Contracts.Terminal_Disposal_Receipt) is
  begin
    Adapter.acknowledge_terminal_disposal(host_port.owner, receipt);
  end acknowledge_terminal_disposal;
  procedure prepare_content_target
    (preparation : aliased in out Prepared_Target;
     key : Contracts.Host_Target_Key; token : System.Address;
     callback : not null Contracts.Host_Target_Return_Callback;
     qualify : not null Contracts.Host_Target_Qualifier;
     assign_role : not null Contracts.Host_Role_Assigner;
     retire_role : not null Contracts.Host_Role_Retirer;
     initial_client_size : Guiyom.Size) is
  begin
    Adapter.prepare_content_target(preparation.owner, key, token, callback, qualify, assign_role, retire_role, initial_client_size);
  end prepare_content_target;
  procedure cancel_unadopted_target
    (preparation : in out Prepared_Target) is
  begin
    Adapter.cancel_unadopted_target(preparation.owner);
  end cancel_unadopted_target;
  function snapshot
    (preparation : Prepared_Target) return Contracts.Target_View is
  begin
    return Adapter.snapshot(preparation.owner);
  end snapshot;
  procedure revoke_target
    (host_port : in out Port; permit : in out Turn; preparation : aliased in out Prepared_Target; key : Contracts.Host_Target_Key) is
  begin
    Adapter.revoke_target(host_port.owner, permit.owner, preparation.owner, key);
  end revoke_target;
  procedure progress_target_retirement
    (host_port : in out Port; permit : in out Turn; preparation : aliased in out Prepared_Target; key : Contracts.Host_Target_Key) is
  begin
    Adapter.progress_target_retirement(host_port.owner, permit.owner, preparation.owner, key);
  end progress_target_retirement;
end Guiyom.Wayland_Host;

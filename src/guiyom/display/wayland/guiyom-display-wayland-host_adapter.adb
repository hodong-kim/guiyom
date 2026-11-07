-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display.Wayland.Host_Binding;
package body Guiyom.Display.Wayland.Host_Adapter is
  package HB renames Guiyom.Display.Wayland.Host_Binding;
  procedure initialize_creation_qualification
    (view : in out Guiyom.Wayland_Host_Storage.Creation_View'Class) is
  begin
    HB.initialize_creation_qualification(view);
  end initialize_creation_qualification;
  function create_provider
    (owner : in out Provider_Owner;
     display, seat : System.Address;
     identity : Contracts.Host_Identity;
     install : Contracts.Host_Install_Callback;
     host_port : aliased in out Port;
     compositor : System.Address := System.Null_Address;
     queue : Contracts.Host_Queue_Selection := (kind => Contracts.Default_Queue);
     shm : System.Address := System.Null_Address;
     shm_argb8888_observed : Boolean := False) return Clair.Status.Code is
  begin
    return HB.create_provider(owner, display, seat, identity, install, host_port, compositor, queue, shm, shm_argb8888_observed);
  end create_provider;
  function get_provider
    (owner : Provider_Owner) return Guiyom.Display_Provider.Provider_Access is
  begin
    return Wayland.get_provider(owner);
  end get_provider;
  function destroy_provider
    (owner : in out Provider_Owner) return Clair.Status.Code is
  begin
    return Wayland.destroy_provider(owner);
  end destroy_provider;
  function is_bound
    (host_port : Port) return Boolean is
  begin
    return HB.is_bound(host_port);
  end is_bound;
  function snapshot
    (host_port : Port) return Contracts.Host_Release_View is
  begin
    return HB.snapshot(host_port);
  end snapshot;
  procedure request_stop
    (host_port : in out Port; failure : Integer := 0) is
  begin
    HB.request_stop(host_port, failure);
  end request_stop;
  function try_begin_turn
    (host_port : Port; retirement : Boolean; permit : in out Turn) return Boolean is
  begin
    return HB.try_begin_turn(host_port, retirement, permit);
  end try_begin_turn;
  procedure end_turn
    (permit : in out Turn) is
  begin
    HB.end_turn(permit);
  end end_turn;
  procedure progress_after_return
    (host_port : in out Port) is
  begin
    HB.progress_after_return(host_port);
  end progress_after_return;
  procedure progress_retirement
    (host_port : in out Port; permit : in out Turn) is
  begin
    HB.progress_retirement(host_port, permit);
  end progress_retirement;
  procedure acknowledge_removal
    (host_port : in out Port; removal : Contracts.Removal_Receipt) is
  begin
    HB.acknowledge_removal(host_port, removal);
  end acknowledge_removal;
  procedure acknowledge_terminal_disposal
    (host_port : in out Port; receipt : Contracts.Terminal_Disposal_Receipt) is
  begin
    HB.acknowledge_terminal_disposal(host_port, receipt);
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
    HB.prepare_content_target(preparation, key, token, callback, qualify, assign_role, retire_role, initial_client_size);
  end prepare_content_target;
  procedure cancel_unadopted_target
    (preparation : in out Prepared_Target) is
  begin
    HB.cancel_unadopted_target(preparation);
  end cancel_unadopted_target;
  function snapshot
    (preparation : Prepared_Target) return Contracts.Target_View is
    view : constant HB.Target_View := HB.snapshot(preparation);
  begin
    return (cancel_available => HB.can_cancel_unadopted_target(preparation),
      return_attempted => view.return_attempted,
      callback_returned => view.callback_returned,
      detached_after_return => view.detached_after_return,
      return_result => view.return_result);
  end snapshot;
  procedure revoke_target
    (host_port : in out Port; permit : in out Turn; preparation : aliased in out Prepared_Target; key : Contracts.Host_Target_Key) is
  begin
    HB.revoke_target(host_port, permit, preparation, key);
  end revoke_target;
  procedure progress_target_retirement
    (host_port : in out Port; permit : in out Turn; preparation : aliased in out Prepared_Target; key : Contracts.Host_Target_Key) is
  begin
    HB.progress_target_retirement(host_port, permit, preparation, key);
  end progress_target_retirement;
end Guiyom.Display.Wayland.Host_Adapter;

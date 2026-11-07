with Guiyom.Session;
with Guiyom.Widget.Window;
-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private package Guiyom.Display.Wayland.Host_Binding is

  -- Experimental private owner boundary, not an external-presentation SDK.
  -- Exact prepared fixed content construction is private and one-shot. No
  -- arbitrary surface import or public content API is admitted. Role-only
  -- experimentation remains explicit and cannot publish ordinary realization.
  subtype Port is Host_Port;
  subtype Turn is Host_Turn;
  subtype Identity is Host_Identity;
  subtype Registration is Host_Registration;
  subtype Registration_Result is Host_Registration_Result;
  subtype Install_Callback is Host_Install_Callback;
  subtype Work_Callback is Host_Work_Callback;
  subtype Release_View is Host_Release_View;
  subtype Queue_Selection is Host_Queue_Selection;

  function create_provider
    (owner : in out Provider_Owner;
     display, seat : System.Address;
     identity : Host_Identity;
     install : Host_Install_Callback;
     host_port : aliased in out Port;
     compositor : System.Address := System.Null_Address;
     queue : Queue_Selection := (kind => Default_Queue);
     shm : System.Address := System.Null_Address;
     shm_argb8888_observed : Boolean := False) return Clair.Status.Code;
  -- Native objects and host_port outlive all retained registration ownership.
  -- Optional shm requires an exact prior host ARGB8888 format observation;
  -- display/shm/queue lifetime also covers every retained buffer and callback.
  -- Guiyom neither installs a second shm listener nor borrows an existing surface.
  -- Configuration is immutable before Runtime acquire; one instance EVER per
  -- configured host-issued identity. Successful Context allocation consumes it,
  -- even if startup later reports No_Acquisition; allocation failure does not.
  -- Retirement and Provider release/reacquire do not reset that authority.
  -- A new binding requires a new Provider and fresh nonzero host-issued IDs;
  -- there is no global registry policing a host that deliberately reuses IDs.
  -- Install must qualify pointer_available from the host's current seat-listener
  -- observation for the supplied exact seat/registration. No second seat
  -- listener is installed. Later capability removal MUST call request_stop in
  -- that host callback before any further native work, then retire the child.

  -- Private C1 adoption/cancellation only. No native role/surface admission.
  subtype Target_Key is Host_Target_Key;
  subtype Target_Return_Result is Host_Target_Return_Result;
  subtype Target_Return_Receipt is Host_Target_Return_Receipt;
  subtype Target_Return_Callback is Host_Target_Return_Callback;
  subtype Prepared_Target is Guiyom.Wayland_Host_Storage.Prepared_Target;
  subtype Creation_View is Guiyom.Wayland_Host_Storage.Creation_View;
  procedure initialize_creation_qualification (view : in out Creation_View'Class);
  function borrow_creation_qualification
    (host_port : aliased in out Port;
     permit : aliased in out Turn;
     preparation : aliased in out Prepared_Target) return Creation_View;
  -- Synchronous, typed borrow of these exact three owner storage objects.
  -- No retain/release, consumption flag, copied Turn or escaped compose closure.
  -- Every owner must remain alive through use; stale captured Turns reject.

  procedure prepare_target
    (preparation : aliased in out Prepared_Target;
     key : Target_Key;
     token : System.Address; callback : not null Target_Return_Callback);
  procedure prepare_target
    (preparation : aliased in out Prepared_Target;
     key : Target_Key; token : System.Address;
     callback : not null Target_Return_Callback;
     qualify : not null Host_Target_Qualifier;
     assign_role : not null Host_Role_Assigner;
     retire_role : not null Host_Role_Retirer);
  procedure prepare_content_target
    (preparation : aliased in out Prepared_Target;
     key : Target_Key; token : System.Address;
     callback : not null Target_Return_Callback;
     qualify : not null Host_Target_Qualifier;
     assign_role : not null Host_Role_Assigner;
     retire_role : not null Host_Role_Retirer;
     initial_client_size : Guiyom.Size);
  -- Private, exact one-shot fixed positive unit-scale content preparation.
  -- The host retains shm/format/queue/role factories through every acquired
  -- buffer and callback; it must not mutate their binding or end that lifetime.
  Target_Unavailable : exception renames Guiyom.Wayland_Host_Contracts.Target_Unavailable;
  type Role_Realization_Result is (Ready, Unavailable, Unsupported);
  procedure realize_content_role
    (ctx : Context_Access; lease : Guiyom.Display.Resource_Lease;
     result : out Role_Realization_Result);
  -- Already-held host operation only; no nested borrow, dispatch or flush.
  function qualify_content_target
    (ctx : Context_Access; lease : Guiyom.Display.Resource_Lease)
    return Host_Target_Qualification;
  procedure close_content_target
    (ctx : Context_Access; res : Guiyom.Display.Window_Resource_Access);
  -- Exact fresh currentness and immediate admission closure/ordered retirement,
  -- under the existing host executor; never arbitrary surface fallback.

  procedure realize_target_role
    (host_port : in out Port; permit : in out Turn;
     preparation : aliased in out Prepared_Target; key : Target_Key;
     result : out Role_Realization_Result;
     fault_stage_for_test : Natural := 0);
  -- Exact private Resource/Turn experiment only: no ordinary Create command,
  -- Window_Realized, Renderer, buffer attach/commit or public capability.
  -- Host-owned stable storage survives every retained/Unknown outcome and final
  -- binding acknowledgement. A consumed target may release this storage only
  -- after detached_after_return is true AND progress_after_return has returned.
  -- No automatic finalizer releases an uncertain target.
  function can_cancel_unadopted_target (preparation : Prepared_Target) return Boolean;
  procedure cancel_unadopted_target (preparation : in out Prepared_Target);
  type Target_View is record
    allocation : Guiyom.Display.Resource_Pool.Preparation_Disposition;
    return_attempted, callback_returned, detached_after_return : Boolean;
    return_result : Target_Return_Result;
  end record;
  function snapshot (preparation : Prepared_Target) return Target_View;
  -- Reads only durable receipt scalars, including after Resource reclamation.
  -- A callback exception does not erase a proven return disposition.
  function create_prepared_window
    (host_port : in out Port; permit : in out Turn;
     preparation : aliased in out Prepared_Target;
     session : not null Guiyom.Session.Context_Access;
     title : String;
     compose : not null access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size);
     fault_after_for_test : Natural := 0) return Guiyom.Widget.Window.Handle;

  -- Exact prepared target retirement. Revocation closes admission independently
  -- of the caller's later ordinary Window.destroy. Exact explicit progress is
  -- the only Running retry opportunity for a Known_Retained target callback.
  procedure revoke_target
    (host_port : in out Port; permit : in out Turn;
     preparation : aliased in out Prepared_Target; key : Target_Key);
  procedure progress_target_retirement
    (host_port : in out Port; permit : in out Turn;
     preparation : aliased in out Prepared_Target; key : Target_Key);

  function is_bound (host_port : Port) return Boolean;
  function snapshot (host_port : Port) return Release_View;
  procedure request_stop (host_port : in out Port; failure : Integer := 0);
  function try_begin_turn
    (host_port : Port; retirement : Boolean; permit : in out Turn) return Boolean;
  procedure end_turn (permit : in out Turn);
  procedure progress_after_return (host_port : in out Port);
  -- Required after each dispatch Turn, before waiting or another work Turn.
  -- Inspect the fresh snapshot: Returned_Stop/wake_pending is an explicit
  -- retirement obligation even if a failed descriptor signal caused stop.
  -- Released slot holds settle here, never on a native callback stack.
  procedure progress_retirement (host_port : in out Port; permit : in out Turn);

  subtype Removal_Receipt is Guiyom.Wayland_Host_Contracts.Removal_Receipt;
  procedure acknowledge_removal
    (host_port : in out Port; removal : Removal_Receipt);
  -- Success consumes Port in the final protected action. Nothing touches the
  -- Context after that action: Factory can immediately consume its storage.

  subtype Terminal_Disposal_Receipt is Guiyom.Wayland_Host_Contracts.Terminal_Disposal_Receipt;
  procedure acknowledge_terminal_disposal
    (host_port : in out Port; receipt : Terminal_Disposal_Receipt);
  -- Host irrevocably ended shared-display dispatch, but has NOT disconnected it.
  -- Error status alone does not supply this lifetime proof.

  procedure startup (self : in out Context);
  procedure complete_backend_shutdown (self : in out Context);
  -- Parent backend integration only; Factory is still sole preparation owner.

end Guiyom.Display.Wayland.Host_Binding;

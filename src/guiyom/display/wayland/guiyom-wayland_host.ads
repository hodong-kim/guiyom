-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
with Guiyom.Runtime;
with Guiyom.Display_Provider;
with Guiyom.Wayland_Host_Contracts;
with Guiyom.Widget.Window;
private with Guiyom.Wayland_Host_Storage;
package Guiyom.Wayland_Host is
  -- Native interoperability API on Linux/FreeBSD only. Role/compositor support
  -- is separately qualified; export does not imply arbitrary desktop support.
  -- One serialized host executor owns native dispatch/flush/work/teardown.
  -- Caller storage and borrowed native objects survive all retained receipts.
  -- Turn incarnation is not task identity or protection against freed storage.
  -- No implicit cleanup finalizer; Runtime/Factory retain release authority.
  -- Normative lifetime/role/failure rules: docs/architecture/runtime-model.md,
  -- Private borrowed Wayland binding and Private fixed-content target integration.
  -- Each configured Provider admits at most one Context ever. A replacement
  -- needs a fresh Provider and nonzero host-issued binding/registration IDs.
  -- Retain display, queue, seat/compositor/shm factories, callback code/data,
  -- Port and registration through all native and outer-return obligations.
  -- The host observes SHM ARGB8888 and current pointer capability; capability
  -- removal requests stop before further work. Guiyom never dispatches/flushes
  -- or destroys these borrowed globals and installs no second event loop.
  -- A target is fixed positive extent, unit scale, pointer-only and one-shot;
  -- Hide after first admitted Show or a newer Show closes it, even before commit.
  -- Reopening needs a fresh target/Window; no arbitrary surface/parent/XWayland fallback.
  -- Host qualification correlates committed context/request identity, and role
  -- assignment rechecks it immediately before marshal without nested dispatch.
  -- The host revalidates/consumes its request again at application-effect time.
  -- These generic contracts do not promise compositor mapping/focus support.
  package Contracts renames Guiyom.Wayland_Host_Contracts;
  type Provider_Owner is limited private;
  type Port is limited private;
  type Turn is limited private;
  type Prepared_Target is limited private;
  type Creation_View (<>) is new
    Guiyom.Widget.Window.Creation_Qualification with private;
  Target_Unavailable : exception renames Contracts.Target_Unavailable;
  function borrow_creation_qualification
    (host_port : aliased in out Port; permit : aliased in out Turn;
     preparation : aliased in out Prepared_Target) return Creation_View;
  -- Synchronous typed borrow only; all three exact owners must remain alive.
  function create_provider
    (owner : in out Provider_Owner;
     display, seat : System.Address;
     identity : Contracts.Host_Identity;
     install : Contracts.Host_Install_Callback;
     host_port : aliased in out Port;
     compositor : System.Address := System.Null_Address;
     queue : Contracts.Host_Queue_Selection := (kind => Contracts.Default_Queue);
     shm : System.Address := System.Null_Address;
     shm_argb8888_observed : Boolean := False) return Guiyom.Runtime.Status_Code;
  function get_provider
    (owner : Provider_Owner) return Guiyom.Display_Provider.Provider_Access;
  function destroy_provider
    (owner : in out Provider_Owner) return Guiyom.Runtime.Status_Code;
  function is_bound
    (host_port : Port) return Boolean;
  -- snapshot/request_stop require a bound Port; a default or successfully
  -- consumed Port raises Program_Error. is_bound is the safe empty-state query.
  function snapshot
    (host_port : Port) return Contracts.Host_Release_View;
  procedure request_stop
    (host_port : in out Port; failure : Integer := 0);
  -- Returns False for an unbound Port, an already-used permit or rejected
  -- phase/busy admission. The accepted permit alone owns the exact Turn.
  function try_begin_turn
    (host_port : Port; retirement : Boolean; permit : in out Turn) return Boolean;
  -- Ending a default/consumed or stale permit raises Program_Error. Ending
  -- the Turn is not proof that an outer native dispatch/callback has returned.
  procedure end_turn
    (permit : in out Turn);
  procedure progress_after_return
    (host_port : in out Port);
  procedure progress_retirement
    (host_port : in out Port; permit : in out Turn);
  -- Successful exact removal consumes the Port; use is_bound, not snapshot,
  -- afterward. Ambiguous removal retains Unknown ownership: no retry/free.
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
  -- Known_Retained callbacks require actual host readiness plus the previous
  -- outer-return barrier before retry; opening another Turn alone is not enough.
  procedure progress_target_retirement
    (host_port : in out Port; permit : in out Turn; preparation : aliased in out Prepared_Target; key : Contracts.Host_Target_Key);
  -- progress_after_return is called only after actual outer native callbacks/
  -- dispatch return, not from callback-finally or merely after end_turn.
  -- A snapshot is observation, not release authority. cancel_available permits
  -- a cancellation attempt (including empty/already-cancelled staging) which
  -- rechecks the existing owner, not freeing a
  -- consumed/Unknown target. detached_after_return requires that complete
  -- progress_after_return call to return before reclaiming target storage.
  -- Terminal disposal additionally requires irrevocably stopped dispatch while
  -- the display is still live; an error code or timeout is not that proof.
private
  type Provider_Owner is limited record
    owner : aliased Guiyom.Wayland_Host_Storage.Provider_Owner;
  end record;
  type Port is limited record
    owner : aliased Guiyom.Wayland_Host_Storage.Host_Port;
  end record;
  type Turn is limited record
    owner : aliased Guiyom.Wayland_Host_Storage.Host_Turn;
  end record;
  type Prepared_Target is limited record
    owner : aliased Guiyom.Wayland_Host_Storage.Prepared_Target;
  end record;
  type Creation_View
    (host_port : not null access Guiyom.Wayland_Host_Storage.Host_Port;
     permit : not null access Guiyom.Wayland_Host_Storage.Host_Turn;
     preparation : not null access Guiyom.Wayland_Host_Storage.Prepared_Target) is new
    Guiyom.Wayland_Host_Storage.Creation_View(host_port, permit, preparation)
    with null record;
end Guiyom.Wayland_Host;

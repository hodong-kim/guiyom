with Guiyom.Display.Resource_Pool;
-- ============================================================================
-- guiyom-display-reconciliation.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Ada.Exceptions;
with Clair.Log;
with Ada.Text_IO;
with Clair.Status;
with Guiyom.Events;
with Guiyom.Protocol.Window_Control;

package body Guiyom.Display.Reconciliation is

  use type Guiyom.Window_Control.Position_Target_Kind;
  use type Guiyom.Window_Control.Position_Control_Revision;

  use type Clair.Status.Code;
  type Flags is array (1 .. Guiyom.MAX_WINDOW_HANDLES) of Boolean;

  function select_creation_size (snapshot : Guiyom.Snapshot.Window_Snapshot)
  return Guiyom.Size is
  begin
    if snapshot.size_control.requested_size.present then
      return snapshot.size_control.requested_size.value;
    elsif snapshot.observed_client_size.present then
      return snapshot.observed_client_size.value;
    end if;

    return snapshot.initial_client_size;
  end select_creation_size;

  procedure require_creation_capabilities
    (ctx    : Guiyom.Display.Context'class;
     lease  : Guiyom.Display.Resource_Lease;
     policy : Guiyom.Window_Creation_Policy)
  is
  begin
    if not Guiyom.Display.supports_resource_creation (ctx, lease, policy) then
      raise Program_Error with
        "Guiyom.Display.Reconciliation: backend lacks required creation policy";
    end if;
  end require_creation_capabilities;

  procedure require_size_capabilities
    (ctx      : Guiyom.Display.Context'class;
     lease    : Guiyom.Display.Resource_Lease;
     snapshot : Guiyom.Window_Control.Size_Control_Snapshot)
  is
    capabilities : constant Guiyom.Display.Native_Window_Capabilities :=
      ctx.get_native_window_capabilities;
  begin
    -- This witness grants only backend validation of immutable fixed initial
    -- state, not a mutable capability or a successful default interpretation.
    if not lease.res.prepared_fixed_configuration and then
       ((snapshot.requested_size.present and then
         not capabilities.client_size_request) or else
        (not capabilities.client_size_request and then
         not capabilities.size_limits and then
         not capabilities.resizable_control))
    then
      raise Program_Error with
        "Guiyom.Display.Reconciliation: backend lacks required size control";
    end if;
  end require_size_capabilities;

  -----------------------------------------------------------------------------
  -- System Snapshot Reception and Display-State Reconciliation
  -----------------------------------------------------------------------------

  procedure restack_visible_windows
    (ctx      : in out Guiyom.Display.Context'class;
     snapshot : Guiyom.Snapshot.System_Snapshot;
     blocked : Flags)
  is
    lease : Guiyom.Display.Resource_Lease;
  begin
    for z_order in 1 .. snapshot.count loop
      for snap_idx in 1 .. snapshot.count loop
        declare
          snap_win : Guiyom.Snapshot.Window_Snapshot
                     renames snapshot.windows(snap_idx);
        begin
          if snap_win.is_visible and then not blocked(snap_idx) and then
             snap_win.z_order = Integer(z_order)
          then
            ctx.acquire_resource_lease (snap_win.handle, lease);

            if Guiyom.Display.is_valid (lease) then
              begin
                if Guiyom.Display.creation_state(lease) =
                     Guiyom.Display.Creation_Completed and then
                   Guiyom.Display.presentation_admitted
                     (ctx, lease, snap_win.control_revision) and then
                   not Guiyom.Display.is_control_revision_stale
                         (lease, snap_win.control_revision)
                then
                  ctx.restack_window (snap_win.handle);
                end if;
              exception
                when others =>
                  Guiyom.Display.release (lease);
                  raise;
              end;

              Guiyom.Display.release (lease);
            end if;
          end if;
        end;
      end loop;
    end loop;
  end restack_visible_windows;

  procedure reconcile_snapshot
    (ctx      : in out Guiyom.Display.Context'class;
     snapshot : Guiyom.Snapshot.System_Snapshot)
  is
    type Marks is array (1 .. Guiyom.MAX_WINDOW_HANDLES) of Natural;
    required_native : Flags := [others => False];
    created_native : Flags := [others => False];
    missing_native : Flags := [others => True];
    blocked_native : Flags := [others => False];
    walk_mark : Marks := [others => 0];
    parent_index : Marks := [others => 0];

    function find_snapshot (handle : Guiyom.Window_Handle) return Natural is
    begin
      if handle = Guiyom.NULL_WINDOW_HANDLE then return 0; end if;
      for index in 1 .. snapshot.count loop
        if snapshot.windows(index).handle = handle then return index; end if;
      end loop;
      return 0;
    end find_snapshot;

    function effective_parent (index : Positive) return Guiyom.Window_Handle is
      parent : constant Guiyom.Window_Handle := snapshot.windows(index).parent_handle;
    begin
      if parent_index(index) /= 0 then
        return parent;
      end if;
      return Guiyom.NULL_WINDOW_HANDLE;
    end effective_parent;
  begin
    Ada.Text_IO.put_line
      ("Display: System Snapshot Received! Initiating Reconciliation... " &
       "Windows: " & snapshot.count'image);

    ctx.reap_orphaned_windows;

    -- Resolve each exact parent once. Both ancestry walks then use O(1)
    -- edges, bounding even a maximum-depth completed chain to O(N**2).
    -- This fixed caller-local index has no lifetime beyond this snapshot.
    for index in 1 .. snapshot.count loop
      parent_index(index) := find_snapshot(snapshot.windows(index).parent_handle);
    end loop;

    -- A fixed caller-local reachability pass admits only visible Windows and
    -- their hidden transient ancestors. Exact identity lookup is cold O(N^2),
    -- matching the existing bounded restack pass; no persistent graph is kept.
    for seed in 1 .. snapshot.count loop
      if snapshot.windows(seed).is_visible then
        declare
          current : Natural := seed;
        begin
          while current /= 0 loop
            if walk_mark(current) = seed then
              raise Program_Error with "Cyclic transient snapshot";
            elsif required_native(current) then
              exit;
            end if;
            walk_mark(current) := seed;
            required_native(current) := True;
            current := parent_index(current);
          end loop;
        end;
      end if;
    end loop;

    -- Realize every required native target before any Show can install a
    -- relationship. Unrelated hidden Windows retain lazy native realization.
    for index in 1 .. snapshot.count loop
      declare
        item : Guiyom.Snapshot.Window_Snapshot renames snapshot.windows(index);
        missing : Boolean;
        lease : Guiyom.Display.Resource_Lease;
        held : Boolean := False;
        outcome : Guiyom.Display.Native_Creation_Outcome;
        size : constant Guiyom.Size := select_creation_size(item);
      begin
        Guiyom.Protocol.Window_Control.validate (item.size_control);
        Guiyom.Protocol.Window_Control.validate (item.position_control);
        if item.position_control.target.present and then
           item.position_control.handle /= item.handle
        then
          raise Program_Error with "Position snapshot handle mismatch";
        end if;
        if not Guiyom.Protocol.Window_Control.is_valid_native_client_size(size)
          or else size.width > Guiyom.Extent(Integer'Last)
          or else size.height > Guiyom.Extent(Integer'Last)
        then
          raise Program_Error with "Recovery client size is outside native range";
        end if;
        ctx.restore_snapshot_resource (item.handle, item.owner_identity, missing);
        ctx.acquire_resource_lease (item.handle, lease);
        held := Guiyom.Display.is_valid(lease);
        if held then
          if missing and then required_native(index) and then
             not Guiyom.Display.is_control_revision_stale(lease, item.control_revision)
          then
            require_creation_capabilities (ctx, lease, item.creation_policy);
            if effective_parent(index) /= Guiyom.NULL_WINDOW_HANDLE and then
               not ctx.get_native_window_capabilities.transient_relationship
            then
              raise Program_Error with "Recovery backend lacks transient relationships";
            end if;
            outcome := ctx.ensure_window_created
              (item.handle, size, Ada.Strings.Unbounded.To_String(item.title),
               item.creation_policy);
            created_native(index) := outcome = Guiyom.Display.Creation_Complete;
          end if;
          missing_native(index) := Guiyom.Display.creation_state(lease) /=
            Guiyom.Display.Creation_Completed or else
            not Guiyom.Display.native_admission_open(lease);
          held := False;
          Guiyom.Display.release(lease);
        end if;
      exception
        when failure : others =>
          declare
            primary : Ada.Exceptions.Exception_Occurrence;
          begin
            Ada.Exceptions.Save_Occurrence(primary, failure);
            if held then
              held := False;
              begin Guiyom.Display.release(lease);
              exception when others =>
                begin Clair.Log.error("Recovery lease cleanup failed");
                exception when others => null; end;
              end;
            end if;
            Ada.Exceptions.Reraise_Occurrence(primary);
          end;
      end;
    end loop;

    -- Snapshot membership is not current logical lifetime authority. A newer
    -- exact terminal retirement detaches that relationship; a live physical gap
    -- remains unavailable and must never become a top-level fallback.
    for index in 1 .. snapshot.count loop
      if parent_index(index) /= 0 and then
         not Resource_Pool.is_current_handle
           (ctx, snapshot.windows(index).parent_handle)
      then
        parent_index(index) := 0;
      end if;
      -- The actual native relationship requires only its immediate target.
      -- Required-native construction above still walks hidden ancestors and
      -- validates cycles. A Completed hidden parent need not have mapped its
      -- own independent relationship before it can serve as this target.
      blocked_native(index) := missing_native(index) or else
        (parent_index(index) /= 0 and then missing_native(parent_index(index)));
    end loop;

    for snap_idx in 1 .. snapshot.count loop
      declare
        snap_win       : Guiyom.Snapshot.Window_Snapshot
                         renames snapshot.windows(snap_idx);
        snap_handle    : constant Guiyom.Window_Handle := snap_win.handle;
        needs_creation : constant Boolean := missing_native(snap_idx);
        lease          : Guiyom.Display.Resource_Lease;
        apply_control  : Boolean;
        apply_size     : Boolean;
        apply_position : Boolean;
        held : Boolean := False;
      begin
        ctx.acquire_resource_lease (snap_handle, lease);
        held := Guiyom.Display.is_valid (lease);
        if held then
          apply_control :=
            not Guiyom.Display.is_control_revision_stale
              (lease, snap_win.control_revision);
          apply_size :=
            (snap_win.size_control.revision /=
               Guiyom.Protocol.Window_Control.INITIAL_SIZE_CONTROL_REVISION or else
             lease.res.prepared_fixed_configuration)
            and then
            not Guiyom.Display.is_size_control_revision_stale
              (lease, snap_win.size_control.revision);

          apply_position :=
            snap_win.position_control.target.present and then
            (Guiyom.Display.is_position_control_revision_newer
              (lease, snap_win.position_control.revision) or else
             (snap_win.position_control.target.value.kind =
                Guiyom.Window_Control.Anchored_Position and then
              Guiyom.Display.current_position_control_revision (lease) =
                snap_win.position_control.revision));

          begin
            if needs_creation or else not Guiyom.Display.native_admission_open(lease) then
              -- Pending waits for its exact completion edge; terminal refusal
              -- has no retry. Neither condition acknowledges native revisions.
              null;
            else
              if apply_size then
                require_size_capabilities (ctx, lease, snap_win.size_control);
                ctx.apply_window_size_control
                  (Guiyom.Display.native_handle (lease),
                   snap_win.size_control);
                Guiyom.Display.commit_size_control_revision
                  (lease, snap_win.size_control.revision);
              end if;

              if apply_position then
                declare
                  capabilities : constant
                    Guiyom.Display.Native_Window_Capabilities :=
                      ctx.get_native_window_capabilities;
                begin
                  if not capabilities.absolute_position_request then
                    raise Program_Error with
                      "Guiyom.Display.Reconciliation: backend lacks required position control";
                  end if;
                end;

                declare
                  ready : constant Boolean := ctx.apply_position_target
                    (snap_handle, snap_win.position_control.target.value);
                begin
                  Guiyom.Display.commit_position_control_revision
                    (lease, snap_win.position_control.revision, ready,
                     snap_win.position_control.target.value.kind);
                end;
              end if;

              if apply_control then
                if not snap_win.is_visible then
                  ctx.clear_content_rejection (snap_handle);
                end if;
                if snap_win.is_visible and then blocked_native(snap_idx) then
                  -- Parent availability gates Show/relationship, not the
                  -- completed child's own Hide or independent geometry.
                  ctx.hide_window(snap_handle);
                elsif snap_win.is_visible and then ctx.admit_content_presentation
                  (snap_handle, snap_win.control_revision, snap_win.content_readiness)
                  and then Guiyom.Display.position_is_ready
                  (lease, snap_win.position_control.revision,
                   snap_win.position_control.target.present and then
                   snap_win.position_control.target.value.kind /=
                     Guiyom.Window_Control.Logical_Position)
                then
                  ctx.show_window
                    (snap_handle,
                     snap_win.is_modal,
                     effective_parent(snap_idx),
                     Guiyom.No_Activate,
                     (if Guiyom.Display.requires_qualified_input(lease) or else
                         (snap_win.position_control.target.present and then
                          snap_win.position_control.target.value.kind =
                            Guiyom.Window_Control.Anchored_Position)
                      then snap_win.control_revision else 0));

                  if Guiyom.Display.presentation_admitted
                    (ctx, lease, snap_win.control_revision) and then
                     not created_native(snap_idx) then
                    declare
                      ev : aliased constant Guiyom.Events.Event :=
                             (kind      => Guiyom.Events.Window_Redraw_Needed,
                              window_id => snap_handle,
                              timestamp => 0,
                              others    => <>);
                      success : Boolean;
                      status  : Clair.Status.Code;
                    begin
                      status := Guiyom.Events.Queue.enqueue
                        (ctx.channels.event_queue.all, ev, success);
                      if status /= Clair.Status.OK then
                        success := False;
                      end if;

                      if not success then
                        ctx.defer_window_event (snap_handle, ev);
                      end if;
                    end;
                  end if;
                else
                  ctx.hide_window (snap_handle);
                end if;

                if Guiyom.Display.native_admission_open(lease) and then
                   (not snap_win.is_visible or else
                    Guiyom.Display.presentation_admitted
                      (ctx, lease, snap_win.control_revision)) and then
                   not (snap_win.is_visible and then blocked_native(snap_idx)) then
                  Guiyom.Display.commit_control_revision
                    (lease, snap_win.control_revision);
                end if;
              end if;
            end if;
          exception
            when failure : others =>
              declare
                primary : Ada.Exceptions.Exception_Occurrence;
              begin
                Ada.Exceptions.Save_Occurrence(primary, failure);
                held := False;
                begin Guiyom.Display.release(lease);
                exception when others =>
                  begin Clair.Log.error("Recovery lease cleanup failed");
                  exception when others => null; end;
                end;
                Ada.Exceptions.Reraise_Occurrence(primary);
              end;
          end;

          held := False;
          Guiyom.Display.release (lease);
        end if;
      end;
    end loop;

    restack_visible_windows (ctx, snapshot, blocked_native);
  end reconcile_snapshot;

end Guiyom.Display.Reconciliation;

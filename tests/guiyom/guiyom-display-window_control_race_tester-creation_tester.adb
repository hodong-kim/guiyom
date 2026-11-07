with Ada.Exceptions;
with Guiyom.Display.Reconciliation;
with Guiyom.Snapshot;
with Clair.Status;
with Guiyom.Display.Channel_Binding;
with Guiyom.Display_Channels;
with Guiyom.Display_Commands.Channel;
with Clair.Test.Assertions;
with Guiyom.Display.Resource_Pool;
with Guiyom.Display.Command_Execution;
with Guiyom.Display_Commands;
with Guiyom.Events;
with Interfaces;

package body Guiyom.Display.Window_Control_Race_Tester.Creation_Tester is
  use type Interfaces.Unsigned_64;
  use type System.Address;
  use type Guiyom.Window_Control.Position_Control_Revision;
  use type Clair.Status.Code;
  use type Resource_Pool.Preparation_Disposition;
  use type Guiyom.Protocol.Window_Control.Control_Revision;
  procedure check
    (reporter : in out Clair.Test.Reporter.Context;
     value : Boolean; message : String) is
  begin
    Clair.Test.Assertions.assert_true (reporter, value, message);
  end check;

  function token
    (ctx : in out Context; handle : Guiyom.Window_Handle)
    return Native_Creation_Attempt
  is
    lease : Resource_Lease;
    result : Native_Creation_Attempt;
  begin
    ctx.acquire_resource_lease (handle, lease);
    if not is_valid (lease) then raise Program_Error; end if;
    result := (ctx.anchor_source_generation, handle, lease.res.creation_attempt);
    release (lease);
    return result;
  end token;

  function state
    (ctx : in out Context; handle : Guiyom.Window_Handle)
    return Native_Creation_State
  is
    lease : Resource_Lease;
    result : Native_Creation_State;
  begin
    ctx.acquire_resource_lease (handle, lease);
    result := creation_state (lease);
    release (lease);
    return result;
  end state;

  procedure fresh
    (ctx : in out Context; handle : out Guiyom.Window_Handle;
     mode : Creation_Mode) is
  begin
    ctx.creation_mode_value := mode;
    prepare_resource (ctx, handle, System.Null_Address, System.Null_Address);
  end fresh;

  procedure test_outcomes (reporter : in out Clair.Test.Reporter.Context) is
  begin
    for mode in Creation_Mode loop
      declare
        ctx : Context;
        handle : Guiyom.Window_Handle;
        outcome : Native_Creation_Outcome := Creation_Unsupported;
        raised : Boolean := False;
        expected : Native_Creation_State;
      begin
        fresh (ctx, handle, mode);
        begin
          outcome := ensure_window_created (ctx, handle, (1, 1), "outcome");
        exception
          when Constraint_Error =>
            check (reporter, mode = Complete_Then_Raise,
                   "Only injected post-completion failure raises Constraint_Error");
            raised := True;
          when Program_Error =>
            check (reporter, mode = Complete_Then_Contradict,
                   "Contradictory result is an internal contract error");
            raised := True;
        end;
        expected := (case mode is
          when Defer_Completion => Creation_Pending,
          when Refuse_Stale => Creation_Refused_Stale,
          when Refuse_Unsupported => Creation_Refused_Unsupported,
          when others => Creation_Completed);
        check (reporter, state (ctx, handle) = expected,
               "Exact disposition survives return or post-completion failure");
        check (reporter,
               raised = (mode in Complete_Then_Raise | Complete_Then_Contradict),
               "Failure identity is not silently converted to an outcome");
        for repeat in 1 .. 3 loop
          outcome := ensure_window_created (ctx, handle, (2, 3), "repeat");
        end loop;
        check (reporter, ctx.create_count = 1,
               "Repeated admission never calls native primitive twice");
        check (reporter,
          (case expected is
            when Creation_Pending => outcome = Creation_Accepted_Pending,
            when Creation_Refused_Stale => outcome = Creation_Stale,
            when Creation_Refused_Unsupported => outcome = Creation_Unsupported,
            when others => outcome = Creation_Complete),
          "Repeated admission reports exact retained disposition");
        ctx.shutdown;
      exception
        when others => ctx.shutdown; raise;
      end;
    end loop;
  end test_outcomes;

  procedure exact_completion_case
    (reporter : in out Clair.Test.Reporter.Context; physical_replacement : Boolean)
  is
    ctx : Context;
    handle : Guiyom.Window_Handle;
    outcome : Native_Creation_Outcome;
    attempt, wrong : Native_Creation_Attempt;
    requested : Boolean;
    lease, retained_old : Resource_Lease;
    queue : aliased Guiyom.Events.Queue.Context;
    consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => consumer'unchecked_access,
       event_queue => queue'unchecked_access, ordinary_presentation => null);
    status : Clair.Status.Code;
    accepted, needs_creation : Boolean;
    current_event : Guiyom.Events.Event;
    old_event : Guiyom.Events.Event;
    identity : Guiyom.Window_Identity;
    admitted : Boolean;
    role_refused, role_started : Boolean := False;
    role_attempt : Native_Creation_Attempt;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 1);
    if status /= Clair.Status.OK then raise Program_Error; end if;
    Channel_Binding.bind
      (ctx, channels'unchecked_access, System'to_address (16#C001#), 17);
    status := Guiyom.Events.Queue.enqueue
      (queue, (kind => Guiyom.Events.Mouse_Motion, others => <>), accepted);
    check (reporter, status = Clair.Status.OK and then accepted,
           "Bounded queue is filled before exact completion");
    fresh (ctx, handle, Defer_Completion);
    outcome := ensure_window_created (ctx, handle, (1, 1), "pending");
    check (reporter, outcome = Creation_Accepted_Pending, "Pending accepted");
    attempt := token (ctx, handle);
    wrong := attempt; wrong.serial := wrong.serial + 1;
    check (reporter, complete_window_creation (ctx, wrong) = Completion_Rejected,
           "Wrong attempt cannot complete live Resource");
    wrong := attempt; wrong.source_generation := wrong.source_generation + 1;
    check (reporter, complete_window_creation (ctx, wrong) = Completion_Rejected,
           "Wrong source cannot complete live Resource");
    check (reporter, state (ctx, handle) = Creation_Pending,
           "Rejected completion leaves Pending unchanged");
    check (reporter, complete_window_creation (ctx, attempt) = Completion_Committed,
           "Sole manual executor commits exact delayed completion");
    check (reporter, complete_window_creation (ctx, attempt) = Completion_Duplicate,
           "Duplicate completion is distinguished from first commit");
    Resource_Pool.take_creation_reconciliation (ctx, requested);
    check (reporter, requested, "Pending completion transfers one recovery debt");
    Resource_Pool.take_creation_reconciliation (ctx, requested);
    check (reporter, not requested, "Duplicate cannot rearm transferred debt");
    ctx.acquire_resource_lease (handle, lease);
    old_event := lease.res.pending_realize;
    check (reporter, lease.res.creation_role_recorded and then
           lease.res.creation_role = Guiyom.Ordinary_Window,
           "Creation captures immutable native resource role");
    begin
      Resource_Pool.begin_creation
        (ctx, lease, Guiyom.Ordinary_Menu_Window, role_attempt, role_started);
    exception when Program_Error => role_refused := True; end;
    check (reporter, role_refused and then not role_started and then
           lease.res.creation_attempt = attempt.serial,
           "Retained native attempt rejects a changed role without mutation");
    if physical_replacement then
      -- Keep the old physical storage alive while the pool admits a distinct
      -- Resource for the same exact logical handle and source generation.
      release (lease);
      ctx.acquire_resource_lease (handle, retained_old);
      ctx.confirm_destruction (handle, 1);
      Resource_Pool.restore_snapshot_resource
        (Guiyom.Display.Context (ctx), handle, 1, needs_creation);
      check (reporter, needs_creation, "Physical gap requires reconstruction");
      ctx.acquire_resource_lease (handle, lease);
      check (reporter, lease.res /= retained_old.res,
             "Same logical generation now owns a different physical Resource");
      check (reporter, not lease.res.creation_role_recorded and then
             lease.res.creation_role = Guiyom.Ordinary_Window,
             "Fresh physical resource resets the previous role receipt");
      release (lease);
    else
      -- This fake backend owns no native object; nothing remains to consume.
      Resource_Pool.invalidate_creation_incarnation (ctx, lease);
      check (reporter, lease.res.creation_role_recorded and then
             lease.res.creation_role = Guiyom.Ordinary_Window,
             "Same-resource native reincarnation preserves immutable role");
      role_refused := False;
      begin
        Resource_Pool.begin_creation
          (ctx, lease, Guiyom.Ordinary_Menu_Window, role_attempt, role_started);
      exception when Program_Error => role_refused := True; end;
      check (reporter, role_refused and then not role_started and then
             lease.res.creation_disposition = Creation_Not_Attempted,
             "Reincarnation cannot replace the retained creation role");
      release (lease);
    end if;
    outcome := ensure_window_created (ctx, handle, (1, 1), "new incarnation");
    check (reporter, outcome = Creation_Accepted_Pending and then
           token (ctx, handle).serial /= attempt.serial,
           "Verified empty incarnation receives a new checked serial");
    check (reporter, complete_window_creation (ctx, attempt) = Completion_Rejected,
           "Old callback cannot complete same logical handle incarnation");
    Resource_Pool.admit_creation_observation
      (ctx, old_event, identity, admitted);
    check (reporter, not admitted,
           "Old scalar Realized cannot realize same-handle new incarnation");
    attempt := token (ctx, handle);
    check (reporter, complete_window_creation (ctx, attempt) = Completion_Committed,
           "Replacement accepts only its own completion");
    ctx.acquire_resource_lease (handle, lease);
    current_event := lease.res.pending_realize;
    check (reporter, lease.res.has_pending_realize and then
           lease.res.creation_reconciliation_pending,
           "Completed successor owns durable event and recovery debt");
    release (lease);
    Resource_Pool.admit_creation_observation
      (ctx, current_event, identity, admitted);
    check (reporter, admitted and then identity = 1,
           "Current nonzero-source exact event is positively admissible");
    Resource_Pool.admit_creation_observation
      (ctx, old_event, identity, admitted);
    check (reporter, not admitted,
           "Old serial is rejected even when successor is Completed");
    check (reporter,
           complete_window_creation
             (ctx, (17, handle, old_event.realized.attempt)) = Completion_Rejected,
           "Old callback cannot affect a Completed successor");
    ctx.acquire_resource_lease (handle, lease);
    check (reporter, lease.res.has_pending_realize and then
           lease.res.creation_reconciliation_pending and then
           lease.res.pending_realize.realized.attempt = attempt.serial,
           "Rejected old callback/event preserve successor debt and exact slot");
    release (lease);
    if is_valid (retained_old) then release (retained_old); end if;
    ctx.shutdown;
    status := Guiyom.Events.Queue.finalize (queue);
    if status /= Clair.Status.OK then raise Program_Error; end if;
  exception
    when others =>
      if is_valid (lease) then release (lease); end if;
      if is_valid (retained_old) then release (retained_old); end if;
      ctx.shutdown;
      status := Guiyom.Events.Queue.finalize (queue);
      raise;
  end exact_completion_case;

  procedure test_exact_completion
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    exact_completion_case (reporter, False);
    exact_completion_case (reporter, True);
  end test_exact_completion;

  procedure test_effect_gate
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx : Context;
    handle : Guiyom.Window_Handle;
    outcome : Native_Creation_Outcome;
    command : aliased Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Show_Window) :=
      (kind => Guiyom.Display_Commands.Show_Window,
       show_window => (handle => Guiyom.NULL_WINDOW_HANDLE, revision => 1,
         activation_mode => Guiyom.No_Activate, others => <>));
    attempt : Native_Creation_Attempt;
  begin
    fresh (ctx, handle, Defer_Completion);
    outcome := ensure_window_created (ctx, handle, (1, 1), "effect gate");
    check (reporter, outcome = Creation_Accepted_Pending, "Pending fixture");
    command.show_window.handle := handle;
    Command_Execution.execute (command'access, ctx);
    check (reporter, ctx.show_count = 0 and then ctx.restack_count = 0 and then
           ctx.focus_count = 0 and then applied_control_revision (ctx, handle) = 0,
           "Pending suppresses effects and applied revision");
    attempt := token (ctx, handle);
    check (reporter, complete_window_creation (ctx, attempt) = Completion_Committed,
           "Exact delayed completion enables later command");
    Command_Execution.execute (command'access, ctx);
    check (reporter, ctx.show_count = 1 and then ctx.focus_count = 0 and then
           applied_control_revision (ctx, handle) = 1,
           "Same revision remains usable after completion and preserves No_Activate");
    ctx.shutdown;
  exception
    when others => ctx.shutdown; raise;
  end test_effect_gate;

-- This standalone fixture exclusively owns its native execution boundary.

  procedure qualify_snapshot (snapshot : in out Guiyom.Snapshot.System_Snapshot) is
  begin
    for index in 1 .. snapshot.count loop
      snapshot.windows(index).size_control.handle := snapshot.windows(index).handle;
      snapshot.windows(index).position_control.handle := snapshot.windows(index).handle;
    end loop;
  end qualify_snapshot;

  procedure test_serial_exhaustion
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx : Context;
    last_handle, refused_handle : Guiyom.Window_Handle;
    outcome : Native_Creation_Outcome;
    raised : Boolean := False;
    lease : Resource_Lease;
  begin
    -- Setup only, before any attempt exists; never reseed a live issuer.
    ctx.creation_attempt_issuer := Interfaces.Unsigned_64'Last - 1;
    fresh (ctx, last_handle, Defer_Completion);
    outcome := ensure_window_created (ctx, last_handle, (1, 1), "last serial");
    check (reporter, outcome = Creation_Accepted_Pending and then
      token (ctx, last_handle).serial = Interfaces.Unsigned_64'Last,
      "Last serial is admitted once without wrap");
    fresh (ctx, refused_handle, Defer_Completion);
    begin
      outcome := ensure_window_created (ctx, refused_handle, (1, 1), "exhausted");
    exception
      when Program_Error => raised := True;
    end;
    check (reporter, raised and then ctx.create_count = 1 and then
      state (ctx, refused_handle) = Creation_Not_Attempted and then
      token (ctx, refused_handle).serial = 0,
      "Exhaustion precedes backend call and attempt publication");
    ctx.acquire_resource_lease (refused_handle, lease);
    check (reporter, not lease.res.has_pending_realize and then
      not lease.res.creation_reconciliation_pending,
      "Rejected exhausted attempt owns no event or recovery debt");
    release (lease);
    check (reporter, complete_window_creation
      (ctx, token (ctx, last_handle)) = Completion_Committed,
      "Exhaustion does not revoke the previously admitted last attempt");
    ctx.shutdown;
  exception
    when others =>
      if is_valid (lease) then release (lease); end if;
      ctx.shutdown; raise;
  end test_serial_exhaustion;

  procedure test_maximum_chain_and_cycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx : Context;
    snapshot : Guiyom.Snapshot.System_Snapshot;
    handle : Guiyom.Window_Handle;
    cycle_raised : Boolean := False;
  begin
    snapshot.count := Guiyom.MAX_WINDOW_HANDLES;
    for index in 1 .. snapshot.count loop
      fresh (ctx, handle, Complete_Immediately);
      snapshot.windows(index) :=
        (handle => handle, owner_identity => 1, is_visible => True,
         control_revision => 1, z_order => index, others => <>);
      if index > 1 then
        snapshot.windows(index).parent_handle := snapshot.windows(index - 1).handle;
      end if;
    end loop;
    -- Every target is new, so no redraw-delivery queue is required on this pass.
    qualify_snapshot (snapshot);
    Guiyom.Display.Reconciliation.reconcile_snapshot (ctx, snapshot);
    check (reporter, ctx.create_count = snapshot.count and then
      ctx.show_count = snapshot.count and then ctx.restack_count = snapshot.count
      and then ctx.focus_count = 0,
      "Maximum-depth completed graph realizes and shows exactly once without focus");
    for index in 1 .. snapshot.count loop
      check (reporter, applied_control_revision
        (ctx, snapshot.windows(index).handle) = 1,
        "Every maximum-depth graph target commits its own revision");
    end loop;
    -- Close the chain; validation must reject before any further native effect.
    snapshot.windows(1).parent_handle := snapshot.windows(snapshot.count).handle;
    begin
      qualify_snapshot (snapshot);
    Guiyom.Display.Reconciliation.reconcile_snapshot (ctx, snapshot);
    exception
      when Program_Error => cycle_raised := True;
    end;
    check (reporter, cycle_raised and then ctx.create_count = snapshot.count and then
      ctx.show_count = snapshot.count and then ctx.restack_count = snapshot.count,
      "Full-depth cycle rejects before additional native creation or Show");
    ctx.shutdown;
  exception
    when others => ctx.shutdown; raise;
  end test_maximum_chain_and_cycle;

  procedure test_terminal_parent_snapshot
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx : Context;
    parent, child : Guiyom.Window_Handle;
    snapshot : Guiyom.Snapshot.System_Snapshot;
    queue : aliased Guiyom.Events.Queue.Context;
    consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => consumer'unchecked_access,
       event_queue => queue'unchecked_access, ordinary_presentation => null);
    status : Clair.Status.Code;
    queue_ready : Boolean := False;
    retirement : Exact_Handle_Retirement_Result;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 8);
    if status /= Clair.Status.OK then raise Program_Error; end if;
    queue_ready := True;
    Channel_Binding.bind
      (ctx, channels'unchecked_access, System'to_address (16#C002#), 18);
    fresh (ctx, parent, Complete_Immediately);
    fresh (ctx, child, Complete_Immediately);
    snapshot.count := 2;
    snapshot.windows(1) :=
      (handle => parent, owner_identity => 1, is_visible => False,
       control_revision => 1, z_order => 1, others => <>);
    snapshot.windows(2) :=
      (handle => child, owner_identity => 1, is_visible => True,
       parent_handle => parent, control_revision => 1, z_order => 2, others => <>);
    -- An already committed logical retirement is newer than this captured snapshot.
    ctx.ensure_current_display_exact_retirement (parent, 2, retirement);
    check (reporter, retirement = Retired_Active and then
      not Resource_Pool.is_current_handle (ctx, parent),
      "Captured parent was exactly terminally retired before snapshot consumption");
    qualify_snapshot (snapshot);
    Guiyom.Display.Reconciliation.reconcile_snapshot (ctx, snapshot);
    check (reporter, ctx.create_count = 1 and then
      state (ctx, child) = Creation_Completed,
      "Old snapshot cannot recreate terminal parent but realizes independent child");
    check (reporter, ctx.show_count = 1 and then ctx.restack_count = 1 and then
      ctx.last_parent_handle = Guiyom.NULL_WINDOW_HANDLE and then
      applied_control_revision (ctx, child) = 1,
      "Terminal parent detaches instead of blocking a live independent child");
    ctx.shutdown;
    status := Guiyom.Events.Queue.finalize (queue);
    queue_ready := False;
    if status /= Clair.Status.OK then raise Program_Error; end if;
  exception
    when others =>
      ctx.shutdown;
      if queue_ready then status := Guiyom.Events.Queue.finalize (queue); end if;
      raise;
  end test_terminal_parent_snapshot;

  procedure test_hidden_child_with_unavailable_parent
    (reporter : in out Clair.Test.Reporter.Context)
  is
  begin
    for mode in Creation_Mode range Defer_Completion .. Refuse_Unsupported loop
      declare
        ctx : Context;
        parent, child : Guiyom.Window_Handle;
        snapshot : Guiyom.Snapshot.System_Snapshot;
        outcome : Native_Creation_Outcome;
        requested : Boolean;
      begin
        fresh (ctx, parent, mode);
        outcome := ensure_window_created (ctx, parent, (1, 1), "unavailable parent");
        check (reporter, outcome /= Creation_Complete, "Parent is unavailable");
        fresh (ctx, child, Complete_Immediately);
        outcome := ensure_window_created (ctx, child, (1, 1), "completed child");
        check (reporter, outcome = Creation_Complete, "Child owns native completion");
        snapshot.count := 2;
        snapshot.windows(1) :=
          (handle => parent, owner_identity => 1, is_visible => False,
           control_revision => 1, z_order => 1, others => <>);
        snapshot.windows(2) :=
          (handle => child, owner_identity => 1, is_visible => False,
           parent_handle => parent, control_revision => 1, z_order => 2, others => <>);
        qualify_snapshot (snapshot);
    Guiyom.Display.Reconciliation.reconcile_snapshot (ctx, snapshot);
        check (reporter, ctx.hide_count = 1 and then ctx.show_count = 0 and then
          applied_control_revision (ctx, child) = 1,
          "Child Hide uses its own Completed authority despite unavailable parent");
        snapshot.windows(2).is_visible := True;
        snapshot.windows(2).control_revision := 2;
        qualify_snapshot (snapshot);
    Guiyom.Display.Reconciliation.reconcile_snapshot (ctx, snapshot);
        check (reporter, ctx.hide_count = 2 and then ctx.show_count = 0 and then
          ctx.restack_count = 0 and then ctx.create_count = 2 and then
          applied_control_revision (ctx, child) = 1,
          "Visible child remains hidden without consuming blocked Show revision");
        Resource_Pool.take_creation_reconciliation (ctx, requested);
        check (reporter, not requested,
          "Unchanged Pending/refused graph does not manufacture recovery demand");
        ctx.shutdown;
      exception
        when others => ctx.shutdown; raise;
      end;
    end loop;
  end test_hidden_child_with_unavailable_parent;

  procedure test_completion_delivery_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
  begin
    for pending in Boolean loop
      declare
        ctx : Context;
        handle : Guiyom.Window_Handle;
        outcome : Native_Creation_Outcome;
        result : Native_Completion_Result;
        lease : Resource_Lease;
        raised, requested : Boolean := False;
        queue : aliased Guiyom.Events.Queue.Context;
        consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
        channels : aliased Guiyom.Display_Channels.Bundle :=
          (control_consumer => consumer'unchecked_access,
           event_queue => queue'unchecked_access, ordinary_presentation => null);
      begin
        -- Deliberately uninitialized queue is a lifecycle failure, not capacity.
        Channel_Binding.bind
          (ctx, channels'unchecked_access, System'to_address (16#C003#), 19);
        fresh (ctx, handle,
          (if pending then Defer_Completion else Complete_Immediately));
        begin
          outcome := ensure_window_created (ctx, handle, (1, 1), "failed queue");
          if pending then
            check (reporter, outcome = Creation_Accepted_Pending, "Pending setup");
            result := complete_window_creation (ctx, token (ctx, handle));
            check (reporter, result = Completion_Committed, "Completion committed");
          end if;
        exception
          when Program_Error => raised := True;
        end;
        check (reporter, raised,
          "Hard completion delivery failure is not ordinary capacity or success");
        ctx.acquire_resource_lease (handle, lease);
        check (reporter, creation_state (lease) = Creation_Completed and then
          lease.res.has_pending_realize and then
          lease.res.pending_realize.realized.attempt = token (ctx, handle).serial,
          "Hard notification failure preserves exact committed native fact and slot");
        release (lease);
        Resource_Pool.take_creation_reconciliation (ctx, requested);
        check (reporter, requested = pending,
          "Failed Pending wake retains debt; inline completion creates no debt");
        check (reporter, complete_window_creation
          (ctx, token (ctx, handle)) = Completion_Duplicate,
          "Repeated completion does not repeat failed notification");
        ctx.shutdown;
      exception
        when others =>
          if is_valid (lease) then release (lease); end if;
          ctx.shutdown; raise;
      end;
    end loop;
  end test_completion_delivery_failure;

  procedure test_immediate_parent_equivalence
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx : Context;
    ancestor, parent, child : Guiyom.Window_Handle;
    outcome : Native_Creation_Outcome;
    snapshot : Guiyom.Snapshot.System_Snapshot;
    command : aliased Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Show_Window) :=
      (kind => Guiyom.Display_Commands.Show_Window,
       show_window => (handle => Guiyom.NULL_WINDOW_HANDLE, revision => 1,
         activation_mode => Guiyom.No_Activate, others => <>));
    queue : aliased Guiyom.Events.Queue.Context;
    consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => consumer'unchecked_access,
       event_queue => queue'unchecked_access, ordinary_presentation => null);
    status : Clair.Status.Code;
    lease : Resource_Lease;
    parent_native : System.Address;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 16);
    if status /= Clair.Status.OK then raise Program_Error; end if;
    Channel_Binding.bind
      (ctx, channels'unchecked_access, System'to_address (16#C004#), 20);
    realize_created_windows (ctx);
    fresh (ctx, ancestor, Defer_Completion);
    outcome := ensure_window_created (ctx, ancestor, (1, 1), "pending ancestor");
    check (reporter, outcome = Creation_Accepted_Pending, "Ancestor is pending");
    fresh (ctx, parent, Complete_Immediately);
    outcome := ensure_window_created (ctx, parent, (1, 1), "hidden parent");
    check (reporter, outcome = Creation_Complete, "Immediate parent completed");
    fresh (ctx, child, Complete_Immediately);
    outcome := ensure_window_created (ctx, child, (1, 1), "child");
    check (reporter, outcome = Creation_Complete, "Child completed");
    ctx.acquire_resource_lease (parent, lease);
    parent_native := native_handle (lease);
    release (lease);
    command.show_window.handle := child;
    command.show_window.parent_handle := parent;
    Command_Execution.execute (command'access, ctx);
    check (reporter, ctx.show_count = 1 and then ctx.focus_count = 0 and then
      ctx.last_parent_handle = parent and then
      possible_transient_parent (ctx, child) = parent_native,
      "Incremental Show targets exact Completed B, not unavailable A or root");
    snapshot.count := 3;
    snapshot.windows(1) := (handle => ancestor, owner_identity => 1,
      is_visible => False, control_revision => 1, z_order => 1, others => <>);
    snapshot.windows(2) := (handle => parent, owner_identity => 1,
      parent_handle => ancestor, is_visible => False,
      control_revision => 1, z_order => 2, others => <>);
    snapshot.windows(3) := (handle => child, owner_identity => 1,
      parent_handle => parent, is_visible => True,
      control_revision => 2, z_order => 3, others => <>);
    qualify_snapshot (snapshot);
    Guiyom.Display.Reconciliation.reconcile_snapshot (ctx, snapshot);
    check (reporter, ctx.show_count = 2 and then ctx.restack_count = 2 and then
      ctx.focus_count = 0 and then ctx.create_count = 3 and then
      ctx.last_parent_handle = parent and then
      possible_transient_parent (ctx, child) = parent_native and then
      applied_control_revision (ctx, child) = 2,
      "Snapshot uses identical immediate exact native target without ancestry fallback");
    ctx.shutdown;
    status := Guiyom.Events.Queue.finalize (queue);
    if status /= Clair.Status.OK then raise Program_Error; end if;
  exception
    when others =>
      if is_valid (lease) then release (lease); end if;
      ctx.shutdown;
      status := Guiyom.Events.Queue.finalize (queue);
      raise;
  end test_immediate_parent_equivalence;

  procedure test_all_effect_gates
    (reporter : in out Clair.Test.Reporter.Context)
  is
  begin
    for mode in Creation_Mode range Defer_Completion .. Refuse_Unsupported loop
      declare
        ctx : Context;
        handle : Guiyom.Window_Handle;
        outcome : Native_Creation_Outcome;
        lease : Resource_Lease;
        advanced, accepted, committed : Boolean;
        show : aliased Guiyom.Display_Commands.Command
          (Guiyom.Display_Commands.Show_Window) :=
          (kind => Guiyom.Display_Commands.Show_Window,
           show_window => (handle => Guiyom.NULL_WINDOW_HANDLE, revision => 1,
             activation_mode => Guiyom.Activate, others => <>));
        hide : aliased Guiyom.Display_Commands.Command
          (Guiyom.Display_Commands.Hide_Window) :=
          (kind => Guiyom.Display_Commands.Hide_Window,
           hide_window => (handle => Guiyom.NULL_WINDOW_HANDLE, revision => 2));
        move : aliased Guiyom.Display_Commands.Command
          (Guiyom.Display_Commands.Apply_Window_Position) :=
          (kind => Guiyom.Display_Commands.Apply_Window_Position,
           position_control => (handle => Guiyom.NULL_WINDOW_HANDLE, revision => 1,
             target => (present => True, value =>
               (kind => Guiyom.Window_Control.Logical_Position, x => 4, y => 5))));
        size : aliased Guiyom.Display_Commands.Command
          (Guiyom.Display_Commands.Apply_Window_Size_Control) :=
          (kind => Guiyom.Display_Commands.Apply_Window_Size_Control,
           size_control => (revision => 1, others => <>));
        focus : aliased Guiyom.Display_Commands.Command
          (Guiyom.Display_Commands.Request_Focus) :=
          (kind => Guiyom.Display_Commands.Request_Focus,
           focus => (handle => Guiyom.NULL_WINDOW_HANDLE, others => <>));
      begin
        fresh (ctx, handle, mode);
        outcome := ensure_window_created (ctx, handle, (1, 1), "effect matrix");
        check (reporter, outcome /= Creation_Complete, "Unavailable creation fixture");
        ctx.acquire_resource_lease (handle, lease);
        -- A real partial owner may already have native fields/configuration.
        set_native_handle (lease, System'to_address (16#C005#));
        ctx.publish_surface_configuration
          (handle, (revision => 1, logical_client_size =>
            (present => True, value => (1, 1)), physical_render_size =>
            (present => True, value => (1, 1)), presentation_available => True,
            others => <>), advanced);
        check (reporter, advanced, "Partial owner has qualified configuration");
        begin_renderer_frame (lease, 0, 1, accepted);
        check (reporter, accepted, "Configuration admits renderer work independently");
        -- Synthetic frame provenance isolates the common present admission
        -- gate; this is not a Renderer-produced/native pixel acceptance claim.
        lease.res.configuration_gate.publish_target_generation (1);
        commit_renderer_frame (lease, 0, 1, 1, committed);
        check (reporter, committed, "Qualified frame exists before creation completion");
        begin_present_frame (lease, 0, accepted);
        check (reporter, not accepted,
          "Pending/refused creation rejects otherwise qualified native presentation");
        show.show_window.handle := handle;
        hide.hide_window.handle := handle;
        move.position_control.handle := handle;
        size.size_control.handle := handle;
        focus.focus.handle := handle;
        Command_Execution.execute (show'access, ctx);
        Command_Execution.execute (hide'access, ctx);
        Command_Execution.execute (move'access, ctx);
        Command_Execution.execute (size'access, ctx);
        Command_Execution.execute (focus'access, ctx);
        check (reporter, ctx.show_count = 0 and then ctx.hide_count = 0 and then
          ctx.move_count = 0 and then ctx.restack_count = 0 and then
          ctx.focus_count = 0 and then applied_control_revision (ctx, handle) = 0
          and then current_size_control_revision (lease) = 0 and then
          applied_position_control_revision (ctx, handle) = 0,
          "Unavailable creation suppresses every native effect and applied revision");
        if mode = Defer_Completion then
          check (reporter, complete_window_creation (ctx, token (ctx, handle)) =
            Completion_Committed, "Exact completion releases only creation gate");
          begin_present_frame (lease, 0, accepted);
          check (reporter, accepted,
            "Same preexisting qualified frame is positively admitted after completion");
          if accepted then end_present_frame (lease); end if;
        else
          check (reporter, complete_window_creation (ctx, token (ctx, handle)) =
            Completion_Rejected, "Terminal refusal cannot revive by callback");
        end if;
        release (lease);
        ctx.shutdown;
      exception
        when others =>
          if is_valid (lease) then release (lease); end if;
          ctx.shutdown; raise;
      end;
    end loop;
  end test_all_effect_gates;

  procedure test_lazy_parent_latest_intent
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx : Context;
    parent, child : Guiyom.Window_Handle;
    outcome : Native_Creation_Outcome;
    requested : Boolean;
    snapshot : Guiyom.Snapshot.System_Snapshot;
    show : aliased Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Show_Window) :=
      (kind => Guiyom.Display_Commands.Show_Window,
       show_window => (handle => Guiyom.NULL_WINDOW_HANDLE, revision => 1,
         activation_mode => Guiyom.No_Activate, others => <>));
    queue : aliased Guiyom.Events.Queue.Context;
    consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => consumer'unchecked_access,
       event_queue => queue'unchecked_access, ordinary_presentation => null);
    status : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 16);
    if status /= Clair.Status.OK then raise Program_Error; end if;
    Channel_Binding.bind
      (ctx, channels'unchecked_access, System'to_address (16#C006#), 21);
    set_absolute_position_supported (ctx, True);
    fresh (ctx, parent, Complete_Immediately);
    fresh (ctx, child, Complete_Immediately);
    outcome := ensure_window_created (ctx, child, (1, 1), "completed child");
    check (reporter, outcome = Creation_Complete, "Completed child setup");
    show.show_window.handle := child;
    show.show_window.parent_handle := parent;
    Command_Execution.execute (show'access, ctx);
    Resource_Pool.take_creation_reconciliation (ctx, requested);
    check (reporter, requested and then ctx.show_count = 0 and then
      ctx.create_count = 1 and then state (ctx, parent) = Creation_Not_Attempted,
      "Lazy parent blocks Show and transfers one bounded recovery obligation");
    Resource_Pool.take_creation_reconciliation (ctx, requested);
    check (reporter, not requested, "Unchanged lazy graph has no self-generated retry");
    snapshot.count := 2;
    snapshot.windows(1) := (handle => parent, owner_identity => 1,
      is_visible => False, control_revision => 1, z_order => 1, others => <>);
    snapshot.windows(2) := (handle => child, owner_identity => 1,
      parent_handle => parent, is_visible => False,
      control_revision => 2, z_order => 2, others => <>);
    qualify_snapshot (snapshot);
    Guiyom.Display.Reconciliation.reconcile_snapshot (ctx, snapshot);
    check (reporter, ctx.create_count = 1 and then ctx.show_count = 0 and then
      state (ctx, parent) = Creation_Not_Attempted and then
      applied_control_revision (ctx, child) = 2,
      "Latest hidden intent cancels the need to realize an unrelated hidden parent");
    show.show_window.revision := 3;
    Command_Execution.execute (show'access, ctx);
    Resource_Pool.take_creation_reconciliation (ctx, requested);
    check (reporter, requested, "New external Show can request fresh bounded recovery");
    snapshot.windows(2).is_visible := True;
    snapshot.windows(2).control_revision := 3;
    snapshot.windows(2).position_control :=
      (handle => child, revision => 2, target => (present => True,
       value => (kind => Guiyom.Window_Control.Logical_Position, x => -10, y => 50)));
    Guiyom.Display.Reconciliation.reconcile_snapshot (ctx, snapshot);
    check (reporter, ctx.create_count = 2 and then ctx.show_count = 1 and then
      ctx.focus_count = 0 and then ctx.last_parent_handle = parent and then
      ctx.last_move_x = -10 and then ctx.last_move_y = 50 and then
      applied_control_revision (ctx, child) = 3 and then
      applied_position_control_revision (ctx, child) = 2,
      "Recovery realizes exact lazy parent and applies only latest placement/visibility");
    Resource_Pool.take_creation_reconciliation (ctx, requested);
    check (reporter, not requested, "Synchronous lazy creation does not rearm debt");
    ctx.shutdown;
    status := Guiyom.Events.Queue.finalize (queue);
    if status /= Clair.Status.OK then raise Program_Error; end if;
  exception
    when others =>
      ctx.shutdown;
      status := Guiyom.Events.Queue.finalize (queue);
      raise;
  end test_lazy_parent_latest_intent;

  procedure test_pending_retirement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx : Context;
    handle : Guiyom.Window_Handle;
    attempt : Native_Creation_Attempt;
    outcome : Native_Creation_Outcome;
    retained : Resource_Lease;
    requested : Boolean;
    retirement : Exact_Handle_Retirement_Result;
    identity : Guiyom.Window_Identity;
    admitted : Boolean;
  begin
    -- Explicit source provenance on the exclusive unbound fixture.
    ctx.anchor_source_generation := 22;
    fresh (ctx, handle, Defer_Completion);
    outcome := ensure_window_created (ctx, handle, (1, 1), "retired pending");
    check (reporter, outcome = Creation_Accepted_Pending, "Pending teardown setup");
    attempt := token (ctx, handle);
    ctx.acquire_resource_lease (handle, retained);
    ctx.ensure_current_display_exact_retirement (handle, 1, retirement);
    check (reporter, retirement = Retired_Active,
      "Logical retirement closes exact pending admission while storage is retained");
    check (reporter, complete_window_creation (ctx, attempt) = Completion_Rejected,
      "Late callback cannot complete a terminally retired Pending Resource");
    Resource_Pool.admit_creation_observation
      (ctx, (kind => Guiyom.Events.Window_Realized, source => Guiyom.Events.Native_Input,
       window_id => handle, realized =>
         (source_generation => attempt.source_generation, attempt => attempt.serial),
       others => <>), identity, admitted);
    Resource_Pool.take_creation_reconciliation (ctx, requested);
    check (reporter, not admitted and then not requested and then
      not retained.res.has_pending_realize and then
      retained.res.creation_disposition = Creation_Pending,
      "Late observation/callback cannot publish completion or create recovery work");
    release (retained);
    ctx.shutdown;
  exception
    when others =>
      if is_valid (retained) then release (retained); end if;
      ctx.shutdown; raise;
  end test_pending_retirement;

  procedure test_prepared_witness
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx, other : Context;
    dummy, handle : Guiyom.Window_Handle;
    preparation, role_only, rejected : aliased Resource_Pool.Window_Preparation;
    target_hold, role_hold, rejected_hold : aliased Resource_Lease;
    lease : Resource_Lease;
    stopped, closed, role_closed : aliased Admission_Flag := False;
    auxiliary : constant Guiyom.Window_Creation_Policy :=
      (role => Guiyom.Non_Activating_Auxiliary_Window);
    session_address : constant System.Address := System'to_address(16#C007#);
    attempt : Native_Creation_Attempt;
    event : Guiyom.Events.Event;
    identity : Guiyom.Window_Identity;
    started, admitted, advanced, accepted, committed, requested, refused : Boolean;
    outcome : Native_Creation_Outcome;
    original_resource : Window_Resource_Access;
    retirement : Exact_Handle_Retirement_Result;
    create : aliased Guiyom.Display_Commands.Command
      (Guiyom.Display_Commands.Create_Window) :=
      (kind => Guiyom.Display_Commands.Create_Window,
       create_window => (handle => Guiyom.NULL_WINDOW_HANDLE,
         initial_client_size => (1,1), policy => auxiliary, others => <>));
  begin
    -- Existing manual-executor fake supplies real Resource/budget ownership.
    -- It creates no native surface; frame metadata below is a scalar gate oracle.
    ctx.anchor_source_session := session_address;
    ctx.anchor_source_generation := 23;
    other.anchor_source_session := session_address;
    other.anchor_source_generation := 23;
    set_non_activating_auxiliary_creation_supported(ctx, False);
    fresh(ctx, dummy, Complete_Immediately);
    check(reporter, dummy/=Guiyom.NULL_WINDOW_HANDLE, "Existing fixture establishes raster budget");
    check(reporter, not supports_creation_policy(ctx.get_native_window_capabilities, auxiliary),
      "Fixture provider does not advertise auxiliary creation");
    refused := False;
    begin Command_Execution.execute(create'access,ctx);
    exception when failure:Program_Error =>
      refused := Ada.Exceptions.Exception_Message(failure)=
        "Guiyom.Display.Command_Execution: unsupported creation policy admitted";
    end;
    check(reporter, refused and then ctx.create_count=0,
      "NULL unsupported Create policy is structural failure before native lookup");
    create.create_window.policy := Guiyom.DEFAULT_WINDOW_CREATION_POLICY;
    Command_Execution.execute(create'access,ctx);
    check(reporter, ctx.create_count=0,
      "Supported default NULL Create keeps existing inert stale behavior");
    create.create_window.handle := dummy;
    create.create_window.policy := auxiliary;
    refused := False;
    begin Command_Execution.execute(create'access,ctx);
    exception when failure:Program_Error =>
      refused := Ada.Exceptions.Exception_Message(failure)=
        "Display: unsupported exact native creation policy admitted";
    end;
    check(reporter, refused and then ctx.create_count=0 and then
      state(ctx,dummy)=Creation_Not_Attempted,
      "Ordinary live Resource cannot borrow another target's auxiliary qualification");
    Resource_Pool.initialize_preparation
      (role_only, session_address, ctx'Address, 23, auxiliary,
       System'to_address(16#C008#), role_hold'Unchecked_Access,
       stopped'Unchecked_Access, role_closed'Unchecked_Access);
    check(reporter, not Resource_Pool.preparation_admits(ctx, role_only, auxiliary),
      "Role-only preparation cannot manufacture a content policy exception");
    refused := False;
    begin
      Resource_Pool.initialize_preparation
        (rejected, session_address, ctx'Address, 23, Guiyom.DEFAULT_WINDOW_CREATION_POLICY,
         System'to_address(16#C008#), rejected_hold'Unchecked_Access,
         stopped'Unchecked_Access, closed'Unchecked_Access,
         fixed_initial_configuration => True);
    exception when Program_Error => refused := True; end;
    check(reporter, refused and then
      Resource_Pool.disposition(rejected)=Resource_Pool.Empty and then not is_valid(rejected_hold),
      "Fixed qualification rejects ordinary policy before publication");
    Resource_Pool.initialize_preparation
      (preparation, session_address, ctx'Address, 23, auxiliary,
       System'to_address(16#C008#), target_hold'Unchecked_Access,
       stopped'Unchecked_Access, closed'Unchecked_Access,
       fixed_initial_configuration => True);
    check(reporter, Resource_Pool.preparation_admits(ctx, preparation, auxiliary) and then
      not Resource_Pool.preparation_admits(ctx, preparation, Guiyom.DEFAULT_WINDOW_CREATION_POLICY) and then
      not Resource_Pool.preparation_admits(other, preparation, auxiliary),
      "Only exact fixed auxiliary preparation admits; same generation is not Display identity");
    ctx.anchor_source_session := System'to_address(16#C009#);
    check(reporter, not Resource_Pool.preparation_admits(ctx, preparation, auxiliary),
      "Wrong Session cannot reuse a fixed preparation");
    ctx.anchor_source_session := session_address;
    ctx.anchor_source_generation := 24;
    check(reporter, not Resource_Pool.preparation_admits(ctx, preparation, auxiliary),
      "Wrong source generation cannot reuse a fixed preparation");
    ctx.anchor_source_generation := 23;
    handle := Resource_Pool.allocate_prepared_handle
      (Guiyom.Display.Context(ctx), 2, auxiliary, preparation);
    ctx.acquire_resource_lease(handle, lease);
    original_resource := lease.res;
    check(reporter, is_valid(target_hold) and then target_hold.res=original_resource and then
      supports_resource_creation(ctx, lease, auxiliary) and then
      not supports_resource_creation(other, lease, auxiliary) and then
      not supports_resource_creation(ctx, lease, Guiyom.DEFAULT_WINDOW_CREATION_POLICY),
      "Published witness remains exact despite ordinary provider capability support");
    ctx.anchor_source_session := System'to_address(16#C009#);
    check(reporter, not supports_resource_creation(ctx, lease, auxiliary),
      "Published witness cannot be consumed through a different Session");
    ctx.anchor_source_session := session_address;
    check(reporter, not Resource_Pool.preparation_admits(ctx, preparation, auxiliary) and then
      requires_qualified_input(lease) and then native_admission_open(lease),
      "Consumed preparation cannot be reused; exact Resource owns qualified admission");

    Resource_Pool.begin_creation(ctx, lease, auxiliary.role, attempt, started);
    check(reporter, started and then complete_window_creation(ctx, attempt)=Completion_Committed,
      "Existing sole manual executor commits qualified construction once");
    create.create_window.handle := handle;
    Command_Execution.execute(create'access,ctx);
    check(reporter, ctx.create_count=0 and then creation_state(lease)=Creation_Completed and then
      lease.res.creation_attempt=attempt.serial,
      "Exact live prepared auxiliary Create reuses completed manual incarnation");
    event := lease.res.pending_realize;
    admit_creation_observation(ctx, event, identity, admitted);
    check(reporter, admitted and then identity=2 and then ctx.admits_native_observation(handle),
      "Open exact completed target positively admits its native observation");
    set_native_handle(lease, System'to_address(16#C00A#));
    ctx.publish_surface_configuration
      (handle, (revision=>1, logical_client_size=>(present=>True,value=>(1,1)),
       physical_render_size=>(present=>True,value=>(1,1)), presentation_available=>True,
       others=><>), advanced);
    begin_renderer_frame(lease, 0, 1, accepted);
    check(reporter, advanced and then accepted, "Qualified configuration prepares one frame");
    lease.res.configuration_gate.publish_target_generation(1);
    commit_renderer_frame(lease, 0, 1, 1, committed);
    begin_present_frame(lease, 0, accepted);
    check(reporter, committed and then accepted, "Open exact completed target admits frame");
    if accepted then end_present_frame(lease); end if;

    closed := True;
    check(reporter, creation_state(lease)=Creation_Completed and then
      not native_admission_open(lease) and then not ctx.admits_native_observation(handle),
      "Closure preserves Completed history but denies native input and observations");
    admit_creation_observation(ctx, event, identity, admitted);
    check(reporter, not admitted and then complete_window_creation(ctx,attempt)=Completion_Rejected,
      "Queued realization and late completion cannot reopen closed target");
    begin_present_frame(lease, 0, accepted);
    check(reporter, not accepted, "Same qualified frame is rejected after target closure");
    if accepted then end_present_frame(lease); end if;
    request_creation_reconciliation(ctx,lease);
    take_creation_reconciliation(ctx,requested);
    check(reporter, not requested, "Closed target cannot request reconstruction debt");
    outcome := ensure_window_created(ctx,handle,(1,1),"closed",auxiliary);
    check(reporter, outcome=Creation_Stale and then creation_state(lease)=Creation_Completed,
      "Repeated create is stale without erasing completed construction");
    Command_Execution.execute(create'access,ctx);
    check(reporter, ctx.create_count=0 and then creation_state(lease)=Creation_Completed and then
      lease.res.creation_attempt=attempt.serial and then lease.res=original_resource,
      "Closed valid prepared Create is inert without mutation or reacquisition");
    Resource_Pool.flush_pending_events(ctx);
    check(reporter, not lease.res.has_pending_realize and then
      creation_state(lease)=Creation_Completed,
      "Pending realization delivery is discarded without resetting historical fact");
    refused := False;
    begin ctx.confirm_destruction(handle,1);
    exception when Program_Error => refused := True; end;
    check(reporter, refused and then Resource_Pool.is_current_handle(ctx,handle) and then
      target_hold.res=original_resource and then lease.res=original_resource,
      "Same-handle physical reconstruction refuses before any owner transfer");
    refused := False;
    begin invalidate_creation_incarnation(ctx,lease);
    exception when Program_Error => refused := True; end;
    check(reporter, refused and then creation_state(lease)=Creation_Completed,
      "Fixed one-shot target cannot reset its native creation lifecycle");
    ctx.ensure_current_display_exact_retirement(handle,2,retirement);
    check(reporter, retirement=Retired_Active and then
      not Resource_Pool.is_current_handle(ctx,handle) and then
      is_valid(target_hold) and then target_hold.res=original_resource,
      "Actual prepared handle retirement retains its exact self-pin");
    Command_Execution.execute(create'access,ctx);
    check(reporter, ctx.create_count=0 and then creation_state(lease)=Creation_Completed and then
      lease.res.creation_attempt=attempt.serial and then target_hold.res=original_resource,
      "Queued nonzero prepared auxiliary Create is stale after logical destruction");
    create.create_window.policy := Guiyom.DEFAULT_WINDOW_CREATION_POLICY;
    Command_Execution.execute(create'access,ctx);
    check(reporter, ctx.create_count=0 and then target_hold.res=original_resource and then
      not Resource_Pool.is_current_handle(ctx,handle),
      "Supported policy on same stale nonzero handle is also inert");
    release(lease);
    -- This neutral fixture has no host/native callbacks or external role receipt.
    -- Settle its explicit hold before ordinary fake Context shutdown.
    release(target_hold);
    ctx.shutdown;
  exception
    when others =>
      if is_valid(lease) then
        if lease.presentation_guard_held then end_present_frame(lease); end if;
        release(lease);
      end if;
      if is_valid(target_hold) then release(target_hold); end if;
      ctx.shutdown;
      raise;
  end test_prepared_witness;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Exact prepared target qualification and terminal admission",
       test_prepared_witness'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Lazy parent recovery uses latest visibility and placement",
       test_lazy_parent_latest_intent'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Late pending completion after exact terminal retirement",
       test_pending_retirement'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Immediate exact parent semantics agree across command and snapshot",
       test_immediate_parent_equivalence'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "All pending and refused creation effect gates",
       test_all_effect_gates'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Completion hard delivery failures retain ownership",
       test_completion_delivery_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Checked exact creation issuer exhaustion",
       test_serial_exhaustion'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Maximum-depth parent construction and bounded cycle rejection",
       test_maximum_chain_and_cycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Terminal parent in an older snapshot detaches",
       test_terminal_parent_snapshot'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Own Hide independent of unavailable parent",
       test_hidden_child_with_unavailable_parent'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Typed native creation outcomes are retained exactly",
       test_outcomes'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Exact delayed completion rejects obsolete physical incarnation",
       test_exact_completion'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Pending native creation blocks effects without consuming revision",
       test_effect_gate'access);
  end run;
end Guiyom.Display.Window_Control_Race_Tester.Creation_Tester;

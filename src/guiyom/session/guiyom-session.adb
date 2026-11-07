-- ============================================================================
-- guiyom-session.adb
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display.Channel_Binding;
with Guiyom.Display.Raster_Budget;
with Guiyom.Runtime.Raster_Budget;
with Guiyom.Render_Commands;
with Guiyom.Display_Factory;
with Guiyom.Display.Clipboard;
with Guiyom.Graphics_Provider;
with Guiyom.Renderer_Factory;
with Guiyom.Text_Layout_Provider;
with Guiyom.Renderer.Frontend;
with Guiyom.Diagnostics.Session_Control;
with Ada.Unchecked_Deallocation;
with Clair.Log;
with System.Atomic_Operations.Modular_Arithmetic;
with Guiyom.Protocol.Events;
with Guiyom.Text_Input;
with Guiyom.Snapshot;

with Guiyom.Session.Window_Registry;

package body Guiyom.Session is

  use type Guiyom.Raster_Allocation.Budget_Access;

  use type Clair.Status.Code;
  use type Ada.Exceptions.Exception_Id;
  use type System.Address;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Display.Initial_Typography_Status;
  use type Interfaces.Unsigned_32;
  use type Guiyom.Display_Factory.Factory_Access;
  use type Guiyom.Graphics_Provider.Provider_Access;
  use type Guiyom.Image_Resource_Factory.Factory_Access;
  use type Guiyom.Renderer_Factory.Factory_Access;
  use type Guiyom.Display_Channels.Bundle_Access;
  use type Guiyom.Display_Channels.Ordinary_Presentation_Access;
  use type Guiyom.Display_Commands.Command_Access;
  use type Guiyom.Text_Layout_Provider.Provider_Access;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Window_Registry.Finalize_Preflight_Result;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Display_Factory.Release_Preparation_Outcome;
  use type Guiyom.Display_Factory.Storage_Release_Outcome;
  use type Guiyom.Default_Runtime.Runtime_Access;
  use type Guiyom.Protocol.Clipboard.Request_Id;
  use type Guiyom.Protocol.Clipboard.Work_Kind;
  use type Guiyom.Protocol.Clipboard.Completion_Result;
  use type Guiyom.Protocol.Clipboard.Text_Access;
  use type Guiyom.Protocol.Clipboard.Text_Completion_Callback;
  use type Guiyom.Protocol.Clipboard.Changed_Callback;
  use type Guiyom.Session_Internals.Blocking_Work_Item_Access;
  use type Ada.Real_Time.Time;

  MAX_WINDOW_TEMPORAL_DELAY   : constant Duration := 1.0;

  MAINTENANCE_WORK_BUDGET : constant Positive := 64;

  BLOCKING_COMPLETION_BUDGET : constant Positive :=
    BLOCKING_WORK_CAPACITY + BLOCKING_WORKER_COUNT;

  Retryable_Teardown_Error : exception;
  Completed_Teardown_Error : exception;


  procedure Free_Blocking_Work_Item is new Ada.Unchecked_Deallocation
    (Object => Guiyom.Session_Internals.Blocking_Work_Item'Class,
     Name   => Guiyom.Session_Internals.Blocking_Work_Item_Access);

  procedure continue_blocking_work
    (self        : in out Context;
     job         : in out Blocking_Work_Job;
     transferred : out Boolean);

  type Targeted_Identity_Order is (Targeted_Same, Targeted_Newer, Targeted_Older);
  function compare_targeted_identity_generation
    (candidate : Guiyom.Window_Identity; existing : Guiyom.Window_Identity)
    return Targeted_Identity_Order
  is
    candidate_generation : constant Interfaces.Unsigned_32 :=
      Window_Registry.identity_generation(candidate);
    existing_generation : constant Interfaces.Unsigned_32 :=
      Window_Registry.identity_generation(existing);
  begin
    if candidate = existing then return Targeted_Same; end if;
    -- Registry generations terminate at Last; neither queued hints nor idle
    -- credit fences have a half-range age bound. Use the nonwrapping order.
    if candidate_generation = existing_generation then
      raise Program_Error with "Session: ambiguous targeted Window generation";
    elsif candidate_generation > existing_generation then return Targeted_Newer;
    else return Targeted_Older;
    end if;
  end compare_targeted_identity_generation;

  type Blocking_Credit_Wake_Array is array (Positive range <>) of Guiyom.Window_Identity;
  type Blocking_Credit_Wake_Batch
    (capacity : Positive) is record
    count : Natural := 0;
    -- Only [1 .. count] is initialized/read; ordinary operations touch at most
    -- ten credit recipients, never a MAX_WINDOW_HANDLES-sized hot-path table.
    identities : Blocking_Credit_Wake_Array(1 .. capacity);
  end record;

  procedure deliver_window_credit_wakes
    (self : in out Context; wakes : Blocking_Credit_Wake_Batch);

  function blocking_credit_node_index
    (identity : Guiyom.Window_Identity) return Window_Targeted_Work_Node_Index
  is
    index : constant Natural := Natural(Window_Registry.identity_index(identity));
  begin
    if index = 0 then
      raise Program_Error with "Session: null Window blocking-credit identity";
    end if;
    return Window_Targeted_Work_Node_Index(Guiyom.MAX_WINDOW_HANDLES + index);
  end blocking_credit_node_index;

  procedure append_credit_wake
    (wakes : in out Blocking_Credit_Wake_Batch; identity : Guiyom.Window_Identity) is
  begin
    if wakes.count = wakes.identities'Length then
      raise Program_Error with "Session: blocking-credit wake batch exhausted";
    end if;
    wakes.count := wakes.count + 1;
    wakes.identities(wakes.count) := identity;
  end append_credit_wake;

  procedure unlink_window_credit_locked
    (self : in out Context; index : Window_Targeted_Work_Node_Index;
     release_reservation : Boolean := True)
  is
    node : Window_Targeted_Work_Entry renames self.targeted_work(index);
  begin
    if node.blocking_credit_state = No_Blocking_Credit then return; end if;
    case node.blocking_credit_state is
      when Waiting_Blocking_Credit =>
        if self.blocking_work_waiting = 0 then
          raise Program_Error with "Session: credit waiter count underflow";
        end if;
        self.blocking_work_waiting := self.blocking_work_waiting - 1;
      when Reserved_Blocking_Credit =>
        if release_reservation then
          if self.blocking_work_reserved = 0 then
            raise Program_Error with "Session: credit reservation underflow";
          end if;
          self.blocking_work_reserved := self.blocking_work_reserved - 1;
        end if;
      when No_Blocking_Credit => null;
    end case;
    if node.blocking_credit_previous = 0 then
      self.blocking_credit_head := node.blocking_credit_next;
    else
      self.targeted_work(Window_Targeted_Work_Node_Index(node.blocking_credit_previous))
        .blocking_credit_next := node.blocking_credit_next;
    end if;
    if node.blocking_credit_next = 0 then
      self.blocking_credit_tail := node.blocking_credit_previous;
    else
      self.targeted_work(Window_Targeted_Work_Node_Index(node.blocking_credit_next))
        .blocking_credit_previous := node.blocking_credit_previous;
    end if;
    node.blocking_credit_previous := 0;
    node.blocking_credit_next := 0;
    node.blocking_credit_state := No_Blocking_Credit;
    -- Preserve the generation fence after unlink and frame claim.
  end unlink_window_credit_locked;

  function prepare_window_credit_identity_locked
    (self : in out Context; index : Window_Targeted_Work_Node_Index;
     identity : Guiyom.Window_Identity) return Boolean
  is
    node : Window_Targeted_Work_Entry renames self.targeted_work(index);
  begin
    if node.blocking_credit_identity /= Guiyom.NULL_WINDOW_IDENTITY then
      case compare_targeted_identity_generation(identity, node.blocking_credit_identity) is
        when Targeted_Same => return True;
        when Targeted_Older => return False;
        when Targeted_Newer => unlink_window_credit_locked(self, index);
      end case;
    end if;
    node.blocking_credit_identity := identity;
    return True;
  end prepare_window_credit_identity_locked;

  procedure append_window_credit_waiter_locked
    (self : in out Context; index : Window_Targeted_Work_Node_Index)
  is
    node : Window_Targeted_Work_Entry renames self.targeted_work(index);
  begin
    if node.blocking_credit_state /= No_Blocking_Credit then
      raise Program_Error with "Session: duplicate blocking-credit waiter";
    end if;
    node.blocking_credit_previous := self.blocking_credit_tail;
    node.blocking_credit_next := 0;
    node.blocking_credit_state := Waiting_Blocking_Credit;
    if self.blocking_credit_tail = 0 then self.blocking_credit_head := index;
    else
      self.targeted_work(Window_Targeted_Work_Node_Index(self.blocking_credit_tail))
        .blocking_credit_next := index;
    end if;
    self.blocking_credit_tail := index;
    self.blocking_work_waiting := self.blocking_work_waiting + 1;
  end append_window_credit_waiter_locked;

  procedure reserve_window_credit_waiters_locked
    (self : in out Context; wakes : in out Blocking_Credit_Wake_Batch)
  is
    cursor : Optional_Window_Targeted_Work_Node_Index := self.blocking_credit_head;
  begin
    if self.blocking_work_closed or else self.is_finalizing or else
       self.init_phase /= Running or else not self.control_ingress_open
    then return; end if;
    -- At most ten reserved nodes can precede the next waiting Window.
    while cursor /= 0 and then self.blocking_work_outstanding +
      self.blocking_work_reserved < BLOCKING_WORK_CAPACITY
    loop
      declare
        node : Window_Targeted_Work_Entry renames
          self.targeted_work(Window_Targeted_Work_Node_Index(cursor));
      begin
        case node.blocking_credit_state is
          when Waiting_Blocking_Credit =>
            if self.blocking_work_waiting = 0 then
              raise Program_Error with "Session: blocking-credit waiter count underflow";
            end if;
            node.blocking_credit_state := Reserved_Blocking_Credit;
            self.blocking_work_waiting := self.blocking_work_waiting - 1;
            self.blocking_work_reserved := self.blocking_work_reserved + 1;
            append_credit_wake(wakes, node.blocking_credit_identity);
          when Reserved_Blocking_Credit => null;
          when No_Blocking_Credit =>
            raise Program_Error with "Session: unowned node in blocking-credit FIFO";
        end case;
        cursor := node.blocking_credit_next;
      end;
    end loop;
  end reserve_window_credit_waiters_locked;

  function fence_window_blocking_credit_identity
    (self : in out Context; identity : Guiyom.Window_Identity) return Boolean
  is
    wakes : Blocking_Credit_Wake_Batch(BLOCKING_WORK_CAPACITY);
    current : Boolean;
  begin
    self.blocking_work_mutex.lock;
    begin
      current := prepare_window_credit_identity_locked
        (self, blocking_credit_node_index(identity), identity);
      reserve_window_credit_waiters_locked(self, wakes);
    exception
      when others =>
        self.blocking_work_mutex.unlock;
        deliver_window_credit_wakes(self, wakes);
        raise;
    end;
    self.blocking_work_mutex.unlock;
    deliver_window_credit_wakes(self, wakes);
    return current;
  end fence_window_blocking_credit_identity;

  function request_window_blocking_credit
    (self : in out Context; identity : Guiyom.Window_Identity) return Boolean
  is
    index : constant Window_Targeted_Work_Node_Index := blocking_credit_node_index(identity);
    wakes : Blocking_Credit_Wake_Batch(BLOCKING_WORK_CAPACITY);
    accepted : Boolean := False;
  begin
    self.blocking_work_mutex.lock;
    begin
      if not self.is_finalizing and then self.init_phase = Running and then
         self.control_ingress_open and then
         prepare_window_credit_identity_locked(self, index, identity)
      then
        accepted := True;
        if self.blocking_work_closed then
          append_credit_wake(wakes, identity);
        else
          case self.targeted_work(index).blocking_credit_state is
            when No_Blocking_Credit => append_window_credit_waiter_locked(self, index);
            when Waiting_Blocking_Credit => null;
            when Reserved_Blocking_Credit => append_credit_wake(wakes, identity);
          end case;
          reserve_window_credit_waiters_locked(self, wakes);
        end if;
      end if;
    exception
      when others =>
        self.blocking_work_mutex.unlock;
        deliver_window_credit_wakes(self, wakes);
        raise;
    end;
    self.blocking_work_mutex.unlock;
    deliver_window_credit_wakes(self, wakes);
    return accepted;
  end request_window_blocking_credit;

  procedure cancel_window_blocking_credit
    (self : in out Context; identity : Guiyom.Window_Identity)
  is
    index : constant Window_Targeted_Work_Node_Index := blocking_credit_node_index(identity);
    wakes : Blocking_Credit_Wake_Batch(BLOCKING_WORK_CAPACITY);
  begin
    self.blocking_work_mutex.lock;
    begin
      if self.targeted_work(index).blocking_credit_identity = identity then
        unlink_window_credit_locked(self, index);
      end if;
      reserve_window_credit_waiters_locked(self, wakes);
    exception
      when others =>
        self.blocking_work_mutex.unlock;
        deliver_window_credit_wakes(self, wakes);
        raise;
    end;
    self.blocking_work_mutex.unlock;
    deliver_window_credit_wakes(self, wakes);
  end cancel_window_blocking_credit;

  procedure claim_window_blocking_credit
    (self : in out Context; identity : Guiyom.Window_Identity;
     credit : not null access Boolean; blocking_closed : out Boolean)
  is
    index : constant Window_Targeted_Work_Node_Index := blocking_credit_node_index(identity);
  begin
    credit.all := False;
    self.blocking_work_mutex.lock;
    begin
      blocking_closed := self.blocking_work_closed;
      if not blocking_closed and then
         self.targeted_work(index).blocking_credit_identity = identity and then
         self.targeted_work(index).blocking_credit_state = Reserved_Blocking_Credit
      then
        if self.blocking_work_reserved = 0 then
          raise Program_Error with "Session: claimed credit was not reserved";
        end if;
        unlink_window_credit_locked(self, index, release_reservation => False);
        self.blocking_work_frames := self.blocking_work_frames + 1;
        credit.all := True;
      end if;
    exception when others => self.blocking_work_mutex.unlock; raise; end;
    self.blocking_work_mutex.unlock;
  end claim_window_blocking_credit;

  procedure settle_window_blocking_credit
    (self : in out Context; credit : not null access Boolean)
  is
    wakes : Blocking_Credit_Wake_Batch(BLOCKING_WORK_CAPACITY);
  begin
    if not credit.all then return; end if;
    self.blocking_work_mutex.lock;
    begin
      if self.blocking_work_reserved = 0 or else self.blocking_work_frames = 0 then
        raise Program_Error with "Session: unowned processing-frame credit";
      end if;
      self.blocking_work_reserved := self.blocking_work_reserved - 1;
      self.blocking_work_frames := self.blocking_work_frames - 1;
      credit.all := False;
      reserve_window_credit_waiters_locked(self, wakes);
    exception
      when others =>
        self.blocking_work_mutex.unlock;
        deliver_window_credit_wakes(self, wakes);
        raise;
    end;
    self.blocking_work_mutex.unlock;
    deliver_window_credit_wakes(self, wakes);
  end settle_window_blocking_credit;

  procedure close_blocking_work_admission_locked
    (self : in out Context; wakes : in out Blocking_Credit_Wake_Batch;
     status : out Clair.Status.Code)
  is
    index : Window_Targeted_Work_Node_Index;
  begin
    self.blocking_work_closed := True;
    -- All earlier wakes in this lock interval name nodes still in this FIFO.
    -- Replace them with exactly one terminal wake per node, never frame credits.
    wakes.count := 0;
    while self.blocking_credit_head /= 0 loop
      index := Window_Targeted_Work_Node_Index(self.blocking_credit_head);
      append_credit_wake(wakes, self.targeted_work(index).blocking_credit_identity);
      unlink_window_credit_locked(self, index);
    end loop;
    status := Clair.Status.OK;
    if self.blocking_worker_pool_initialized and then
       Blocking_Workers.is_accepting(self.blocking_worker_pool)
    then
      status := Blocking_Workers.begin_shutdown(self.blocking_worker_pool);
    end if;
  end close_blocking_work_admission_locked;

  procedure close_blocking_work_admission (self : in out Context) is
    wakes : Blocking_Credit_Wake_Batch(Guiyom.MAX_WINDOW_HANDLES);
    status : Clair.Status.Code := Clair.Status.OK;
  begin
    self.blocking_work_mutex.lock;
    begin
      close_blocking_work_admission_locked(self, wakes, status);
    exception
      when others =>
        self.blocking_work_mutex.unlock;
        deliver_window_credit_wakes(self, wakes);
        raise;
    end;
    self.blocking_work_mutex.unlock;
    deliver_window_credit_wakes(self, wakes);
    if status /= Clair.Status.OK then
      raise Program_Error with "Session: blocking admission shutdown failed";
    end if;
  end close_blocking_work_admission;

  procedure settle_terminal_blocking_work
    (job : in out Blocking_Work_Job; failed : Boolean)
  is
    owner : constant Context_Access := job.owner;
    wakes : Blocking_Credit_Wake_Batch(BLOCKING_WORK_CAPACITY);
    hook : Blocking_Work_Settled_Test_Hook := null;
  begin
    if owner = null or else job.item = null or else job.ownership /= Owned_Work then
      raise Program_Error with "Session: terminal work has no owned item";
    end if;
    -- Every resource callback has finished. The original admission stays
    -- counted until freeing the empty transport succeeds.
    job.ownership := Quarantined_Work;
    Free_Blocking_Work_Item(job.item);
    owner.blocking_work_mutex.lock;
    begin
      if owner.blocking_work_outstanding = 0 then
        raise Program_Error with "Session: terminal admission underflow";
      end if;
      owner.blocking_work_outstanding := owner.blocking_work_outstanding - 1;
      job.owner := null;
      if failed then
        job.ownership := Settled_Failed_Work;
        owner.blocking_work_failure_pending := True;
      else
        job.ownership := Transferred_Work;
      end if;
      hook := owner.blocking_work_after_settle_for_test;
      reserve_window_credit_waiters_locked(owner.all, wakes);
    exception
      when others =>
        owner.blocking_work_mutex.unlock;
        deliver_window_credit_wakes(owner.all, wakes);
        raise;
    end;
    owner.blocking_work_mutex.unlock;
    deliver_window_credit_wakes(owner.all, wakes);
    if hook /= null then hook.all; end if;
  end settle_terminal_blocking_work;

  procedure remember_blocking_hint_failure
    (self : in out Context; status : Clair.Status.Code) is
  begin
    self.blocking_work_mutex.lock;
    self.blocking_work_failure_pending := True;
    self.blocking_work_mutex.unlock;
    -- Preserve the first internal failure category in the existing bounded
    -- lifecycle diagnostic owner; it is not an ordinary callback failure.
    note_lifecycle_failure_status(self, status);
  exception
    -- A readiness diagnostic must not unwind across already-transferred Work.
    when others => null;
  end remember_blocking_hint_failure;

  procedure deliver_window_credit_wakes
    (self : in out Context; wakes : Blocking_Credit_Wake_Batch) is
  begin
    for index in 1 .. wakes.count loop
      begin
        if not request_window_visual_opportunity(self, wakes.identities(index)) then
          -- Lifecycle teardown owns cancellation after its admission gate.
          null;
        end if;
      exception
        when others => remember_blocking_hint_failure(self, Clair.Status.CONTRACT_VIOLATION);
      end;
    end loop;
  end deliver_window_credit_wakes;

  procedure execute_blocking_work (job : in out Blocking_Work_Job) is
    transferred : Boolean := False;
    cancellation_attempted : Boolean := False;
    pending : Boolean := False;
    procedure cancel_owned_item is
    begin
      cancellation_attempted := True;
      job.item.all.cancel_blocking_continuation;
    exception
      when others => job.ownership := Quarantined_Work; raise;
    end cancel_owned_item;
  begin
    if job.item = null or else job.owner = null or else job.ownership /= Owned_Work then
      raise Program_Error with "Session: blocking job has no owned item";
    end if;
    job.item.all.run_blocking;
    job.item.all.query_blocking_continuation(pending);
    if pending then
      continue_blocking_work(job.owner.all, job, transferred);
      if transferred then return; end if;
      cancel_owned_item;
    end if;
    settle_terminal_blocking_work(job, failed => False);
  exception
    when others =>
      if job.ownership = Owned_Work and then job.item /= null and then
         not cancellation_attempted
      then
        begin cancel_owned_item; exception when others => null; end;
      end if;
      if job.ownership = Owned_Work and then job.item /= null then
        begin settle_terminal_blocking_work(job, failed => True);
        exception when others => null; end;
      end if;
      if job.ownership = Quarantined_Work and then job.owner /= null then
        begin close_blocking_work_admission(job.owner.all);
        exception when others => null; end;
      end if;
      raise;
  end execute_blocking_work;

  procedure drain_blocking_work_locked
    (self : in out Context; callback_failed : in out Boolean)
  is
    job : Blocking_Work_Job;
    callback_status : Clair.Status.Code;
    available : Boolean;
    status : Clair.Status.Code;
  begin
    callback_failed := callback_failed or self.blocking_work_failure_pending;
    self.blocking_work_failure_pending := False;
    if not self.blocking_worker_pool_initialized then return; end if;
    for ignored in 1 .. BLOCKING_COMPLETION_BUDGET loop
      pragma Unreferenced(ignored);
      status := Blocking_Workers.try_take_completed
        (self => self.blocking_worker_pool, job => job,
         callback_status => callback_status, available => available);
      if status /= Clair.Status.OK then
        raise Program_Error with "Session: blocking completion drain failed";
      end if;
      exit when not available;
      case job.ownership is
        when Owned_Work =>
          raise Program_Error with "Session: unsettled owned blocking completion";
        when Transferred_Work | Settled_Failed_Work =>
          if job.item /= null or else job.owner /= null then
            raise Program_Error with "Session: settled marker retained ownership";
          end if;
        when Quarantined_Work =>
          if job.item = null or else job.owner /= self'Unchecked_Access or else
             self.blocking_work_quarantined >= self.blocking_work_outstanding or else
             not self.blocking_work_closed
          then
            raise Program_Error with "Session: invalid blocking cleanup quarantine";
          end if;
          self.blocking_work_quarantined := self.blocking_work_quarantined + 1;
          self.blocking_work_quarantine(self.blocking_work_quarantined) := job.item;
          job.item := null;
          callback_failed := True;
      end case;
      if job.ownership /= Settled_Failed_Work and then callback_status /= Clair.Status.OK then
        callback_failed := True;
      end if;
    end loop;
  end drain_blocking_work_locked;

  procedure continue_blocking_work
    (self        : in out Context;
     job         : in out Blocking_Work_Job;
     transferred : out Boolean)
  is
    callback_failed : Boolean := False;
    accepted : Boolean := False;
    status : Clair.Status.Code;
  begin
    transferred := False;
    self.blocking_work_mutex.lock;
    begin
      if not self.blocking_worker_pool_initialized or else
         job.ownership /= Owned_Work or else job.item = null or else
         job.owner /= self'Unchecked_Access or else
         self.blocking_work_outstanding = 0
      then
        raise Program_Error with
          "Guiyom.Session: blocking continuation lost its admission";
      end if;
      -- Retire completed handoff markers before adding another quantum. The
      -- same logical admission survives; no Widget callback runs under this lock.
      drain_blocking_work_locked (self, callback_failed);
      if callback_failed or else self.blocking_work_quarantined /= 0 then
        raise Program_Error with
          "Guiyom.Session: previous blocking work item failed";
      end if;
      if not self.blocking_work_closed and then
         not self.is_finalizing and then self.init_phase = Running and then
         self.control_ingress_open and then
         Blocking_Workers.is_accepting (self.blocking_worker_pool)
      then
        -- At most CAPACITY logical items exist, and this item is running.
        -- Therefore at most CAPACITY-1 other items can occupy the pending queue.
        status := Blocking_Workers.submit
          (self.blocking_worker_pool, job, accepted);
        if status /= Clair.Status.OK or else not accepted then
          raise Program_Error with
            "Guiyom.Session: reserved blocking continuation capacity unavailable";
        end if;
        job.item := null;
        job.owner := null;
        job.ownership := Transferred_Work;
        transferred := True;
      end if;
    exception
      when others =>
        self.blocking_work_mutex.unlock;
        raise;
    end;
    self.blocking_work_mutex.unlock;
  end continue_blocking_work;

  function submit_blocking_work_common
    (self : in out Context;
     item : in out Guiyom.Session_Internals.Blocking_Work_Item_Access;
     credit : not null access Boolean; use_reserved : Boolean;
     accepted : out Boolean) return Clair.Status.Code
  is
    callback_failed : Boolean := False;
    status : Clair.Status.Code := Clair.Status.OK;
    must_close : Boolean := False;
    wakes : Blocking_Credit_Wake_Batch(BLOCKING_WORK_CAPACITY);
  begin
    if item = null or else (use_reserved and then not credit.all) then
      raise Program_Error with "Session: blocking submission lost caller ownership";
    end if;
    accepted := False;
    self.blocking_work_mutex.lock;
    begin
      drain_blocking_work_locked(self, callback_failed);
      if callback_failed or else self.blocking_work_quarantined /= 0 then
        raise Program_Error with "Guiyom.Session: previous blocking work item failed";
      end if;
      reserve_window_credit_waiters_locked(self, wakes);
      if self.blocking_work_closed or else self.is_finalizing or else
         self.init_phase /= Running or else not self.control_ingress_open
      then
        status := Clair.Status.INVALID_STATE;
      elsif use_reserved or else self.blocking_work_outstanding +
        self.blocking_work_reserved < BLOCKING_WORK_CAPACITY
      then
        if use_reserved and then
           (self.blocking_work_reserved = 0 or else self.blocking_work_frames = 0)
        then
          raise Program_Error with "Session: reserved submission lost counted credit";
        end if;
        if not self.blocking_worker_pool_initialized then
          status := Blocking_Workers.initialize
            (self => self.blocking_worker_pool, worker_count => BLOCKING_WORKER_COUNT,
             pending_capacity => BLOCKING_WORK_CAPACITY);
          if status = Clair.Status.OK then
            self.blocking_worker_pool_initialized := True;
          end if;
        end if;
        if status = Clair.Status.OK then
          if not Blocking_Workers.is_accepting(self.blocking_worker_pool) then
            -- No Work transfers on this branch. The outside-lock terminal
            -- owner uses its larger batch to cancel every remaining waiter.
            must_close := True;
            status := Clair.Status.INVALID_STATE;
          else
            if self.blocking_work_outstanding + self.blocking_work_reserved > BLOCKING_WORK_CAPACITY then
              raise Program_Error with "Session: blocking admission conservation failed";
            end if;
            status := Blocking_Workers.submit
              (self.blocking_worker_pool,
               (item => item, owner => self'Unchecked_Access, ownership => Owned_Work),
               accepted);
            if status = Clair.Status.OK and then accepted then
              self.blocking_work_outstanding := self.blocking_work_outstanding + 1;
              if use_reserved then
                self.blocking_work_reserved := self.blocking_work_reserved - 1;
                self.blocking_work_frames := self.blocking_work_frames - 1;
                credit.all := False;
              end if;
              item := null;
            elsif use_reserved and then status = Clair.Status.OK then
              raise Program_Error with "Session: real reserved executor capacity unavailable";
            end if;
          end if;
        end if;
      end if;
    exception
      when others =>
        self.blocking_work_mutex.unlock;
        deliver_window_credit_wakes(self, wakes);
        raise;
    end;
    self.blocking_work_mutex.unlock;
    if must_close then close_blocking_work_admission(self); end if;
    -- Non-raising after ownership transfer: Ada in-out scalars copy back only
    -- through normal return. Hints never revoke the already-owned work.
    deliver_window_credit_wakes(self, wakes);
    return status;
  end submit_blocking_work_common;

  function submit_blocking_work
    (self : in out Context;
     item : in out Guiyom.Session_Internals.Blocking_Work_Item_Access;
     accepted : out Boolean) return Clair.Status.Code
  is
    credit : aliased Boolean := False;
  begin
    return submit_blocking_work_common(self, item, credit'Access, False, accepted);
  end submit_blocking_work;

  function submit_reserved_blocking_work
    (self : in out Context;
     item : in out Guiyom.Session_Internals.Blocking_Work_Item_Access;
     credit : not null access Boolean; accepted : out Boolean) return Clair.Status.Code is
  begin
    return submit_blocking_work_common(self, item, credit, True, accepted);
  end submit_reserved_blocking_work;

  procedure shutdown_blocking_work (self : in out Context)
  is
    callback_failed : Boolean := False;
    idle            : Boolean := False;
    status          : Clair.Status.Code;
  begin
    close_blocking_work_admission(self);
    self.blocking_work_mutex.lock;
    begin
      if not self.blocking_worker_pool_initialized then
        if self.blocking_work_reserved /= 0 or else self.blocking_work_frames /= 0 then
          raise Program_Error with "Session: shutdown retained frame credits";
        end if;
        self.blocking_work_mutex.unlock;
        return;
      end if;

      status := Blocking_Workers.begin_shutdown (self.blocking_worker_pool);
      if status /= Clair.Status.OK then
        raise Program_Error with
          "Guiyom.Session: blocking work shutdown failed";
      end if;
    exception
      when others =>
        self.blocking_work_mutex.unlock;
        raise;
    end;
    self.blocking_work_mutex.unlock;

    loop
      self.blocking_work_mutex.lock;
      begin
        drain_blocking_work_locked (self, callback_failed);
        idle := Blocking_Workers.is_idle (self.blocking_worker_pool) and then
          Blocking_Workers.completed_count (self.blocking_worker_pool) = 0;
        if idle then
          if self.blocking_work_outstanding /= 0 or else
             self.blocking_work_reserved /= 0 or else self.blocking_work_frames /= 0
          then
            raise Program_Error with
              "Guiyom.Session: blocking shutdown retained logical work";
          end if;
          status := Blocking_Workers.finalize (self.blocking_worker_pool);
          if status /= Clair.Status.OK then
            raise Program_Error with
              "Guiyom.Session: blocking work finalization failed";
          end if;
          self.blocking_worker_pool_initialized := False;
        end if;
      exception
        when others =>
          self.blocking_work_mutex.unlock;
          raise;
      end;
      self.blocking_work_mutex.unlock;

      exit when idle;
      delay 0.001;
    end loop;

    if callback_failed then
      note_lifecycle_failure_status (self, Clair.Status.CALLBACK_FAILED);
      self.teardown_error_pending := True;
    end if;
  end shutdown_blocking_work;

  function try_begin_maintenance_operation
    (self                   : in out Context;
     request_rearm_on_busy : Boolean) return Boolean;

  procedure finish_maintenance_operation
    (self           : in out Context;
     rearm_required : Boolean;
     allow_rearm    : Boolean);

  procedure note_lifecycle_failure_status
    (object : in out Context;
     status : Clair.Status.Code) is
  begin
    if status = Clair.Status.OK then
      return;
    end if;

    object.window_finalize_mutex.lock;
    begin
      if object.lifecycle_failure_status = Clair.Status.OK then
        object.lifecycle_failure_status := status;
      end if;
    exception
      when others =>
        object.window_finalize_mutex.unlock;
        raise;
    end;
    object.window_finalize_mutex.unlock;
  end note_lifecycle_failure_status;

  procedure assert_lifecycle_combination_locked (object : Context) is
  begin
    pragma assert
      (not (object.finalize_operation_active and
            object.initialization_operation_active));

    case object.lifecycle_state is
      when Session_Closed =>
        pragma assert
          (object.teardown_mode = No_Teardown and then
           object.next_teardown_step = Teardown_Completed and then
           not object.finalize_operation_active and then
           not object.is_finalizing);
        if not object.initialization_operation_active then
          pragma assert
            (object.init_phase = Uninitialized and then
             not object.is_initialized and then
             object.runtime_owner = null and then
             not Guiyom.Runtime.is_active (object.runtime_lease) and then
             not object.owns_default_runtime and then
             Guiyom.Default_Runtime.is_empty
               (object.default_runtime_owner));
        end if;

      when Session_Open =>
        pragma assert
          (object.teardown_mode = No_Teardown and then
           object.next_teardown_step = Teardown_Completed and then
           not object.initialization_operation_active and then
           object.init_phase = Running and then
           object.is_initialized);

      when Session_Closing =>
        pragma assert
          (object.teardown_mode /= No_Teardown and then
           not object.initialization_operation_active);

      when Session_Quarantined =>
        pragma assert
          (object.teardown_mode /= No_Teardown and then
           object.is_finalizing and then
           not object.initialization_operation_active);
    end case;
  end assert_lifecycle_combination_locked;

  package Seq_Ops is new System.Atomic_Operations.Modular_Arithmetic
    (atomic_type => Atomic_Sequence);

  protected body Recovery_Publish_Test_Gate is

    procedure reset is
    begin
      pause_requested        := False;
      paused                 := False;
      finalization_requested := False;
    end reset;

    procedure request_pause is
    begin
      pause_requested := True;
      paused          := False;
    end request_pause;

    procedure arrive_before_publish (must_wait : out Boolean) is
    begin
      paused    := pause_requested;
      must_wait := pause_requested;
    end arrive_before_publish;

    entry wait_until_paused when paused is
    begin
      null;
    end wait_until_paused;

    entry wait_until_resumed when not pause_requested is
    begin
      null;
    end wait_until_resumed;

    procedure resume is
    begin
      pause_requested := False;
      paused          := False;
    end resume;

    procedure note_finalization_requested is
    begin
      finalization_requested := True;
    end note_finalization_requested;

    entry wait_until_finalization_requested when finalization_requested is
    begin
      null;
    end wait_until_finalization_requested;

  end Recovery_Publish_Test_Gate;

  protected body Terminal_Authority_Operation_Gate is

    procedure reset is
    begin
      if count /= 0 then
        raise Program_Error with
          "Guiyom.Session: terminal authority operation remains active";
      end if;
    end reset;

    procedure begin_operation is
    begin
      if count = Natural'last then
        raise Program_Error with
          "Guiyom.Session: terminal authority operation count exhausted";
      end if;
      count := count + 1;
    end begin_operation;

    procedure finish_operation is
    begin
      if count = 0 then
        raise Program_Error with
          "Guiyom.Session: terminal authority operation underflow";
      end if;
      count := count - 1;
    end finish_operation;

    function active_count return Natural is
    begin
      return count;
    end active_count;

    entry wait_until_idle when count = 0 is
    begin
      null;
    end wait_until_idle;

  end Terminal_Authority_Operation_Gate;

  procedure clear_typography_layout_bindings (object : in out Context);

  procedure reset_maintenance_state (object : in out Context);

  procedure reset_window_targeted_work_state (object : in out Context);

  package Widget_GC is
    procedure enqueue
      (self   : in out Widget_GC_Context;
       widget : Guiyom.Widget.Widget_Access;
       transferred : access Boolean := null);

    procedure process_gc (self : in out Widget_GC_Context);

    procedure flush_all (self : in out Widget_GC_Context);

    procedure require_quiescent (self : in out Widget_GC_Context);

    function pending_count (self : in out Widget_GC_Context) return Natural;
  end Widget_GC;

  package body Widget_GC is

    -- Includes the current tail until it stops borrowing this owner. During
    -- accepted requeue it may coexist briefly with the new pending entry.
    function work_count_locked (self : Widget_GC_Context) return Natural is
    begin
      return Natural(self.pending.length) + self.processing_left +
        (if self.current = null then 0 else 1);
    end work_count_locked;

    procedure enqueue
      (self   : in out Widget_GC_Context;
       widget : Guiyom.Widget.Widget_Access;
       transferred : access Boolean := null) is
    begin
      if widget = null then
        return;
      end if;

      self.mutex.lock;
      begin
        if self.failure_for_test = Before_GC_Append then
          self.failure_for_test := No_GC_Failure;
          raise Program_Error with "Guiyom.Session: injected pre-append reclaim failure";
        end if;
        if work_count_locked (self) = Natural'Last then
          raise Program_Error with "Guiyom.Session: Widget GC work limit";
        end if;
        self.pending.append (widget);
        if transferred /= null then
          transferred.all := True;
        end if;
        if self.failure_for_test = After_GC_Transfer then
          self.failure_for_test := No_GC_Failure;
          raise Program_Error with "Guiyom.Session: injected post-transfer reclaim failure";
        end if;
      exception
        when others =>
          self.mutex.unlock;
          raise;
      end;
      self.mutex.unlock;
    end enqueue;

    procedure process_gc (self : in out Widget_GC_Context)
    is
      target : Guiyom.Widget.Widget_Access;
    begin
      self.mutex.lock;
      begin
        if self.draining then
          raise Program_Error with "Guiyom.Session: Widget GC drain is active";
        elsif self.faulted then
          if Ada.Exceptions.Exception_Identity (self.failure) =
             Ada.Exceptions.Null_Id
          then
            raise Program_Error with "Guiyom.Session: Widget GC fault remains owned";
          end if;
          Ada.Exceptions.Reraise_Occurrence (self.failure);
        end if;
        if self.current = null and then self.processing_left = 0 then
          Widget_GC_Vectors.move
            (target => self.processing, source => self.pending);
          self.processing_left := Natural(self.processing.length);
          self.processing_next := 1;
        end if;
        self.draining := True;
      exception
        when others => self.mutex.unlock; raise;
      end;
      self.mutex.unlock;

      begin
        loop
          self.mutex.lock;
          begin
            if self.current = null then
              if self.processing_left = 0 then
                self.draining := False;
                self.mutex.unlock;
                return;
              end if;
              target := self.processing.element (self.processing_next);
              if target = null then
                raise Program_Error with "Guiyom.Session: empty GC batch obligation";
              end if;
              -- Replace performs its bounds/tamper checks before the scalar
              -- store; every following assignment has prechecked capacity.
              self.processing.replace_element (self.processing_next, null);
              self.current := target;
              self.current_consumed := False;
              self.processing_left := self.processing_left - 1;
              if self.processing_left /= 0 then
                self.processing_next := self.processing_next + 1;
              end if;
            end if;
          exception
            when others => self.mutex.unlock; raise;
          end;
          self.mutex.unlock;

          Guiyom.Widget.reclaim_storage_from_session_gc
            (self.current, self.current_consumed'access);
          if not self.current_consumed then
            raise Program_Error with "Guiyom.Session: GC current hold was not settled";
          end if;
          self.mutex.lock;
          self.current := null;
          self.current_consumed := False;
          self.mutex.unlock;
        end loop;
      exception
        when primary : others =>
          -- The receipt is owned by this limited Context, not an access formal
          -- copied back only on normal return. Never resurrect a consumed hold.
          begin
            self.mutex.lock;
            if self.current /= null and then self.current_consumed then
              self.current := null;
              self.current_consumed := False;
            else
              self.faulted := True;
              begin
                Ada.Exceptions.Save_Occurrence (self.failure, primary);
              exception
                when others => null; -- Remains faulted even if saving fails.
              end;
            end if;
            self.draining := False;
            self.mutex.unlock;
          exception
            when secondary : others =>
              begin
                Clair.Log.error ("Widget GC failure settlement: " &
                  Ada.Exceptions.Exception_Information (secondary));
              exception
                when others => null;
              end;
          end;
          raise;
      end;
    end process_gc;

    procedure require_quiescent (self : in out Widget_GC_Context) is
    begin
      self.mutex.lock;
      begin
        if self.draining or else self.faulted or else
           work_count_locked (self) /= 0
        then
          raise Program_Error with
            "Guiyom.Session: Widget GC still owns outstanding work";
        end if;
      exception
        when others => self.mutex.unlock; raise;
      end;
      self.mutex.unlock;
    end require_quiescent;

    procedure flush_all (self : in out Widget_GC_Context) is
    begin
      process_gc (self);

      require_quiescent (self);
    end flush_all;

    function pending_count (self : in out Widget_GC_Context) return Natural
    is
      result : Natural;
    begin
      self.mutex.lock;
      begin
        result := work_count_locked (self);
      exception
        when others =>
          self.mutex.unlock;
          raise;
      end;
      self.mutex.unlock;
      return result;
    end pending_count;

  end Widget_GC;

  POLLIN : constant Integer := 1;

  -----------------------------------------------------------------------------
  -- FFI Callbacks for Dependency Inversion (DIP) with the Renderer backend.
  -----------------------------------------------------------------------------
  procedure cb_renderer_handoff_available
    (user_data     : System.Address;
     target_handle : Guiyom.Window_Handle);

  procedure cb_render
    (user_data     : System.Address;
     handle        : Guiyom.Window_Handle;
     target_width  : Integer;
     target_height : Integer;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     batch         : access constant Guiyom.Render_Commands.Batch;
     idx           : Guiyom.Frame_Index);

  procedure cb_render
    (user_data     : System.Address;
     handle        : Guiyom.Window_Handle;
     target_width  : Integer;
     target_height : Integer;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     batch         : access constant Guiyom.Render_Commands.Batch;
     idx           : Guiyom.Frame_Index)
  is
    ctx   : constant Context_Access := to_context (user_data);
    disp  : constant access Guiyom.Display.Context'class :=
      get_display (ctx.all);
    lease : Guiyom.Display.Resource_Lease;
    accepted       : Boolean;
    committed      : Boolean;
    target_ready   : Boolean;
    retry_requested : Boolean;
    retry_capacity : Boolean;
    capacity_grant_pending : Boolean := False;
    target_generation : Guiyom.Renderer.Render_Target_Generation;

    procedure abandon_capacity_grant is
    begin
      if not capacity_grant_pending then
        return;
      elsif ctx.raster_budget = null then
        raise Program_Error with
          "Guiyom.Session: raster capacity grant has no Runtime owner";
      end if;

      Guiyom.Raster_Allocation.abandon_wait
        (ctx.raster_budget, ctx.raster_budget_waiter);
      capacity_grant_pending := False;
    end abandon_capacity_grant;

    function await_raster_capacity return Boolean is
    begin
      if ctx.raster_budget = null then
        raise Program_Error with
          "Guiyom.Session: raster capacity wait has no Runtime owner";
      end if;

      if ctx.renderer_stop_requested or else ctx.is_finalizing then
        Guiyom.Raster_Allocation.cancel_wait
          (ctx.raster_budget, ctx.raster_budget_waiter);
      end if;

      if not Guiyom.Raster_Allocation.wait_for_capacity
        (ctx.raster_budget, ctx.raster_budget_waiter)
      then
        return False;
      end if;

      capacity_grant_pending := True;
      if ctx.renderer_stop_requested or else ctx.is_finalizing then
        abandon_capacity_grant;
        return False;
      end if;
      return True;
    end await_raster_capacity;
  begin
    if batch = null or else
       ctx.renderer_stop_requested or else
       ctx.is_finalizing
    then
      return;
    end if;

    -- A temporary Runtime-budget rejection does not consume the already
    -- submitted immutable renderer job. Release the Display resource lease,
    -- wait on the exact Session waiter, then retry this same job. This
    -- preserves the Window/LCBS paint publication without manufacturing a
    -- second repaint obligation or polling.
    loop
      if ctx.renderer_stop_requested or else ctx.is_finalizing then
        abandon_capacity_grant;
        return;
      end if;

      accepted         := False;
      committed        := False;
      target_ready     := False;
      retry_requested  := False;
      retry_capacity   := False;
      target_generation :=
        Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;

      disp.acquire_resource_lease (handle, lease);
      if not Guiyom.Display.is_valid (lease) then
        abandon_capacity_grant;
        return;
      end if;

      begin
        Guiyom.Display.begin_renderer_frame
          (lease                  => lease,
           buffer_idx             => idx,
           configuration_revision => configuration_revision,
           accepted               => accepted);
        if not accepted then
          Guiyom.Display.release (lease);
          abandon_capacity_grant;
          return;
        end if;

        Guiyom.Display.resize_renderer_if_needed
          (lease  => lease,
           width  => target_width,
           height => target_height,
           ready  => target_ready);

        -- If this iteration consumed the provisional grant, the waiter is
        -- already Idle; otherwise the request became obsolete or recovery is
        -- presentation-blocked, so return the unused grant before leaving.
        abandon_capacity_grant;

        if not target_ready then
          -- Target recovery is blocked by an already-admitted presentation.
          -- Display owns the retry fact until that guard is released.
          Guiyom.Display.request_renderer_retry
            (lease, configuration_revision, retry_requested);
          Guiyom.Display.release (lease);
          if retry_requested then
            disp.request_window_redraw (handle);
          end if;
          return;
        end if;

        Guiyom.Display.draw_renderer_batch
          (lease             => lease,
           batch             => batch.all,
           idx               => idx,
           target_generation => target_generation);

        Guiyom.Display.commit_renderer_frame
          (lease                  => lease,
           buffer_idx             => idx,
           configuration_revision => configuration_revision,
           target_generation      => target_generation,
           committed              => committed);

        if committed then
          disp.commit_present_buffer (handle, idx);
        end if;
      exception
        when Guiyom.Raster_Allocation.Budget_Exhausted =>
          Guiyom.Display.release (lease);
          retry_capacity := await_raster_capacity;

        when Guiyom.Raster_Allocation.Budget_Limit_Exceeded =>
          Guiyom.Display.release (lease);
          abandon_capacity_grant;
          raise;

        when Storage_Error =>
          abandon_capacity_grant;
          -- At most one automatic retry is armed for the configuration that is
          -- still current when the allocation failure is observed. A newer
          -- configuration already owns its own render opportunity.
          Guiyom.Display.request_renderer_retry
            (lease, configuration_revision, retry_requested);

          Guiyom.Display.release (lease);
          if retry_requested then
            disp.request_window_redraw (handle);
          end if;
          raise;

        when others =>
          Guiyom.Display.release (lease);
          abandon_capacity_grant;
          raise;
      end;

      if not retry_capacity then
        if Guiyom.Display.is_valid (lease) then
          Guiyom.Display.release (lease);
        end if;
        return;
      end if;
      -- The Budget_Exhausted path already released the lease. Retry the same
      -- immutable job only after exact capacity grant.
    end loop;
  end cb_render;

  function get_runtime_display_factory (object : Context)
  return Guiyom.Display_Factory.Factory_Access is
  begin
    if object.runtime_owner = null then
      return null;
    end if;

    return Guiyom.Display_Factory.from_provider
      (Guiyom.Runtime.get_display_provider (object.runtime_owner.all));
  end get_runtime_display_factory;

  function get_session_renderer_factory (object : Context)
  return Guiyom.Renderer_Factory.Factory_Access
  is
    graphics : Guiyom.Graphics_Provider.Provider_Access;
  begin
    if object.runtime_owner = null then
      return null;
    end if;

    graphics := Guiyom.Runtime.get_graphics_provider (object.runtime_owner.all);
    if graphics = null then
      return null;
    end if;

    return Guiyom.Renderer_Factory.from_provider (graphics);
  end get_session_renderer_factory;

  function get_session_text_layout_factory (object : Context)
  return Guiyom.Text_Layout_Factory.Factory_Access
  is
    provider : Guiyom.Text_Layout_Provider.Provider_Access;
  begin
    if object.runtime_owner = null then
      return null;
    end if;

    provider :=
      Guiyom.Runtime.get_text_layout_provider (object.runtime_owner.all);
    if provider = null then
      return null;
    end if;

    return Guiyom.Text_Layout_Factory.from_provider (provider);
  end get_session_text_layout_factory;

  function get_session_image_resource_factory (object : Context)
  return Guiyom.Image_Resource_Factory.Factory_Access
  is
    provider : Guiyom.Graphics_Provider.Provider_Access;
  begin
    if object.runtime_owner = null then
      return null;
    end if;

    provider := Guiyom.Runtime.get_graphics_provider (object.runtime_owner.all);
    if provider = null then
      return null;
    end if;

    return Guiyom.Image_Resource_Factory.from_provider (provider);
  end get_session_image_resource_factory;

  procedure free_display_channels is new Ada.Unchecked_Deallocation
    (Guiyom.Display_Channels.Bundle, Guiyom.Display_Channels.Bundle_Access);

  procedure free_display_recovery_task is new Ada.Unchecked_Deallocation
    (Display_Recovery_Task, Display_Recovery_Task_Access);

  procedure free_window_temporal_deadline_task is new Ada.Unchecked_Deallocation
    (Window_Temporal_Deadline_Task, Window_Temporal_Deadline_Task_Access);

  procedure wait_and_free_display_recovery_task
    (recovery_task : in out Display_Recovery_Task_Access) is
  begin
    if recovery_task = null then
      return;
    end if;

    while not recovery_task'terminated loop
      delay 0.001;
    end loop;

    free_display_recovery_task (recovery_task);
  end wait_and_free_display_recovery_task;

  procedure enqueue_widget_reclaim
    (self   : in out Context;
     widget : Guiyom.Widget.Widget_Access;
     transferred : access Boolean := null) is
  begin
    if transferred /= null and then transferred.all then
      raise Program_Error with "Guiyom.Session: reclaim transfer already consumed";
    end if;
    Widget_GC.enqueue (self.widget_gc, widget, transferred);
    request_maintenance_wakeup (self);
  end enqueue_widget_reclaim;

  procedure publish_control_commands_locked (self : in out Context) is
  begin
    self.control_mutex.lock;
    begin
      if self.control_ingress_open then
        Guiyom.Display_Commands.Channel.publish (self.control_producer);
      end if;
    exception
      when others =>
        self.control_mutex.unlock;
        raise;
    end;
    self.control_mutex.unlock;
  end publish_control_commands_locked;

  procedure reraise_render_cleanup_failure
    (primary, secondary : Ada.Exceptions.Exception_Occurrence) is
    message : String(1 .. 1_024);
    last    : Natural := 0;
    procedure append (value : String; maximum : Natural) is
      count : constant Natural := Natural'Min
        (maximum, Natural'Min(value'Length, message'Length - last));
    begin
      if count > 0 then
        message(last + 1 .. last + count) :=
          value(value'First .. value'First + count - 1);
        last := last + count;
      end if;
    end append;
  begin
    begin
      append(Ada.Exceptions.Exception_Message(primary), 512);
      append("; render cleanup: ", 32);
      append(Ada.Exceptions.Exception_Name(secondary), 128);
      append(": ", 2);
      append(Ada.Exceptions.Exception_Message(secondary), 256);
    exception
      when others => Ada.Exceptions.Reraise_Occurrence(primary);
    end;
    Ada.Exceptions.Raise_Exception
      (Ada.Exceptions.Exception_Identity(primary), message(1 .. last));
  end reraise_render_cleanup_failure;

  procedure submit_render_batch_locked
    (self : in out Context;
     job               : in out Guiyom.Renderer.Render_Job;
     retired           : in out Guiyom.Render_Commands.Batch;
     submitted         : out Boolean;
     retry_immediately : out Boolean)
  is
    dest_batch : access Guiyom.Render_Commands.Batch;
    batch_transferred : Boolean := False;
    rollback_failed   : Boolean := False;
    rollback_error    : Ada.Exceptions.Exception_Occurrence;
    admission_open    : Boolean;
  begin
    submitted         := False;
    retry_immediately := False;
    self.render_mutex.lock;
    begin
      -- Terminal closure uses the same Render -> C order. Once admitted here,
      -- closure cannot overtake this handoff; rejected jobs retain their batch.
      self.control_mutex.lock;
      admission_open := self.control_ingress_open;
      self.control_mutex.unlock;
      if not admission_open then
        self.render_mutex.unlock;
        return;
      end if;
      dest_batch := Guiyom.Renderer.Frontend.acquire_write_buffer
                      (self.renderer'access, retired);

      if dest_batch /= null then
        Guiyom.Render_Commands.swap (dest_batch.all, job.batch);
        batch_transferred := True;
        Guiyom.Renderer.Frontend.submit_write_buffer
          (context       => self.renderer'access,
           target_handle => job.target_handle,
           target_width  => job.target_width,
           target_height => job.target_height,
           configuration_revision => job.configuration_revision,
           submitted               => submitted,
           retry_immediately       => retry_immediately);

        if submitted then
          batch_transferred := False;
        else
          Guiyom.Render_Commands.swap (dest_batch.all, job.batch);
          batch_transferred := False;
        end if;
      end if;
    exception
      when primary : others =>
        if batch_transferred then
          begin
            Guiyom.Render_Commands.swap (dest_batch.all, job.batch);
          exception
            when secondary : others =>
              Ada.Exceptions.Save_Occurrence (rollback_error, secondary);
              rollback_failed := True;
          end;
        end if;
        self.render_mutex.unlock;
        if rollback_failed then
          reraise_render_cleanup_failure (primary, rollback_error);
        end if;
        raise;
    end;
    self.render_mutex.unlock;
  end submit_render_batch_locked;

  procedure submit_render
    (self : in out Context;
     job       : in out Guiyom.Renderer.Render_Job;
     submitted : out Boolean)
  is
    retry_immediately : Boolean;
    retired : Guiyom.Render_Commands.Batch;
  begin
    submitted := False;
    begin
      -- Causality boundary:
      --
      -- Flush pending display control commands before submitting a render
      -- snapshot.  This preserves ordering between native/display state changes
      -- and render batches that may depend on those changes.  The same Producer
      -- endpoint is protected by control_mutex here and in append_command.
      publish_control_commands_locked (self);

      -- Serializes buffer acquisition, copy, and submission operations.
      submit_render_batch_locked (self, job, retired, submitted, retry_immediately);

      if retry_immediately then
        -- Render is no longer held. DR pins conn and excludes terminal closure
        -- during the exact retry lookup; never acquire DR under Render or C.
        self.display_recovery_mutex.lock;
        begin
          if not self.is_finalizing and then
             not Window_Registry.native_stop_started (self) and then
             self.conn /= null and then
             job.target_handle /= Guiyom.NULL_WINDOW_HANDLE
          then
            declare
              identity : constant Guiyom.Window_Identity :=
                self.conn.get_owner_identity (job.target_handle);
              accepted : Boolean := False;
            begin
              if identity /= Guiyom.NULL_WINDOW_IDENTITY then
                accepted := request_window_visual_opportunity (self, identity);
                pragma assert (accepted or else self.is_finalizing);
              end if;
            end;
          end if;
        exception
          when others =>
            self.display_recovery_mutex.unlock;
            raise;
        end;
        self.display_recovery_mutex.unlock;
      end if;
    exception
      when primary : others =>
        -- All handoff/retry boundaries have been released. Resource-list clear
        -- consumes every slot even when a provider release reports failure.
        begin
          Guiyom.Render_Commands.clear (retired);
        exception
          when secondary : others =>
            reraise_render_cleanup_failure (primary, secondary);
        end;
        raise;
    end;
    -- Irreversible handoff is reflected in job.batch, not scalar out copyback
    -- on exceptional return. Cleanup failure must never roll back/resubmit it.
    -- This is outside the handler above: no retry, and no trailing Session
    -- mutation after a provider callback reenters lifecycle/recovery.
    Guiyom.Render_Commands.clear (retired);
  end submit_render;

  procedure submit_render
    (self : in out Context;
     job  : in out Guiyom.Renderer.Render_Job)
  is
    submitted : Boolean;
  begin
    submit_render (self, job, submitted);
    if not submitted then
      raise Program_Error with
        "Guiyom.Session: render handoff requires deferral handling";
    end if;
  end submit_render;

  procedure cancel_deferred_render
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  is
    canceled : Boolean;
  begin
    if handle = Guiyom.NULL_WINDOW_HANDLE then
      return;
    end if;

    self.render_mutex.lock;
    begin
      Guiyom.Renderer.cancel_deferred_target (self.renderer, handle, canceled);
    exception
      when others =>
        self.render_mutex.unlock;
        raise;
    end;
    self.render_mutex.unlock;

    -- Any competing Window that reached renderer priority backpressure keeps
    -- its own targeted visual obligation. Canceling this exact deferred target
    -- therefore needs no Session-wide repaint wave.
    pragma unreferenced (canceled);
  end cancel_deferred_render;

  procedure cb_renderer_handoff_available
    (user_data     : System.Address;
     target_handle : Guiyom.Window_Handle)
  is
    ctx      : constant Context_Access := to_context (user_data);
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    accepted : Boolean := False;
  begin
    if ctx = null or else
       ctx.is_finalizing or else
       ctx.conn = null or else
       target_handle = Guiyom.NULL_WINDOW_HANDLE
    then
      return;
    end if;

    -- Renderer/EBRA returns only its generated handle. Display remains the
    -- authoritative bridge from that handle to the Session-local Window
    -- generation; stale or retired handles resolve to null and are discarded.
    identity := ctx.conn.get_owner_identity (target_handle);
    if identity /= Guiyom.NULL_WINDOW_IDENTITY then
      accepted := request_window_visual_opportunity (ctx.all, identity);
      pragma assert (accepted or else ctx.is_finalizing);
    end if;
  end cb_renderer_handoff_available;

  function try_begin_window_construction
    (self          : in out Context;
     policy        : Guiyom.Window_Creation_Policy;
     identity      : out Guiyom.Window_Identity;
     factory       : out Guiyom.Text_Layout_Factory.Factory_Access;
     image_factory : out Guiyom.Image_Resource_Factory.Factory_Access;
     requires_transient : Boolean := False;
     initial_typography : access Window_Construction_Typography := null;
     require_fixed_size : Boolean := False;
     preparation : access Guiyom.Display.Resource_Pool.Window_Preparation := null)
  return Boolean
  is
    capabilities : Guiyom.Display.Native_Window_Capabilities;
    supported    : Boolean := False;
    observation  : Guiyom.Display.Initial_Typography_Observation;
  begin
    identity      := Guiyom.NULL_WINDOW_IDENTITY;
    factory       := null;
    image_factory := null;
    if initial_typography /= null then
      initial_typography.all := (others => <>);
    end if;

    -- DR pins the observed Display until capability validation and Registry
    -- admission have finished. Recovery may hold DR while tearing down and
    -- replacing conn; WF alone does not protect that lifetime.
    self.display_recovery_mutex.lock;
    begin
      self.window_finalize_mutex.lock;
      begin
        if self.lifecycle_state /= Session_Open or else
           self.init_phase /= Running or else
           self.finalize_operation_active or else
           Window_Registry.native_stop_started (self)
        then
          raise Program_Error with
            "Guiyom.Session: Window construction is not admitted";
        end if;

        -- Display reconnection can fail after releasing the old instance.
        -- A Running Session still owns its logical Windows, but a new native
        -- Window cannot be admitted without the selected backend's exact
        -- capability and handle-allocation authority. No Registry identity
        -- or DCTR command has been published at this point.
        if self.conn = null then
          raise Display_Unavailable with
            "Guiyom.Session: Display unavailable for Window construction";
        end if;

        capabilities := self.conn.get_native_window_capabilities;
        supported := (Guiyom.Display.supports_creation_policy(capabilities, policy) or else
          (preparation /= null and then Guiyom.Display.Resource_Pool.preparation_admits
             (self.conn.all, preparation.all, policy))) and then
           (not requires_transient or else capabilities.transient_relationship);
        if supported and then require_fixed_size and then
           not capabilities.resizable_control and then
           not (preparation /= null and then Guiyom.Display.Resource_Pool.preparation_admits
             (self.conn.all, preparation.all, policy))
        then
          raise Initial_Fixed_Size_Unsupported with
            "Guiyom.Session: initial fixed-size control unsupported";
        end if;

        if supported then
          if initial_typography /= null then
            observation := self.conn.query_initial_typography;
            case observation.status is
              when Guiyom.Display.Initial_Typography_Ready =>
                Guiyom.validate (observation.text_scale_factor);
              when Guiyom.Display.Initial_Typography_Not_Ready =>
                raise Display_Unavailable with
                  "Guiyom.Session: initial typography is not ready";
              when Guiyom.Display.Initial_Typography_Query_Failed =>
                raise Display_Unavailable with
                  "Guiyom.Session: initial typography query failed";
              when Guiyom.Display.Initial_Typography_Unsupported =>
                raise Display_Unavailable with
                  "Guiyom.Session: initial typography is unsupported";
            end case;
            if self.display_lifetime_generation = 0 then
              raise Program_Error with
                "Guiyom.Session: Display has no lifetime generation";
            end if;
          end if;

          factory       := self.text_layout_factory;
          image_factory := self.image_resource_factory;
          if factory = null then
            raise Program_Error with
              "Guiyom.Session: no text layout factory for Window construction";
          end if;

          -- Keep dependency observation and construction admission atomic with
          -- Session finalization. The Registry identity pins those dependencies
          -- until construction commits or aborts.
          Window_Registry.begin_construction (self, identity);
          if initial_typography /= null then
            initial_typography.all :=
              (source_context    => self'unchecked_access,
               identity          => identity,
               source_generation => self.display_lifetime_generation,
               observation       => observation);
          end if;
        end if;
      exception
        when others =>
          self.window_finalize_mutex.unlock;
          raise;
      end;
      self.window_finalize_mutex.unlock;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;

    -- Fault-injection seam: the caller has Registry construction ownership
    -- but no borrow of the Display beyond the admission observation.
    if supported and then self.pause_window_construction_for_test then
      self.window_construction_paused_for_test := True;
      while self.pause_window_construction_for_test loop
        delay 0.001;
      end loop;
      self.window_construction_paused_for_test := False;
    end if;

    return supported;
  end try_begin_window_construction;

  procedure attach_window_object
    (self      : in out Context;
     identity  : Guiyom.Window_Identity;
     object    : Guiyom.Widget.Widget_Access;
     callbacks : Window_Callbacks) is
  begin
    Window_Registry.attach_object (self, identity, object, callbacks);
  end attach_window_object;

  procedure trigger_snapshot_recovery_locked
    (self                 : in out Context;
     pause_before_publish : Boolean);

  procedure publish_window_creation
    (self                : in out Context;
     identity            : Guiyom.Window_Identity;
     object              : Guiyom.Widget.Widget_Access;
     assign_handle       : not null access procedure (value : Guiyom.Window_Handle);
     committed           : not null access Boolean;
     title               : Ada.Strings.Unbounded.Unbounded_String;
     initial_client_size : Guiyom.Size;
     policy              : Guiyom.Window_Creation_Policy;
     requires_transient  : Boolean;
     initial_typography : access constant Window_Construction_Typography := null;
     require_fixed_size : Boolean := False;
     preparation : access Guiyom.Display.Resource_Pool.Window_Preparation := null)
  is
    caps : Guiyom.Display.Native_Window_Capabilities;
    cmd  : Guiyom.Display_Commands.Command_Access := null;
    transferred : Boolean := False;
    allocated_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
  begin
    -- The Window constructor has already installed the attached Registry
    -- rollback owner, but has not borrowed any Display storage. Revalidate
    -- current capabilities because a different Display may now be selected.
    -- DR serializes the entire short native-handle / DCTR / Registry commit
    -- against reconnect; no Widget allocation or LCBS callback runs here.
    committed.all := False;
    self.display_recovery_mutex.lock;
    begin
      if self.conn = null then
        raise Display_Unavailable with
          "Guiyom.Session: Display replaced during Window construction";
      end if;
      if initial_typography /= null then
        if initial_typography.source_context /= self'unchecked_access or else
           initial_typography.identity /= identity or else
           initial_typography.source_generation = 0 or else
           initial_typography.observation.status /=
             Guiyom.Display.Initial_Typography_Ready
        then
          raise Program_Error with
            "Guiyom.Session: invalid Window typography provenance";
        elsif initial_typography.source_generation /=
              self.display_lifetime_generation
        then
          raise Display_Unavailable with
            "Guiyom.Session: initial typography source was replaced";
        end if;
        -- Same-generation settings changes do not invalidate the frozen
        -- initial-size observation. The first real Surface observation owns
        -- subsequent logical typography; it does not request another size.
      end if;

      caps := self.conn.get_native_window_capabilities;
      if not (Guiyom.Display.supports_creation_policy(caps, policy) or else
        (preparation /= null and then Guiyom.Display.Resource_Pool.preparation_admits
          (self.conn.all, preparation.all, policy)))
         or else (requires_transient and then not caps.transient_relationship)
      then
        raise Display_Unavailable with
          "Guiyom.Session: Window creation capabilities changed on reconnect";
      end if;

      if require_fixed_size and then not caps.resizable_control and then
         not (preparation /= null and then Guiyom.Display.Resource_Pool.preparation_admits
           (self.conn.all, preparation.all, policy))
      then
        raise Initial_Fixed_Size_Unsupported with
          "Guiyom.Session: initial fixed-size control became unavailable";
      end if;

      if preparation = null then
        allocated_handle := self.conn.allocate_handle (identity);
      else
        allocated_handle := Guiyom.Display.Resource_Pool.allocate_prepared_handle
          (Guiyom.Display.Context(self.conn.all), identity, policy, preparation.all);
      end if;
      assign_handle.all (allocated_handle);
      cmd := new Guiyom.Display_Commands.Command'
        (kind => Guiyom.Display_Commands.Create_Window,
         create_window =>
           (handle              => allocated_handle,
            initial_client_size => initial_client_size,
            title               => title,
            policy              => policy));

      self.control_mutex.lock;
      begin
        if not self.control_ingress_open or else self.is_finalizing then
          raise Program_Error with
            "Guiyom.Session: Window construction lost control admission";
        end if;
        Guiyom.Display_Commands.Channel.put
          (self.control_producer, cmd, transferred);
      exception
        when others =>
          self.control_mutex.unlock;
          raise;
      end;
      self.control_mutex.unlock;

      if not transferred then
        Guiyom.Display_Commands.release (cmd);
      end if;

      -- A recovery snapshot must not observe an allocated but Constructing
      -- Window. Commit under DR before handling any DCTR saturation.
      Window_Registry.commit_construction (self, identity, object);
      committed.all := True;
      if not transferred then
        trigger_snapshot_recovery_locked
          (self, pause_before_publish => False);
      end if;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        if cmd /= null then
          Guiyom.Display_Commands.release (cmd);
        end if;
        raise;
    end;
    self.display_recovery_mutex.unlock;
  end publish_window_creation;

  procedure abort_window_construction
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access) is
  begin
    Window_Registry.abort_construction (self, identity, object);
  end abort_window_construction;

  procedure acquire_window_call
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : out Guiyom.Widget.Widget_Access;
     lease    : out Window_Call_Lease) is
  begin
    Window_Registry.acquire_call (self, identity, object, lease);
  end acquire_window_call;

  function try_acquire_window_dispatch
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : out Guiyom.Widget.Widget_Access;
     lease    : out Window_Call_Lease) return Boolean is
  begin
    return Window_Registry.try_acquire_dispatch (self, identity, object, lease);
  end try_acquire_window_dispatch;

  procedure release_window_call (lease : in out Window_Call_Lease) is
  begin
    Window_Registry.release_call (lease);
  end release_window_call;

  procedure validate_window_call_lease
    (lease  : Window_Call_Lease;
     object : Guiyom.Widget.Widget_Access) is
  begin
    Window_Registry.validate_lease (lease, object);
  end validate_window_call_lease;

  function window_listener_dispatch_allowed
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access) return Boolean is
  begin
    return Window_Registry.listener_dispatch_allowed (self, identity, object);
  end window_listener_dispatch_allowed;

  procedure retire_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     already_retiring_ok : Boolean := False)
  is
    processed          : Natural := 0;
    durable_progress   : Boolean := False;
    work_remaining     : Boolean := False;
    remaining          : Natural := MAINTENANCE_WORK_BUDGET;
    operation_acquired : Boolean := False;
  begin
    operation_acquired := try_begin_maintenance_operation
      (self, request_rearm_on_busy => True);

    Window_Registry.retire (self, identity, already_retiring_ok);

    if not operation_acquired then
      return;
    end if;

    -- Window destroy synchronously advances bounded exact queue work so the
    -- Destroying state, terminal revision, and ordinary logical teardown are
    -- visible before return.  Residual physical reclaim work is rearmed.
    while remaining > 0 loop
      Window_Registry.process_maintenance
        (self,
         max_work         => remaining,
         processed        => processed,
         durable_progress => durable_progress,
         work_remaining   => work_remaining);
      pragma assert (processed <= remaining);
      pragma assert (not durable_progress or else processed > 0);

      exit when processed = 0 or else not work_remaining;
      remaining := remaining - processed;
    end loop;

    finish_maintenance_operation
      (self,
       rearm_required => work_remaining,
       allow_rearm    => True);
    operation_acquired := False;
  exception
    when others =>
      if operation_acquired then
        finish_maintenance_operation
          (self,
           rearm_required => False,
           allow_rearm    => False);
      end if;
      raise;
  end retire_window;

  procedure register_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access) is
  begin
    Window_Registry.register_z (self, identity, object);
  end register_window;

  procedure unregister_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access) is
  begin
    Window_Registry.unregister_z (self, identity, object);
  end unregister_window;

  procedure register_modal_window
    (self          : in out Context;
     identity      : Guiyom.Window_Identity;
     object        : Guiyom.Widget.Widget_Access;
     modal         : Boolean) is
  begin
    Window_Registry.register_modal (self, identity, object, modal);
  end register_modal_window;

  procedure wake_ordinary_presentation (self : in out Context) is
    status : Clair.Status.Code;
    failed : Boolean := False;
    primary : Ada.Exceptions.Exception_Occurrence;
    procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (primary, error);
        failed := True;
      end if;
    end remember;
  begin
    -- Independent logical and native obligations each get their notification
    -- attempt, even when the other endpoint fails. Neither owns the receipt.
    begin
      if self.fail_ordinary_session_wakeup_for_test then
        self.fail_ordinary_session_wakeup_for_test := False;
        status := Clair.Status.INTERNAL_ERROR;
      else
        status := Guiyom.Events.Queue.signal (self.q_event);
      end if;
      if status /= Clair.Status.OK then
        raise Program_Error with "ordinary presentation Session notification failed";
      end if;
    exception when error : others => remember (error); end;
    begin
      status := Guiyom.Display_Commands.Channel.signal_checked (self.control_consumer);
      if status /= Clair.Status.OK then
        raise Program_Error with "ordinary presentation native notification failed";
      end if;
    exception when error : others => remember (error); end;
    if failed then Ada.Exceptions.Reraise_Occurrence (primary); end if;
  end wake_ordinary_presentation;

  procedure commit_window_visibility
    (self : in out Context;
     identity : Guiyom.Window_Identity;
     object : Guiyom.Widget.Widget_Access;
     visible : Boolean;
     result : in out Guiyom.Session_Internals.Window_Visibility_Commit;
     retire_input : access procedure (token : Guiyom.Widget.Lock_Token) := null) is
  begin
    if not result.ordinary then
      Window_Registry.commit_window_visibility
        (self, identity, object, visible, result, retire_input);
      return;
    end if;
    self.display_recovery_mutex.lock;
    begin
      result.ordinary_control := self.ordinary_control;
      Window_Registry.commit_window_visibility
        (self, identity, object, visible, result, retire_input);
    exception
      when others => self.display_recovery_mutex.unlock; raise;
    end;
    self.display_recovery_mutex.unlock;
  end commit_window_visibility;

  procedure clear_modal_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity) is
  begin
    Window_Registry.clear_modal (self, identity);
  end clear_modal_window;

  procedure ensure_terminal_destroy_authority
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision) is
  begin
    Window_Registry.ensure_terminal_destroy (self, handle, revision);
  end ensure_terminal_destroy_authority;

  procedure repair_deferred_window_schedules (self : in out Context) is
  begin
    Window_Registry.repair_deferred_schedules (self);
  end repair_deferred_window_schedules;

  procedure drain_deferred_window_reclaims_if_idle (self : in out Context) is
  begin
    process_maintenance_opportunity (self);
  end drain_deferred_window_reclaims_if_idle;

  procedure require_window_registry_quiescent (self : in out Context) is
  begin
    Window_Registry.require_quiescent (self);
  end require_window_registry_quiescent;



  function targeted_node_index
    (kind     : Window_Targeted_Work_Kind;
     identity : Guiyom.Window_Identity)
  return Window_Targeted_Work_Node_Index
  is
    raw_index : constant Optional_Window_Registry_Index :=
      Window_Registry.identity_index (identity);
  begin
    if raw_index = 0 then
      raise Program_Error with
        "Guiyom.Session: invalid targeted Window identity";
    end if;

    return Window_Targeted_Work_Node_Index
      (Window_Targeted_Work_Kind'Pos(kind) * Guiyom.MAX_WINDOW_HANDLES +
       raw_index);
  end targeted_node_index;

  function request_window_targeted_opportunity
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     kind     : Window_Targeted_Work_Kind) return Boolean
  is
    node   : constant Window_Targeted_Work_Node_Index :=
      targeted_node_index (kind, identity);
    status : Clair.Status.Code;
  begin
    if self.is_finalizing or else self.init_phase /= Running then
      return False;
    end if;

    if kind = Visual_Work and then
       not fence_window_blocking_credit_identity(self, identity)
    then return True; end if;

    self.targeted_work_mutex.lock;
    begin
      if self.is_finalizing or else self.init_phase /= Running then
        self.targeted_work_mutex.unlock;
        return False;
      end if;

      declare
        item : Window_Targeted_Work_Entry renames self.targeted_work(node);
      begin
        if item.identity = Guiyom.NULL_WINDOW_IDENTITY then
          if self.targeted_work_count = Guiyom.MAX_WINDOW_HANDLES * 2 or else
             self.targeted_kind_count(kind) = Guiyom.MAX_WINDOW_HANDLES
          then
            raise Program_Error with
              "Guiyom.Session: targeted Window work count overflow";
          end if;

          item.identity := identity;
          item.next     := 0;

          if self.targeted_work_tail(kind) = 0 then
            self.targeted_work_head(kind) :=
              Optional_Window_Targeted_Work_Node_Index(node);
          else
            self.targeted_work
              (Window_Targeted_Work_Node_Index
                 (self.targeted_work_tail(kind))).next :=
                   Optional_Window_Targeted_Work_Node_Index(node);
          end if;
          self.targeted_work_tail(kind) :=
            Optional_Window_Targeted_Work_Node_Index(node);
          self.targeted_work_count := self.targeted_work_count + 1;
          self.targeted_kind_count(kind) :=
            self.targeted_kind_count(kind) + 1;
        else
          case compare_targeted_identity_generation
            (identity, item.identity)
          is
            when Targeted_Same =>
              null;
            when Targeted_Newer =>
              -- Slot reuse supersedes stale work in place without adding queue
              -- depth or changing fairness position.
              item.identity := identity;
            when Targeted_Older =>
              -- A late producer for a retired generation cannot replace the
              -- newer Window that already owns this fixed node.
              null;
          end case;
        end if;
      end;
    exception
      when others =>
        self.targeted_work_mutex.unlock;
        raise;
    end;
    self.targeted_work_mutex.unlock;

    -- Readiness is only a processing hint. The durable obligation is the
    -- Session-local targeted node plus the Window-owned semantic/paint state.
    -- A wake failure therefore does not revoke already-published work.
    begin
      status := Guiyom.Events.Queue.signal_if_empty (self.q_event);
      if status /= Clair.Status.OK then
        Clair.Log.error ("Guiyom.Session: targeted Window wakeup signal failed");
      end if;
    exception
      when others => remember_blocking_hint_failure(self, Clair.Status.INTERNAL_ERROR);
    end;
    return True;
  end request_window_targeted_opportunity;

  function request_window_temporal_opportunity
    (self     : in out Context;
     identity : Guiyom.Window_Identity) return Boolean is
  begin
    return request_window_targeted_opportunity
      (self, identity, Temporal_Work);
  end request_window_temporal_opportunity;

  function request_window_visual_opportunity
    (self     : in out Context;
     identity : Guiyom.Window_Identity) return Boolean is
  begin
    return request_window_targeted_opportunity
      (self, identity, Visual_Work);
  end request_window_visual_opportunity;

  function request_window_temporal_deadline
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     deadline : Ada.Real_Time.Time) return Boolean
  is
    use Ada.Real_Time;
    now      : constant Time := Clock;
    accepted : Boolean := False;
  begin
    if identity = Guiyom.NULL_WINDOW_IDENTITY or else
       self.is_finalizing or else
       self.init_phase /= Running or else
       deadline = Time_Last
    then
      return False;
    end if;

    if deadline <= now then
      return request_window_temporal_opportunity (self, identity);
    end if;

    if deadline - now > To_Time_Span (MAX_WINDOW_TEMPORAL_DELAY) then
      return False;
    end if;

    -- Task ownership is serialized independently from the fixed protected
    -- deadline mailbox. Producers never rendezvous with the scheduler task.
    self.window_temporal_deadline_task_mutex.lock;
    begin
      if self.is_finalizing or else self.init_phase /= Running then
        self.window_temporal_deadline_task_mutex.unlock;
        return False;
      end if;

      if self.window_temporal_deadline_task /= null and then
         self.window_temporal_deadline_task'terminated
      then
        free_window_temporal_deadline_task
          (self.window_temporal_deadline_task);
      end if;

      if self.window_temporal_deadline_task = null then
        self.window_temporal_deadline_task :=
          new Window_Temporal_Deadline_Task (self'unchecked_access);
      end if;
    exception
      when Storage_Error | Tasking_Error =>
        if self.window_temporal_deadline_task /= null and then
           self.window_temporal_deadline_task'terminated
        then
          free_window_temporal_deadline_task
            (self.window_temporal_deadline_task);
        end if;
        self.window_temporal_deadline_task_mutex.unlock;
        return False;
      when others =>
        self.window_temporal_deadline_task_mutex.unlock;
        raise;
    end;
    self.window_temporal_deadline_task_mutex.unlock;

    self.window_temporal_deadlines.schedule
      (identity, deadline, accepted);
    return accepted;
  end request_window_temporal_deadline;

  function has_window_targeted_pending
    (self : in out Context) return Boolean
  is
    pending : Boolean;
  begin
    self.targeted_work_mutex.lock;
    begin
      pending := self.targeted_work_count /= 0;
    exception
      when others =>
        self.targeted_work_mutex.unlock;
        raise;
    end;
    self.targeted_work_mutex.unlock;
    return pending;
  end has_window_targeted_pending;

  function has_window_temporal_pending
    (self : in out Context) return Boolean
  is
    pending : Boolean;
  begin
    self.targeted_work_mutex.lock;
    begin
      pending := self.targeted_kind_count(Temporal_Work) /= 0;
    exception
      when others =>
        self.targeted_work_mutex.unlock;
        raise;
    end;
    self.targeted_work_mutex.unlock;
    return pending;
  end has_window_temporal_pending;

  function take_window_targeted_pending
    (self     : in out Context;
     kind     : out Window_Targeted_Work_Kind;
     identity : out Guiyom.Window_Identity) return Boolean
  is
    node : Window_Targeted_Work_Node_Index;
    temporal_available : Boolean;
    visual_available   : Boolean;
  begin
    kind     := Temporal_Work;
    identity := Guiyom.NULL_WINDOW_IDENTITY;

    self.targeted_work_mutex.lock;
    begin
      temporal_available := self.targeted_work_head(Temporal_Work) /= 0;
      visual_available   := self.targeted_work_head(Visual_Work) /= 0;

      if not temporal_available and then not visual_available then
        self.targeted_work_mutex.unlock;
        return False;
      end if;

      if temporal_available and then visual_available then
        kind := (if self.targeted_visual_turn then Visual_Work
                 else Temporal_Work);
      elsif temporal_available then
        kind := Temporal_Work;
      else
        kind := Visual_Work;
      end if;

      -- When both kinds remain continuously active they alternate. A newly
      -- arrived kind therefore obtains a bounded turn without allowing visual
      -- work that was published earlier to become accidental timing authority
      -- for an already-due semantic deadline.
      self.targeted_visual_turn := kind = Temporal_Work;

      node := Window_Targeted_Work_Node_Index(self.targeted_work_head(kind));
      declare
        item : Window_Targeted_Work_Entry renames self.targeted_work(node);
      begin
        if item.identity = Guiyom.NULL_WINDOW_IDENTITY or else
           self.targeted_work_count = 0
        then
          raise Program_Error with
            "Guiyom.Session: corrupt targeted Window work queue";
        end if;

        identity := item.identity;
        self.targeted_work_head(kind) := item.next;
        if self.targeted_work_head(kind) = 0 then
          self.targeted_work_tail(kind) := 0;
        end if;

        item.identity := Guiyom.NULL_WINDOW_IDENTITY;
        item.next     := 0;
        self.targeted_work_count := self.targeted_work_count - 1;
        if self.targeted_kind_count(kind) = 0 then
          raise Program_Error with
            "Guiyom.Session: targeted Window kind count underflow";
        end if;
        self.targeted_kind_count(kind) :=
          self.targeted_kind_count(kind) - 1;
      end;
    exception
      when others =>
        self.targeted_work_mutex.unlock;
        raise;
    end;
    self.targeted_work_mutex.unlock;
    return True;
  end take_window_targeted_pending;

  procedure process_window_targeted_opportunity (self : in out Context) is
    kind : Window_Targeted_Work_Kind;
    identity : Guiyom.Window_Identity;
    credit : aliased Boolean := False;
    blocking_closed : Boolean := False;
  begin
    if not take_window_targeted_pending(self, kind, identity) then return; end if;
    case kind is
      when Temporal_Work => Window_Registry.dispatch_temporal_target(self, identity);
      when Visual_Work =>
        claim_window_blocking_credit(self, identity, credit'Access, blocking_closed);
        Window_Registry.dispatch_visual_target(self, identity, credit'Access, blocking_closed);
    end case;
  exception
    when others =>
      begin settle_window_blocking_credit(self, credit'Access);
      exception when others => null; end;
      raise;
  end process_window_targeted_opportunity;

  procedure ensure_pending_internal_wakeup (self : in out Context)
  is
    status : Clair.Status.Code;
  begin
    if self.is_finalizing then
      return;
    end if;

    if has_window_targeted_pending (self) then
      status := Guiyom.Events.Queue.signal_if_empty (self.q_event);
      if status /= Clair.Status.OK then
        Clair.Log.error
          ("Guiyom.Session: internal continuation signal failed");
      end if;
    end if;
  end ensure_pending_internal_wakeup;

  -----------------------------------------------------------------------------
  -- Display backend recovery mechanism.
  -----------------------------------------------------------------------------
  task body Display_Recovery_Task is
    ctx           : constant Context_Access := parent;
    should_signal : Boolean := False;
    status        : Clair.Status.Code := Clair.Status.INTERNAL_ERROR;
  begin
    accept start (success : out Boolean) do
      if Guiyom.Diagnostics.Session_Control
           .consume_display_recovery_task_start_failure (ctx.diagnostics)
      then
        success := False;
      else
        status  := Clair.Status.OK;
        success := True;
      end if;
    end start;

    if status = Clair.Status.OK then
      loop
        select
          accept stop;
          exit;
        or
          delay 1.0;
          should_signal := False;
          -- The flag is atomic. A retired recovery needs no mutex work at
          -- every one-second timeout over a long-running Session lifetime.
          if ctx.is_recovering then
            ctx.display_recovery_mutex.lock;
            begin
              if ctx.is_recovering and then not ctx.is_finalizing then
                -- This is a durable Session obligation, not an ordinary input
                -- event. A full FIFO must not suppress an admitted recovery
                -- owner or manufacture a second retry owner.
                ctx.recovery_tick_due := True;
                should_signal := True;
                if ctx.recovery_tick_timeout_count_for_test < Natural'last then
                  ctx.recovery_tick_timeout_count_for_test :=
                    ctx.recovery_tick_timeout_count_for_test + 1;
                end if;
              end if;
            exception
              when others =>
                ctx.display_recovery_mutex.unlock;
                raise;
            end;
            ctx.display_recovery_mutex.unlock;
          end if;
          if should_signal then
            status := Guiyom.Events.Queue.signal (ctx.q_event);
            if status /= Clair.Status.OK then
              -- Pending state is still owned by the Session. A later host
              -- processing opportunity can service it even if wakeup fails.
              Clair.Log.error
                ("Guiyom.Session: Display recovery wakeup signal failed");
            end if;
          end if;
        end select;
      end loop;
    end if;
  end Display_Recovery_Task;

  protected body Window_Temporal_Deadline_State is

    function precedes
      (left  : Window_Registry_Index;
       right : Window_Registry_Index) return Boolean is
    begin
      return deadlines(left) < deadlines(right) or else
        (deadlines(left) = deadlines(right) and then left < right);
    end precedes;

    procedure swap_heap
      (left  : Window_Temporal_Heap_Index;
       right : Window_Temporal_Heap_Index)
    is
      left_slot  : constant Window_Registry_Index := heap(left);
      right_slot : constant Window_Registry_Index := heap(right);
    begin
      heap(left)  := right_slot;
      heap(right) := left_slot;
      positions(left_slot)  := Optional_Window_Temporal_Heap_Index(right);
      positions(right_slot) := Optional_Window_Temporal_Heap_Index(left);
    end swap_heap;

    procedure bubble_up (start : Window_Temporal_Heap_Index)
    is
      current : Window_Temporal_Heap_Index := start;
      parent  : Window_Temporal_Heap_Index;
    begin
      while current > Window_Temporal_Heap_Index'first loop
        parent := Window_Temporal_Heap_Index(Natural(current) / 2);
        exit when not precedes (heap(current), heap(parent));
        swap_heap (current, parent);
        current := parent;
      end loop;
    end bubble_up;

    procedure sift_down (start : Window_Temporal_Heap_Index)
    is
      current  : Window_Temporal_Heap_Index := start;
      left     : Natural;
      right    : Natural;
      smallest : Window_Temporal_Heap_Index;
    begin
      loop
        left := Natural(current) * 2;
        exit when left > heap_count;

        smallest := Window_Temporal_Heap_Index(left);
        right := left + 1;
        if right <= heap_count and then
           precedes
             (heap(Window_Temporal_Heap_Index(right)), heap(smallest))
        then
          smallest := Window_Temporal_Heap_Index(right);
        end if;

        exit when not precedes (heap(smallest), heap(current));
        swap_heap (current, smallest);
        current := smallest;
      end loop;
    end sift_down;

    procedure reset is
    begin
      identities := [others => Guiyom.NULL_WINDOW_IDENTITY];
      deadlines  := [others => Ada.Real_Time.Time_Last];
      heap       := [others => Window_Registry_Index'first];
      positions  := [others => 0];
      heap_count := 0;
      change_pending := False;
      stopping := False;
    end reset;

    procedure schedule
      (identity : Guiyom.Window_Identity;
       deadline : Ada.Real_Time.Time;
       accepted : out Boolean)
    is
      raw_index : constant Optional_Window_Registry_Index :=
        Window_Registry.identity_index (identity);
    begin
      accepted := False;

      if stopping or else
         identity = Guiyom.NULL_WINDOW_IDENTITY or else
         raw_index = 0 or else
         deadline = Ada.Real_Time.Time_Last
      then
        return;
      end if;

      declare
        index : constant Window_Registry_Index :=
          Window_Registry_Index(raw_index);
        current_identity : constant Guiyom.Window_Identity :=
          identities(index);
        position : Optional_Window_Temporal_Heap_Index := positions(index);
        previous_deadline : Ada.Real_Time.Time;
      begin
        if current_identity = Guiyom.NULL_WINDOW_IDENTITY then
          if position /= 0 then
            raise Program_Error with
              "Guiyom.Session: temporal heap position without identity";
          end if;
          if heap_count = Guiyom.MAX_WINDOW_HANDLES then
            raise Program_Error with
              "Guiyom.Session: temporal deadline heap overflow";
          end if;

          identities(index) := identity;
          deadlines(index)  := deadline;
          heap_count := heap_count + 1;
          position := Optional_Window_Temporal_Heap_Index(heap_count);
          heap(Window_Temporal_Heap_Index(position)) := index;
          positions(index) := position;
          bubble_up (Window_Temporal_Heap_Index(position));
          change_pending := True;
          accepted := True;
          return;
        end if;

        if position = 0 then
          raise Program_Error with
            "Guiyom.Session: temporal identity without heap position";
        end if;

        if current_identity = identity then
          if deadline < deadlines(index) then
            deadlines(index) := deadline;
            bubble_up (Window_Temporal_Heap_Index(position));
            change_pending := True;
          end if;
          accepted := True;
          return;
        end if;

        -- A newer generation supersedes stale unconsumed deadline state for
        -- the same Registry slot. An older late request cannot overwrite the
        -- current Window's temporal ownership.
        case compare_targeted_identity_generation (identity, current_identity) is
          when Targeted_Same =>
            raise Program_Error with
              "Guiyom.Session: temporal identity comparison lost equality";
          when Targeted_Newer =>
            previous_deadline := deadlines(index);
            identities(index) := identity;
            deadlines(index)  := deadline;
            if deadline < previous_deadline then
              bubble_up (Window_Temporal_Heap_Index(position));
            elsif deadline > previous_deadline then
              sift_down (Window_Temporal_Heap_Index(position));
            end if;
            change_pending := True;
            accepted := True;
          when Targeted_Older =>
            accepted := False;
        end case;
      end;
    end schedule;

    procedure snapshot_next
      (deadline       : out Ada.Real_Time.Time;
       found          : out Boolean;
       stop_requested : out Boolean)
    is
    begin
      stop_requested := stopping;
      found := not stopping and then heap_count /= 0;
      if found then
        deadline := deadlines(heap(Window_Temporal_Heap_Index'first));
      else
        deadline := Ada.Real_Time.Time_Last;
      end if;
    end snapshot_next;

    procedure take_due
      (now      : Ada.Real_Time.Time;
       identity : out Guiyom.Window_Identity;
       found    : out Boolean)
    is
      root_slot : Window_Registry_Index;
      last_slot : Window_Registry_Index;
    begin
      identity := Guiyom.NULL_WINDOW_IDENTITY;
      found := False;

      if stopping or else heap_count = 0 then
        return;
      end if;

      root_slot := heap(Window_Temporal_Heap_Index'first);
      if deadlines(root_slot) > now then
        return;
      end if;

      identity := identities(root_slot);
      if identity = Guiyom.NULL_WINDOW_IDENTITY or else
         positions(root_slot) /= 1
      then
        raise Program_Error with
          "Guiyom.Session: corrupted temporal heap root";
      end if;

      if heap_count > 1 then
        last_slot := heap(Window_Temporal_Heap_Index(heap_count));
        heap(Window_Temporal_Heap_Index'first) := last_slot;
        positions(last_slot) := 1;
      end if;

      heap(Window_Temporal_Heap_Index(heap_count)) :=
        Window_Registry_Index'first;
      heap_count := heap_count - 1;
      positions(root_slot) := 0;
      identities(root_slot) := Guiyom.NULL_WINDOW_IDENTITY;
      deadlines(root_slot)  := Ada.Real_Time.Time_Last;

      if heap_count /= 0 then
        sift_down (Window_Temporal_Heap_Index'first);
      end if;

      found := True;
    end take_due;

    procedure request_stop is
    begin
      stopping := True;
      change_pending := True;
    end request_stop;

    function pending_count return Natural is
    begin
      return heap_count;
    end pending_count;

    entry wait_for_change when change_pending or stopping is
    begin
      change_pending := False;
    end wait_for_change;

  end Window_Temporal_Deadline_State;

  task body Window_Temporal_Deadline_Task is
    use Ada.Real_Time;

    ctx : constant Context_Access := parent;
    deadline       : Time;
    has_deadline   : Boolean;
    stop_requested : Boolean;
    identity       : Guiyom.Window_Identity;
    due            : Boolean;
    accepted       : Boolean;
  begin
    loop
      ctx.window_temporal_deadlines.snapshot_next
        (deadline, has_deadline, stop_requested);
      exit when stop_requested;

      if has_deadline then
        select
          ctx.window_temporal_deadlines.wait_for_change;
        or
          delay until deadline;

          loop
            ctx.window_temporal_deadlines.take_due
              (Clock, identity, due);
            exit when not due;

            if not ctx.is_finalizing then
              accepted :=
                request_window_temporal_opportunity (ctx.all, identity);
              if not accepted and then not ctx.is_finalizing then
                Clair.Log.error
                  ("Guiyom.Session: Window temporal deadline publication failed");
              end if;
            end if;
          end loop;
        end select;
      else
        ctx.window_temporal_deadlines.wait_for_change;
      end if;
    end loop;
  exception
    when error : others =>
      Clair.Log.error
        ("Guiyom.Session: Window temporal deadline task failed. " &
         Ada.Exceptions.exception_information (error));
  end Window_Temporal_Deadline_Task;

  procedure cancel_renderer_raster_wait (object : in out Context) is
  begin
    if object.raster_budget /= null then
      Guiyom.Raster_Allocation.cancel_wait
        (object.raster_budget, object.raster_budget_waiter);
    end if;
  end cancel_renderer_raster_wait;

  procedure abandon_renderer_raster_wait (object : in out Context) is
  begin
    if object.raster_budget /= null then
      Guiyom.Raster_Allocation.abandon_wait
        (object.raster_budget, object.raster_budget_waiter);
    end if;
  end abandon_renderer_raster_wait;

  procedure stop_renderer_for_display_replacement (object : in out Context)
  is
    target   : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    accepted : Boolean := False;
  begin
    object.renderer_stop_requested := True;
    cancel_renderer_raster_wait (object);
    Guiyom.Renderer.stop_loop (object.renderer, target);
    -- The worker is joined; consume any cancellation/grant state that did not
    -- need a blocking wait before this lifecycle edge completed.
    abandon_renderer_raster_wait (object);

    -- Renderer replacement clears its one exact deferred EBRA priority owner.
    -- Transfer that durable retry back to the corresponding Window before the
    -- current Display generation is released; do not fan out across Z order.
    if target /= Guiyom.NULL_WINDOW_HANDLE and then
       object.conn /= null and then
       not object.is_finalizing and then
       not Window_Registry.native_stop_started (object)
    then
      identity := object.conn.get_owner_identity (target);
      if identity /= Guiyom.NULL_WINDOW_IDENTITY then
        accepted := request_window_visual_opportunity (object, identity);
        pragma assert (accepted or else object.is_finalizing);
      end if;
    end if;
  end stop_renderer_for_display_replacement;

  procedure commit_display_diagnostics
    (object      : in out Context;
     diagnostics : Guiyom.Display.Release_Diagnostic_Snapshot) is
  begin
    Guiyom.Diagnostics.record_display_release (object.diagnostics, diagnostics);

    if diagnostics.capture_failed then
      Clair.Log.error
        ("Guiyom.Session: final Display diagnostic capture failed");
    end if;
  end commit_display_diagnostics;

  type Display_Release_Result is
    (Display_Release_Completed,
     Display_Release_Retryable,
     Display_Release_Unknown);

  -- A known, retained Display release outcome may be retried by the existing
  -- Session recovery owner. Unlike Program_Error it is not a contract breach.
  Retryable_Display_Release : exception;

  procedure prepare_display_release
    (object              : in out Context;
     capture_diagnostics : Boolean;
     result              : out Display_Release_Result)
  is
    factory      : Guiyom.Display_Factory.Factory_Access;
    instance     : Guiyom.Display_Factory.Instance_Access;
    status       : Clair.Status.Code;
    diagnostics  : Guiyom.Display.Release_Diagnostic_Snapshot :=
      (others => <>);
    preparation : Guiyom.Display_Factory.Release_Preparation_Outcome :=
      Guiyom.Display_Factory.Release_Outcome_Unknown;
  begin
    result := Display_Release_Completed;
    if object.conn = null then
      if object.prepared_display.instance /= null then
        raise Program_Error with "Session: orphaned Display preparation receipt";
      end if;
      return;
    end if;
    if object.prepared_display.instance /= null then
      if object.prepared_display.instance /= object.conn then
        raise Program_Error with "Session: stale Display preparation receipt";
      end if;
      if capture_diagnostics and then
         not object.prepared_display.diagnostics_published
      then
        -- Initialization cleanup may prepare with capture=False and leave
        -- retained storage for rollback's capture=True call.
        commit_display_diagnostics
          (object, object.prepared_display.diagnostics);
        object.prepared_display.diagnostics_published := True;
      end if;
      return;
    end if;

    factory := get_runtime_display_factory (object);
    if factory = null then
      raise Program_Error with
        "Guiyom.Session: Runtime display factory is unavailable";
    end if;

    instance := Guiyom.Display_Factory.Instance_Access(object.conn);
    status   := Guiyom.Display_Factory.prepare_instance_release
      (factory.all, instance, diagnostics, preparation);
    if status /= Clair.Status.OK then
      note_lifecycle_failure_status (object, status);
      result := Display_Release_Unknown;
      return;
    end if;

    if capture_diagnostics then
      commit_display_diagnostics (object, diagnostics);
    end if;

    case preparation is
      when Guiyom.Display_Factory.Release_Prepared =>
        object.ordinary_control.stop_source
          (Interfaces.Unsigned_64(object.display_lifetime_generation));
        object.prepared_display :=
          (instance => object.conn,
           diagnostics => diagnostics,
           diagnostics_published => capture_diagnostics);
        result := Display_Release_Completed;
      when Guiyom.Display_Factory.Release_Retryable =>
        result := Display_Release_Retryable;
      when Guiyom.Display_Factory.Release_Outcome_Unknown =>
        result := Display_Release_Unknown;
    end case;
  exception
    when others =>
      object.prepared_display := (others => <>);
      result := Display_Release_Unknown;
  end prepare_display_release;

  procedure release_prepared_display_storage
    (object : in out Context;
     result : out Display_Release_Result)
  is
    factory  : Guiyom.Display_Factory.Factory_Access;
    instance : Guiyom.Display_Factory.Instance_Access;
    outcome  : Guiyom.Display_Factory.Storage_Release_Outcome :=
      Guiyom.Display_Factory.Storage_Outcome_Unknown;
    status   : Clair.Status.Code;
  begin
    result := Display_Release_Completed;
    if object.conn = null then
      if object.prepared_display.instance /= null then
        raise Program_Error with "Session: orphaned Display storage receipt";
      end if;
      return;
    end if;
    if object.prepared_display.instance /= object.conn then
      raise Program_Error with "Session: Display storage is not prepared";
    end if;

    factory := get_runtime_display_factory (object);
    if factory = null then
      object.prepared_display := (others => <>);
      result := Display_Release_Unknown;
      return;
    end if;

    instance := Guiyom.Display_Factory.Instance_Access(object.conn);
    status   := Guiyom.Display_Factory.release_instance_storage
      (factory.all, instance, outcome);
    if status /= Clair.Status.OK then
      note_lifecycle_failure_status (object, status);
    end if;
    case outcome is
      when Guiyom.Display_Factory.Storage_Consumed =>
        object.prepared_display := (others => <>);
        object.conn := null;
        result      :=
          (if status = Clair.Status.OK
           then Display_Release_Completed
           else Display_Release_Unknown);
      when Guiyom.Display_Factory.Storage_Retained =>
        result := Display_Release_Retryable;
      when Guiyom.Display_Factory.Storage_Outcome_Unknown =>
        object.prepared_display := (others => <>);
        object.conn := null;
        result      := Display_Release_Unknown;
    end case;
  exception
    when others =>
      -- A thrown storage operation does not certify retained ownership.
      object.prepared_display := (others => <>);
      object.conn := null;
      result := Display_Release_Unknown;
  end release_prepared_display_storage;

  procedure release_pending_display_channels
    (object : in out Context;
     result : out Display_Release_Result) is
  begin
    if object.pending_display_channels = null then
      result := Display_Release_Completed;
      return;
    end if;

    begin
      free_display_channels (object.pending_display_channels);
      result := Display_Release_Completed;
    exception
      when others =>
        object.pending_display_channels := null;
        result                          := Display_Release_Unknown;
    end;
  end release_pending_display_channels;

  procedure release_display_storage
    (object              : in out Context;
     capture_diagnostics : Boolean)
  is
    result : Display_Release_Result;
  begin
    prepare_display_release (object, capture_diagnostics, result);
    case result is
      when Display_Release_Completed =>
        null;
      when Display_Release_Retryable =>
        raise Retryable_Display_Release with
          "Guiyom.Session: Display release preparation is retryable";
      when Display_Release_Unknown =>
        quarantine_teardown (object);
        raise Program_Error with
          "Guiyom.Session: Display release preparation is unknown";
    end case;

    release_prepared_display_storage (object, result);
    case result is
      when Display_Release_Completed =>
        null;
      when Display_Release_Retryable =>
        raise Retryable_Display_Release with
          "Guiyom.Session: Display storage release is retryable";
      when Display_Release_Unknown =>
        quarantine_teardown (object);
        raise Program_Error with
          "Guiyom.Session: Display storage ownership is unknown";
    end case;

    release_pending_display_channels (object, result);
    case result is
      when Display_Release_Completed =>
        null;
      when Display_Release_Retryable =>
        raise Program_Error with
          "Guiyom.Session: Display channel release is retryable";
      when Display_Release_Unknown =>
        quarantine_teardown (object);
        raise Program_Error with
          "Guiyom.Session: Display channel ownership is unknown";
    end case;
  end release_display_storage;

  procedure release_display_for_reconnect (object : in out Context) is
    had_display : constant Boolean := object.conn /= null;
  begin
    release_display_storage (object => object, capture_diagnostics => True);
    if had_display then
      -- Initialization may call this with no previous Display; it is not an
      -- input-source loss. Otherwise the old backend is now fully stopped.
      -- Retire native observations admitted during terminal cleanup before
      -- a new Display can publish its own resources.
      Guiyom.Events.Queue.invalidate_native_observations (object.q_event);
      if not object.native_source_invalidated then
        object.native_input_reset_due := True;
      end if;
      object.native_source_invalidated := True;
    end if;
  end release_display_for_reconnect;

  function create_display_channels (object : in out Context)
  return Guiyom.Display_Channels.Bundle_Access is
  begin
    return new Guiyom.Display_Channels.Bundle'
      (control_consumer => object.control_consumer'unchecked_access,
       event_queue      => object.q_event'unchecked_access,
       ordinary_presentation => object.ordinary_control);
  end create_display_channels;

  function native_text_window_identity
    (object         : Context_Access;
     source_display : System.Address;
     window_id      : Guiyom.Window_Handle) return Guiyom.Window_Identity
  is
    current : Display_Access;
  begin
    if object = null or else source_display = System.NULL_ADDRESS or else
       window_id = Guiyom.NULL_WINDOW_HANDLE
    then
      return Guiyom.NULL_WINDOW_IDENTITY;
    end if;
    current := object.conn;
    if current = null or else current.all'address /= source_display then
      return Guiyom.NULL_WINDOW_IDENTITY;
    end if;
    -- Only the matching source is dereferenced. Its caller supplies the
    -- backend callback borrow; shutdown must quiesce that callback before
    -- source storage is reclaimed or a replacement connection is published.
    -- Registry admission and Widget LCBS still supply logical authority.
    return current.get_owner_identity (window_id);
  end native_text_window_identity;

  function route_native_text_commit_callback
    (owner          : System.Address;
     source_display : System.Address;
     window_id      : Guiyom.Window_Handle;
     text           : String) return Boolean
  is
    object : constant Context_Access := to_context (owner);
    identity : constant Guiyom.Window_Identity :=
      native_text_window_identity (object, source_display, window_id);
  begin
    if identity = Guiyom.NULL_WINDOW_IDENTITY or else text'length = 0 then
      return False;
    end if;
    return Window_Registry.route_native_text_commit (object.all, identity, text);
  end route_native_text_commit_callback;

  function capture_native_text_target_callback
    (owner             : System.Address;
     source_display    : System.Address;
     window_id         : Guiyom.Window_Handle;
     target_generation : out Guiyom.Display.Native_Text_Target_Token;
     snapshot          : out Guiyom.Text_Input.Snapshot) return Guiyom.Text_Input.Status
  is
    object : constant Context_Access := to_context (owner);
    identity : constant Guiyom.Window_Identity :=
      native_text_window_identity (object, source_display, window_id);
  begin
    target_generation := Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN;
    snapshot := (others => <>);
    if identity = Guiyom.NULL_WINDOW_IDENTITY then
      return Guiyom.Text_Input.Stale_Activation;
    end if;
    return Window_Registry.capture_native_text_target
      (object.all, identity, target_generation, snapshot);
  end capture_native_text_target_callback;

  function route_native_text_transaction_callback
    (owner             : System.Address;
     source_display    : System.Address;
     window_id         : Guiyom.Window_Handle;
     target_generation : Guiyom.Display.Native_Text_Target_Token;
     transaction       : Guiyom.Text_Input.Transaction) return Guiyom.Text_Input.Status
  is
    object : constant Context_Access := to_context (owner);
    identity : constant Guiyom.Window_Identity :=
      native_text_window_identity (object, source_display, window_id);
  begin
    if identity = Guiyom.NULL_WINDOW_IDENTITY or else
       target_generation = Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN
    then
      return Guiyom.Text_Input.Stale_Activation;
    end if;
    return Window_Registry.route_native_text_transaction
      (object.all, identity, target_generation, transaction);
  end route_native_text_transaction_callback;

  procedure signal_clipboard_callback_opportunity (self : in out Context)
  is
    status : Clair.Status.Code;
  begin
    if self.is_finalizing then
      return;
    end if;

    status := Guiyom.Events.Queue.signal_if_empty (self.q_event);
    if status /= Clair.Status.OK then
      -- Completion/change state remains Session-owned and is retried by any
      -- later processing opportunity or settled during Session teardown.
      Clair.Log.error
        ("Guiyom.Session: Clipboard callback wakeup failed with status" &
         Clair.Status.Code'image (status));
    end if;
  end signal_clipboard_callback_opportunity;

  function clipboard_has_pending_work_locked (self : Context) return Boolean is
  begin
    return self.clipboard_pending_write.kind /=
             Guiyom.Protocol.Clipboard.No_Work or else
           self.clipboard_request_phase = Clipboard_Request_Pending;
  end clipboard_has_pending_work_locked;

  procedure take_clipboard_work_callback
    (owner          : System.Address;
     source_display : System.Address;
     work           : out Guiyom.Protocol.Clipboard.Work_Item;
     found          : out Boolean)
  is
    object : constant Context_Access := to_context (owner);
  begin
    work  := (others => <>);
    found := False;
    if object = null then
      return;
    end if;

    object.clipboard_mutex.lock;
    begin
      if object.clipboard_source_display /= source_display or else
         object.is_finalizing
      then
        null;
      elsif object.clipboard_pending_write.kind /=
              Guiyom.Protocol.Clipboard.No_Work
      then
        work := object.clipboard_pending_write;
        object.clipboard_pending_write.text := null;
        object.clipboard_pending_write.kind :=
          Guiyom.Protocol.Clipboard.No_Work;
        object.clipboard_pending_write.id :=
          Guiyom.Protocol.Clipboard.NO_REQUEST_ID;
        found := True;
      elsif object.clipboard_request_phase = Clipboard_Request_Pending then
        work :=
          (kind => Guiyom.Protocol.Clipboard.Request_Text_Work,
           id   => object.clipboard_request_id,
           text => null);
        object.clipboard_request_phase := Clipboard_Request_In_Flight;
        found := True;
      end if;
    exception
      when others =>
        object.clipboard_mutex.unlock;
        raise;
    end;
    object.clipboard_mutex.unlock;
  end take_clipboard_work_callback;

  procedure publish_clipboard_completion_callback
    (owner          : System.Address;
     source_display : System.Address;
     item           : in out Guiyom.Protocol.Clipboard.Completion)
  is
    object   : constant Context_Access := to_context (owner);
    accepted : Boolean := False;
  begin
    if object = null then
      return;
    end if;

    object.clipboard_mutex.lock;
    begin
      if object.clipboard_source_display = source_display and then
         object.clipboard_request_phase = Clipboard_Request_In_Flight and then
         object.clipboard_request_id = item.id
      then
        if object.clipboard_cancel_requested then
          Guiyom.Protocol.Clipboard.release_text (item.text);
          item.result := Guiyom.Protocol.Clipboard.Completion_Cancelled;
        end if;

        Guiyom.Protocol.Clipboard.clear (object.clipboard_completion);
        object.clipboard_completion := item;
        item.text := null;
        item.id   := Guiyom.Protocol.Clipboard.NO_REQUEST_ID;
        object.clipboard_request_phase := Clipboard_Completion_Pending;
        accepted := True;
      end if;
    exception
      when others =>
        object.clipboard_mutex.unlock;
        raise;
    end;
    object.clipboard_mutex.unlock;

    if accepted then
      signal_clipboard_callback_opportunity (object.all);
    end if;
  end publish_clipboard_completion_callback;

  procedure publish_clipboard_changed_callback
    (owner          : System.Address;
     source_display : System.Address)
  is
    object   : constant Context_Access := to_context (owner);
    accepted : Boolean := False;
  begin
    if object = null then
      return;
    end if;

    object.clipboard_mutex.lock;
    begin
      if object.clipboard_source_display = source_display and then
         object.clipboard_changed_callback /= null and then
         not object.is_finalizing
      then
        object.clipboard_changed_pending := True;
        accepted := True;
      end if;
    exception
      when others =>
        object.clipboard_mutex.unlock;
        raise;
    end;
    object.clipboard_mutex.unlock;

    if accepted then
      signal_clipboard_callback_opportunity (object.all);
    end if;
  end publish_clipboard_changed_callback;

  procedure bind_clipboard_bridge (object : in out Context) is
  begin
    Guiyom.Display.Clipboard.bind
      (self               => object.conn.all,
       owner              => to_address (object'unchecked_access),
       take_work          => take_clipboard_work_callback'access,
       publish_completion => publish_clipboard_completion_callback'access,
       publish_changed    => publish_clipboard_changed_callback'access);

    object.clipboard_mutex.lock;
    begin
      object.clipboard_source_display := object.conn.all'address;
      -- A stopped old Display can no longer complete an in-flight read.  The
      -- same accepted request returns to the pending state for the replacement
      -- Display instead of losing terminal ownership.
      if object.clipboard_request_phase = Clipboard_Request_In_Flight then
        object.clipboard_request_phase := Clipboard_Request_Pending;
      end if;
    exception
      when others =>
        object.clipboard_mutex.unlock;
        raise;
    end;
    object.clipboard_mutex.unlock;
  end bind_clipboard_bridge;

  procedure activate_clipboard_bridge (object : in out Context)
  is
    capabilities : constant Guiyom.Protocol.Clipboard.Capabilities :=
      Guiyom.Display.Clipboard.get_capabilities (object.conn.all);
    wake_display : Boolean := False;
    wake_session : Boolean := False;
  begin
    object.clipboard_mutex.lock;
    begin
      object.clipboard_capability := capabilities;

      if object.clipboard_pending_write.kind =
           Guiyom.Protocol.Clipboard.Set_Text_Work and then
         not capabilities.text_write
      then
        Guiyom.Protocol.Clipboard.clear (object.clipboard_pending_write);
      elsif object.clipboard_pending_write.kind =
              Guiyom.Protocol.Clipboard.Clear_Work and then
            not capabilities.clear
      then
        Guiyom.Protocol.Clipboard.clear (object.clipboard_pending_write);
      end if;

      if object.clipboard_request_phase = Clipboard_Request_Pending and then
         not capabilities.text_read
      then
        object.clipboard_completion :=
          (id     => object.clipboard_request_id,
           result => Guiyom.Protocol.Clipboard.Completion_Unsupported,
           text   => null);
        object.clipboard_request_phase := Clipboard_Completion_Pending;
        wake_session := True;
      end if;

      wake_display := clipboard_has_pending_work_locked (object);
    exception
      when others =>
        object.clipboard_mutex.unlock;
        raise;
    end;
    object.clipboard_mutex.unlock;

    if wake_display then
      Guiyom.Display.Clipboard.request_processing (object.conn.all);
    end if;
    if wake_session then
      signal_clipboard_callback_opportunity (object);
    end if;
  end activate_clipboard_bridge;

  procedure process_clipboard_callbacks (self : in out Context)
  is
    completion : Guiyom.Protocol.Clipboard.Completion := (others => <>);
    callback   : Guiyom.Protocol.Clipboard.Text_Completion_Callback := null;
    user_data  : System.Address := System.NULL_ADDRESS;
    have_completion : Boolean := False;
    changed_callback : Guiyom.Protocol.Clipboard.Changed_Callback := null;
    changed_user_data : System.Address := System.NULL_ADDRESS;
  begin
    self.clipboard_mutex.lock;
    begin
      if self.clipboard_request_phase = Clipboard_Completion_Pending then
        completion := self.clipboard_completion;
        self.clipboard_completion.text := null;
        self.clipboard_completion.id :=
          Guiyom.Protocol.Clipboard.NO_REQUEST_ID;
        self.clipboard_completion.result :=
          Guiyom.Protocol.Clipboard.Completion_External_Failure;
        callback  := self.clipboard_request_callback;
        user_data := self.clipboard_request_user_data;
        self.clipboard_request_phase := Clipboard_No_Request;
        self.clipboard_request_id := Guiyom.Protocol.Clipboard.NO_REQUEST_ID;
        self.clipboard_request_callback := null;
        self.clipboard_request_user_data := System.NULL_ADDRESS;
        self.clipboard_cancel_requested := False;
        have_completion := True;
      end if;
    exception
      when others =>
        self.clipboard_mutex.unlock;
        raise;
    end;
    self.clipboard_mutex.unlock;

    if have_completion then
      begin
        if callback = null then
          raise Program_Error with
            "Guiyom.Session: Clipboard completion has no callback";
        elsif completion.result = Guiyom.Protocol.Clipboard.Completion_Text then
          if completion.text = null then
            raise Program_Error with
              "Guiyom.Session: Clipboard text completion has no payload";
          end if;
          callback.all (completion.result, completion.text.all, user_data);
        else
          callback.all (completion.result, "", user_data);
        end if;
      exception
        when others =>
          Guiyom.Protocol.Clipboard.clear (completion);
          raise;
      end;
      Guiyom.Protocol.Clipboard.clear (completion);
    end if;

    self.clipboard_mutex.lock;
    begin
      if self.clipboard_changed_pending and then
         self.clipboard_changed_callback /= null
      then
        changed_callback  := self.clipboard_changed_callback;
        changed_user_data := self.clipboard_changed_user_data;
        self.clipboard_changed_pending := False;
      end if;
    exception
      when others =>
        self.clipboard_mutex.unlock;
        raise;
    end;
    self.clipboard_mutex.unlock;

    if changed_callback /= null then
      changed_callback.all (changed_user_data);
    end if;
  end process_clipboard_callbacks;

  procedure finalize_clipboard_state (object : in out Context) is
  begin
    object.clipboard_mutex.lock;
    begin
      Guiyom.Protocol.Clipboard.clear (object.clipboard_pending_write);
      object.clipboard_source_display := System.NULL_ADDRESS;
      object.clipboard_capability := Guiyom.Protocol.Clipboard.NO_CAPABILITIES;
      object.clipboard_changed_pending := False;
      object.clipboard_changed_callback := null;
      object.clipboard_changed_user_data := System.NULL_ADDRESS;

      if object.clipboard_request_phase in
           Clipboard_Request_Pending | Clipboard_Request_In_Flight
      then
        Guiyom.Protocol.Clipboard.clear (object.clipboard_completion);
        object.clipboard_completion :=
          (id     => object.clipboard_request_id,
           result => Guiyom.Protocol.Clipboard.Completion_Cancelled,
           text   => null);
        object.clipboard_request_phase := Clipboard_Completion_Pending;
      end if;
    exception
      when others =>
        object.clipboard_mutex.unlock;
        raise;
    end;
    object.clipboard_mutex.unlock;

    -- The backend has already stopped.  A terminal read callback is therefore
    -- safe to settle on the Session finalization flow and cannot race native
    -- callback entry.  Callback exceptions are external code failures and must
    -- not strand Display storage ownership during teardown.
    begin
      process_clipboard_callbacks (object);
    exception
      when error : others =>
        Clair.Log.error
          ("Guiyom.Session: Clipboard teardown callback failed - " &
           Ada.Exceptions.exception_information (error));
    end;

    object.clipboard_mutex.lock;
    begin
      Guiyom.Protocol.Clipboard.clear (object.clipboard_completion);
      object.clipboard_request_phase := Clipboard_No_Request;
      object.clipboard_request_id := Guiyom.Protocol.Clipboard.NO_REQUEST_ID;
      object.clipboard_request_callback := null;
      object.clipboard_request_user_data := System.NULL_ADDRESS;
      object.clipboard_cancel_requested := False;
    exception
      when others =>
        object.clipboard_mutex.unlock;
        raise;
    end;
    object.clipboard_mutex.unlock;
  end finalize_clipboard_state;

  -- Secondary cleanup evidence must not replace an in-flight primary
  -- occurrence. Ownership/containment is settled by the cleanup owner, not by
  -- this best-effort, bounded diagnostic tail.
  procedure report_initialization_cleanup_failure
    (phase : String; failure : Ada.Exceptions.Exception_Occurrence)
  is
    message : String(1 .. 192);
    last : Natural := 0;
    procedure append (value : String; maximum : Natural) is
      count : constant Natural := Natural'Min
        (maximum, Natural'Min(value'Length, message'Length - last));
    begin
      if count > 0 then
        message(last + 1 .. last + count) :=
          value(value'First .. value'First + count - 1);
        last := last + count;
      end if;
    end append;
  begin
    append ("Guiyom.Session: initialization cleanup ", 48);
    append (phase, 64);
    append (": ", 2);
    -- Do not format an arbitrary exception message/name: even a capped copy
    -- would first construct an unbounded intermediate String.
    declare
      id : constant Ada.Exceptions.Exception_Id :=
        Ada.Exceptions.Exception_Identity (failure);
    begin
      if id = Retryable_Display_Release'Identity then
        append ("known-retained Display release", 48);
      elsif id = Storage_Error'Identity then
        append ("Storage_Error", 48);
      elsif id = Program_Error'Identity then
        append ("Program_Error", 48);
      else
        append ("secondary exception", 48);
      end if;
    end;
    Clair.Log.error (message(1 .. last));
  exception
    when others =>
      -- Formatting/logging is not an ownership operation. The caller's bare
      -- raise still propagates the original occurrence, including traceback.
      null;
  end report_initialization_cleanup_failure;

  procedure create_display
    (object                    : in out Context;
     display_recovery_lock_held : Boolean)
  is
    channels : Guiyom.Display_Channels.Bundle_Access := null;
    factory  : Guiyom.Display_Factory.Factory_Access;
    instance : Guiyom.Display_Factory.Instance_Access;
    renderer_factory : Guiyom.Renderer_Factory.Factory_Access;
    status   : Clair.Status.Code;
  begin
    -- Reject before creating channels or a factory-owned instance. A wrapped
    -- generation must never make an earlier construction appear current.
    if object.display_lifetime_generation = Display_Lifetime_Generation'last then
      raise Program_Error with
        "Guiyom.Session: Display lifetime generation exhausted";
    end if;

    channels := create_display_channels (object);
    if object.pending_display_channels /= null then
      raise Program_Error with
        "Guiyom.Session: previous Display transport bundle remains owned";
    end if;

    if Guiyom.Diagnostics.Session_Control
         .consume_display_creation_after_channels_failure (object.diagnostics)
    then
      raise Storage_Error with
        "Guiyom.Session.Tester: injected post-channel resource exhaustion";
    end if;

    factory := get_runtime_display_factory (object);
    if factory = null then
      raise Program_Error with
        "Guiyom.Session: Runtime display provider has no factory";
    end if;

    if object.prepared_display.instance /= null then
      raise Program_Error with "Session: replacement retained preparation receipt";
    end if;
    object.prepared_display := (others => <>);
    status := Guiyom.Display_Factory.create_instance
      (factory.all, instance);
    if status /= Clair.Status.OK then
      note_lifecycle_failure_status (object, status);
      if status = Clair.Status.OUT_OF_MEMORY then
        raise Storage_Error with
          "Guiyom.Session: Runtime display allocation failed";
      end if;
      -- A provider contract/lifecycle error is never retryable merely
      -- because the factory reports it through the status-valued boundary.
      raise Program_Error with
        "Guiyom.Session: Runtime display creation failed";
    end if;

    object.display_lifetime_generation :=
      object.display_lifetime_generation + 1;
    object.conn := Display_Access(instance);
    Guiyom.Display.Channel_Binding.bind
      (object.conn.all, channels, object'Address,
       Interfaces.Unsigned_64(object.display_lifetime_generation));
    object.pending_display_channels := channels;
    channels := null;

    begin
      renderer_factory := get_session_renderer_factory (object);
      if renderer_factory = null then
        raise Program_Error with
          "Guiyom.Session: Rendering Profile has no renderer factory";
      end if;

      declare
        budget : constant Guiyom.Raster_Allocation.Budget_Access :=
          Guiyom.Runtime.Raster_Budget.borrow
            (object.runtime_owner.all, object.runtime_lease);
      begin
        if object.raster_budget = null then
          object.raster_budget := budget;
        elsif object.raster_budget /= budget then
          raise Program_Error with
            "Guiyom.Session: Runtime raster budget changed within one lease";
        end if;

        Guiyom.Display.Raster_Budget.bind
          (object.conn.all,
           budget,
           object.raster_budget_waiter'unchecked_access);
      end;

      Guiyom.Display.bind_renderer_factory (object.conn.all, renderer_factory);
      Guiyom.Display.bind_native_text_commit_ingress
        (self     => object.conn.all,
         owner    => to_address (object'unchecked_access),
         callback => route_native_text_commit_callback'access);
      Guiyom.Display.bind_native_text_transaction_ingress
        (self    => object.conn.all,
         capture => capture_native_text_target_callback'access,
         apply   => route_native_text_transaction_callback'access);
      bind_clipboard_bridge (object);

      -- A replacement Display receives the aggregate retirement watermark
      -- before startup, command consumption, or snapshot reconciliation.
      if display_recovery_lock_held then
        Window_Registry.preload_replacement_retirement_watermarks_locked
          (object, object.conn.all);
      else
        Window_Registry.preload_replacement_retirement_watermarks
          (object, object.conn.all);
      end if;

      if object.display_startup_hook_for_test /= null then
        object.display_startup_hook_for_test.all (object.conn.all);
      end if;

      object.conn.startup;
      object.ordinary_control.open_source
        (Interfaces.Unsigned_64(object.display_lifetime_generation));
      activate_clipboard_bridge (object);
    exception
      when others =>
        begin
          release_display_storage
            (object              => object,
             capture_diagnostics => False);
        exception
          when cleanup_error : others =>
            report_initialization_cleanup_failure
              ("Display release", cleanup_error);
        end;
        raise;
    end;
  exception
    when others =>
      if object.conn = null and then channels /= null then
        free_display_channels (channels);
      end if;

      raise;
  end create_display;

  function make_display_delegate (object : in out Context)
  return Guiyom.Renderer.Display_Delegate is
  begin
    return
      (user_data    => to_address (object'unchecked_access),
       render       => cb_render'access);
  end make_display_delegate;

  procedure start_renderer_for_display (object : in out Context) is
  begin
    abandon_renderer_raster_wait (object);
    object.renderer_stop_requested := False;
    Guiyom.Renderer.start_loop
      (self              => object.renderer,
       delegate          => make_display_delegate (object),
       handoff_available => cb_renderer_handoff_available'access);
  end start_renderer_for_display;

  procedure reconnect_display (object : in out Context) is
    factory : constant Guiyom.Display_Factory.Factory_Access :=
      get_runtime_display_factory (object);
    use type Guiyom.Display_Factory.Terminal_Failure_Policy;
  begin
    if factory = null then
      raise Program_Error with "Session recovery has no Display Factory";
    end if;
    if factory.get_terminal_failure_policy = Guiyom.Display_Factory.Retire_Only then
      begin
        stop_renderer_for_display_replacement (object);
        release_display_for_reconnect (object);
        -- Runtime pins this Factory after conn storage is consumed. Only the
        -- complete release transaction authorizes local terminal destruction.
        Window_Registry.complete_native_stop (object);
        request_maintenance_wakeup (object);
      exception
        when Retryable_Display_Release =>
          raise;
        when others =>
          -- Neither an uncertain renderer stop nor post-release publication
          -- failure is a known-retained retry, even if it raised Storage_Error.
          quarantine_teardown (object);
          raise;
      end;
      return;
    end if;
    stop_renderer_for_display_replacement (object);
    release_display_for_reconnect (object);
    -- process_recovery_tick already owns display_recovery_mutex.
    create_display (object, display_recovery_lock_held => True);
    start_renderer_for_display (object);
  end reconnect_display;

  procedure initialize_display_for_session (object : in out Context) is
  begin
    stop_renderer_for_display_replacement (object);
    release_display_for_reconnect (object);
    create_display (object, display_recovery_lock_held => False);
    object.init_phase := Display_Ready;
    start_renderer_for_display (object);
    object.init_phase := Renderer_Ready;
  end initialize_display_for_session;

  -----------------------------------------------------------------------------
  -- System state snapshot generation and recovery transition.
  -----------------------------------------------------------------------------
  procedure build_recovery_snapshot
    (self     : in out Context;
     snapshot : in out Guiyom.Snapshot.System_Snapshot) is
  begin
    Window_Registry.build_recovery_snapshot (self, snapshot);
  end build_recovery_snapshot;

  function establish_display_recovery_owner_locked (self : in out Context)
  return Boolean;

  function publish_recovery_command
    (self : in out Context;
     cmd  : in out Guiyom.Display_Commands.Command_Access) return Boolean
  is
    is_published : Boolean;
  begin
    self.control_mutex.lock;
    begin
      if not self.control_ingress_open then
        is_published := False;
      else
        is_published := Guiyom.Display_Commands.Channel.try_publish
                           (self.control_producer, cmd);
      end if;
    exception
      when others =>
        self.control_mutex.unlock;
        raise;
    end;
    self.control_mutex.unlock;

    return is_published;
  end publish_recovery_command;

  procedure finish_snapshot_recovery_publish
    (self         : in out Context;
     cmd          : in out Guiyom.Display_Commands.Command_Access;
     is_published : Boolean;
     event_seq    : Interfaces.Unsigned_64) is
  begin
    if is_published then
      -- A successful current-state snapshot also satisfies a restoration-only
      -- retry left by a reconnect that had already completed.
      self.last_state_seq                 := event_seq;
      self.is_snapshot_pending            := False;
      -- A freshly created Display's snapshot is now committed for delivery.
      -- Its own native observations can be routed; the old Display's queued
      -- events have already been tombstoned after producer quiescence.
      if self.native_source_invalidated and then self.conn /= null and then
         not self.conn.get_terminal_failure.valid
      then
        self.native_source_invalidated := False;
      end if;
      if self.snapshot_retry_on_recovery_tick then
        self.is_recovering := False;
      end if;
      self.snapshot_retry_on_recovery_tick := False;
      return;
    end if;

    Guiyom.Display_Commands.release (cmd);

    -- try_publish records one bounded publication-resume request before it
    -- returns False. The Display consumer publishes the exact capacity-return
    -- edge, so retry ownership stays Session-local without FIFO polling.
    self.is_snapshot_pending := True;

    -- If a recovery tick owned only snapshot restoration, publication
    -- backpressure transfers that retry to the Command Channel handoff.
    if self.snapshot_retry_on_recovery_tick then
      self.snapshot_retry_on_recovery_tick := False;
      self.is_recovering                   := False;
    end if;

    Clair.Log.warning
      ("Guiyom: Control channel saturated. Snapshot recovery deferred " &
       "to consumer capacity return.");
  end finish_snapshot_recovery_publish;

  procedure trigger_snapshot_recovery_locked
    (self                 : in out Context;
     pause_before_publish : Boolean)
  is
    cmd_to_publish : Guiyom.Display_Commands.Command_Access := null;
    event_seq      : Interfaces.Unsigned_64;
    is_published   : Boolean;
    must_wait      : Boolean := False;
  begin
    if Window_Registry.native_stop_started (self) then
      self.is_snapshot_pending := False;
      self.snapshot_retry_on_recovery_tick := False;
      return;
    end if;
    if self.is_recovering and then not self.snapshot_retry_on_recovery_tick and then
       self.conn /= null
    then
      -- A full replacement owns progress while an old Display remains. Neither a producer saturation nor
      -- a returned-capacity edge may publish against the old Display and
      -- reopen its invalidated input source. The existing recovery owner will
      -- enter restoration-only phase after replacement succeeds. With no
      -- Display, bounded inert snapshots may still replace saturated command
      -- transport; finish_snapshot_recovery_publish cannot reopen that source.
      self.is_snapshot_pending := True;
      return;
    end if;
    -- Lock order: display_recovery_mutex is already held; snapshot building
    -- may acquire z_mutex, then publication may acquire control_mutex.  No
    -- subordinate path may acquire display_recovery_mutex in reverse order.
    if pause_before_publish then
      self.recovery_publish_test_barrier.arrive_before_publish (must_wait);
      if must_wait then
        self.recovery_publish_test_barrier.wait_until_resumed;
      end if;
    end if;

    declare
      snapshot : Guiyom.Snapshot.System_Snapshot;
    begin
      build_recovery_snapshot (self, snapshot);
      cmd_to_publish := new Guiyom.Display_Commands.Command'
        (kind            => Guiyom.Display_Commands.Snapshot_Recovery,
         system_snapshot => snapshot);
    exception
      when Storage_Error =>
        -- Construction has not reached try_publish, so no capacity-return
        -- edge is guaranteed (a resume may already have consumed it). Keep
        -- the obligation and use the existing bounded recovery scheduler.
        -- An already active full reconnect must not be downgraded.
        declare
          reconnect_pending : constant Boolean :=
            self.is_recovering and then
            not self.snapshot_retry_on_recovery_tick;
        begin
          self.is_snapshot_pending := True;
          if establish_display_recovery_owner_locked (self) then
            if not reconnect_pending then
              self.snapshot_retry_on_recovery_tick := True;
            end if;
          else
            -- No live owner means an explicit unscheduled failure. The
            -- original exception must escape; a pending bit is not progress.
            self.snapshot_retry_on_recovery_tick := False;
            Clair.Log.error
              ("Guiyom: Snapshot construction retry could not be scheduled.");
          end if;
        end;
        raise;
      when others =>
        -- A trusted snapshot callback or constructor violated its contract.
        -- Neither a prior timer nor a late capacity edge may silently retry
        -- that internal failure. Surface it after cancelling automatic work.
        self.is_recovering                   := False;
        self.is_snapshot_pending             := False;
        self.snapshot_retry_on_recovery_tick := False;
        raise;
    end;

    event_seq    := self.latest_event_seq;
    is_published := publish_recovery_command (self, cmd_to_publish);
    Guiyom.Diagnostics.Session_Control.note_snapshot_recovery_publish_attempt
      (self.diagnostics, is_published);

    finish_snapshot_recovery_publish
      (self, cmd_to_publish, is_published, event_seq);
  exception
    when others =>
      if cmd_to_publish /= null then
        Guiyom.Display_Commands.release (cmd_to_publish);
      end if;
      raise;
  end trigger_snapshot_recovery_locked;

  procedure trigger_snapshot_recovery (self : in out Context) is
  begin
    self.display_recovery_mutex.lock;
    begin
      if self.is_finalizing or else self.init_phase /= Running then
        self.is_snapshot_pending             := False;
        self.snapshot_retry_on_recovery_tick := False;
      else
        trigger_snapshot_recovery_locked (self, pause_before_publish => False);
      end if;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
  end trigger_snapshot_recovery;

  procedure process_snapshot_recovery_resume (self : in out Context)
  is
    resume_ready : Boolean := False;
  begin
    if self.is_finalizing or else self.init_phase /= Running then
      return;
    end if;

    self.control_mutex.lock;
    begin
      if self.control_ingress_open then
        resume_ready :=
          Guiyom.Display_Commands.Channel.consume_publication_resume
            (self.control_producer);
      end if;
    exception
      when others =>
        self.control_mutex.unlock;
        raise;
    end;
    self.control_mutex.unlock;

    if resume_ready and then self.is_snapshot_pending then
      begin
        trigger_snapshot_recovery (self);
      exception
        when error : Storage_Error =>
          declare
            retry_owned : Boolean;
          begin
            self.display_recovery_mutex.lock;
            retry_owned := self.init_phase = Running and then
              not self.is_finalizing and then self.is_recovering and then
              self.display_recovery_task /= null and then
              not self.display_recovery_task'terminated;
            self.display_recovery_mutex.unlock;
            if not retry_owned then
              raise;
            end if;
          end;
          -- This asynchronous failure has a live bounded retry owner.
          -- Preserve its diagnostic without failing the host event source.
          Clair.Log.error
            ("Guiyom: Snapshot construction failed; periodic retry retained. " &
             Ada.Exceptions.exception_information (error));
      end;
    end if;
  end process_snapshot_recovery_resume;

  function put_control_command_locked
    (self    : in out Context;
     cmd     : in out Guiyom.Display_Commands.Command_Access;
     blocked : out Boolean) return Boolean
  is
    success : Boolean;
  begin
    self.control_mutex.lock;
    begin
      blocked := not self.control_ingress_open or else self.is_finalizing;
      if blocked then
        success := False;
      else
        Guiyom.Display_Commands.Channel.put
          (self.control_producer, cmd, success);
      end if;
    exception
      when others =>
        self.control_mutex.unlock;
        raise;
    end;
    self.control_mutex.unlock;

    return success;
  end put_control_command_locked;

  procedure append_command
    (self : in out Context;
     cmd  : Guiyom.Display_Commands.Command_Access)
  is
    temp_cmd : Guiyom.Display_Commands.Command_Access := cmd;
    blocked  : Boolean;
    wake_status : Clair.Status.Code;
  begin
    -- Multi-caller ingress boundary:
    --
    -- Public GUI APIs may submit display control commands from arbitrary
    -- application tasks.  Those callers converge here, not inside
    -- Guiyom.Display_Commands.Channel.
    --
    -- The control channel is intentionally driven through a single Producer
    -- endpoint.  control_mutex serializes the multi-caller ingress into that
    -- endpoint, while the display/backend side consumes through the matching
    -- Consumer endpoint.
    --
    -- Caller tasks create and submit inert Display command values; native
    -- resources are still operated by the backend execution path.
    if put_control_command_locked (self, temp_cmd, blocked) then
      -- A sole native control request must wake the Session consumer that
      -- publishes the existing command channel. No extra queue item or
      -- additional processing owner is required.
      begin
        wake_status := Guiyom.Events.Queue.signal_if_empty (self.q_event);
        if wake_status /= Clair.Status.OK then
          Clair.Log.error
            ("Guiyom.Session: control command wakeup failed with status" &
             Clair.Status.Code'Image(wake_status));
        end if;
      exception
        when others =>
          Clair.Log.error
            ("Guiyom.Session: control command wakeup raised after submission");
      end;
      return;
    end if;

    Guiyom.Display_Commands.release (temp_cmd);
    if blocked then
      return;
    end if;

    -- Triggers snapshot recovery upon detecting a transition to saturation.
    trigger_snapshot_recovery (self);
  end append_command;

  -----------------------------------------------------------------------------
  -- Context API Implementation
  -----------------------------------------------------------------------------

  function get_display (self : Context)
  return access Guiyom.Display.Context'class is
  begin
    if self.conn = null then
      raise Program_Error with "Guiyom: Display not initialized.";
    end if;
    return self.conn;
  end get_display;

  function clipboard_capabilities (self : in out Context)
  return Guiyom.Protocol.Clipboard.Capabilities
  is
    result : Guiyom.Protocol.Clipboard.Capabilities := Guiyom.Protocol.Clipboard.NO_CAPABILITIES;
  begin
    self.window_finalize_mutex.lock;
    begin
      if self.lifecycle_state = Session_Open and then
         self.init_phase = Running and then self.conn /= null
      then
        self.clipboard_mutex.lock;
        begin
          result := self.clipboard_capability;
        exception
          when others =>
            self.clipboard_mutex.unlock;
            raise;
        end;
        self.clipboard_mutex.unlock;
      end if;
    exception
      when others =>
        self.window_finalize_mutex.unlock;
        raise;
    end;
    self.window_finalize_mutex.unlock;
    return result;
  end clipboard_capabilities;

  procedure clipboard_set_text
    (self   : in out Context;
     text   : String;
     result : out Guiyom.Protocol.Clipboard.Submission_Result)
  is
    candidate : Guiyom.Protocol.Clipboard.Text_Access := null;
    display   : Display_Access := null;
    accepted  : Boolean := False;
  begin
    result := Guiyom.Protocol.Clipboard.Submission_Closed;
    if not Guiyom.Protocol.Clipboard.is_text_size_supported (text) then
      result := Guiyom.Protocol.Clipboard.Submission_Resource_Limit;
      return;
    elsif not Guiyom.Protocol.Clipboard.is_valid_text (text) then
      result := Guiyom.Protocol.Clipboard.Submission_Invalid_Text;
      return;
    end if;

    begin
      candidate := Guiyom.Protocol.Clipboard.copy_text (text);
    exception
      when Storage_Error =>
        result := Guiyom.Protocol.Clipboard.Submission_Resource_Limit;
        return;
    end;

    self.window_finalize_mutex.lock;
    begin
      if self.lifecycle_state /= Session_Open or else
         self.init_phase /= Running or else self.conn = null
      then
        null;
      else
        display := self.conn;
        self.clipboard_mutex.lock;
        begin
          if not self.clipboard_capability.text_write then
            result := Guiyom.Protocol.Clipboard.Submission_Unsupported;
          elsif self.clipboard_capability.max_text_bytes = 0 or else
                text'length > self.clipboard_capability.max_text_bytes
          then
            result := Guiyom.Protocol.Clipboard.Submission_Resource_Limit;
          elsif self.clipboard_request_phase /= Clipboard_No_Request then
            result := Guiyom.Protocol.Clipboard.Submission_Busy;
          else
            Guiyom.Protocol.Clipboard.clear (self.clipboard_pending_write);
            self.clipboard_pending_write :=
              (kind => Guiyom.Protocol.Clipboard.Set_Text_Work,
               id   => Guiyom.Protocol.Clipboard.NO_REQUEST_ID,
               text => candidate);
            candidate := null;
            result   := Guiyom.Protocol.Clipboard.Submission_Accepted;
            accepted := True;
          end if;
        exception
          when others =>
            self.clipboard_mutex.unlock;
            raise;
        end;
        self.clipboard_mutex.unlock;

        if accepted then
          -- window_finalize_mutex keeps the exact Display instance alive across
          -- this non-blocking processing hint; no native Clipboard operation is
          -- performed on the caller flow.
          Guiyom.Display.Clipboard.request_processing (display.all);
        end if;
      end if;
    exception
      when others =>
        self.window_finalize_mutex.unlock;
        Guiyom.Protocol.Clipboard.release_text (candidate);
        raise;
    end;
    self.window_finalize_mutex.unlock;
    Guiyom.Protocol.Clipboard.release_text (candidate);
  end clipboard_set_text;

  procedure clipboard_clear
    (self   : in out Context;
     result : out Guiyom.Protocol.Clipboard.Submission_Result)
  is
    display  : Display_Access := null;
    accepted : Boolean := False;
  begin
    result := Guiyom.Protocol.Clipboard.Submission_Closed;
    self.window_finalize_mutex.lock;
    begin
      if self.lifecycle_state /= Session_Open or else
         self.init_phase /= Running or else self.conn = null
      then
        null;
      else
        display := self.conn;
        self.clipboard_mutex.lock;
        begin
          if not self.clipboard_capability.clear then
            result := Guiyom.Protocol.Clipboard.Submission_Unsupported;
          elsif self.clipboard_request_phase /= Clipboard_No_Request then
            result := Guiyom.Protocol.Clipboard.Submission_Busy;
          else
            Guiyom.Protocol.Clipboard.clear (self.clipboard_pending_write);
            self.clipboard_pending_write :=
              (kind => Guiyom.Protocol.Clipboard.Clear_Work,
               id   => Guiyom.Protocol.Clipboard.NO_REQUEST_ID,
               text => null);
            result   := Guiyom.Protocol.Clipboard.Submission_Accepted;
            accepted := True;
          end if;
        exception
          when others =>
            self.clipboard_mutex.unlock;
            raise;
        end;
        self.clipboard_mutex.unlock;

        if accepted then
          Guiyom.Display.Clipboard.request_processing (display.all);
        end if;
      end if;
    exception
      when others =>
        self.window_finalize_mutex.unlock;
        raise;
    end;
    self.window_finalize_mutex.unlock;
  end clipboard_clear;

  procedure clipboard_request_text
    (self      : in out Context;
     callback  : Guiyom.Protocol.Clipboard.Text_Completion_Callback;
     user_data : System.Address;
     request   : out Guiyom.Protocol.Clipboard.Request_Id;
     result    : out Guiyom.Protocol.Clipboard.Submission_Result)
  is
    display  : Display_Access := null;
    accepted : Boolean := False;
  begin
    if callback = null then
      raise Program_Error with
        "Guiyom.Session: Clipboard request requires a completion callback";
    end if;

    request := Guiyom.Protocol.Clipboard.NO_REQUEST_ID;
    result  := Guiyom.Protocol.Clipboard.Submission_Closed;
    self.window_finalize_mutex.lock;
    begin
      if self.lifecycle_state /= Session_Open or else
         self.init_phase /= Running or else self.conn = null
      then
        null;
      else
        display := self.conn;
        self.clipboard_mutex.lock;
        begin
          if not self.clipboard_capability.text_read then
            result := Guiyom.Protocol.Clipboard.Submission_Unsupported;
          elsif self.clipboard_request_phase /= Clipboard_No_Request then
            result := Guiyom.Protocol.Clipboard.Submission_Busy;
          elsif self.clipboard_next_request =
                  Guiyom.Protocol.Clipboard.NO_REQUEST_ID
          then
            result := Guiyom.Protocol.Clipboard.Submission_Resource_Limit;
          else
            request := self.clipboard_next_request;
            if self.clipboard_next_request =
                 Guiyom.Protocol.Clipboard.Request_Id'last
            then
              -- Never recycle a request identity within the physical Session
              -- storage lifetime.  Reusing 1 here would let an arbitrarily old
              -- public token become authoritative again after 64-bit wrap.
              self.clipboard_next_request :=
                Guiyom.Protocol.Clipboard.NO_REQUEST_ID;
            else
              self.clipboard_next_request := self.clipboard_next_request + 1;
            end if;

            self.clipboard_request_id        := request;
            self.clipboard_request_callback  := callback;
            self.clipboard_request_user_data := user_data;
            self.clipboard_cancel_requested  := False;
            self.clipboard_request_phase     := Clipboard_Request_Pending;
            result   := Guiyom.Protocol.Clipboard.Submission_Accepted;
            accepted := True;
          end if;
        exception
          when others =>
            self.clipboard_mutex.unlock;
            raise;
        end;
        self.clipboard_mutex.unlock;

        if accepted then
          Guiyom.Display.Clipboard.request_processing (display.all);
        end if;
      end if;
    exception
      when others =>
        self.window_finalize_mutex.unlock;
        raise;
    end;
    self.window_finalize_mutex.unlock;
  end clipboard_request_text;

  function clipboard_cancel_request
    (self    : in out Context;
     request : Guiyom.Protocol.Clipboard.Request_Id) return Boolean
  is
    cancelled : Boolean := False;
    wake      : Boolean := False;
  begin
    if request = Guiyom.Protocol.Clipboard.NO_REQUEST_ID then
      return False;
    end if;

    self.clipboard_mutex.lock;
    begin
      if self.clipboard_request_id /= request then
        null;
      else
        case self.clipboard_request_phase is
          when Clipboard_Request_Pending =>
            Guiyom.Protocol.Clipboard.clear (self.clipboard_completion);
            self.clipboard_completion :=
              (id     => request,
               result => Guiyom.Protocol.Clipboard.Completion_Cancelled,
               text   => null);
            self.clipboard_request_phase := Clipboard_Completion_Pending;
            cancelled := True;
            wake      := True;

          when Clipboard_Request_In_Flight =>
            self.clipboard_cancel_requested := True;
            cancelled := True;

          when Clipboard_No_Request | Clipboard_Completion_Pending =>
            null;
        end case;
      end if;
    exception
      when others =>
        self.clipboard_mutex.unlock;
        raise;
    end;
    self.clipboard_mutex.unlock;

    if wake then
      signal_clipboard_callback_opportunity (self);
    end if;
    return cancelled;
  end clipboard_cancel_request;

  procedure clipboard_set_changed_callback
    (self      : in out Context;
     callback  : Guiyom.Protocol.Clipboard.Changed_Callback;
     user_data : System.Address;
     result    : out Guiyom.Protocol.Clipboard.Submission_Result) is
  begin
    if callback = null then
      raise Program_Error with
        "Guiyom.Session: Clipboard changed callback cannot be null";
    end if;

    result := Guiyom.Protocol.Clipboard.Submission_Closed;
    self.window_finalize_mutex.lock;
    begin
      if self.lifecycle_state /= Session_Open or else
         self.init_phase /= Running or else self.conn = null
      then
        null;
      else
        self.clipboard_mutex.lock;
        begin
          if not self.clipboard_capability.change_notifications then
            result := Guiyom.Protocol.Clipboard.Submission_Unsupported;
          elsif self.clipboard_changed_callback /= null then
            result := Guiyom.Protocol.Clipboard.Submission_Busy;
          else
            self.clipboard_changed_callback  := callback;
            self.clipboard_changed_user_data := user_data;
            self.clipboard_changed_pending   := False;
            result := Guiyom.Protocol.Clipboard.Submission_Accepted;
          end if;
        exception
          when others =>
            self.clipboard_mutex.unlock;
            raise;
        end;
        self.clipboard_mutex.unlock;
      end if;
    exception
      when others =>
        self.window_finalize_mutex.unlock;
        raise;
    end;
    self.window_finalize_mutex.unlock;
  end clipboard_set_changed_callback;

  procedure clipboard_clear_changed_callback (self : in out Context) is
  begin
    self.clipboard_mutex.lock;
    begin
      self.clipboard_changed_callback  := null;
      self.clipboard_changed_user_data := System.NULL_ADDRESS;
      self.clipboard_changed_pending   := False;
    exception
      when others =>
        self.clipboard_mutex.unlock;
        raise;
    end;
    self.clipboard_mutex.unlock;
  end clipboard_clear_changed_callback;

  function get_diagnostics_snapshot (self : Context)
  return Guiyom.Diagnostics.Snapshot is
  begin
    return Guiyom.Diagnostics.capture (self.diagnostics);
  end get_diagnostics_snapshot;

  function get_text_layout_factory (self : Context)
  return Guiyom.Text_Layout_Factory.Factory_Access is
  begin
    return self.text_layout_factory;
  end get_text_layout_factory;

  function get_image_resource_factory (self : Context)
  return Guiyom.Image_Resource_Factory.Factory_Access is
  begin
    return self.image_resource_factory;
  end get_image_resource_factory;

  procedure release_provider_ownership (object : in out Context)
  is
    status : Clair.Status.Code;
  begin
    if Guiyom.Runtime.is_active (object.runtime_lease) then
      if object.runtime_owner = null then
        raise Program_Error with
          "Guiyom.Session: Active Runtime lease has no owner";
      end if;

      status := Guiyom.Runtime.release_session_lease
        (object.runtime_owner.all, object.runtime_lease);
      if status /= Clair.Status.OK then
        note_lifecycle_failure_status (object, status);
        raise Retryable_Teardown_Error with
          "Guiyom.Session: Runtime lease release failed";
      end if;

      object.raster_budget := null;
      object.runtime_owner := null;
    elsif object.runtime_owner /= null then
      raise Program_Error with
        "Guiyom.Session: Runtime owner exists without an active lease";
    end if;

    if not object.owns_default_runtime then
      return;
    end if;

    status := Guiyom.Default_Runtime.finalize (object.default_runtime_owner);
    if Guiyom.Default_Runtime.is_empty (object.default_runtime_owner) then
      object.owns_default_runtime := False;
    end if;

    if status /= Clair.Status.OK then
      note_lifecycle_failure_status (object, status);
      if object.owns_default_runtime then
        raise Program_Error with
          "Guiyom.Session: default Runtime teardown retained ownership";
      end if;

      -- Runtime/Provider storage is gone, but an external release reported
      -- failure.  Preserve the completed teardown and report it at the end.
      object.teardown_error_pending := True;
    end if;
  end release_provider_ownership;

  procedure resolve_text_layout_factory (object : in out Context) is
  begin
    object.text_layout_factory :=
      get_session_text_layout_factory (object);

    if object.text_layout_factory = null then
      raise Program_Error with
        "Guiyom.Session: Rendering Profile has no text layout factory";
    end if;
  end resolve_text_layout_factory;

  procedure resolve_image_resource_factory (object : in out Context)
  is
    provider : Guiyom.Graphics_Provider.Provider_Access;
    caps     : Guiyom.Graphics_Provider.Capabilities;
  begin
    object.image_resource_factory :=
      get_session_image_resource_factory (object);

    if object.runtime_owner = null then
      raise Program_Error with "Guiyom.Session: Runtime owner is unavailable";
    end if;

    provider := Guiyom.Runtime.get_graphics_provider (object.runtime_owner.all);
    if provider = null then
      raise Program_Error with
        "Guiyom.Session: Graphics Provider is unavailable";
    end if;
    caps := provider.get_capabilities;

    if caps.supports_images and then object.image_resource_factory = null then
      raise Program_Error with
        "Guiyom.Session: image-capable profile has no image resource factory";
    end if;
  end resolve_image_resource_factory;

  procedure initialize_session_channels (object : in out Context)
  is
    status : Clair.Status.Code;
  begin
    reset_maintenance_state (object);
    reset_window_targeted_work_state (object);
    status := Guiyom.Events.Queue.initialize
      (object.q_event,
       capacity          => Guiyom.MAX_EVENTS_PER_CYCLE * 4,
       reserved_capacity => 1);
    if status /= Clair.Status.OK then
      note_lifecycle_failure_status (object, status);
      raise Program_Error with
        "Guiyom.Session: event queue initialization failed";
    end if;

    begin
      Guiyom.Display_Commands.Channel.initialize
        (object.control_shared'unchecked_access,
         object.control_producer,
         object.control_consumer,
         object.q_event'unchecked_access);
      object.control_ingress_open := True;
    exception
      when others =>
        begin
          status := Guiyom.Display_Commands.Channel.finalize_checked
            (object.control_shared'unchecked_access,
             object.control_producer,
             object.control_consumer);
          if status /= Clair.Status.OK then
            note_lifecycle_failure_status (object, status);
            object.teardown_error_pending := True;
          end if;

          declare
            rollback_status : constant Clair.Status.Code :=
              Guiyom.Events.Queue.finalize (object.q_event);
          begin
            if rollback_status /= Clair.Status.OK then
              Clair.Log.error ("Guiyom.Session: event queue rollback failed");
            end if;
          end;
          if status = Clair.Status.CONTRACT_VIOLATION then
            -- No native release was admitted: preserve ambiguous Wakeup
            -- ownership while the original initialization exception escapes.
            quarantine_teardown (object);
          end if;
        exception
          when others =>
            Clair.Log.error
              ("Guiyom.Session: channel initialization rollback failed");
        end;

        raise;
    end;
  end initialize_session_channels;

  procedure close_control_ingress (object : in out Context) is
  begin
    -- The scalar admission commit shares Render -> C with handoff admission.
    -- No provider/token cleanup or host callback runs in this closure scope.
    object.render_mutex.lock;
    begin
      object.control_mutex.lock;
      object.control_ingress_open := False;
      object.control_mutex.unlock;
    exception
      when others =>
        object.render_mutex.unlock;
        raise;
    end;
    object.render_mutex.unlock;
  end close_control_ingress;

  procedure reset_window_targeted_work_state (object : in out Context) is
  begin
    object.window_temporal_deadlines.reset;

    object.targeted_work_mutex.lock;
    begin
      if object.blocking_work_outstanding /= 0 or else
         object.blocking_work_reserved /= 0 or else object.blocking_work_frames /= 0 or else
         object.blocking_work_waiting /= 0 or else object.blocking_credit_head /= 0 or else
         object.blocking_credit_tail /= 0
      then
        raise Program_Error with "Session: initialization retained blocking ownership";
      end if;
      object.blocking_work_closed := False;
      object.blocking_work_failure_pending := False;
      object.blocking_work_after_settle_for_test := null;
      object.targeted_work :=
        [others => (identity => Guiyom.NULL_WINDOW_IDENTITY, next => 0, others => <>)];
      object.targeted_work_head   := [others => 0];
      object.targeted_work_tail   := [others => 0];
      object.targeted_work_count  := 0;
      object.targeted_kind_count  := [others => 0];
      object.targeted_turn        := False;
      object.targeted_visual_turn := False;
    exception
      when others =>
        object.targeted_work_mutex.unlock;
        raise;
    end;
    object.targeted_work_mutex.unlock;
  end reset_window_targeted_work_state;

  procedure reset_maintenance_state (object : in out Context) is
  begin
    object.maintenance_mutex.lock;
    begin
      if object.maintenance_operation_active or else
         object.maintenance_reschedule_requested or else
         object.maintenance_wakeup_pending
      then
        raise Program_Error with
          "Guiyom.Session: active maintenance state cannot be reset";
      end if;

      object.maintenance_wakeup_pending       := False;
      object.maintenance_operation_active     := False;
      object.maintenance_reschedule_requested := False;
      object.maintenance_wakeup_generation    := 0;
      Guiyom.Diagnostics.Session_Control.reset_maintenance_test_state
        (object.diagnostics);
    exception
      when others =>
        object.maintenance_mutex.unlock;
        raise;
    end;
    object.maintenance_mutex.unlock;
  end reset_maintenance_state;

  procedure request_maintenance_wakeup (self : in out Context)
  is
    generation : Interfaces.Unsigned_64 := 0;
    status     : Clair.Status.Code := Clair.Status.INTERNAL_ERROR;
  begin
    if self.is_finalizing then
      return;
    end if;

    self.maintenance_mutex.lock;
    begin
      if self.is_finalizing then
        self.maintenance_mutex.unlock;
        return;
      elsif self.maintenance_operation_active then
        self.maintenance_reschedule_requested := True;
        self.maintenance_mutex.unlock;
        return;
      elsif self.maintenance_wakeup_pending then
        self.maintenance_mutex.unlock;
        return;
      end if;

      self.maintenance_wakeup_generation :=
        (if self.maintenance_wakeup_generation = Interfaces.Unsigned_64'last
         then 1
         else self.maintenance_wakeup_generation + 1);
      generation                      := self.maintenance_wakeup_generation;
      self.maintenance_wakeup_pending := True;
    exception
      when others =>
        self.maintenance_mutex.unlock;
        raise;
    end;
    self.maintenance_mutex.unlock;

    -- The pending bit is the durable maintenance obligation. Queue readiness is
    -- only its processing hint, so maintenance never needs a semantic event
    -- payload and coalesces with already-queued work.
    if Guiyom.Diagnostics.Session_Control.consume_maintenance_signal_failure
         (self.diagnostics)
    then
      status := Clair.Status.INTERNAL_ERROR;
    else
      begin
        status := Guiyom.Events.Queue.signal_if_empty (self.q_event);
      exception
        when others =>
          status := Clair.Status.INTERNAL_ERROR;
      end;
    end if;

    if status = Clair.Status.OK then
      return;
    end if;

    self.maintenance_mutex.lock;
    begin
      Guiyom.Diagnostics.record_maintenance_signal_failure
        (self.diagnostics, status);

      if self.maintenance_wakeup_pending and then
         self.maintenance_wakeup_generation = generation
      then
        self.maintenance_wakeup_pending := False;
      end if;
    exception
      when others =>
        self.maintenance_mutex.unlock;
        raise;
    end;
    self.maintenance_mutex.unlock;

    Clair.Log.error
      ("Guiyom.Session: maintenance wakeup failed with status" &
       Clair.Status.Code'image (status));
  end request_maintenance_wakeup;

  function try_begin_maintenance_operation
    (self                   : in out Context;
     request_rearm_on_busy : Boolean) return Boolean
  is
    acquired : Boolean := False;
  begin
    self.maintenance_mutex.lock;
    begin
      if request_rearm_on_busy and then self.is_finalizing then
        null;
      elsif self.maintenance_operation_active then
        if request_rearm_on_busy and then not self.is_finalizing then
          self.maintenance_reschedule_requested := True;
        end if;
      else
        self.maintenance_operation_active     := True;
        self.maintenance_reschedule_requested := False;
        self.maintenance_wakeup_pending       := False;
        acquired                              := True;
      end if;
    exception
      when others =>
        self.maintenance_mutex.unlock;
        raise;
    end;
    self.maintenance_mutex.unlock;
    return acquired;
  end try_begin_maintenance_operation;

  procedure finish_maintenance_operation
    (self           : in out Context;
     rearm_required : Boolean;
     allow_rearm    : Boolean)
  is
    rearm : Boolean;
  begin
    self.maintenance_mutex.lock;
    begin
      if not self.maintenance_operation_active then
        raise Program_Error with
          "Guiyom.Session: maintenance operation is not active";
      end if;

      rearm := allow_rearm and then not self.is_finalizing and then
        (rearm_required or else self.maintenance_reschedule_requested);
      self.maintenance_operation_active     := False;
      self.maintenance_reschedule_requested := False;
    exception
      when others =>
        self.maintenance_mutex.unlock;
        raise;
    end;
    self.maintenance_mutex.unlock;

    if rearm then
      request_maintenance_wakeup (self);
    end if;
  end finish_maintenance_operation;

  procedure signal_bootstrap_opportunity (object : in out Context)
  is
    status : Clair.Status.Code;
  begin
    -- Bootstrap requires one Session processing opportunity, not a semantic
    -- event. Existing queued work already owns readiness.
    status := Guiyom.Events.Queue.signal_if_empty (object.q_event);
    if status /= Clair.Status.OK then
      note_lifecycle_failure_status (object, status);
      raise Program_Error with
        "Guiyom.Session: bootstrap processing signal failed";
    end if;
  end signal_bootstrap_opportunity;

  procedure stop_display_recovery_task (object : in out Context)
  is
    recovery_task : Display_Recovery_Task_Access := null;
  begin
    object.display_recovery_mutex.lock;
    begin
      object.is_recovering := False;
      recovery_task        := object.display_recovery_task;
    exception
      when others =>
        object.display_recovery_mutex.unlock;
        raise;
    end;
    object.display_recovery_mutex.unlock;

    if recovery_task /= null and then not recovery_task'terminated then
      recovery_task.stop;
    end if;
    if recovery_task /= null then
      while not recovery_task'terminated loop
        delay 0.001;
      end loop;

      object.display_recovery_mutex.lock;
      begin
        if object.display_recovery_task /= recovery_task then
          raise Program_Error with
            "Guiyom.Session: recovery task ownership changed during join";
        end if;
        object.display_recovery_task := null;
        object.recovery_tick_due := False;
      exception
        when others =>
          object.display_recovery_mutex.unlock;
          raise;
      end;
      object.display_recovery_mutex.unlock;

      free_display_recovery_task (recovery_task);
    end if;
  end stop_display_recovery_task;

  procedure stop_window_temporal_deadline_task (object : in out Context)
  is
    deadline_task : Window_Temporal_Deadline_Task_Access := null;
  begin
    object.window_temporal_deadline_task_mutex.lock;
    begin
      deadline_task := object.window_temporal_deadline_task;
    exception
      when others =>
        object.window_temporal_deadline_task_mutex.unlock;
        raise;
    end;
    object.window_temporal_deadline_task_mutex.unlock;

    if deadline_task /= null and then not deadline_task'terminated then
      object.window_temporal_deadlines.request_stop;
    end if;

    if deadline_task /= null then
      while not deadline_task'terminated loop
        delay 0.001;
      end loop;

      object.window_temporal_deadline_task_mutex.lock;
      begin
        if object.window_temporal_deadline_task /= deadline_task then
          raise Program_Error with
            "Guiyom.Session: Window temporal deadline task ownership changed during join";
        end if;
        object.window_temporal_deadline_task := null;
      exception
        when others =>
          object.window_temporal_deadline_task_mutex.unlock;
          raise;
      end;
      object.window_temporal_deadline_task_mutex.unlock;

      free_window_temporal_deadline_task (deadline_task);
    end if;
  end stop_window_temporal_deadline_task;

  procedure advance_teardown
    (object        : in out Context;
     expected_step : Session_Teardown_Step;
     next_step     : Session_Teardown_Step) is
  begin
    object.window_finalize_mutex.lock;
    begin
      if not object.finalize_operation_active or else
         object.lifecycle_state /= Session_Closing or else
         object.next_teardown_step /= expected_step
      then
        raise Program_Error with
          "Guiyom.Session: invalid teardown step transition";
      end if;
      object.next_teardown_step := next_step;
      assert_lifecycle_combination_locked (object);
    exception
      when others =>
        object.window_finalize_mutex.unlock;
        raise;
    end;
    object.window_finalize_mutex.unlock;
  end advance_teardown;

  procedure quarantine_teardown (object : in out Context)
  is
    published : Boolean;
    active    : Boolean;
  begin
    Window_Registry.publish_z_stop_gate
      (object, force => True, published => published,
       active_snapshot_exists => active);
    pragma unreferenced (published, active);
    object.recovery_publish_test_barrier.note_finalization_requested;
    Window_Registry.quarantine (object);
    object.window_finalize_mutex.lock;
    begin
      if object.ordinary_control /= null then
        object.ordinary_control.close_source
          (Interfaces.Unsigned_64(object.display_lifetime_generation));
        -- Conservative bounded failure retention, including pre-bind quarantine.
        -- Exactly one passive allocation is detached under the lifecycle owner;
        -- repeated quarantine neither allocates nor frees a surviving borrower.
        object.ordinary_presentation.value := null;
      end if;
      object.lifecycle_state := Session_Quarantined;
      if object.teardown_mode = No_Teardown then
        object.teardown_mode :=
          (if object.initialization_operation_active
           then Initialization_Rollback
           else Normal_Finalize);
        object.next_teardown_step := Quiesce_Recovery_Transition;
      end if;
      object.finalize_operation_active       := False;
      object.initialization_operation_active := False;
      assert_lifecycle_combination_locked (object);
    exception
      when others =>
        object.window_finalize_mutex.unlock;
        raise;
    end;
    object.window_finalize_mutex.unlock;
  end quarantine_teardown;

  function session_is_quarantined (object : in out Context) return Boolean
  is
    result : Boolean;
  begin
    object.window_finalize_mutex.lock;
    begin
      result := object.lifecycle_state = Session_Quarantined;
    exception
      when others =>
        object.window_finalize_mutex.unlock;
        raise;
    end;
    object.window_finalize_mutex.unlock;
    return result;
  end session_is_quarantined;

  procedure quarantine_from_window_registry (self : in out Context) is
  begin
    if not session_is_quarantined (self) then
      quarantine_teardown (self);
    end if;

    -- Registry callers reach this hook without R or Z.  Stop admission first,
    -- then let already-issued terminal-authority publishers finish before DR
    -- stabilization.  No ownership-ambiguous cleanup is attempted here.
    Window_Registry.wait_for_terminal_authority_operations (self);
    self.display_recovery_mutex.lock;
    begin
      self.is_recovering                   := False;
      self.is_snapshot_pending             := False;
      self.snapshot_retry_on_recovery_tick := False;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
  end quarantine_from_window_registry;

  procedure quiesce_window_registry (object : in out Context)
  is
    processed        : Natural;
    durable_progress : Boolean;
    work_remaining   : Boolean;
    gc_pending_before : Natural;
    gc_pending_after  : Natural;
    operation_acquired : Boolean := False;
    diagnostic_snapshot : Guiyom.Diagnostics.Snapshot;
  begin
    operation_acquired := try_begin_maintenance_operation
      (object, request_rearm_on_busy => False);
    if not operation_acquired then
      raise Retryable_Teardown_Error with
        "Guiyom.Session: Window maintenance operation remains active";
    end if;

    loop
      Window_Registry.process_maintenance
        (object,
         max_work         => MAINTENANCE_WORK_BUDGET,
         processed        => processed,
         durable_progress => durable_progress,
         work_remaining   => work_remaining);
      pragma assert (processed <= MAINTENANCE_WORK_BUDGET);
      pragma assert (not durable_progress or else processed > 0);

      if session_is_quarantined (object) then
        raise Program_Error with
          "Guiyom.Session: Window maintenance entered quarantine";
      end if;

      gc_pending_before := widget_gc_pending_count (object);
      process_widget_gc (object);
      gc_pending_after := widget_gc_pending_count (object);
      durable_progress := durable_progress or else
        gc_pending_after < gc_pending_before;
      work_remaining := work_remaining or else gc_pending_after /= 0;

      exit when not work_remaining;
      if not durable_progress then
        raise Retryable_Teardown_Error with
          "Guiyom.Session: Window maintenance remains pending without " &
          "durable progress";
      end if;
    end loop;

    finish_maintenance_operation
      (object, rearm_required => False, allow_rearm => False);
    operation_acquired := False;

    object.maintenance_mutex.lock;
    begin
      object.maintenance_wakeup_pending := False;
      diagnostic_snapshot               :=
        Guiyom.Diagnostics.capture (object.diagnostics);
      if diagnostic_snapshot.maintenance_signal_failed then
        note_lifecycle_failure_status
          (object, diagnostic_snapshot.maintenance_signal_status);
        object.teardown_error_pending := True;
      end if;
    exception
      when others =>
        object.maintenance_mutex.unlock;
        raise;
    end;
    object.maintenance_mutex.unlock;

    Window_Registry.require_quiescent (object);
  exception
    when others =>
      if operation_acquired then
        finish_maintenance_operation
          (object, rearm_required => False, allow_rearm => False);
      end if;
      raise;
  end quiesce_window_registry;

  procedure require_maintenance_quiescent (object : in out Context)
  is
    wake_pending    : Boolean;
    operation_active : Boolean;
    rearm_requested : Boolean;
  begin
    if Window_Registry.maintenance_work_count (object) /= 0 then
      raise Program_Error with
        "Guiyom.Session: maintenance work remains before queue finalization";
    end if;
    Widget_GC.require_quiescent (object.widget_gc);

    object.maintenance_mutex.lock;
    begin
      wake_pending     := object.maintenance_wakeup_pending;
      operation_active := object.maintenance_operation_active;
      rearm_requested  := object.maintenance_reschedule_requested;
    exception
      when others =>
        object.maintenance_mutex.unlock;
        raise;
    end;
    object.maintenance_mutex.unlock;
    if wake_pending then
      raise Program_Error with
        "Guiyom.Session: maintenance wake remains before queue finalization";
    elsif operation_active or else rearm_requested then
      raise Program_Error with
        "Guiyom.Session: maintenance operation remains before queue " &
        "finalization";
    end if;
  end require_maintenance_quiescent;

  procedure run_teardown (object : in out Context)
  is
    step      : Session_Teardown_Step;
    result    : Display_Release_Result;
    status    : Clair.Status.Code;
    published : Boolean;
    active    : Boolean;
    preflight : Window_Registry.Finalize_Preflight_Result;
    report_failure : Boolean := False;
  begin
    loop
      object.window_finalize_mutex.lock;
      step := object.next_teardown_step;
      object.window_finalize_mutex.unlock;

      case step is
        when Publish_Stop_Gate =>
          if object.teardown_mode /= Initialization_Rollback then
            raise Program_Error with
              "Guiyom.Session: unexpected stop-gate teardown entry";
          end if;

          -- Initialization rollback never admits Window ownership.  Its
          -- Registry transition therefore validates absence of authority
          -- instead of applying the normal live-Window pre-commit contract.
          Window_Registry.begin_initialization_rollback (object, preflight);
          if preflight /= Window_Registry.Finalize_Ready then
            quarantine_teardown (object);
            raise Program_Error with
              "Guiyom.Session: initialization rollback Registry blocker";
          end if;

          Window_Registry.publish_z_stop_gate
            (object, force => True, published => published,
             active_snapshot_exists => active);
          pragma assert (published);
          if active then
            quarantine_teardown (object);
            raise Program_Error with
              "Guiyom.Session: rollback found an active Z snapshot";
          end if;
          object.recovery_publish_test_barrier.note_finalization_requested;
          advance_teardown
            (object, Publish_Stop_Gate, Quiesce_Recovery_Transition);

        when Quiesce_Recovery_Transition =>
          -- No Registry or Z lock is held while waiting for DR.
          object.display_recovery_mutex.lock;
          begin
            object.is_recovering                   := False;
            object.is_snapshot_pending             := False;
            object.snapshot_retry_on_recovery_tick := False;
            if Window_Registry.native_stop_started (object) and then
               not Window_Registry.native_stop_completed (object)
            then
              -- Logical retirement may itself wait on native Destroy authority.
              -- Complete the existing native transaction first, without
              -- destroying live Widgets or reopening their admission.
              begin
                reconnect_display (object);
              exception
                when Retryable_Display_Release =>
                  raise Retryable_Teardown_Error with
                    "Guiyom.Session: terminal native release remains retryable";
              end;
            end if;
          exception
            when others =>
              object.display_recovery_mutex.unlock;
              raise;
          end;
          object.display_recovery_mutex.unlock;

          if object.pause_display_finalization_for_test then
            object.display_finalization_paused_for_test := True;
            while object.pause_display_finalization_for_test loop
              delay 0.001;
            end loop;
            object.display_finalization_paused_for_test := False;
          end if;
          advance_teardown
            (object, Quiesce_Recovery_Transition,
             Quiesce_Window_Registry);

        when Quiesce_Window_Registry =>
          quiesce_window_registry (object);
          advance_teardown
            (object, Quiesce_Window_Registry, Close_Control_Ingress);

        when Close_Control_Ingress =>
          if object.init_phase in Channels_Ready | Display_Ready |
                                  Renderer_Ready | Running
          then
            close_control_ingress (object);
          end if;
          advance_teardown (object, Close_Control_Ingress, Stop_Renderer);

        when Stop_Renderer =>
          object.renderer_stop_requested := True;
          cancel_renderer_raster_wait (object);
          if object.init_phase in Renderer_Ready | Running then
            Guiyom.Renderer.stop_loop (object.renderer);
          end if;
          abandon_renderer_raster_wait (object);
          advance_teardown (object, Stop_Renderer, Join_Recovery_Task);

        when Join_Recovery_Task =>
          stop_display_recovery_task (object);
          advance_teardown
            (object, Join_Recovery_Task, Join_Window_Temporal_Deadline_Task);

        when Join_Window_Temporal_Deadline_Task =>
          stop_window_temporal_deadline_task (object);
          advance_teardown
            (object,
             Join_Window_Temporal_Deadline_Task,
             Join_Blocking_Work);

        when Join_Blocking_Work =>
          shutdown_blocking_work (object);
          advance_teardown
            (object, Join_Blocking_Work, Prepare_Display_Release);

        when Prepare_Display_Release =>
          prepare_display_release
            (object, capture_diagnostics => True, result => result);
          case result is
            when Display_Release_Completed =>
              advance_teardown
                (object, Prepare_Display_Release, Finalize_Clipboard);
            when Display_Release_Retryable =>
              raise Retryable_Teardown_Error with
                "Guiyom.Session: Display release preparation is retryable";
            when Display_Release_Unknown =>
              quarantine_teardown (object);
              raise Program_Error with
                "Guiyom.Session: Display release preparation is unknown";
          end case;

        when Finalize_Clipboard =>
          finalize_clipboard_state (object);
          advance_teardown
            (object, Finalize_Clipboard, Release_Display_Instance);

        when Release_Display_Instance =>
          release_prepared_display_storage (object, result);
          case result is
            when Display_Release_Completed =>
              advance_teardown
                (object, Release_Display_Instance, Release_Display_Channels);
            when Display_Release_Retryable =>
              raise Retryable_Teardown_Error with
                "Guiyom.Session: Display storage release is retryable";
            when Display_Release_Unknown =>
              quarantine_teardown (object);
              raise Program_Error with
                "Guiyom.Session: Display storage ownership is unknown";
          end case;

        when Release_Display_Channels =>
          release_pending_display_channels (object, result);
          if result = Display_Release_Unknown then
            quarantine_teardown (object);
            raise Program_Error with
              "Guiyom.Session: Display channel ownership is unknown";
          elsif result = Display_Release_Retryable then
            raise Retryable_Teardown_Error with
              "Guiyom.Session: Display channel release is retryable";
          end if;
          advance_teardown
            (object, Release_Display_Channels, Finalize_Control_Channel);

        when Finalize_Control_Channel =>
          if object.init_phase in Channels_Ready | Display_Ready |
                                  Renderer_Ready | Running
          then
            status := Guiyom.Display_Commands.Channel.finalize_checked
              (object.control_shared'unchecked_access,
               object.control_producer,
               object.control_consumer);
            if status /= Clair.Status.OK then
              note_lifecycle_failure_status (object, status);
              if status = Clair.Status.CONTRACT_VIOLATION then
                raise Program_Error with
                  "Guiyom.Session: control Wakeup ownership is invalid";
              end if;
              object.teardown_error_pending := True;
            end if;
          end if;
          advance_teardown (object, Finalize_Control_Channel, Flush_Widget_GC);

        when Flush_Widget_GC =>
          Widget_GC.flush_all (object.widget_gc);
          advance_teardown (object, Flush_Widget_GC, Finalize_Event_Queue);

        when Finalize_Event_Queue =>
          require_maintenance_quiescent (object);
          if object.init_phase in Channels_Ready | Display_Ready |
                                  Renderer_Ready | Running
          then
            status := Guiyom.Events.Queue.finalize (object.q_event);
            if status /= Clair.Status.OK then
              note_lifecycle_failure_status (object, status);
              object.teardown_error_pending := True;
            end if;
          end if;
          advance_teardown (object, Finalize_Event_Queue, Clear_Typography);

        when Clear_Typography =>
          clear_typography_layout_bindings (object);
          object.text_layout_factory := null;
          object.image_resource_factory    := null;
          advance_teardown (object, Clear_Typography, Release_Provider);

        when Release_Provider =>
          if object.init_phase /= Uninitialized then
            release_provider_ownership (object);
          end if;
          advance_teardown (object, Release_Provider, Teardown_Completed);

        when Teardown_Completed =>
          pragma assert
            (not Guiyom.Runtime.is_active (object.runtime_lease) and then
             object.runtime_owner = null and then
             not object.owns_default_runtime and then
             Guiyom.Default_Runtime.is_empty
               (object.default_runtime_owner));
          object.conn                     := null;
          object.prepared_display         := (others => <>);
          object.pending_display_channels := null;
          object.display_recovery_task    := null;
          object.window_temporal_deadline_task := null;
          reset_window_targeted_work_state (object);
          object.is_recovering                   := False;
          object.is_snapshot_pending             := False;
          object.snapshot_retry_on_recovery_tick := False;
          object.is_initialized           := False;
          object.init_phase               := Uninitialized;
          object.runtime_owner            := null;
          object.owns_default_runtime     := False;
          reset_maintenance_state (object);
          Window_Registry.complete_finalize (object);

          object.window_finalize_mutex.lock;
          begin
            report_failure                   := object.teardown_error_pending;
            object.teardown_error_pending    := False;
            object.lifecycle_state           := Session_Closed;
            object.teardown_mode             := No_Teardown;
            object.finalize_operation_active := False;
            object.is_finalizing             := False;
            assert_lifecycle_combination_locked (object);
          exception
            when others =>
              object.window_finalize_mutex.unlock;
              raise;
          end;
          object.window_finalize_mutex.unlock;

          if report_failure then
            raise Completed_Teardown_Error;
          end if;
          return;
      end case;
    end loop;
  exception
    when Completed_Teardown_Error =>
      raise Program_Error with
        "Guiyom.Session: teardown completed with an external failure";

    when error : Retryable_Teardown_Error =>
      object.window_finalize_mutex.lock;
      begin
        if object.lifecycle_state /= Session_Closing then
          raise Program_Error with
            "Guiyom.Session: retryable teardown left Closing state";
        end if;
        object.finalize_operation_active := False;
        assert_lifecycle_combination_locked (object);
      exception
        when others =>
          object.window_finalize_mutex.unlock;
          raise;
      end;
      object.window_finalize_mutex.unlock;
      raise Program_Error with
        "Guiyom.Session: teardown remains retryable at " &
        Session_Teardown_Step'image (step) & ": " &
        Ada.Exceptions.exception_message (error);

    when others =>
      quarantine_from_window_registry (object);
      raise;
  end run_teardown;

  procedure start_initialization_rollback (object : in out Context) is
  begin
    object.window_finalize_mutex.lock;
    begin
      object.initialization_operation_active := False;
      object.lifecycle_state                 := Session_Closing;
      object.teardown_mode                   := Initialization_Rollback;
      object.next_teardown_step              := Publish_Stop_Gate;
      object.finalize_operation_active       := True;
      assert_lifecycle_combination_locked (object);
    exception
      when others =>
        object.window_finalize_mutex.unlock;
        raise;
    end;
    object.window_finalize_mutex.unlock;
    run_teardown (object);
  end start_initialization_rollback;

  procedure begin_initialization (object : in out Context) is
  begin
    object.window_finalize_mutex.lock;

    begin
      if object.lifecycle_state /= Session_Closed or else
         object.teardown_mode /= No_Teardown or else
         object.next_teardown_step /= Teardown_Completed or else
         object.finalize_operation_active or else
         object.initialization_operation_active
      then
        raise Program_Error with
          "Guiyom.Session: initialization is not currently permitted";
      end if;
      -- Acquire diagnostic storage before publishing initialization admission.
      -- First construction is owner-exclusive, including diagnostic queries.
      Guiyom.Diagnostics.start_epoch (object.diagnostics);
      Ordinary_Presentation_Storage.acquire (object.ordinary_presentation);
      object.ordinary_control := Guiyom.Display_Channels.Ordinary_Presentation_Access
        (object.ordinary_presentation.value);
      object.initialization_operation_active := True;
      object.teardown_error_pending          := False;
      object.lifecycle_failure_status        := Clair.Status.OK;
      assert_lifecycle_combination_locked (object);
    exception
      when others =>
        object.window_finalize_mutex.unlock;
        raise;
    end;

    object.window_finalize_mutex.unlock;
  end begin_initialization;

  procedure complete_initialization (object : in out Context) is
  begin
    object.window_finalize_mutex.lock;
    begin
      if not object.initialization_operation_active or else
         object.init_phase /= Running or else not object.is_initialized
      then
        raise Program_Error with
          "Guiyom.Session: initialization completion state mismatch";
      end if;
      object.initialization_operation_active := False;
      object.lifecycle_state                 := Session_Open;
      assert_lifecycle_combination_locked (object);
    exception
      when others =>
        object.window_finalize_mutex.unlock;
        raise;
    end;
    object.window_finalize_mutex.unlock;
  end complete_initialization;

  procedure initialize (object : in out Context)
  is
    runtime : Guiyom.Default_Runtime.Runtime_Access := null;
    status  : Clair.Status.Code;
  begin
    if object.is_initialized then
      return;
    end if;

    begin_initialization (object);

    begin
      if object.init_phase /= Uninitialized or else
         object.runtime_owner /= null or else
         Guiyom.Runtime.is_active (object.runtime_lease) or else
         object.owns_default_runtime or else
         not Guiyom.Default_Runtime.is_empty (object.default_runtime_owner)
      then
        raise Program_Error with
          "Guiyom.Session: inconsistent default Runtime state";
      end if;

      -- The compatibility no-Runtime API owns a target-selected Runtime
      -- locally.  From the lease onward it uses the exact same Runtime,
      -- Provider, Factory, Display-instance, and teardown contracts as the
      -- explicit Runtime overload.
      object.owns_default_runtime := True;
      object.init_phase           := Default_Runtime_Prepared;

      status := Guiyom.Default_Runtime.initialize
        (object.default_runtime_owner);
      if status /= Clair.Status.OK then
        note_lifecycle_failure_status (object, status);
        raise Program_Error with
          "Guiyom.Session: default Runtime initialization failed with status" &
          Clair.Status.Code'image (status);
      end if;

      runtime := Guiyom.Default_Runtime.get_runtime
        (object.default_runtime_owner);
      if runtime = null then
        raise Program_Error with
          "Guiyom.Session: default Runtime owner published no Runtime";
      end if;

      status := Guiyom.Runtime.acquire_session_lease
        (runtime.all, object.runtime_lease);
      if status /= Clair.Status.OK then
        note_lifecycle_failure_status (object, status);
        raise Program_Error with
          "Guiyom.Session: default Runtime lease acquisition failed";
      end if;

      object.runtime_owner := runtime;
      object.init_phase    := Runtime_Lease_Ready;

      object.recovery_publish_test_barrier.reset;
      object.recovery_tick_due := False;
      object.recovery_tick_timeout_count_for_test := 0;
      object.native_source_invalidated := False;
      object.native_input_reset_due := False;
      Guiyom.Diagnostics.Session_Control
        .reset_snapshot_recovery_publish_counts (object.diagnostics);
      Window_Registry.initialize (object);

      resolve_text_layout_factory (object);
      resolve_image_resource_factory (object);

      initialize_session_channels (object);
      object.init_phase := Channels_Ready;

      initialize_display_for_session (object);

      signal_bootstrap_opportunity (object);

      object.is_initialized := True;
      object.init_phase     := Running;
      complete_initialization (object);
    exception
      when others =>
        if not session_is_quarantined (object) then
          begin
            start_initialization_rollback (object);
          exception
            when cleanup_error : others =>
              report_initialization_cleanup_failure
                ("rollback", cleanup_error);
          end;
        end if;
        raise;
    end;
  end initialize;

  procedure initialize
    (object  : in out Context;
     runtime : aliased in out Guiyom.Runtime.Context)
  is
    status : Clair.Status.Code;
  begin
    if object.is_initialized then
      if object.runtime_owner /= null and then
         object.runtime_owner.all'address = runtime'address and then
         Guiyom.Runtime.is_active (object.runtime_lease)
      then
        return;
      end if;

      raise Program_Error with
        "Guiyom.Session: Session is already initialized";
    end if;

    begin_initialization (object);

    begin
      if object.init_phase /= Uninitialized or else
         object.runtime_owner /= null or else
         Guiyom.Runtime.is_active (object.runtime_lease) or else
         object.owns_default_runtime or else
         not Guiyom.Default_Runtime.is_empty (object.default_runtime_owner)
      then
        raise Program_Error with
          "Guiyom.Session: Session has inconsistent initialization state";
      end if;

      status := Guiyom.Runtime.acquire_session_lease
        (runtime, object.runtime_lease);
      if status /= Clair.Status.OK then
        note_lifecycle_failure_status (object, status);
        raise Program_Error with
          "Guiyom.Session: Runtime lease acquisition failed";
      end if;

      object.recovery_publish_test_barrier.reset;
      object.recovery_tick_due := False;
      object.recovery_tick_timeout_count_for_test := 0;
      object.native_source_invalidated := False;
      object.native_input_reset_due := False;
      Guiyom.Diagnostics.Session_Control
        .reset_snapshot_recovery_publish_counts (object.diagnostics);
      object.runtime_owner := runtime'unchecked_access;
      object.init_phase    := Runtime_Lease_Ready;
      Window_Registry.initialize (object);

      resolve_text_layout_factory (object);
      resolve_image_resource_factory (object);

      initialize_session_channels (object);
      object.init_phase := Channels_Ready;

      initialize_display_for_session (object);

      signal_bootstrap_opportunity (object);

      object.is_initialized := True;
      object.init_phase     := Running;
      complete_initialization (object);
    exception
      when others =>
        if not session_is_quarantined (object) then
          begin
            start_initialization_rollback (object);
          exception
            when cleanup_error : others =>
              report_initialization_cleanup_failure
                ("rollback", cleanup_error);
          end;
        end if;
        raise;
    end;
  end initialize;

  function get_lifecycle_state
    (object : in out Context) return Session_Lifecycle_State
  is
    result : Session_Lifecycle_State;
  begin
    object.window_finalize_mutex.lock;
    begin
      result := object.lifecycle_state;
    exception
      when others =>
        object.window_finalize_mutex.unlock;
        raise;
    end;
    object.window_finalize_mutex.unlock;
    return result;
  end get_lifecycle_state;

  function is_closed (object : in out Context) return Boolean
  is
  begin
    return get_lifecycle_state (object) = Session_Closed;
  end is_closed;

  function query_usable_area
    (self : in out Context;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Usable_Area_Query_Result
  is
    result : Guiyom.Usable_Area_Query_Result;
  begin
    -- Display recovery/finalization also owns replacement of `conn`.  Holding
    -- this boundary for the complete fixed-size query pins the exact EBRA
    -- instance without publishing a monitor/output object into Session state.
    self.display_recovery_mutex.lock;
    begin
      if self.is_finalizing or else
         self.init_phase /= Running or else
         self.conn = null
      then
        raise Program_Error with
          "Guiyom.Session: usable-area query requires a running Session";
      end if;

      result := self.conn.query_usable_area (x, y);
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
    return result;
  end query_usable_area;

  function get_lifecycle_failure_status
    (object : in out Context) return Clair.Status.Code
  is
    result : Clair.Status.Code;
  begin
    object.window_finalize_mutex.lock;
    begin
      result := object.lifecycle_failure_status;
    exception
      when others =>
        object.window_finalize_mutex.unlock;
        raise;
    end;
    object.window_finalize_mutex.unlock;
    return result;
  end get_lifecycle_failure_status;

  procedure finalize (object : in out Context)
  is
    state     : Session_Lifecycle_State;
    mode      : Session_Teardown_Mode;
    preflight : Window_Registry.Finalize_Preflight_Result;
    published : Boolean;
    active_z  : Boolean;
    operation_acquired         : Boolean := False;
    registry_preflight_active : Boolean := False;
    teardown_owns_failure     : Boolean := False;
  begin
    object.window_finalize_mutex.lock;
    begin
      state := object.lifecycle_state;
      mode  := object.teardown_mode;
      object.lifecycle_failure_status := Clair.Status.OK;
      if state = Session_Closed then
        if object.initialization_operation_active then
          raise Program_Error with
            "Guiyom.Session: initialization operation is active";
        end if;
        raise Program_Error with
          "Guiyom.Session: Session is already closed";
      end if;
      if object.finalize_operation_active then
        raise Program_Error with
          "Guiyom.Session: another finalization operation is active";
      end if;
      -- The Runtime lease pins this exact Provider even during Display
      -- replacement. Validate before any teardown publication or recovery wait.
      if object.runtime_owner /= null then
        Guiyom.Runtime.get_display_provider (object.runtime_owner.all)
          .validate_session_teardown_context;
      end if;
      object.finalize_operation_active := True;
      operation_acquired               := True;
      assert_lifecycle_combination_locked (object);
    exception
      when others =>
        object.window_finalize_mutex.unlock;
        raise;
    end;
    object.window_finalize_mutex.unlock;

    if state = Session_Quarantined then
      -- The stop gate was already published by the fatal transition.  Wait
      -- only for a pre-existing recovery transition; never retry ownership-
      -- ambiguous cleanup.
      object.recovery_publish_test_barrier.note_finalization_requested;
      Window_Registry.wait_for_terminal_authority_operations (object);
      object.display_recovery_mutex.lock;
      object.display_recovery_mutex.unlock;
      object.window_finalize_mutex.lock;
      object.finalize_operation_active := False;
      object.window_finalize_mutex.unlock;
      raise Program_Error with "Guiyom.Session: Session is quarantined";
    end if;

    if state = Session_Closing then
      if mode = No_Teardown then
        object.window_finalize_mutex.lock;
        object.finalize_operation_active := False;
        object.window_finalize_mutex.unlock;
        raise Program_Error with "Guiyom.Session: invalid Closing state";
      end if;
      teardown_owns_failure := True;
      run_teardown (object);
      return;
    end if;

    registry_preflight_active := True;
    Window_Registry.begin_finalize_preflight (object, preflight);
    if preflight = Window_Registry.Finalize_Retryable_Blocker then
      if object.pause_finalize_retryable_for_test then
        object.finalize_retryable_paused_for_test := True;
        while object.pause_finalize_retryable_for_test loop delay 0.001; end loop;
        object.finalize_retryable_paused_for_test := False;
      end if;
      Window_Registry.rollback_finalize_preflight (object);
      registry_preflight_active := False;
      object.window_finalize_mutex.lock;
      object.finalize_operation_active := False;
      assert_lifecycle_combination_locked (object);
      object.window_finalize_mutex.unlock;
      raise Program_Error with
        "Guiyom.Session: active Window lifetime blocks finalization";
    end if;

    Window_Registry.publish_z_stop_gate
      (object,
       force => preflight = Window_Registry.Finalize_Fatal_Blocker,
       published => published,
       active_snapshot_exists => active_z);

    if not published then
      Window_Registry.rollback_finalize_preflight (object);
      registry_preflight_active := False;
      object.window_finalize_mutex.lock;
      object.finalize_operation_active := False;
      assert_lifecycle_combination_locked (object);
      object.window_finalize_mutex.unlock;
      raise Program_Error with
        "Guiyom.Session: active Z snapshot blocks finalization";
    end if;

    object.recovery_publish_test_barrier.note_finalization_requested;
    object.window_finalize_mutex.lock;
    object.teardown_mode      := Normal_Finalize;
    object.next_teardown_step := Quiesce_Recovery_Transition;
    object.lifecycle_state    :=
      (if preflight = Window_Registry.Finalize_Fatal_Blocker
       then Session_Quarantined
       else Session_Closing);
    assert_lifecycle_combination_locked (object);
    object.window_finalize_mutex.unlock;
    registry_preflight_active := False;

    if preflight = Window_Registry.Finalize_Fatal_Blocker then
      -- Fatal ownership ambiguity wins over an active Z snapshot.  Existing
      -- snapshot tokens may return, but no new operation or cleanup may begin.
      Window_Registry.wait_for_terminal_authority_operations (object);
      object.display_recovery_mutex.lock;
      object.is_recovering                   := False;
      object.is_snapshot_pending             := False;
      object.snapshot_retry_on_recovery_tick := False;
      object.display_recovery_mutex.unlock;
      object.window_finalize_mutex.lock;
      object.finalize_operation_active := False;
      object.window_finalize_mutex.unlock;
      raise Program_Error with
        "Guiyom.Session: fatal Window lifetime blocker";
    end if;

    pragma assert (not active_z);
    teardown_owns_failure := True;
    run_teardown (object);
  exception
    when others =>
      if teardown_owns_failure then
        raise;
      elsif registry_preflight_active then
        quarantine_from_window_registry (object);
      elsif operation_acquired then
        object.window_finalize_mutex.lock;
        object.finalize_operation_active := False;
        object.window_finalize_mutex.unlock;
      end if;
      raise;
  end finalize;

  function get_event_queue_fd (self : in out Context)
  return Clair.IO.Descriptor is
  begin
    return Guiyom.Events.Queue.get_event_fd (self.q_event);
  end get_event_queue_fd;

  function get_event_queue_native_handle (self : in out Context)
  return System.Address is
  begin
    return Guiyom.Events.Queue.get_native_handle (self.q_event);
  end get_event_queue_native_handle;

  -----------------------------------------------------------------------------
  -- Main Loop Event Dispatcher
  -----------------------------------------------------------------------------

  procedure register_event_sources
    (self                 : in out Context;
     registration_context : System.Address;
     callback             : not null Add_Watch_Callback) is
  begin
    callback
      (registration_context => registration_context,
       fd      => Guiyom.Events.Queue.get_event_fd (self.q_event),
       events  => POLLIN,
       data    => to_address (self'unchecked_access),
       handler => dispatch_event'access);
  end register_event_sources;

  procedure clear_typography_layout_bindings (object : in out Context) is
  begin
    Window_Registry.clear_typography_bindings (object);
  end clear_typography_layout_bindings;

  procedure dispatch_z_order_snapshot
    (self : in out Context;
     ev   : access Guiyom.Events.Event) is
  begin
    Window_Registry.dispatch_z_snapshot (self, ev);
  end dispatch_z_order_snapshot;

  procedure process_maintenance_opportunity (self : in out Context)
  is
    processed        : Natural;
    durable_progress : Boolean := False;
    work_remaining   : Boolean := False;
    rearm_required   : Boolean := False;
  begin
    if self.is_finalizing then
      return;
    end if;

    -- The operation permit serializes dispatch and finalization maintenance.
    -- Producers arriving during this pass set the rearm bit, closing the race
    -- with the final work-count observation.
    if not try_begin_maintenance_operation
      (self, request_rearm_on_busy => True)
    then
      return;
    end if;

    begin
      Window_Registry.process_maintenance
        (self,
         max_work         => MAINTENANCE_WORK_BUDGET,
         processed        => processed,
         durable_progress => durable_progress,
         work_remaining   => work_remaining);
      pragma assert (processed <= MAINTENANCE_WORK_BUDGET);
      pragma assert (not durable_progress or else processed > 0);
      Guiyom.Diagnostics.Session_Control.record_last_maintenance_processed
        (self.diagnostics, processed);

      if not self.is_finalizing then
        Widget_GC.process_gc (self.widget_gc);
        work_remaining := work_remaining or else
          Widget_GC.pending_count (self.widget_gc) /= 0;
      end if;
    exception
      when others =>
        finish_maintenance_operation
          (self, rearm_required => False, allow_rearm => False);
        if not self.is_finalizing then
          quarantine_from_window_registry (self);
        end if;
        raise;
    end;

    work_remaining := work_remaining or else
      Widget_GC.pending_count (self.widget_gc) /= 0;
    if work_remaining then
      rearm_required :=
        Window_Registry.maintenance_rearm_required (self) or else
        Widget_GC.pending_count (self.widget_gc) /= 0;
    end if;
    finish_maintenance_operation (self, rearm_required, allow_rearm => True);
  end process_maintenance_opportunity;

  procedure process_input_reset
    (self : in out Context;
     ev   : access Guiyom.Events.Event) is
  begin
    Clair.Log.warning
      ("Guiyom: input continuity lost; publishing Session-wide reset.");
    self.last_state_seq := self.latest_event_seq;
    -- Input_Reset is intentionally Session-wide semantic work. Widgets whose
    -- transient presentation actually changes publish their own exact Window
    -- paint obligations; the Session does not manufacture a repaint wave.
    dispatch_z_order_snapshot (self, ev);
  end process_input_reset;

  procedure deliver_native_input_reset_if_due (self : in out Context) is
  begin
    if not self.native_input_reset_due then
      return;
    end if;
    -- Dispatch outside display_recovery_mutex while LCBS Window identities
    -- are live. A terminal failure cancels existing input before reconnect;
    -- successful non-terminal replacement admission publishes the same
    -- obligation before reconnect, so snapshot capture follows settlement.
    self.native_input_reset_due := False;
    declare
      reset_event : aliased Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Input_Reset,
         source => Guiyom.Events.Native_Input,
         others => <>);
    begin
      process_input_reset (self, reset_event'unchecked_access);
    end;
  end deliver_native_input_reset_if_due;

  procedure begin_display_recovery_processing
    (self : in out Context; recovery_due : out Boolean) is
  begin
    self.display_recovery_mutex.lock;
    begin
      self.recovery_dispatch_epoch := self.recovery_dispatch_epoch + 1;
      -- Consume the already-due coalesced recovery obligation in the same
      -- mutex acquisition required for the ordinary Session opportunity.
      recovery_due := self.recovery_tick_due;
      self.recovery_tick_due := False;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
  end begin_display_recovery_processing;

  function establish_display_recovery_owner_locked (self : in out Context)
  return Boolean
  is
    candidate       : Display_Recovery_Task_Access := null;
    startup_success : Boolean := False;
  begin
    begin
      if self.init_phase /= Running or else self.is_finalizing then
        return False;
      end if;

      if self.display_recovery_task /= null and then
         self.display_recovery_task'terminated
      then
        wait_and_free_display_recovery_task (self.display_recovery_task);
        self.is_recovering := False;
      end if;

      if self.display_recovery_task /= null then
        self.is_recovering := True;
        return True;
      end if;

      self.is_recovering := False;
      if self.last_recovery_attempt_epoch = self.recovery_dispatch_epoch then
        return False;
      end if;
      self.last_recovery_attempt_epoch := self.recovery_dispatch_epoch;

      if Guiyom.Diagnostics.Session_Control
           .consume_display_recovery_task_allocation_failure (self.diagnostics)
      then
        raise Storage_Error with
          "Guiyom.Session.Tester: injected recovery allocation failure";
      end if;

      candidate := new Display_Recovery_Task (self'unchecked_access);
      candidate.start (startup_success);
      if not startup_success then
        wait_and_free_display_recovery_task (candidate);
        return False;
      end if;

      Guiyom.Diagnostics.Session_Control.note_display_recovery_task_start
        (self.diagnostics);
      self.display_recovery_task := candidate;
      candidate                  := null;
      self.is_recovering         := True;
    exception
      when error : others =>
        if candidate /= null then
          begin
            if not candidate'terminated then
              candidate.stop;
            end if;
          exception
            when others =>
              null;
          end;
          wait_and_free_display_recovery_task (candidate);
        end if;
        self.is_recovering := False;
        Clair.Log.error
          ("Guiyom.Session: Display recovery task start failed. " &
           Ada.Exceptions.exception_information (error));
        return False;
    end;
    return True;
  end establish_display_recovery_owner_locked;

  function establish_display_recovery_owner (self : in out Context)
  return Boolean
  is
    established : Boolean;
    terminal_gate_started : Boolean := False;
    factory : Guiyom.Display_Factory.Factory_Access;
    use type Guiyom.Display_Factory.Terminal_Failure_Policy;
  begin
    self.display_recovery_mutex.lock;
    begin
      if self.init_phase /= Running or else self.is_finalizing then
        self.display_recovery_mutex.unlock;
        return False;
      end if;
      factory := get_runtime_display_factory (self);
      if factory = null then
        raise Program_Error with "Session recovery has no Display Factory";
      end if;
      if factory.get_terminal_failure_policy = Guiyom.Display_Factory.Retire_Only then
        if Window_Registry.native_stop_completed (self) then
          self.is_recovering := False;
          self.is_snapshot_pending := False;
          self.snapshot_retry_on_recovery_tick := False;
          self.display_recovery_mutex.unlock;
          return False;
        end if;
        terminal_gate_started := True;
        self.ordinary_control.close_source
          (Interfaces.Unsigned_64(self.display_lifetime_generation));
        close_control_ingress (self);
        Window_Registry.begin_native_stop (self);
        self.is_snapshot_pending := False;
        self.snapshot_retry_on_recovery_tick := False;
        if not self.native_source_invalidated then
          Guiyom.Events.Queue.invalidate_native_observations (self.q_event);
          self.native_source_invalidated := True;
          self.native_input_reset_due := True;
        end if;
      end if;

      established := establish_display_recovery_owner_locked (self);
      if established then
        self.ordinary_control.close_source
          (Interfaces.Unsigned_64(self.display_lifetime_generation));
        if not self.native_source_invalidated then
          -- Successful full-reconnect admission revokes the old source now,
          -- so the next host opportunity settles reset before replacement
          -- snapshot capture. Failed owner admission does not invalidate an
          -- otherwise healthy source; Retire_Only already closed its gate.
          Guiyom.Events.Queue.invalidate_native_observations (self.q_event);
          self.native_source_invalidated := True;
          self.native_input_reset_due := True;
        end if;
        -- A real System_Error or terminal Display failure supersedes a
        -- restoration-only retry against the previously healthy Display.
        self.snapshot_retry_on_recovery_tick := False;
      end if;
    exception
      when others =>
        if terminal_gate_started then
          quarantine_teardown (self);
        end if;
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
    return established;
  end establish_display_recovery_owner;

  procedure process_system_error (self : in out Context) is
  begin
    if self.init_phase /= Running then
      return;
    end if;

    Clair.Log.error ("Guiyom: Critical System Error Event received.");
    if not establish_display_recovery_owner (self) then
      null;
    end if;
  end process_system_error;

  procedure acknowledge_display_terminal_failure
    (self       : in out Context;
     generation : Interfaces.Unsigned_64) is
  begin
    self.display_recovery_mutex.lock;
    begin
      if not self.is_finalizing and then self.init_phase = Running and then
         self.conn /= null and then self.is_recovering and then
         self.display_recovery_task /= null and then
         not self.display_recovery_task'terminated
      then
        self.conn.acknowledge_terminal_failure (generation);
      end if;
    exception
      when error : others =>
        self.display_recovery_mutex.unlock;
        Clair.Log.error
          ("Guiyom.Session: Terminal failure acknowledge failed. " &
           Ada.Exceptions.exception_information (error));
        return;
    end;
    self.display_recovery_mutex.unlock;
  end acknowledge_display_terminal_failure;

  procedure observe_display_terminal_failure (self : in out Context)
  is
    failure : Guiyom.Display.Terminal_Failure_Snapshot;
    owner_established : Boolean;
  begin
    self.display_recovery_mutex.lock;
    begin
      if self.init_phase /= Running or else self.is_finalizing or else
         self.conn = null
      then
        self.display_recovery_mutex.unlock;
        return;
      end if;

      failure := self.conn.get_terminal_failure;
      if failure.valid and then failure.pending then
        -- Classified actual loss closes admission even if recovery owner
        -- allocation subsequently fails. A healthy System_Error refusal does not.
        self.ordinary_control.close_source
          (Interfaces.Unsigned_64(self.display_lifetime_generation));
      end if;
    exception
      when error : others =>
        self.display_recovery_mutex.unlock;
        Clair.Log.error
          ("Guiyom.Session: Terminal failure snapshot failed. " &
           Ada.Exceptions.exception_information (error));
        return;
    end;
    self.display_recovery_mutex.unlock;

    if not failure.valid or else not failure.pending then
      return;
    end if;

    if not self.native_source_invalidated then
      -- A classified terminal Display failure is a real loss of native
      -- continuity, not a transient input-queue pressure condition. Retire
      -- the already-published native observations before the next FIFO
      -- delivery; a later exact shutdown also retires any late callbacks.
      Guiyom.Events.Queue.invalidate_native_observations (self.q_event);
      self.native_source_invalidated := True;
      self.native_input_reset_due := True;
    end if;

    owner_established := establish_display_recovery_owner (self);
    if owner_established then
      acknowledge_display_terminal_failure (self, failure.generation);
    end if;
  end observe_display_terminal_failure;

  procedure process_recovery_tick (self : in out Context)
  is
    restoration_only : Boolean := False;
    reconnected      : Boolean := False;
  begin
    self.display_recovery_mutex.lock;
    begin
      if self.is_finalizing or else not self.is_recovering or else
         self.display_recovery_task = null or else
         self.display_recovery_task'terminated
      then
        self.is_recovering := False;
        self.display_recovery_mutex.unlock;
        return;
      end if;

      if not self.snapshot_retry_on_recovery_tick and then
         self.ordinary_control /= null and then
         self.ordinary_control.blocks_restoration
      then
        self.display_recovery_mutex.unlock;
        return;
      end if;

      Guiyom.Diagnostics.Session_Control.note_display_recovery_attempt
        (self.diagnostics);

      restoration_only := self.snapshot_retry_on_recovery_tick;
      reconnected      := restoration_only;

      if restoration_only then
        -- Reconnect already completed. A prior exception left only current
        -- logical-state restoration to retry; do not tear down a healthy
        -- replacement Display just to obtain another processing opportunity.
        Clair.Log.info ("Guiyom: Retrying display state restoration...");
      else
        Clair.Log.info ("Guiyom: Attempting display auto-recovery...");
        reconnect_display (self);
        if Window_Registry.native_stop_completed (self) then
          self.is_recovering := False;
          self.is_snapshot_pending := False;
          self.snapshot_retry_on_recovery_tick := False;
          self.display_recovery_mutex.unlock;
          return;
        end if;
        reconnected := True;
        -- The existing owner now retains restoration, not another reconnect.
        -- This also opens the common snapshot gate for this replacement only.
        self.snapshot_retry_on_recovery_tick := True;
        Clair.Log.info ("Guiyom: Display reconnected. Restoring state...");
      end if;

      trigger_snapshot_recovery_locked (self, pause_before_publish => True);

      self.snapshot_retry_on_recovery_tick := False;
      self.is_recovering                   := False;
    exception
      when e : others =>
        if Ada.Exceptions.Exception_Identity (e) /=
             Storage_Error'Identity and then
           Ada.Exceptions.Exception_Identity (e) /=
             Guiyom.Display.External_Failure'Identity and then
           Ada.Exceptions.Exception_Identity (e) /=
             Retryable_Display_Release'Identity
        then
          -- A failed reconnect and a failed snapshot obey the same failure
          -- model: only explicitly external or known-retained release errors
          -- may retain periodic retry. Preserve internal contract violations.
          self.is_recovering                   := False;
          self.is_snapshot_pending             := False;
          self.snapshot_retry_on_recovery_tick := False;
          self.display_recovery_mutex.unlock;
          raise;
        end if;
        if self.is_finalizing or else self.init_phase /= Running then
          self.is_recovering                   := False;
          self.is_snapshot_pending             := False;
          self.snapshot_retry_on_recovery_tick := False;
        elsif not reconnected then
          -- The replacement Display or renderer is not usable yet. Keep the
          -- existing recovery owner so its next periodic tick retries the
          -- complete reconnect without re-observing the acknowledged failure.
          self.is_recovering                   := True;
          self.is_snapshot_pending             := False;
          self.snapshot_retry_on_recovery_tick := False;
        else
          -- Reconnect completed; the existing recovery task now owns only the
          -- restoration retry. A later publication-backpressure failure can
          -- transfer that ownership to the Command Channel capacity handoff.
          self.is_recovering                   := True;
          self.is_snapshot_pending             := True;
          self.snapshot_retry_on_recovery_tick := True;
        end if;
        self.display_recovery_mutex.unlock;
        Clair.Log.error
          ("Guiyom: Recovery attempt failed. " &
           Ada.Exceptions.exception_information (e));
        return;
    end;
    self.display_recovery_mutex.unlock;
  end process_recovery_tick;

  function is_stale_event
    (self : Context;
     ev   : Guiyom.Events.Event) return Boolean is
  begin
    return ev.sequence_id > 0 and then ev.sequence_id <= self.last_state_seq;
  end is_stale_event;

  procedure route_widget_event
    (self : in out Context;
     ev   : access Guiyom.Events.Event) is
    use type Guiyom.Events.Event_Source;
  begin
    -- Terminal native source observations have no Window authority during
    -- Display loss/replacement, even if a late old callback reached the FIFO
    -- after the first retirement scan. Synthetic app-origin input is distinct.
    if ev.source = Guiyom.Events.Native_Input and then
       self.native_source_invalidated
    then
      return;
    end if;
    -- Early rejection preserves the existing causality rule.
    if is_stale_event (self, ev.all) then
      return;
    end if;

    if self.conn = null then
      return;
    end if;

    if not Guiyom.Protocol.Events.passes_widget_event_protocol_guard
      (ev.all)
    then
      return;
    end if;

    if ev.source = Guiyom.Events.Native_Input then
      declare
        admitted : Boolean := False;
      begin
        self.display_recovery_mutex.lock;
        begin
          if self.conn /= null and then not self.native_source_invalidated then
            admitted := self.conn.admits_native_observation(ev.window_id);
          end if;
        exception when others => self.display_recovery_mutex.unlock; raise; end;
        self.display_recovery_mutex.unlock;
        if not admitted then return; end if;
      end;
    end if;
    Window_Registry.route_native_event (self, ev);
  end route_widget_event;

  procedure route_creation_event
    (self : in out Context; ev : access Guiyom.Events.Event)
  is
    identity : Guiyom.Window_Identity;
    admitted : Boolean := False;
  begin
    if not Guiyom.Protocol.Events.passes_widget_event_protocol_guard(ev.all) then
      return;
    end if;
    self.display_recovery_mutex.lock;
    begin
      if self.conn /= null and then not self.native_source_invalidated and then
         self.init_phase = Running and then not self.is_finalizing
      then
        self.conn.admit_creation_observation(ev.all, identity, admitted);
      end if;
    exception when others => self.display_recovery_mutex.unlock; raise; end;
    self.display_recovery_mutex.unlock;
    -- Exact immutable completion is not invalidated by a desired-state
    -- snapshot watermark. Ordinary input/resize guards remain unchanged.
    if admitted then
      Window_Registry.route_admitted_creation(self, ev, identity);
    end if;
  end route_creation_event;

  procedure process_session_event
    (self : in out Context;
     ev   : access Guiyom.Events.Event) is
    use type Guiyom.Events.Event_Source;
  begin
    case ev.all.kind is
      when Guiyom.Events.Window_Realized =>
        if ev.source = Guiyom.Events.Synthetic_Input then
          -- Synthetic observations retain ordinary causality; they cannot use
          -- the exact native completion exception or settle native attempt debt.
          route_widget_event(self, ev);
        else
          route_creation_event(self, ev);
        end if;

      when Guiyom.Events.System_Error =>
        process_system_error (self);

      when Guiyom.Events.Recovery_Tick =>
        process_recovery_tick (self);

      when Guiyom.Events.Input_Reset =>
        process_input_reset (self, ev);

      when others =>
        route_widget_event (self, ev);
    end case;
  end process_session_event;

  procedure flush_control_commands (self : in out Context) is
  begin
    -- Flush the same Producer endpoint from the session/event-loop side.
    --
    -- Keep this under control_mutex so background GUI callers and the session
    -- loop never operate control_producer concurrently. This preserves the
    -- single-Producer contract of Command_Channel while still accepting
    -- commands from multiple caller tasks through append_command.
    --
    -- A blocked publication is not retried by self-signaling the Session. The
    -- Command Channel records one bounded publication-resume request, and the
    -- Display consumer returns a processing opportunity when it actually
    -- releases the ready slot. This makes backpressure event-driven rather
    -- than polling.
    self.control_mutex.lock;
    begin
      if self.control_ingress_open then
        Guiyom.Display_Commands.Channel.publish (self.control_producer);
      end if;
    exception
      when others =>
        self.control_mutex.unlock;
        raise;
    end;
    self.control_mutex.unlock;
  end flush_control_commands;

  procedure process_creation_reconciliation (self : in out Context) is
    requested : Boolean := False;
  begin
    self.display_recovery_mutex.lock;
    begin
      if self.conn /= null and then self.init_phase = Running and then
         not self.is_finalizing and then not self.native_source_invalidated
      then
        self.conn.take_creation_reconciliation(requested);
        if requested and then not self.is_snapshot_pending then
          -- Scalar debt transfer precedes allocation/publication. Existing
          -- saturation and resource-failure owners now own all further retry.
          self.is_snapshot_pending := True;
          trigger_snapshot_recovery_locked(self, pause_before_publish => False);
        end if;
      end if;
    exception
      when error : Storage_Error =>
        if self.init_phase = Running and then not self.is_finalizing and then
           self.is_recovering and then self.display_recovery_task /= null and then
           not self.display_recovery_task'terminated
        then
          self.display_recovery_mutex.unlock;
          Clair.Log.error
            ("Guiyom: Creation reconciliation retained by recovery owner. " &
             Ada.Exceptions.exception_information(error));
          return;
        end if;
        self.display_recovery_mutex.unlock;
        raise;
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
  end process_creation_reconciliation;

  procedure process_ordinary_cancellation (self : in out Context) is
    use type Guiyom.Display_Channels.Cancellation_Reason;
    use type Guiyom.Display_Channels.Presentation_Key;
    use type Guiyom.Session_Internals.Window_Cancel_Presentation_Callback;
    observation : constant Guiyom.Display_Channels.Presentation_Snapshot :=
      (if self.ordinary_control = null then (others => <>)
       else self.ordinary_control.snapshot);
    lease : Guiyom.Session_Internals.Window_Call_Lease;
    object : Guiyom.Widget.Widget_Access;
    release_started : Boolean := False;
  begin
    if not observation.occupied or else observation.logical_terminal or else
       observation.failed_unsettled or else
       observation.cancellation = Guiyom.Display_Channels.No_Cancellation
    then return; end if;
    if not Window_Registry.try_acquire_terminal_settlement
      (self, observation.key.identity, object, lease)
    then
      declare
        current : constant Guiyom.Display_Channels.Presentation_Snapshot :=
          self.ordinary_control.snapshot;
      begin
        if not current.occupied or else current.key /= observation.key or else
           current.logical_terminal
        then return; end if;
      end;
      self.ordinary_control.fail_settlement (observation.key);
      raise Program_Error with "ordinary cancellation cannot retain its live Window";
    end if;
    begin
      if lease.callbacks.cancel_presentation = null then
        raise Program_Error with "ordinary Window has no cancellation callback";
      end if;
      lease.callbacks.cancel_presentation (object, lease, observation.key);
      declare
        current : constant Guiyom.Display_Channels.Presentation_Snapshot :=
          self.ordinary_control.snapshot;
      begin
        if current.occupied and then current.key = observation.key and then
           not current.logical_terminal
        then
          raise Program_Error with "ordinary cancellation did not settle exact attempt";
        end if;
      end;
      release_started := True;
      Window_Registry.release_call (lease);
    exception
      when error : others =>
        declare primary : Ada.Exceptions.Exception_Occurrence; begin
          Ada.Exceptions.Save_Occurrence (primary, error);
          self.ordinary_control.fail_settlement (observation.key);
          if not release_started then
            release_started := True;
            begin Window_Registry.release_call (lease);
            exception when others => null; end;
          end if;
          Ada.Exceptions.Reraise_Occurrence (primary);
        end;
    end;
  end process_ordinary_cancellation;

  procedure process_event_queue_opportunity (self : in out Context)
  is
    ev               : aliased Guiyom.Events.Event;
    delivery         : Guiyom.Events.Queue.Delivery_Id;
    dequeue_status   : Clair.Status.Code;
    has_event        : Boolean := False;
    handled_targeted : Boolean := False;
    recovery_due     : Boolean := False;
  begin

    begin_display_recovery_processing (self, recovery_due);
    observe_display_terminal_failure (self);
    process_ordinary_cancellation (self);
    deliver_native_input_reset_if_due (self);

    -- The periodic recovery owner's due obligation is independent of
    -- ordinary FIFO admission. It is taken under the existing recovery
    -- epoch mutex acquisition and executed after unlocking.
    if recovery_due then
      process_recovery_tick (self);
      -- Exact native shutdown may retain a reset obligation on a terminal
      -- stop path. Full reconnect admission already settled its source reset
      -- before the replacement snapshot; no new-generation FIFO work precedes
      -- any remaining stop notification.
      deliver_native_input_reset_if_due (self);
    end if;

    -- One targeted Window-local obligation alternates with queued FIFO work
    -- under pressure. Temporal and visual work use separate fixed O(1) queues
    -- with bounded kind fairness, so neither can be buried behind the complete
    -- ordinary FIFO or force global Window traversal.
    if self.targeted_turn then
      self.targeted_turn := False;
      if has_window_targeted_pending (self) then
        process_window_targeted_opportunity (self);
        handled_targeted := True;
      end if;
    end if;

    if not handled_targeted then
      dequeue_status := Guiyom.Events.Queue.dequeue
        (self.q_event, ev, has_event, delivery);
      if dequeue_status /= Clair.Status.OK then
        has_event := False;
      end if;
      if has_event then
        -- Causality tracking via internal sequence numbers.
        if ev.sequence_id > self.latest_event_seq then
          self.latest_event_seq := ev.sequence_id;
        end if;

        begin
          process_session_event (self, ev'unchecked_access);
        exception
          when error : others =>
            -- The host event opportunity may expose a real contract fault.
            -- Return its already-dequeued delivery credit exactly once even
            -- when the fault must escape; never strand the queue's receipt.
            begin
              Guiyom.Events.Queue.complete_delivery (self.q_event, delivery);
            exception
              when cleanup_error : others =>
                Clair.Log.error
                  ("Guiyom.Session: event delivery cleanup failed after " &
                   Ada.Exceptions.exception_information (error) & " - " &
                   Ada.Exceptions.exception_information (cleanup_error));
            end;
            raise;
        end;
        Guiyom.Events.Queue.complete_delivery (self.q_event, delivery);
      elsif has_window_targeted_pending (self) then
        -- Signal-only targeted work on an otherwise empty queue executes
        -- directly through its generation-checked Window target.
        process_window_targeted_opportunity (self);
        handled_targeted := True;
      else
        -- Bootstrap, maintenance, Clipboard, publication-resume, and stale
        -- readiness are signal-only Session opportunities with no event
        -- payload or public Widget observation.
        null;
      end if;
    end if;

    -- Dequeue returns queue capacity. A targeted or signal-only opportunity can
    -- instead report asynchronous editor completion. Both rearm Display-owned
    -- native ingress without executing native work here or during teardown.
    if not self.is_finalizing and then
       self.conn /= null
    then
      if has_event then
        self.conn.rearm_deferred_event_delivery;
      else
        self.conn.rearm_native_event_ingress;
      end if;
    end if;

    if has_event and then has_window_targeted_pending (self) then
      self.targeted_turn := True;
    end if;

    -- If the last FIFO item or another internal turn consumed the current
    -- wakeup, retain a coalesced signal for still-pending targeted work.
    ensure_pending_internal_wakeup (self);

    -- Snapshot retry is gated by an exact Command Channel consumer-progress
    -- edge, so a deep ordinary FIFO cannot cause repeated O(Window-count)
    -- snapshot rebuilding and a failed retry cannot self-spin.
    process_snapshot_recovery_resume (self);
    process_creation_reconciliation (self);
    process_maintenance_opportunity (self);
    process_clipboard_callbacks (self);
    observe_display_terminal_failure (self);
    flush_control_commands (self);
  end process_event_queue_opportunity;


  procedure dispatch_event
    (fd     : Clair.IO.Descriptor;
     events : Integer;
     data   : System.Address)
  is
    ctx : constant Context_Access := to_context (data);
    pragma unreferenced (fd, events);
  begin
    if ctx = null then
      return;
    end if;

    process_event_queue_opportunity (ctx.all);
  end dispatch_event;

  procedure process_widget_gc (self : in out Context) is
  begin
    Widget_GC.process_gc (self.widget_gc);
  end process_widget_gc;

  function widget_gc_pending_count (self : in out Context) return Natural is
  begin
    return Widget_GC.pending_count (self.widget_gc);
  end widget_gc_pending_count;

  procedure process_widget_gc_for_test (self : in out Context) is
  begin
    process_widget_gc (self);
  end process_widget_gc_for_test;

  function widget_gc_pending_count_for_test (self : in out Context)
  return Natural is
  begin
    return widget_gc_pending_count (self);
  end widget_gc_pending_count_for_test;


  procedure set_user_data
    (self : in out Context;
     data : System.Address) is
  begin
    self.user_data := data;
  end set_user_data;

  function get_user_data (self : Context) return System.Address is
  begin
    return self.user_data;
  end get_user_data;

  procedure enqueue_event
    (self    : in out Context;
     event   : Guiyom.Events.Event;
     success : out Boolean)
  is
    local_event : Guiyom.Events.Event := event;
    status      : Clair.Status.Code;
  begin
    -- Atomic fetch-and-add for concurrent access protection.
    local_event.sequence_id := Interfaces.Unsigned_64
      (Seq_Ops.atomic_fetch_and_add (self.global_event_seq, 1) + 1);

    status := Guiyom.Events.Queue.enqueue (self.q_event, local_event, success);
    if status /= Clair.Status.OK then
      success := False;
    end if;

  end enqueue_event;

  procedure enqueue_event
    (self  : in out Context;
     event : Guiyom.Events.Event)
  is
    success : Boolean;
  begin
    enqueue_event (self, event, success);
    if not success then
      Clair.Log.warning
        ("Guiyom: Session event queue admission failed; event dropped");
    end if;
  end enqueue_event;

  procedure dequeue_event
    (self  : in out Context;
     event : out Guiyom.Events.Event;
     found : out Boolean)
  is
    status : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.dequeue (self.q_event, event, found);
    if status /= Clair.Status.OK then
      found := False;
    end if;
  end dequeue_event;

end Guiyom.Session;

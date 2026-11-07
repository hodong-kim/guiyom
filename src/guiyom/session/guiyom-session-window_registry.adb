with Guiyom.Display.Resource_Pool;
-- ============================================================================
-- guiyom-session-window_registry.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Guiyom.Display_Commands;
with System;

package body Guiyom.Session.Window_Registry is
  use type Guiyom.Display_Channels.Ordinary_Presentation_Access;

  use type Guiyom.Events.Event_Type;

  use type Interfaces.Unsigned_32;
  use type System.Address;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Protocol.Window_Lifecycle.Registry_State;
  use type Guiyom.Protocol.Window_Lifecycle.Cleanup_Disposition;
  use type Guiyom.Protocol.Window_Lifecycle.Cleanup_Phase;
  use type Guiyom.Protocol.Window_Lifecycle.Deferred_Ticket_State;
  use type Guiyom.Protocol.Window_Lifecycle.Pending_Terminal_Destroy_State;
  use type Guiyom.Protocol.Window_Lifecycle.Pending_Release_State;
  use type Guiyom.Protocol.Window_Lifecycle.Cleanup_Step_Result;
  use type Guiyom.Protocol.Window_Control.Control_Revision;
  use type Guiyom.Display_Commands.Command_Access;
  use type Window_Dispatch_Callback;
  use type Window_Temporal_Callback;
  use type Window_Visual_Callback;
  use type Window_Snapshot_Callback;
  use type Window_Text_Commit_Callback;
  use type Window_Text_Target_Capture_Callback;
  use type Window_Text_Transaction_Callback;
  use type Window_Clear_Binding_Callback;
  use type Window_Cleanup_Callback;
  use type Window_Reclaim_Callback;
  use type Window_Commit_Modal_Callback;
  use type Guiyom.Session_Internals.Window_Commit_Visibility_Callback;
  use type Window_Call_Lease_State;

  type Cleanup_Claim is record
    valid     : Boolean := False;
    index     : Optional_Window_Registry_Index := 0;
    identity  : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    object    : Guiyom.Widget.Widget_Access := null;
    callbacks : Window_Callbacks;
    kind      : Guiyom.Protocol.Window_Lifecycle.Cleanup_Kind :=
      Guiyom.Protocol.Window_Lifecycle.No_Cleanup;
    phase     : Guiyom.Protocol.Window_Lifecycle.Cleanup_Phase :=
      Guiyom.Protocol.Window_Lifecycle.Destroy_Not_Started;
    claim_id  : Interfaces.Unsigned_64 := 0;
    schedule_id : Interfaces.Unsigned_64 := 0;
  end record;

  type Identity_Snapshot is
    array (Window_Registry_Index) of Guiyom.Window_Identity;

  type Z_Snapshot_Token_State is
    (Z_Token_Released,
     Z_Token_Active,
     Z_Token_Releasing);

  type Z_Snapshot_Token is limited record
    owner : Context_Access := null;
    state : Z_Snapshot_Token_State := Z_Token_Released;
  end record;

  function acquire_z_snapshot
    (self  : in out Context;
     token : out Z_Snapshot_Token) return Boolean is
  begin
    token.owner := null;
    token.state := Z_Token_Released;

    self.z_mutex.lock;
    begin
      if not self.z_dispatch_admission_open or else
         self.z_reclaim_in_progress
      then
        self.z_mutex.unlock;
        return False;
      end if;
      if self.active_z_dispatch_snapshot_count = Natural'last then
        raise Program_Error with "Z snapshot count exhausted";
      end if;

      self.active_z_dispatch_snapshot_count :=
        self.active_z_dispatch_snapshot_count + 1;
      token.owner := self'unchecked_access;
      token.state := Z_Token_Active;
    exception
      when others =>
        self.z_mutex.unlock;
        raise;
    end;
    self.z_mutex.unlock;
    return True;
  end acquire_z_snapshot;

  function release_z_snapshot (token : in out Z_Snapshot_Token) return Boolean
  is
    owner     : constant Context_Access := token.owner;
    deferred_reclaim_ready : Boolean := False;
  begin
    if token.state = Z_Token_Released then
      return False;
    elsif token.state = Z_Token_Releasing then
      raise Program_Error with "recursive Z snapshot release";
    elsif owner = null then
      raise Program_Error with "corrupt Z snapshot token";
    end if;

    token.state := Z_Token_Releasing;
    owner.z_mutex.lock;
    begin
      if owner.active_z_dispatch_snapshot_count = 0 then
        raise Program_Error with "Z snapshot count underflow";
      end if;
      owner.active_z_dispatch_snapshot_count :=
        owner.active_z_dispatch_snapshot_count - 1;
      -- Releasing the final dispatch snapshot removes only the Z-reclaim
      -- blocker.  It creates a maintenance opportunity only when deferred
      -- Window reclamation is actually ready; otherwise every UI tick would
      -- manufacture another maintenance UI tick and keep the host loop hot.
      deferred_reclaim_ready := owner.z_dispatch_admission_open and then
        owner.active_z_dispatch_snapshot_count = 0 and then
        owner.deferred_window_ready_head /= 0 and then
        not owner.z_reclaim_in_progress;
    exception
      when others =>
        owner.z_mutex.unlock;
        raise;
    end;
    owner.z_mutex.unlock;

    token.owner := null;
    token.state := Z_Token_Released;
    return deferred_reclaim_ready;
  end release_z_snapshot;

  function identity_index (identity : Guiyom.Window_Identity)
  return Optional_Window_Registry_Index
  is
    low : constant Interfaces.Unsigned_64 :=
      Interfaces.Unsigned_64(identity) and 16#FFFF_FFFF#;
  begin
    if low < 1 or else
       low > Interfaces.Unsigned_64(Guiyom.MAX_WINDOW_HANDLES)
    then
      return 0;
    end if;

    return Optional_Window_Registry_Index(low);
  end identity_index;

  function identity_generation (identity : Guiyom.Window_Identity)
  return Interfaces.Unsigned_32 is
  begin
    return Interfaces.Unsigned_32
      (Interfaces.Shift_Right (Interfaces.Unsigned_64(identity), 32));
  end identity_generation;

  function make_identity
    (index      : Window_Registry_Index;
     generation : Interfaces.Unsigned_32) return Guiyom.Window_Identity is
  begin
    if generation = 0 then
      raise Program_Error with "zero Window Registry generation";
    end if;

    return Guiyom.Window_Identity
      (Interfaces.Shift_Left (Interfaces.Unsigned_64(generation), 32) or
       Interfaces.Unsigned_64(index));
  end make_identity;

  procedure quarantine_locked
    (item : in out Window_Registry_Entry;
     code : Integer := 0);

  DIRECT_CLEANUP_BUDGET : constant Positive := 64;

  procedure process_cleanup_claim
    (self                  : in out Context;
     claim                 : Cleanup_Claim;
     direct_progress       : Boolean;
     transfer_terminal_now : Boolean;
     durable_progress      : out Boolean;
     continue_direct       : out Boolean);

  procedure process_cleanup_claim
    (self             : in out Context;
     claim            : Cleanup_Claim;
     durable_progress : out Boolean);

  procedure progress_cleanup_direct
    (self  : in out Context;
     claim : Cleanup_Claim);

  function cleanup_step_is_runnable (item : Window_Registry_Entry)
  return Boolean is
  begin
    return item.active_call_count = 0 and then not item.cleanup_waiting;
  end cleanup_step_is_runnable;

  procedure enqueue_cleanup_work_locked
    (self     : in out Context;
     index    : Window_Registry_Index;
     enqueued : out Boolean)
  is
    item : Window_Registry_Entry renames self.window_registry(index);
    schedule : Interfaces.Unsigned_64;
  begin
    enqueued := False;
    if self.window_registry_state = Registry_Quarantined or else
       item.cleanup_work_queued or else
       item.state /= Guiyom.Protocol.Window_Lifecycle.Retiring or else
       not cleanup_step_is_runnable (item) or else
       item.cleanup_in_progress or else
       item.cleanup_quarantined or else
       item.cleanup_disposition =
         Guiyom.Protocol.Window_Lifecycle.Deferred_To_Z
    then
      return;
    end if;

    if self.cleanup_work_count = Guiyom.MAX_WINDOW_HANDLES or else
       self.next_cleanup_work_schedule_id = 0 or else
       self.next_cleanup_work_schedule_id = Interfaces.Unsigned_64'last
    then
      quarantine_locked (item);
      self.window_cleanup_admission_open := False;
      self.window_registry_state         := Registry_Quarantined;
      return;
    end if;

    schedule                           := self.next_cleanup_work_schedule_id;
    self.next_cleanup_work_schedule_id := schedule + 1;
    item.cleanup_work_queued           := True;
    item.cleanup_work_schedule_id      := schedule;
    item.cleanup_work_next             := 0;

    if self.cleanup_work_tail = 0 then
      self.cleanup_work_head := Optional_Window_Registry_Index(index);
    else
      self.window_registry
        (Window_Registry_Index(self.cleanup_work_tail)).cleanup_work_next :=
          Optional_Window_Registry_Index(index);
    end if;
    self.cleanup_work_tail  := Optional_Window_Registry_Index(index);
    self.cleanup_work_count := self.cleanup_work_count + 1;
    enqueued                := True;
  end enqueue_cleanup_work_locked;

  function same_entry
    (item    : Window_Registry_Entry;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access) return Boolean is
  begin
    return object /= null and then
      item.object = object and then
      item.generation = identity_generation (identity);
  end same_entry;

  function callbacks_complete (callbacks : Window_Callbacks) return Boolean is
  begin
    return callbacks.dispatch_event /= null and then
      callbacks.dispatch_temporal /= null and then
      callbacks.dispatch_visual /= null and then
      callbacks.capture_snapshot /= null and then
      callbacks.clear_binding /= null and then
      callbacks.cleanup_step /= null and then
      callbacks.request_reclaim /= null and then
      callbacks.commit_modal_state /= null and then
      callbacks.commit_visibility /= null;
  end callbacks_complete;

  procedure begin_native_stop (self : in out Context) is
  begin
    self.window_registry_mutex.lock;
    begin
      case self.window_registry_state is
        when Registry_Open =>
          self.window_registry_state := Registry_Native_Stopping;
        when Registry_Native_Stopping | Registry_Native_Stopped =>
          null;
        when others =>
          raise Program_Error with "Window Registry cannot stop native admission";
      end case;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;
    self.z_mutex.lock;
    self.z_dispatch_admission_open := False;
    self.z_mutex.unlock;
  end begin_native_stop;

  procedure complete_native_stop (self : in out Context) is
  begin
    self.window_registry_mutex.lock;
    begin
      if self.window_registry_state /= Registry_Native_Stopping then
        raise Program_Error with "Window Registry native stop is not pending";
      end if;
      self.window_registry_state := Registry_Native_Stopped;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;
  end complete_native_stop;

  function native_stop_started (self : in out Context) return Boolean is
    result : Boolean;
  begin
    self.window_registry_mutex.lock;
    result := self.window_registry_state in
      Registry_Native_Stopping | Registry_Native_Stopped;
    self.window_registry_mutex.unlock;
    return result;
  end native_stop_started;

  function native_stop_in_progress (self : in out Context) return Boolean is
    result : Boolean;
  begin
    self.window_registry_mutex.lock;
    result := self.window_cleanup_admission_open and then
      self.window_registry_state = Registry_Native_Stopping;
    self.window_registry_mutex.unlock;
    return result;
  end native_stop_in_progress;

  function native_stop_completed (self : in out Context) return Boolean is
    result : Boolean;
  begin
    self.window_registry_mutex.lock;
    result := self.window_registry_state = Registry_Native_Stopped;
    self.window_registry_mutex.unlock;
    return result;
  end native_stop_completed;

  function cleanup_allowed (self : in out Context) return Boolean
  is
    result : Boolean;
  begin
    self.window_registry_mutex.lock;
    result := self.window_cleanup_admission_open and then
      self.window_registry_state in Registry_Open | Registry_Native_Stopping |
              Registry_Native_Stopped | Registry_Closing;
    self.window_registry_mutex.unlock;
    return result;
  exception
    when others =>
      self.window_registry_mutex.unlock;
      raise;
  end cleanup_allowed;

  procedure quarantine_locked
    (item : in out Window_Registry_Entry;
     code  : Integer := 0) is
  begin
    item.cleanup_failed      := True;
    item.cleanup_quarantined := True;
    item.failure_code        := code;
    item.state               := Guiyom.Protocol.Window_Lifecycle.Quarantined;
  end quarantine_locked;

  procedure release_slot_locked
    (self  : in out Context;
     index : Window_Registry_Index)
  is
    item : Window_Registry_Entry renames self.window_registry(index);
  begin
    if self.window_registry_state = Registry_Quarantined then
      raise Program_Error with
        "Window Registry slot reuse is forbidden in quarantine";
    end if;

    if item.active_call_count /= 0 or else
       item.unknown_physical_retain_barrier_count /= 0 or else
       item.cleanup_in_progress or else
       item.cleanup_work_queued or else
       item.cleanup_work_schedule_id /= 0 or else
       item.terminal_destroy_enqueued or else
       item.object /= null or else
       item.retirement_retain_owned or else
       item.construction_retain_owned
    then
      raise Program_Error with
        "Window Registry slot released while authority remains";
    end if;

    if item.generation = Interfaces.Unsigned_32'last then
      item            := (others => <>);
      item.state      := Guiyom.Protocol.Window_Lifecycle.Exhausted;
      item.generation := Interfaces.Unsigned_32'last;
    else
      declare
        next_generation : constant Interfaces.Unsigned_32 :=
          item.generation + 1;
      begin
        item                  := (others => <>);
        item.generation       := next_generation;
        item.next_free        := self.window_free_head;
        self.window_free_head := Optional_Window_Registry_Index(index);
      end;
    end if;
  end release_slot_locked;

  procedure initialize (self : in out Context) is
  begin
    self.terminal_authority_operations.reset;

    self.window_registry_mutex.lock;
    begin
      for index in self.window_registry'range loop
        self.window_registry(index) := (others => <>);
        self.window_registry(index).generation := 1;
        self.window_registry(index).next_free :=
          (if index = self.window_registry'last then 0 else index + 1);
      end loop;

      self.window_free_head                             := 1;
      self.next_cleanup_claim_id                        := 1;
      self.waiting_cleanup_count := 0;
      self.next_cleanup_work_schedule_id                := 1;
      self.cleanup_work_head                            := 0;
      self.cleanup_work_tail                            := 0;
      self.cleanup_work_count                           := 0;
      self.next_deferred_schedule_id                    := 1;
      self.unknown_window_physical_retain_barrier_count := 0;
      self.window_cleanup_admission_open                := True;
      self.window_registry_state                        := Registry_Open;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;

    self.z_mutex.lock;
    begin
      self.z_bottom                         := Guiyom.NULL_WINDOW_IDENTITY;
      self.z_top                            := Guiyom.NULL_WINDOW_IDENTITY;
      self.z_above                          :=
        [others => Guiyom.NULL_WINDOW_IDENTITY];
      self.z_below                          :=
        [others => Guiyom.NULL_WINDOW_IDENTITY];
      self.z_linked                         := [others => False];
      self.modal_target                     := Guiyom.NULL_WINDOW_IDENTITY;
      self.active_z_dispatch_snapshot_count := 0;
      self.z_dispatch_admission_open        := True;
      self.z_reclaim_in_progress            := False;
      self.deferred_window_tickets          := [others => (others => <>)];
      self.deferred_window_ticket_count     := 0;
      self.deferred_window_ready_head       := 0;
      self.deferred_window_ready_tail       := 0;
    exception
      when others =>
        self.z_mutex.unlock;
        raise;
    end;
    self.z_mutex.unlock;

    self.display_recovery_mutex.lock;
    self.pending_terminal_destroy := [others => (others => <>)];
    self.native_retirement_watermarks := [others => (others => <>)];
    for index in self.pending_terminal_destroy'range loop
      self.pending_terminal_destroy(index).next_free :=
        (if index = self.pending_terminal_destroy'last then 0 else index + 1);
    end loop;
    self.pending_terminal_free_head        := 1;
    self.pending_terminal_ready_head       := 0;
    self.pending_terminal_ready_tail       := 0;
    self.pending_terminal_destroy_count    := 0;
    self.next_pending_terminal_schedule_id := 1;
    self.display_recovery_mutex.unlock;
  end initialize;

  procedure begin_construction
    (self     : in out Context;
     identity : out Guiyom.Window_Identity)
  is
    index : Optional_Window_Registry_Index;
  begin
    identity := Guiyom.NULL_WINDOW_IDENTITY;

    self.window_registry_mutex.lock;
    begin
      if self.window_registry_state /= Registry_Open then
        raise Program_Error with "Window admission is closed";
      end if;

      index := self.window_free_head;
      if index = 0 then
        raise Storage_Error with "Window Registry exhausted";
      end if;

      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(index));
      begin
        self.window_free_head          := item.next_free;
        item.next_free                 := 0;
        item.state                     :=
          Guiyom.Protocol.Window_Lifecycle.Constructing;
        item.construction_owner_active := True;
        item.cleanup_kind              :=
          Guiyom.Protocol.Window_Lifecycle.Construction_Rollback;
        item.cleanup_phase :=
          Guiyom.Protocol.Window_Lifecycle.Destroy_Not_Started;
        identity := make_identity
          (Window_Registry_Index(index), item.generation);
      end;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;
  end begin_construction;

  procedure attach_object
    (self      : in out Context;
     identity  : Guiyom.Window_Identity;
     object    : Guiyom.Widget.Widget_Access;
     callbacks : Window_Callbacks)
  is
    index    : constant Optional_Window_Registry_Index :=
      identity_index (identity);
    retained : Boolean := False;
  begin
    if index = 0 or else object = null or else
       not callbacks_complete (callbacks)
    then
      raise Program_Error with "invalid Window Registry attachment";
    end if;

    retained := Guiyom.Widget.retain_live (object);
    if not retained then
      raise Program_Error with "Window construction object is not live";
    end if;

    self.window_registry_mutex.lock;
    begin
      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(index));
      begin
        if self.window_registry_state /= Registry_Open or else
           item.state /= Guiyom.Protocol.Window_Lifecycle.Constructing or else
           item.generation /= identity_generation (identity) or else
           item.object /= null
        then
          raise Program_Error with "stale Window construction attachment";
        end if;

        item.object                    := object;
        item.callbacks                 := callbacks;
        item.construction_retain_owned := True;
        item.diagnostic_object_address := object.all'address;
        retained                       := False;
      end;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        if retained then
          Guiyom.Widget.release_live (object);
        end if;
        raise;
    end;
    self.window_registry_mutex.unlock;
  end attach_object;

  procedure commit_construction
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access)
  is
    index : constant Optional_Window_Registry_Index
          := identity_index (identity);
  begin
    if index = 0 then
      raise Program_Error with "invalid Window construction identity";
    end if;

    self.window_registry_mutex.lock;
    begin
      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(index));
      begin
        if self.window_registry_state /= Registry_Open or else
           item.state /= Guiyom.Protocol.Window_Lifecycle.Constructing or else
           not same_entry (item, identity, object) or else
           not item.construction_retain_owned
        then
          raise Program_Error with "invalid Window construction commit";
        end if;

        item.state                     := Guiyom.Protocol.Window_Lifecycle.Live;
        item.construction_owner_active := False;
        item.cleanup_kind              :=
          Guiyom.Protocol.Window_Lifecycle.No_Cleanup;
      end;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;
  end commit_construction;

  procedure issue_claim_locked
    (self     : in out Context;
     index    : Window_Registry_Index;
     identity : Guiyom.Window_Identity;
     claim    : out Cleanup_Claim)
  is
    item : Window_Registry_Entry renames self.window_registry(index);
  begin
    claim := (others => <>);

    if item.cleanup_in_progress or else item.cleanup_waiting or else
       item.cleanup_quarantined or else
       item.object = null or else
       item.cleanup_disposition =
         Guiyom.Protocol.Window_Lifecycle.Deferred_To_Z
    then
      return;
    end if;

    if self.next_cleanup_claim_id = 0 or else
       self.next_cleanup_claim_id = Interfaces.Unsigned_64'last
    then
      quarantine_locked (item);
      return;
    end if;

    item.cleanup_in_progress   := True;
    item.cleanup_progress_notified := False;
    item.cleanup_claim_id      := self.next_cleanup_claim_id;
    self.next_cleanup_claim_id := self.next_cleanup_claim_id + 1;

    claim.valid       := True;
    claim.index       := Optional_Window_Registry_Index(index);
    claim.identity    := identity;
    claim.object      := item.object;
    claim.callbacks   := item.callbacks;
    claim.kind        := item.cleanup_kind;
    claim.phase       := item.cleanup_phase;
    claim.claim_id    := item.cleanup_claim_id;
    claim.schedule_id := item.cleanup_work_schedule_id;
  end issue_claim_locked;

  function try_acquire_live_call
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : out Guiyom.Widget.Widget_Access;
     lease    : out Window_Call_Lease;
     terminal_settlement : Boolean) return Boolean
  is
    index    : constant Optional_Window_Registry_Index :=
      identity_index (identity);
    retained : Boolean := False;
  begin
    object          := null;
    lease.owner     := System.NULL_ADDRESS;
    lease.identity  := Guiyom.NULL_WINDOW_IDENTITY;
    lease.object    := null;
    lease.callbacks := NULL_WINDOW_CALLBACKS;
    lease.state     := Lease_Released;

    if index = 0 then
      return False;
    end if;

    self.window_registry_mutex.lock;
    begin
      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(index));
      begin
        if (self.window_registry_state = Registry_Open or else
            (terminal_settlement and then self.window_registry_state in
               Registry_Native_Stopping | Registry_Native_Stopped)) and then
           item.state = Guiyom.Protocol.Window_Lifecycle.Live and then
           item.generation = identity_generation (identity) and then
           item.object /= null
        then
          if item.active_call_count = Natural'last then
            raise Program_Error with "Window call lease count exhausted";
          end if;

          retained := Guiyom.Widget.retain_live (item.object);
          if retained then
            item.active_call_count := item.active_call_count + 1;
            object                 := item.object;
            lease.owner            :=
              Guiyom.Session.to_address (self'unchecked_access);
            lease.identity         := identity;
            lease.object           := item.object;
            lease.callbacks        := item.callbacks;
            lease.state            := Lease_Active;
          end if;
        end if;
      end;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;

    return retained;
  end try_acquire_live_call;

  function try_acquire_dispatch
    (self : in out Context; identity : Guiyom.Window_Identity;
     object : out Guiyom.Widget.Widget_Access; lease : out Window_Call_Lease)
  return Boolean is
  begin
    return try_acquire_live_call (self, identity, object, lease, False);
  end try_acquire_dispatch;

  function try_acquire_terminal_settlement
    (self : in out Context; identity : Guiyom.Window_Identity;
     object : out Guiyom.Widget.Widget_Access; lease : out Window_Call_Lease)
  return Boolean is
  begin
    return try_acquire_live_call (self, identity, object, lease, True);
  end try_acquire_terminal_settlement;

  procedure acquire_call
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : out Guiyom.Widget.Widget_Access;
     lease    : out Window_Call_Lease) is
  begin
    if not try_acquire_dispatch (self, identity, object, lease) then
      raise Program_Error with "stale or non-Live Window Handle";
    end if;
  end acquire_call;

  procedure validate_lease
    (lease  : Window_Call_Lease;
     object : Guiyom.Widget.Widget_Access) is
  begin
    if lease.state /= Lease_Active or else
       lease.owner = System.NULL_ADDRESS or else
       lease.object = null or else
       lease.object /= object
    then
      raise Program_Error with "invalid Window call lease";
    end if;
  end validate_lease;

  function listener_dispatch_allowed
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access) return Boolean
  is
    index  : constant Optional_Window_Registry_Index :=
      identity_index (identity);
    result : Boolean := False;
  begin
    if index = 0 or else object = null then
      return False;
    end if;

    self.window_registry_mutex.lock;
    declare
      item : Window_Registry_Entry renames
        self.window_registry(Window_Registry_Index(index));
    begin
      result :=
        self.window_registry_state = Registry_Open and then
        item.state = Guiyom.Protocol.Window_Lifecycle.Live and then
        same_entry (item, identity, object);
    end;
    self.window_registry_mutex.unlock;

    return result;
  end listener_dispatch_allowed;

  procedure release_call (lease : in out Window_Call_Lease)
  is
    owner    : constant Context_Access :=
      Guiyom.Session.to_context (lease.owner);
    identity : constant Guiyom.Window_Identity := lease.identity;
    object   : constant Guiyom.Widget.Widget_Access := lease.object;
    object_address : constant System.Address :=
      (if object = null then System.NULL_ADDRESS else object.all'address);
    index    : constant Optional_Window_Registry_Index :=
      identity_index (identity);
    release_succeeded : Boolean := False;
    accounted         : Boolean := False;
    direct_claim      : Cleanup_Claim;
    direct_cleanup    : Boolean := False;
    registry_is_quarantined : Boolean := False;

    procedure clear_lease (state : Window_Call_Lease_State) is
    begin
      lease.owner     := System.NULL_ADDRESS;
      lease.identity  := Guiyom.NULL_WINDOW_IDENTITY;
      lease.object    := null;
      lease.callbacks := NULL_WINDOW_CALLBACKS;
      lease.state     := state;
    end clear_lease;

  begin
    if lease.state in Lease_Released | Lease_Unknown_Release then
      return;
    elsif lease.state = Lease_Releasing then
      raise Program_Error with "recursive Window call lease release";
    end if;

    if owner = null or else object = null or else index = 0 then
      raise Program_Error with "corrupt Window call lease";
    end if;

    begin
      lease.state := Lease_Releasing;
      Guiyom.Widget.release_live (object);
      release_succeeded := True;
    exception
      when others =>
        release_succeeded := False;
    end;

    -- release_live may have completed physical reclamation.  From this point
    -- onward object is an identity value only and must never be dereferenced.
    owner.window_registry_mutex.lock;
    begin
      declare
        item : Window_Registry_Entry renames
          owner.window_registry(Window_Registry_Index(index));
      begin
        if same_entry (item, identity, object) and then
           item.active_call_count > 0
        then
          item.active_call_count := item.active_call_count - 1;
          accounted              := True;

          if not release_succeeded then
            if item.unknown_physical_retain_barrier_count < Natural'last then
              item.unknown_physical_retain_barrier_count :=
                item.unknown_physical_retain_barrier_count + 1;
            end if;
            item.final_release_state :=
              Guiyom.Protocol.Window_Lifecycle.Release_Outcome_Unknown;
            item.diagnostic_object_address := object_address;
            quarantine_locked (item);
            owner.window_cleanup_admission_open := False;
            owner.window_registry_state         := Registry_Quarantined;
          elsif item.state = Guiyom.Protocol.Window_Lifecycle.Retiring and then
                item.active_call_count = 0
          then
            if not item.cleanup_work_queued and then
               not item.cleanup_in_progress and then
               not item.cleanup_quarantined and then
               item.cleanup_disposition =
                 Guiyom.Protocol.Window_Lifecycle.Direct_Reclaim
            then
              issue_claim_locked
                (owner.all,
                 Window_Registry_Index(index),
                 identity,
                 direct_claim);
              if direct_claim.valid then
                direct_cleanup := True;
              else
                quarantine_locked (item);
                owner.window_cleanup_admission_open := False;
                owner.window_registry_state         := Registry_Quarantined;
              end if;
            end if;
          end if;
        else
          if not release_succeeded and then
             owner.unknown_window_physical_retain_barrier_count < Natural'last
          then
            owner.unknown_window_physical_retain_barrier_count :=
              owner.unknown_window_physical_retain_barrier_count + 1;
          end if;
          owner.window_cleanup_admission_open := False;
          owner.window_registry_state         := Registry_Quarantined;
        end if;
        registry_is_quarantined :=
          owner.window_registry_state = Registry_Quarantined;
      end;
    exception
      when others =>
        owner.window_registry_mutex.unlock;
        clear_lease (Lease_Unknown_Release);
        Guiyom.Session.quarantine_from_window_registry (owner.all);
        raise;
    end;
    owner.window_registry_mutex.unlock;

    if not release_succeeded or else not accounted then
      clear_lease (Lease_Unknown_Release);
      Guiyom.Session.quarantine_from_window_registry (owner.all);
      return;
    end if;

    clear_lease (Lease_Released);
    if registry_is_quarantined then
      Guiyom.Session.quarantine_from_window_registry (owner.all);
    elsif direct_cleanup then
      progress_cleanup_direct (owner.all, direct_claim);
    end if;
  end release_call;

  procedure notify_cleanup_progress
    (owner : System.Address; identity : Guiyom.Window_Identity;
     claim_id : Interfaces.Unsigned_64)
  is
    context : constant Context_Access := Guiyom.Session.to_context (owner);
    index : constant Optional_Window_Registry_Index := identity_index (identity);
    operation_owned : Boolean := False;
    enqueued : Boolean := False;
    registry_faulted : Boolean := False;
    procedure finish_operation is
    begin
      if operation_owned then
        context.terminal_authority_operations.finish_operation;
        operation_owned := False;
      end if;
    end finish_operation;
  begin
    if context = null or else index = 0 or else claim_id = 0 then return; end if;
    context.window_registry_mutex.lock;
    begin
      declare
        item : Window_Registry_Entry renames context.window_registry(Window_Registry_Index(index));
      begin
        if context.window_registry_state in Registry_Open | Registry_Native_Stopping |
              Registry_Native_Stopped | Registry_Closing and then
           context.window_cleanup_admission_open and then
           item.generation = identity_generation (identity) and then
           item.state = Guiyom.Protocol.Window_Lifecycle.Retiring and then
           item.cleanup_claim_id = claim_id and then
           (item.cleanup_waiting or else item.cleanup_in_progress) and then
           not item.cleanup_progress_notified
        then
          context.terminal_authority_operations.begin_operation;
          operation_owned := True;
          item.cleanup_progress_notified := True;
          if item.cleanup_waiting then
            item.cleanup_waiting := False;
            context.waiting_cleanup_count := context.waiting_cleanup_count - 1;
            enqueue_cleanup_work_locked (context.all, Window_Registry_Index(index), enqueued);
          end if;
        end if;
      end;
      registry_faulted := context.window_registry_state = Registry_Quarantined;
    exception
      when others => context.window_registry_mutex.unlock; raise;
    end;
    context.window_registry_mutex.unlock;
    if enqueued then Guiyom.Session.request_maintenance_wakeup (context.all); end if;
    -- The gate covers the entire post-lock wake. Quarantine owns lifetime
    -- before the gate is dropped; its hook must never wait for our own count.
    finish_operation;
    if registry_faulted then
      Guiyom.Session.quarantine_from_window_registry (context.all);
    end if;
  exception
    when failure : others =>
      begin
        quarantine (context.all);
        finish_operation;
        Guiyom.Session.quarantine_from_window_registry (context.all);
      exception
        when others => null;
      end;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end notify_cleanup_progress;

  procedure quarantine_construction
    (self : in out Context; identity : Guiyom.Window_Identity;
     object : Guiyom.Widget.Widget_Access)
  is
    index : constant Optional_Window_Registry_Index := identity_index(identity);
  begin
    self.window_registry_mutex.lock;
    begin
      -- Close admission even when the exact ownership assertion is violated.
      self.window_cleanup_admission_open := False;
      self.window_registry_state := Registry_Quarantined;
      if index = 0 then
        raise Program_Error with "Invalid quarantined construction identity";
      end if;
      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(index));
      begin
        if item.generation /= identity_generation(identity) or else
           item.object /= object or else object = null or else
           item.state /= Guiyom.Protocol.Window_Lifecycle.Constructing or else
           not item.construction_owner_active or else
           not item.construction_retain_owned
        then
          raise Program_Error with "Invalid quarantined construction owner";
        end if;
        quarantine_locked(item);
        item.construction_owner_active := False;
        -- The construction retain and exact storage deliberately remain owned.
        -- Unknown LCBS ownership forbids callbacks or physical cleanup here.
      end;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;
  end quarantine_construction;

  procedure abort_construction
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access)
  is
    index : constant Optional_Window_Registry_Index
          := identity_index (identity);
    maintenance_enqueued : Boolean := False;
    registry_is_quarantined : Boolean := False;
  begin
    if index = 0 then
      return;
    end if;

    self.window_registry_mutex.lock;
    begin
      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(index));
      begin
        if item.generation /= identity_generation (identity) then
          null;
        elsif item.object = null then
          item.construction_owner_active := False;
          item.state                     :=
            Guiyom.Protocol.Window_Lifecycle.Empty;
          release_slot_locked (self, Window_Registry_Index(index));
        elsif item.object = object and then
              item.state = Guiyom.Protocol.Window_Lifecycle.Constructing
        then
          item.state        := Guiyom.Protocol.Window_Lifecycle.Retiring;
          item.cleanup_kind :=
            Guiyom.Protocol.Window_Lifecycle.Construction_Rollback;
          item.construction_owner_active := False;
          item.retirement_retain_owned   := item.construction_retain_owned;
          item.construction_retain_owned := False;
          enqueue_cleanup_work_locked
            (self, Window_Registry_Index(index), maintenance_enqueued);
        end if;
      end;
      registry_is_quarantined :=
        self.window_registry_state = Registry_Quarantined;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;

    if registry_is_quarantined then
      Guiyom.Session.quarantine_from_window_registry (self);
    elsif maintenance_enqueued then
      Guiyom.Session.request_maintenance_wakeup (self);
    end if;
  end abort_construction;

  procedure retire
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     already_retiring_ok : Boolean := False)
  is
    index : constant Optional_Window_Registry_Index
          := identity_index (identity);
    claim : Cleanup_Claim;
    durable_progress : Boolean;
    continue_direct : Boolean;
    registry_is_quarantined : Boolean := False;
    ordinary_wake_needed, ordinary_wake_started : Boolean := False;
    procedure notify_ordinary is
    begin
      if ordinary_wake_needed and then not ordinary_wake_started then
        ordinary_wake_started := True;
        Guiyom.Session.wake_ordinary_presentation (self);
      end if;
    end notify_ordinary;
  begin
    if index = 0 then
      raise Program_Error with "invalid Window identity";
    end if;

    self.window_registry_mutex.lock;
    begin
      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(index));
      begin
        if already_retiring_ok and then
           item.state = Guiyom.Protocol.Window_Lifecycle.Retiring and then
           item.generation = identity_generation (identity) and then
           item.object /= null and then
           self.window_registry_state /= Registry_Quarantined
        then
          self.window_registry_mutex.unlock;
          return;
        end if;
        if item.state /= Guiyom.Protocol.Window_Lifecycle.Live or else
           item.generation /= identity_generation (identity) or else
           item.object = null
        then
          raise Program_Error with "stale or non-Live Window destroy";
        end if;

        item.state        := Guiyom.Protocol.Window_Lifecycle.Retiring;
        declare
          presentation : constant Guiyom.Display_Channels.Presentation_Snapshot :=
            (if self.ordinary_control = null then (others => <>)
             else self.ordinary_control.snapshot);
          accepted : Boolean;
        begin
          if presentation.occupied and then presentation.key.identity = identity then
            self.ordinary_control.claim_terminal
              (presentation.key, False, accepted);
            ordinary_wake_needed := accepted;
          end if;
        end;
        item.cleanup_kind :=
          Guiyom.Protocol.Window_Lifecycle.Retirement_Cleanup;
        item.retirement_retain_owned   := item.construction_retain_owned;
        item.construction_retain_owned := False;

        if cleanup_step_is_runnable (item) then
          issue_claim_locked
            (self,
             Window_Registry_Index(index),
             identity,
             claim);
          if not claim.valid then
            quarantine_locked (item);
            self.window_cleanup_admission_open := False;
            self.window_registry_state         := Registry_Quarantined;
          end if;
        end if;
      end;
      registry_is_quarantined :=
        self.window_registry_state = Registry_Quarantined;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;
    if registry_is_quarantined then
      Guiyom.Session.quarantine_from_window_registry (self);
      notify_ordinary;
      return;
    end if;

    -- Linearize logical destruction and its terminal command identity only
    -- after every already-issued call lease has returned.  The last lease
    -- release owns direct cleanup when retirement raced active dispatch.
    if claim.valid then
      process_cleanup_claim
        (self,
         claim,
         direct_progress       => False,
         transfer_terminal_now => True,
         durable_progress      => durable_progress,
         continue_direct       => continue_direct);
      pragma assert (not continue_direct);
    end if;

    self.window_registry_mutex.lock;
    registry_is_quarantined :=
      self.window_registry_state = Registry_Quarantined;
    self.window_registry_mutex.unlock;
    if registry_is_quarantined then
      Guiyom.Session.quarantine_from_window_registry (self);
    end if;
    notify_ordinary;
  exception
    when primary : others =>
      declare saved : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence (saved, primary);
        begin notify_ordinary;
        exception when others =>
          -- Preserve the already-failed cleanup's primary error; both retained
          -- obligations survive a secondary notification failure.
          null;
        end;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end retire;

  procedure register_z
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access)
  is
    index : constant Optional_Window_Registry_Index
          := identity_index (identity);
  begin
    if index = 0 or else object = null then
      raise Program_Error with "invalid Window Z-order registration";
    end if;

    self.window_registry_mutex.lock;
    declare
      valid : constant Boolean := same_entry
        (self.window_registry(Window_Registry_Index(index)), identity, object);
    begin
      self.window_registry_mutex.unlock;
      if not valid then
        raise Program_Error with "stale Window Z-order registration";
      end if;
    end;

    self.z_mutex.lock;
    begin
      if self.z_linked(Window_Registry_Index(index)) then
        raise Program_Error with "duplicate Window Z-order registration";
      end if;

      self.z_below(Window_Registry_Index(index)) := self.z_top;
      self.z_above(Window_Registry_Index(index)) :=
        Guiyom.NULL_WINDOW_IDENTITY;

      if self.z_top = Guiyom.NULL_WINDOW_IDENTITY then
        self.z_bottom := identity;
      else
        declare
          top_index : constant Optional_Window_Registry_Index :=
            identity_index (self.z_top);
        begin
          if top_index = 0 then
            raise Program_Error with "corrupt Window Z-order top";
          end if;
          self.z_above(Window_Registry_Index(top_index)) := identity;
        end;
      end if;

      self.z_top                                  := identity;
      self.z_linked(Window_Registry_Index(index)) := True;
    exception
      when others =>
        self.z_mutex.unlock;
        raise;
    end;
    self.z_mutex.unlock;
  end register_z;

  procedure unregister_z
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access)
  is
    index : constant Optional_Window_Registry_Index
          := identity_index (identity);
  begin
    if index = 0 or else object = null then
      raise Program_Error with "invalid Window Z-order unregistration";
    end if;

    -- Validate the generational Registry identity before touching the Z list.
    -- The caller's call lease or retirement retain pins object storage across
    -- the non-nested R -> Z validation interval.
    self.window_registry_mutex.lock;
    declare
      valid : constant Boolean := same_entry
        (self.window_registry(Window_Registry_Index(index)), identity, object);
    begin
      self.window_registry_mutex.unlock;
      if not valid then
        raise Program_Error with "stale Window Z-order unregistration";
      end if;
    end;

    self.z_mutex.lock;
    begin
      if not self.z_linked(Window_Registry_Index(index)) then
        raise Program_Error with "duplicate Window Z-order unregistration";
      end if;

      declare
        below : constant Guiyom.Window_Identity :=
          self.z_below(Window_Registry_Index(index));
        above : constant Guiyom.Window_Identity :=
          self.z_above(Window_Registry_Index(index));
        below_index : constant Optional_Window_Registry_Index :=
          identity_index (below);
        above_index : constant Optional_Window_Registry_Index :=
          identity_index (above);
      begin
        if below_index = 0 then
          self.z_bottom := above;
        else
          self.z_above(Window_Registry_Index(below_index)) := above;
        end if;

        if above_index = 0 then
          self.z_top := below;
        else
          self.z_below(Window_Registry_Index(above_index)) := below;
        end if;
      end;

      self.z_below(Window_Registry_Index(index)) :=
        Guiyom.NULL_WINDOW_IDENTITY;
      self.z_above(Window_Registry_Index(index)) :=
        Guiyom.NULL_WINDOW_IDENTITY;
      self.z_linked(Window_Registry_Index(index)) := False;

      if self.modal_target = identity then
        self.modal_target := Guiyom.NULL_WINDOW_IDENTITY;
      end if;
    exception
      when others =>
        self.z_mutex.unlock;
        raise;
    end;
    self.z_mutex.unlock;
  end unregister_z;

  procedure register_modal
    (self          : in out Context;
     identity      : Guiyom.Window_Identity;
     object        : Guiyom.Widget.Widget_Access;
     modal         : Boolean)
  is
    index : constant Optional_Window_Registry_Index
          := identity_index (identity);
    callback : Window_Commit_Modal_Callback := null;
    active : Boolean := False;
  begin
    if index = 0 or else object = null then
      raise Program_Error with "invalid modal Window identity";
    end if;

    -- Validate and capture the callback under R, then release R before taking
    -- Z.
    -- The caller's Window Call Lease pins object storage across this interval.
    self.window_registry_mutex.lock;
    begin
      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(index));
      begin
        if not same_entry (item, identity, object) or else
           item.callbacks.commit_modal_state = null
        then
          raise Program_Error with "stale modal Window registration";
        end if;
        callback := item.callbacks.commit_modal_state;
      end;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;

    self.z_mutex.lock;
    begin
      if not self.z_linked(Window_Registry_Index(index)) then
        raise Program_Error with "modal Window is not registered";
      end if;

      -- Commit Window control state while the Z-order modal gate is held, so
      -- recovery snapshots cannot observe a modal target without matching
      -- Window modal fields. Modal policy itself does not consume a DCTR
      -- control revision.
      callback (object, modal, active);
      if active then
        if self.modal_target /= Guiyom.NULL_WINDOW_IDENTITY and then
           self.modal_target /= identity
        then
          raise Program_Error with "visible modal Window lost its active gate";
        end if;
        self.modal_target := identity;
      elsif self.modal_target = identity then
        self.modal_target := Guiyom.NULL_WINDOW_IDENTITY;
      end if;
    exception
      when others =>
        self.z_mutex.unlock;
        raise;
    end;
    self.z_mutex.unlock;
  end register_modal;

  procedure commit_window_visibility
    (self : in out Context;
     identity : Guiyom.Window_Identity;
     object : Guiyom.Widget.Widget_Access;
     visible : Boolean;
     result : in out Guiyom.Session_Internals.Window_Visibility_Commit;
     retire_input : access procedure (token : Guiyom.Widget.Lock_Token) := null) is
    index : constant Optional_Window_Registry_Index := identity_index (identity);
    callback : Guiyom.Session_Internals.Window_Commit_Visibility_Callback := null;

    procedure settle_gate is
    begin
      if result.ordinary_reserved then
        result.ordinary_control.settle_reservation
          (result.ordinary_key, result.committed);
      end if;
      if result.committed then
        if result.snapshot.visible and then result.snapshot.modal then
          self.modal_target := identity;
        elsif self.modal_target = identity then
          self.modal_target := Guiyom.NULL_WINDOW_IDENTITY;
        end if;
      end if;
    end settle_gate;
  begin
    if index = 0 or else object = null then
      raise Program_Error with "invalid visibility Window identity";
    end if;
    self.window_registry_mutex.lock;
    begin
      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(index));
      begin
        if not same_entry (item, identity, object) or else
           item.callbacks.commit_visibility = null
        then
          raise Program_Error with "stale visibility Window registration";
        end if;
        callback := item.callbacks.commit_visibility;
      end;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;

    self.z_mutex.lock;
    begin
      if not self.z_linked(Window_Registry_Index(index)) then
        raise Program_Error with "visibility Window is not registered";
      end if;
      callback
        (object, visible,
         self.modal_target = Guiyom.NULL_WINDOW_IDENTITY or else
         self.modal_target = identity, result, retire_input);
      settle_gate;
    exception
      when failure : others =>
        declare primary : Ada.Exceptions.Exception_Occurrence; begin
          Ada.Exceptions.Save_Occurrence (primary, failure);
          settle_gate;
          self.z_mutex.unlock;
          Ada.Exceptions.Reraise_Occurrence (primary);
        end;
    end;
    self.z_mutex.unlock;
  end commit_window_visibility;

  procedure clear_modal
    (self     : in out Context;
     identity : Guiyom.Window_Identity) is
  begin
    self.z_mutex.lock;
    if self.modal_target = identity then
      self.modal_target := Guiyom.NULL_WINDOW_IDENTITY;
    end if;
    self.z_mutex.unlock;
  end clear_modal;

  -- Caller owns display_recovery_mutex. The retirement receipt remains
  -- durable after the control channel takes the Destroy command, since
  -- an unconsumed command may be superseded by a complete DCTR snapshot.
  procedure remember_native_retirement_locked
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision)
  is
    use Interfaces;
    raw        : constant Unsigned_64 := Unsigned_64(handle);
    raw_slot   : constant Unsigned_64 := raw and 16#FFFF_FFFF#;
    generation : constant Unsigned_32 :=
      Unsigned_32(Shift_Right (raw, 32));
  begin
    if raw_slot = 0 or else
       raw_slot > Unsigned_64(Guiyom.MAX_WINDOW_HANDLES) or else
       generation = 0
    then
      raise Program_Error with "invalid native retirement watermark";
    end if;

    declare
      item : Native_Retirement_Watermark renames
        self.native_retirement_watermarks
          (Guiyom.Display.Slot_Index(raw_slot));
    begin
      if generation > item.generation or else
         (generation = item.generation and then
          revision > item.revision)
      then
        item.generation := generation;
        item.revision   := revision;
      end if;
    end;
  end remember_native_retirement_locked;

  procedure ensure_terminal_destroy_for_identity
    (self         : in out Context;
     handle       : Guiyom.Window_Handle;
     revision     : Guiyom.Protocol.Window_Control.Control_Revision;
     origin       : Guiyom.Window_Identity;
     transfer_now : Boolean := False)
  is
    free_index        : Optional_Window_Registry_Index := 0;
    duplicate         : Boolean := False;
    origin_claimed    : Boolean := False;
    reserved_schedule : Interfaces.Unsigned_64 := 0;
    rollback_failed   : Boolean := False;
    command            : Guiyom.Display_Commands.Command_Access := null;
    transfer_succeeded : Boolean := False;

    procedure release_reservation is
    begin
      if free_index = 0 then
        return;
      end if;

      self.display_recovery_mutex.lock;
      begin
        declare
          item : Pending_Terminal_Destroy_Entry renames
            self.pending_terminal_destroy(Window_Registry_Index(free_index));
        begin
          if item.state /=
               Guiyom.Protocol.Window_Lifecycle.Enqueue_In_Progress or else
             item.schedule_id /= reserved_schedule
          then
            raise Program_Error with
              "stale terminal destroy reservation rollback";
          end if;

          item                            := (others => <>);
          item.next_free                  := self.pending_terminal_free_head;
          self.pending_terminal_free_head := free_index;
        end;
      exception
        when others =>
          self.display_recovery_mutex.unlock;
          raise;
      end;
      self.display_recovery_mutex.unlock;
      free_index := 0;
    end release_reservation;

    procedure release_origin_claim is
    begin
      if not origin_claimed then
        return;
      end if;

      declare
        origin_index : constant Optional_Window_Registry_Index :=
          identity_index (origin);
      begin
        self.window_registry_mutex.lock;
        begin
          declare
            item : Window_Registry_Entry renames
              self.window_registry(Window_Registry_Index(origin_index));
          begin
            if item.generation /= identity_generation (origin) or else
               not item.terminal_destroy_enqueued or else
               item.terminal_destroy_handle /= handle or else
               item.terminal_destroy_revision /= revision
            then
              raise Program_Error with
                "stale terminal destroy origin rollback";
            end if;

            item.terminal_destroy_enqueued := False;
            item.terminal_destroy_handle   := Guiyom.NULL_WINDOW_HANDLE;
            item.terminal_destroy_revision :=
              Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION;
          end;
        exception
          when others =>
            self.window_registry_mutex.unlock;
            raise;
        end;
        self.window_registry_mutex.unlock;
      end;
      origin_claimed := False;
    end release_origin_claim;
  begin
    if handle = Guiyom.NULL_WINDOW_HANDLE then
      return;
    end if;

    if origin /= Guiyom.NULL_WINDOW_IDENTITY then
      declare
        origin_index : constant Optional_Window_Registry_Index :=
          identity_index (origin);
      begin
        if origin_index = 0 then
          raise Program_Error with "invalid terminal destroy origin";
        end if;

        self.window_registry_mutex.lock;
        begin
          declare
            item : Window_Registry_Entry renames
              self.window_registry(Window_Registry_Index(origin_index));
          begin
            if item.generation /= identity_generation (origin) then
              raise Program_Error with "stale terminal destroy origin";
            end if;
            if item.terminal_destroy_enqueued then
              if item.terminal_destroy_handle /= handle or else
                 item.terminal_destroy_revision /= revision
              then
                raise Program_Error with
                  "conflicting terminal destroy authority";
              end if;
              duplicate := True;
            end if;
          end;
        exception
          when others =>
            self.window_registry_mutex.unlock;
            raise;
        end;
        self.window_registry_mutex.unlock;
      end;
    end if;

    if duplicate then
      return;
    end if;

    begin
      self.display_recovery_mutex.lock;
      begin
        if not self.window_cleanup_admission_open then
          raise Program_Error with
            "Terminal destroy authority admission closed before reservation";
        end if;

        if origin = Guiyom.NULL_WINDOW_IDENTITY then
          -- Include reservations and claims that are not linked into the ready
          -- queue.  Otherwise two concurrent ownerless requests can reserve
          -- distinct slots for the same terminal authority.
          for item of self.pending_terminal_destroy loop
            if item.state /= Guiyom.Protocol.Window_Lifecycle.Empty and then
               item.handle = handle and then item.revision = revision
            then
              self.display_recovery_mutex.unlock;
              return;
            end if;
          end loop;
        end if;

        free_index := self.pending_terminal_free_head;
        if free_index = 0 or else
           self.next_pending_terminal_schedule_id = 0 or else
           self.next_pending_terminal_schedule_id = Interfaces.Unsigned_64'last
        then
          raise Storage_Error with "Pending Terminal Destroy table is full";
        end if;

        reserved_schedule                      :=
          self.next_pending_terminal_schedule_id;
        self.next_pending_terminal_schedule_id := reserved_schedule + 1;
        declare
          item : Pending_Terminal_Destroy_Entry renames
            self.pending_terminal_destroy(Window_Registry_Index(free_index));
        begin
          self.pending_terminal_free_head := item.next_free;
          item                            :=
            (state       =>
               Guiyom.Protocol.Window_Lifecycle.Enqueue_In_Progress,
             origin      => origin,
             handle      => handle,
             revision    => revision,
             schedule_id => reserved_schedule,
             next_ready  => 0,
             next_free   => 0);
        end;
      exception
        when others =>
          self.display_recovery_mutex.unlock;
          raise;
      end;
      self.display_recovery_mutex.unlock;

      if origin /= Guiyom.NULL_WINDOW_IDENTITY then
        declare
          origin_index : constant Window_Registry_Index :=
            Window_Registry_Index(identity_index (origin));
        begin
          self.window_registry_mutex.lock;
          begin
            declare
              item : Window_Registry_Entry renames
                self.window_registry(origin_index);
            begin
              if item.generation /= identity_generation (origin) then
                raise Program_Error with "stale terminal destroy origin";
              elsif item.terminal_destroy_enqueued then
                if item.terminal_destroy_handle /= handle or else
                   item.terminal_destroy_revision /= revision
                then
                  raise Program_Error with
                    "conflicting terminal destroy authority";
                end if;
                duplicate := True;
              else
                item.terminal_destroy_enqueued := True;
                item.terminal_destroy_handle   := handle;
                item.terminal_destroy_revision := revision;
                origin_claimed                 := True;
              end if;
            end;
          exception
            when others =>
              self.window_registry_mutex.unlock;
              raise;
          end;
          self.window_registry_mutex.unlock;
        end;
      end if;

      if duplicate then
        release_reservation;
        return;
      end if;

      self.display_recovery_mutex.lock;
      begin
        declare
          item : Pending_Terminal_Destroy_Entry renames
            self.pending_terminal_destroy(Window_Registry_Index(free_index));
        begin
          if not self.window_cleanup_admission_open then
            raise Program_Error with
              "Terminal destroy authority admission closed before commit";
          elsif item.state /=
               Guiyom.Protocol.Window_Lifecycle.Enqueue_In_Progress or else
             item.schedule_id /= reserved_schedule or else
             item.origin /= origin
          then
            raise Program_Error with "stale terminal destroy reservation";
          end if;

          -- DR serializes terminal-state publication with this admission.
          -- A pre-DR False snapshot is not authority to allocate a command.
          if transfer_now and then not native_stop_started (self) then
            begin
              command := new Guiyom.Display_Commands.Command'
      (kind           => Guiyom.Display_Commands.Destroy_Window,
       destroy_window => (handle => item.handle, revision => item.revision));
            exception
              when Storage_Error =>
                command := null;
            end;

            if command /= null then
              self.control_mutex.lock;
              begin
                if self.control_ingress_open then
                  self.control_producer.put (command, transfer_succeeded);
                end if;
              exception
                when others =>
                  self.control_mutex.unlock;
                  Guiyom.Display_Commands.release (command);
                  raise;
              end;
              self.control_mutex.unlock;

              if not transfer_succeeded then
                Guiyom.Display_Commands.release (command);
              end if;
            end if;
          end if;

          if transfer_succeeded then
            remember_native_retirement_locked
              (self, item.handle, item.revision);
            item                            := (others => <>);
            item.next_free                  := self.pending_terminal_free_head;
            self.pending_terminal_free_head := free_index;
          else
            item.state := Guiyom.Protocol.Window_Lifecycle.Pending;
            if self.pending_terminal_ready_tail = 0 then
              self.pending_terminal_ready_head := free_index;
            else
              self.pending_terminal_destroy
                (Window_Registry_Index(self.pending_terminal_ready_tail))
                  .next_ready := free_index;
            end if;
            self.pending_terminal_ready_tail    := free_index;
            self.pending_terminal_destroy_count :=
              self.pending_terminal_destroy_count + 1;
          end if;
        end;
      exception
        when others =>
          self.display_recovery_mutex.unlock;
          raise;
      end;
      self.display_recovery_mutex.unlock;
      free_index := 0;
      if transfer_succeeded then
        release_origin_claim;
      end if;
    exception
      when others =>
        begin
          release_origin_claim;
        exception
          when others =>
            rollback_failed := True;
        end;
        begin
          release_reservation;
        exception
          when others =>
            rollback_failed := True;
        end;
        if rollback_failed then
          -- Publish the Registry tombstone here, but defer Session quarantine
          -- until an ownerless caller has returned its operation permit.  An
          -- internal caller is promoted by the maintenance exception path.
          quarantine (self);
        end if;
        raise;
    end;

    if not transfer_succeeded then
      Guiyom.Session.request_maintenance_wakeup (self);
    end if;

    self.display_recovery_mutex.lock;
    begin
      if self.conn /= null and then
         (not native_stop_started (self) or else
          (native_stop_in_progress (self) and then
           Guiyom.Display.Resource_Pool.is_prepared_handle(self.conn.all, handle)))
      then
        -- This tail already owns durable exact handle/revision/origin authority.
        -- Prepared cancellation after stop changes only scalar pool watermarks;
        -- it cannot authorize native work or resurrect a stale snapshot.
        declare
          result : Guiyom.Display.Exact_Handle_Retirement_Result;
        begin
          self.conn.ensure_current_display_exact_retirement
            (handle, revision, result);
        end;
      end if;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
  end ensure_terminal_destroy_for_identity;

  procedure ensure_terminal_destroy
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision)
  is
    operation_acquired : Boolean := False;
    registry_is_quarantined : Boolean := False;

    procedure finish_operation is
    begin
      if operation_acquired then
        self.terminal_authority_operations.finish_operation;
        operation_acquired := False;
      end if;
    end finish_operation;
  begin
    if handle = Guiyom.NULL_WINDOW_HANDLE then
      return;
    end if;

    self.window_registry_mutex.lock;
    begin
      if self.window_registry_state not in
           Registry_Open | Registry_Native_Stopping | Registry_Native_Stopped or else
         not self.window_cleanup_admission_open
      then
        raise Program_Error with
          "Terminal destroy authority admission is closed";
      end if;
      self.terminal_authority_operations.begin_operation;
      operation_acquired := True;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;

    ensure_terminal_destroy_for_identity
      (self, handle, revision, Guiyom.NULL_WINDOW_IDENTITY);
    finish_operation;
  exception
    when others =>
      finish_operation;
      self.window_registry_mutex.lock;
      begin
        registry_is_quarantined :=
          self.window_registry_state = Registry_Quarantined;
      exception
        when others =>
          self.window_registry_mutex.unlock;
          raise;
      end;
      self.window_registry_mutex.unlock;
      if registry_is_quarantined then
        Guiyom.Session.quarantine_from_window_registry (self);
      end if;
      raise;
  end ensure_terminal_destroy;

  procedure process_one_pending_terminal_destroy
    (self      : in out Context;
     processed : out Boolean;
     durable_progress : out Boolean)
  is
    index    : Optional_Window_Registry_Index;
    command  : Guiyom.Display_Commands.Command_Access := null;
    success  : Boolean := False;
    native_stopped : Boolean := False;
    schedule : Interfaces.Unsigned_64 := 0;
    origin   : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    handle   : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    revision : Guiyom.Protocol.Window_Control.Control_Revision :=
      Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION;

    procedure complete_origin_authority
    is
      origin_index : constant Optional_Window_Registry_Index :=
        identity_index (origin);
    begin
      if origin = Guiyom.NULL_WINDOW_IDENTITY then
        return;
      elsif origin_index = 0 then
        raise Program_Error with "invalid terminal destroy completion origin";
      end if;

      self.window_registry_mutex.lock;
      begin
        declare
          item : Window_Registry_Entry renames
            self.window_registry(Window_Registry_Index(origin_index));
        begin
          if item.generation /= identity_generation (origin) or else
             not item.terminal_destroy_enqueued or else
             item.terminal_destroy_handle /= handle or else
             item.terminal_destroy_revision /= revision
          then
            self.window_cleanup_admission_open := False;
            self.window_registry_state         := Registry_Quarantined;
            raise Program_Error with
              "stale terminal destroy completion authority";
          end if;

          item.terminal_destroy_enqueued := False;
          item.terminal_destroy_handle   := Guiyom.NULL_WINDOW_HANDLE;
          item.terminal_destroy_revision :=
            Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION;

          if item.state = Guiyom.Protocol.Window_Lifecycle.Retiring and then
             item.object = null and then
             item.final_release_state =
               Guiyom.Protocol.Window_Lifecycle.Released
          then
            release_slot_locked (self, Window_Registry_Index(origin_index));
          end if;
        end;
      exception
        when others =>
          self.window_registry_mutex.unlock;
          raise;
      end;
      self.window_registry_mutex.unlock;
    end complete_origin_authority;
  begin
    processed        := False;
    durable_progress := False;
    if not cleanup_allowed (self) then
      return;
    end if;

    self.display_recovery_mutex.lock;
    begin
      -- Requalify after DR acquisition: a stop may have completed while this
      -- maintenance opportunity waited. Never allocate from stale False.
      native_stopped := native_stop_completed (self);
      if not native_stopped and then native_stop_started (self) then
        self.display_recovery_mutex.unlock;
        return;
      end if;
      if not self.window_cleanup_admission_open then
        self.display_recovery_mutex.unlock;
        return;
      end if;

      index := self.pending_terminal_ready_head;
      if index = 0 then
        self.display_recovery_mutex.unlock;
        return;
      end if;

      declare
        item : Pending_Terminal_Destroy_Entry renames
          self.pending_terminal_destroy(Window_Registry_Index(index));
      begin
        if item.state /= Guiyom.Protocol.Window_Lifecycle.Pending or else
           item.schedule_id = 0
        then
          raise Program_Error with "corrupt pending terminal queue";
        end if;

        schedule   := item.schedule_id;
        item.state := Guiyom.Protocol.Window_Lifecycle.Enqueue_In_Progress;
        if native_stopped then
          -- The whole native release transaction completed. No native command
          -- may be created; the exact pending origin is settled below.
          success := True;
        else
        begin
          command := new Guiyom.Display_Commands.Command'
      (kind           => Guiyom.Display_Commands.Destroy_Window,
       destroy_window => (handle => item.handle, revision => item.revision));
        exception
          when Storage_Error =>
            item.state := Guiyom.Protocol.Window_Lifecycle.Pending;
            processed  := True;
            self.display_recovery_mutex.unlock;
            return;
        end;

        self.control_mutex.lock;
        begin
          if self.control_ingress_open then
            self.control_producer.put (command, success);
          end if;
        exception
          when others =>
            self.control_mutex.unlock;
            item.state := Guiyom.Protocol.Window_Lifecycle.Pending;
            Guiyom.Display_Commands.release (command);
            raise;
        end;
        self.control_mutex.unlock;

        end if;

        if item.schedule_id /= schedule then
          raise Program_Error with "stale pending terminal schedule";
        end if;

        if success then
          -- Channel ownership alone is not evidence that EBRA consumed
          -- the command. Preserve its generation across snapshot replacement.
          if not native_stopped then
            remember_native_retirement_locked
              (self, item.handle, item.revision);
          end if;
          origin                           := item.origin;
          handle                           := item.handle;
          revision                         := item.revision;
          self.pending_terminal_ready_head := item.next_ready;
          if self.pending_terminal_ready_head = 0 then
            self.pending_terminal_ready_tail := 0;
          end if;
          if self.pending_terminal_destroy_count = 0 then
            raise Program_Error with "pending terminal count underflow";
          end if;
          self.pending_terminal_destroy_count :=
            self.pending_terminal_destroy_count - 1;
          item                            := (others => <>);
          item.next_free                  := self.pending_terminal_free_head;
          self.pending_terminal_free_head := index;
        else
          item.state := Guiyom.Protocol.Window_Lifecycle.Pending;
          Guiyom.Display_Commands.release (command);
          if item.next_ready /= 0 then
            self.pending_terminal_ready_head := item.next_ready;
            item.next_ready                  := 0;
            self.pending_terminal_destroy
              (Window_Registry_Index(self.pending_terminal_ready_tail))
                .next_ready := index;
            self.pending_terminal_ready_tail := index;
          end if;
        end if;
        processed := True;
      end;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;

    if success then
      complete_origin_authority;
      durable_progress := True;
    end if;
  end process_one_pending_terminal_destroy;

  procedure retry_pending_terminal_destroys (self : in out Context)
  is
    quota            : Natural;
    processed        : Boolean;
    durable_progress : Boolean;
  begin
    self.display_recovery_mutex.lock;
    quota := self.pending_terminal_destroy_count;
    self.display_recovery_mutex.unlock;

    for iteration in 1 .. quota loop
      process_one_pending_terminal_destroy (self, processed, durable_progress);
      pragma assert (not durable_progress or else processed);
      exit when not processed;
    end loop;
  end retry_pending_terminal_destroys;

  procedure preload_replacement_retirement_watermarks_locked
    (self    : in out Context;
     display : in out Guiyom.Display.Context'class)
  is
    type Generation_Array is array (Guiyom.Display.Slot_Index range
      1 .. Guiyom.Display.Slot_Index(Guiyom.MAX_WINDOW_HANDLES)) of
      Interfaces.Unsigned_32;
    type Revision_Array is array (Guiyom.Display.Slot_Index range
      1 .. Guiyom.Display.Slot_Index(Guiyom.MAX_WINDOW_HANDLES)) of
      Guiyom.Protocol.Window_Control.Control_Revision;
    type Present_Array is array (Guiyom.Display.Slot_Index range
      1 .. Guiyom.Display.Slot_Index(Guiyom.MAX_WINDOW_HANDLES)) of Boolean;

    highest_generation : Generation_Array := [others => 0];
    highest_revision   : Revision_Array := [others =>
      Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION];
    present            : Present_Array := [others => False];
  begin
    -- Caller owns display_recovery_mutex. Do not reacquire it here: reconnect
    -- takes the Resource Pool mutex in the established DR -> pool order.
    -- Include completed channel transfers: the producer may have replaced
    -- their unconsumed Destroy commands with a current-state snapshot.
    for slot in present'range loop
      highest_generation(slot) :=
        self.native_retirement_watermarks(slot).generation;
      highest_revision(slot) :=
        self.native_retirement_watermarks(slot).revision;
      present(slot) := highest_generation(slot) /= 0;
    end loop;

    for item of self.pending_terminal_destroy loop
      if item.state /= Guiyom.Protocol.Window_Lifecycle.Empty then
        declare
          raw : constant Interfaces.Unsigned_64 :=
            Interfaces.Unsigned_64(item.handle);
          raw_slot : constant Interfaces.Unsigned_64 :=
            raw and 16#FFFF_FFFF#;
          generation : constant Interfaces.Unsigned_32 :=
            Interfaces.Unsigned_32(Interfaces.Shift_Right (raw, 32));
        begin
          if raw_slot >= 1 and then
             raw_slot <= Interfaces.Unsigned_64(Guiyom.MAX_WINDOW_HANDLES)
          then
            declare
              slot : constant Guiyom.Display.Slot_Index :=
                Guiyom.Display.Slot_Index(raw_slot);
            begin
              if not present(slot) or else
                 generation > highest_generation(slot) or else
                 (generation = highest_generation(slot) and then
                  item.revision > highest_revision(slot))
              then
                present(slot)            := True;
                highest_generation(slot) := generation;
                highest_revision(slot)   := item.revision;
              end if;
            end;
          end if;
        end;
      end if;
    end loop;

    for slot in present'range loop
      if present(slot) then
        declare
          result : Guiyom.Display.Exact_Handle_Retirement_Result;
        begin
          display.install_replacement_retirement_watermark
            (slot, highest_generation(slot), highest_revision(slot), result);
        end;
      end if;
    end loop;
  end preload_replacement_retirement_watermarks_locked;

  procedure preload_replacement_retirement_watermarks
    (self    : in out Context;
     display : in out Guiyom.Display.Context'class) is
  begin
    self.display_recovery_mutex.lock;
    begin
      preload_replacement_retirement_watermarks_locked (self, display);
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
  end preload_replacement_retirement_watermarks;

  procedure publish_deferred_ticket
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     kind     : Guiyom.Protocol.Window_Lifecycle.Cleanup_Kind;
     schedule : Interfaces.Unsigned_64)
  is
    index : constant Optional_Window_Registry_Index :=
      identity_index (identity);
  begin
    if index = 0 then
      raise Program_Error with "invalid deferred Window identity";
    end if;

    self.z_mutex.lock;
    begin
      declare
        ticket : Deferred_Window_Ticket renames
          self.deferred_window_tickets(Window_Registry_Index(index));
      begin
        if ticket.state /= Guiyom.Protocol.Window_Lifecycle.Empty or else
           schedule = 0 or else
           self.deferred_window_ticket_count = Guiyom.MAX_WINDOW_HANDLES
        then
          raise Program_Error with "invalid deferred Window ticket publication";
        end if;

        ticket :=
          (state        => Guiyom.Protocol.Window_Lifecycle.Ready,
           identity     => identity,
           generation   => identity_generation (identity),
           cleanup_kind => kind,
           schedule_id  => schedule,
           next_ready   => 0);
        if self.deferred_window_ready_tail = 0 then
          self.deferred_window_ready_head := index;
        else
          self.deferred_window_tickets
            (Window_Registry_Index(self.deferred_window_ready_tail))
              .next_ready := index;
        end if;
        self.deferred_window_ready_tail   := index;
        self.deferred_window_ticket_count :=
          self.deferred_window_ticket_count + 1;
        if self.deferred_window_reclaim_count_for_test < Natural'last then
          self.deferred_window_reclaim_count_for_test :=
            self.deferred_window_reclaim_count_for_test + 1;
        end if;
      end;
    exception
      when others =>
        self.z_mutex.unlock;
        raise;
    end;
    self.z_mutex.unlock;
  end publish_deferred_ticket;

  procedure finalize_reclaim
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access;
     callbacks : Window_Callbacks)
  is
    index : constant Optional_Window_Registry_Index
          := identity_index (identity);
    object_address : constant System.Address :=
      (if object = null then System.NULL_ADDRESS else object.all'address);
    result : Guiyom.Protocol.Window_Lifecycle.Cleanup_Step_Result;
  begin
    if index = 0 or else
       object = null or else
       callbacks.request_reclaim = null
    then
      return;
    end if;

    if not cleanup_allowed (self) then
      return;
    end if;

    begin
      callbacks.request_reclaim (object, result);
    exception
      when others =>
        self.window_registry_mutex.lock;
        begin
          declare
            item : Window_Registry_Entry renames
              self.window_registry(Window_Registry_Index(index));
          begin
            if same_entry (item, identity, object) then
              quarantine_locked (item);
            end if;
            self.window_cleanup_admission_open := False;
            self.window_registry_state         := Registry_Quarantined;
          end;
        exception
          when others =>
            self.window_registry_mutex.unlock;
            raise;
        end;
        self.window_registry_mutex.unlock;
        return;
    end;

    self.window_registry_mutex.lock;
    begin
      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(index));
      begin
        if not self.window_cleanup_admission_open or else
           self.window_registry_state not in
             Registry_Open | Registry_Native_Stopping |
              Registry_Native_Stopped | Registry_Closing
        then
          if same_entry (item, identity, object) then
            quarantine_locked (item);
          end if;
          self.window_cleanup_admission_open := False;
          self.window_registry_state         := Registry_Quarantined;
          self.window_registry_mutex.unlock;
          return;
        end if;
      end;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;

    if result /= Guiyom.Protocol.Window_Lifecycle.Cleanup_Completed and then
       result /= Guiyom.Protocol.Window_Lifecycle.Step_Completed
    then
      self.window_registry_mutex.lock;
      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(index));
      begin
        if same_entry (item, identity, object) then
          quarantine_locked (item);
        end if;
        self.window_cleanup_admission_open := False;
        self.window_registry_state         := Registry_Quarantined;
      end;
      self.window_registry_mutex.unlock;
      return;
    end if;

    self.window_registry_mutex.lock;
    declare
      item : Window_Registry_Entry renames
        self.window_registry(Window_Registry_Index(index));
    begin
      if same_entry (item, identity, object) then
        item.final_release_state :=
          Guiyom.Protocol.Window_Lifecycle.Release_In_Progress;
      else
        if self.unknown_window_physical_retain_barrier_count < Natural'last then
          self.unknown_window_physical_retain_barrier_count :=
            self.unknown_window_physical_retain_barrier_count + 1;
        end if;
        self.window_cleanup_admission_open := False;
        self.window_registry_state         := Registry_Quarantined;
        self.window_registry_mutex.unlock;
        return;
      end if;
    end;
    self.window_registry_mutex.unlock;

    begin
      Guiyom.Widget.release_live (object);
    exception
      when others =>
        self.window_registry_mutex.lock;
        declare
          item : Window_Registry_Entry renames
            self.window_registry(Window_Registry_Index(index));
        begin
          if same_entry (item, identity, object) then
            if item.unknown_physical_retain_barrier_count < Natural'last then
              item.unknown_physical_retain_barrier_count :=
                item.unknown_physical_retain_barrier_count + 1;
            end if;
            item.final_release_state :=
              Guiyom.Protocol.Window_Lifecycle.Release_Outcome_Unknown;
            item.diagnostic_object_address := object_address;
            quarantine_locked (item);
          elsif self.unknown_window_physical_retain_barrier_count < Natural'last
          then
            self.unknown_window_physical_retain_barrier_count :=
              self.unknown_window_physical_retain_barrier_count + 1;
          end if;
          self.window_cleanup_admission_open := False;
          self.window_registry_state         := Registry_Quarantined;
        end;
        self.window_registry_mutex.unlock;
        return;
    end;

    -- release_live may have reclaimed object storage.  The pointer is only an
    -- opaque identity value below and must not be dereferenced.
    self.window_registry_mutex.lock;
    begin
      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(index));
      begin
        if same_entry (item, identity, object) then
          item.final_release_state :=
            Guiyom.Protocol.Window_Lifecycle.Released;
          item.retirement_retain_owned := False;
          item.object                  := null;
          item.callbacks               := NULL_WINDOW_CALLBACKS;
          item.cleanup_in_progress     := False;
          item.cleanup_disposition     :=
            Guiyom.Protocol.Window_Lifecycle.Direct_Reclaim;
          item.deferred_schedule_id        := 0;
          item.deferred_schedule_published := False;
          if not item.terminal_destroy_enqueued then
            release_slot_locked (self, Window_Registry_Index(index));
          end if;
        else
          self.window_cleanup_admission_open := False;
          self.window_registry_state         := Registry_Quarantined;
        end if;
      end;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;

    self.z_mutex.lock;
    if self.completed_window_reclaim_count_for_test < Natural'last then
      self.completed_window_reclaim_count_for_test :=
        self.completed_window_reclaim_count_for_test + 1;
    end if;
    self.z_mutex.unlock;
  end finalize_reclaim;

  procedure process_cleanup_claim
    (self                  : in out Context;
     claim                 : Cleanup_Claim;
     direct_progress       : Boolean;
     transfer_terminal_now : Boolean;
     durable_progress      : out Boolean;
     continue_direct       : out Boolean)
  is
    phase    : Guiyom.Protocol.Window_Lifecycle.Cleanup_Phase := claim.phase;
    result   : Guiyom.Protocol.Window_Lifecycle.Cleanup_Step_Result :=
      Guiyom.Protocol.Window_Lifecycle.Retryable_Failure;
    command_identity : Guiyom.Protocol.Window_Control.Command_Identity :=
      (others => <>);
    defer_to_z : Boolean := False;
    schedule : Interfaces.Unsigned_64 := 0;
    maintenance_enqueued : Boolean := False;
    phase_before : constant Guiyom.Protocol.Window_Lifecycle.Cleanup_Phase :=
      claim.phase;
  begin
    durable_progress := False;
    continue_direct  := False;
    if not claim.valid or else claim.callbacks.cleanup_step = null then
      return;
    end if;

    begin
      claim.callbacks.cleanup_step
        (claim.object, phase, result, command_identity,
          (owner => Guiyom.Session.to_address (self'Unchecked_Access),
           identity => claim.identity, claim_id => claim.claim_id,
           notify => notify_cleanup_progress'Access));
    exception
      when others =>
        result := Guiyom.Protocol.Window_Lifecycle.Terminal_Failure;
    end;

    self.window_registry_mutex.lock;
    begin
      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(claim.index));
      begin
        if not self.window_cleanup_admission_open or else
           self.window_registry_state not in
             Registry_Open | Registry_Native_Stopping |
              Registry_Native_Stopped | Registry_Closing
        then
          if same_entry (item, claim.identity, claim.object) then
            quarantine_locked (item);
          end if;
          self.window_cleanup_admission_open := False;
          self.window_registry_state         := Registry_Quarantined;
          self.window_registry_mutex.unlock;
          return;
        end if;
      end;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;

    if result = Guiyom.Protocol.Window_Lifecycle.Waiting_For_Progress and then
       self.pause_cleanup_wait_for_test
    then
      self.cleanup_wait_paused_for_test := True;
      while self.pause_cleanup_wait_for_test loop
        delay 0.001;
      end loop;
      self.cleanup_wait_paused_for_test := False;
    end if;

    if result /= Guiyom.Protocol.Window_Lifecycle.Terminal_Failure and then
       command_identity.handle /= Guiyom.NULL_WINDOW_HANDLE
    then
      begin
        ensure_terminal_destroy_for_identity
          (self,
           command_identity.handle,
           command_identity.revision,
           claim.identity,
           transfer_now => transfer_terminal_now and then
             phase_before =
               Guiyom.Protocol.Window_Lifecycle.Destroy_Not_Started);
      exception
        when Storage_Error =>
          phase  := phase_before;
          result := Guiyom.Protocol.Window_Lifecycle.Retryable_Failure;
        when others =>
          result := Guiyom.Protocol.Window_Lifecycle.Terminal_Failure;
      end;
    end if;

    if result = Guiyom.Protocol.Window_Lifecycle.Cleanup_Completed then
      self.z_mutex.lock;
      defer_to_z := self.active_z_dispatch_snapshot_count /= 0;
      self.z_mutex.unlock;
    end if;

    self.window_registry_mutex.lock;
    begin
      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(claim.index));
      begin
        if not same_entry (item, claim.identity, claim.object) or else
           not item.cleanup_in_progress or else
           item.cleanup_claim_id /= claim.claim_id
        then
          raise Program_Error with "stale Window cleanup claim";
        end if;

        item.cleanup_phase := phase;

        case result is
          when Guiyom.Protocol.Window_Lifecycle.Step_Completed =>
            item.cleanup_in_progress := False;
            if direct_progress and then item.active_call_count = 0 then
              continue_direct := True;
            else
              enqueue_cleanup_work_locked
                (self,
                 Window_Registry_Index(claim.index),
                 maintenance_enqueued);
            end if;

          when Guiyom.Protocol.Window_Lifecycle.Retryable_Failure =>
            item.cleanup_in_progress := False;
            enqueue_cleanup_work_locked
              (self,
               Window_Registry_Index(claim.index),
               maintenance_enqueued);
          when Guiyom.Protocol.Window_Lifecycle.Waiting_For_Progress =>
            item.cleanup_in_progress := False;
            if item.cleanup_progress_notified then
              enqueue_cleanup_work_locked
                (self, Window_Registry_Index(claim.index), maintenance_enqueued);
            else
              item.cleanup_waiting := True;
              self.waiting_cleanup_count := self.waiting_cleanup_count + 1;
            end if;
          when Guiyom.Protocol.Window_Lifecycle.Terminal_Failure =>
            item.cleanup_in_progress := False;
            quarantine_locked (item);
            self.window_cleanup_admission_open := False;
            self.window_registry_state         := Registry_Quarantined;

          when Guiyom.Protocol.Window_Lifecycle.Deferred_To_Z |
               Guiyom.Protocol.Window_Lifecycle.Cleanup_Completed =>
            if defer_to_z or else
               result = Guiyom.Protocol.Window_Lifecycle.Deferred_To_Z
            then
              if self.next_deferred_schedule_id = 0 or else
                 self.next_deferred_schedule_id = Interfaces.Unsigned_64'last
              then
                item.cleanup_in_progress := False;
                quarantine_locked (item);
                self.window_cleanup_admission_open := False;
                self.window_registry_state         := Registry_Quarantined;
              else
                schedule                       :=
                  self.next_deferred_schedule_id;
                self.next_deferred_schedule_id :=
                  self.next_deferred_schedule_id + 1;
                item.cleanup_disposition :=
                  Guiyom.Protocol.Window_Lifecycle.Deferred_To_Z;
                item.deferred_schedule_id        := schedule;
                item.deferred_schedule_published := False;
              end if;
            end if;
        end case;
      end;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;

    if maintenance_enqueued then
      Guiyom.Session.request_maintenance_wakeup (self);
    end if;

    if schedule /= 0 then
      begin
        publish_deferred_ticket (self, claim.identity, claim.kind, schedule);

        self.window_registry_mutex.lock;
        declare
          item : Window_Registry_Entry renames
            self.window_registry(Window_Registry_Index(claim.index));
        begin
          if same_entry (item, claim.identity, claim.object) and then
             item.deferred_schedule_id = schedule and then
             item.cleanup_in_progress and then
             item.cleanup_claim_id = claim.claim_id
          then
            item.deferred_schedule_published := True;
            item.cleanup_in_progress         := False;
          end if;
        end;
        self.window_registry_mutex.unlock;
        Guiyom.Session.request_maintenance_wakeup (self);
      exception
        when others =>
          self.window_registry_mutex.lock;
          declare
            item : Window_Registry_Entry renames
              self.window_registry(Window_Registry_Index(claim.index));
          begin
            if same_entry (item, claim.identity, claim.object) and then
               item.deferred_schedule_id = schedule
            then
              item.cleanup_in_progress := False;
              quarantine_locked (item);
              self.window_cleanup_admission_open := False;
              self.window_registry_state         := Registry_Quarantined;
            end if;
          end;
          self.window_registry_mutex.unlock;
          return;
      end;
    elsif result = Guiyom.Protocol.Window_Lifecycle.Cleanup_Completed and then
          not defer_to_z
    then
      finalize_reclaim (self, claim.identity, claim.object, claim.callbacks);
    end if;

    case result is
      when Guiyom.Protocol.Window_Lifecycle.Step_Completed =>
        durable_progress := True;

      when Guiyom.Protocol.Window_Lifecycle.Deferred_To_Z |
           Guiyom.Protocol.Window_Lifecycle.Cleanup_Completed =>
        durable_progress := True;

      when Guiyom.Protocol.Window_Lifecycle.Waiting_For_Progress =>
        durable_progress := True;

      when Guiyom.Protocol.Window_Lifecycle.Retryable_Failure |
           Guiyom.Protocol.Window_Lifecycle.Terminal_Failure =>
        null;
    end case;
  end process_cleanup_claim;

  procedure process_cleanup_claim
    (self             : in out Context;
     claim            : Cleanup_Claim;
     durable_progress : out Boolean)
  is
    continue_direct : Boolean;
  begin
    process_cleanup_claim
      (self,
       claim,
       direct_progress       => False,
       transfer_terminal_now => False,
       durable_progress      => durable_progress,
       continue_direct       => continue_direct);
    pragma assert (not continue_direct);
  end process_cleanup_claim;

  procedure progress_cleanup_direct
    (self  : in out Context;
     claim : Cleanup_Claim)
  is
    current                 : Cleanup_Claim := claim;
    next_claim              : Cleanup_Claim;
    durable_progress        : Boolean;
    continue_direct         : Boolean := False;
    maintenance_enqueued    : Boolean := False;
    registry_is_quarantined : Boolean := False;
  begin
    if not current.valid or else current.index = 0 then
      return;
    end if;

    for iteration in 1 .. DIRECT_CLEANUP_BUDGET loop
      process_cleanup_claim
        (self,
         current,
         direct_progress       => True,
         transfer_terminal_now => False,
         durable_progress      => durable_progress,
         continue_direct       => continue_direct);

      exit when not continue_direct;
      pragma assert (durable_progress);

      self.window_registry_mutex.lock;
      begin
        declare
          item : Window_Registry_Entry renames
            self.window_registry(Window_Registry_Index(current.index));
        begin
          if not same_entry (item, current.identity, current.object) or else
             item.state /= Guiyom.Protocol.Window_Lifecycle.Retiring or else
             item.active_call_count /= 0 or else
             item.cleanup_in_progress or else
             item.cleanup_work_queued or else
             item.cleanup_quarantined or else
             item.cleanup_disposition /=
               Guiyom.Protocol.Window_Lifecycle.Direct_Reclaim
          then
            if same_entry (item, current.identity, current.object) then
              quarantine_locked (item);
            end if;
            self.window_cleanup_admission_open := False;
            self.window_registry_state         := Registry_Quarantined;
          elsif iteration = DIRECT_CLEANUP_BUDGET then
            enqueue_cleanup_work_locked
              (self,
               Window_Registry_Index(current.index),
               maintenance_enqueued);
            if not maintenance_enqueued then
              quarantine_locked (item);
              self.window_cleanup_admission_open := False;
              self.window_registry_state         := Registry_Quarantined;
            end if;
          else
            issue_claim_locked
              (self,
               Window_Registry_Index(current.index),
               current.identity,
               next_claim);
            if not next_claim.valid then
              quarantine_locked (item);
              self.window_cleanup_admission_open := False;
              self.window_registry_state         := Registry_Quarantined;
            end if;
          end if;
        end;
        registry_is_quarantined :=
          self.window_registry_state = Registry_Quarantined;
      exception
        when others =>
          self.window_registry_mutex.unlock;
          raise;
      end;
      self.window_registry_mutex.unlock;

      exit when registry_is_quarantined or else
        iteration = DIRECT_CLEANUP_BUDGET;
      current := next_claim;
    end loop;

    if registry_is_quarantined then
      Guiyom.Session.quarantine_from_window_registry (self);
    elsif maintenance_enqueued then
      Guiyom.Session.request_maintenance_wakeup (self);
    end if;
  exception
    when others =>
      self.window_registry_mutex.lock;
      begin
        registry_is_quarantined :=
          self.window_registry_state = Registry_Quarantined;
      exception
        when others =>
          self.window_registry_mutex.unlock;
          raise;
      end;
      self.window_registry_mutex.unlock;
      if registry_is_quarantined then
        Guiyom.Session.quarantine_from_window_registry (self);
      end if;
      raise;
  end progress_cleanup_direct;

  procedure process_one_cleanup_work
    (self      : in out Context;
     processed : out Boolean;
     durable_progress : out Boolean)
  is
    index    : Optional_Window_Registry_Index;
    schedule : Interfaces.Unsigned_64;
    claim    : Cleanup_Claim;
  begin
    processed        := False;
    durable_progress := False;
    if not cleanup_allowed (self) then
      return;
    end if;

    self.window_registry_mutex.lock;
    begin
      if self.window_registry_state not in Registry_Open | Registry_Native_Stopping |
              Registry_Native_Stopped | Registry_Closing then
        self.window_registry_mutex.unlock;
        return;
      end if;

      index := self.cleanup_work_head;
      if index = 0 then
        self.window_registry_mutex.unlock;
        return;
      end if;

      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(index));
      begin
        schedule := item.cleanup_work_schedule_id;
        if not item.cleanup_work_queued or else schedule = 0 or else
           self.cleanup_work_count = 0
        then
          raise Program_Error with "corrupt Window cleanup queue";
        end if;

        self.cleanup_work_head := item.cleanup_work_next;
        if self.cleanup_work_head = 0 then
          self.cleanup_work_tail := 0;
        end if;
        self.cleanup_work_count  := self.cleanup_work_count - 1;
        item.cleanup_work_next   := 0;
        item.cleanup_work_queued := False;

        if item.state /= Guiyom.Protocol.Window_Lifecycle.Retiring or else
           not cleanup_step_is_runnable (item) or else
           item.cleanup_in_progress or else
           item.cleanup_quarantined or else
           item.cleanup_disposition =
             Guiyom.Protocol.Window_Lifecycle.Deferred_To_Z
        then
          quarantine_locked (item);
          self.window_cleanup_admission_open := False;
          self.window_registry_state         := Registry_Quarantined;
          raise Program_Error with "invalid Window cleanup schedule state";
        end if;

        issue_claim_locked
          (self,
           Window_Registry_Index(index),
           make_identity (Window_Registry_Index(index), item.generation),
           claim);
        if not claim.valid or else claim.schedule_id /= schedule then
          quarantine_locked (item);
          self.window_cleanup_admission_open := False;
          self.window_registry_state         := Registry_Quarantined;
          raise Program_Error with "stale Window cleanup schedule";
        end if;
        item.cleanup_work_schedule_id := 0;
      end;
      processed := True;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;

    if claim.valid then
      process_cleanup_claim (self, claim, durable_progress);
    end if;
  end process_one_cleanup_work;

  procedure retry_retiring_entries (self : in out Context)
  is
    quota            : Natural;
    processed        : Boolean;
    durable_progress : Boolean;
  begin
    self.window_registry_mutex.lock;
    quota := self.cleanup_work_count;
    self.window_registry_mutex.unlock;

    for iteration in 1 .. quota loop
      process_one_cleanup_work (self, processed, durable_progress);
      pragma assert (not durable_progress or else processed);
      exit when not processed;
    end loop;
  end retry_retiring_entries;

  procedure repair_deferred_schedules (self : in out Context)
  is
    ready : Boolean;
  begin
    self.z_mutex.lock;
    ready := self.deferred_window_ready_head /= 0;
    self.z_mutex.unlock;
    if ready then
      Guiyom.Session.request_maintenance_wakeup (self);
    end if;
  end repair_deferred_schedules;

  procedure process_one_deferred_reclaim
    (self      : in out Context;
     processed : out Boolean;
     durable_progress : out Boolean)
  is
    ticket_index : Optional_Window_Registry_Index := 0;
    identity     : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    schedule     : Interfaces.Unsigned_64 := 0;
    object       : Guiyom.Widget.Widget_Access := null;
    callbacks    : Window_Callbacks;
    takeover     : Boolean := False;

    procedure restore_claimed_ticket is
    begin
      self.z_mutex.lock;
      begin
        declare
          ticket : Deferred_Window_Ticket renames
            self.deferred_window_tickets(Window_Registry_Index(ticket_index));
        begin
          if ticket.state /= Guiyom.Protocol.Window_Lifecycle.Claimed or else
             ticket.identity /= identity or else
             ticket.schedule_id /= schedule
          then
            self.z_reclaim_in_progress := False;
            raise Program_Error with "stale deferred Window claim";
          end if;

          ticket.state                    :=
            Guiyom.Protocol.Window_Lifecycle.Ready;
          ticket.next_ready               := self.deferred_window_ready_head;
          self.deferred_window_ready_head := ticket_index;
          if self.deferred_window_ready_tail = 0 then
            self.deferred_window_ready_tail := ticket_index;
          end if;
          self.z_reclaim_in_progress := False;
        end;
      exception
        when others =>
          self.z_mutex.unlock;
          raise;
      end;
      self.z_mutex.unlock;
    end restore_claimed_ticket;

    procedure consume_claimed_ticket is
    begin
      self.z_mutex.lock;
      begin
        declare
          ticket : Deferred_Window_Ticket renames
            self.deferred_window_tickets(Window_Registry_Index(ticket_index));
        begin
          if ticket.state /= Guiyom.Protocol.Window_Lifecycle.Claimed or else
             ticket.identity /= identity or else
             ticket.schedule_id /= schedule or else
             self.deferred_window_ticket_count = 0
          then
            raise Program_Error with "stale deferred Window claim";
          end if;
          ticket                            := (others => <>);
          self.deferred_window_ticket_count :=
            self.deferred_window_ticket_count - 1;
        end;
      exception
        when others =>
          self.z_reclaim_in_progress := False;
          self.z_mutex.unlock;
          raise;
      end;
      self.z_mutex.unlock;
    end consume_claimed_ticket;

    procedure release_reclaim_barrier is
    begin
      self.z_mutex.lock;
      self.z_reclaim_in_progress := False;
      self.z_mutex.unlock;
    end release_reclaim_barrier;

    procedure quarantine_registry is
    begin
      self.window_registry_mutex.lock;
      self.window_cleanup_admission_open := False;
      self.window_registry_state         := Registry_Quarantined;
      self.window_registry_mutex.unlock;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end quarantine_registry;
  begin
    processed        := False;
    durable_progress := False;
    if not cleanup_allowed (self) then
      return;
    end if;

    self.z_mutex.lock;
    begin
      if self.active_z_dispatch_snapshot_count /= 0 or else
         self.z_reclaim_in_progress or else
         self.deferred_window_ready_head = 0
      then
        self.z_mutex.unlock;
        return;
      end if;

      ticket_index := self.deferred_window_ready_head;
      declare
        ticket : Deferred_Window_Ticket renames
          self.deferred_window_tickets(Window_Registry_Index(ticket_index));
      begin
        if ticket.state /= Guiyom.Protocol.Window_Lifecycle.Ready or else
           ticket.schedule_id = 0 or else
           ticket.generation /= identity_generation (ticket.identity)
        then
          raise Program_Error with "corrupt deferred Window queue";
        end if;
        self.deferred_window_ready_head := ticket.next_ready;
        if self.deferred_window_ready_head = 0 then
          self.deferred_window_ready_tail := 0;
        end if;
        ticket.next_ready          := 0;
        ticket.state               := Guiyom.Protocol.Window_Lifecycle.Claimed;
        identity                   := ticket.identity;
        schedule                   := ticket.schedule_id;
        self.z_reclaim_in_progress := True;
      end;
    exception
      when others =>
        self.z_mutex.unlock;
        raise;
    end;
    self.z_mutex.unlock;

    declare
      index : constant Optional_Window_Registry_Index :=
        identity_index (identity);
    begin
      if index /= ticket_index then
        quarantine_registry;
        restore_claimed_ticket;
        raise Program_Error with "deferred Window slot mismatch";
      end if;

      self.window_registry_mutex.lock;
      begin
        declare
          item : Window_Registry_Entry renames
            self.window_registry(Window_Registry_Index(index));
        begin
          if self.window_registry_state in
               Registry_Open | Registry_Native_Stopping |
              Registry_Native_Stopped | Registry_Closing and then
             item.state = Guiyom.Protocol.Window_Lifecycle.Retiring and then
             item.generation = identity_generation (identity) and then
             item.deferred_schedule_id = schedule and then
             item.deferred_schedule_published and then
             item.cleanup_disposition =
               Guiyom.Protocol.Window_Lifecycle.Deferred_To_Z and then
             not item.cleanup_in_progress
          then
            item.cleanup_in_progress := True;
            item.cleanup_disposition :=
              Guiyom.Protocol.Window_Lifecycle.Direct_Reclaim;
            item.deferred_schedule_published := False;
            object                           := item.object;
            callbacks                        := item.callbacks;
            takeover                         := True;
          elsif self.window_registry_state in Registry_Open | Registry_Native_Stopping |
              Registry_Native_Stopped | Registry_Closing
          then
            self.window_cleanup_admission_open := False;
            self.window_registry_state         := Registry_Quarantined;
          end if;
        end;
      exception
        when others =>
          self.window_registry_mutex.unlock;
          raise;
      end;
      self.window_registry_mutex.unlock;
    exception
      when others =>
        restore_claimed_ticket;
        raise;
    end;

    if not takeover then
      restore_claimed_ticket;
      return;
    end if;

    begin
      consume_claimed_ticket;
    exception
      when others =>
        quarantine_registry;
        raise;
    end;

    begin
      finalize_reclaim (self, identity, object, callbacks);
    exception
      when others =>
        quarantine_registry;
        release_reclaim_barrier;
        raise;
    end;
    release_reclaim_barrier;
    processed        := True;
    durable_progress := True;
  end process_one_deferred_reclaim;

  procedure drain_deferred_if_idle (self : in out Context)
  is
    quota            : Natural;
    processed        : Boolean;
    durable_progress : Boolean;
  begin
    self.z_mutex.lock;
    quota := self.deferred_window_ticket_count;
    self.z_mutex.unlock;

    for iteration in 1 .. quota loop
      process_one_deferred_reclaim (self, processed, durable_progress);
      pragma assert (not durable_progress or else processed);
      exit when not processed;
    end loop;
  end drain_deferred_if_idle;

  function maintenance_work_count (self : in out Context) return Natural
  is
    cleanup_count  : Natural;
    deferred_count : Natural;
    pending_count  : Natural;
  begin
    self.window_registry_mutex.lock;
    cleanup_count := self.cleanup_work_count + self.waiting_cleanup_count;
    self.window_registry_mutex.unlock;

    self.z_mutex.lock;
    deferred_count := self.deferred_window_ticket_count;
    self.z_mutex.unlock;

    self.display_recovery_mutex.lock;
    pending_count := self.pending_terminal_destroy_count;
    self.display_recovery_mutex.unlock;

    if cleanup_count > Natural'last - deferred_count or else
       cleanup_count + deferred_count > Natural'last - pending_count
    then
      return Natural'last;
    end if;
    return cleanup_count + deferred_count + pending_count;
  end maintenance_work_count;

  function maintenance_rearm_required (self : in out Context) return Boolean
  is
    cleanup_ready : Boolean;
    deferred_ready : Boolean;
    terminal_ready : Boolean;
    native_stopping : Boolean;
  begin
    if not cleanup_allowed (self) then
      return False;
    end if;

    self.window_registry_mutex.lock;
    begin
      cleanup_ready := self.cleanup_work_head /= 0;
      native_stopping :=
        self.window_registry_state = Registry_Native_Stopping;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;

    self.z_mutex.lock;
    begin
      deferred_ready := self.deferred_window_ready_head /= 0 and then
        self.active_z_dispatch_snapshot_count = 0 and then
        not self.z_reclaim_in_progress;
    exception
      when others =>
        self.z_mutex.unlock;
        raise;
    end;
    self.z_mutex.unlock;

    self.display_recovery_mutex.lock;
    begin
      terminal_ready := not native_stopping and then
         self.pending_terminal_ready_head /= 0;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;

    return cleanup_ready or else deferred_ready or else terminal_ready;
  end maintenance_rearm_required;

  procedure process_maintenance
    (self           : in out Context;
     max_work       : Natural;
     processed      : out Natural;
     durable_progress : out Boolean;
     work_remaining : out Boolean)
  is
    cleanup_quota  : Natural;
    deferred_quota : Natural;
    pending_quota  : Natural;
    did_work       : Boolean;
    work_progress  : Boolean;
    made_attempt   : Boolean;
    quarantined    : Boolean := False;
  begin
    processed        := 0;
    durable_progress := False;

    self.window_registry_mutex.lock;
    cleanup_quota := self.cleanup_work_count;
    self.window_registry_mutex.unlock;
    self.z_mutex.lock;
    deferred_quota := self.deferred_window_ticket_count;
    self.z_mutex.unlock;
    self.display_recovery_mutex.lock;
    pending_quota := self.pending_terminal_destroy_count;
    self.display_recovery_mutex.unlock;

    while processed < max_work loop
      made_attempt := False;

      if cleanup_quota > 0 and then processed < max_work then
        cleanup_quota := cleanup_quota - 1;
        process_one_cleanup_work (self, did_work, work_progress);
        durable_progress := durable_progress or else work_progress;
        if did_work then
          processed    := processed + 1;
          made_attempt := True;
        end if;
      end if;

      if deferred_quota > 0 and then processed < max_work then
        deferred_quota := deferred_quota - 1;
        process_one_deferred_reclaim (self, did_work, work_progress);
        durable_progress := durable_progress or else work_progress;
        if did_work then
          processed    := processed + 1;
          made_attempt := True;
        end if;
      end if;

      if pending_quota > 0 and then processed < max_work then
        pending_quota := pending_quota - 1;
        process_one_pending_terminal_destroy (self, did_work, work_progress);
        durable_progress := durable_progress or else work_progress;
        if did_work then
          processed    := processed + 1;
          made_attempt := True;
        end if;
      end if;

      exit when not made_attempt or else
        (cleanup_quota = 0 and then deferred_quota = 0 and then
         pending_quota = 0);
    end loop;

    work_remaining := maintenance_work_count (self) /= 0 or else
      self.terminal_authority_operations.active_count /= 0;
    self.window_registry_mutex.lock;
    quarantined := self.window_registry_state = Registry_Quarantined;
    self.window_registry_mutex.unlock;
    if quarantined then
      Guiyom.Session.quarantine_from_window_registry (self);
    end if;
  exception
    when others =>
      self.window_registry_mutex.lock;
      quarantined := self.window_registry_state = Registry_Quarantined;
      self.window_registry_mutex.unlock;
      if quarantined then
        Guiyom.Session.quarantine_from_window_registry (self);
      end if;
      raise;
  end process_maintenance;

  procedure require_quiescent (self : in out Context) is
  begin
    if self.terminal_authority_operations.active_count /= 0 then
      raise Program_Error with
        "Terminal destroy authority operation remains active";
    end if;

    self.window_registry_mutex.lock;
    begin
      for item of self.window_registry loop
        if item.state /= Guiyom.Protocol.Window_Lifecycle.Empty and then
           item.state /= Guiyom.Protocol.Window_Lifecycle.Exhausted
        then
          raise Program_Error with "Window Registry is not quiescent";
        end if;

        if item.active_call_count /= 0 or else
           item.unknown_physical_retain_barrier_count /= 0 or else
           item.cleanup_in_progress or else
           item.cleanup_work_queued or else
           item.cleanup_work_schedule_id /= 0 or else
           item.cleanup_disposition =
             Guiyom.Protocol.Window_Lifecycle.Deferred_To_Z or else
           item.cleanup_quarantined or else
           item.final_release_state =
             Guiyom.Protocol.Window_Lifecycle.Release_In_Progress or else
           item.final_release_state =
             Guiyom.Protocol.Window_Lifecycle.Release_Outcome_Unknown
        then
          raise Program_Error with "Window Registry authority remains";
        end if;
      end loop;

      if self.cleanup_work_count /= 0 or else
         self.cleanup_work_head /= 0 or else
         self.cleanup_work_tail /= 0 or else
         self.unknown_window_physical_retain_barrier_count /= 0
      then
        raise Program_Error with "Window cleanup queue authority remains";
      end if;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;

    self.z_mutex.lock;
    begin
      if self.active_z_dispatch_snapshot_count /= 0 or else
         self.deferred_window_ticket_count /= 0 or else
         self.deferred_window_ready_head /= 0 or else
         self.deferred_window_ready_tail /= 0 or else
         self.z_reclaim_in_progress
      then
        raise Program_Error with "active or deferred Z-order work remains";
      end if;

      for ticket of self.deferred_window_tickets loop
        if ticket.state /= Guiyom.Protocol.Window_Lifecycle.Empty then
          raise Program_Error with "Deferred Window ticket remains";
        end if;
      end loop;
    exception
      when others =>
        self.z_mutex.unlock;
        raise;
    end;
    self.z_mutex.unlock;

    self.display_recovery_mutex.lock;
    begin
      if self.pending_terminal_destroy_count /= 0 or else
         self.pending_terminal_ready_head /= 0 or else
         self.pending_terminal_ready_tail /= 0
      then
        raise Program_Error with "Pending Terminal Destroy remains";
      end if;

      for item of self.pending_terminal_destroy loop
        if item.state /= Guiyom.Protocol.Window_Lifecycle.Empty then
          raise Program_Error with "Terminal Destroy authority remains";
        end if;
      end loop;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;

    if Guiyom.Session.widget_gc_pending_count (self) /= 0 then
      raise Program_Error with "Widget GC reclaim holds remain";
    end if;
  end require_quiescent;

  procedure begin_finalize_preflight
    (self   : in out Context;
     result : out Finalize_Preflight_Result)
  is
    retryable : Boolean := False;
    fatal     : Boolean := False;
  begin
    self.window_registry_mutex.lock;
    begin
      case self.window_registry_state is
        when Registry_Open =>
          self.window_registry_state := Registry_Closing;
        when Registry_Closing | Registry_Native_Stopping |
             Registry_Native_Stopped =>
          null;
        when Registry_Quarantined =>
          fatal := True;
        when Registry_Closed =>
          raise Program_Error with "Window Registry is not open";
      end case;

      for item of self.window_registry loop
        fatal := fatal or else
          item.cleanup_quarantined or else
          item.unknown_physical_retain_barrier_count /= 0 or else
          item.final_release_state =
            Guiyom.Protocol.Window_Lifecycle.Release_Outcome_Unknown or else
          item.state = Guiyom.Protocol.Window_Lifecycle.Quarantined;

        retryable := retryable or else
          item.state in Guiyom.Protocol.Window_Lifecycle.Constructing |
                        Guiyom.Protocol.Window_Lifecycle.Live or else
          item.active_call_count /= 0 or else
          item.cleanup_in_progress or else
          item.final_release_state =
            Guiyom.Protocol.Window_Lifecycle.Release_In_Progress;
      end loop;

      fatal := fatal or else
        self.unknown_window_physical_retain_barrier_count /= 0;

      retryable := retryable or else
        self.terminal_authority_operations.active_count /= 0;

      if fatal then
        self.window_cleanup_admission_open := False;
        self.window_registry_state         := Registry_Quarantined;
        result                             := Finalize_Fatal_Blocker;
      elsif retryable then
        -- Rejected preflight is final under this mutex. Never expose a
        -- transient Closing gap to still-live Window admission/recovery.
        if self.window_registry_state = Registry_Closing then
          self.window_registry_state := Registry_Open;
        end if;
        result := Finalize_Retryable_Blocker;
      else
        result := Finalize_Ready;
      end if;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;
  end begin_finalize_preflight;

  procedure begin_initialization_rollback
    (self   : in out Context;
     result : out Finalize_Preflight_Result)
  is
    fatal : Boolean := False;
  begin
    self.window_registry_mutex.lock;
    begin
      case self.window_registry_state is
        when Registry_Closed | Registry_Open =>
          self.window_registry_state := Registry_Closing;
        when Registry_Closing =>
          null;
        when Registry_Quarantined | Registry_Native_Stopping |
             Registry_Native_Stopped =>
          fatal := True;
      end case;

      for item of self.window_registry loop
        fatal := fatal or else
          item.state not in Guiyom.Protocol.Window_Lifecycle.Empty |
                            Guiyom.Protocol.Window_Lifecycle.Exhausted or else
          item.active_call_count /= 0 or else
          item.unknown_physical_retain_barrier_count /= 0 or else
          item.cleanup_in_progress or else
          item.cleanup_work_queued or else
          item.cleanup_work_schedule_id /= 0 or else
          item.construction_retain_owned or else
          item.retirement_retain_owned or else
          item.terminal_destroy_enqueued or else
          item.final_release_state =
            Guiyom.Protocol.Window_Lifecycle.Release_In_Progress or else
          item.final_release_state =
            Guiyom.Protocol.Window_Lifecycle.Release_Outcome_Unknown;
      end loop;

      fatal := fatal or else
        self.cleanup_work_count /= 0 or else
        self.cleanup_work_head /= 0 or else
        self.cleanup_work_tail /= 0 or else
        self.unknown_window_physical_retain_barrier_count /= 0 or else
        self.terminal_authority_operations.active_count /= 0;

      if fatal then
        self.window_cleanup_admission_open := False;
        self.window_registry_state         := Registry_Quarantined;
        result                             := Finalize_Fatal_Blocker;
      else
        result := Finalize_Ready;
      end if;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;
  end begin_initialization_rollback;

  procedure rollback_finalize_preflight (self : in out Context) is
  begin
    self.window_registry_mutex.lock;
    begin
      if self.window_registry_state = Registry_Closing then
        self.window_registry_state := Registry_Open;
      elsif self.window_registry_state = Registry_Quarantined then
        raise Program_Error with "fatal Window Registry cannot roll back";
      end if;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;
  end rollback_finalize_preflight;

  procedure quarantine (self : in out Context) is
  begin
    self.window_registry_mutex.lock;
    self.window_cleanup_admission_open := False;
    self.window_registry_state         := Registry_Quarantined;
    self.window_registry_mutex.unlock;
  exception
    when others =>
      self.window_registry_mutex.unlock;
      raise;
  end quarantine;

  procedure wait_for_terminal_authority_operations (self : in out Context) is
  begin
    self.terminal_authority_operations.wait_until_idle;
  end wait_for_terminal_authority_operations;

  procedure publish_z_stop_gate
    (self                   : in out Context;
     force                  : Boolean;
     published              : out Boolean;
     active_snapshot_exists : out Boolean) is
  begin
    self.z_mutex.lock;
    begin
      active_snapshot_exists :=
        self.active_z_dispatch_snapshot_count /= 0 or else
        self.z_reclaim_in_progress;
      published := force or else not active_snapshot_exists;
      if published then
        self.z_dispatch_admission_open := False;
        self.is_finalizing             := True;
      end if;
    exception
      when others =>
        self.z_mutex.unlock;
        raise;
    end;
    self.z_mutex.unlock;
  end publish_z_stop_gate;

  procedure complete_finalize (self : in out Context) is
  begin
    if self.terminal_authority_operations.active_count /= 0 then
      raise Program_Error with
        "Terminal destroy authority operation remains at finalize commit";
    end if;

    self.window_registry_mutex.lock;
    begin
      if self.window_registry_state not in
           Registry_Closing | Registry_Native_Stopped
      then
        raise Program_Error with "Window Registry finalize state mismatch";
      end if;
      self.window_cleanup_admission_open := False;
      self.window_registry_state         := Registry_Closed;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;
  end complete_finalize;

  procedure snapshot_z_identities
    (self  : in out Context;
     ids   : out Identity_Snapshot;
     count : out Natural)
  is
    current : Guiyom.Window_Identity;
  begin
    ids   := [others => Guiyom.NULL_WINDOW_IDENTITY];
    count := 0;

    self.z_mutex.lock;
    begin
      current := self.z_bottom;
      while current /= Guiyom.NULL_WINDOW_IDENTITY loop
        if count = Guiyom.MAX_WINDOW_HANDLES then
          raise Program_Error with "Window Z-order cycle";
        end if;

        count                             := count + 1;
        ids(Window_Registry_Index(count)) := current;

        declare
          index : constant Optional_Window_Registry_Index :=
            identity_index (current);
        begin
          if index = 0 then
            raise Program_Error with "invalid Window Z-order identity";
          end if;
          current := self.z_above(Window_Registry_Index(index));
        end;
      end loop;
    exception
      when others =>
        self.z_mutex.unlock;
        raise;
    end;
    self.z_mutex.unlock;
  end snapshot_z_identities;

  procedure build_recovery_snapshot
    (self     : in out Context;
     snapshot : in out Guiyom.Snapshot.System_Snapshot)
  is
    ids   : Identity_Snapshot;
    count : Natural;
  begin
    snapshot.count := 0;
    snapshot_z_identities (self, ids, count);

    for z_order in 1 .. count loop
      declare
        object : Guiyom.Widget.Widget_Access;
        lease  : Window_Call_Lease;
      begin
        if try_acquire_dispatch
          (self, ids(Window_Registry_Index(z_order)), object, lease)
        then
          begin
            if lease.callbacks.capture_snapshot = null then
              raise Program_Error with "missing Window snapshot callback";
            end if;

            lease.callbacks.capture_snapshot
              (object, lease, snapshot.windows(z_order));
            snapshot.windows(z_order).z_order := z_order;
            snapshot.count := z_order;
          exception
            when others =>
              release_call (lease);
              raise;
          end;
          release_call (lease);
        end if;
      end;
    end loop;
  end build_recovery_snapshot;

  function route_native_text_commit
    (self      : in out Context;
     identity  : Guiyom.Window_Identity;
     text      : String) return Boolean
  is
    object   : Guiyom.Widget.Widget_Access;
    lease    : Window_Call_Lease;
    accepted : Boolean := False;
  begin
    if identity = Guiyom.NULL_WINDOW_IDENTITY or else
       text'length = 0
    then
      return False;
    end if;

    -- Text follows the same modal admission boundary as key transitions, but
    -- it is delivered synchronously to an exact retained editor target rather
    -- than entering the generic Session event queue.
    self.z_mutex.lock;
    declare
      modal : constant Guiyom.Window_Identity := self.modal_target;
      blocked : constant Boolean :=
        modal /= Guiyom.NULL_WINDOW_IDENTITY and then identity /= modal;
    begin
      self.z_mutex.unlock;
      if blocked then
        return False;
      end if;
    end;

    if not try_acquire_dispatch (self, identity, object, lease) then
      return False;
    end if;

    begin
      if lease.callbacks.commit_text = null then
        raise Program_Error with "missing Window text commit callback";
      end if;

      accepted := lease.callbacks.commit_text (object, lease, text);
    exception
      when others =>
        release_call (lease);
        raise;
    end;
    release_call (lease);
    return accepted;
  end route_native_text_commit;

  function capture_native_text_target
    (self              : in out Context;
     identity          : Guiyom.Window_Identity;
     target_generation : out Guiyom.Display.Native_Text_Target_Token;
     snapshot          : out Guiyom.Text_Input.Snapshot) return Guiyom.Text_Input.Status
  is
    object   : Guiyom.Widget.Widget_Access;
    lease    : Window_Call_Lease;
    accepted : Guiyom.Text_Input.Status := Guiyom.Text_Input.Stale_Activation;
  begin
    target_generation := Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN;
    snapshot          := (others => <>);
    if identity = Guiyom.NULL_WINDOW_IDENTITY then
      return Guiyom.Text_Input.Stale_Activation;
    end if;

    self.z_mutex.lock;
    declare
      modal : constant Guiyom.Window_Identity := self.modal_target;
      blocked : constant Boolean :=
        modal /= Guiyom.NULL_WINDOW_IDENTITY and then identity /= modal;
    begin
      self.z_mutex.unlock;
      if blocked then
        return Guiyom.Text_Input.Stale_Activation;
      end if;
    end;

    if not try_acquire_dispatch (self, identity, object, lease) then
      return Guiyom.Text_Input.Stale_Activation;
    end if;

    begin
      if lease.callbacks.capture_text_target = null then
        raise Program_Error with "missing Window text target callback";
      end if;
      accepted := lease.callbacks.capture_text_target
        (object, lease, target_generation, snapshot);
    exception
      when others =>
        release_call (lease);
        raise;
    end;
    release_call (lease);
    return accepted;
  end capture_native_text_target;

  function route_native_text_transaction
    (self              : in out Context;
     identity          : Guiyom.Window_Identity;
     target_generation : Guiyom.Display.Native_Text_Target_Token;
     transaction       : Guiyom.Text_Input.Transaction) return Guiyom.Text_Input.Status
  is
    object   : Guiyom.Widget.Widget_Access;
    lease    : Window_Call_Lease;
    accepted : Guiyom.Text_Input.Status := Guiyom.Text_Input.Stale_Activation;
  begin
    if identity = Guiyom.NULL_WINDOW_IDENTITY or else
       target_generation = Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN
    then
      return Guiyom.Text_Input.Stale_Activation;
    end if;

    self.z_mutex.lock;
    declare
      modal : constant Guiyom.Window_Identity := self.modal_target;
      blocked : constant Boolean :=
        modal /= Guiyom.NULL_WINDOW_IDENTITY and then identity /= modal;
    begin
      self.z_mutex.unlock;
      if blocked then
        return Guiyom.Text_Input.Stale_Activation;
      end if;
    end;

    if not try_acquire_dispatch (self, identity, object, lease) then
      return Guiyom.Text_Input.Stale_Activation;
    end if;

    begin
      if lease.callbacks.apply_text_transaction = null then
        raise Program_Error with "missing Window text transaction callback";
      end if;
      accepted := lease.callbacks.apply_text_transaction
        (object, lease, target_generation, transaction);
    exception
      when others =>
        release_call (lease);
        raise;
    end;
    release_call (lease);
    return accepted;
  end route_native_text_transaction;

  procedure route_event_to_identity
    (self : in out Context;
     ev   : access Guiyom.Events.Event;
     identity : Guiyom.Window_Identity)
  is
    object   : Guiyom.Widget.Widget_Access;
    lease    : Window_Call_Lease;
  begin
    if identity = Guiyom.NULL_WINDOW_IDENTITY then return; end if;

    -- The registered modal identity owns admission; creation/Z-order position
    -- may differ when an existing Window becomes modal. No pointer crosses Z.
    self.z_mutex.lock;
    declare
      modal : constant Guiyom.Window_Identity := self.modal_target;
      blocked : constant Boolean :=
        modal /= Guiyom.NULL_WINDOW_IDENTITY and then
        identity /= modal and then
        ev.kind in Guiyom.Events.Mouse_Button_Press   |
                   Guiyom.Events.Mouse_Button_Release |
                   Guiyom.Events.Mouse_Wheel          |
                   Guiyom.Events.Mouse_Motion         |
                   Guiyom.Events.Key_Press            |
                   Guiyom.Events.Key_Release;
    begin
      self.z_mutex.unlock;
      if blocked then
        return;
      end if;
    end;

    -- Cancellation retires existing input ownership even when a newly shown
    -- modal Window now blocks ordinary input to the previous target.

    if not try_acquire_dispatch (self, identity, object, lease) then
      return;
    end if;

    begin
      if lease.callbacks.dispatch_event = null then
        raise Program_Error with "missing Window dispatch callback";
      end if;
      lease.callbacks.dispatch_event (object, lease, ev.kind, ev);
    exception
      when others =>
        release_call (lease);
        raise;
    end;
    release_call (lease);
  end route_event_to_identity;

  procedure route_native_event
    (self : in out Context; ev : access Guiyom.Events.Event)
  is
  begin
    if self.conn /= null then
      route_event_to_identity(self, ev, self.conn.get_owner_identity(ev.window_id));
    end if;
  end route_native_event;

  procedure route_admitted_creation
    (self : in out Context; ev : access Guiyom.Events.Event;
     identity : Guiyom.Window_Identity)
  is
  begin
    if ev.kind /= Guiyom.Events.Window_Realized then
      raise Program_Error with "Registry: invalid admitted creation observation";
    end if;
    route_event_to_identity(self, ev, identity);
  end route_admitted_creation;

  procedure dispatch_temporal_target
    (self     : in out Context;
     identity : Guiyom.Window_Identity)
  is
    object : Guiyom.Widget.Widget_Access;
    lease  : Window_Call_Lease;
  begin
    if identity = Guiyom.NULL_WINDOW_IDENTITY then
      raise Program_Error with
        "Guiyom.Session.Window_Registry: null temporal target identity";
    end if;

    -- A request can become stale after it was admitted but before its Session
    -- opportunity. Registry generation/lifecycle admission is authoritative;
    -- stale temporal work is ordinary superseded work, not a callback.
    if not try_acquire_dispatch (self, identity, object, lease) then
      return;
    end if;

    begin
      if lease.callbacks.dispatch_temporal = null then
        raise Program_Error with "missing Window temporal callback";
      end if;
      lease.callbacks.dispatch_temporal (object, lease);
    exception
      when others =>
        release_call (lease);
        raise;
    end;
    release_call (lease);
  end dispatch_temporal_target;

  procedure dispatch_visual_target
    (self : in out Context; identity : Guiyom.Window_Identity;
     credit : not null access Boolean; blocking_closed : Boolean)
  is
    object : Guiyom.Widget.Widget_Access;
    lease : Window_Call_Lease;
  begin
    if identity = Guiyom.NULL_WINDOW_IDENTITY then
      raise Program_Error with "Guiyom.Session.Window_Registry: null visual target identity";
    end if;
    if not try_acquire_dispatch (self, identity, object, lease) then
      Guiyom.Session.settle_window_blocking_credit (self, credit);
      return;
    end if;
    begin
      if lease.callbacks.dispatch_visual = null then
        raise Program_Error with "missing Window visual callback";
      end if;
      lease.callbacks.dispatch_visual (object, lease, credit, blocking_closed);
      Guiyom.Session.settle_window_blocking_credit (self, credit);
    exception
      when others =>
        begin Guiyom.Session.settle_window_blocking_credit (self, credit);
        exception when others => null; end;
        begin release_call (lease); exception when others => null; end;
        raise;
    end;
    release_call (lease);
  end dispatch_visual_target;

  procedure dispatch_z_snapshot
    (self : in out Context;
     ev   : access Guiyom.Events.Event)
  is
    ids   : Identity_Snapshot;
    count : Natural;
    token : Z_Snapshot_Token;
    deferred_reclaim_ready : Boolean := False;
  begin
    if not acquire_z_snapshot (self, token) then
      return;
    end if;

    begin
      snapshot_z_identities (self, ids, count);

      for index in 1 .. count loop
        declare
          object : Guiyom.Widget.Widget_Access;
          lease  : Window_Call_Lease;
        begin
          if try_acquire_dispatch
            (self, ids(Window_Registry_Index(index)), object, lease)
          then
            if self.z_dispatch_race_target_for_test =
               ids(Window_Registry_Index(index))
            then
              self.z_dispatch_race_target_for_test :=
                Guiyom.NULL_WINDOW_IDENTITY;
              retire (self, ids(Window_Registry_Index(index)));
            end if;

            begin
              lease.callbacks.dispatch_event (object, lease, ev.kind, ev);
            exception
              when others =>
                release_call (lease);
                raise;
            end;
            release_call (lease);
          end if;
        end;
      end loop;
    exception
      when others =>
        declare
          ignored : constant Boolean := release_z_snapshot (token);
          pragma unreferenced (ignored);
        begin
          null;
        end;
        raise;
    end;

    deferred_reclaim_ready := release_z_snapshot (token);

    if deferred_reclaim_ready then
      Guiyom.Session.request_maintenance_wakeup (self);
    end if;
  end dispatch_z_snapshot;

  procedure clear_typography_bindings (self : in out Context)
  is
    ids   : Identity_Snapshot;
    count : Natural;
  begin
    snapshot_z_identities (self, ids, count);

    for index in 1 .. count loop
      declare
        object : Guiyom.Widget.Widget_Access;
        lease  : Window_Call_Lease;
      begin
        if try_acquire_dispatch
          (self, ids(Window_Registry_Index(index)), object, lease)
        then
          begin
            lease.callbacks.clear_binding (object, lease);
          exception
            when others =>
              release_call (lease);
              raise;
          end;
          release_call (lease);
        end if;
      end;
    end loop;
  end clear_typography_bindings;

end Guiyom.Session.Window_Registry;

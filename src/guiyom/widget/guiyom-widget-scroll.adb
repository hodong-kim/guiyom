-- ============================================================================
-- guiyom-widget-scroll.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Log;
with Ada.Unchecked_Deallocation;

package body Guiyom.Widget.Scroll is
  use type Interfaces.Unsigned_64;

  procedure advance_revision_locked (state : in out Shared_State) is
  begin
    if state.change_revision = Interfaces.Unsigned_64'Last then
      raise Program_Error with "Guiyom.Scroll: change revision exhausted";
    end if;
    state.change_revision := state.change_revision + 1;
  end advance_revision_locked;

  type Notification_Ticket is limited record
    target : Guiyom.Widget.Widget_Access := null;
    slot   : Positive := 1;
    owned  : Boolean := False;
  end record;
  type Ticket_Array is array (Positive range <>) of Notification_Ticket;
  use type Guiyom.Protocol.Widget_Lifecycle.State;

  procedure free_state is new Ada.Unchecked_Deallocation
    (Object => Shared_State,
     Name   => Shared_State_Access);

  function require_state (self : Context) return Shared_State_Access is
  begin
    if self.state = null then
      raise Program_Error with "Guiyom.Scroll: Context state is not live";
    end if;

    return self.state;
  end require_state;

  function require_state (lease : Context_Lease) return Shared_State_Access is
  begin
    if lease.holder.state = null then
      raise Program_Error with "Guiyom.Scroll: Context lease is not active";
    end if;

    return lease.holder.state;
  end require_state;

  procedure retain_state (state : Shared_State_Access) is
  begin
    if state = null then
      raise Program_Error with "Guiyom.Scroll: cannot retain null state";
    end if;

    state.mutex.lock;
    begin
      if state.reference_count = 0 then
        raise Program_Error with "Guiyom.Scroll: retaining released state";
      elsif state.reference_count = Natural'Last then
        raise Program_Error with "Guiyom.Scroll: state reference overflow";
      end if;

      state.reference_count := state.reference_count + 1;
    exception
      when others =>
        state.mutex.unlock;
        raise;
    end;
    state.mutex.unlock;
  end retain_state;

  function observers_empty_locked (state : Shared_State_Access) return Boolean is
  begin
    for item of state.targets loop
      if item.phase /= Empty then
        return False;
      end if;
    end loop;
    return True;
  end observers_empty_locked;

  procedure release_state
    (state        : in out Shared_State_Access;
     failure      : in out Ada.Exceptions.Exception_Occurrence;
     failed       : out Boolean)
  is
    owned : constant Shared_State_Access := state;
    final_release : Boolean := False;
    pragma Unreferenced (failure);
  begin
    failed := False;
    if owned = null then
      return;
    end if;
    owned.mutex.lock;
    begin
      if owned.reference_count = 0 then
        raise Program_Error with "Guiyom.Scroll: duplicate state release";
      end if;
      if owned.reference_count = 1 and then
         not observers_empty_locked (owned)
      then
        raise Program_Error with
          "Guiyom.Scroll: close observers before last value release";
      end if;
      owned.reference_count := owned.reference_count - 1;
      final_release := owned.reference_count = 0 and then owned.batch_count = 0;
    exception
      when others =>
        owned.mutex.unlock;
        raise;
    end;
    owned.mutex.unlock;
    state := null;
    if final_release then
      declare
        temp : Shared_State_Access := owned;
      begin
        free_state (temp);
      end;
    end if;
  end release_state;

  overriding procedure initialize (self : in out Context) is
  begin
    self.state := new Shared_State;
  end initialize;

  overriding procedure finalize (self : in out Context)
  is
    failure : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean;
  begin
    release_state (self.state, failure, failed);
    if failed then
      Ada.Exceptions.reraise_occurrence (failure);
    end if;
  end finalize;

  overriding procedure finalize (holder : in out Lease_Holder)
  is
    failure : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean;
  begin
    release_state (holder.state, failure, failed);
    if failed then
      Ada.Exceptions.reraise_occurrence (failure);
    end if;
  end finalize;

  procedure acquire
    (self  : in out Context;
     lease : in out Context_Lease)
  is
    state : constant Shared_State_Access := require_state (self);
  begin
    if lease.holder.state /= null then
      raise Program_Error with "Guiyom.Scroll: Context lease is already active";
    end if;

    retain_state (state);
    lease.holder.state := state;
  end acquire;

  procedure acquire
    (source : in out Context_Lease;
     lease  : in out Context_Lease)
  is
    state : constant Shared_State_Access := require_state (source);
  begin
    if lease.holder.state /= null then
      raise Program_Error with "Guiyom.Scroll: Context lease is already active";
    end if;

    retain_state (state);
    lease.holder.state := state;
  end acquire;

  procedure release (lease : in out Context_Lease)
  is
    failure : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean;
  begin
    release_state (lease.holder.state, failure, failed);
    if failed then
      Ada.Exceptions.reraise_occurrence (failure);
    end if;
  end release;

  function snapshot_state (state : Shared_State_Access) return Snapshot
  is
    result : Snapshot;
  begin
    if state = null then
      raise Program_Error with "Guiyom.Scroll: null state snapshot";
    end if;

    state.mutex.lock;
    begin
      result := state.current;
    exception
      when others =>
        state.mutex.unlock;
        raise;
    end;
    state.mutex.unlock;
    return result;
  end snapshot_state;

  function get_snapshot (self : in out Context) return Snapshot is
  begin
    return snapshot_state (require_state (self));
  end get_snapshot;

  function get_snapshot (lease : in out Context_Lease) return Snapshot is
  begin
    return snapshot_state (require_state (lease));
  end get_snapshot;

  procedure settle_claimed_slot (state : Shared_State_Access; slot : Positive)
  is
    failed : Boolean := False;
    failure : Ada.Exceptions.Exception_Occurrence;
  begin
    begin
      Guiyom.Widget.release_live_hold (state.targets(slot).hold);
    exception
      when error : others =>
        Ada.Exceptions.save_occurrence (failure, error);
        failed := True;
    end;

    -- Releasing reserves the stable entry while its by-reference hold changes
    -- off mutex. No competing path reads that payload or reuses this identity.
    state.mutex.lock;
    begin
      if state.targets(slot).hold.widget = null then
        state.targets(slot).target := null;
        state.targets(slot).phase := Empty;
      else
        state.targets(slot).phase := Faulted;
        Ada.Exceptions.save_occurrence (state.targets(slot).failure, failure);
      end if;
    exception
      when others =>
        state.mutex.unlock;
        raise;
    end;
    state.mutex.unlock;
    if failed then
      Ada.Exceptions.reraise_occurrence (failure);
    end if;
  end settle_claimed_slot;

  procedure settle_slot (state : Shared_State_Access; slot : Positive)
  is
    claimed : Boolean := False;
  begin
    state.mutex.lock;
    begin
      case state.targets(slot).phase is
        when Faulted =>
          Ada.Exceptions.reraise_occurrence (state.targets(slot).failure);
        when Retired =>
          if state.targets(slot).in_flight = 0 then
            state.targets(slot).phase := Releasing;
            claimed := True;
          end if;
        when others => null;
      end case;
    exception
      when others =>
        state.mutex.unlock;
        raise;
    end;
    state.mutex.unlock;
    if claimed then
      settle_claimed_slot (state, slot);
    end if;
  end settle_slot;

  procedure finish_notification
    (state : Shared_State_Access; ticket : in out Notification_Ticket)
  is
    claimed : Boolean := False;
  begin
    if not ticket.owned then
      return;
    end if;
    state.mutex.lock;
    begin
      if state.targets(ticket.slot).target /= ticket.target or else
         state.targets(ticket.slot).in_flight = 0
      then
        raise Program_Error with
          "Guiyom.Scroll: invalid observer notification completion";
      end if;
      state.targets(ticket.slot).in_flight :=
        state.targets(ticket.slot).in_flight - 1;
      ticket.owned := False;
      if state.targets(ticket.slot).in_flight = 0 and then
         state.targets(ticket.slot).phase = Retired
      then
        state.targets(ticket.slot).phase := Releasing;
        claimed := True;
      end if;
    exception
      when others =>
        state.mutex.unlock;
        raise;
    end;
    state.mutex.unlock;
    if claimed then
      settle_claimed_slot (state, ticket.slot);
    end if;
  end finish_notification;

  procedure notify_one (ticket : Notification_Ticket; kind : Notification_Kind)
  is
    token : Guiyom.Widget.Boundary_Lease;
    alive : Boolean;
  begin
    -- The observer hold and unconsumed flight ticket already retain storage.
    -- This is the same point-in-time Alive admission as the old extra retain.
    ticket.target.acquire (token);
    alive := ticket.target.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive
      and then not ticket.target.reclaim_requested;
    Guiyom.Widget.release (token);
    if alive then
      if kind = Offset_Changed then
        Guiyom.Widget.invalidate_scroll_arrangement (ticket.target.all);
      else
        ticket.target.invalidate_layout;
      end if;
      ticket.target.repaint;
    end if;
  end notify_one;

  procedure release_batch (state : Shared_State_Access)
  is
    final_release : Boolean;
  begin
    state.mutex.lock;
    begin
      if state.batch_count = 0 then
        raise Program_Error with "Guiyom.Scroll: duplicate notification batch";
      end if;
      state.batch_count := state.batch_count - 1;
      final_release := state.batch_count = 0 and then state.reference_count = 0;
    exception
      when others =>
        state.mutex.unlock;
        raise;
    end;
    state.mutex.unlock;
    if final_release then
      declare
        temp : Shared_State_Access := state;
      begin
        free_state (temp);
      end;
    end if;
  end release_batch;

  procedure notify_targets
    (state : Shared_State_Access; kind : Notification_Kind := Geometry_Changed)
  is
    tickets : Ticket_Array (1 .. MAX_OBSERVERS_PER_CONTEXT);
    target_count : Natural := 0;
    failed : Boolean := False;
    failure : Ada.Exceptions.Exception_Occurrence;

    procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.save_occurrence (failure, error);
        failed := True;
      end if;
    end remember;
  begin
    state.mutex.lock;
    begin
      if not state.observers_open then
        state.mutex.unlock;
        return;
      end if;
      if state.batch_count = Natural'Last then
        raise Program_Error with "Guiyom.Scroll: notification batch overflow";
      end if;
      -- Preflight the entire fixed table before any reservation is published.
      for item of state.targets loop
        if item.phase = Active and then item.in_flight = Natural'Last then
          raise Program_Error with "Guiyom.Scroll: observer notification count overflow";
        end if;
      end loop;
      state.batch_count := state.batch_count + 1;
      for i in state.targets'range loop
        if state.targets(i).phase = Active then
          state.targets(i).in_flight := state.targets(i).in_flight + 1;
          target_count := target_count + 1;
          tickets(target_count).target := state.targets(i).target;
          tickets(target_count).slot := i;
          tickets(target_count).owned := True;
        end if;
      end loop;
    exception
      when others =>
        state.mutex.unlock;
        raise;
    end;
    state.mutex.unlock;

    for i in 1 .. target_count loop
      if not failed then
        begin
          notify_one (tickets(i), kind);
        exception
          when error : others => remember (error);
        end;
      end if;
      begin
        finish_notification (state, tickets(i));
      exception
        when error : others => remember (error);
      end;
    end loop;
    begin
      release_batch (state);
    exception
      when error : others => remember (error);
    end;
    if failed then
      Ada.Exceptions.reraise_occurrence (failure);
    end if;
  end notify_targets;

  function maximum_offset (current : Snapshot) return Guiyom.Extent is
  begin
    if current.content_extent <= current.viewport_extent then
      return 0;
    end if;

    return current.content_extent - current.viewport_extent;
  end maximum_offset;

  function signed_magnitude (value : Guiyom.Coord) return Guiyom.Extent is
  begin
    if value = 0 then
      return 0;
    elsif value = Guiyom.Coord'First then
      -- abs(Coord'First) is not representable. Saturation is sufficient for a
      -- clamped relative movement and avoids signed negation overflow.
      return Guiyom.Extent'Last;
    elsif value < 0 then
      return Guiyom.Extent(-value);
    end if;

    return Guiyom.Extent(value);
  end signed_magnitude;

  function saturating_product
    (left  : Guiyom.Extent;
     right : Guiyom.Extent) return Guiyom.Extent
  is
  begin
    if left = 0 or else right = 0 then
      return 0;
    elsif right > Guiyom.Extent'Last / left then
      return Guiyom.Extent'Last;
    end if;

    return left * right;
  end saturating_product;

  function relative_offset
    (value : Snapshot; count : Guiyom.Coord; unit : Relative_Unit)
    return Guiyom.Extent
  is
    limit : constant Guiyom.Extent := maximum_offset(value);
    step : constant Guiyom.Extent :=
      (if unit = Line_Unit then value.line_step
       elsif unit = Page_Unit then value.viewport_extent else 1);
    magnitude : constant Guiyom.Extent := signed_magnitude(count);
    movement : constant Guiyom.Extent := saturating_product(step, magnitude);
    new_offset : Guiyom.Extent := value.offset;
  begin
    if count > 0 then
      if value.offset >= limit or else movement >= limit - value.offset then
        new_offset := limit;
      else
        new_offset := value.offset + movement;
      end if;
    elsif movement >= value.offset then
      new_offset := 0;
    else
      new_offset := value.offset - movement;
    end if;
    return new_offset;
  end relative_offset;

  procedure move_relative_state
    (state : Shared_State_Access;
     count : Guiyom.Coord;
     unit  : Relative_Unit)
  is
    changed : Boolean := False;
  begin
    if count = 0 then
      return;
    end if;

    state.mutex.lock;
    begin
      declare
        new_offset : constant Guiyom.Extent :=
          relative_offset(state.current, count, unit);
      begin
        if new_offset /= state.current.offset then
          advance_revision_locked (state.all);
          state.current.offset := new_offset;
          changed := True;
        end if;
      end;
    exception
      when others =>
        state.mutex.unlock;
        raise;
    end;
    state.mutex.unlock;

    if changed then
      notify_targets (state, Offset_Changed);
    end if;
  end move_relative_state;

  procedure set_offset_state
    (state  : Shared_State_Access;
     offset : Guiyom.Coord)
  is
    new_offset : Guiyom.Extent;
    changed    : Boolean := False;
  begin
    state.mutex.lock;
    begin
      declare
        limit : constant Guiyom.Extent := maximum_offset (state.current);
      begin
        if offset <= 0 then
          new_offset := 0;
        else
          new_offset := Guiyom.Extent'min (Guiyom.Extent(offset), limit);
        end if;
      end;

      if state.current.offset /= new_offset then
        advance_revision_locked (state.all);
        state.current.offset := new_offset;
        changed := True;
      end if;
    exception
      when others =>
        state.mutex.unlock;
        raise;
    end;
    state.mutex.unlock;

    if changed then
      notify_targets (state, Offset_Changed);
    end if;
  end set_offset_state;

  procedure set_offset
    (self   : in out Context;
     offset : Guiyom.Coord) is
  begin
    set_offset_state (require_state (self), offset);
  end set_offset;

  procedure set_offset
    (lease  : in out Context_Lease;
     offset : Guiyom.Coord) is
  begin
    set_offset_state (require_state (lease), offset);
  end set_offset;

  function get_offset (self : in out Context) return Guiyom.Coord is
  begin
    return Guiyom.Coord(get_snapshot (self).offset);
  end get_offset;

  procedure set_line_step
    (self      : in out Context;
     line_step : Guiyom.Coord)
  is
    state : Shared_State_Access;
  begin
    if line_step <= 0 then
      raise Constraint_Error with
        "Guiyom.Scroll: line step must be positive";
    end if;

    state := require_state (self);
    state.mutex.lock;
    begin
      if state.current.line_step /= Guiyom.Extent(line_step) then
        advance_revision_locked (state.all);
        state.current.line_step := Guiyom.Extent(line_step);
      end if;
    exception
      when others =>
        state.mutex.unlock;
        raise;
    end;
    state.mutex.unlock;
  end set_line_step;

  procedure move_distance
    (self : in out Context; distance : Guiyom.Coord) is
  begin
    move_relative_state (require_state (self), distance, Distance_Unit);
  end move_distance;

  procedure move_distance
    (lease : in out Context_Lease; distance : Guiyom.Coord) is
  begin
    move_relative_state (require_state (lease), distance, Distance_Unit);
  end move_distance;

  procedure move_lines
    (self  : in out Context;
     count : Guiyom.Coord) is
  begin
    move_relative_state (require_state (self), count, Line_Unit);
  end move_lines;

  procedure move_lines
    (lease : in out Context_Lease;
     count : Guiyom.Coord) is
  begin
    move_relative_state (require_state (lease), count, Line_Unit);
  end move_lines;

  procedure move_pages
    (self  : in out Context;
     count : Guiyom.Coord) is
  begin
    move_relative_state (require_state (self), count, Page_Unit);
  end move_pages;

  procedure move_pages
    (lease : in out Context_Lease;
     count : Guiyom.Coord) is
  begin
    move_relative_state (require_state (lease), count, Page_Unit);
  end move_pages;

  procedure commit_geometry_locked
    (state : in out Shared_State;
     viewport_extent, content_extent : Guiyom.Extent)
  is
  begin
    if state.current.viewport_extent /= viewport_extent or else
       state.current.content_extent /= content_extent
    then
      advance_revision_locked(state);
      state.current.viewport_extent := viewport_extent;
      state.current.content_extent := content_extent;
      state.current.offset := Guiyom.Extent'min
        (state.current.offset, maximum_offset(state.current));
    end if;
  end commit_geometry_locked;

  procedure set_geometry
    (self            : in out Context;
     viewport_extent : Guiyom.Coord;
     content_extent  : Guiyom.Coord)
  is
    state        : Shared_State_Access;
    new_viewport : Guiyom.Extent;
    new_content  : Guiyom.Extent;
  begin
    if viewport_extent < 0 or else content_extent < 0 then
      raise Constraint_Error with
        "Guiyom.Scroll: geometry extents must be non-negative";
    end if;

    state        := require_state (self);
    new_viewport := Guiyom.Extent(viewport_extent);
    new_content  := Guiyom.Extent(content_extent);

    state.mutex.lock;
    begin
      commit_geometry_locked (state.all, new_viewport, new_content);
    exception
      when others =>
        state.mutex.unlock;
        raise;
    end;
    state.mutex.unlock;
  end set_geometry;

  function get_viewport_extent (self : in out Context) return Guiyom.Coord is
  begin
    return Guiyom.Coord(get_snapshot (self).viewport_extent);
  end get_viewport_extent;

  function get_content_extent (self : in out Context) return Guiyom.Coord is
  begin
    return Guiyom.Coord(get_snapshot (self).content_extent);
  end get_content_extent;

  function get_max_offset (self : in out Context) return Guiyom.Coord is
  begin
    return Guiyom.Coord(maximum_offset (get_snapshot (self)));
  end get_max_offset;

  procedure attach_state
    (state : Shared_State_Access; target : Guiyom.Widget.Widget_Access)
  is
    token : Guiyom.Widget.Boundary_Lease;
    matched_slot, free_slot : Natural := 0;
  begin
    if target = null then
      raise Constraint_Error with "Guiyom.Scroll: cannot attach null Widget";
    end if;
    target.acquire (token);
    begin
      state.mutex.lock;
      begin
        if not state.observers_open then
          raise Program_Error with "Guiyom.Scroll: observer admission is closed";
        end if;
        if target.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
           target.reclaim_requested
        then
          raise Program_Error with "Guiyom.Scroll: observer must be an Alive Widget";
        end if;
        for i in state.targets'range loop
          if state.targets(i).target = target then
            matched_slot := i;
            exit;
          elsif free_slot = 0 and then state.targets(i).phase = Empty then
            free_slot := i;
          end if;
        end loop;
        if matched_slot /= 0 then
          if state.targets(matched_slot).phase /= Active then
            raise Program_Error with "Guiyom.Scroll: observer retirement is pending";
          end if;
        else
          if state.observer_count >= MAX_OBSERVERS_PER_CONTEXT or else free_slot = 0 then
            raise Constraint_Error with "Guiyom.Scroll: observer limit exceeded";
          end if;
          Guiyom.Widget.acquire_live_hold_locked
            (target, token, state.targets(free_slot).hold);
          state.targets(free_slot).target := target;
          state.targets(free_slot).phase := Active;
          state.observer_count := state.observer_count + 1;
        end if;
      exception
        when others =>
          state.mutex.unlock;
          raise;
      end;
      state.mutex.unlock;
    exception
      when primary : others =>
        declare
          saved : Ada.Exceptions.Exception_Occurrence;
        begin
          Ada.Exceptions.save_occurrence (saved, primary);
          begin
            Guiyom.Widget.release (token);
          exception
            when secondary : others =>
              begin
                Clair.Log.error ("Scroll attach cleanup: " &
                  Ada.Exceptions.Exception_Information(secondary));
              exception
                when others => null;
              end;
          end;
          Ada.Exceptions.reraise_occurrence (saved);
        end;
    end;
    -- Publication already owns the hold if this late release raises.
    Guiyom.Widget.release (token);
  end attach_state;

  procedure attach
    (self   : in out Context;
     target : Guiyom.Widget.Widget_Access) is
  begin
    attach_state (require_state (self), target);
  end attach;

  procedure attach
    (lease  : in out Context_Lease;
     target : Guiyom.Widget.Widget_Access) is
  begin
    attach_state (require_state (lease), target);
  end attach;

  procedure detach_state
    (state : Shared_State_Access; target : Guiyom.Widget.Widget_Access)
  is
    slot : Natural := 0;
    claimed : Boolean := False;
  begin
    if target = null then
      return;
    end if;
    state.mutex.lock;
    begin
      for i in state.targets'range loop
        if state.targets(i).target = target then
          slot := i;
          if state.targets(i).phase = Active then
            if state.observer_count = 0 then
              raise Program_Error with "Guiyom.Scroll: observer count underflow";
            end if;
            state.observer_count := state.observer_count - 1;
            state.targets(i).phase := Retired;
          end if;
          if state.targets(i).phase = Faulted then
            Ada.Exceptions.reraise_occurrence (state.targets(i).failure);
          elsif state.targets(i).phase = Retired and then
                state.targets(i).in_flight = 0
          then
            state.targets(i).phase := Releasing;
            claimed := True;
          end if;
          exit;
        end if;
      end loop;
    exception
      when others =>
        state.mutex.unlock;
        raise;
    end;
    state.mutex.unlock;
    if claimed then
      settle_claimed_slot (state, slot);
    end if;
  end detach_state;

  procedure detach
    (self   : in out Context;
     target : Guiyom.Widget.Widget_Access) is
  begin
    detach_state (require_state (self), target);
  end detach;

  procedure detach
    (lease  : in out Context_Lease;
     target : Guiyom.Widget.Widget_Access) is
  begin
    if lease.holder.state /= null then
      detach_state (lease.holder.state, target);
    end if;
  end detach;

  procedure close_state (state : Shared_State_Access; result : out Close_Result)
  is
    failed : Boolean := False;
    failure : Ada.Exceptions.Exception_Occurrence;
  begin
    result := Pending;
    state.mutex.lock;
    state.observers_open := False;
    for item of state.targets loop
      if item.phase = Active then
        item.phase := Retired;
      end if;
    end loop;
    state.observer_count := 0;
    state.mutex.unlock;
    for i in state.targets'range loop
      begin
        settle_slot (state, i);
      exception
        when error : others =>
          if not failed then
            Ada.Exceptions.save_occurrence (failure, error);
            failed := True;
          end if;
      end;
    end loop;
    state.mutex.lock;
    if observers_empty_locked (state) then
      result := Completed;
    end if;
    state.mutex.unlock;
    if failed then
      Ada.Exceptions.reraise_occurrence (failure);
    end if;
  end close_state;

  procedure close_observers (self : in out Context; result : out Close_Result) is
  begin
    close_state (require_state(self), result);
  end close_observers;

  procedure close_observers
    (lease : in out Context_Lease; result : out Close_Result) is
  begin
    close_state (require_state(lease), result);
  end close_observers;

  function detached_state
    (state : Shared_State_Access; target : Guiyom.Widget.Widget_Access)
    return Boolean
  is
    result : Boolean := True;
  begin
    if target = null then
      return True;
    end if;
    state.mutex.lock;
    for item of state.targets loop
      if item.target = target then
        result := False;
        exit;
      end if;
    end loop;
    state.mutex.unlock;
    return result;
  end detached_state;

  function observer_detached
    (self : in out Context; target : Guiyom.Widget.Widget_Access) return Boolean is
  begin
    return detached_state(require_state(self), target);
  end observer_detached;

  function observer_detached
    (lease : in out Context_Lease;
     target : Guiyom.Widget.Widget_Access) return Boolean is
  begin
    -- A Bar constructor may fail before its borrowed lease is acquired.
    return lease.holder.state = null or else
      detached_state(lease.holder.state, target);
  end observer_detached;

end Guiyom.Widget.Scroll;

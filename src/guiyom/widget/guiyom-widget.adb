-- ============================================================================
-- guiyom-widget.adb
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Clair.Log;
with Clair.Unicode.UTF8;
with Guiyom.Session;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Provider_Identity;

package body Guiyom.Widget is
  package Pointer_Capture renames Guiyom.Protocol.Pointer_Capture;
  use type Pointer_Capture.Claim;
  use type Pointer_Capture.Outcome;
  use type Pointer_Capture.Phase;
  use type Pointer_Capture.Epoch;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter;

  use type Ada.Real_Time.Time;

  use type Ada.Task_Identification.Task_Id;
  use type Interfaces.Unsigned_32;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Protocol.Locking.Lease_State;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Image_Resource_Factory.Factory_Access;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Session.Context_Access;
  use type System.Address;
  use type Clair.Status.Code;

  procedure free_tooltip_text is new Ada.Unchecked_Deallocation
    (Object => String, Name => Tooltip_Text_Access);

  function to_extent (value : Guiyom.Coord) return Guiyom.Extent is
  begin
    if value < 0 then
      raise Constraint_Error with "Guiyom.Widget: negative measured extent";
    end if;

    return Guiyom.Extent(value);
  end to_extent;

  function to_physical_extent
    (logical : Guiyom.Extent;
     scale   : Guiyom.Rational_Scale)
  return Guiyom.Extent is
  begin
    Guiyom.validate (scale);
    return logical;
  end to_physical_extent;

  function saturating_add
    (left  : Guiyom.Extent;
     right : Guiyom.Extent)
  return Guiyom.Extent is
  begin
    if right > Guiyom.Extent'last - left then
      return Guiyom.Extent'last;
    end if;

    return left + right;
  end saturating_add;

  function saturating_multiply
    (value : Guiyom.Extent;
     count : Natural)
  return Guiyom.Extent is
  begin
    if count = 0 or else value = 0 then
      return 0;
    elsif Guiyom.Extent(count) > Guiyom.Extent'last / value then
      return Guiyom.Extent'last;
    end if;

    return value * Guiyom.Extent(count);
  exception
    when Constraint_Error =>
      return Guiyom.Extent'last;
  end saturating_multiply;

  function maximum_or
    (axis     : Guiyom.Axis_Constraints;
     fallback : Guiyom.Extent)
  return Guiyom.Extent is
  begin
    if axis.maximum.kind = Guiyom.Finite then
      return axis.maximum.value;
    end if;

    return fallback;
  end maximum_or;

  function reduced_limit
    (maximum : Guiyom.Extent_Limit;
     amount  : Guiyom.Extent)
  return Guiyom.Extent_Limit is
  begin
    if maximum.kind = Guiyom.Unbounded then
      return Guiyom.unbounded_limit;
    elsif maximum.value <= amount then
      return Guiyom.finite_limit (0);
    end if;

    return Guiyom.finite_limit (maximum.value - amount);
  end reduced_limit;

  function loose_constraints
    (constraints      : Guiyom.Measure_Constraints;
     horizontal_inset : Guiyom.Extent := 0;
     vertical_inset   : Guiyom.Extent := 0)
  return Guiyom.Measure_Constraints is
  begin
    return
      (horizontal =>
         (minimum => 0,
          maximum => reduced_limit
            (constraints.horizontal.maximum, horizontal_inset)),
       vertical =>
         (minimum => 0,
          maximum => reduced_limit
            (constraints.vertical.maximum, vertical_inset)));
  end loose_constraints;

  package Listener_Snapshot_Vectors is new Ada.Containers.Vectors
    (index_type   => Positive,
     element_type => Listener_Entry);

  procedure free_widget is new Ada.Unchecked_Deallocation
    (Object => Object'class, Name => Widget_Access);

  procedure acquire_lock_target (target : Widget_Access);

  procedure release_lock_target (target : Widget_Access);

  procedure free_reclaimed_widget (widget : in out Widget_Access);

  function generations_equal
    (left  : Guiyom.Boundary_Lifetime.Generation;
     right : Guiyom.Boundary_Lifetime.Generation)
  return Boolean is (Guiyom.Boundary_Lifetime."=" (left, right));

  procedure acquire_local_reclaim_hold
    (widget     : Widget_Access;
     generation : out Guiyom.Boundary_Lifetime.Generation);

  procedure abandon_local_reclaim_hold
    (widget     : Widget_Access;
     generation : Guiyom.Boundary_Lifetime.Generation;
     consumed   : access Boolean := null);

  procedure complete_reclaim_from_hold
    (target     : Widget_Access;
     generation : Guiyom.Boundary_Lifetime.Generation);

  procedure reclaim_or_defer (widget : in out Widget_Access);

  function make_listener_id
    (slot       : Positive;
     generation : Interfaces.Unsigned_32) return Listener_Id is
  begin
    -- Listener_Id is a generational slot handle.  The slot selects the
    -- listener table entry, while generation prevents stale IDs from removing
    -- or validating a later listener that reused the same slot.
    return Listener_Id
      (Interfaces.Shift_Left (Interfaces.Unsigned_64(generation), 32) or
       Interfaces.Unsigned_64(slot));
  end make_listener_id;

  function listener_slot (id : Listener_Id) return Natural is
  begin
    return Natural(Interfaces.Unsigned_64(id) and 16#FFFF_FFFF#);
  end listener_slot;

  function listener_generation (id : Listener_Id)
  return Interfaces.Unsigned_32 is
  begin
    return Interfaces.Unsigned_32
      (Interfaces.Shift_Right (Interfaces.Unsigned_64(id), 32));
  end listener_generation;

  procedure request_local_retire
    (widget     : Widget_Access;
     generation : Guiyom.Boundary_Lifetime.Generation) is
  begin
    Guiyom.Boundary_Lifetime.request_retire
      (control    => widget.boundary_lifetime,
       target     => widget.all'address,
       generation => generation);
  end request_local_retire;

  function require_gc_context (widget : Widget_Access)
  return Guiyom.Session.Context_Access
  is
    ctx : Guiyom.Session.Context_Access;
  begin
    if widget = null or else widget.gc_owner = System.NULL_ADDRESS then
      raise Program_Error with
        "Guiyom.Widget: widget GC owner is not set";
    end if;

    ctx := Guiyom.Session.Widget_Bridge.to_context (widget.gc_owner);
    if ctx = null then
      raise Program_Error with
        "Guiyom.Widget: invalid widget GC owner";
    end if;

    return ctx;
  end require_gc_context;

  procedure finish_or_abandon_reclaim_hold
    (widget     : Widget_Access;
     generation : Guiyom.Boundary_Lifetime.Generation)
  is
    completed : Boolean := False;
    owned     : Widget_Access := widget;
  begin
    widget.boundary_publication_mutex.lock;
    begin
      Guiyom.Boundary_Lifetime.try_complete_reclaim
        (control    => widget.boundary_lifetime,
         target     => widget.all'address,
         generation => generation,
         completed  => completed);
    exception
      when others =>
        widget.boundary_publication_mutex.unlock;
        raise;
    end;
    widget.boundary_publication_mutex.unlock;

    if completed then
      free_reclaimed_widget (owned);
    else
      abandon_local_reclaim_hold (widget, generation);
    end if;
  end finish_or_abandon_reclaim_hold;

  function retain_live_locked
    (widget : not null Widget_Access;
     boundary : Boundary_Lease;
     allow_destroying_parent : Boolean := False) return Boolean
  is
    target : constant Widget_Access :=
      (if widget.is_lock_boundary or else widget.cached_lock_target = null
       then widget else widget.cached_lock_target);
  begin
    if boundary.state /= Guiyom.Protocol.Locking.Active or else
       generations_equal (boundary.generation, Guiyom.Boundary_Lifetime.NULL_GENERATION) or else
       boundary.target /= target or else target.lock_count = 0 or else
       target.lock_owner /= Ada.Task_Identification.Current_Task or else
       (target /= widget and then not generations_equal
          (boundary.generation, widget.cached_lock_generation))
    then
      raise Program_Error with "Widget: retain requires exact current LCBS authority";
    end if;
    if (widget.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive
        or else (allow_destroying_parent and then
                 widget.lifecycle_state =
                   Guiyom.Protocol.Widget_Lifecycle.Destroying))
      and then not widget.reclaim_requested
    then
      widget.active_refs := widget.active_refs + 1;
      return True;
    end if;
    return False;
  end retain_live_locked;

  function retain_live (widget : Widget_Access) return Boolean
  is
    token    : Lock_Token;
    retained : Boolean := False;
  begin
    if widget = null then
      return False;
    end if;

    widget.acquire (token);
    begin
      retained := retain_live_locked (widget, token);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    return retained;
  end retain_live;

  procedure acquire_live_hold_locked
    (widget : not null Widget_Access;
     boundary : Boundary_Lease;
     hold : in out Live_Hold) is
  begin
    if hold.widget /= null then
      raise Program_Error with "Widget: live hold is already owned";
    end if;
    if not retain_live_locked (widget, boundary) then
      raise Program_Error with "Widget: live hold requires Alive storage";
    end if;
    -- Scalar publication immediately follows the increment. This limited
    -- receipt is never copied back after a potentially failing lease release.
    hold.widget := widget;
  end acquire_live_hold_locked;

  procedure release_live_hold (hold : in out Live_Hold)
  is
    widget          : constant Widget_Access := hold.widget;
    token           : Lock_Token;
    generation      : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    hold_owned      : Boolean := False;
    should_reclaim  : Boolean := False;
    should_enqueue  : Boolean := False;
    enqueued : aliased Boolean := False;

    procedure report_secondary (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      Clair.Log.error ("Widget live-hold cleanup: " &
        Ada.Exceptions.Exception_Information(error));
    exception
      when others => null;
    end report_secondary;

    procedure abandon_owned_hold is
    begin
      if hold_owned then
        -- The valid hold is consumed before its optional reclaim callback.
        hold_owned := False;
        abandon_local_reclaim_hold (widget, generation);
      end if;
    end abandon_owned_hold;
  begin
    if widget = null then
      return;
    end if;

    widget.acquire (token);
    begin
      if widget.active_refs = 0 then
        raise Program_Error with "release_live without matching retain_live";
      end if;

      -- Reserve the next storage owner before consuming the final live hold.
      should_reclaim     :=
        widget.active_refs = 1 and then
        widget.reclaim_requested and then
        widget.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Destroyed;

      if should_reclaim then
        if widget.gc_owner = System.NULL_ADDRESS then
          acquire_local_reclaim_hold (widget, generation);
          hold_owned := True;
          request_local_retire (widget, generation);
        elsif not widget.reclaim_queued then
          acquire_local_reclaim_hold (widget, generation);
          hold_owned            := True;
          widget.reclaim_queued := True;
          should_enqueue        := True;

          begin
            Guiyom.Session.Widget_Bridge.enqueue_widget_reclaim
              (require_gc_context (widget).all, widget, enqueued'access);
            hold_owned := False;
          exception
            when others =>
              if enqueued then
                hold_owned := False;
              else
                widget.reclaim_queued := False;
              end if;
              raise;
          end;
        end if;
      end if;
      widget.active_refs := widget.active_refs - 1;
      hold.widget := null;
    exception
      when primary : others =>
        declare
          saved : Ada.Exceptions.Exception_Occurrence;
        begin
          Ada.Exceptions.save_occurrence (saved, primary);
          begin
            release (token);
          exception
            when secondary : others => report_secondary (secondary);
          end;
          begin
            abandon_owned_hold;
          exception
            when secondary : others => report_secondary (secondary);
          end;
          Ada.Exceptions.reraise_occurrence (saved);
        end;
    end;
    begin
      release (token);
    exception
      when primary : others =>
        declare
          saved : Ada.Exceptions.Exception_Occurrence;
        begin
          Ada.Exceptions.save_occurrence (saved, primary);
          begin
            abandon_owned_hold;
          exception
            when secondary : others => report_secondary (secondary);
          end;
          Ada.Exceptions.reraise_occurrence (saved);
        end;
    end;

    if hold_owned and then not should_enqueue then
      hold_owned := False;
      finish_or_abandon_reclaim_hold (widget, generation);
    end if;
  end release_live_hold;

  procedure release_live (widget : Widget_Access)
  is
    hold : Live_Hold := (widget => widget);
  begin
    release_live_hold (hold);
  end release_live;

  procedure reclaim_storage_from_session_gc
    (widget : Widget_Access; consumed : not null access Boolean)
  is
    generation  : Guiyom.Boundary_Lifetime.Generation;
    reclaimable : Boolean := False;
    completed   : Boolean := False;
    ctx         : Guiyom.Session.Context_Access;
    owned       : Widget_Access := widget;
  begin
    if widget = null or else consumed.all then
      raise Program_Error with "Widget GC requires an unconsumed current hold";
    end if;

    generation := Guiyom.Boundary_Lifetime.current_generation
      (widget.boundary_lifetime, widget.all'address);

    acquire_lock_target (widget);
    begin
      reclaimable :=
        widget.reclaim_requested and then
        widget.active_refs = 0 and then
        widget.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Destroyed;
      if reclaimable then
        request_local_retire (widget, generation);
      end if;
    exception
      when others =>
        release_lock_target (widget);
        raise;
    end;
    release_lock_target (widget);

    if reclaimable then
      widget.boundary_publication_mutex.lock;
      begin
        Guiyom.Boundary_Lifetime.try_complete_reclaim
          (control    => widget.boundary_lifetime,
           target     => widget.all'address,
           generation => generation,
           completed  => completed);
        if completed then
          -- No exceptional access-formal copy-back is needed by the owner.
          consumed.all := True;
          widget.reclaim_queued := False;
        end if;
      exception
        when others =>
          widget.boundary_publication_mutex.unlock;
          raise;
      end;
      widget.boundary_publication_mutex.unlock;
    end if;

    if completed then
      free_reclaimed_widget (owned);
      return;
    end if;

    ctx := Guiyom.Session.Widget_Bridge.to_context (widget.gc_owner);
    if ctx = null then
      widget.reclaim_queued := False;
      begin
        abandon_local_reclaim_hold (widget, generation, consumed);
      exception
        when others =>
          if not consumed.all then
            widget.reclaim_queued := True;
          end if;
          raise;
      end;
      return;
    end if;

    -- The same hold moves back to pending. An exception before append leaves
    -- it in the current Session slot; an accepted append consumes that slot
    -- even when wakeup or diagnostics subsequently fail. Neither path abandons
    -- or manufactures another hold.
    Guiyom.Session.Widget_Bridge.enqueue_widget_reclaim
      (ctx.all, widget, consumed);
  end reclaim_storage_from_session_gc;

  procedure reclaim_or_defer (widget : in out Widget_Access)
  is
    ptr            : constant Widget_Access := widget;
    token          : Lock_Token;
    generation     : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    hold_owned     : Boolean := False;
    should_retire  : Boolean := False;
    should_enqueue : Boolean := False;
    enqueued       : aliased Boolean := False;

    procedure report_secondary (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      Clair.Log.error ("Widget reclaim cleanup: " &
        Ada.Exceptions.Exception_Information (error));
    exception
      when others => null;
    end report_secondary;

    procedure abandon_owned_hold is
    begin
      if hold_owned then
        hold_owned := False;
        -- Legacy destroy access values have no exceptional consumption
        -- receipt. Do not retry or dereference such a value after failure.
        widget := null;
        abandon_local_reclaim_hold (ptr, generation);
      end if;
    end abandon_owned_hold;
  begin
    if ptr = null then
      return;
    end if;

    ptr.acquire (token);
    begin
      ptr.reclaim_requested := True;

      should_retire :=
        ptr.active_refs = 0 and then
        ptr.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Destroyed;

      if ptr.gc_owner /= System.NULL_ADDRESS then
        if not ptr.reclaim_queued then
          acquire_local_reclaim_hold (ptr, generation);
          hold_owned         := True;
          ptr.reclaim_queued := True;
          should_enqueue     := True;

          begin
            Guiyom.Session.Widget_Bridge.enqueue_widget_reclaim
              (require_gc_context (ptr).all, ptr, enqueued'access);
            hold_owned := False;
          exception
            when others =>
              if enqueued then
                hold_owned := False;
              else
                ptr.reclaim_queued := False;
              end if;
              raise;
          end;
        end if;
      elsif should_retire then
        acquire_local_reclaim_hold (ptr, generation);
        hold_owned := True;
        request_local_retire (ptr, generation);
      end if;
    exception
      when others =>
        begin
          release (token);
        exception
          when secondary : others => report_secondary (secondary);
        end;
        begin
          abandon_owned_hold;
        exception
          when secondary : others => report_secondary (secondary);
        end;
        raise;
    end;
    begin
      release (token);
    exception
      when others =>
        begin
          abandon_owned_hold;
        exception
          when secondary : others => report_secondary (secondary);
        end;
        raise;
    end;

    widget := null;

    if hold_owned and then not should_enqueue then
      hold_owned := False;
      finish_or_abandon_reclaim_hold (ptr, generation);
    end if;
  end reclaim_or_defer;

  function next_generation (generation : Interfaces.Unsigned_32)
  return Interfaces.Unsigned_32
  is
    result : Interfaces.Unsigned_32 := generation + 1;
  begin
    if result = 0 then
      result := 1;
    end if;

    return result;
  end next_generation;

  function is_listener_active
    (self  : in out Object'class;
     event : Guiyom.Events.Event_Type;
     id    : Listener_Id) return Boolean
  is
    slot       : constant Natural := listener_slot (id);
    generation : constant Interfaces.Unsigned_32 :=
                   listener_generation (id);
    token : Lock_Token;
  begin
    if id = NULL_LISTENER_ID or else slot = 0 then
      return False;
    end if;

    self.acquire (token);
    declare
      list : Listener_List renames self.listeners(event);
      res  : Boolean := False;
    begin
      if not list.slots.is_empty and then
         slot >= Natural(list.slots.first_index) and then
         slot <= Natural(list.slots.last_index)
      then
        declare
          item : constant Listener_Entry :=
            list.slots.element (Positive(slot));
        begin
          res :=
            item.active and then
            not item.in_free_list and then
            item.generation = generation;
        end;
      end if;

      release (token);
      return res;
    exception
      when others =>
        release (token);
        raise;
    end;
  end is_listener_active;

  function retain_parent_snapshot
    (self : in out Object'class;
     allow_destroying_parent : Boolean := False) return Widget_Access;

  procedure clear_detached_child_references_locked
    (self                : in out Object'class;
     child               : Widget_Access;
     captured_to_release : out Widget_Access);

  function begin_destroy (self : in out Object) return Boolean;

  procedure commit_destroy (self : in out Object);

  procedure ensure_pointer_authority_locked (self : in out Object'class);
  procedure settle_context_cleanup
    (self : in out Object'class; context : in out Pointer_Context)
  is
    cleanup : constant Input_Retirement_Cleanup := context.cleanup;
  begin
    context.cleanup := NO_INPUT_CLEANUP;
    if cleanup /= NO_INPUT_CLEANUP then
      self.settle_input_cleanup (cleanup);
    end if;
  end settle_context_cleanup;

  procedure settle_pending_input_cleanup (self : in out Object'class) is
    token : Lock_Token;
    context : Pointer_Context;
  begin
    self.acquire (token);
    context.cleanup := self.retired_pointer_context.cleanup;
    self.retired_pointer_context.cleanup := NO_INPUT_CLEANUP;
    release (token);
    settle_context_cleanup (self, context);
  end settle_pending_input_cleanup;

  procedure clear_destroy_transient_state_locked
    (self                : in out Object;
     captured_to_release : out Widget_Access;
     tooltip_to_release  : out Tooltip_Text_Access);

  procedure detach_from_parent_for_destroy (self : in out Object);

  function destroy_children (self : in out Object) return Boolean;

  function complete_pending_object_reclaim (self : in out Object)
  return Boolean;

  function has_pending_object_reclaim (self : in out Object) return Boolean;

  function is_logically_destroyed (self : in out Object) return Boolean;

  procedure acquire_lock_target (target : Widget_Access)
  is
    me : constant Ada.Task_Identification.Task_Id
       := Ada.Task_Identification.Current_Task;
  begin
    if target = null then
      raise Program_Error with
        "Guiyom.Widget: cannot acquire a null lock target";
    end if;

    if target.lock_owner = me then
      target.lock_count := target.lock_count + 1;
    else
      target.sync_mutex.lock;
      target.lock_owner := me;
      target.lock_count := 1;
    end if;
  end acquire_lock_target;

  procedure release_lock_target (target : Widget_Access)
  is
    me : constant Ada.Task_Identification.Task_Id
       := Ada.Task_Identification.Current_Task;
  begin
    if target = null then
      raise Program_Error with
        "Guiyom.Widget: release without acquired lock target";
    end if;

    if target.lock_owner /= me or else target.lock_count = 0 then
      raise Program_Error with
        "Guiyom.Widget: lock release by non-owner task";
    end if;

    target.lock_count := target.lock_count - 1;
    if target.lock_count = 0 then
      target.lock_owner := Ada.Task_Identification.Null_Task_Id;
      target.sync_mutex.unlock;
    end if;
  end release_lock_target;

  procedure free_reclaimed_widget (widget : in out Widget_Access) is
  begin
    if widget = null then
      return;
    end if;

    widget.all.on_storage_reclaim_for_test;
    free_widget (widget);
  end free_reclaimed_widget;

  procedure complete_reclaim_from_hold
    (target     : Widget_Access;
     generation : Guiyom.Boundary_Lifetime.Generation)
  is
    completed : Boolean := False;
    owned     : Widget_Access := target;
  begin
    if target = null then
      raise Program_Error with
        "Guiyom.Widget: null reclaim-hold target";
    end if;

    target.boundary_publication_mutex.lock;
    begin
      Guiyom.Boundary_Lifetime.try_complete_reclaim
        (control    => target.boundary_lifetime,
         target     => target.all'address,
         generation => generation,
         completed  => completed);
    exception
      when others =>
        target.boundary_publication_mutex.unlock;
        raise;
    end;
    target.boundary_publication_mutex.unlock;

    if not completed then
      raise Program_Error with
        "Guiyom.Widget: quiescent reclaim hold did not complete";
    end if;

    free_reclaimed_widget (owned);
  end complete_reclaim_from_hold;

  procedure release_published_target
    (target     : Widget_Access;
     generation : Guiyom.Boundary_Lifetime.Generation)
  is
    reclaim_hold_acquired : Boolean := False;
  begin
    if target = null then
      return;
    end if;

    Guiyom.Boundary_Lifetime.release_publication
      (control       => target.boundary_lifetime,
       target        => target.all'address,
       generation    => generation,
       reclaim_ready => reclaim_hold_acquired);

    if reclaim_hold_acquired then
      complete_reclaim_from_hold (target, generation);
    end if;
  end release_published_target;

  procedure publish_lock_target
    (self             : in out Object;
     target           : Widget_Access;
     generation       : Guiyom.Boundary_Lifetime.Generation;
     invalidate_cache : Boolean := True)
  is
    new_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    old_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    old_target : Widget_Access := null;
    acquired   : Boolean := False;
    changed    : Boolean := False;
  begin
    if target /= null then
      Guiyom.Boundary_Lifetime.try_acquire_publication
        (control    => target.boundary_lifetime,
         target     => target.all'address,
         generation => new_generation,
         acquired   => acquired);

      if not acquired or else
         (not generations_equal
            (generation, Guiyom.Boundary_Lifetime.NULL_GENERATION) and then
          not generations_equal (generation, new_generation))
      then
        if acquired then
          release_published_target (target, new_generation);
        end if;

        raise Program_Error with
          "Guiyom.Widget: cannot publish a retiring boundary target";
      end if;
    end if;

    self.boundary_publication_mutex.lock;
    begin
      old_target     := self.cached_lock_target;
      old_generation := self.cached_lock_generation;

      changed := old_target /= target or else
        not generations_equal (old_generation, new_generation);

      if changed then
        if invalidate_cache then
          Object'class(self).invalidate_theme_cache_locked;
        end if;

        self.cached_lock_target     := target;
        self.cached_lock_generation := new_generation;
      end if;
    exception
      when others =>
        self.boundary_publication_mutex.unlock;
        if acquired then
          release_published_target (target, new_generation);
        end if;
        raise;
    end;
    self.boundary_publication_mutex.unlock;

    if not changed then
      if acquired then
        release_published_target (target, new_generation);
      end if;
      return;
    end if;

    release_published_target (old_target, old_generation);
  end publish_lock_target;

  procedure clear_lock_target_publication
    (self             : in out Object;
     invalidate_cache : Boolean := True) is
  begin
    publish_lock_target
      (self,
       target           => null,
       generation       => Guiyom.Boundary_Lifetime.NULL_GENERATION,
       invalidate_cache => invalidate_cache);
  end clear_lock_target_publication;

  procedure acquire_local_reclaim_hold
    (widget     : Widget_Access;
     generation : out Guiyom.Boundary_Lifetime.Generation) is
  begin
    if widget = null then
      raise Program_Error with
        "Guiyom.Widget: null local reclaim target";
    end if;

    widget.boundary_publication_mutex.lock;
    begin
      Guiyom.Boundary_Lifetime.acquire_reclaim_hold
        (control    => widget.boundary_lifetime,
         target     => widget.all'address,
         generation => generation);
    exception
      when others =>
        widget.boundary_publication_mutex.unlock;
        raise;
    end;
    widget.boundary_publication_mutex.unlock;
  end acquire_local_reclaim_hold;

  procedure abandon_local_reclaim_hold
    (widget     : Widget_Access;
     generation : Guiyom.Boundary_Lifetime.Generation;
     consumed   : access Boolean := null)
  is
    reclaim_hold_acquired : Boolean := False;
  begin
    Guiyom.Boundary_Lifetime.abandon_reclaim_hold
      (control       => widget.boundary_lifetime,
       target        => widget.all'address,
       generation    => generation,
       reclaim_ready => reclaim_hold_acquired);
    if consumed /= null then
      consumed.all := True;
    end if;

    if reclaim_hold_acquired then
      complete_reclaim_from_hold (widget, generation);
    end if;
  end abandon_local_reclaim_hold;

  procedure validate_stable_boundary_lease (lease : Boundary_Lease) is
  begin
    case lease.state is
      when Guiyom.Protocol.Locking.Inactive =>
        if lease.target /= null or else
           not generations_equal
             (lease.generation,
              Guiyom.Boundary_Lifetime.NULL_GENERATION)
        then
          raise Program_Error with
            "Guiyom.Widget: inactive boundary lease owns lifetime state";
        end if;

      when Guiyom.Protocol.Locking.Active =>
        if lease.target = null or else
           generations_equal
             (lease.generation,
              Guiyom.Boundary_Lifetime.NULL_GENERATION)
        then
          raise Program_Error with
            "Guiyom.Widget: active boundary lease has no pinned target";
        end if;

      when Guiyom.Protocol.Locking.Acquiring |
           Guiyom.Protocol.Locking.Releasing =>
        raise Program_Error with
          "Guiyom.Widget: transitional boundary lease escaped";
    end case;
  end validate_stable_boundary_lease;

  procedure try_pin_published_boundary
    (self            : in out Object'class;
     lease           : in out Boundary_Lease;
     pinned          : out Boolean;
     expected_target : Widget_Access := null)
  is
    expected_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    actual_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    target : Widget_Access := null;
  begin
    pinned := False;
    self.boundary_publication_mutex.lock;
    begin
      if self.is_lock_boundary or else self.cached_lock_target = null then
        target := self'unchecked_access;
      else
        target              := self.cached_lock_target;
        expected_generation := self.cached_lock_generation;
      end if;

      if expected_target = null or else target = expected_target then
        Guiyom.Boundary_Lifetime.try_pin
          (control             => target.boundary_lifetime,
           target              => target.all'address,
           expected_generation => expected_generation,
           actual_generation   => actual_generation,
           pinned              => pinned);
      end if;
    exception
      when others =>
        self.boundary_publication_mutex.unlock;
        raise;
    end;
    self.boundary_publication_mutex.unlock;

    if pinned then
      lease.target     := target;
      lease.generation := actual_generation;
    end if;
  end try_pin_published_boundary;

  procedure pin_published_boundary
    (self  : in out Object'class;
     lease : in out Boundary_Lease)
  is
    pinned : Boolean;
  begin
    try_pin_published_boundary (self, lease, pinned);
    if not pinned then
      raise Program_Error with
        "Guiyom.Widget: boundary target is retiring or stale";
    end if;
  end pin_published_boundary;

  function boundary_acquire_can_commit
    (self  : in out Object'class;
     lease : Boundary_Lease) return Boolean
  is
    observed_target : Widget_Access := null;
    observed_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    matches : Boolean := False;
  begin
    self.boundary_publication_mutex.lock;
    begin
      if self.is_lock_boundary or else self.cached_lock_target = null then
        observed_target     := self'unchecked_access;
        observed_generation := Guiyom.Boundary_Lifetime.current_generation
          (self.boundary_lifetime, self'address);
      else
        observed_target     := self.cached_lock_target;
        observed_generation := self.cached_lock_generation;
      end if;

      matches :=
        observed_target = lease.target and then
        generations_equal (observed_generation, lease.generation);

      if matches then
        matches := Guiyom.Boundary_Lifetime.is_live_pin
          (control    => lease.target.boundary_lifetime,
           target     => lease.target.all'address,
           generation => lease.generation);
      end if;
    exception
      when others =>
        self.boundary_publication_mutex.unlock;
        raise;
    end;
    self.boundary_publication_mutex.unlock;

    return matches;
  end boundary_acquire_can_commit;

  procedure unpin_boundary_lease (lease : in out Boundary_Lease)
  is
    target : constant Widget_Access := lease.target;
    generation : constant Guiyom.Boundary_Lifetime.Generation :=
      lease.generation;
    reclaim_hold_acquired : Boolean := False;
  begin
    if lease.state /= Guiyom.Protocol.Locking.Acquiring and then
       lease.state /= Guiyom.Protocol.Locking.Releasing
    then
      raise Program_Error with
        "Guiyom.Widget: boundary unpin outside terminal transition";
    end if;
    if target = null or else generations_equal
      (generation,
       Guiyom.Boundary_Lifetime.NULL_GENERATION)
    then
      raise Program_Error with
        "Guiyom.Widget: boundary lease has no lifetime pin";
    end if;

    Guiyom.Boundary_Lifetime.unpin
      (control       => target.boundary_lifetime,
       target        => target.all'address,
       generation    => generation,
       reclaim_ready => reclaim_hold_acquired);

    lease.target     := null;
    lease.generation := Guiyom.Boundary_Lifetime.NULL_GENERATION;
    -- Pin consumption ends this lease before potentially fallible physical
    -- reclamation. A late reclaim failure must not revive release authority.
    if lease.state = Guiyom.Protocol.Locking.Acquiring then
      Guiyom.Protocol.Locking.abort_acquire_locked (lease.state);
    else
      Guiyom.Protocol.Locking.commit_release_locked
        (lease.state, target_released => True);
    end if;
    validate_stable_boundary_lease (lease);

    if reclaim_hold_acquired then
      complete_reclaim_from_hold (target, generation);
    end if;
  end unpin_boundary_lease;

  procedure begin_boundary_acquire
    (self  : in out Object'class;
     lease : in out Boundary_Lease) is
  begin
    validate_stable_boundary_lease (lease);
    Guiyom.Protocol.Locking.begin_acquire_locked (lease.state);

    begin
      pin_published_boundary (self, lease);
    exception
      when others =>
        lease.target     := null;
        lease.generation := Guiyom.Boundary_Lifetime.NULL_GENERATION;
        Guiyom.Protocol.Locking.abort_acquire_locked (lease.state);
        validate_stable_boundary_lease (lease);
        raise;
    end;
  end begin_boundary_acquire;

  procedure abort_boundary_acquire (lease : in out Boundary_Lease) is
  begin
    if lease.state /= Guiyom.Protocol.Locking.Acquiring then
      raise Program_Error with
        "Guiyom.Widget: acquire abort outside transition";
    end if;

    if lease.target /= null then
      unpin_boundary_lease (lease);
    else
      Guiyom.Protocol.Locking.abort_acquire_locked (lease.state);
      validate_stable_boundary_lease (lease);
    end if;
  end abort_boundary_acquire;

  procedure try_complete_boundary_acquire
    (self           : in out Object'class;
     lease          : in out Boundary_Lease;
     committed      : out Boolean;
     commit_allowed : Boolean := True)
  is
    target_locked : Boolean := False;
  begin
    committed := False;

    if lease.state /= Guiyom.Protocol.Locking.Acquiring or else
       lease.target = null
    then
      raise Program_Error with
        "Guiyom.Widget: incomplete boundary acquire";
    end if;

    begin
      acquire_lock_target (lease.target);
      target_locked := True;

      if not boundary_acquire_can_commit (self, lease) then
        release_lock_target (lease.target);
        target_locked := False;
        abort_boundary_acquire (lease);
        return;
      end if;

      if not commit_allowed then
        raise Program_Error with
          "Guiyom.Widget.Tester: injected acquire commit failure";
      end if;

      Guiyom.Protocol.Locking.commit_acquire_locked
        (lease.state, target_acquired => True);
      committed := True;
    exception
      when others =>
        if target_locked then
          release_lock_target (lease.target);
        end if;

        -- A stale acquisition may already have consumed its pin and become
        -- Inactive before its final reclaim callback reported a late failure.
        if lease.state = Guiyom.Protocol.Locking.Acquiring then
          abort_boundary_acquire (lease);
        end if;
        raise;
    end;

    validate_stable_boundary_lease (lease);
  end try_complete_boundary_acquire;

  procedure capture_theme_locked
    (self       : in out Object;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision)
  is
    pragma unreferenced (self);
  begin
    definition := Guiyom.Theme.default_definition;
    revision   := Guiyom.Theme.INITIAL_REVISION;
  end capture_theme_locked;

  procedure capture_scales_locked
    (self   : in out Object;
     scales : out Guiyom.Scale_Set)
  is
    pragma unreferenced (self);
  begin
    scales := Guiyom.DEFAULT_SCALE;
  end capture_scales_locked;

  procedure update_lock_target
    (self       : in out Object;
     target     : Widget_Access;
     generation : Guiyom.Boundary_Lifetime.Generation) is
  begin
    if self.is_lock_boundary and then
       target = self'unchecked_access
    then
      clear_lock_target_publication (self, invalidate_cache => False);
      Object'class(self).invalidate_theme_cache_locked;
    else
      publish_lock_target (self, target, generation);
    end if;

    for child of self.children loop
      if not child.is_lock_boundary then
        child.update_lock_target (target, generation);
      end if;
    end loop;
  end update_lock_target;

  procedure try_acquire_on_boundary
    (self     : in out Object'class;
     expected : not null Widget_Access;
     lease    : in out Boundary_Lease;
     acquired : out Boolean)
  is
    pinned : Boolean := False;
  begin
    acquired := False;
    validate_stable_boundary_lease (lease);
    Guiyom.Protocol.Locking.begin_acquire_locked (lease.state);
    begin
      try_pin_published_boundary
        (self, lease, pinned, expected_target => expected);
    exception
      when others =>
        Guiyom.Protocol.Locking.abort_acquire_locked (lease.state);
        raise;
    end;
    if not pinned then
      Guiyom.Protocol.Locking.abort_acquire_locked (lease.state);
      return;
    end if;
    try_complete_boundary_acquire (self, lease, acquired);
  end try_acquire_on_boundary;

  procedure acquire
    (self  : in out Object'class;
     lease : in out Boundary_Lease)
  is
    committed : Boolean := False;
  begin
    loop
      begin_boundary_acquire (self, lease);
      try_complete_boundary_acquire (self, lease, committed);
      exit when committed;
    end loop;
  end acquire;

  procedure try_acquire
    (self     : in out Object'class;
     lease    : in out Boundary_Lease;
     acquired : out Boolean)
  is
    committed : Boolean := False;
    pinned    : Boolean := False;
  begin
    acquired := False;

    loop
      validate_stable_boundary_lease (lease);
      Guiyom.Protocol.Locking.begin_acquire_locked (lease.state);

      begin
        try_pin_published_boundary (self, lease, pinned);
      exception
        when others =>
          Guiyom.Protocol.Locking.abort_acquire_locked (lease.state);
          validate_stable_boundary_lease (lease);
          raise;
      end;

      if not pinned then
        Guiyom.Protocol.Locking.abort_acquire_locked (lease.state);
        validate_stable_boundary_lease (lease);
        return;
      end if;

      try_complete_boundary_acquire (self, lease, committed);
      if committed then
        if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
          Guiyom.Widget.release (lease);
          return;
        end if;

        acquired := True;
        return;
      end if;
    end loop;
  end try_acquire;

  procedure release (lease : in out Boundary_Lease)
  is
    target : Widget_Access;
  begin
    validate_stable_boundary_lease (lease);
    Guiyom.Protocol.Locking.begin_release_locked (lease.state);
    target := lease.target;

    begin
      Guiyom.Boundary_Lifetime.validate_pin
        (control    => target.boundary_lifetime,
         target     => target.all'address,
         generation => lease.generation);

      release_lock_target (target);
    exception
      when others =>
        Guiyom.Protocol.Locking.abort_release_locked (lease.state);
        validate_stable_boundary_lease (lease);
        raise;
    end;

    -- The target lock is released first.  The matching lifetime pin remains
    -- owned until unpin_boundary_lease completes, so target storage cannot be
    -- reclaimed in the unlock-to-unpin interval.
    unpin_boundary_lease (lease);
  end release;

  procedure initialize_lock_boundary (self : in out Object)
  is
    generation : Guiyom.Boundary_Lifetime.Generation;
  begin
    Guiyom.Protocol.Locking.begin_boundary_initialization_locked
      (already_initialized => self.is_lock_boundary);

    generation := Guiyom.Boundary_Lifetime.current_generation
      (self.boundary_lifetime, self'address);
    self.is_lock_boundary := True;
    self.update_lock_target (self'unchecked_access, generation);

    Guiyom.Protocol.Locking.commit_boundary_initialization_locked
      (is_boundary => self.is_lock_boundary);
  end initialize_lock_boundary;

  procedure bind_text_layout_factory
    (self    : in out Object'class;
     factory : Guiyom.Text_Layout_Factory.Factory_Access)
  is
    previous         : Guiyom.Text_Layout_Factory.Factory_Access;
    changed_children : Widget_Vectors.Vector;
    token            : Lock_Token;
    rollback_failed  : Boolean := False;
    self_changed     : Boolean := False;
  begin
    -- Idempotent structural adoption must not dispatch factory callbacks.
    -- The no-op linearizes at the locked read. Equality after release needs
    -- the caller's uninterrupted outer authority, not this returned snapshot.
    -- Changed bindings still validate outside this acquired frame, then
    -- recheck under authority before the existing transition.
    self.acquire (token);
    previous := self.text_layout_factory;
    release (token);
    if previous = factory then
      return;
    end if;

    if factory /= null and then
       Guiyom.Provider_Identity.is_null
         (Guiyom.Text_Layout_Factory.get_provider_identity
            (factory.all))
    then
      raise Program_Error with
        "Guiyom.Widget: text layout factory has a null provider identity";
    end if;

    self.acquire (token);
    begin
      previous := self.text_layout_factory;
      if previous = factory then
        release (token);
        return;
      end if;

      advance_layout_revision_locked (self);
      self.on_text_layout_factory_changed (previous, factory);
      self.text_layout_factory := factory;
      self_changed                   := True;

      for child of self.children loop
        if child /= null then
          changed_children.append (child);
          child.bind_text_layout_factory (factory);
        end if;
      end loop;
    exception
      when others =>
        if not changed_children.is_empty then
          for i in reverse changed_children.first_index ..
            changed_children.last_index
          loop
            begin
              bind_text_layout_factory
                (changed_children.element (i).all, previous);
            exception
              when others =>
                rollback_failed := True;
            end;
          end loop;
        end if;

        if self_changed then
          begin
            advance_layout_revision_locked (self);
            self.on_text_layout_factory_changed (factory, previous);
            self.text_layout_factory := previous;
          exception
            when others =>
              rollback_failed := True;
          end;
        end if;

        release (token);
        if rollback_failed then
          raise Program_Error with
            "Guiyom.Widget: text layout factory rollback failed";
        end if;
        raise;
    end;
    release (token);
  end bind_text_layout_factory;

  function get_text_layout_factory (self : in out Object'class)
  return Guiyom.Text_Layout_Factory.Factory_Access
  is
    result : Guiyom.Text_Layout_Factory.Factory_Access;
    token  : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.text_layout_factory;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end get_text_layout_factory;

  procedure bind_image_resource_factory_state
    (self    : in out Object'class;
     factory : Guiyom.Image_Resource_Factory.Factory_Access)
  is
    previous         : Guiyom.Image_Resource_Factory.Factory_Access;
    changed_children : Widget_Vectors.Vector;
    token            : Lock_Token;
    rollback_failed  : Boolean := False;
    self_changed     : Boolean := False;
  begin
    -- Idempotent structural adoption must not dispatch factory callbacks.
    -- The no-op linearizes at the locked read. Equality after release needs
    -- the caller's uninterrupted outer authority, not this returned snapshot.
    -- Changed bindings still validate outside this acquired frame, then
    -- recheck under authority before the existing transition.
    self.acquire (token);
    previous := self.image_resource_factory;
    release (token);
    if previous = factory then
      return;
    end if;

    if factory /= null and then
       (Guiyom.Provider_Identity.is_null
          (factory.get_provider_identity) or else
        Guiyom.Provider_Identity.is_null (factory.get_resource_family))
    then
      raise Program_Error with
        "Guiyom.Widget: image factory has incomplete resource identity";
    end if;

    self.acquire (token);
    begin
      previous := self.image_resource_factory;
      if previous = factory then
        release (token);
        return;
      end if;

      self.on_image_resource_factory_changed (previous, factory);
      self.image_resource_factory := factory;
      self_changed                := True;

      for child of self.children loop
        if child /= null then
          changed_children.append (child);
          bind_image_resource_factory_state (child.all, factory);
        end if;
      end loop;
    exception
      when others =>
        if not changed_children.is_empty then
          for i in reverse changed_children.first_index ..
            changed_children.last_index
          loop
            begin
              bind_image_resource_factory_state
                (changed_children.element (i).all, previous);
            exception
              when others =>
                rollback_failed := True;
            end;
          end loop;
        end if;

        if self_changed then
          begin
            self.on_image_resource_factory_changed (factory, previous);
            self.image_resource_factory := previous;
          exception
            when others =>
              rollback_failed := True;
          end;
        end if;

        release (token);
        if rollback_failed then
          raise Program_Error with
            "Guiyom.Widget: image factory rollback failed";
        end if;
        raise;
    end;
    release (token);
  end bind_image_resource_factory_state;

  procedure refresh_image_resource_factory_resources
    (self : in out Object'class)
  is
    self_ref : constant Widget_Access := self'unchecked_access;
    snapshot : Widget_Vectors.Vector;
    retained : Boolean := False;
    token    : Lock_Token;

    procedure release_retains is
      cleanup_failed : Boolean := False;
      first_cleanup  : Ada.Exceptions.Exception_Occurrence;
    begin
      while not snapshot.is_empty loop
        declare
          child : constant Widget_Access := snapshot.last_element;
        begin
          snapshot.delete_last;
          begin
            release_live (child);
          exception
            when error : others =>
              if not cleanup_failed then
                Ada.Exceptions.save_occurrence (first_cleanup, error);
                cleanup_failed := True;
              end if;
          end;
        end;
      end loop;

      if retained then
        retained := False;
        begin
          release_live (self_ref);
        exception
          when error : others =>
            if not cleanup_failed then
              Ada.Exceptions.save_occurrence (first_cleanup, error);
              cleanup_failed := True;
            end if;
        end;
      end if;

      if cleanup_failed then
        Ada.Exceptions.reraise_occurrence (first_cleanup);
      end if;
    end release_retains;
  begin
    retained := retain_live (self_ref);
    if not retained then
      return;
    end if;

    self.on_image_resource_factory_refresh;

    self.acquire (token);
    begin
      for child of self.children loop
        if child /= null and then retain_live (child) then
          snapshot.append (child);
        end if;
      end loop;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    for child of snapshot loop
      refresh_image_resource_factory_resources (child.all);
    end loop;

    release_retains;
  exception
    when failure : others =>
      declare
        primary_error   : Ada.Exceptions.Exception_Occurrence;
        cleanup_error   : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed  : Boolean := False;
      begin
        Ada.Exceptions.save_occurrence (primary_error, failure);
        begin
          release_retains;
        exception
          when error : others =>
            Ada.Exceptions.save_occurrence (cleanup_error, error);
            cleanup_failed := True;
        end;

        if cleanup_failed then
          Ada.Exceptions.raise_exception
            (Ada.Exceptions.exception_identity (primary_error),
             "Guiyom.Widget: image refresh retain cleanup failed; primary=" &
             Ada.Exceptions.exception_name (primary_error) &
             ", cleanup=" & Ada.Exceptions.exception_name (cleanup_error));
        end if;
        Ada.Exceptions.reraise_occurrence (primary_error);
      end;
  end refresh_image_resource_factory_resources;

  procedure prepare_child_image_resource_binding
    (parent   : in out Object'class;
     child    : not null Widget_Access;
     previous : out Guiyom.Image_Resource_Factory.Factory_Access)
  is
    target : Guiyom.Image_Resource_Factory.Factory_Access;
  begin
    previous := get_image_resource_factory (child.all);
    target   := get_image_resource_factory (parent);
    bind_image_resource_factory (child.all, target);
  end prepare_child_image_resource_binding;

  procedure bind_image_resource_factory
    (self    : in out Object'class;
     factory : Guiyom.Image_Resource_Factory.Factory_Access)
  is
    previous        : constant Guiyom.Image_Resource_Factory.Factory_Access :=
      get_image_resource_factory (self);
    first_failure   : Ada.Exceptions.Exception_Occurrence;
    rollback_error  : Ada.Exceptions.Exception_Occurrence;
    rollback_failed : Boolean := False;
  begin
    bind_image_resource_factory_state (self, factory);
    begin
      refresh_image_resource_factory_resources (self);
    exception
      when failure : others =>
        Ada.Exceptions.save_occurrence (first_failure, failure);
        begin
          bind_image_resource_factory_state (self, previous);
          refresh_image_resource_factory_resources (self);
        exception
          when rollback_failure : others =>
            Ada.Exceptions.save_occurrence (rollback_error, rollback_failure);
            rollback_failed := True;
        end;

        if rollback_failed then
          Ada.Exceptions.raise_exception
            (Ada.Exceptions.exception_identity (first_failure),
             "Guiyom.Widget: image factory rollback failed; primary=" &
             Ada.Exceptions.exception_name (first_failure) &
             ", rollback=" & Ada.Exceptions.exception_name (rollback_error));
        end if;
        Ada.Exceptions.reraise_occurrence (first_failure);
    end;
  end bind_image_resource_factory;

  function get_image_resource_factory (self : in out Object'class)
  return Guiyom.Image_Resource_Factory.Factory_Access
  is
    result : Guiyom.Image_Resource_Factory.Factory_Access;
    token  : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.image_resource_factory;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end get_image_resource_factory;

  procedure add_child
    (self  : in out Object'class;
     child : Widget_Access)
  is
    old_parent : Widget_Access := null;
    old_parent_owned : Boolean := False;
    self_owned : Boolean := False;
    child_owned : Boolean := False;
    child_locked : Boolean := False;
    parent_storage_pinned : Boolean := False;
    parent_storage_generation : Guiyom.Boundary_Lifetime.Generation
                              := Guiyom.Boundary_Lifetime.NULL_GENERATION;
    self_ptr   : constant Widget_Access := self'unchecked_access;
    child_token : Lock_Token;
    self_token  : Lock_Token;
    previous_image_factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    binding_prepared : Boolean := False;
    attached         : Boolean := False;

    procedure release_parent_storage_pin
    is
      reclaim_ready : Boolean := False;
    begin
      if not parent_storage_pinned then
        return;
      end if;
      parent_storage_pinned := False;
      Guiyom.Boundary_Lifetime.unpin
        (old_parent.boundary_lifetime, old_parent.all'address,
         parent_storage_generation, reclaim_ready);
      if reclaim_ready then
        complete_reclaim_from_hold (old_parent, parent_storage_generation);
      end if;
    end release_parent_storage_pin;

    procedure settle_operands
    is
      parent_hold : constant Widget_Access
                  := (if old_parent_owned then old_parent else null);
      child_hold : constant Widget_Access
                 := (if child_owned then child else null);
      self_hold : constant Widget_Access
                := (if self_owned then self_ptr else null);
      failed : Boolean := False;
      first_error : Ada.Exceptions.Exception_Occurrence;

      procedure release_owned (owned : Widget_Access) is
      begin
        if owned /= null then
          release_live (owned);
        end if;
      exception
        when failure : others =>
          if not failed then
            Ada.Exceptions.Save_Occurrence (first_error, failure);
            failed := True;
          end if;
      end release_owned;
    begin
      old_parent_owned := False;
      child_owned      := False;
      self_owned       := False;
      begin
        release_parent_storage_pin;
      exception
        when failure : others =>
          if not failed then
            Ada.Exceptions.Save_Occurrence (first_error, failure);
            failed := True;
          end if;
      end;
      release_owned (parent_hold);
      release_owned (child_hold);
      release_owned (self_hold);
      if failed then
        Ada.Exceptions.Reraise_Occurrence (first_error);
      end if;
    end settle_operands;

    procedure validate_child_operand_locked is
    begin
      if child.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         (child.parent /= null and then child.parent /= self_ptr)
      then
        raise Program_Error with
          "Guiyom.Widget: reparent operand changed during completion";
      end if;
    end validate_child_operand_locked;
  begin
    if child = null then
      return;
    end if;

    self_owned := retain_live (self_ptr);
    if not self_owned then
      raise Program_Error with
        "Guiyom.Widget: attachment requires an Alive container";
    end if;
    child_owned := retain_live (child);
    if not child_owned then
      raise Program_Error with
        "Guiyom.Widget: attachment requires an Alive child";
    end if;
    child.acquire (child_token);
    begin
      old_parent := child.parent;
      if old_parent /= null and then old_parent /= self_ptr then
        -- Pin only storage while the child lease protects its parent link.
        -- An explicit child boundary must never acquire its parent LCBS here.
        Guiyom.Boundary_Lifetime.try_pin
          (old_parent.boundary_lifetime, old_parent.all'address,
           Guiyom.Boundary_Lifetime.NULL_GENERATION,
           parent_storage_generation, parent_storage_pinned);
        if not parent_storage_pinned then
          raise Program_Error with
            "Guiyom.Widget: previous parent storage is retiring";
        end if;
      end if;
    exception
      when others =>
        release (child_token);
        raise;
    end;
    release (child_token);

    if parent_storage_pinned then
      old_parent_owned := retain_live (old_parent);
      release_parent_storage_pin;
      if not old_parent_owned then
        raise Program_Error with "Guiyom.Widget: previous parent is retiring";
      end if;
    end if;

    self.acquire (self_token);
    begin
      if not has_child_locked (self, child) then
        self.validate_child_attachment_locked (child);
      end if;
    exception
      when others =>
        release (self_token);
        raise;
    end;
    release (self_token);

    if old_parent /= null and then old_parent /= self_ptr then
      old_parent.remove_child (child);
    end if;

    -- Old-owner completion may synchronously destroy or reparent either
    -- operand. Exact operation holds protect storage; authority is revalidated.
    child.acquire (child_token);
    begin
      validate_child_operand_locked;
    exception
      when others =>
        release (child_token);
        raise;
    end;
    release (child_token);
    self.acquire (self_token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget: attachment container retired during completion";
      end if;
    exception
      when others =>
        release (self_token);
        raise;
    end;
    release (self_token);

    prepare_child_image_resource_binding
      (self, child, previous_image_factory);
    binding_prepared := True;

    begin
      self.acquire (self_token);
      begin
        if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
          raise Program_Error with
            "Guiyom.Widget: attachment container retired during staging";
        end if;
        try_acquire_on_boundary
          (child.all, self_token.target, child_token, child_locked);
        if not child_locked then
          try_acquire_on_boundary (child.all, child, child_token, child_locked);
        end if;
        if not child_locked then
          raise Program_Error with
            "Guiyom.Widget: attachment child moved during staging";
        end if;
        validate_child_operand_locked;
        attached := not has_child_locked (self, child);
        attach_child_locked (self, child);
        child_locked := False;
        release (child_token);
      exception
        when others =>
          if child_locked then
            child_locked := False;
            begin
              release (child_token);
            exception
              when others => null;
            end;
          end if;
          release (self_token);
          raise;
      end;
      release (self_token);
    exception
      when failure : others =>
        declare
          first_failure  : Ada.Exceptions.Exception_Occurrence;
          rollback_error  : Ada.Exceptions.Exception_Occurrence;
          rollback_failed : Boolean := False;
        begin
          Ada.Exceptions.save_occurrence (first_failure, failure);
          if binding_prepared then
            begin
              child.acquire (child_token);
              declare
                restore : constant Boolean
                        := child.lifecycle_state =
                             Guiyom.Protocol.Widget_Lifecycle.Alive and then
                           (child.parent = null or else
                            child.parent = self_ptr);
              begin
                release (child_token);
                if restore then
                  bind_image_resource_factory
                    (child.all, previous_image_factory);
                end if;
              end;
            exception
              when rollback_failure : others =>
                Ada.Exceptions.save_occurrence (rollback_error, rollback_failure);
                rollback_failed := True;
            end;
          end if;
          if rollback_failed then
            Ada.Exceptions.raise_exception
              (Ada.Exceptions.exception_identity (first_failure),
               "Guiyom.Widget: child image binding rollback failed; primary=" &
               Ada.Exceptions.exception_name (first_failure) &
               ", rollback=" & Ada.Exceptions.exception_name (rollback_error));
          end if;
          Ada.Exceptions.reraise_occurrence (first_failure);
        end;
    end;

    -- set_parent_reference may have observed a newer parent factory while the
    -- child was being staged. Refresh outside structural LCBS so a concurrent
    -- binding transition cannot leave a stale resource published.
    refresh_image_resource_factory_resources (child.all);

    if attached then
      self.invalidate_layout;
    end if;
    settle_operands;
  exception
    when failure : others =>
      declare
        saved : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (saved, failure);
        begin
          settle_operands;
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end add_child;

  procedure remove_child
    (self  : in out Object'class;
     child : Widget_Access)
  is
    token               : Lock_Token;
    focus_transition : Guiyom.Widget.Focus_Transition;
    captured_to_release : Widget_Access := null;
    removed             : Boolean := False;
  begin
    if child = null then
      return;
    end if;

    self.acquire (token);
    begin
      removed := child_index_locked (self, child) /= 0;
      detach_child_locked (self, child, captured_to_release, focus_transition);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    if captured_to_release /= null then
      release_live (captured_to_release);
    end if;

    if removed then
      -- set_parent_reference already published the null factory revision under
      -- structural LCBS. Native/provider cleanup now runs after that LCBS is free.
      refresh_image_resource_factory_resources (child.all);
      self.invalidate_layout;
    end if;
    complete_focus_transition (focus_transition);
  exception
    when others =>
      complete_focus_transition (focus_transition, suppress_failure => True);
      raise;
  end remove_child;

  function begin_destroy (self : in out Object) return Boolean
  is
    should_destroy : Boolean;
    token     : Lock_Token;
  begin
    self.acquire (token);
    begin
      Guiyom.Protocol.Widget_Lifecycle.begin_destroy_locked
        (lifecycle      => self.lifecycle_state,
         should_destroy => should_destroy);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    return should_destroy;
  end begin_destroy;

  procedure commit_destroy (self : in out Object)
  is
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      Guiyom.Protocol.Widget_Lifecycle.commit_destroy_locked
        (self.lifecycle_state);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
  end commit_destroy;

  procedure clear_destroy_transient_state_locked
    (self                : in out Object;
     captured_to_release : out Widget_Access;
     tooltip_to_release  : out Tooltip_Text_Access) is
  begin
    invalidate_pointer_local_locked (Object'class(self), All_Input);
    captured_to_release  := self.captured_widget;
    self.captured_widget := null;
    self.captured_pointer_claim := Pointer_Capture.NO_CLAIM;
    self.captured_owner_claim := Pointer_Capture.NO_CLAIM;
    self.retired_pointer_claim := Pointer_Capture.NO_CLAIM;
    -- Derived resource finalization still owes this exact cleanup capability.
    self.retired_pointer_context :=
      (cleanup => self.retired_pointer_context.cleanup, others => <>);
    clear_lock_target_publication (self, invalidate_cache => False);
    self.text_layout_factory := null;
    self.image_resource_factory    := null;
    tooltip_to_release := self.tooltip_text;
    self.tooltip_text  := null;
  end clear_destroy_transient_state_locked;

  procedure detach_from_parent_for_destroy (self : in out Object)
  is
    parent_snapshot : constant Widget_Access :=
      retain_parent_snapshot (self, allow_destroying_parent => True);
  begin
    if parent_snapshot /= null then
      begin
        parent_snapshot.remove_child (self'unchecked_access);
      exception
        when failure : others =>
          begin
            release_live (parent_snapshot);
          exception
            when cleanup : others =>
              Ada.Exceptions.raise_exception
                (Ada.Exceptions.exception_identity (failure),
                 "Guiyom.Widget: parent retain cleanup failed; primary=" &
                 Ada.Exceptions.exception_name (failure) &
                 ", cleanup=" & Ada.Exceptions.exception_name (cleanup));
          end;
          Ada.Exceptions.reraise_occurrence (failure);
      end;
      release_live (parent_snapshot);
    end if;
  end detach_from_parent_for_destroy;

  function destroy_child_step
    (self : in out Object;
     waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter :=
       Guiyom.Protocol.Window_Lifecycle.NO_CLEANUP_WAITER) return Child_Destroy_Result
  is
    child               : Widget_Access;
    focus_transition : Guiyom.Widget.Focus_Transition;
    child_hold          : Widget_Access;
    token               : Lock_Token;
    captured_to_release : Widget_Access;
    selected_waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter;
  begin
    child               := null;
    child_hold          := null;
    captured_to_release := null;

    self.acquire (token);
    begin
      if waiter /= Guiyom.Protocol.Window_Lifecycle.NO_CLEANUP_WAITER then
        self.destroy_waiter := waiter;
      end if;
      selected_waiter := self.destroy_waiter;
      if self.destroy_child_hold /= null then
        child_hold := self.destroy_child_hold;
        child      := child_hold;
        if child_index_locked (self, child) /= 0 then
          detach_child_locked
            (self, child, captured_to_release, focus_transition);
        end if;
      elsif self.children.is_empty then
        release (token);
        return Children_Done;
      else
        child := self.children.last_element;
        if child = null then
          self.children.delete_last;
        else
          if not retain_live (child) then
            -- A direct child finalizer may have begun Destroying before its
            -- fallible pre-commit detach completed. The original caller still
            -- owns that resumable destroy. Do not steal it or spin under LCBS;
            -- leave the parent's existing child obligation intact.
            declare
              child_token : Lock_Token;
              waiting_for_child : Boolean;
            begin
              child.acquire (child_token);
              begin
                waiting_for_child :=
                  child.lifecycle_state =
                    Guiyom.Protocol.Widget_Lifecycle.Destroying and then
                  child.parent = self'unchecked_access;
              exception
                when others =>
                  release (child_token);
                  raise;
              end;
              release (child_token);
              if waiting_for_child then
                release (token);
                return Child_Pending;
              end if;
            end;
            raise Program_Error with
              "Guiyom.Widget: owned child is not retainable for teardown";
          end if;
          self.destroy_child_hold := child;
          child_hold              := child;
          detach_child_locked
            (self, child, captured_to_release, focus_transition);
        end if;
      end if;
    exception
      when others =>
        release (token);
        if captured_to_release /= null then
          release_live (captured_to_release);
          captured_to_release := null;
        end if;
        raise;
    end;
    release (token);

    if captured_to_release /= null then
      release_live (captured_to_release);
    end if;

    complete_focus_transition (focus_transition);
    if child_hold /= null then
      child := child_hold;
      child.acquire (token);
      child.destroy_waiter := selected_waiter;
      release (token);
      destroy (child);
      if child /= null then
        child.acquire (token);
        declare
          waiting : constant Boolean :=
            selected_waiter /= Guiyom.Protocol.Window_Lifecycle.NO_CLEANUP_WAITER and then
            child.destroy_registered_waiter = selected_waiter;
        begin
          release (token);
          if waiting then
            self.acquire (token);
            self.destroy_registered_waiter := selected_waiter;
            release (token);
            return Child_Waiting;
          end if;
        end;
        return Child_Pending;
      end if;

      self.acquire (token);
      begin
        if self.destroy_child_hold /= child_hold then
          raise Program_Error with
            "Guiyom.Widget: teardown child hold changed unexpectedly";
        end if;
        self.destroy_child_hold := null;
      exception
        when others =>
          release (token);
          raise;
      end;
      release (token);

      release_live (child_hold);
    end if;
    return Child_Completed;
  exception
    when others =>
      complete_focus_transition (focus_transition, suppress_failure => True);
      raise;
  end destroy_child_step;

  function destroy_children (self : in out Object) return Boolean is
  begin
    loop
      case destroy_child_step (self) is
        when Children_Done => return True;
        when Child_Pending => return False;
        when Child_Waiting => return False;
        when Child_Completed => null;
      end case;
    end loop;
  end destroy_children;

  function claim_finalizer (self : in out Object) return Boolean
  is
    token   : Lock_Token;
    claimed : Boolean := False;
  begin
    self.acquire (token);
    begin
      if self.lifecycle_state /=
           Guiyom.Protocol.Widget_Lifecycle.Destroyed and then
         not self.finalizer_active
      then
        self.finalizer_active := True;
        claimed               := True;
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return claimed;
  end claim_finalizer;

  procedure release_finalizer (self : in out Object)
  is
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      self.finalizer_active := False;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
  end release_finalizer;

  function current_destroy_phase (self : in out Object)
  return Destroy_Phase_State
  is
    token : Lock_Token;
    phase : Destroy_Phase_State;
  begin
    self.acquire (token);
    begin
      phase := self.destroy_phase;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return phase;
  end current_destroy_phase;

  procedure advance_destroy_phase
    (self  : in out Object;
     phase : Destroy_Phase_State)
  is
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      self.destroy_phase := phase;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
  end advance_destroy_phase;

  procedure start_destroy_for_finalizer (self : in out Object)
  is
    token          : Lock_Token;
    should_destroy : Boolean := False;
  begin
    self.acquire (token);
    begin
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
        Guiyom.Protocol.Widget_Lifecycle.begin_destroy_locked
          (lifecycle      => self.lifecycle_state,
           should_destroy => should_destroy);
        if not should_destroy then
          raise Program_Error with
            "Guiyom.Widget: failed to begin logical finalization";
        end if;
        self.destroy_phase := Destroy_Common_Pending;
      elsif self.lifecycle_state =
              Guiyom.Protocol.Widget_Lifecycle.Destroying and then
            self.destroy_phase = Destroy_Not_Started
      then
        raise Program_Error with
          "Guiyom.Widget: Destroying object has no resumable " &
          "finalization phase";
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
  end start_destroy_for_finalizer;

  procedure prepare_common_destroy (self : in out Object)
  is
    token               : Lock_Token;
    captured_to_release : Widget_Access := null;
    tooltip_to_release  : Tooltip_Text_Access := null;
  begin
    detach_from_parent_for_destroy (self);
    self.acquire (token);
    begin
      clear_destroy_transient_state_locked
        (self, captured_to_release, tooltip_to_release);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    if captured_to_release /= null then
      release_live (captured_to_release);
    end if;
    free_tooltip_text (tooltip_to_release);
  end prepare_common_destroy;

  procedure begin_destroy_for_window (self : in out Object) is
  begin
    if not begin_destroy (self) and then
       self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Destroying
    then
      raise Program_Error with
        "Guiyom.Widget: invalid Window destroy transition";
    end if;
  end begin_destroy_for_window;

  procedure detach_parent_for_window_destroy (self : in out Object) is
  begin
    detach_from_parent_for_destroy (self);
  end detach_parent_for_window_destroy;

  procedure clear_transient_for_window_destroy
    (self                : in out Object;
     captured_to_release : out Widget_Access)
  is
    token              : Lock_Token;
    tooltip_to_release : Tooltip_Text_Access := null;
  begin
    captured_to_release := null;
    self.acquire (token);
    begin
      clear_destroy_transient_state_locked
        (self, captured_to_release, tooltip_to_release);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    free_tooltip_text (tooltip_to_release);
  end clear_transient_for_window_destroy;



  procedure commit_window_destroy_without_children (self : in out Object)
  is
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      if not self.children.is_empty or else self.destroy_child_hold /= null then
        raise Program_Error with
          "Guiyom.Widget: Window destroy committed with live children";
      end if;
      Guiyom.Protocol.Widget_Lifecycle.commit_destroy_locked
        (self.lifecycle_state);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
  end commit_window_destroy_without_children;

  function complete_pending_object_reclaim (self : in out Object) return Boolean
  is
    token          : Lock_Token;
    should_reclaim : Boolean := False;
  begin
    self.acquire (token);
    begin
      should_reclaim              := self.pending_object_reclaim;
      self.pending_object_reclaim := False;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    return should_reclaim;
  end complete_pending_object_reclaim;

  function has_pending_object_reclaim (self : in out Object) return Boolean
  is
    token  : Lock_Token;
    result : Boolean;
  begin
    self.acquire (token);
    begin
      result := self.pending_object_reclaim;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    return result;
  end has_pending_object_reclaim;

  function is_logically_destroyed (self : in out Object) return Boolean
  is
    token  : Lock_Token;
    result : Boolean;
  begin
    self.acquire (token);
    begin
      result :=
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Destroyed;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    return result;
  end is_logically_destroyed;

  procedure finalize_impl (self : in out Object)
  is
    phase : Destroy_Phase_State;
  begin
    if not claim_finalizer (self) then
      return;
    end if;

    begin
      start_destroy_for_finalizer (self);
      loop
        phase := current_destroy_phase (self);
        case phase is
          when Destroy_Not_Started =>
            exit;
          when Destroy_Common_Pending =>
            prepare_common_destroy (self);
            advance_destroy_phase (self, Destroy_Pre_Child_Pending);
          when Destroy_Pre_Child_Pending =>
            Object'class(self).on_destroying;
            advance_destroy_phase (self, Destroy_Children_Pending);
          when Destroy_Children_Pending =>
            if destroy_children (self) then
              advance_destroy_phase (self, Destroy_Resources_Pending);
            else
              exit;
            end if;
          when Destroy_Resources_Pending =>
            -- The derived owner may still have admitted outside-LCBS work.
            -- Leave this phase pending without waiting or consuming resources.
            exit when not Object'class(self).owned_resources_ready_for_finalize;
            Object'class(self).on_finalize_owned_resources;
            advance_destroy_phase (self, Destroy_Commit_Pending);
          when Destroy_Commit_Pending =>
            commit_destroy (self);
            advance_destroy_phase (self, Destroy_Complete);
          when Destroy_Complete =>
            exit;
        end case;
      end loop;
    exception
      when others =>
        release_finalizer (self);
        raise;
    end;
    release_finalizer (self);
  end finalize_impl;

  procedure finalize (self : in out Object'class) is
  begin
    finalize_impl (self);
  end finalize;

  procedure destroy (self : in out Widget_Access)
  is
    deferred_reclaim : Boolean := False;
  begin
    if self = null then
      return;
    end if;

    deferred_reclaim := complete_pending_object_reclaim (Object(self.all));

    if not deferred_reclaim then
      if not is_logically_destroyed (Object(self.all)) then
        finalize (self.all);
      end if;

      -- Window destruction can defer physical reclamation while a Z-order
      -- dispatch snapshot is active.  Ownership is dropped here; the Session
      -- will re-enter destroy after that snapshot is released.
      if has_pending_object_reclaim (Object(self.all)) then
        self := null;
        return;
      end if;
    end if;

    if is_logically_destroyed (Object(self.all)) then
      reclaim_or_defer (self);
    end if;
  end destroy;

  procedure repaint (self : in out Object'class)
  is
    geometry : Guiyom.Rect;
    token : Lock_Token;
  begin
    -- [Optimization] Acquires a single geometric snapshot to prevent multi-lock
    -- bottlenecks and torn reads.
    self.acquire (token);
    begin
      geometry := (x      => 0,
                   y      => 0,
                   width  => self.width,
                   height => self.height);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    -- Re-enter through the non-virtual invalidation boundary so parent bubbling
    -- and the private root endpoint remain under one invariant owner.
    self.invalidate (dirty_area => geometry);
  end repaint;

  procedure invalidate
    (self       : in out Object'class;
     dirty_area : Guiyom.Rect)
  is
    translated_rect : Guiyom.Rect := dirty_area;
    geometry        : Guiyom.Rect;
    widget          : Widget_Access := null;
    token      : Lock_Token;
  begin
    if self in Root_Endpoint'class then
      root_invalidate (Root_Endpoint'class(self), dirty_area);
      return;
    end if;

    self.acquire (token);
    begin
      geometry := (x      => self.x,
                   y      => self.y,
                   width  => self.width,
                   height => self.height);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    widget := retain_parent_snapshot (self);

    translated_rect.x := translated_rect.x + geometry.x;
    translated_rect.y := translated_rect.y + geometry.y;

    if widget /= null then
      begin
        widget.invalidate (translated_rect);
      exception
        when others =>
          release_live (widget);
          raise;
      end;

      release_live (widget);
    end if;
  end invalidate;

  procedure invalidate_scroll_arrangement (self : in out Object'Class) is
    handled : Boolean := False;
  begin
    if self in Root_Endpoint'Class then
      root_invalidate_scroll_arrangement (Root_Endpoint'Class(self), handled);
      if not handled then
        root_invalidate_layout (Root_Endpoint'Class(self));
      end if;
      return;
    end if;
    declare
      widget : constant Widget_Access := retain_parent_snapshot (self);
    begin
      if widget /= null then
        begin
          invalidate_scroll_arrangement (widget.all);
        exception
          when others =>
            release_live (widget);
            raise;
        end;
        release_live (widget);
      end if;
    end;
  end invalidate_scroll_arrangement;

  procedure invalidate_layout (self : in out Object'class) is
  begin
    if self in Root_Endpoint'class then
      root_invalidate_layout (Root_Endpoint'class(self));
      return;
    end if;

    declare
      widget : constant Widget_Access := retain_parent_snapshot (self);
    begin
      if widget /= null then
        begin
          widget.invalidate_layout;
        exception
          when others =>
            release_live (widget);
            raise;
        end;

        release_live (widget);
      end if;
    end;
  end invalidate_layout;

  function request_animation_frames
    (self : in out Object'class;
     span : Duration) return Boolean
  is
  begin
    if span <= 0.0 then
      return False;
    end if;

    if self in Root_Endpoint'class then
      return root_request_animation_frames
        (Root_Endpoint'class(self), span);
    end if;

    declare
      widget : Widget_Access := null;
      result : Boolean := False;
      token  : Lock_Token;
    begin
      -- Publish the descendant path before the Root starts producing ticks.
      -- A stale True hint is harmless if scheduling later fails: no task owns
      -- GUI state, and the next real animation tick clears inactive branches.
      self.acquire (token);
      begin
        if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
          self.animation_subtree_requested := True;
        else
          release (token);
          return False;
        end if;
      exception
        when others =>
          release (token);
          raise;
      end;
      release (token);

      widget := retain_parent_snapshot (self);
      if widget /= null then
        begin
          result := widget.request_animation_frames (span);
          if result then
            self.acquire (token);
            begin
              if self.lifecycle_state /=
                   Guiyom.Protocol.Widget_Lifecycle.Alive or else
                 self.parent /= widget
              then
                result := False;
              end if;
            exception
              when others =>
                release (token);
                raise;
            end;
            release (token);
          end if;
        exception
          when others =>
            release_live (widget);
            raise;
        end;

        release_live (widget);
      end if;
      return result;
    end;
  end request_animation_frames;

  function request_temporal_deadline
    (self     : in out Object'class;
     deadline : Ada.Real_Time.Time) return Boolean
  is
  begin
    if deadline = Ada.Real_Time.Time_Last then
      return False;
    end if;

    if self in Root_Endpoint'class then
      return root_request_temporal_deadline
        (Root_Endpoint'class(self), deadline);
    end if;

    declare
      widget : Widget_Access := null;
      result : Boolean := False;
      token  : Lock_Token;
    begin
      self.acquire (token);
      begin
        if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
          release (token);
          return False;
        end if;
      exception
        when others =>
          release (token);
          raise;
      end;
      release (token);

      widget := retain_parent_snapshot (self);
      if widget /= null then
        begin
          result := widget.request_temporal_deadline (deadline);
          if result then
            self.acquire (token);
            begin
              if self.lifecycle_state /=
                   Guiyom.Protocol.Widget_Lifecycle.Alive or else
                 self.parent /= widget
              then
                result := False;
              end if;
            exception
              when others =>
                release (token);
                raise;
            end;
            release (token);
          end if;
        exception
          when others =>
            release_live (widget);
            raise;
        end;

        release_live (widget);
      end if;
      return result;
    end;
  end request_temporal_deadline;

  function advance_animation_subtree
    (self : in out Object'class) return Boolean
  is
    active       : Boolean := False;
    child_active : Boolean;
    token        : Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
         self.animation_subtree_requested
      then
        active := self.on_animation_frame;
        for child of self.children loop
          if child /= null and then child.animation_subtree_requested then
            child_active := child.advance_animation_subtree;
            active := active or child_active;
          end if;
        end loop;
        self.animation_subtree_requested := active;
      else
        self.animation_subtree_requested := False;
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return active;
  end advance_animation_subtree;

  procedure settle_animation_subtree_locked (self : in out Object'class) is
  begin
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       not self.animation_subtree_requested
    then
      self.animation_subtree_requested := False;
      return;
    end if;

    self.on_animation_schedule_failure_locked;
    for child of self.children loop
      if child /= null and then child.animation_subtree_requested then
        child.settle_animation_subtree_locked;
      end if;
    end loop;
    self.animation_subtree_requested := False;
  end settle_animation_subtree_locked;

  procedure dispatch_pointer_repeat
    (self : in out Object'class;
     expected : Pointer_Capture.Claim := Pointer_Capture.NO_CLAIM)
  is
    self_ref : constant Widget_Access := self'unchecked_access;
    child : Widget_Access := null;
    child_claim : Pointer_Capture.Claim;
    context : Pointer_Context;
    token : Lock_Token;
    retained : Boolean := False;
    invoke_local : Boolean := False;
  begin
    retained := retain_live (self_ref);
    if not retained then
      return;
    end if;
    self.acquire (token);
    begin
      context := (target => self_ref, mode => Held_Motion,
        claim => (if expected /= Pointer_Capture.NO_CLAIM then expected else
          Pointer_Capture.current_claim_locked (self.pointer_authority)),
        others => <>);
      if pointer_context_current_locked (self, context) then
        if self.captured_widget /= null and then
          self.captured_owner_claim = context.claim and then
          retain_live (self.captured_widget)
        then
          child := self.captured_widget;
          child_claim := self.captured_pointer_claim;
        else
          invoke_local := True;
        end if;
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    if child /= null then
      dispatch_pointer_repeat (child.all, child_claim);
      declare
        owned : constant Widget_Access := child;
      begin
        child := null;
        release_live (owned);
      end;
    elsif invoke_local then
      self.on_pointer_repeat_tick (context);
    end if;
    retained := False;
    release_live (self_ref);
  exception
    when failure : others =>
      declare
        saved : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (saved, failure);
        if child /= null then
          begin
            release_live (child);
          exception
            when others => null;
          end;
        end if;
        if retained then
          begin
            release_live (self_ref);
          exception
            when others => null;
          end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end dispatch_pointer_repeat;

  procedure dispatch_captured_pointer_repeat_tick
    (self : in out Object'class) is
  begin
    dispatch_pointer_repeat (self);
  end dispatch_captured_pointer_repeat_tick;

  procedure on_pointer_repeat_tick (self : in out Object'class) is
  begin
    dispatch_pointer_repeat (self);
  end on_pointer_repeat_tick;

  procedure cancel_temporal_subtree_locked (self : in out Object'class) is
    failed : Boolean := False;
    first_failure : Ada.Exceptions.Exception_Occurrence;

    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_failure, failure);
        failed := True;
      end if;
    end remember;

    procedure cancel_local_subtree (target : in out Object'class) is
    begin
      begin
        if target.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
          target.on_temporal_detached_locked;
        end if;
      exception
        when failure : others => remember (failure);
      end;
      target.animation_subtree_requested := False;
      for child of target.children loop
        if child /= null then
          declare
            child_token : Lock_Token;
          begin
            child.acquire (child_token);
            begin
              cancel_local_subtree (child.all);
            exception
              when failure : others => remember (failure);
            end;
            release (child_token);
          exception
            when failure : others => remember (failure);
          end;
        end if;
      end loop;
    end cancel_local_subtree;
  begin
    begin
      invalidate_pointer_subtree_locked (self, All_Input);
    exception
      when failure : others => remember (failure);
    end;
    cancel_local_subtree (self);
    if failed then
      Ada.Exceptions.Reraise_Occurrence (first_failure);
    end if;
  end cancel_temporal_subtree_locked;

  procedure reclaim_listener_list (listeners : in out Listener_List) is
  begin
    -- Reclaim only links inactive slots into the free list.  Physical vector
    -- compaction is intentionally avoided so active Listener_Id slot numbers
    -- remain stable.
    if listeners.slots.is_empty then
      return;
    end if;

    for i in listeners.slots.first_index .. listeners.slots.last_index loop
      declare
        item : Listener_Entry := listeners.slots.element (i);
      begin
        if not item.in_free_list and then not item.active then
          item.next_free      := listeners.free_head;
          listeners.free_head := Natural(i);
          item.in_free_list   := True;
          listeners.slots.replace_element (i, item);
        end if;
      end;
    end loop;
  end reclaim_listener_list;

  procedure reclaim_listeners (self : in out Object'class) is
  begin
    for event in Guiyom.Events.Event_Type loop
      reclaim_listener_list (self.listeners(event));
    end loop;
  end reclaim_listeners;

  procedure allocate_listener_slot
    (self : in out Object'class;
     event : Guiyom.Events.Event_Type;
     slot : out Positive;
     item : out Listener_Entry)
  is
    list : Listener_List renames self.listeners(event);
  begin
    if self.dispatch_depth = 0 and then
       list.free_head /= 0
    then
      slot              := Positive(list.free_head);
      item              := list.slots.element (slot);
      list.free_head    := item.next_free;
      item.next_free    := 0;
      item.in_free_list := False;
    else
      slot := Positive(Natural(list.slots.length) + 1);
      item :=
        Listener_Entry'
          (kind         => Ada_Listener,
           id           => NULL_LISTENER_ID,
           generation   => 1,
           active       => False,
           next_free    => 0,
           in_free_list => False,
           user_data    => System.NULL_ADDRESS,
           ada_handler  => null);
    end if;
  end allocate_listener_slot;

  procedure store_listener_slot
    (self : in out Object'class;
     event : Guiyom.Events.Event_Type;
     slot : Positive;
     item : Listener_Entry)
  is
    list : Listener_List renames self.listeners(event);
  begin
    if slot <= Natural(list.slots.length) then
      list.slots.replace_element (slot, item);
    else
      list.slots.append (item);
    end if;
  end store_listener_slot;

  procedure enter_listener_dispatch (self : in out Object'class) is
  begin
    if self.dispatch_depth >= MAX_LISTENER_DISPATCH_DEPTH then
      raise Program_Error with
        "Guiyom.Widget: listener dispatch recursion limit exceeded";
    end if;

    self.dispatch_depth := self.dispatch_depth + 1;
  end enter_listener_dispatch;

  procedure leave_listener_dispatch (self : in out Object'class) is
  begin
    if self.dispatch_depth = 0 then
      raise Program_Error with
        "Guiyom.Widget: listener dispatch depth underflow";
    end if;

    self.dispatch_depth := self.dispatch_depth - 1;

    if self.dispatch_depth = 0 and then self.pending_listener_reclaim then
      -- Slot reuse is deferred until the outermost dispatch returns.  This
      -- prevents recursive dispatch and callback-driven remove/add sequences
      -- from observing same-stack slot reuse.
      reclaim_listeners (self);
      self.pending_listener_reclaim := False;
    end if;
  end leave_listener_dispatch;

  procedure add_listener
    (self      : in out Object'class;
     event     : Guiyom.Events.Event_Type;
     handler   : Event_Handler;
     user_data : System.Address := System.NULL_ADDRESS)
  is
    dummy : Listener_Id;
  begin
    -- Discards the returned ID to maintain backward compatibility.
    dummy := self.add_listener (event, handler, user_data);
  end add_listener;

  function add_listener
    (self      : in out Object'class;
     event     : Guiyom.Events.Event_Type;
     handler   : Event_Handler;
     user_data : System.Address := System.NULL_ADDRESS)
  return Listener_Id
  is
    id : Listener_Id;
    slot : Positive;
    item : Listener_Entry;
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      allocate_listener_slot (self, event, slot, item);
      item :=
        Listener_Entry'
          (kind         => Ada_Listener,
           id           => make_listener_id (slot, item.generation),
           generation   => item.generation,
           active       => True,
           next_free    => 0,
           in_free_list => False,
           user_data    => user_data,
           ada_handler  => handler);

      store_listener_slot (self, event, slot, item);
      id := item.id;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    return id;
  end add_listener;

  function add_c_listener
    (self      : in out Object'class;
     event     : Guiyom.Events.Event_Type;
     handler   : C_Event_Handler;
     user_data : System.Address := System.NULL_ADDRESS) return Listener_Id
  is
    id   : Listener_Id;
    slot : Positive;
    item : Listener_Entry;
    token : Lock_Token;
  begin
    if handler = null then
      raise Program_Error with
        "Guiyom.Widget: C listener handler must not be null";
    end if;

    self.acquire (token);
    begin
      allocate_listener_slot (self, event, slot, item);
      item :=
        Listener_Entry'
          (kind            => C_Listener,
           id              => make_listener_id (slot, item.generation),
           generation      => item.generation,
           active          => True,
           next_free       => 0,
           in_free_list    => False,
           user_data       => user_data,
           c_handler       => handler);

      store_listener_slot (self, event, slot, item);
      id := item.id;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    return id;
  end add_c_listener;

  procedure remove_listener
    (self  : in out Object'class;
     event : Guiyom.Events.Event_Type;
     id    : Listener_Id)
  is
    slot       : constant Natural := listener_slot (id);
    generation : constant Interfaces.Unsigned_32 :=
                   listener_generation (id);
    list       : Listener_List renames self.listeners(event);
    token : Lock_Token;
  begin
    if id = NULL_LISTENER_ID or else slot = 0 then
      return;
    end if;

    self.acquire (token);
    begin
      if not list.slots.is_empty and then
         slot >= Natural(list.slots.first_index) and then
         slot <= Natural(list.slots.last_index)
      then
        declare
          item : Listener_Entry := list.slots.element (Positive(slot));
        begin
          if item.active and then item.generation = generation then
            item.active       := False;
            item.generation   := next_generation (item.generation);
            item.user_data    := System.NULL_ADDRESS;
            item.next_free    := 0;
            item.in_free_list := False;
            case item.kind is
              when Ada_Listener =>
                item.ada_handler := null;
              when C_Listener =>
                item.c_handler := null;
            end case;

            list.slots.replace_element (Positive(slot), item);
            self.pending_listener_reclaim := True;
          end if;
        end;
      end if;

      if self.dispatch_depth = 0 and then self.pending_listener_reclaim then
        reclaim_listener_list (list);
        self.pending_listener_reclaim := False;
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
  end remove_listener;

  function preflight_focus_change_locked
    (self    : in out Object'class;
     focused : Boolean)
  return Boolean
  is
    admitted : Boolean;
  begin
    if focused and then
       self.focus_revision >= Interfaces.Unsigned_64'Last - 1
    then
      raise Program_Error with
        "Guiyom.Widget: focus notification revision exhausted";
    end if;
    admitted := self.preflight_focus_state_locked (focused);
    if not focused and then not admitted then
      raise Program_Error with
        "Guiyom.Widget: owner rejected mandatory focus retirement";
    end if;
    return admitted;
  end preflight_focus_change_locked;

  procedure commit_focus_change_locked
    (self           : in out Object'class;
     focused        : Boolean;
     show_indicator : Boolean;
     effects        : in out Focus_Effects) is
  begin
    effects.was_focused := self.is_focused;
    effects.repaint     := self.is_focused /= focused or else
      self.focus_visible /= (focused and then show_indicator);
    if self.focus_revision /= Interfaces.Unsigned_64'Last then
      self.focus_revision := self.focus_revision + 1;
    end if;
    self.is_focused    := focused;
    self.focus_visible := focused and then show_indicator;
    effects.context :=
      (target => self'unchecked_access,
       revision => self.focus_revision, focused => focused);
    begin
      self.commit_focus_state_locked (focused, effects);
    exception
      when others =>
        self.focus_revision := Interfaces.Unsigned_64'Last;
        self.is_focused     := False;
        self.focus_visible  := False;
        effects.context     := NO_FOCUS_CONTEXT;
        raise;
    end;
  end commit_focus_change_locked;

  function focus_context_current_locked
    (self    : Object'class;
     context : Focus_Context)
  return Boolean is
  begin
    if context.target = null or else context.revision = 0 or else
       context.revision = Interfaces.Unsigned_64'Last
    then
      return False;
    elsif context.target.all'address /= self'address then
      raise Program_Error with "Guiyom.Widget: focus context owner mismatch";
    end if;
    return
      self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
      self.focus_revision = context.revision and then
      self.is_focused = context.focused and then
      (not context.focused or else self.enabled);
  end focus_context_current_locked;

  procedure acquire_focus_context
    (self    : in out Object'class;
     context : Focus_Context;
     lease   : out Lock_Token;
     current : out Boolean) is
  begin
    self.acquire (lease);
    begin
      current := focus_context_current_locked (self, context);
    exception
      when others =>
        release (lease);
        raise;
    end;
    if not current then
      release (lease);
    end if;
  end acquire_focus_context;

  function get_focus_failure_summary (transition : Focus_Transition)
  return Focus_Failure_Summary is (transition.failures);

  procedure note_focus_failure
    (summary : in out Focus_Failure_Summary;
     phase   : Focus_Failure_Phase;
     failure : Ada.Exceptions.Exception_Occurrence)
  is
    use type Ada.Exceptions.Exception_Id;
    identity : constant Ada.Exceptions.Exception_Id
             := Ada.Exceptions.exception_identity (failure);
  begin
    if summary.count = 0 then
      summary.first_category :=
        (if identity = Constraint_Error'identity then Focus_Constraint_Error
         elsif identity = Program_Error'identity then Focus_Program_Error
         elsif identity = Storage_Error'identity then Focus_Storage_Error
         elsif identity = Tasking_Error'identity then Focus_Tasking_Error
         else Focus_Other_Error);
    end if;
    if summary.count = Interfaces.Unsigned_32'last then
      summary.saturated := True;
    else
      summary.count := summary.count + 1;
    end if;
    summary.phases(phase) := True;
  end note_focus_failure;

  procedure merge_focus_failures
    (target : in out Focus_Failure_Summary;
     source : in out Focus_Failure_Summary) is
  begin
    if target.count = 0 then
      target.first_category := source.first_category;
    end if;
    if source.count > Interfaces.Unsigned_32'last - target.count then
      target.count     := Interfaces.Unsigned_32'last;
      target.saturated := True;
    else
      target.count := target.count + source.count;
    end if;
    target.saturated := target.saturated or source.saturated;
    for phase in Focus_Failure_Phase loop
      target.phases(phase) := target.phases(phase) or source.phases(phase);
    end loop;
    source := (others => <>);
  end merge_focus_failures;

  procedure report_focus_failures (summary : Focus_Failure_Summary) is
  begin
    if summary.count = 0 then
      return;
    end if;
    -- Only bounded enum/count values; no borrowed owner or exception payload.
    Clair.Log.error
      ("Guiyom.Widget: secondary focus failures:" &
       Interfaces.Unsigned_32'image (summary.count) &
       "; first category " &
       Focus_Failure_Category'image (summary.first_category));
  exception
    when others => null;
  end report_focus_failures;

  procedure report_focus_failures (transition : in out Focus_Transition) is
  begin
    if transition.failures.count = 0 or else transition.failures_reported then
      return;
    end if;
    transition.failures_reported := True;
    report_focus_failures (transition.failures);
  end report_focus_failures;

  procedure settle_focus_effects
    (self    : in out Object;
     effects : in out Focus_Effects)
  is
    use type Guiyom.Text_Input.Composition_Storage.State_Access;
    composition    : constant Guiyom.Text_Input.Composition_Storage.State_Access
                   := effects.composition;
    popup          : constant Input_Retirement_Cleanup := effects.popup;
    repaint_needed : constant Boolean := effects.repaint;
    failed         : Boolean := False;
    first_error    : Ada.Exceptions.Exception_Occurrence;

    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        failed := True;
      else
        note_focus_failure
          (effects.failures, Focus_Effects_Cleanup, failure);
      end if;
    end remember;
  begin
    effects.composition    := null;
    effects.popup          := NO_INPUT_CLEANUP;
    effects.repaint        := False;
    effects.refresh_text   := False;
    effects.refresh_cursor := False;
    if composition /= null then
      begin
        Guiyom.Text_Input.Composition_Storage.release (composition);
      exception
        when failure : others =>
          remember (failure);
      end;
    end if;
    if popup /= NO_INPUT_CLEANUP then
      begin
        Object'class(self).settle_input_cleanup (popup);
      exception
        when failure : others =>
          remember (failure);
      end;
    end if;
    if repaint_needed then
      begin
        self.repaint;
      exception
        when failure : others =>
          remember (failure);
      end;
    end if;
    if failed then
      Ada.Exceptions.Reraise_Occurrence (first_error);
    end if;
  end settle_focus_effects;

  procedure settle_focus_transition (transition : in out Focus_Transition)
  is
    old         : constant Widget_Access := transition.old_focus;
    destination : constant Widget_Access := transition.destination;
    candidate   : constant Widget_Access := transition.candidate;
    root        : constant Widget_Access := transition.root;
    failed      : Boolean := False;
    first_error : Ada.Exceptions.Exception_Occurrence;
    phase       : Focus_Failure_Phase := Focus_Effects_Cleanup;

    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        failed := True;
      else
        note_focus_failure (transition.failures, phase, failure);
      end if;
    end remember;

    procedure release_owned (owned : Widget_Access) is
    begin
      if owned /= null then
        release_live (owned);
      end if;
    exception
      when failure : others =>
        remember (failure);
    end release_owned;
  begin
    transition.old_focus    := null;
    transition.destination  := null;
    transition.candidate    := null;
    transition.root         := null;
    transition.committed    := False;
    transition.generation   := 0;
    transition.native_event := (kind => Guiyom.Events.None, others => <>);
    if old /= null then
      begin
        old.settle_focus_effects (transition.old_effects);
      exception
        when failure : others =>
          remember (failure);
      end;
    end if;
    if destination /= null then
      begin
        destination.settle_focus_effects (transition.new_effects);
      exception
        when failure : others =>
          remember (failure);
      end;
    end if;
    merge_focus_failures
      (transition.failures, transition.old_effects.failures);
    merge_focus_failures
      (transition.failures, transition.new_effects.failures);
    transition.old_effects.context := NO_FOCUS_CONTEXT;
    transition.new_effects.context := NO_FOCUS_CONTEXT;
    phase                          := Focus_Hold_Release;
    release_owned (old);
    release_owned (destination);
    release_owned (candidate);
    release_owned (root);
    if failed then
      Ada.Exceptions.Reraise_Occurrence (first_error);
    end if;
  end settle_focus_transition;

  procedure complete_focus_transition
    (transition       : in out Focus_Transition;
     suppress_failure : Boolean := False)
  is
    failed      : Boolean := False;
    first_error : Ada.Exceptions.Exception_Occurrence;
  begin
    if transition.root /= null then
      begin
        if transition.root.all not in Root_Endpoint'class then
          raise Program_Error with
            "Guiyom.Widget: focus carrier root is not an endpoint";
        end if;
        root_deliver_focus_transition
          (Root_Endpoint'class(transition.root.all), transition);
      exception
        when failure : others =>
          Ada.Exceptions.Save_Occurrence (first_error, failure);
          failed := True;
      end;
    end if;
    begin
      settle_focus_transition (transition);
    exception
      when failure : others =>
        if not failed then
          Ada.Exceptions.Save_Occurrence (first_error, failure);
          failed := True;
        else
          note_focus_failure
            (transition.failures, Focus_Completion, failure);
        end if;
    end;
    if failed and then suppress_failure then
      note_focus_failure
        (transition.failures, Focus_Completion, first_error);
    end if;
    report_focus_failures (transition);
    if failed and then not suppress_failure then
      Ada.Exceptions.Reraise_Occurrence (first_error);
    end if;
  end complete_focus_transition;

  procedure ensure_pointer_authority_locked (self : in out Object'class) is
  begin
    if not Pointer_Capture.initialized_locked (self.pointer_authority) then
      Pointer_Capture.initialize_locked (self.pointer_authority, self'address);
    end if;
  end ensure_pointer_authority_locked;

  procedure invalidate_pointer_local_locked
    (self                     : in out Object'class;
     scope                    : Input_Retirement_Scope;
     invalidate_focus_receipt : Boolean := True)
  is
    displaced : Pointer_Capture.Claim;
    result : Pointer_Capture.Outcome;
    repaint_needed : Boolean := False;
    cleanup : Input_Retirement_Cleanup;
  begin
    if invalidate_focus_receipt and then
       self.focus_revision /= Interfaces.Unsigned_64'Last
    then
      self.focus_revision := self.focus_revision + 1;
    end if;
    ensure_pointer_authority_locked (self);
    if Pointer_Capture.phase_locked (self.pointer_authority) = Pointer_Capture.Quarantined then
      -- Logical admission remains permanently closed. Structural ownership
      -- cleanup must still be able to detach/destroy this owner without
      -- retrying an ambiguously failed local retirement hook.
      return;
    end if;
    cleanup := self.retired_pointer_context.cleanup;
    Pointer_Capture.invalidate_locked (self.pointer_authority, displaced);
    if displaced /= Pointer_Capture.NO_CLAIM then
      self.retired_pointer_claim := displaced;
    end if;
    self.retired_pointer_context :=
      (target => self'unchecked_access, mode => Retirement_Notification,
       scope => scope, cleanup => cleanup, others => <>);
    Pointer_Capture.observe_locked
      (self.pointer_authority, self.retired_pointer_context.observation, result);
    if result /= Pointer_Capture.Accepted then
      self.retired_pointer_context.mode := Unadmitted;
    end if;
    begin
      self.capture_input_cleanup_locked (self.retired_pointer_context.cleanup);
      self.on_input_retired_locked (scope, repaint_needed);
    exception
      when others =>
        Pointer_Capture.quarantine_locked (self.pointer_authority);
        raise;
    end;
  end invalidate_pointer_local_locked;

  procedure invalidate_pointer_subtree_locked
    (self : in out Object'class; scope : Input_Retirement_Scope := Pointer_Input)
  is
    failed : Boolean := False;
    first_failure : Ada.Exceptions.Exception_Occurrence;

    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_failure, failure);
        failed := True;
      end if;
    end remember;
  begin
    begin
      invalidate_pointer_local_locked (self, scope);
    exception
      when failure : others => remember (failure);
    end;
    for child of self.children loop
      if child /= null then
        declare
          child_token : Lock_Token;
        begin
          child.acquire (child_token);
          begin
            invalidate_pointer_subtree_locked (child.all, scope);
          exception
            when failure : others => remember (failure);
          end;
          release (child_token);
        exception
          when failure : others => remember (failure);
        end;
      end if;
    end loop;
    if failed then
      Ada.Exceptions.Reraise_Occurrence (first_failure);
    end if;
  end invalidate_pointer_subtree_locked;

  function pointer_context_current_locked
    (self : Object'class; context : Pointer_Context) return Boolean
  is
  begin
    if context.target = null or else context.mode = Unadmitted then
      return False;
    elsif context.target.all'address /= self'address then
      raise Program_Error with "Guiyom.Widget: pointer context owner mismatch";
    elsif self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
      return False;
    elsif context.mode /= Retirement_Notification and then
      not self.enabled
    then
      return False;
    end if;

    case context.mode is
      when Press_Action | Held_Motion =>
        return Pointer_Capture.held_locked
          (self.pointer_authority, context.claim);
      when Release_Action =>
        return Pointer_Capture.closing_locked
          (self.pointer_authority, context.claim);
      when Passive_Observation | Retirement_Notification | Completed_Release =>
        return Pointer_Capture.observation_current_locked
          (self.pointer_authority, context.observation);
      when Unadmitted | Observer_Only | Exhausted_Observation =>
        return False;
    end case;
  end pointer_context_current_locked;

  procedure capture_pointer_observation_locked
    (self : in out Object'class; context : out Pointer_Context)
  is
    result : Pointer_Capture.Outcome;
  begin
    ensure_pointer_authority_locked (self);
    context := (target => self'unchecked_access,
                mode => Passive_Observation, others => <>);
    Pointer_Capture.observe_locked
      (self.pointer_authority, context.observation, result);
    if result = Pointer_Capture.Limit_Exceeded then
      -- No later press can be admitted in this terminal Idle state. Physical
      -- reset can still clear local state and drain exact retained ownership.
      context.mode := Exhausted_Observation;
    elsif result /= Pointer_Capture.Accepted then
      raise Program_Error with "Guiyom.Widget: invalid pointer observation";
    end if;
  end capture_pointer_observation_locked;

  procedure acquire_pointer_context
    (self : in out Object'class; context : Pointer_Context;
     lease : out Lock_Token; current : out Boolean)
  is
  begin
    self.acquire (lease);
    begin
      current := pointer_context_current_locked (self, context);
    exception
      when others =>
        release (lease);
        raise;
    end;
    if not current then
      release (lease);
    end if;
  end acquire_pointer_context;

  procedure dispatch_event_core
    (self           : in out Object'class;
     ev_id          : Guiyom.Events.Event_Type;
     ev             : access constant Guiyom.Events.Event;
     context        : in out Pointer_Context;
     reserved       : Boolean := False;
     focus_current  : access function return Boolean := null;
     prepared_focus : access Focus_Effects := null;
     focus_boundary : Widget_Access := null;
     consumed : access Boolean := null);

  procedure take_pointer_route_locked
    (self : in out Object'class; route : in out Retired_Pointer_Route)
  is
  begin
    if route.child /= null then
      raise Program_Error with "Guiyom.Widget: occupied pointer route owner";
    end if;
    route.child := self.captured_widget;
    route.child_claim := self.captured_pointer_claim;
    self.captured_widget := null;
    self.captured_pointer_claim := Pointer_Capture.NO_CLAIM;
    self.captured_owner_claim := Pointer_Capture.NO_CLAIM;
  end take_pointer_route_locked;

  procedure release_pointer_route (route : in out Retired_Pointer_Route) is
    child : constant Widget_Access := route.child;
  begin
    route.child := null;
    route.child_claim := Pointer_Capture.NO_CLAIM;
    if child /= null then
      release_live (child);
    end if;
  end release_pointer_route;

  procedure drain_pointer_retirement
    (route : in out Retired_Pointer_Route;
     ev : access constant Guiyom.Events.Event)
  is
    child_context : Pointer_Context :=
      (target => route.child, claim => route.child_claim,
       mode => Held_Motion, others => <>);
  begin
    if route.child = null then
      return;
    end if;
    begin
      dispatch_event_core (route.child.all, ev.kind, ev, child_context);
    exception
      when failure : others =>
        declare
          saved : Ada.Exceptions.Exception_Occurrence;
        begin
          Ada.Exceptions.Save_Occurrence (saved, failure);
          begin
            release_pointer_route (route);
          exception
            when others => null;
          end;
          Ada.Exceptions.Reraise_Occurrence (saved);
        end;
    end;
    release_pointer_route (route);
  end drain_pointer_retirement;

  procedure prepare_input_retirement_locked
    (self : in out Object'class; scope : Input_Retirement_Scope;
     context : in out Pointer_Context; route : in out Retired_Pointer_Route;
     repaint_needed : in out Boolean)
  is
    admitted : Boolean := context.mode = Unadmitted;
    displaced : Pointer_Capture.Claim;
    result : Pointer_Capture.Outcome;
  begin
    ensure_pointer_authority_locked (self);
    if not admitted then
      if context.mode = Exhausted_Observation and then
        context.target = self'unchecked_access and then
        Pointer_Capture.phase_locked (self.pointer_authority) = Pointer_Capture.Idle and then
        Pointer_Capture.last_epoch_locked (self.pointer_authority) = Pointer_Capture.Epoch'last
      then
        admitted := True;
      elsif context.claim /= Pointer_Capture.NO_CLAIM then
        admitted :=
          Pointer_Capture.held_locked (self.pointer_authority, context.claim)
          or else Pointer_Capture.closing_locked
            (self.pointer_authority, context.claim)
          or else Pointer_Capture.completed_locked
            (self.pointer_authority, context.claim);
      else
        admitted := pointer_context_current_locked (self, context);
      end if;
    end if;
    if not admitted then
      -- A structural invalidation may have parked this exact retained link.
      -- Its cleanup is still owed, but it grants no new local input authority.
      if scope /= Keyboard_Input and then context.claim /= Pointer_Capture.NO_CLAIM
        and then self.captured_owner_claim = context.claim
      then
        take_pointer_route_locked (self, route);
      end if;
      if scope /= Keyboard_Input and then
        context.claim /= Pointer_Capture.NO_CLAIM and then
        self.retired_pointer_claim = context.claim
      then
        context := self.retired_pointer_context;
        self.retired_pointer_claim := Pointer_Capture.NO_CLAIM;
        self.retired_pointer_context := NO_POINTER_CONTEXT;
        if not pointer_context_current_locked (self, context) then
          context.mode := Unadmitted;
        end if;
      else
        context := NO_POINTER_CONTEXT;
      end if;
      return;
    end if;

    context.cleanup := self.retired_pointer_context.cleanup;
    self.retired_pointer_context.cleanup := NO_INPUT_CLEANUP;
    if scope /= Keyboard_Input then
      take_pointer_route_locked (self, route);
      self.retired_pointer_claim := Pointer_Capture.NO_CLAIM;
      self.retired_pointer_context := NO_POINTER_CONTEXT;
      Pointer_Capture.invalidate_locked (self.pointer_authority, displaced);
    end if;
    context := (target => self'unchecked_access,
                mode => Retirement_Notification, scope => scope,
                cleanup => context.cleanup, others => <>);
    begin
      self.capture_input_cleanup_locked (context.cleanup);
      self.on_input_retired_locked (scope, repaint_needed);
    exception
      when others =>
        Pointer_Capture.quarantine_locked (self.pointer_authority);
        raise;
    end;
    Pointer_Capture.observe_locked
      (self.pointer_authority, context.observation, result);
    if result /= Pointer_Capture.Accepted then
      context.mode := Unadmitted;
    end if;
  end prepare_input_retirement_locked;

  procedure prepare_input_reset_locked
    (self : in out Object'class; scope : Input_Retirement_Scope;
     context : out Pointer_Context)
  is
    failed : Boolean := False;
    first_error : Ada.Exceptions.Exception_Occurrence;

    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        failed := True;
      end if;
    end remember;

    procedure prepare
      (target : in out Object'class; local_scope : Input_Retirement_Scope;
       required : Pointer_Capture.Claim := Pointer_Capture.NO_CLAIM;
       exact : Boolean := False)
    is
      displaced : Pointer_Capture.Claim;
      result : Pointer_Capture.Outcome;
      repaint_needed : Boolean := False;
      child : Widget_Access;
      child_claim : Pointer_Capture.Claim;
      cleanup : Input_Retirement_Cleanup;
    begin
      ensure_pointer_authority_locked (target);
      if exact and then
        not Pointer_Capture.held_locked (target.pointer_authority, required) and then
        not Pointer_Capture.closing_locked (target.pointer_authority, required) and then
        not Pointer_Capture.completed_locked (target.pointer_authority, required)
      then
        -- An earlier preparation already owns this ticket, or the old routed
        -- claim has been superseded. Neither case may clear newer local state.
        return;
      end if;
      if target.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        return;
      end if;
      child := target.captured_widget;
      child_claim := target.captured_pointer_claim;
      if Pointer_Capture.phase_locked (target.pointer_authority) /=
        Pointer_Capture.Quarantined
      then
        cleanup := target.retired_pointer_context.cleanup;
        Pointer_Capture.invalidate_locked (target.pointer_authority, displaced);
        if displaced /= Pointer_Capture.NO_CLAIM then
          target.retired_pointer_claim := displaced;
        elsif exact then
          target.retired_pointer_claim := required;
        end if;
        target.retired_pointer_context :=
          (target => target'unchecked_access, mode => Retirement_Notification,
           scope => local_scope, cleanup => cleanup, others => <>);
        Pointer_Capture.observe_locked
          (target.pointer_authority, target.retired_pointer_context.observation, result);
        if result /= Pointer_Capture.Accepted then
          target.retired_pointer_context.mode := Unadmitted;
        end if;
        begin
          target.capture_input_cleanup_locked (target.retired_pointer_context.cleanup);
          target.on_input_retired_locked (local_scope, repaint_needed);
          target.retired_pointer_context.repaint_needed := repaint_needed;
        exception
          when failure : others =>
            Pointer_Capture.quarantine_locked (target.pointer_authority);
            remember (failure);
        end;
      end if;
      if child /= null then
        declare
          child_token : Lock_Token;
        begin
          child.acquire (child_token);
          begin
            prepare (child.all, Pointer_Input, child_claim, exact => True);
          exception
            when failure : others => remember (failure);
          end;
          release (child_token);
        exception
          when failure : others => remember (failure);
        end;
      end if;
    end prepare;
  begin
    prepare (self, scope);
    context := self.retired_pointer_context;
    if failed then Ada.Exceptions.Reraise_Occurrence (first_error); end if;
  end prepare_input_reset_locked;

  procedure deliver_prepared_input_reset
    (self : in out Object'class; ev : access constant Guiyom.Events.Event;
     expected : Pointer_Context)
  is
    token : Lock_Token;
    route : Retired_Pointer_Route;
    context : Pointer_Context := expected;
    child_context : Pointer_Context;
    expected_ticket : Pointer_Context := expected;
    actual_ticket : Pointer_Context;
    failed : Boolean := False;
    first_error : Ada.Exceptions.Exception_Occurrence;

    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        failed := True;
      end if;
    end remember;
  begin
    -- expected is a borrowed ticket snapshot, not ownership of its cleanup.
    context.cleanup := NO_INPUT_CLEANUP;
    self.acquire (token);
    begin
      actual_ticket := self.retired_pointer_context;
      -- Cleanup may already have been moved by a reentrant popup publication.
      -- It is independent of notification identity and must not be copied twice.
      actual_ticket.cleanup := NO_INPUT_CLEANUP;
      expected_ticket.cleanup := NO_INPUT_CLEANUP;
      if expected.target /= self'unchecked_access or else
        actual_ticket /= expected_ticket
      then
        release (token);
        return;
      end if;
      if self.captured_widget /= null and then
        self.captured_owner_claim = self.retired_pointer_claim
      then
        take_pointer_route_locked (self, route);
      end if;
      context.cleanup := self.retired_pointer_context.cleanup;
      self.retired_pointer_claim := Pointer_Capture.NO_CLAIM;
      self.retired_pointer_context := NO_POINTER_CONTEXT;
      if not pointer_context_current_locked (self, context) then
        context.mode := Unadmitted;
      end if;
    exception
      when others => release (token); raise;
    end;
    release (token);

    if route.child /= null then
      begin
        route.child.acquire (token);
        begin
          if route.child.retired_pointer_claim = route.child_claim then
            child_context := route.child.retired_pointer_context;
          end if;
        exception
          when others => release (token); raise;
        end;
        release (token);
        if child_context.target /= null then
          deliver_prepared_input_reset (route.child.all, ev, child_context);
        end if;
      exception
        when failure : others => remember (failure);
      end;
      begin
        release_pointer_route (route);
      exception
        when failure : others => remember (failure);
      end;
    end if;
    begin
      settle_context_cleanup (self, context);
    exception
      when failure : others => remember (failure);
    end;
    if context.mode /= Unadmitted then
      begin
        if context.repaint_needed then self.repaint; end if;
        dispatch_event_core (self, ev.kind, ev, context, reserved => True);
      exception
        when failure : others => remember (failure);
      end;
    end if;
    if failed then Ada.Exceptions.Reraise_Occurrence (first_error); end if;
  exception
    when failure : others =>
      declare
        saved : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (saved, failure);
        begin
          settle_context_cleanup (self, context);
        exception
          when others => null;
        end;
        begin
          release_pointer_route (route);
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end deliver_prepared_input_reset;

  procedure prepare_pointer_press
    (self : in out Object'class; ev : access constant Guiyom.Events.Event;
     context : in out Pointer_Context)
  is
    token : Lock_Token;
    result : Pointer_Capture.Outcome;
    displaced : Pointer_Capture.Claim;
    cancel_previous : Boolean;
    cancel_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Cancel, others => <>);
  begin
    self.acquire (token);
    begin
      ensure_pointer_authority_locked (self);
      if context.mode = Exhausted_Observation then
        raise Program_Error with "Guiyom.Widget: pointer epoch exhausted";
      elsif context.mode /= Unadmitted and then
        not pointer_context_current_locked (self, context)
      then
        context := NO_POINTER_CONTEXT;
        release (token);
        return;
      end if;
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
        not self.enabled
      then
        context := NO_POINTER_CONTEXT;
        release (token);
        return;
      end if;
      cancel_previous :=
        Pointer_Capture.current_claim_locked (self.pointer_authority) /=
          Pointer_Capture.NO_CLAIM or else self.captured_widget /= null;
      if Pointer_Capture.phase_locked (self.pointer_authority) =
        Pointer_Capture.Quarantined
      then
        raise Program_Error with "Guiyom.Widget: quarantined pointer input";
      elsif Pointer_Capture.last_epoch_locked (self.pointer_authority) =
        Pointer_Capture.Epoch'last or else
        (cancel_previous and then
         Pointer_Capture.last_epoch_locked (self.pointer_authority) =
           Pointer_Capture.Epoch'last - 1)
      then
        raise Program_Error with "Guiyom.Widget: pointer epoch exhausted";
      end if;
      context := (target => self'unchecked_access,
                  mode => Passive_Observation, others => <>);
      Pointer_Capture.observe_locked
        (self.pointer_authority, context.observation, result);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    if cancel_previous then
      dispatch_event_core
        (self, Guiyom.Events.Mouse_Cancel, cancel_event'access, context);
    end if;
    self.acquire (token);
    begin
      if not pointer_context_current_locked (self, context) or else
        not self.enabled
      then
        context := NO_POINTER_CONTEXT;
      else
        Pointer_Capture.begin_press_locked
          (self.pointer_authority, ev.button.which, context.claim,
           displaced, result);
        if result /= Pointer_Capture.Accepted or else
          displaced /= Pointer_Capture.NO_CLAIM
        then
          raise Program_Error with "Guiyom.Widget: invalid pointer admission";
        end if;
        context.mode := Press_Action;
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
  end prepare_pointer_press;

  procedure dispatch_event
    (self : in out Object'class; ev_id : Guiyom.Events.Event_Type;
     ev : access constant Guiyom.Events.Event)
  is
    context : Pointer_Context;
  begin
    dispatch_event_core (self, ev_id, ev, context);
  end dispatch_event;

  procedure dispatch_qualified_focus_event
    (self           : in out Object'class;
     ev_id          : Guiyom.Events.Event_Type;
     ev             : access constant Guiyom.Events.Event;
     current        : not null access function return Boolean;
     prepared       : access Focus_Effects := null;
     focus_boundary : Widget_Access := null)
  is
    context : Pointer_Context;
  begin
    if ev_id not in Guiyom.Events.Focus_In | Guiyom.Events.Focus_Out then
      raise Program_Error with
        "Guiyom.Widget: non-focus event has focus authority";
    end if;
    dispatch_event_core
      (self, ev_id, ev, context,
       focus_current => current, prepared_focus => prepared,
       focus_boundary => focus_boundary);
  end dispatch_qualified_focus_event;

  procedure dispatch_event_with_context
    (self : in out Object'class; ev_id : Guiyom.Events.Event_Type;
     ev : access constant Guiyom.Events.Event; context : out Pointer_Context;
     expected : Pointer_Context := NO_POINTER_CONTEXT;
     consumed : access Boolean := null)
  is
  begin
    if consumed /= null then consumed.all := False; end if;
    context := expected;
    dispatch_event_core (self, ev_id, ev, context, consumed => consumed);
  end dispatch_event_with_context;

  procedure on_focus_in
    (self : in out Object'class;
     ev   : access constant Guiyom.Events.Event) is
  begin
    dispatch_event (self, Guiyom.Events.Focus_In, ev);
  end on_focus_in;

  procedure on_focus_out
    (self : in out Object'class;
     ev   : access constant Guiyom.Events.Event) is
  begin
    dispatch_event (self, Guiyom.Events.Focus_Out, ev);
  end on_focus_out;

  procedure on_button_press
    (self : in out Object'class;
     ev : access constant Guiyom.Events.Event)
  is
  begin
    dispatch_event (self, Guiyom.Events.Mouse_Button_Press, ev);
  end on_button_press;

  procedure on_button_release
    (self : in out Object'class;
     ev : access constant Guiyom.Events.Event)
  is
  begin
    dispatch_event (self, Guiyom.Events.Mouse_Button_Release, ev);
  end on_button_release;

  procedure on_mouse_motion
    (self : in out Object'class;
     ev : access constant Guiyom.Events.Event)
  is
  begin
    dispatch_event (self, Guiyom.Events.Mouse_Motion, ev);
  end on_mouse_motion;

  procedure on_mouse_enter
    (self : in out Object'class;
     ev : access constant Guiyom.Events.Event)
  is
  begin
    dispatch_event (self, Guiyom.Events.Mouse_Enter, ev);
  end on_mouse_enter;

  procedure on_mouse_leave
    (self : in out Object'class;
     ev : access constant Guiyom.Events.Event)
  is
  begin
    dispatch_event (self, Guiyom.Events.Mouse_Leave, ev);
  end on_mouse_leave;

  procedure on_input_reset
    (self : in out Object'class;
     ev : access constant Guiyom.Events.Event)
  is
  begin
    dispatch_event (self, ev.kind, ev);
  end on_input_reset;

  procedure dispatch_event_core
    (self           : in out Object'class;
     ev_id          : Guiyom.Events.Event_Type;
     ev             : access constant Guiyom.Events.Event;
     context        : in out Pointer_Context;
     reserved       : Boolean := False;
     focus_current  : access function return Boolean := null;
     prepared_focus : access Focus_Effects := null;
     focus_boundary : Widget_Access := null;
     consumed : access Boolean := null)
  is
    function suppress_when_disabled
      (event : Guiyom.Events.Event_Type) return Boolean is
    begin
      case event is
        when Guiyom.Events.Mouse_Button_Press |
             Guiyom.Events.Mouse_Button_Release |
             Guiyom.Events.Mouse_Wheel |
             Guiyom.Events.Mouse_Motion |
             Guiyom.Events.Mouse_Enter |
             Guiyom.Events.Key_Press |
             Guiyom.Events.Key_Release |
             Guiyom.Events.Focus_In =>
          return True;
        when others =>
          return False;
      end case;
    end suppress_when_disabled;

    self_ref   : constant Widget_Access := self'unchecked_access;
    retained   : Boolean := False;
    last_index : Natural;
    item       : Listener_Entry;
    snapshot         : Listener_Snapshot_Vectors.Vector;
    dispatch_entered : Boolean := False;
    token            : Lock_Token;
    route : Retired_Pointer_Route;
    settled_route : Retired_Pointer_Route;
    repaint_needed : Boolean := False;
    result : Pointer_Capture.Outcome;
    expected : Pointer_Capture.Claim;
    local_focus : aliased Focus_Effects;
    focus_effects : constant access Guiyom.Widget.Focus_Effects
                  := (if prepared_focus = null
                      then local_focus'access else prepared_focus);
    focus_event : constant Boolean
                := ev_id in Guiyom.Events.Focus_In | Guiyom.Events.Focus_Out;

    function focus_delivery_allowed return Boolean
    is
      lease : Lock_Token;
      valid : Boolean;
    begin
      if not focus_event then
        return True;
      end if;
      self.acquire (lease);
      begin
        valid :=
          focus_context_current_locked (self, focus_effects.context) and then
          (focus_boundary = null or else lease.target = focus_boundary) and then
          (focus_current = null or else focus_current.all);
      exception
        when others =>
          release (lease);
          raise;
      end;
      release (lease);
      return valid;
    end focus_delivery_allowed;

    pointer_event : constant Boolean :=
      ev_id in Guiyom.Events.Mouse_Button_Press |
        Guiyom.Events.Mouse_Button_Release | Guiyom.Events.Mouse_Motion |
        Guiyom.Events.Mouse_Enter | Guiyom.Events.Mouse_Leave |
        Guiyom.Events.Mouse_Cancel | Guiyom.Events.Key_Cancel |
        Guiyom.Events.Input_Reset;

    procedure settle_release is
    begin
      if context.mode /= Release_Action then
        return;
      end if;
      self.acquire (token);
      begin
        if Pointer_Capture.closing_locked (self.pointer_authority, context.claim) then
          Pointer_Capture.finish_release_locked
            (self.pointer_authority, context.claim, result);
        else
          result := Pointer_Capture.Obsolete_Claim;
        end if;
        if self.captured_owner_claim = context.claim then
          take_pointer_route_locked (self, settled_route);
        end if;
        if result = Pointer_Capture.Accepted then
          context.mode := Completed_Release;
          Pointer_Capture.observe_locked
            (self.pointer_authority, context.observation, result);
          if result /= Pointer_Capture.Accepted then
            context := NO_POINTER_CONTEXT;
          end if;
        else
          context := NO_POINTER_CONTEXT;
        end if;
      exception
        when others =>
          release (token);
          raise;
      end;
      release (token);
      release_pointer_route (settled_route);
    end settle_release;
  begin
    retained := retain_live (self_ref);
    if not retained then
      return;
    end if;

    if ev_id = Guiyom.Events.Mouse_Button_Press and then not reserved then
      prepare_pointer_press (self, ev, context);
    end if;

    self.acquire (token);
    begin
      if not self.enabled and then suppress_when_disabled (ev_id) then
        release (token);
        retained := False;
        release_live (self_ref);
        return;
      end if;

      if focus_event and then prepared_focus = null then
        if preflight_focus_change_locked
          (self, ev_id = Guiyom.Events.Focus_In)
        then
          commit_focus_change_locked
            (self, ev_id = Guiyom.Events.Focus_In,
             self.focus_visible, focus_effects.all);
        end if;
      end if;

      if pointer_event then
        ensure_pointer_authority_locked (self);
        if not reserved and then
          ev_id in Guiyom.Events.Mouse_Button_Release | Guiyom.Events.Mouse_Motion |
            Guiyom.Events.Mouse_Enter | Guiyom.Events.Mouse_Leave and then
          context.mode /= Unadmitted and then
          not pointer_context_current_locked (self, context)
        then
          context := (target => self_ref, mode => Observer_Only, others => <>);
          goto Pointer_Admission_Complete;
        end if;
        case ev_id is
          when Guiyom.Events.Mouse_Button_Press =>
            if not pointer_context_current_locked (self, context) then
              context := NO_POINTER_CONTEXT;
            end if;
          when Guiyom.Events.Mouse_Cancel | Guiyom.Events.Key_Cancel |
               Guiyom.Events.Input_Reset =>
            if not reserved then
              prepare_input_retirement_locked
                (self,
                 (case ev_id is
                   when Guiyom.Events.Mouse_Cancel => Pointer_Input,
                   when Guiyom.Events.Key_Cancel => Keyboard_Input,
                   when others => All_Input),
                 context, route, repaint_needed);
            end if;
          when Guiyom.Events.Mouse_Button_Release =>
            if reserved and then context.mode = Observer_Only then
              if Pointer_Capture.held_locked (self.pointer_authority, context.claim)
                and then self.captured_widget /= null
                and then self.captured_owner_claim = context.claim
                and then retain_live (self.captured_widget)
              then
                route.child := self.captured_widget;
                route.child_claim := self.captured_pointer_claim;
                context.routed_child := route.child;
                context.routed_claim := route.child_claim;
              end if;
            else
            if context.claim /= Pointer_Capture.NO_CLAIM then
              expected := context.claim;
            else
              expected := Pointer_Capture.current_claim_locked
                (self.pointer_authority);
            end if;
            Pointer_Capture.begin_release_locked
              (self.pointer_authority, expected, ev.button.which, result);
            context := (target => self_ref, claim => expected,
                        mode => Observer_Only, others => <>);
            if result = Pointer_Capture.Accepted then
              context.mode := Release_Action;
              context.had_captured_route := self.captured_widget /= null;
              -- Keep the exact persistent capture discoverable while Closing:
              -- a reentrant parent replacement must still retire its child.
              -- This frame owns a separate route retain until it returns.
              if self.captured_widget /= null and then
                self.captured_owner_claim = expected and then
                retain_live (self.captured_widget)
              then
                route.child := self.captured_widget;
                route.child_claim := self.captured_pointer_claim;
              end if;
            elsif result = Pointer_Capture.Unmatched_Button and then
              self.captured_widget /= null and then
              self.captured_owner_claim = expected and then
              retain_live (self.captured_widget)
            then
              route.child := self.captured_widget;
              route.child_claim := self.captured_pointer_claim;
            end if;
            context.routed_child := route.child;
            context.routed_claim := route.child_claim;
            end if;
          when Guiyom.Events.Mouse_Motion =>
            if reserved and then context.mode = Passive_Observation then
              if not pointer_context_current_locked (self, context) then
                context := NO_POINTER_CONTEXT;
              end if;
            elsif context.claim /= Pointer_Capture.NO_CLAIM then
              if Pointer_Capture.held_locked
                (self.pointer_authority, context.claim)
              then
                context.mode := Held_Motion;
              else
                context := NO_POINTER_CONTEXT;
              end if;
            else
              expected := Pointer_Capture.current_claim_locked
                (self.pointer_authority);
              context := (target => self_ref, claim => expected,
                          mode => Held_Motion, others => <>);
              if not Pointer_Capture.held_locked
                (self.pointer_authority, expected)
              then
                context.claim := Pointer_Capture.NO_CLAIM;
                if Pointer_Capture.phase_locked (self.pointer_authority) =
                  Pointer_Capture.Idle
                then
                  context.mode := Passive_Observation;
                  Pointer_Capture.observe_locked
                    (self.pointer_authority, context.observation, result);
                  if result /= Pointer_Capture.Accepted then
                    context := NO_POINTER_CONTEXT;
                  end if;
                else
                  context.mode := Observer_Only;
                end if;
              end if;
            end if;
          when Guiyom.Events.Mouse_Enter | Guiyom.Events.Mouse_Leave =>
            context := (target => self_ref,
                        mode => Passive_Observation, others => <>);
            Pointer_Capture.observe_locked
              (self.pointer_authority, context.observation, result);
            if result /= Pointer_Capture.Accepted then
              context := NO_POINTER_CONTEXT;
            end if;
          when others => null;
        end case;
      end if;

      <<Pointer_Admission_Complete>>
      enter_listener_dispatch (self);
      dispatch_entered := True;
      if self.listeners(ev_id).slots.is_empty then
        last_index := 0;
      else
        last_index := Natural(self.listeners(ev_id).slots.last_index);
      end if;

      if last_index > 0 then
        for i in 1 .. last_index loop
          -- Capture an immutable callback snapshot before invoking user code.
          -- Listener callbacks may add or remove listeners, so the live slot
          -- table must not be traversed while callbacks are executing.
          item := self.listeners(ev_id).slots.element (Positive(i));
          if item.active and then not item.in_free_list then
            snapshot.append (item);
          end if;
        end loop;
      end if;
    exception
      when others =>
        if dispatch_entered then
          begin
            leave_listener_dispatch (self);
            dispatch_entered := False;
          exception
            when others =>
              release (token);
              raise;
          end;
        end if;
        release (token);
        raise;
    end;

    release (token);

    begin
      if ev_id in Guiyom.Events.Mouse_Cancel | Guiyom.Events.Input_Reset then
        drain_pointer_retirement (route, ev);
      end if;
      settle_context_cleanup (self, context);
      if focus_event then self.settle_focus_effects (focus_effects.all); end if;
      if repaint_needed then
        self.repaint;
      end if;
      if pointer_event and then
        (context.mode = Unadmitted or else
         (context.mode = Observer_Only and then ev_id /= Guiyom.Events.Mouse_Button_Release))
      then
        goto Default_Complete;
      end if;
      if not focus_delivery_allowed then
        goto Default_Complete;
      end if;
      case ev_id is
        when Guiyom.Events.Window_Redraw_Needed =>
          self.on_paint;
        when Guiyom.Events.Mouse_Button_Press =>
          self.on_button_press (ev, context);
        when Guiyom.Events.Mouse_Button_Release =>
          if context.had_captured_route or else context.mode = Observer_Only then
            on_button_release (Object (self), ev, context);
          else
            self.on_button_release (ev, context);
          end if;
        when Guiyom.Events.Mouse_Motion =>
          self.on_mouse_motion (ev, context);
        when Guiyom.Events.Mouse_Wheel =>
          self.on_mouse_wheel (ev);
        when Guiyom.Events.Mouse_Enter =>
          self.on_mouse_enter (ev, context);
        when Guiyom.Events.Mouse_Leave =>
          self.on_mouse_leave (ev, context);
        when Guiyom.Events.Mouse_Cancel |
             Guiyom.Events.Key_Cancel |
             Guiyom.Events.Input_Reset =>
          self.on_input_reset (ev, context);
        when Guiyom.Events.Key_Press =>
          if ev = null or else not ev.text_service_consumed then
            self.on_key_press (ev);
          end if;
        when Guiyom.Events.Key_Release =>
          self.on_key_release (ev);
        when Guiyom.Events.Focus_In =>
          self.on_focus_in (ev, focus_effects.context);
        when Guiyom.Events.Focus_Out =>
          self.on_focus_out (ev, focus_effects.context);
        when others => null;
      end case;

      <<Default_Complete>>
      settle_release;
      context.had_captured_route := False;
      context.routed_child := null;
      context.routed_claim := Pointer_Capture.NO_CLAIM;
      release_pointer_route (route);

      for item of snapshot loop
        if not focus_delivery_allowed then
          exit;
        end if;
        if ev_id in Guiyom.Events.Mouse_Cancel | Guiyom.Events.Key_Cancel |
          Guiyom.Events.Input_Reset
        then
          declare
            current : Boolean;
          begin
            acquire_pointer_context (self, context, token, current);
            if not current then
              exit;
            end if;
            release (token);
          end;
        end if;
        if not self.listener_dispatch_allowed or else
           not is_listener_active (self, ev_id, item.id)
        then
          goto Continue_Listener;
        end if;

        case item.kind is
          when Ada_Listener =>
            if item.ada_handler /= null then
              if item.ada_handler
                   (self'unchecked_access, ev, item.user_data)
              then
                if consumed /= null then consumed.all := True; end if;
                exit;
              end if;
            end if;

          when C_Listener =>
            if item.c_handler = null then
              raise Program_Error with
                "Guiyom.Widget: active C listener has a null handler";
            end if;

            if Boolean
                 (item.c_handler
                    (self'address, ev.all'address, item.user_data))
            then
              if consumed /= null then consumed.all := True; end if;
              exit;
            end if;
        end case;

        <<Continue_Listener>>
        null;
      end loop;

    exception
      when others =>
        self.acquire (token);
        begin
          if dispatch_entered then
            leave_listener_dispatch (self);
            dispatch_entered := False;
          end if;
        exception
          when others =>
            release (token);
            raise;
        end;
        release (token);
        raise;
    end;

    self.acquire (token);
    begin
      if dispatch_entered then
        leave_listener_dispatch (self);
        dispatch_entered := False;
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    retained := False;
    release_live (self_ref);
  exception
    when failure : others =>
      declare
        saved : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (saved, failure);
        if focus_event then
          begin
            self.settle_focus_effects (focus_effects.all);
          exception
            when cleanup_failure : others =>
              note_focus_failure
                (focus_effects.failures, Focus_Effects_Cleanup,
                 cleanup_failure);
          end;
        end if;
        begin
          settle_context_cleanup (self, context);
        exception
          when others => null;
        end;
        if context.mode in Press_Action | Release_Action then
          declare
            cancel_event : aliased Guiyom.Events.Event :=
              (kind => Guiyom.Events.Mouse_Cancel, others => <>);
            failed_context : Pointer_Context := context;
          begin
            -- The failed action can retire only its original claim. A
            -- callback-created replacement owns a different claim and route.
            begin
              dispatch_event_core
                (self, Guiyom.Events.Mouse_Cancel, cancel_event'access,
                 failed_context);
            exception
              when others => null;
            end;
            begin
              drain_pointer_retirement (route, cancel_event'access);
            exception
              when others => null;
            end;
          end;
        elsif ev_id in Guiyom.Events.Mouse_Cancel | Guiyom.Events.Input_Reset then
          begin
            drain_pointer_retirement (route, ev);
          exception
            when others => null;
          end;
        end if;
        -- Retain settlement is independent of logical settlement failure.
        begin
          release_pointer_route (settled_route);
        exception
          when others => null;
        end;
        begin
          release_pointer_route (route);
        exception
          when others => null;
        end;
        if retained then
          retained := False;
          begin
            release_live (self_ref);
          exception
            when cleanup_failure : others =>
              if focus_event then
                note_focus_failure
                  (focus_effects.failures, Focus_Hold_Release,
                   cleanup_failure);
              end if;
          end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end dispatch_event_core;

  function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    pragma unreferenced (self, constraints);
  begin
    return (minimum   => (width => 0, height => 0),
            preferred => (width => 0, height => 0));
  end on_measure;

  procedure advance_layout_revision_locked
    (self : in out Object'Class; geometry_changed : Boolean := True) is
  begin
    -- Last is a permanent prepared-admission-closed sentinel.  Saturation
    -- preserves legacy mutation/rollback without wrapping into eligible ABA.
    if self.layout_input_revision < Interfaces.Unsigned_64'Last then
      self.layout_input_revision := self.layout_input_revision + 1;
    end if;
    if geometry_changed and then self in Root_Endpoint'Class then
      root_note_geometry_change (Root_Endpoint'Class(self));
    end if;
  end advance_layout_revision_locked;

  function compose_measure_result
    (intrinsic   : Guiyom.Measure_Result;
     policy      : Guiyom.Size_Policy;
     constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result
  is
    type Axis_Result is record
      minimum   : Guiyom.Extent;
      preferred : Guiyom.Extent;
    end record;

    function apply_size_policy
      (intrinsic_minimum   : Guiyom.Extent;
       intrinsic_preferred : Guiyom.Extent;
       policy              : Guiyom.Axis_Size_Policy)
    return Axis_Result
    is
      minimum   : Guiyom.Extent := intrinsic_minimum;
      preferred : Guiyom.Extent :=
        (if policy.preferred.kind = Guiyom.Finite_Extent
         then policy.preferred.value
         else intrinsic_preferred);
    begin
      if policy.maximum.kind = Guiyom.Finite_Maximum then
        minimum := Guiyom.Extent'min (minimum, policy.maximum.value);
      end if;

      if policy.minimum.kind = Guiyom.Finite_Extent then
        minimum := Guiyom.Extent'max (minimum, policy.minimum.value);

        if policy.maximum.kind = Guiyom.Finite_Maximum then
          minimum := Guiyom.Extent'min (minimum, policy.maximum.value);
        end if;
      end if;

      preferred := Guiyom.Extent'max (preferred, minimum);

      if policy.maximum.kind = Guiyom.Finite_Maximum then
        preferred := Guiyom.Extent'min (preferred, policy.maximum.value);
      end if;

      return (minimum => minimum, preferred => preferred);
    end apply_size_policy;

    function clamp
      (value : Guiyom.Extent;
       axis  : Guiyom.Axis_Constraints)
    return Guiyom.Extent
    is
      result : Guiyom.Extent := Guiyom.Extent'max (value, axis.minimum);
    begin
      if axis.maximum.kind = Guiyom.Finite then
        result := Guiyom.Extent'min (result, axis.maximum.value);
      end if;

      return result;
    end clamp;

    horizontal : Axis_Result;
    vertical   : Axis_Result;
    composed   : Guiyom.Measure_Result;
  begin
    Guiyom.validate (intrinsic);
    horizontal := apply_size_policy
      (intrinsic.minimum.width,
       intrinsic.preferred.width,
       policy.horizontal);
    vertical := apply_size_policy
      (intrinsic.minimum.height,
       intrinsic.preferred.height,
       policy.vertical);

    composed.minimum.width :=
      clamp (horizontal.minimum, constraints.horizontal);
    composed.minimum.height :=
      clamp (vertical.minimum, constraints.vertical);
    composed.preferred.width :=
      clamp (horizontal.preferred, constraints.horizontal);
    composed.preferred.height :=
      clamp (vertical.preferred, constraints.vertical);

    Guiyom.validate (composed);
    return composed;
  end compose_measure_result;

  procedure measure_retained
    (self        : in out Object'class;
     constraints : Guiyom.Measure_Constraints)
  is
    intrinsic : Guiyom.Measure_Result;
    token     : Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.lifecycle_state /=
         Guiyom.Protocol.Widget_Lifecycle.Alive
      then
        raise Program_Error with
          "Guiyom.Widget: measure requires an Alive widget";
      end if;

      intrinsic := self.on_measure (constraints);
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget: widget retired during measurement";
      end if;
      self.measure_result := compose_measure_result
        (intrinsic, self.size_policy, constraints);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
  end measure_retained;

  procedure measure
    (self        : in out Object'class;
     constraints : Guiyom.Measure_Constraints)
  is
    self_ref : constant Widget_Access := self'unchecked_access;
    retained : Boolean := False;
  begin
    Guiyom.validate (constraints);

    retained := retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget: measure requires an Alive widget";
    end if;

    measure_retained (self, constraints);

    retained := False;
    release_live (self_ref);
  exception
    when others =>
      if retained then
        release_live (self_ref);
      end if;
      raise;
  end measure;

  procedure arrange
    (self           : in out Object'class;
     allocated_rect : Guiyom.Rect)
  is
    self_ref : constant Widget_Access := self'unchecked_access;
    retained : Boolean := False;
    token : Lock_Token;
  begin
    if allocated_rect.width < 0 or else allocated_rect.height < 0 then
      raise Constraint_Error with "Guiyom.Widget: negative arranged extent";
    end if;

    retained := retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget: arrange requires an Alive widget";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /=
         Guiyom.Protocol.Widget_Lifecycle.Alive
      then
        raise Program_Error with
          "Guiyom.Widget: arrange requires an Alive widget";
      end if;

      self.on_arrange (allocated_rect);
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget: widget retired during arrangement";
      end if;
      commit_geometry (Object(self), allocated_rect);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    retained := False;
    release_live (self_ref);
  exception
    when others =>
      if retained then
        release_live (self_ref);
      end if;
      raise;
  end arrange;

  procedure draw
    (self  : in out Object'class;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    self_ref : constant Widget_Access := self'unchecked_access;
    retained : Boolean := False;
    token : Lock_Token;
  begin
    retained := retain_live (self_ref);
    if not retained then
      return;
    end if;

    self.acquire (token);
    begin
      self.on_draw (batch);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    retained := False;
    release_live (self_ref);
  exception
    when others =>
      if retained then
        release_live (self_ref);
      end if;
      raise;
  end draw;

  procedure route_child_pointer_event
    (child : Widget_Access;
     ev_id : Guiyom.Events.Event_Type;
     ev    : access constant Guiyom.Events.Event) is
  begin
    if child = null then
      return;
    end if;

    declare
      local_ev : aliased Guiyom.Events.Event := ev.all;
      geometry : constant Guiyom.Rect := child.get_geometry;
    begin
      case ev_id is
        when Guiyom.Events.Mouse_Button_Press |
             Guiyom.Events.Mouse_Button_Release =>
          local_ev.button.x := ev.button.x - geometry.x;
          local_ev.button.y := ev.button.y - geometry.y;

        when Guiyom.Events.Mouse_Motion =>
          local_ev.motion.x := ev.motion.x - geometry.x;
          local_ev.motion.y := ev.motion.y - geometry.y;

        when Guiyom.Events.Mouse_Wheel =>
          local_ev.wheel.x := ev.wheel.x - geometry.x;
          local_ev.wheel.y := ev.wheel.y - geometry.y;

        when others =>
          return;
      end case;

      child.dispatch_event (ev_id, local_ev'access);
    end;
  end route_child_pointer_event;

  procedure route_child_pointer_context
    (child : Widget_Access; ev_id : Guiyom.Events.Event_Type;
     ev : access constant Guiyom.Events.Event;
     context : in out Pointer_Context; reserved : Boolean := False)
  is
    local_ev : aliased Guiyom.Events.Event := ev.all;
    geometry : constant Guiyom.Rect := child.get_geometry;
  begin
    case ev_id is
      when Guiyom.Events.Mouse_Button_Press | Guiyom.Events.Mouse_Button_Release =>
        local_ev.button.x := ev.button.x - geometry.x;
        local_ev.button.y := ev.button.y - geometry.y;
      when Guiyom.Events.Mouse_Motion =>
        local_ev.motion.x := ev.motion.x - geometry.x;
        local_ev.motion.y := ev.motion.y - geometry.y;
      when others =>
        raise Program_Error with "Guiyom.Widget: invalid qualified pointer route";
    end case;
    dispatch_event_core (child.all, ev_id, local_ev'access, context, reserved);
  end route_child_pointer_context;

  procedure on_button_press
    (self : in out Object;
     ev : access constant Guiyom.Events.Event; context : Pointer_Context)
  is
    child : Widget_Access :=
      self.find_child_at_retained (ev.button.x, ev.button.y);
    token, child_token : Lock_Token;
    child_locked : Boolean := False;
    child_context : Pointer_Context;
    route : Retired_Pointer_Route;
    result : Pointer_Capture.Outcome;
    displaced : Pointer_Capture.Claim;
    repaint_needed : Boolean := False;
    notify : Boolean := False;
    published : Boolean := False;
    cancel_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Cancel, others => <>);

    procedure acquire_child is
      shared : Boolean;
    begin
      child.boundary_publication_mutex.lock;
      shared := not child.is_lock_boundary and then
        child.cached_lock_target = token.target and then
        generations_equal (child.cached_lock_generation, token.generation);
      child.boundary_publication_mutex.unlock;
      if not shared then
        child.acquire (child_token);
        child_locked := True;
      end if;
    end acquire_child;

    procedure release_child is
    begin
      if child_locked then
        child_locked := False;
        release (child_token);
      end if;
    end release_child;

    function admissible_locked return Boolean is
    begin
      return pointer_context_current_locked (self, context) and then
        has_child_locked (self, child) and then child.parent = self'unchecked_access
        and then child.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive
        and then not child.reclaim_requested and then child.enabled
        and then child.is_visible;
    end admissible_locked;
  begin
    if child = null then
      return;
    end if;

    self.acquire (token);
    begin
      acquire_child;
      if admissible_locked then
        ensure_pointer_authority_locked (child.all);
        notify := Pointer_Capture.current_claim_locked
          (child.pointer_authority) /= Pointer_Capture.NO_CLAIM
          or else child.captured_widget /= null;
        if Pointer_Capture.phase_locked (child.pointer_authority) =
          Pointer_Capture.Quarantined
        then
          raise Program_Error with "Guiyom.Widget: quarantined child pointer input";
        elsif Pointer_Capture.last_epoch_locked (child.pointer_authority) =
          Pointer_Capture.Epoch'last or else
          (notify and then Pointer_Capture.last_epoch_locked
             (child.pointer_authority) = Pointer_Capture.Epoch'last - 1)
        then
          raise Program_Error with "Guiyom.Widget: child pointer epoch exhausted";
        end if;
        if notify then
          prepare_input_retirement_locked
            (child.all, Pointer_Input, child_context, route, repaint_needed);
        else
          child_context := (target => child, mode => Passive_Observation,
                            others => <>);
          Pointer_Capture.observe_locked
            (child.pointer_authority, child_context.observation, result);
        end if;
      end if;
      release_child;
    exception
      when others =>
        release_child;
        release (token);
        raise;
    end;
    release (token);

    drain_pointer_retirement (route, cancel_event'access);
    if repaint_needed then
      child.repaint;
    end if;
    if notify then
      dispatch_event_core
        (child.all, Guiyom.Events.Mouse_Cancel, cancel_event'access,
         child_context, reserved => True);
      -- The caller hold still covers a child destroyed by an earlier callback.
      settle_context_cleanup (child.all, child_context);
    end if;

    self.acquire (token);
    begin
      acquire_child;
      if admissible_locked and then
        pointer_context_current_locked (child.all, child_context)
      then
        if self.captured_widget /= null then
          raise Program_Error with "Guiyom.Widget: duplicate child pointer route";
        elsif child.active_refs = Natural'last then
          raise Program_Error with "Guiyom.Widget: pointer route retain exhausted";
        end if;
        Pointer_Capture.begin_press_locked
          (child.pointer_authority, ev.button.which, child_context.claim,
           displaced, result);
        if result /= Pointer_Capture.Accepted or else
          displaced /= Pointer_Capture.NO_CLAIM
        then
          raise Program_Error with "Guiyom.Widget: invalid child pointer admission";
        end if;
        child_context.mode := Press_Action;
        -- The existing retained hit is the synchronous route owner; this
        -- second hold belongs to the published captured chain.
        child.active_refs := child.active_refs + 1;
        self.captured_widget := child;
        self.captured_pointer_claim := child_context.claim;
        self.captured_owner_claim := context.claim;
        published := True;
      end if;
      release_child;
    exception
      when others =>
        release_child;
        release (token);
        raise;
    end;
    release (token);

    if published then
      route_child_pointer_context
        (child, Guiyom.Events.Mouse_Button_Press, ev, child_context,
         reserved => True);
    end if;
    declare
      owned : constant Widget_Access := child;
    begin
      child := null;
      release_live (owned);
    end;
  exception
    when failure : others =>
      declare
        saved : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (saved, failure);
        begin
          drain_pointer_retirement (route, cancel_event'access);
        exception
          when others => null;
        end;
        if child /= null then
          begin
            settle_context_cleanup (child.all, child_context);
          exception
            when others => null;
          end;
          declare
            owned : constant Widget_Access := child;
          begin
            child := null;
            begin
              release_live (owned);
            exception
              when others => null;
            end;
          end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end on_button_press;

  procedure on_input_reset
    (self : in out Object;
     ev : access constant Guiyom.Events.Event; context : Pointer_Context)
  is
    pragma Unreferenced (self, ev, context);
  begin
    -- Mandatory logical retirement and captured-chain delivery occur in the
    -- nonvirtual dispatcher, before any overridable outside notification.
    null;
  end on_input_reset;

  procedure on_button_release
    (self : in out Object;
     ev : access constant Guiyom.Events.Event; context : Pointer_Context)
  is
    token : Lock_Token;
    current : Boolean;
    child_context : Pointer_Context :=
      (target => context.routed_child, claim => context.routed_claim,
       mode => (if context.mode = Observer_Only then Observer_Only else Held_Motion),
       others => <>);
  begin
    if context.routed_child /= null then
      self.acquire (token);
      begin
        if context.mode = Observer_Only then
          current := self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
            self.enabled and then context.target = self'unchecked_access and then
            Pointer_Capture.held_locked (self.pointer_authority, context.claim);
        else
          current := context.mode = Release_Action and then
            pointer_context_current_locked (self, context);
        end if;
      exception
        when others => release (token); raise;
      end;
      release (token);
      if not current then return; end if;
      route_child_pointer_context
        (context.routed_child, Guiyom.Events.Mouse_Button_Release, ev,
         child_context, reserved => context.mode = Observer_Only);
    end if;
  end on_button_release;

  procedure on_mouse_motion
    (self : in out Object;
     ev : access constant Guiyom.Events.Event; context : Pointer_Context)
  is
    child : Widget_Access := null;
    child_context : Pointer_Context;
    token : Lock_Token;
    current : Boolean;
  begin
    acquire_pointer_context (self, context, token, current);
    if not current then
      return;
    end if;
    begin
      if self.captured_widget /= null and then
        self.captured_owner_claim = context.claim and then
        retain_live (self.captured_widget)
      then
        child := self.captured_widget;
        child_context := (target => child, claim => self.captured_pointer_claim,
                          mode => Held_Motion, others => <>);
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    if child = null and then context.mode = Passive_Observation then
      child := self.find_child_at_retained (ev.motion.x, ev.motion.y);
      if child /= null then
        self.acquire (token);
        declare
          child_token : Lock_Token;
          shared : Boolean;
          child_locked : Boolean := False;
          result : Pointer_Capture.Outcome;
        begin
          child.boundary_publication_mutex.lock;
          shared := not child.is_lock_boundary and then
            child.cached_lock_target = token.target and then
            generations_equal (child.cached_lock_generation, token.generation);
          child.boundary_publication_mutex.unlock;
          if not shared then
            child.acquire (child_token);
            child_locked := True;
          end if;
          if pointer_context_current_locked (self, context) and then
            has_child_locked (self, child) and then
            child.parent = self'unchecked_access and then
            child.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
            child.enabled and then child.is_visible
          then
            ensure_pointer_authority_locked (child.all);
            if Pointer_Capture.phase_locked (child.pointer_authority) =
              Pointer_Capture.Idle
            then
              child_context := (target => child, mode => Passive_Observation,
                                others => <>);
              Pointer_Capture.observe_locked
                (child.pointer_authority, child_context.observation, result);
              if result /= Pointer_Capture.Accepted then
                child_context := NO_POINTER_CONTEXT;
              end if;
            end if;
          end if;
          if child_locked then
            child_locked := False;
            release (child_token);
          end if;
        exception
          when others =>
            if child_locked then
              release (child_token);
            end if;
            release (token);
            release_live (child);
            raise;
        end;
        release (token);
      end if;
    end if;
    if child = null then
      return;
    end if;
    begin
      if child_context.mode /= Unadmitted then
        route_child_pointer_context
          (child, Guiyom.Events.Mouse_Motion, ev, child_context,
           reserved => child_context.mode = Passive_Observation);
      end if;
    exception
      when failure : others =>
        declare
          saved : Ada.Exceptions.Exception_Occurrence;
        begin
          Ada.Exceptions.Save_Occurrence (saved, failure);
          begin
            release_live (child);
          exception
            when others => null;
          end;
          Ada.Exceptions.Reraise_Occurrence (saved);
        end;
    end;
    release_live (child);
  end on_mouse_motion;

  procedure on_mouse_wheel
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    child : constant Widget_Access
          := self.find_child_at_retained (ev.wheel.x, ev.wheel.y);
  begin
    begin
      route_child_pointer_event (child, Guiyom.Events.Mouse_Wheel, ev);
    exception
      when others =>
        if child /= null then
          release_live (child);
        end if;
        raise;
    end;

    if child /= null then
      release_live (child);
    end if;
  end on_mouse_wheel;

  function find_child_at_retained
    (self : access Object;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord) return Widget_Access
  is
    result : Widget_Access := null;
    token  : Lock_Token;

    -- The parent token already owns the effective LCBS authority for ordinary
    -- descendants.  Check the child publication without taking another
    -- lifetime pin or dropping that authority.
    function shares_held_boundary (child : Widget_Access) return Boolean
    is
      matches : Boolean := False;
    begin
      child.boundary_publication_mutex.lock;
      begin
        matches :=
          not child.is_lock_boundary and then
          child.cached_lock_target = token.target and then
          generations_equal (child.cached_lock_generation, token.generation);
      exception
        when others =>
          child.boundary_publication_mutex.unlock;
          raise;
      end;
      child.boundary_publication_mutex.unlock;
      return matches;
    end shares_held_boundary;

    -- Caller must hold the candidate's effective logical-state boundary.
    -- Claim the live-reference barrier only for the selected candidate.
    function retain_hit_candidate_locked (child : Widget_Access)
    return Boolean is
    begin
      if child.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         child.reclaim_requested or else
         not child.is_visible or else
         not child.hit_test_enabled
      then
        return False;
      end if;

      if x >= child.x and then
         x < child.x + child.width and then
         y >= child.y and then
         y < child.y + child.height
      then
        child.active_refs := child.active_refs + 1;
        return True;
      end if;

      return False;
    end retain_hit_candidate_locked;

    function retain_hit_candidate (child : Widget_Access) return Boolean
    is
      child_token : Lock_Token;
      retained    : Boolean := False;
    begin
      child.acquire (child_token);
      begin
        retained := retain_hit_candidate_locked (child);
      exception
        when others =>
          release (child_token);
          raise;
      end;
      release (child_token);
      return retained;
    end retain_hit_candidate;
  begin
    self.acquire (token);
    begin
      for child of reverse self.children loop
        if child /= null then
          if shares_held_boundary (child) then
            -- Keep the shared Window boundary continuously owned across the
            -- complete scan; do not re-enter the contended boundary per child.
            if retain_hit_candidate_locked (child) then
              result := child;
              exit;
            end if;
          elsif retain_hit_candidate (child) then
            result := child;
            exit;
          end if;
        end if;
      end loop;
    exception
      when others =>
        release (token);
        raise;
    end;

    release (token);

    return result;
  end find_child_at_retained;

  function find_child_at
    (self : access Object'class;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Widget_Access
  is
    result : constant Widget_Access := find_child_at_retained (self, x, y);
  begin
    if result /= null then
      release_live (result);
    end if;

    return result;
  end find_child_at;

  function get_width (self : in out Object'class) return Guiyom.Coord
  is
    result : Guiyom.Coord;
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.width;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end get_width;

  function get_height (self : in out Object'class) return Guiyom.Coord
  is
    result : Guiyom.Coord;
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.height;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end get_height;

  function get_x (self : in out Object'class) return Guiyom.Coord
  is
    result : Guiyom.Coord;
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.x;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end get_x;

  function get_y (self : in out Object'class) return Guiyom.Coord
  is
    result : Guiyom.Coord;
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.y;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end get_y;

  function get_parent_retained (self : in out Object'class) return Widget_Access is
  begin
    return retain_parent_snapshot (self);
  end get_parent_retained;

  function get_parent (self : in out Object'class) return Widget_Access
  is
    result : Widget_Access;
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.parent;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end get_parent;

  function get_geometry (self : in out Object'class) return Guiyom.Rect
  is
    result : Guiyom.Rect;
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := (x      => self.x,
                y      => self.y,
                width  => self.width,
                height => self.height);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end get_geometry;

  procedure get_absolute_position
    (self : in out Object'class;
     x    : out Guiyom.Coord;
     y    : out Guiyom.Coord)
  is
    curr : Widget_Access := self'unchecked_access;
  begin
    x := 0;
    y := 0;
    while curr /= null loop
      declare
        token     : Lock_Token;
        next_curr : Widget_Access := null;
      begin
        curr.acquire (token);
        begin
          if curr.parent /= null and then retain_live (curr.parent) then
            next_curr := curr.parent;
            -- Accumulates local coordinate offsets ascending the widget
            -- hierarchy.  The root window's coordinates are excluded because
            -- they are absolute screen-space positions.
            x := x + curr.x;
            y := y + curr.y;
          end if;
        exception
          when others =>
            if next_curr /= null then
              release_live (next_curr);
            end if;
            release (token);
            raise;
        end;
        release (token);

        if curr /= self'unchecked_access then
          release_live (curr);
        end if;

        curr := next_curr;
      end;
    end loop;
  end get_absolute_position;

  function get_measure_result (self : in out Object'class)
  return Guiyom.Measure_Result
  is
    result : Guiyom.Measure_Result;
    token  : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.measure_result;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end get_measure_result;

  function default_border_policy return Border_Policy is
  begin
    return (display => Border_Visible,
            width => (source => Theme_Border),
            color => (source => Theme_Border));
  end default_border_policy;

  procedure validate (policy : Border_Policy) is
  begin
    if not policy.display'valid or else not policy.width.source'valid or else
       not policy.color.source'valid
    then
      raise Constraint_Error with "Guiyom.Widget: invalid border policy";
    end if;
    if policy.width.source = Explicit_Border and then
       not policy.width.value'valid
    then
      raise Constraint_Error with "Guiyom.Widget: invalid border width";
    end if;
  end validate;

  function resolve_border_width
    (policy        : Border_Policy;
     default_width : Guiyom.Extent) return Guiyom.Extent is
  begin
    if policy.display = Border_None then
      return 0;
    elsif policy.width.source = Explicit_Border then
      return policy.width.value;
    else
      return default_width;
    end if;
  end resolve_border_width;

  function resolve_border_color
    (policy        : Border_Policy;
     default_color : Guiyom.Color_RGBA) return Guiyom.Color_RGBA is
  begin
    return (if policy.color.source = Explicit_Border then policy.color.value
            else default_color);
  end resolve_border_color;

  function border_paint_width
    (policy : Border_Policy;
     width  : Guiyom.Extent) return Guiyom.Extent is
  begin
    return (if policy.display = Border_Visible then width else 0);
  end border_paint_width;

  procedure set_border_policy
    (self   : in out Object'class;
     policy : Border_Policy)
  is
    self_ref : constant Widget_Access := self'unchecked_access;
    retained : Boolean := False;
    changed : Boolean := False;
    layout_changed : Boolean := False;
    token : Lock_Token;
  begin
    validate (policy);
    retained := retain_live (self_ref);
    if not retained then
      raise Program_Error with "Border policy requires an Alive Widget";
    end if;
    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with "Border policy requires an Alive Widget";
      end if;
      if self.border_surface = No_Border_Surface and then
         policy /= default_border_policy
      then
        raise Constraint_Error with "Widget has no declared border surface";
      end if;
      if self.border_policy /= policy then
        advance_layout_revision_locked (self);
        layout_changed := self.border_surface = Inset_Border_Surface and then
          (self.border_policy.width /= policy.width or else
           (self.border_policy.display = Border_None) /=
             (policy.display = Border_None));
        self.border_policy := policy;
        changed := True;
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    if layout_changed then
      self.invalidate_layout;
    elsif changed then
      self.repaint;
    end if;
    retained := False;
    release_live (self_ref);
  exception
    when others =>
      if retained then
        release_live (self_ref);
      end if;
      raise;
  end set_border_policy;

  function get_border_policy (self : in out Object'class) return Border_Policy
  is
    token : Lock_Token;
    result : Border_Policy;
  begin
    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with "Border policy requires an Alive Widget";
      end if;
      result := self.border_policy;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end get_border_policy;

  procedure reset_border_policy (self : in out Object'class) is
  begin
    self.set_border_policy (default_border_policy);
  end reset_border_policy;

  procedure set_size_policy
    (self   : in out Object'class;
     policy : Guiyom.Size_Policy)
  is
    self_ref : constant Widget_Access := self'unchecked_access;
    retained : Boolean := False;
    changed  : Boolean := False;
    token    : Lock_Token;
  begin
    Guiyom.validate (policy);

    retained := retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget: set_size_policy requires an Alive widget";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /=
         Guiyom.Protocol.Widget_Lifecycle.Alive
      then
        raise Program_Error with
          "Guiyom.Widget: set_size_policy requires an Alive widget";
      end if;

      if self.size_policy /= policy then
        advance_layout_revision_locked (self);
        self.size_policy := policy;
        changed          := True;
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    if changed then
      self.invalidate_layout;
    end if;

    retained := False;
    release_live (self_ref);
  exception
    when others =>
      if retained then
        release_live (self_ref);
      end if;
      raise;
  end set_size_policy;

  function get_size_policy (self : in out Object'class) return Guiyom.Size_Policy
  is
    result : Guiyom.Size_Policy;
    token  : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.size_policy;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end get_size_policy;

  procedure clear_size_policy (self : in out Object'class) is
  begin
    self.set_size_policy (Guiyom.DEFAULT_SIZE_POLICY);
  end clear_size_policy;

  function get_handle (self : in out Object'class) return Guiyom.Window_Handle
  is
    result : Guiyom.Window_Handle;
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.handle;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end get_handle;

  function prepared_visibility_locked
    (self : Object'Class;
     boundary : not null Widget_Access;
     generation : Guiyom.Boundary_Lifetime.Generation;
     maximum_ancestors : Natural;
     visible : out Boolean) return Boolean
  is
    use type Guiyom.Boundary_Lifetime.Generation;
    ancestor : Widget_Access := null;
    remaining : Natural := maximum_ancestors;
    folded : Boolean := False;
    shared : Boolean;
  begin
    visible := False;
    if maximum_ancestors > MAX_PREPARED_TREE_NODES or else
      boundary.lock_owner /= Ada.Task_Identification.Current_Task or else
      boundary.lock_count = 0 or else
      boundary.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
      boundary.reclaim_requested or else
      Guiyom.Boundary_Lifetime.current_generation
        (boundary.boundary_lifetime, boundary.all'Address) /= generation or else
      self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
      self.reclaim_requested or else self.is_lock_boundary or else
      self.cached_lock_target /= boundary or else
      self.cached_lock_generation /= generation
    then
      return False;
    end if;
    ancestor := self.parent;
    folded := self.is_visible;
    while ancestor /= boundary loop
      if ancestor = null or else remaining = 0 then return False; end if;
      ancestor.boundary_publication_mutex.lock;
      shared := not ancestor.is_lock_boundary and then
        ancestor.cached_lock_target = boundary and then
        ancestor.cached_lock_generation = generation;
      ancestor.boundary_publication_mutex.unlock;
      -- Never inspect a foreign ancestor's logical state under this LCBS.
      if not shared then return False; end if;
      if ancestor.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
        ancestor.reclaim_requested
      then
        return False;
      end if;
      folded := folded and then ancestor.is_visible;
      ancestor := ancestor.parent;
      remaining := remaining - 1;
    end loop;
    visible := folded;
    return True;
  end prepared_visibility_locked;

  function is_visible (self : in out Object'class) return Boolean
  is
    result : Boolean;
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.is_visible;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end is_visible;

  procedure set_tooltip_text_internal
    (self                      : in out Object'class;
     text                      : String;
     inject_allocation_failure : Boolean)
  is
    self_ref          : constant Widget_Access := self'unchecked_access;
    retained          : Boolean := False;
    token             : Lock_Token;
    candidate         : Tooltip_Text_Access := null;
    previous          : Tooltip_Text_Access := null;
    unchanged         : Boolean := False;
    published         : Boolean := False;
  begin
    if text'length > MAX_TOOLTIP_TEXT_BYTES then
      raise Constraint_Error with
        "Guiyom.Widget: Tooltip text exceeds" &
        Positive'image (MAX_TOOLTIP_TEXT_BYTES) & " UTF-8 bytes";
    end if;

    if Clair.Unicode.UTF8.validate (text) /= Clair.Status.OK then
      raise Constraint_Error with "Guiyom.Widget: invalid Tooltip UTF-8 text";
    end if;

    retained := retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget: set_tooltip_text requires an Alive widget";
    end if;

    -- Equal assignment is a true no-op: check the bounded current value before
    -- allocating a replacement. Concurrent mutation is revalidated below.
    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget: set_tooltip_text requires an Alive widget";
      end if;

      unchanged :=
        (self.tooltip_text = null and then text'length = 0) or else
        (self.tooltip_text /= null and then self.tooltip_text.all = text);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    if unchanged then
      release_live (self_ref);
      retained := False;
      return;
    end if;

    if text'length > 0 then
      if inject_allocation_failure then
        raise Storage_Error with
          "Guiyom.Widget: injected Tooltip text allocation failure";
      end if;
      candidate := new String'(text);
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget: set_tooltip_text requires an Alive widget";
      end if;

      if (self.tooltip_text = null and then candidate = null) or else
         (self.tooltip_text /= null and then candidate /= null and then
          self.tooltip_text.all = candidate.all)
      then
        null;
      else
        if self.tooltip_revision = Tooltip_Text_Revision'last then
          raise Program_Error with
            "Guiyom.Widget: Tooltip text revision exhausted";
        end if;

        previous              := self.tooltip_text;
        self.tooltip_text     := candidate;
        self.tooltip_revision :=
          Tooltip_Text_Revision'succ (self.tooltip_revision);
        candidate             := null;
        published             := True;
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    free_tooltip_text (previous);
    free_tooltip_text (candidate);

    -- Tooltip presentation, when active, is reconciled by the owning Window
    -- through the ordinary durable paint path. Dormant Widgets add no new
    -- routing/registry authority; an unattached repaint simply terminates here.
    if published then
      self.repaint;
    end if;

    release_live (self_ref);
    retained := False;
  exception
    when others =>
      free_tooltip_text (previous);
      free_tooltip_text (candidate);
      if retained then
        release_live (self_ref);
      end if;
      raise;
  end set_tooltip_text_internal;

  procedure set_tooltip_text
    (self : in out Object'class;
     text : String) is
  begin
    set_tooltip_text_internal
      (self                      => self,
       text                      => text,
       inject_allocation_failure => False);
  end set_tooltip_text;

  procedure capture_tooltip_text
    (self     : in out Object'class;
     snapshot : out Tooltip_Text_Snapshot)
  is
    self_ref : constant Widget_Access := self'unchecked_access;
    retained : Boolean := False;
    token    : Lock_Token;
  begin
    snapshot.length := 0;

    retained := retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget: Tooltip snapshot requires an Alive widget";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget: Tooltip snapshot requires an Alive widget";
      end if;

      if self.tooltip_text /= null then
        snapshot.length := self.tooltip_text.all'length;
        if snapshot.length > 0 then
          snapshot.bytes (1 .. snapshot.length) := self.tooltip_text.all;
        end if;
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    release_live (self_ref);
    retained := False;
  exception
    when others =>
      if retained then
        release_live (self_ref);
      end if;
      raise;
  end capture_tooltip_text;

  function is_enabled (self : in out Object'class) return Boolean
  is
    result : Boolean;
    token  : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.enabled;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end is_enabled;

  procedure set_enabled
    (self  : in out Object'class;
     state : Boolean)
  is
    token         : Lock_Token;
    focus_transition : Guiyom.Widget.Focus_Transition;
    self_ref : constant Widget_Access := self'unchecked_access;
    retained : Boolean := False;
    changed       : Boolean := False;
    clear_focus   : Boolean := False;
    context : Pointer_Context;
    route : Retired_Pointer_Route;
    repaint_needed : Boolean := False;
    first_error   : Ada.Exceptions.Exception_Occurrence;
    cleanup_failed : Boolean := False;
    reset_event : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Input_Reset, others => <>);

    procedure remember_failure
      (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not cleanup_failed then
        Ada.Exceptions.save_occurrence (first_error, error);
        cleanup_failed := True;
      end if;
    end remember_failure;

  begin
    retained := retain_live (self_ref);
    if not retained then return; end if;
    self.acquire (token);
    begin
      changed := self.enabled /= state;
      if changed then
        if not state and then
           self.focus_revision /= Interfaces.Unsigned_64'Last
        then
          self.focus_revision := self.focus_revision + 1;
        end if;
        self.enabled := state;
        clear_focus := not state;
        if state then
          invalidate_pointer_local_locked
            (self, Pointer_Input, invalidate_focus_receipt => False);
        else
          begin
            prepare_input_retirement_locked
              (self, All_Input, context, route, repaint_needed);
          exception
            when error : others => remember_failure (error);
          end;
          for child of self.children loop
            if child /= null then
              declare
                child_token : Lock_Token;
              begin
                child.acquire (child_token);
                begin
                  invalidate_pointer_subtree_locked (child.all, Pointer_Input);
                exception
                  when error : others =>
                    remember_failure (error);
                end;
                release (child_token);
              exception
                when error : others => remember_failure (error);
              end;
            end if;
          end loop;
          if clear_focus then
            begin
              redirect_focus_if_within_locked
            (self, self'unchecked_access, null, focus_transition,
             exact_target_only => True);
            exception
              when error : others => remember_failure (error);
            end;
          end if;
        end if;
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    if not changed then
      retained := False;
      release_live (self_ref);
      return;
    end if;

    if not state then
      -- Disable is a cleanup boundary. Preserve the first failure but still
      -- retire transient input and keyboard focus before returning it.
      begin
        drain_pointer_retirement (route, reset_event'access);
        dispatch_event_core
          (self, Guiyom.Events.Input_Reset, reset_event'access, context,
           reserved => True);
        settle_context_cleanup (self, context);
      exception
        when error : others =>
          remember_failure (error);
      end;

      if clear_focus then
        begin
          complete_focus_transition (focus_transition);
        exception
          when error : others =>
            remember_failure (error);
        end;
      end if;
    end if;

    begin
      self.repaint;
    exception
      when error : others =>
        remember_failure (error);
    end;

    if cleanup_failed then
      Ada.Exceptions.reraise_occurrence (first_error);
    end if;
    retained := False;
    release_live (self_ref);
  exception
    when failure : others =>
      declare
        saved : Ada.Exceptions.Exception_Occurrence;
      begin
        if cleanup_failed then
          Ada.Exceptions.Save_Occurrence (saved, first_error);
        else
          Ada.Exceptions.Save_Occurrence (saved, failure);
        end if;
        complete_focus_transition (focus_transition, suppress_failure => True);
        begin
          settle_context_cleanup (self, context);
        exception
          when others => null;
        end;
        begin
          drain_pointer_retirement (route, reset_event'access);
        exception
          when others => null;
        end;
        begin
          release_pointer_route (route);
        exception
          when others => null;
        end;
        if retained then
          retained := False;
          begin
            release_live (self_ref);
          exception
            when others => null;
          end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end set_enabled;

  procedure set_visible_locked
    (self    : in out Object;
     state   : Boolean;
     changed : out Boolean) is
  begin
    changed := self.is_visible /= state;
    if changed then
      advance_layout_revision_locked (self);
      self.is_visible := state;
      if not state then
        invalidate_pointer_subtree_locked (Object'class(self), Pointer_Input);
      else
        invalidate_pointer_local_locked
          (Object'class(self), Pointer_Input,
           invalidate_focus_receipt => False);
      end if;
    end if;
  end set_visible_locked;

  -- Hiding a Widget invalidates pointer authority for its entire subtree,
  -- but its own retained captured-child route and ancestor routes pointing
  -- at this subtree are separate physical ownership. Retire only that
  -- exact captured chain under its shared effective LCBS boundary.
  -- A different boundary must never be acquired from this descendant.
  -- Route retains are returned after this routine drops its LCBS lease.
  procedure retire_hidden_capture_chain
    (self : in out Object'class)
  is
    token : Lock_Token;
    child : Widget_Access := self'unchecked_access;
    ancestor : Widget_Access;
    captured : Widget_Access;
    owned_routes : Widget_Vectors.Vector;
    failed : Boolean := False;
    first_failure : Ada.Exceptions.Exception_Occurrence;

    procedure remember_failure (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_failure, error);
        failed := True;
      end if;
    end remember_failure;
  begin
    self.acquire (token);
    begin
      -- First drain the captured descendant path of the hidden subtree.
      -- Its input authority was already invalidated by set_visible_locked.
      loop
        captured := child.captured_widget;
        exit when captured = null;
        owned_routes.append (captured);
        child.captured_widget := null;
        child.captured_pointer_claim := Pointer_Capture.NO_CLAIM;
        child.captured_owner_claim := Pointer_Capture.NO_CLAIM;
        exit when
          (if captured.is_lock_boundary
           then captured /= token.target
           else captured.cached_lock_target /= token.target);
        child := captured;
      end loop;

      child := self'unchecked_access;
      loop
        ancestor := child.parent;
        exit when ancestor = null;

        -- A shared LCBS target admits this ancestor as part of the same
        -- serialized topology. Never acquire an unrelated root boundary
        -- while the caller may be arranging a descendant under its own lock.
        exit when
          (if ancestor.is_lock_boundary
           then ancestor /= token.target
           else ancestor.cached_lock_target /= token.target);
        exit when ancestor.captured_widget /= child;

        -- Reserve the release obligation before clearing its unique owner.
        -- An allocation failure leaves the still-owned route untouched.
        owned_routes.append (child);
        ancestor.captured_widget := null;
        ancestor.captured_pointer_claim := Pointer_Capture.NO_CLAIM;
        ancestor.captured_owner_claim := Pointer_Capture.NO_CLAIM;
        begin
          invalidate_pointer_local_locked
            (ancestor.all, Pointer_Input,
             invalidate_focus_receipt => False);
        exception
          when error : others => remember_failure (error);
        end;
        child := ancestor;
      end loop;
    exception
      when error : others => remember_failure (error);
    end;
    release (token);

    -- No LCBS lease owned by this helper is held while returning a retain.
    -- Each pointer was removed from exactly one ancestor route once.
    for route of owned_routes loop
      begin
        release_live (route);
      exception
        when error : others => remember_failure (error);
      end;
    end loop;
    if failed then
      Ada.Exceptions.Reraise_Occurrence (first_failure);
    end if;
  end retire_hidden_capture_chain;

  procedure publish_layout_visibility
    (self : in out Object'Class; state : Boolean;
     expected_boundary : not null Widget_Access)
  is
    token : Lock_Token;
    acquired : Boolean := False;
    changed : Boolean := False;
  begin
    if self in Root_Endpoint'Class or else
       (not expected_boundary.is_lock_boundary and then
        expected_boundary.cached_lock_target /= null) or else
       expected_boundary.lock_count = 0 or else
       expected_boundary.lock_owner /= Ada.Task_Identification.Current_Task
    then
      raise Program_Error with
        "Widget: layout visibility requires a held non-Root_Endpoint child owner";
    end if;
    try_acquire_on_boundary(self, expected_boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Widget: layout visibility child changed boundary";
    end if;
    begin
      set_visible_locked(self, state, changed);
    exception
      when others => release(token); raise;
    end;
    release(token);
    if changed then
      if not state then
        retire_hidden_capture_chain(self);
      end if;
      self.repaint;
    end if;
  end publish_layout_visibility;

  procedure set_visible
    (self  : in out Object'class;
     state : Boolean)
  is
    token   : Lock_Token;
    changed : Boolean := False;
  begin
    if self in Root_Endpoint'class then
      root_set_visible (Root_Endpoint'class(self), state);
      return;
    end if;
    self.acquire (token);
    begin
      set_visible_locked (self, state, changed);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    if changed then
      if not state then
        retire_hidden_capture_chain (self);
      end if;
      self.invalidate_layout;
    end if;
  end set_visible;

  procedure commit_geometry
    (self     : in out Object;
     geometry : Guiyom.Rect) is
  begin
    if geometry.width < 0 or else geometry.height < 0 then
      raise Constraint_Error with "Guiyom.Widget: negative geometry extent";
    end if;

    self.x      := geometry.x;
    self.y      := geometry.y;
    self.width  := geometry.width;
    self.height := geometry.height;
  end commit_geometry;

  procedure set_parent_reference
    (self                : in out Object;
     parent              : Widget_Access;
     detaching           : Boolean;
     captured_to_release : out Widget_Access)
  is
    old_lease : Boundary_Lease;
    new_lease : Boundary_Lease;
    old_parent : Widget_Access := null;
    old_factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    new_factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    old_image_factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    new_image_factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    old_gc_owner : System.Address := System.NULL_ADDRESS;
    new_target : Widget_Access := null;
    new_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    old_active             : Boolean := False;
    new_active             : Boolean := False;
    detached_target_locked : Boolean := False;
    parent_changed         : Boolean := False;
    target_update_started  : Boolean := False;
    rollback_failed        : Boolean := False;
    detach_index           : Natural := 0;
  begin
    captured_to_release := null;
    self.acquire (old_lease);
    old_active        := True;
    old_parent        := self.parent;
    old_factory       := self.text_layout_factory;
    old_image_factory := self.image_resource_factory;
    old_gc_owner      := self.gc_owner;

    begin
      if detaching then
        if parent /= null or else old_parent = null then
          raise Program_Error with
            "Guiyom.Widget: invalid structural detach transition";
        end if;
        detach_index :=
          child_index_locked (old_parent.all, self'unchecked_access);
        if detach_index = 0 then
          raise Program_Error with
            "Guiyom.Widget: detached child has no parent ownership";
        end if;
      end if;

      if parent /= null then
        parent.acquire (new_lease);
        new_active        := True;
        new_factory       := parent.text_layout_factory;
        new_image_factory := parent.image_resource_factory;
        new_target        := new_lease.target;
        new_generation    := new_lease.generation;
      elsif not self.is_lock_boundary then
        new_target     := self'unchecked_access;
        new_generation := Guiyom.Boundary_Lifetime.current_generation
          (self.boundary_lifetime, self'address);

        if old_lease.target /= new_target then
          acquire_lock_target (new_target);
          detached_target_locked := True;
        end if;
      end if;

      -- Failed transitions retain invalidation; terminal revision saturation
      -- closes prepared admission without obstructing legacy rollback.
      advance_layout_revision_locked (self);
      if old_parent /= null then
        advance_layout_revision_locked (old_parent.all);
      end if;
      if parent /= null and then parent /= old_parent then
        advance_layout_revision_locked (parent.all);
      end if;

      self.bind_text_layout_factory (new_factory);
      bind_image_resource_factory_state (Object'class(self), new_image_factory);
      self.parent    := parent;
      parent_changed := True;

      if not self.is_lock_boundary then
        if parent /= null then
          self.set_gc_owner (parent.gc_owner);
        end if;

        target_update_started := True;
        self.update_lock_target (new_target, new_generation);
      end if;

      if detaching then
        -- Both authorities remain held through the parent-side commit. A
        -- failed factory or boundary transition has not touched this ownership.
        old_parent.on_child_detached_locked
          (self'unchecked_access, Positive(detach_index));
        old_parent.children.delete (Positive(detach_index));
        clear_detached_child_references_locked
          (old_parent.all, self'unchecked_access, captured_to_release);
      end if;
      target_update_started := False;
    exception
      when failure : others =>
        if target_update_started then
          begin
            self.update_lock_target (old_lease.target, old_lease.generation);
          exception
            when others =>
              rollback_failed := True;
          end;
        end if;

        if parent_changed then
          self.parent := old_parent;
        end if;

        if parent /= null and then not self.is_lock_boundary then
          begin
            self.set_gc_owner (old_gc_owner);
          exception
            when others =>
              rollback_failed := True;
          end;
        end if;

        begin
          bind_image_resource_factory_state (Object'class(self), old_image_factory);
        exception
          when others =>
            rollback_failed := True;
        end;

        begin
          self.bind_text_layout_factory (old_factory);
        exception
          when others =>
            rollback_failed := True;
        end;

        if new_active then
          begin
            release (new_lease);
          exception
            when others =>
              rollback_failed := True;
          end;
          new_active := False;
        end if;

        if detached_target_locked then
          begin
            release_lock_target (new_target);
          exception
            when others =>
              rollback_failed := True;
          end;
          detached_target_locked := False;
        end if;

        if old_active then
          begin
            release (old_lease);
          exception
            when others =>
              rollback_failed := True;
          end;
          old_active := False;
        end if;

        if rollback_failed then
          Ada.Exceptions.raise_exception
            (Ada.Exceptions.exception_identity (failure),
             "Guiyom.Widget: parent transition rollback failed; primary=" &
             Ada.Exceptions.exception_name (failure));
        end if;
        raise;
    end;

    if new_active then
      release (new_lease);
    end if;

    if detached_target_locked then
      release_lock_target (new_target);
    end if;

    release (old_lease);
  end set_parent_reference;

  procedure set_parent_reference
    (self   : in out Object;
     parent : Widget_Access)
  is
    ignored : Widget_Access;
  begin
    set_parent_reference (self, parent, False, ignored);
  end set_parent_reference;

  procedure set_gc_owner
    (self  : in out Object;
     owner : System.Address) is
  begin
    self.gc_owner := owner;

    for child of self.children loop
      if child /= null and then not child.is_lock_boundary then
        Object(child.all).set_gc_owner (owner);
      end if;
    end loop;
  end set_gc_owner;

  function child_index_locked
    (self  : Object'class;
     child : Widget_Access) return Natural is
  begin
    if child = null or else self.children.is_empty then
      return 0;
    end if;

    -- Parent teardown removes the exact last child repeatedly. Resolve that
    -- owned identity in constant time; never dereference the borrowed operand
    -- or infer membership from its parent link. Other cases keep first-match
    -- search and all existing detachment/rollback work.
    if self.children.last_element = child then
      return Natural(self.children.last_index);
    end if;

    for index in self.children.first_index .. self.children.last_index loop
      if self.children.element (index) = child then
        return Natural(index);
      end if;
    end loop;

    return 0;
  end child_index_locked;

  function has_child_locked
    (self  : Object'class;
     child : Widget_Access) return Boolean is
  begin
    return child_index_locked (self, child) /= 0;
  end has_child_locked;

  procedure attach_child_locked
    (self  : in out Object'class;
     child : Widget_Access)
  is
    self_ptr : constant Widget_Access := self'unchecked_access;
    index    : Positive;
  begin
    if child = null or else has_child_locked (self, child) then
      return;
    end if;

    -- Preparation can reenter and change the receiving container.  Admission
    -- must still hold at publication, before any relationship metadata changes.
    self.validate_child_attachment_locked (child);

    advance_layout_revision_locked (self);
    self.children.append (child);
    index := self.children.last_index;

    begin
      self.on_child_attached_locked (child, index);
    exception
      when others =>
        self.children.delete_last;
        raise;
    end;

    begin
      set_parent_reference (Object(child.all), self_ptr);
    exception
      when others =>
        if child.parent = self_ptr then
          set_parent_reference (Object(child.all), null);
        end if;
        self.on_child_detached_locked (child, index);
        self.children.delete_last;
        raise;
    end;
  end attach_child_locked;

  procedure detach_child_locked
    (self                : in out Object'class;
     child               : Widget_Access;
     captured_to_release : out Widget_Access;
     focus_transition    : in out Guiyom.Widget.Focus_Transition;
     focus_fallback      : Widget_Access := null)
  is
    self_ptr : constant Widget_Access := self'unchecked_access;
    index    : Natural;
  begin
    captured_to_release := null;

    if child = null then
      return;
    end if;

    index := child_index_locked (self, child);
    if index /= 0 then
      if child.parent /= self_ptr then
        raise Program_Error with
          "Guiyom.Widget: child ownership has a different parent";
      end if;
      self.prepare_child_detachment_locked (child, Positive(index));
    end if;

    -- Revoke fallible local interaction state before changing either side of
    -- the topology link or moving its retained capture out-parameter.
    if child.parent = self_ptr then
      -- Retire the owner while its exact boundary is still published. A later
      -- topology failure does not roll back this accepted retirement.
      redirect_focus_if_within_locked
        (self, child, focus_fallback, focus_transition);
      child.cancel_temporal_subtree_locked;
    end if;
    if child.parent = self_ptr then
      if index /= 0 then
        set_parent_reference
          (Object(child.all), null, True, captured_to_release);
      else
        -- Window overlays own their relationship outside the base child vector.
        -- Their existing cleanup obligation retains and settles that ownership.
        set_parent_reference (Object(child.all), null);
      end if;
    end if;
  end detach_child_locked;

  procedure clear_detached_child_references_locked
    (self                : in out Object'class;
     child               : Widget_Access;
     captured_to_release : out Widget_Access) is
  begin
    captured_to_release := null;

    if self.captured_widget = child then
      captured_to_release  := self.captured_widget;
      self.captured_widget := null;
      self.captured_pointer_claim := Pointer_Capture.NO_CLAIM;
      self.captured_owner_claim := Pointer_Capture.NO_CLAIM;
    end if;
  end clear_detached_child_references_locked;

  function is_focusable (self : in out Object'class) return Boolean
  is
    result : Boolean;
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.is_focusable;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end is_focusable;

  procedure set_focusable
    (self  : in out Object'class;
     state : Boolean)
  is
    token       : Lock_Token;
    focus_transition : Guiyom.Widget.Focus_Transition;
    changed     : Boolean := False;
    clear_focus : Boolean := False;
  begin
    self.acquire (token);
    begin
      changed := self.is_focusable /= state;
      if changed then
        self.is_focusable := state;
        clear_focus := not state;
        if clear_focus then
          -- Focusability is an admission contract, not only traversal metadata.
          -- Demotion retires current keyboard authority under the same LCBS owner.
          redirect_focus_if_within_locked
            (self, self'unchecked_access, null, focus_transition,
             exact_target_only => True);
        end if;
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    if clear_focus then
      complete_focus_transition (focus_transition);
    end if;
  exception
    when others =>
      complete_focus_transition (focus_transition, suppress_failure => True);
      raise;
  end set_focusable;

  function is_hit_test_enabled (self : in out Object'class) return Boolean
  is
    result     : Boolean;
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.hit_test_enabled;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end is_hit_test_enabled;

  procedure set_hit_test_enabled
    (self  : in out Object'class;
     state : Boolean)
  is
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      self.hit_test_enabled := state;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
  end set_hit_test_enabled;

  function is_focused (self : in out Object'class) return Boolean
  is
    result : Boolean;
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.is_focused;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end is_focused;

  function is_focus_visible (self : in out Object'class) return Boolean
  is
    result : Boolean;
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.focus_visible;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
    return result;
  end is_focus_visible;

  procedure capture_theme
    (self       : in out Object'class;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision)
  is
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Widget: Theme observation requires an Alive widget";
      end if;

      if token.target = null then
        raise Program_Error with
          "Guiyom.Widget: Theme observation has no LCBS boundary";
      end if;

      token.target.all.capture_theme_locked (definition, revision);
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);
  end capture_theme;

  function get_theme (self : in out Object'class) return Guiyom.Theme.Definition
  is
    definition : Guiyom.Theme.Definition;
    revision   : Guiyom.Theme.Revision;
  begin
    self.capture_theme (definition, revision);
    return definition;
  end get_theme;

  function get_window_handle (self : in out Object'class) return Guiyom.Window_Handle
  is
    parent_node : Widget_Access := null;
    result      : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.handle;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    if result = Guiyom.NULL_WINDOW_HANDLE then
      parent_node := retain_parent_snapshot (self);
    end if;

    if result /= Guiyom.NULL_WINDOW_HANDLE then
      return result;
    end if;

    while parent_node /= null loop
      declare
        current     : constant Widget_Access := parent_node;
        next_parent : Widget_Access := null;
      begin
        current.acquire (token);
        begin
          result := current.handle;
        exception
          when others =>
            release (token);
            release_live (current);
            raise;
        end;
        release (token);

        if result = Guiyom.NULL_WINDOW_HANDLE then
          begin
            next_parent := retain_parent_snapshot (Object(current.all));
          exception
            when others =>
              release_live (current);
              raise;
          end;
        end if;

        release_live (current);

        if result /= Guiyom.NULL_WINDOW_HANDLE then
          return result;
        end if;

        parent_node := next_parent;
      end;
    end loop;
    return Guiyom.NULL_WINDOW_HANDLE;
  end get_window_handle;

  -- Traverses up the hierarchy to retrieve the display scale configuration.
  function default_line_height_locked (self : in out Object'class)
    return Guiyom.Coord
  is
    current : Widget_Access := self'unchecked_access;
    height : Guiyom.Coord := 0;
  begin
    -- The caller holds the stable structural boundary. Parent links are
    -- inspected only within that authority; no new lifetime owner is created.
    while current /= null loop
      if current.all in Root_Endpoint'class then
        root_default_line_height (Root_Endpoint'class(current.all), height);
        return height;
      end if;
      current := current.parent;
    end loop;
    return 0;
  end default_line_height_locked;

  function get_scales (self : in out Object'class) return Guiyom.Scale_Set is
  begin
    if self in Root_Endpoint'class then
      return root_get_scales (Root_Endpoint'class(self));
    end if;

    declare
      widget : constant Widget_Access := retain_parent_snapshot (self);
      scale  : Guiyom.Scale_Set;
    begin
      if widget /= null then
        begin
          scale := widget.get_scales;
        exception
          when others =>
            release_live (widget);
            raise;
        end;

        release_live (widget);
        return scale;
      end if;
    end;

    return Guiyom.DEFAULT_SCALE;
  end get_scales;

  function resolve_item_surface
    (width, height : Guiyom.Extent; metrics : Guiyom.Theme.Metrics)
  return Item_Surface_Geometry
  is
    horizontal : constant Guiyom.Extent :=
      Guiyom.Extent'min (metrics.item_inset_horizontal, width / 2);
    vertical : constant Guiyom.Extent :=
      Guiyom.Extent'min (metrics.item_inset_vertical, height / 2);
    w : constant Guiyom.Extent := width - 2 * horizontal;
    h : constant Guiyom.Extent := height - 2 * vertical;
  begin
    return ((Guiyom.Coord(horizontal), Guiyom.Coord(vertical),
             Guiyom.Coord(w), Guiyom.Coord(h)),
            Guiyom.Extent'min
              (metrics.control_corner_radius, Guiyom.Extent'min (w, h) / 2));
  end resolve_item_surface;

  function expand_focus_rectangle
    (target : Guiyom.Rect;
     offset : Guiyom.Extent) return Guiyom.Rect
  is
    width : constant Guiyom.Extent := to_extent (target.width);
    height : constant Guiyom.Extent := to_extent (target.height);
    result : Guiyom.Rect;
  begin
    if width = 0 or else height = 0 then
      return (0, 0, 0, 0);
    end if;

    -- Check before doubling; independent saturation would move the center.
    if offset > (Guiyom.Extent'Last - width) / 2 or else
       offset > (Guiyom.Extent'Last - height) / 2
    then
      raise Constraint_Error with "Focus rectangle extent overflow";
    end if;
    if target.x < Guiyom.Coord'First + offset or else
       target.y < Guiyom.Coord'First + offset
    then
      raise Constraint_Error with "Focus rectangle origin overflow";
    end if;

    result := (x => target.x - offset, y => target.y - offset,
               width => width + offset + offset,
               height => height + offset + offset);
    if result.x > Guiyom.Coord'Last - result.width or else
       result.y > Guiyom.Coord'Last - result.height
    then
      raise Constraint_Error with "Focus rectangle endpoint overflow";
    end if;
    return result;
  end expand_focus_rectangle;

  function button_press_offset
    (state         : Button_Chrome_State;
     relief_extent : Guiyom.Extent;
     scale         : Guiyom.Scale_Set) return Guiyom.Extent
  is
    requested : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent (1, scale.display_scale);
  begin
    if not state.enabled or else not state.pressed then
      return 0;
    end if;
    return Guiyom.Extent'min (requested, relief_extent);
  end button_press_offset;

  function button_content_offset_y
    (state         : Button_Chrome_State;
     relief_extent : Guiyom.Extent;
     scale         : Guiyom.Scale_Set) return Guiyom.Coord is
  begin
    if state.enabled then
      return Guiyom.Coord(button_press_offset (state, relief_extent, scale));
    end if;
    return Guiyom.Coord(relief_extent / 2);
  end button_content_offset_y;

  function button_visual_state
    (state : Button_Chrome_State) return Guiyom.Theme.Visual_State is
  begin
    return
      (if not state.enabled then Guiyom.Theme.Disabled
       elsif state.pressed then Guiyom.Theme.Pressed
       elsif state.hovered then Guiyom.Theme.Hovered
       else Guiyom.Theme.Normal);
  end button_visual_state;

  function button_disabled_content_mask
    (definition : Guiyom.Theme.Definition) return Guiyom.Color_RGBA
  is
    bg : constant Guiyom.Color_RGBA :=
      definition.palette.control_bg(Guiyom.Theme.Disabled);
  begin
    return (red   => bg.red,
            green => bg.green,
            blue  => bg.blue,
            alpha => 128);
  end button_disabled_content_mask;

  procedure append_button_chrome
    (batch      : in out Guiyom.Render_Commands.Batch;
     definition : Guiyom.Theme.Definition;
     scale      : Guiyom.Scale_Set;
     state      : Button_Chrome_State;
     geometry   : Button_Chrome_Geometry;
     border     : Border_Policy := default_border_policy)
  is
    palette : constant Guiyom.Theme.Palette := definition.palette;
    metrics : constant Guiyom.Theme.Metrics := definition.metrics;
    visual_state : constant Guiyom.Theme.Visual_State :=
      button_visual_state (state);

    function darken (channel : Interfaces.Unsigned_8)
    return Interfaces.Unsigned_8 is
    begin
      return Interfaces.Unsigned_8(Natural(channel) * 4 / 5);
    end darken;

    function relief_shadow (color : Guiyom.Color_RGBA) return Guiyom.Color_RGBA is
    begin
      return
        (red   => darken (color.red),
         green => darken (color.green),
         blue  => darken (color.blue),
         alpha => color.alpha);
    end relief_shadow;

    function midpoint
      (left  : Interfaces.Unsigned_8;
       right : Interfaces.Unsigned_8) return Interfaces.Unsigned_8 is
    begin
      return Interfaces.Unsigned_8
        ((Natural(left) + Natural(right)) / 2);
    end midpoint;

    function blend_half
      (left  : Guiyom.Color_RGBA;
       right : Guiyom.Color_RGBA) return Guiyom.Color_RGBA is
    begin
      return
        (red   => midpoint (left.red, right.red),
         green => midpoint (left.green, right.green),
         blue  => midpoint (left.blue, right.blue),
         alpha => midpoint (left.alpha, right.alpha));
    end blend_half;

    function checked_add
      (left, right : Guiyom.Extent) return Guiyom.Extent is
    begin
      if right > Guiyom.Extent'last - left then
        raise Constraint_Error with "Button focus geometry exceeds coordinate range";
      end if;
      return left + right;
    end checked_add;

    function half_ceiling (value : Guiyom.Extent) return Guiyom.Extent is
      (value / 2 + value mod 2);

    disabled_bg : constant Guiyom.Color_RGBA :=
      palette.control_bg(Guiyom.Theme.Disabled);
    bg_color : constant Guiyom.Color_RGBA :=
      palette.control_bg(visual_state);
    border_color : constant Guiyom.Color_RGBA :=
      resolve_border_color
        (border, (if state.enabled then palette.border
                  else blend_half (palette.border, disabled_bg)));
    underlay_color : constant Guiyom.Color_RGBA :=
      relief_shadow (palette.control_bg(Guiyom.Theme.Normal));
    focus_width  : constant Guiyom.Extent := to_extent (geometry.focus_rect.width);
    focus_height : constant Guiyom.Extent := to_extent (geometry.focus_rect.height);
    ring_offset : constant Guiyom.Extent :=
      to_physical_extent (metrics.focus_ring_offset, scale.display_scale);
    requested_ring_stroke : constant Guiyom.Extent :=
      to_physical_extent (metrics.focus_ring_width, scale.display_scale);
    ring_emitted : Boolean := False;
  begin
    if state.enabled and then state.focus_visible and then
       focus_width > 0 and then focus_height > 0 and then
       requested_ring_stroke > 0
    then
      declare
        requested_outset : constant Guiyom.Extent :=
          checked_add (geometry.focus_relief, ring_offset);
        -- Resolve stroke once against the requested ring, before the clearance
        -- correction. The final ring can only grow, so this bound remains valid.
        half_minor : constant Guiyom.Extent :=
          checked_add
            (Guiyom.Extent'min (focus_width, focus_height) / 2,
             requested_outset);
        stroke : constant Guiyom.Extent :=
          Guiyom.Extent'min (requested_ring_stroke, half_minor);
        half_stroke : constant Guiyom.Extent := half_ceiling (stroke);
        max_press : constant Guiyom.Extent := Guiyom.Extent'min
          (to_physical_extent (1, scale.display_scale), geometry.focus_relief);
        -- Odd circular fronts retain integer-radius rounded corners. Their
        -- contour lies less than half a unit outside the ideal circle. Existing
        -- ceil halves cover that excess unless both contributing halves are
        -- integral; reserve one unit only in those cases.
        odd_circle : constant Boolean :=
          focus_width = focus_height and then focus_width mod 2 = 1 and then
          geometry.focus_radius = Float(focus_width) / 2.0;
        relief_allowance : constant Guiyom.Extent :=
          (if odd_circle and then stroke mod 2 = 0 then 1 else 0);
        border_allowance : constant Guiyom.Extent :=
          (if odd_circle and then stroke mod 2 = 0 and then
              geometry.border_width mod 2 = 0 then 1 else 0);
        outset : constant Guiyom.Extent := Guiyom.Extent'max
          (requested_outset,
           Guiyom.Extent'max
             (checked_add
                (checked_add (geometry.focus_relief, half_stroke), relief_allowance),
              checked_add
                (checked_add
                   (checked_add (max_press, half_ceiling (geometry.border_width)),
                    half_stroke),
                 border_allowance)));
        ring_width, ring_height : Guiyom.Extent;
        ring_x, ring_y : Guiyom.Coord;
        radius : Float;
      begin
        if stroke > 0 then
          -- Saturating axes independently would shift the center or turn a
          -- circle into an ellipse. Reject unrepresentable geometry before
          -- appending any chrome; measurement saturation is a separate contract.
          ring_width := checked_add (checked_add (focus_width, outset), outset);
          ring_height := checked_add (checked_add (focus_height, outset), outset);
          if geometry.focus_rect.x < Guiyom.Coord'first + outset or else
             geometry.focus_rect.y < Guiyom.Coord'first + outset
          then
            raise Constraint_Error with "Button focus origin exceeds coordinate range";
          end if;
          ring_x := geometry.focus_rect.x - outset;
          ring_y := geometry.focus_rect.y - outset;
          if ring_x > Guiyom.Coord'last - ring_width or else
             ring_y > Guiyom.Coord'last - ring_height
          then
            raise Constraint_Error with "Button focus endpoint exceeds coordinate range";
          end if;
          -- Preserve circle intent after the final extent conversion. Adding
          -- a small outset to an already rounded large Float radius can lose
          -- a unit even though the integer ring extent is representable.
          if focus_width = focus_height and then
             geometry.focus_radius = Float(focus_width) / 2.0
          then
            radius := Float(ring_width) / 2.0;
          else
            radius := Float'min
              (geometry.focus_radius + Float(outset),
               Float(Guiyom.Extent'min (ring_width, ring_height)) / 2.0);
          end if;
          batch.commands.append
            (Guiyom.Render_Commands.Command'
               (action           => Guiyom.Render_Commands.Round_Rect_Corners,
                rrcx             => ring_x,
                rrcy             => ring_y,
                rrcw             => ring_width,
                rrch             => ring_height,
                rrc_radii        => (others => radius),
                rrc_fill_color   => Guiyom.COLOR_TRANSPARENT,
                rrc_border_color => palette.focus_ring,
                rrc_border_width => stroke));
          ring_emitted := True;
        end if;
      end;
    end if;

    if state.enabled and then not ring_emitted and then
       geometry.relief_rect.width > 0 and then geometry.relief_rect.height > 0
    then
      batch.commands.append
        (Guiyom.Render_Commands.Command'
           (action          => Guiyom.Render_Commands.Round_Rect,
            rrx             => geometry.relief_rect.x,
            rry             => geometry.relief_rect.y,
            rrw             => geometry.relief_rect.width,
            rrh             => geometry.relief_rect.height,
            rr_radius       => Guiyom.Coord(geometry.relief_radius),
            rr_fill_color   => underlay_color,
            rr_border_color => Guiyom.COLOR_TRANSPARENT,
            rr_border_width => 0));
    end if;

    if geometry.front_rect.width > 0 and then geometry.front_rect.height > 0 then
      batch.commands.append
        (Guiyom.Render_Commands.Command'
           (action          => Guiyom.Render_Commands.Inset_Round_Rect,
            rrx             => geometry.front_rect.x,
            rry             => geometry.front_rect.y,
            rrw             => geometry.front_rect.width,
            rrh             => geometry.front_rect.height,
            rr_radius       => Guiyom.Coord(geometry.front_radius),
            rr_fill_color   => bg_color,
            rr_border_color => border_color,
            rr_border_width => Guiyom.Coord
              (border_paint_width (border, geometry.border_width))));
    end if;
  end append_button_chrome;


  procedure request_widget_focus_locked
    (self           : in out Object'class;
     target         : Widget_Access;
     transition     : in out Focus_Transition;
     indicator_policy : Focus_Indicator_Policy := Show_Indicator;
     only_if_current : Boolean := False)
  is
    current : Widget_Access := self'unchecked_access;
  begin
    while current.parent /= null loop
      current := current.parent;
    end loop;

    if current.all in Root_Endpoint'class then
      root_request_widget_focus
        (Root_Endpoint'class(current.all), target, transition,
         indicator_policy,
         only_if_current);
    end if;
  end request_widget_focus_locked;

  procedure redirect_focus_if_within_locked
    (self              : in out Object'class;
     subtree           : Widget_Access;
     fallback          : Widget_Access;
     transition        : in out Focus_Transition;
     exact_target_only : Boolean := False)
  is
    current : Widget_Access := self'unchecked_access;
  begin
    while current.parent /= null loop
      current := current.parent;
    end loop;

    if current.all in Root_Endpoint'class then
      root_redirect_focus_if_within
        (Root_Endpoint'class(current.all), subtree, fallback, transition,
         exact_target_only);
    end if;
  end redirect_focus_if_within_locked;

  procedure reconcile_text_input_focus (self : in out Object'class)
  is
    token    : Lock_Token;
    root     : Widget_Access := null;
    retained : Boolean := False;
  begin
    self.acquire (token);
    begin
      root := token.target;
      if root /= null and then
         root.all in Root_Endpoint'class and then
         retain_live (root)
      then
        retained := True;
      else
        root := null;
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    if root = null then
      return;
    end if;

    begin
      root_reconcile_text_input_focus (Root_Endpoint'class(root.all));
    exception
      when others =>
        if retained then
          release_live (root);
        end if;
        raise;
    end;

    if retained then
      release_live (root);
    end if;
  end reconcile_text_input_focus;

  function retain_parent_snapshot
    (self : in out Object'class;
     allow_destroying_parent : Boolean := False) return Widget_Access
  is
    token        : Lock_Token;
    parent_token : Lock_Token;
    result       : Widget_Access := null;
  begin
    self.acquire (token);
    begin
      if self.parent /= null then
        -- Only teardown can retain an attached Destroying parent. Its
        -- children still block logical completion, but ordinary retain_live
        -- must continue to reject new work. The temporary pin preserves
        -- parent storage until the child commits detach and releases it.
        self.parent.acquire (parent_token);
        begin
          if retain_live_locked
            (self.parent, parent_token,
             allow_destroying_parent => allow_destroying_parent)
          then
            result := self.parent;
          elsif allow_destroying_parent then
            raise Program_Error with
              "Guiyom.Widget: attached parent cannot be retained for detach";
          end if;
        exception
          when others =>
            release (parent_token);
            raise;
        end;
        release (parent_token);
      end if;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    return result;
  end retain_parent_snapshot;

  procedure draw_visible_children
    (self  : in out Object'class;
     batch : in out Guiyom.Render_Commands.Batch;
     clip_to_allocation : Boolean := False)
  is
    snapshot : Widget_Vectors.Vector;
    token : Lock_Token;
  begin
    self.acquire (token);
    begin
      for child of self.children loop
        if child /= null and then retain_live (child) then
          snapshot.append (child);
        end if;
      end loop;
    exception
      when others =>
        release (token);
        raise;
    end;
    release (token);

    begin
      for child of snapshot loop
        if child /= null and then child.is_visible then
          batch.commands.append
            (Guiyom.Render_Commands.Command'(
               action => Guiyom.Render_Commands.Save));

          declare
            geometry : constant Guiyom.Rect := child.get_geometry;
          begin
            batch.commands.append (Guiyom.Render_Commands.Command'(
                                     action => Guiyom.Render_Commands.Translate,
                                     tx     => geometry.x,
                                     ty     => geometry.y));
            if clip_to_allocation then
              batch.commands.append (Guiyom.Render_Commands.Command'(
                action => Guiyom.Render_Commands.Clip_Rect,
                cx => 0, cy => 0,
                cw => geometry.width, ch => geometry.height));
            end if;
          end;

          child.draw (batch);

          batch.commands.append
            (Guiyom.Render_Commands.Command'(
               action => Guiyom.Render_Commands.Restore));
        end if;
      end loop;
    exception
      when others =>
        for child of snapshot loop
          release_live (child);
        end loop;
        raise;
    end;

    for child of snapshot loop
      release_live (child);
    end loop;
  end draw_visible_children;

end Guiyom.Widget;

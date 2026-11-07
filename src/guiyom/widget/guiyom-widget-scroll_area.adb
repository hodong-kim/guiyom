-- ============================================================================
-- guiyom-widget-scroll_area.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;
with Ada.Task_Identification;
with Ada.Exceptions;

with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Widget.Scroll.Prepared;

package body Guiyom.Widget.Scroll_Area is

  use type Ada.Containers.Count_Type;
  use type Ada.Task_Identification.Task_Id;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access;
  use type Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access;
  use type Guiyom.Widget.Scroll_Viewport.Axis_Policy;

  function create
    (horizontal_policy : Scroll_Bar_Policy := Automatic;
     vertical_policy   : Scroll_Bar_Policy := Automatic;
     horizontal_axis   : Guiyom.Widget.Scroll_Viewport.Axis_Policy :=
       Guiyom.Widget.Scroll_Viewport.Scrollable;
     vertical_axis     : Guiyom.Widget.Scroll_Viewport.Axis_Policy :=
       Guiyom.Widget.Scroll_Viewport.Scrollable;
     scroll_bar_spacing : Guiyom.Extent := 0;
     horizontal_track_side_rails : Guiyom.Widget.Scroll_Bar.Track_Side_Rail_Policy :=
       Guiyom.Widget.Scroll_Bar.Both_Side_Rails;
     vertical_track_side_rails : Guiyom.Widget.Scroll_Bar.Track_Side_Rail_Policy :=
       Guiyom.Widget.Scroll_Bar.Both_Side_Rails)
  return Scroll_Area_Access is
  begin
    return create_internal
      (horizontal_policy, vertical_policy, horizontal_axis, vertical_axis,
       scroll_bar_spacing, No_Fault, null,
       horizontal_track_side_rails, vertical_track_side_rails);
  end create;

  function create_internal
    (horizontal_policy : Scroll_Bar_Policy;
     vertical_policy : Scroll_Bar_Policy;
     horizontal_axis : Guiyom.Widget.Scroll_Viewport.Axis_Policy;
     vertical_axis : Guiyom.Widget.Scroll_Viewport.Axis_Policy;
     scroll_bar_spacing : Guiyom.Extent;
     fail_at : Construction_Fault;
     capture : access Fault_Capture;
     horizontal_track_side_rails : Guiyom.Widget.Scroll_Bar.Track_Side_Rail_Policy :=
       Guiyom.Widget.Scroll_Bar.Both_Side_Rails;
     vertical_track_side_rails : Guiyom.Widget.Scroll_Bar.Track_Side_Rail_Policy :=
       Guiyom.Widget.Scroll_Bar.Both_Side_Rails)
  return Scroll_Area_Access
  is
    self : Scroll_Area_Access := null;
    pending : Guiyom.Widget.Widget_Access := null;

    procedure fail_if_requested (stage : Construction_Fault) is
    begin
      if fail_at /= stage then
        return;
      end if;
      -- Retain the exact root/pending participants for the test. A retain is
      -- a storage pin, not an additional owner, so normal teardown proceeds.
      if capture /= null then
        if self /= null then
          if not Guiyom.Widget.retain_live
            (Guiyom.Widget.Widget_Access(self))
          then
            raise Program_Error with "Scroll_Area test root already retired";
          end if;
          capture.area := Guiyom.Widget.Widget_Access(self);
        end if;
        if pending /= null then
          if not Guiyom.Widget.retain_live (pending) then
            raise Program_Error with "Scroll_Area test child already retired";
          end if;
          capture.pending := pending;
        end if;
      end if;
      raise Storage_Error with
        "Guiyom.Scroll_Area: injected construction failure";
    end fail_if_requested;
  begin
    if not horizontal_track_side_rails'valid or else
       not vertical_track_side_rails'valid
    then
      raise Constraint_Error with "Guiyom.Scroll_Area: invalid track side rails";
    end if;
    self := new Object;
    self.horizontal_policy := horizontal_policy;
    self.vertical_policy := vertical_policy;
    self.horizontal_axis := horizontal_axis;
    self.vertical_axis := vertical_axis;
    self.scroll_bar_spacing := scroll_bar_spacing;
    self.set_focusable (False);
    self.set_visible (True);

    pending := Guiyom.Widget.Widget_Access
      (Guiyom.Widget.Scroll_Viewport.create
        (horizontal => horizontal_axis, vertical => vertical_axis));
    fail_if_requested (Pending_Viewport);
    self.add_child (pending);
    fail_if_requested (Adopted_Viewport);
    self.viewport := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access (pending);
    pending := null;

    pending := Guiyom.Widget.Widget_Access
      (Guiyom.Widget.Scroll_Bar.create
        (Guiyom.Widget.Scroll_Bar.Horizontal,
         self.viewport.get_horizontal_scroll_context,
         track_side_rails => horizontal_track_side_rails));
    fail_if_requested (Pending_Horizontal);
    self.add_child (pending);
    fail_if_requested (Adopted_Horizontal);
    self.horizontal_bar := Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access (pending);
    pending := null;
    self.horizontal_bar.set_visible (horizontal_policy = Always);

    pending := Guiyom.Widget.Widget_Access
      (Guiyom.Widget.Scroll_Bar.create
        (Guiyom.Widget.Scroll_Bar.Vertical,
         self.viewport.get_vertical_scroll_context,
         track_side_rails => vertical_track_side_rails));
    fail_if_requested (Pending_Vertical);
    self.add_child (pending);
    fail_if_requested (Adopted_Vertical);
    self.vertical_bar := Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access (pending);
    pending := null;
    self.vertical_bar.set_visible (vertical_policy = Always);

    self.constructing := False;
    return self;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
        secondary : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;

        procedure record_cleanup (error : Ada.Exceptions.Exception_Occurrence)
        is
        begin
          if not cleanup_failed then
            Ada.Exceptions.Save_Occurrence (secondary, error);
            cleanup_failed := True;
          end if;
        end record_cleanup;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        -- Attachment may already have committed before a later operation
        -- failed. Only the root owner destroys an already-adopted child.
        if pending /= null then
          begin
            if pending.get_parent = null then
              Guiyom.Widget.destroy (pending);
            end if;
          exception
            when cleanup : others => record_cleanup (cleanup);
          end;
        end if;
        if self /= null then
          declare
            owner : Guiyom.Widget.Widget_Access :=
              Guiyom.Widget.Widget_Access (self);
          begin
            Guiyom.Widget.destroy (owner);
          exception
            when cleanup : others => record_cleanup (cleanup);
          end;
        end if;
        if cleanup_failed then
          Ada.Exceptions.Raise_Exception
            (Ada.Exceptions.Exception_Identity (primary),
             Ada.Exceptions.Exception_Message (primary) &
             "; Scroll_Area cleanup=" &
             Ada.Exceptions.Exception_Name (secondary));
        end if;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end create_internal;

  procedure require_complete (self : Object) is
  begin
    -- An internal Widget can be directly retired through Widget.destroy or
    -- removed through the ordinary child API. Such a mutation ends the
    -- composite's usable lifetime until its owning Area is itself destroyed.
    if self.viewport = null or else self.horizontal_bar = null or else
       self.vertical_bar = null or else
       Guiyom.Widget.Object(self.viewport.all).lifecycle_state /=
         Guiyom.Protocol.Widget_Lifecycle.Alive or else
       Guiyom.Widget.Object(self.horizontal_bar.all).lifecycle_state /=
         Guiyom.Protocol.Widget_Lifecycle.Alive or else
       Guiyom.Widget.Object(self.vertical_bar.all).lifecycle_state /=
         Guiyom.Protocol.Widget_Lifecycle.Alive
    then
      raise Program_Error with
        "Guiyom.Scroll_Area: required internal child retired";
    end if;
  end require_complete;

  overriding procedure on_child_detached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive)
  is
    pragma unreferenced (index);
  begin
    -- This hook runs at the existing structural LCBS commit, before the
    -- detached child can be reclaimed. No callbacks or cleanup here.
    if self.viewport /= null and then
       child = Guiyom.Widget.Widget_Access(self.viewport)
    then
      self.viewport := null;
    elsif self.horizontal_bar /= null and then
      child = Guiyom.Widget.Widget_Access(self.horizontal_bar)
    then
      self.horizontal_bar := null;
    elsif self.vertical_bar /= null and then
      child = Guiyom.Widget.Widget_Access(self.vertical_bar)
    then
      self.vertical_bar := null;
    end if;
  end on_child_detached_locked;

  overriding procedure validate_child_attachment_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access)
  is
    pragma unreferenced (child);
  begin
    if not self.constructing or else self.children.length >= 3 then
      raise Program_Error with
        "Guiyom.Scroll_Area: internal children cannot be extended";
    end if;
  end validate_child_attachment_locked;

  procedure set_content
    (self : in out Object; content : not null Guiyom.Widget.Widget_Access)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    viewport_ref : Guiyom.Widget.Widget_Access := null;
    self_retained : Boolean := False;
    viewport_retained : Boolean := False;
    token : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
  begin
    -- The Area retain keeps its source alive; the independent viewport retain
    -- closes the parent-finalization race after releasing the Area boundary.
    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with "Guiyom.Scroll_Area: Area is not Alive";
    end if;
    self.acquire (token);
    locked := True;
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
      raise Program_Error with "Guiyom.Scroll_Area: Area is not Alive";
    end if;
    require_complete (self);
    viewport_ref := Guiyom.Widget.Widget_Access (self.viewport);
    viewport_retained := Guiyom.Widget.retain_live (viewport_ref);
    if not viewport_retained then
      raise Program_Error with "Guiyom.Scroll_Area: viewport is not Alive";
    end if;
    locked := False;
    Guiyom.Widget.release (token);

    -- The low-level viewport enforces the one-child invariant under its
    -- effective boundary, including the final staged-attachment commit.
    viewport_ref.add_child (content);

    viewport_retained := False;
    Guiyom.Widget.release_live (viewport_ref);
    self_retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      if locked then
        Guiyom.Widget.release (token);
      end if;
      if viewport_retained then
        Guiyom.Widget.release_live (viewport_ref);
      end if;
      if self_retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end set_content;

  procedure set_scroll_bar_policies
    (self : in out Object;
     horizontal : Scroll_Bar_Policy;
     vertical   : Scroll_Bar_Policy)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    retained : Boolean := False;
    changed : Boolean := False;
    token : Guiyom.Widget.Lock_Token;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with "Guiyom.Scroll_Area: Area is not Alive";
    end if;
    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with "Guiyom.Scroll_Area: Area is not Alive";
      end if;
      require_complete (self);
      changed := self.horizontal_policy /= horizontal or else
                 self.vertical_policy /= vertical;
      if changed then
        self.horizontal_policy := horizontal;
        self.vertical_policy := vertical;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    if changed then
      Guiyom.Widget.Object'class(self).invalidate_layout;
    end if;
    retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end set_scroll_bar_policies;

  function update_offsets_internal
    (self : in out Object;
     target : Guiyom.Widget.Widget_Access;
     only_if_focused : Boolean;
     current : access function return Boolean;
     expected_boundary : Guiyom.Widget.Widget_Access;
     operation : Offset_Operation := Reveal_Target;
     horizontal_pages, vertical_pages : Guiyom.Coord := 0;
     committed : access procedure := null) return Boolean
  is
    package Scroll renames Guiyom.Widget.Scroll;
    package Prepared renames Guiyom.Widget.Scroll.Prepared;
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    viewport_ref, content, cursor : Guiyom.Widget.Widget_Access := null;
    self_hold, target_hold, viewport_hold : Guiyom.Widget.Live_Hold;
    h_lease, v_lease : Scroll.Context_Lease;
    token, target_token : Guiyom.Widget.Lock_Token;
    guard : Prepared.Pair_Guard;
    locked, target_locked, guarded : Boolean := False;
    h_changed, v_changed : Boolean := False;
    accepted : Boolean := False;
    settled : Boolean := False;
    x, y : Long_Long_Integer := 0;
    observation : Prepared.Pair_Observation;

    function reveal_offset
      (origin : Long_Long_Integer; extent : Guiyom.Coord;
       state : Scroll.Snapshot) return Guiyom.Coord
    is
      old : constant Long_Long_Integer := Long_Long_Integer(state.offset);
      span : constant Long_Long_Integer := Long_Long_Integer(state.viewport_extent);
      finish : constant Long_Long_Integer := origin + Long_Long_Integer(extent);
      value : Long_Long_Integer := old;
    begin
      if Long_Long_Integer(extent) >= span or else origin < old then
        value := origin;
      elsif finish > old + span then
        value := finish - span;
      end if;
      return Guiyom.Coord(Long_Long_Integer'max(0,
        Long_Long_Integer'min(Long_Long_Integer(Guiyom.Coord'Last), value)));
    end reveal_offset;

    procedure settle is
      failure : Ada.Exceptions.Exception_Occurrence;
      failed : Boolean := False;
      procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
      begin
        if not failed then
          Ada.Exceptions.Save_Occurrence(failure, error);
          failed := True;
        end if;
      end remember;
    begin
      if settled then return; end if;
      settled := True;
      if guarded then
        guarded := False;
        begin Prepared.release_pair(guard);
        exception when e : others => remember(e); end;
      end if;
      if target_locked then
        target_locked := False;
        begin Guiyom.Widget.release(target_token);
        exception when e : others => remember(e); end;
      end if;
      if locked then
        locked := False;
        begin Guiyom.Widget.release(token);
        exception when e : others => remember(e); end;
      end if;
      if not failed then
        if h_changed then
          h_changed := False;
          begin Prepared.notify(h_lease);
          exception when e : others => remember(e); end;
        end if;
        if v_changed then
          v_changed := False;
          begin Prepared.notify(v_lease);
          exception when e : others => remember(e); end;
        end if;
      end if;
      begin Scroll.release(v_lease);
      exception when e : others => remember(e); end;
      begin Scroll.release(h_lease);
      exception when e : others => remember(e); end;
      begin Guiyom.Widget.release_live_hold(viewport_hold);
      exception when e : others => remember(e); end;
      begin Guiyom.Widget.release_live_hold(target_hold);
      exception when e : others => remember(e); end;
      begin Guiyom.Widget.release_live_hold(self_hold);
      exception when e : others => remember(e); end;
      if failed then Ada.Exceptions.Reraise_Occurrence(failure); end if;
    end settle;
  begin
    if not Guiyom.Widget.retain_live(self_ref) then
      return False;
    end if;
    self_hold.widget := self_ref;
    self.acquire(token);
    locked := True;
    if token.target = null or else token.target.lock_count /= 1 then
      raise Program_Error with "Guiyom.Scroll_Area.ensure_visible requires off-LCBS caller";
    end if;
    if expected_boundary /= null and then token.target /= expected_boundary then
      settle;
      return False;
    end if;
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
      settle;
      return False;
    end if;
    require_complete(self);
    viewport_ref := Guiyom.Widget.Widget_Access(self.viewport);
    if Guiyom.Widget.Object(self.viewport.all).children.length /= 1 then
      settle;
      return False;
    end if;
    content := Guiyom.Widget.Object(self.viewport.all).children.first_element;
    if operation = Reveal_Target then
      if target = null then
        raise Program_Error with "Guiyom.Scroll_Area: missing reveal target";
      end if;
      Guiyom.Widget.try_acquire_on_boundary
        (target.all, token.target, target_token, target_locked);
      if not target_locked then settle; return False; end if;
      if target.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         not target.is_visible or else
         (only_if_focused and then not target.is_focused)
      then
        settle;
        return False;
      end if;
      cursor := target;
      while cursor /= content loop
        if cursor = null or else cursor.lifecycle_state /=
          Guiyom.Protocol.Widget_Lifecycle.Alive or else not cursor.is_visible
        then
          settle;
          return False;
        end if;
        if (cursor.x > 0 and then x > Long_Long_Integer'Last - Long_Long_Integer(cursor.x)) or else
           (cursor.x < 0 and then x < Long_Long_Integer'First - Long_Long_Integer(cursor.x)) or else
           (cursor.y > 0 and then y > Long_Long_Integer'Last - Long_Long_Integer(cursor.y)) or else
           (cursor.y < 0 and then y < Long_Long_Integer'First - Long_Long_Integer(cursor.y))
        then
          settle;
          return False;
        end if;
        x := x + Long_Long_Integer(cursor.x);
        y := y + Long_Long_Integer(cursor.y);
        cursor := cursor.parent;
      end loop;
      if content.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         x < 0 or else y < 0 or else
         not content.is_visible or else not self.is_visible or else
         not viewport_ref.is_visible or else target.width <= 0 or else
         target.height <= 0 or else viewport_ref.width <= 0 or else
         viewport_ref.height <= 0 or else
         target.width > content.width or else target.height > content.height or else
         x > Long_Long_Integer(content.width - target.width) or else
         y > Long_Long_Integer(content.height - target.height)
      then
        settle;
        return False;
      end if;
      Guiyom.Widget.acquire_live_hold_locked(target, target_token, target_hold);
    else
      -- The generic content may be its own boundary. Reuse this invocation's
      -- target lease/hold for the exact content; never inspect a foreign owner.
      Guiyom.Widget.try_acquire_on_boundary
        (content.all, token.target, target_token, target_locked);
      if not target_locked then settle; return False; end if;
      if content.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         not content.is_visible or else not self.is_visible or else
         not viewport_ref.is_visible or else viewport_ref.width <= 0 or else
         viewport_ref.height <= 0
      then
        settle;
        return False;
      end if;
      Guiyom.Widget.acquire_live_hold_locked(content, target_token, target_hold);
    end if;
    Guiyom.Widget.acquire_live_hold_locked(viewport_ref, token, viewport_hold);
    Scroll.acquire(self.viewport.get_horizontal_scroll_context.all, h_lease);
    Scroll.acquire(self.viewport.get_vertical_scroll_context.all, v_lease);
    Prepared.acquire_pair(self.viewport.get_horizontal_scroll_context.all,
      self.viewport.get_vertical_scroll_context.all, guard);
    guarded := True;
    observation := Prepared.observe_pair(guard);
    if observation.horizontal.value.viewport_extent /= viewport_ref.width or else
       observation.vertical.value.viewport_extent /= viewport_ref.height or else
       observation.horizontal.value.content_extent /= content.width or else
       observation.vertical.value.content_extent /= content.height
    then
      settle;
      return False;
    end if;
    -- This is a built-in-only predicate, not an application callback. The root
    -- boundary still excludes changes to the captured presentation authority.
    if current /= null and then not current.all then
      settle;
      return False;
    end if;
    if operation = Reveal_Target then
      Prepared.set_offset_pair
        (guard, reveal_offset(x, target.width, observation.horizontal.value),
         reveal_offset(y, target.height, observation.vertical.value),
         h_changed, v_changed);
      accepted := True;
    else
      Prepared.set_offset_pair
        (guard, Prepared.page_offset(observation.horizontal.value, horizontal_pages),
         Prepared.page_offset(observation.vertical.value, vertical_pages),
         h_changed, v_changed);
      accepted := h_changed or else v_changed;
      -- Publish the admitted page intent in the same transaction, before any
      -- observer can settle an older reveal or admit newer navigation.
      if accepted and then committed /= null then
        committed.all;
      end if;
    end if;
    settle;
    return accepted;
  exception
    when e : others =>
      declare primary : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence(primary, e);
        begin
          settle;
        exception
          when secondary : others =>
            declare
              message : String(1 .. 1_024);
              last : Natural := 0;
              procedure append (value : String; maximum : Natural) is
                count : constant Natural := Natural'min
                  (maximum, Natural'min(value'Length, message'Length - last));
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
                append("; scroll-offset cleanup: ", 32);
                append(Ada.Exceptions.Exception_Name(secondary), 128);
                append(": ", 2);
                append(Ada.Exceptions.Exception_Message(secondary), 256);
              exception
                when others => Ada.Exceptions.Reraise_Occurrence(primary);
              end;
              Ada.Exceptions.Raise_Exception
                (Ada.Exceptions.Exception_Identity(primary), message(1 .. last));
            end;
        end;
        Ada.Exceptions.Reraise_Occurrence(primary);
      end;
  end update_offsets_internal;

  function ensure_visible
    (self : in out Object;
     target : not null Guiyom.Widget.Widget_Access;
     only_if_focused : Boolean := False) return Boolean is
  begin
    return update_offsets_internal(self, target, only_if_focused, null, null);
  end ensure_visible;

  function bar_visible
    (policy : Scroll_Bar_Policy;
     overflows : Boolean) return Boolean is
  begin
    case policy is
      when Automatic => return overflows;
      when Always => return True;
      when Never => return False;
    end case;
  end bar_visible;

  function reserved_strip
    (available : Guiyom.Extent;
     thickness : Guiyom.Extent;
     spacing   : Guiyom.Extent) return Guiyom.Extent
  is
  begin
    return Guiyom.Extent'min
      (available, Guiyom.Widget.saturating_add(thickness, spacing));
  end reserved_strip;

  function constraints_for
    (axis : Guiyom.Widget.Scroll_Viewport.Axis_Policy;
     extent : Guiyom.Extent) return Guiyom.Axis_Constraints
  is
  begin
    return
      (minimum => 0,
       maximum =>
         (if axis = Guiyom.Widget.Scroll_Viewport.Scrollable
          then Guiyom.unbounded_limit
          else Guiyom.finite_limit (extent)));
  end constraints_for;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    scale : constant Guiyom.Scale_Set := self.get_scales;
    thickness : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (self.get_theme.metrics.scroll_bar_extent, scale.display_scale);
    reserve_w : constant Guiyom.Extent :=
      (if self.vertical_policy = Always
       then Guiyom.Widget.saturating_add(thickness, self.scroll_bar_spacing)
       else 0);
    reserve_h : constant Guiyom.Extent :=
      (if self.horizontal_policy = Always
       then Guiyom.Widget.saturating_add(thickness, self.scroll_bar_spacing)
       else 0);
    candidate : Guiyom.Measure_Result;
  begin
    require_complete (self);
    self.viewport.measure
      (Guiyom.Widget.loose_constraints(constraints, reserve_w, reserve_h));
    candidate := self.viewport.get_measure_result;
    candidate.minimum.width :=
      Guiyom.Widget.saturating_add(candidate.minimum.width, reserve_w);
    candidate.minimum.height :=
      Guiyom.Widget.saturating_add(candidate.minimum.height, reserve_h);
    candidate.preferred.width :=
      Guiyom.Widget.saturating_add(candidate.preferred.width, reserve_w);
    candidate.preferred.height :=
      Guiyom.Widget.saturating_add(candidate.preferred.height, reserve_h);
    return candidate;
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    widget : Guiyom.Widget.Object renames Guiyom.Widget.Object(self);
    boundary : constant Guiyom.Widget.Widget_Access :=
      (if widget.is_lock_boundary or else widget.cached_lock_target = null
       then Guiyom.Widget.Widget_Access'(self'Unchecked_Access)
       else widget.cached_lock_target);
    scale : constant Guiyom.Scale_Set := self.get_scales;
    thickness : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (self.get_theme.metrics.scroll_bar_extent, scale.display_scale);
    content : Guiyom.Widget.Widget_Access := null;
    chosen : Boolean := False;
    show_h : Boolean := False;
    show_v : Boolean := False;
    vw : Guiyom.Extent := 0;
    vh : Guiyom.Extent := 0;
    width : constant Guiyom.Extent := Guiyom.Extent(allocated_rect.width);
    height : constant Guiyom.Extent := Guiyom.Extent(allocated_rect.height);

    procedure require_current_complete is
      token : Guiyom.Widget.Lock_Token;
      acquired : Boolean := False;
    begin
      if boundary.lock_count = 0 or else
         boundary.lock_owner /= Ada.Task_Identification.Current_Task
      then
        raise Program_Error with "Scroll_Area: arrangement requires its held boundary";
      end if;
      Guiyom.Widget.try_acquire_on_boundary(self, boundary, token, acquired);
      if not acquired then
        raise Program_Error with "Scroll_Area: arrangement changed owner boundary";
      end if;
      begin
        require_complete(self);
      exception
        when others => Guiyom.Widget.release(token); raise;
      end;
      Guiyom.Widget.release(token);
    end require_current_complete;
  begin
    require_current_complete;
    for child of Guiyom.Widget.Object(self.viewport.all).children loop
      if child.is_visible then
        content := child;
        exit;
      end if;
    end loop;

    -- Evaluate at most four configurations with Measure alone. Do not
    -- publish speculative Scroll.Context geometry with Arrange.
    for bits in 0 .. 3 loop
      declare
        candidate_h : constant Boolean := bits mod 2 = 1;
        candidate_v : constant Boolean := bits / 2 = 1;
        test_w : constant Guiyom.Extent :=
          width - (if candidate_v then
            reserved_strip(width, thickness, self.scroll_bar_spacing) else 0);
        test_h : constant Guiyom.Extent :=
          height - (if candidate_h then
            reserved_strip(height, thickness, self.scroll_bar_spacing) else 0);
        required_h : Boolean;
        required_v : Boolean;
        measured : Guiyom.Measure_Result :=
          (minimum => (0, 0), preferred => (0, 0));
      begin
        if content /= null then
          content.measure
            ((horizontal => constraints_for (self.horizontal_axis, test_w),
              vertical => constraints_for (self.vertical_axis, test_h)));
          measured := content.get_measure_result;
        end if;
        required_h := bar_visible (self.horizontal_policy,
          self.horizontal_axis = Guiyom.Widget.Scroll_Viewport.Scrollable and then
          measured.preferred.width > test_w);
        required_v := bar_visible (self.vertical_policy,
          self.vertical_axis = Guiyom.Widget.Scroll_Viewport.Scrollable and then
          measured.preferred.height > test_h);
        if required_h = candidate_h and then required_v = candidate_v then
          show_h := candidate_h;
          show_v := candidate_v;
          vw := test_w;
          vh := test_h;
          chosen := True;
          exit;
        end if;
      end;
    end loop;
    if not chosen then
      raise Constraint_Error with
        "Guiyom.Scroll_Area: no stable scrollbar visibility configuration";
    end if;

    -- Re-measure and arrange only the selected viewport geometry.
    self.viewport.measure
      ((horizontal => (0, Guiyom.finite_limit (vw)),
        vertical => (0, Guiyom.finite_limit (vh))));
    require_current_complete;
    self.viewport.arrange ((0, 0, vw, vh));

    -- Structural detach clears the corresponding owned pointer before the
    -- child can move or reclaim; no internal child may be substituted.
    -- Revalidate after fallible/virtual viewport work before borrowing bars.
    require_current_complete;
    -- These strips are outputs of this selected arrangement, not inputs to
    -- Area.on_measure. Keep their local/input publication, without feeding
    -- the derived visibility back into the ancestor layout revision.
    Guiyom.Widget.publish_layout_visibility
      (self.horizontal_bar.all, show_h, boundary);
    Guiyom.Widget.publish_layout_visibility
      (self.vertical_bar.all, show_v, boundary);
    if show_h then
      self.horizontal_bar.arrange
        ((x => 0, y => Guiyom.Coord(height - Guiyom.Extent'min(height, thickness)),
          width => vw, height => Guiyom.Extent'min(height, thickness)));
    end if;
    if show_v then
      self.vertical_bar.arrange
        ((x => Guiyom.Coord(width - Guiyom.Extent'min(width, thickness)),
          y => 0, width => Guiyom.Extent'min(width, thickness), height => vh));
    end if;
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
  begin
    require_complete (self);
    self.draw_visible_children (batch);
  end on_draw;
end Guiyom.Widget.Scroll_Area;

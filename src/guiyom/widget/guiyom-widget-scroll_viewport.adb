-- ============================================================================
-- guiyom-widget-scroll_viewport.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Containers;
with Guiyom.Widget.Scroll.Prepared;

package body Guiyom.Widget.Scroll_Viewport is


  -- A viewport presents one content tree. This must be checked both before
  -- a staged attachment and at its final ownership commit.
  overriding procedure validate_child_attachment_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access)
  is
    pragma unreferenced (child);
  begin
    if not self.children.is_empty then
      raise Program_Error with
        "Guiyom.Scroll_Viewport: only one child is permitted";
    end if;
  end validate_child_attachment_locked;

  overriding procedure on_child_attached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive)
  is
    pragma unreferenced (child);
  begin
    if index /= 1 then
      raise Program_Error with
        "Guiyom.Scroll_Viewport: only one child is permitted";
    end if;
    if self.content_projection = Projection_Active then
      self.content_projection := Projection_Retired;
    end if;
  end on_child_attached_locked;

  overriding procedure on_child_detached_locked
    (self : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive)
  is
    pragma unreferenced(child, index);
  begin
    if self.content_projection = Projection_Active then
      self.content_projection := Projection_Retired;
    end if;
  end on_child_detached_locked;

  function child_axis_constraints
    (policy        : Axis_Policy;
     parent        : Guiyom.Axis_Constraints;
     has_viewport  : Boolean;
     last_viewport : Guiyom.Extent)
  return Guiyom.Axis_Constraints
  is
    maximum : Guiyom.Extent_Limit;
  begin
    if policy = Scrollable then
      maximum := Guiyom.unbounded_limit;
    elsif has_viewport and then parent.maximum.kind = Guiyom.Finite then
      maximum := Guiyom.finite_limit
        (Guiyom.Extent'min (parent.maximum.value, last_viewport));
    else
      maximum := parent.maximum;
    end if;

    return (minimum => 0, maximum => maximum);
  end child_axis_constraints;

  function exact_axis_constraints
    (policy : Axis_Policy;
     extent : Guiyom.Extent)
  return Guiyom.Axis_Constraints is
  begin
    return
      (minimum => 0,
       maximum =>
         (if policy = Scrollable
          then Guiyom.unbounded_limit
          else Guiyom.finite_limit (extent)));
  end exact_axis_constraints;

  function same_limit
    (left  : Guiyom.Extent_Limit;
     right : Guiyom.Extent_Limit) return Boolean is
  begin
    if left.kind /= right.kind then
      return False;
    elsif left.kind = Guiyom.Unbounded then
      return True;
    end if;

    return left.value = right.value;
  end same_limit;

  procedure commit_content_measurement
    (self : in out Object; content : Guiyom.Size;
     constraints : Guiyom.Measure_Constraints) is
  begin
    self.content_w := Guiyom.Coord(content.width);
    self.content_h := Guiyom.Coord(content.height);
    self.measured_h_max := constraints.horizontal.maximum;
    self.measured_v_max := constraints.vertical.maximum;
  end commit_content_measurement;

  procedure measure_content
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  is
    child_result : Guiyom.Measure_Result;
    max_child_w  : Guiyom.Extent := 0;
    max_child_h  : Guiyom.Extent := 0;
  begin
    for child of self.children loop
      if child.is_visible then
        child.measure (constraints);
        child_result := child.get_measure_result;
        max_child_w := Guiyom.Extent'max
          (max_child_w, child_result.preferred.width);
        max_child_h := Guiyom.Extent'max
          (max_child_h, child_result.preferred.height);
      end if;
    end loop;

    commit_content_measurement
      (self, (max_child_w, max_child_h), constraints);
  end measure_content;

  function create
    (horizontal : Axis_Policy := Scrollable;
     vertical   : Axis_Policy := Scrollable)
  return Scroll_Viewport_Access
  is
    self : Scroll_Viewport_Access := null;
  begin
    self := new Object;
    self.horizontal_policy := horizontal;
    self.vertical_policy   := vertical;
    self.set_focusable (False);
    self.set_visible (True);
    -- Observe both scroll contexts so offset changes invalidate this view.
    self.v_scroll.attach (Guiyom.Widget.Widget_Access(self));
    self.h_scroll.attach (Guiyom.Widget.Widget_Access(self));
    return self;
  exception
    when others =>
      if self /= null then
        declare
          widget : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(self);
        begin
          Guiyom.Widget.destroy (widget);
          self := null;
        end;
      end if;
      raise;
  end create;

  function get_vertical_scroll_context (self : in out Object)
  return Guiyom.Widget.Scroll.Context_Access is
  begin
    return self.v_scroll'unchecked_access;
  end get_vertical_scroll_context;

  function get_horizontal_scroll_context (self : in out Object)
  return Guiyom.Widget.Scroll.Context_Access is
  begin
    return self.h_scroll'unchecked_access;
  end get_horizontal_scroll_context;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    child_constraints : constant Guiyom.Measure_Constraints :=
      (horizontal => child_axis_constraints
         (self.horizontal_policy, constraints.horizontal,
          self.has_arranged_viewport, self.last_viewport_w),
       vertical => child_axis_constraints
         (self.vertical_policy, constraints.vertical,
          self.has_arranged_viewport, self.last_viewport_h));
    viewport_w : Guiyom.Extent;
    viewport_h : Guiyom.Extent;
  begin
    self.prepared_cache_valid := False;
    self.prepared_measurement_only_valid := False;
    measure_content (self, child_constraints);

    viewport_w := Guiyom.Widget.maximum_or
      (constraints.horizontal, Guiyom.Extent(self.content_w));
    viewport_h := Guiyom.Widget.maximum_or
      (constraints.vertical, Guiyom.Extent(self.content_h));

    return (minimum   => (width => 0, height => 0),
            preferred => (width => viewport_w, height => viewport_h));
  end on_measure;

  function effective_content_extent
    (policy : Axis_Policy; viewport : Guiyom.Coord;
     measured : Guiyom.Extent)
    return Guiyom.Coord is
  begin
    return (if policy = Constrained then viewport
            else Guiyom.Coord(measured));
  end effective_content_extent;

  function clamped_offset
    (original : Guiyom.Extent; viewport, content : Guiyom.Extent)
    return Guiyom.Extent is
  begin
    if content <= viewport then return 0; end if;
    return Guiyom.Extent'min(original, content - viewport);
  end clamped_offset;

  function project_view
    (horizontal_policy, vertical_policy : Axis_Policy;
     allocation : Guiyom.Rect;
     measured_content : Guiyom.Size;
     horizontal, vertical : Guiyom.Widget.Scroll.Snapshot)
     return View_Projection
  is
    result : View_Projection;
    content_w, content_h : Guiyom.Coord;
  begin
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Scroll_Viewport: negative viewport";
    end if;
    content_w := effective_content_extent
      (horizontal_policy, allocation.width,
       measured_content.width);
    content_h := effective_content_extent
      (vertical_policy, allocation.height,
       measured_content.height);

    result.horizontal := horizontal;
    result.horizontal.viewport_extent := Guiyom.Extent(allocation.width);
    result.horizontal.content_extent := Guiyom.Extent(content_w);
    result.horizontal.offset := clamped_offset
      (horizontal.offset, result.horizontal.viewport_extent,
       result.horizontal.content_extent);
    result.vertical := vertical;
    result.vertical.viewport_extent := Guiyom.Extent(allocation.height);
    result.vertical.content_extent := Guiyom.Extent(content_h);
    result.vertical.offset := clamped_offset
      (vertical.offset, result.vertical.viewport_extent,
       result.vertical.content_extent);
    result.content :=
      (x => -Guiyom.Coord(result.horizontal.offset),
       y => -Guiyom.Coord(result.vertical.offset),
       width => content_w, height => content_h);
    result.clip := (0, 0, allocation.width, allocation.height);
    return result;
  end project_view;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    exact_constraints : constant Guiyom.Measure_Constraints :=
      (horizontal => exact_axis_constraints
         (self.horizontal_policy, Guiyom.Extent(allocated_rect.width)),
       vertical => exact_axis_constraints
         (self.vertical_policy, Guiyom.Extent(allocated_rect.height)));
    horizontal_content : Guiyom.Coord;
    vertical_content : Guiyom.Coord;
  begin
    self.prepared_cache_valid := False;
    self.prepared_measurement_only_valid := False;
    if not same_limit
         (self.measured_h_max, exact_constraints.horizontal.maximum)
      or else not same_limit
        (self.measured_v_max, exact_constraints.vertical.maximum)
    then
      measure_content (self, exact_constraints);
    end if;

    self.has_arranged_viewport := True;
    self.last_viewport_w := Guiyom.Extent(allocated_rect.width);
    self.last_viewport_h := Guiyom.Extent(allocated_rect.height);

    horizontal_content := effective_content_extent
      (self.horizontal_policy, allocated_rect.width,
       Guiyom.Extent(self.content_w));
    vertical_content := effective_content_extent
      (self.vertical_policy, allocated_rect.height,
       Guiyom.Extent(self.content_h));

    self.h_scroll.set_geometry
      (viewport_extent => allocated_rect.width,
       content_extent  => horizontal_content);
    self.v_scroll.set_geometry
      (viewport_extent => allocated_rect.height,
       content_extent  => vertical_content);

    declare
      plan : constant View_Projection :=
        project_view
          (self.horizontal_policy, self.vertical_policy, allocated_rect,
           (Guiyom.Extent(self.content_w), Guiyom.Extent(self.content_h)),
           self.h_scroll.get_snapshot, self.v_scroll.get_snapshot);
    begin
      for child of self.children loop
        if child.is_visible then
          child.arrange(plan.content);
        end if;
      end loop;
    end;
  end on_arrange;

  procedure reraise_viewport_failure
    (primary, secondary : Ada.Exceptions.Exception_Occurrence) with No_Return;
  procedure reraise_viewport_failure
    (primary, secondary : Ada.Exceptions.Exception_Occurrence)
  is
    message : String(1 .. 1_024);
    last : Natural := 0;
    procedure append (value : String; maximum : Natural) is
      count : constant Natural :=
        Natural'min(maximum, Natural'min(value'Length, message'Length - last));
    begin
      if count > 0 then
        message(last + 1 .. last + count) := value(value'First .. value'First + count - 1);
        last := last + count;
      end if;
    end append;
  begin
    begin
      append(Ada.Exceptions.Exception_Message(primary), 512);
      append("; viewport cleanup: ", 32);
      append(Ada.Exceptions.Exception_Name(secondary), 128);
      append(": ", 2);
      append(Ada.Exceptions.Exception_Message(secondary), 256);
    exception
      when others => Ada.Exceptions.Reraise_Occurrence(primary);
    end;
    Ada.Exceptions.Raise_Exception
      (Ada.Exceptions.Exception_Identity(primary), message(1 .. last));
  end reraise_viewport_failure;

  procedure draw_projected_content
    (self : in out Object; batch : in out Guiyom.Render_Commands.Batch)
  is
    use type Ada.Containers.Count_Type;
    use type Guiyom.Protocol.Widget_Lifecycle.State;
    child : Guiyom.Widget.Widget_Access := null;
    boundary : constant Guiyom.Widget.Widget_Access :=
      (if self.is_lock_boundary or else self.cached_lock_target = null
       then Guiyom.Widget.Widget_Access'(self'unchecked_access)
       else self.cached_lock_target);
    token : Guiyom.Widget.Lock_Token;
    hold : Guiyom.Widget.Live_Hold;
    locked, settled : Boolean := False;

    procedure settle is
      failure : Ada.Exceptions.Exception_Occurrence;
      failed : Boolean := False;
    begin
      if settled then return; end if;
      settled := True;
      if locked then
        locked := False;
        begin Guiyom.Widget.release(token);
        exception when e : others =>
          Ada.Exceptions.Save_Occurrence(failure, e);
          failed := True;
        end;
      end if;
      begin Guiyom.Widget.release_live_hold(hold);
      exception when e : others =>
        if failed then reraise_viewport_failure(failure, e); end if;
        raise;
      end;
      if failed then Ada.Exceptions.Reraise_Occurrence(failure); end if;
    end settle;
  begin
    -- Widget.draw already holds this viewport's current root LCBS.
    if self.children.length /= 1 then
      raise Program_Error with "Projected viewport lost its sole content";
    end if;
    child := self.children.first_element;
    Guiyom.Widget.try_acquire_on_boundary(child.all, boundary, token, locked);
    if not locked then
      raise Program_Error with "Projected viewport content boundary changed";
    end if;
    if child.parent /= Guiyom.Widget.Widget_Access'(self'unchecked_access) then
      raise Program_Error with "Projected viewport content ownership changed";
    end if;
    if child.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
       child.is_visible
    then
      Guiyom.Widget.acquire_live_hold_locked(child, token, hold);
      locked := False;
      Guiyom.Widget.release(token);
      -- Deliberately omit only the outer content Translate. The child still
      -- enters its normal retain/LCBS draw wrapper and owns row projection.
      child.draw(batch);
    end if;
    settle;
  exception
    when e : others =>
      declare primary : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence(primary, e);
        begin settle;
        exception when cleanup : others => reraise_viewport_failure(primary, cleanup); end;
        Ada.Exceptions.Reraise_Occurrence(primary);
      end;
  end draw_projected_content;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch) is
  begin
    if not self.is_visible then return; end if;
    if self.content_projection = Projection_Retired then
      raise Program_Error with "Viewport content projection retired after topology change";
    end if;

    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action => Guiyom.Render_Commands.Save));

    -- Clip child rendering to the viewport.
    batch.commands.append
      (Guiyom.Render_Commands.Command'(
         action => Guiyom.Render_Commands.Clip_Rect,
         cx     => 0,
         cy     => 0,
         cw     => self.width,
         ch     => self.height));

    if self.content_projection = Projection_Active then
      draw_projected_content(self, batch);
    else
      self.draw_visible_children(batch);
    end if;

    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action => Guiyom.Render_Commands.Restore));
  end on_draw;

  procedure move_manual_wheel
    (self : in out Object; ev : access constant Guiyom.Events.Event)
  is
    package Scroll renames Guiyom.Widget.Scroll;
    package Prepared renames Guiyom.Widget.Scroll.Prepared;
    use type Guiyom.Protocol.Widget_Lifecycle.State;
    source : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    hold : Guiyom.Widget.Live_Hold;
    token : Guiyom.Widget.Lock_Token;
    h_lease, v_lease : Scroll.Context_Lease;
    guard : Prepared.Pair_Guard;
    observation : Prepared.Pair_Observation;
    locked, guarded, settled : Boolean := False;
    h_changed, v_changed : Boolean := False;
    h_offset, v_offset : Guiyom.Coord;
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
      if locked then
        locked := False;
        begin Guiyom.Widget.release(token);
        exception when e : others => remember(e); end;
      end if;
      if not failed then
        if h_changed then
          begin Prepared.notify(h_lease);
          exception when e : others => remember(e); end;
        end if;
        if v_changed then
          begin Prepared.notify(v_lease);
          exception when e : others => remember(e); end;
        end if;
      end if;
      begin Scroll.release(v_lease);
      exception when e : others => remember(e); end;
      begin Scroll.release(h_lease);
      exception when e : others => remember(e); end;
      begin Guiyom.Widget.release_live_hold(hold);
      exception when e : others => remember(e); end;
      if failed then Ada.Exceptions.Reraise_Occurrence(failure); end if;
    end settle;
  begin
    if not Guiyom.Widget.retain_live(source) then return; end if;
    hold.widget := source;
    self.acquire(token);
    locked := True;
    if token.target = null or else token.target.lock_count /= 1 then
      raise Program_Error with "Manual wheel requires off-LCBS caller";
    end if;
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       not self.is_visible or else not self.is_enabled or else
       self.width <= 0 or else self.height <= 0
    then
      settle;
      return;
    end if;
    if self.manual_commit = null or else not self.manual_commit(source, False) then
      settle;
      return;
    end if;
    Scroll.acquire(self.h_scroll, h_lease);
    Scroll.acquire(self.v_scroll, v_lease);
    Prepared.acquire_pair(self.h_scroll, self.v_scroll, guard);
    guarded := True;
    observation := Prepared.observe_pair(guard);
    if observation.horizontal.value.viewport_extent /= self.width or else
       observation.vertical.value.viewport_extent /= self.height
    then
      settle;
      return;
    end if;
    case ev.wheel.unit is
      when Guiyom.Events.Scroll_Lines =>
        h_offset := Prepared.line_offset(observation.horizontal.value, ev.wheel.delta_x);
        v_offset := Prepared.line_offset(observation.vertical.value, ev.wheel.delta_y);
      when Guiyom.Events.Logical_Distance =>
        h_offset := Prepared.distance_offset(observation.horizontal.value, ev.wheel.delta_x);
        v_offset := Prepared.distance_offset(observation.vertical.value, ev.wheel.delta_y);
    end case;
    Prepared.set_offset_pair(guard, h_offset, v_offset, h_changed, v_changed);
    if (h_changed or else v_changed) and then self.manual_commit /= null then
      if not self.manual_commit(source, True) then
        raise Program_Error with "Manual scroll publication rejected after commit";
      end if;
    end if;
    settle;
  exception
    when e : others =>
      declare primary : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence(primary, e);
        begin
          settle;
        exception
          when cleanup : others => reraise_viewport_failure(primary, cleanup);
        end;
        Ada.Exceptions.Reraise_Occurrence(primary);
      end;
  end move_manual_wheel;

  overriding procedure on_mouse_wheel
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event) is
  begin
    if self.manual_commit /= null then
      move_manual_wheel(self, ev);
      return;
    end if;
    case ev.wheel.unit is
      when Guiyom.Events.Scroll_Lines =>
        self.v_scroll.move_lines (ev.wheel.delta_y);
        self.h_scroll.move_lines (ev.wheel.delta_x);
      when Guiyom.Events.Logical_Distance =>
        self.v_scroll.move_distance (ev.wheel.delta_y);
        self.h_scroll.move_distance (ev.wheel.delta_x);
    end case;
  end on_mouse_wheel;

  overriding function owned_resources_ready_for_finalize
    (self : in out Object) return Boolean
  is
    use type Guiyom.Widget.Scroll.Close_Result;
    vertical, horizontal : Guiyom.Widget.Scroll.Close_Result :=
      Guiyom.Widget.Scroll.Pending;
    failure : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
  begin
    begin
      self.v_scroll.close_observers (vertical);
    exception
      when error : others =>
        Ada.Exceptions.save_occurrence (failure, error);
        failed := True;
    end;
    begin
      self.h_scroll.close_observers (horizontal);
    exception
      when error : others =>
        if not failed then
          Ada.Exceptions.save_occurrence (failure, error);
          failed := True;
        end if;
    end;
    if failed then
      Ada.Exceptions.reraise_occurrence (failure);
    end if;
    return vertical = Guiyom.Widget.Scroll.Completed and then
      horizontal = Guiyom.Widget.Scroll.Completed;
  end owned_resources_ready_for_finalize;

  overriding procedure on_destroying (self : in out Object)
  is
    ready : constant Boolean := owned_resources_ready_for_finalize(self);
    pragma Unreferenced (ready);
  begin
    null;
  end on_destroying;

end Guiyom.Widget.Scroll_Viewport;

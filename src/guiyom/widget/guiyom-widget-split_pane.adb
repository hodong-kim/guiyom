-- ============================================================================
-- guiyom-widget-split_pane.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Widget.Split_Pane.Planning;

package body Guiyom.Widget.Split_Pane is

  use type Ada.Containers.Count_Type;
  use type Guiyom.Events.Mouse_Button_Kind;
  use type Guiyom.Protocol.Widget_Lifecycle.State;

  function point_inside
    (rect : Guiyom.Rect;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Boolean is
  begin
    return rect.width > 0 and then rect.height > 0 and then
      x >= rect.x and then y >= rect.y and then
      x < rect.x + rect.width and then
      y < rect.y + rect.height;
  end point_inside;

  function two_visible_children_locked (self : Object) return Boolean
  is
    count : Natural := 0;
  begin
    for child of self.children loop
      if child /= null and then
         Guiyom.Widget.Object(child.all).is_visible
      then
        count := count + 1;
      end if;
    end loop;
    return count = 2;
  end two_visible_children_locked;

  function divider_current_locked (self : Object) return Boolean is
  begin
    return self.divider_active and then
      self.divider_hit_geometry.width > 0 and then
      self.divider_hit_geometry.height > 0 and then
      two_visible_children_locked (self);
  end divider_current_locked;

  function clear_interaction_locked (self : in out Object) return Boolean
  is
    changed : constant Boolean :=
      self.divider_hovered or else self.divider_dragging;
  begin
    self.divider_hovered    := False;
    self.divider_dragging   := False;
    self.drag_start_split   := 0;
    self.drag_start_pointer := 0;
    return changed;
  end clear_interaction_locked;

  procedure invalidate_divider_locked (self : in out Object) is
    ignored : Boolean;
    pragma unreferenced (ignored);
  begin
    ignored := clear_interaction_locked (self);
    self.actual_split         := 0;
    self.minimum_split        := 0;
    self.maximum_split        := 0;
    self.divider_geometry     := (0, 0, 0, 0);
    self.divider_hit_geometry := (0, 0, 0, 0);
    self.divider_active       := False;
  end invalidate_divider_locked;

  function clamped_pointer_delta
    (current        : Guiyom.Coord;
     start          : Guiyom.Coord;
     negative_limit : Guiyom.Extent;
     positive_limit : Guiyom.Extent)
  return Guiyom.Coord
  is
    limit : Guiyom.Coord;
  begin
    if current = start then
      return 0;
    elsif current > start then
      if positive_limit = 0 then
        return 0;
      end if;
      limit := Guiyom.Coord(positive_limit);
      if start > Guiyom.Coord'last - limit then
        return current - start;
      elsif current >= start + limit then
        return limit;
      end if;
      return current - start;
    else
      if negative_limit = 0 then
        return 0;
      end if;
      limit := Guiyom.Coord(negative_limit);
      if start < Guiyom.Coord'first + limit then
        return current - start;
      elsif current <= start - limit then
        return -limit;
      end if;
      return current - start;
    end if;
  end clamped_pointer_delta;

  function create
    (orientation     : Orientation_Kind;
     preferred_split : Guiyom.Extent)
  return Split_Pane_Access
  is
    self   : constant Split_Pane_Access := new Object;
    widget : Guiyom.Widget.Widget_Access;
  begin
    self.orientation     := orientation;
    self.preferred_split := preferred_split;
    self.set_focusable (True);
    self.set_visible (True);
    return self;
  exception
    when others =>
      widget := Guiyom.Widget.Widget_Access(self);
      Guiyom.Widget.destroy (widget);
      raise;
  end create;

  function get_orientation (self : in out Object) return Orientation_Kind is
  begin
    return self.orientation;
  end get_orientation;

  procedure set_preferred_split
    (self  : in out Object;
     value : Guiyom.Extent)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    retained : Boolean := False;
    changed  : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Split_Pane: set_preferred_split requires an Alive Split_Pane";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Split_Pane: set_preferred_split requires an Alive Split_Pane";
      end if;

      if self.preferred_split /= value then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.preferred_split := value;
        changed              := True;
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
  end set_preferred_split;

  function get_preferred_split (self : in out Object) return Guiyom.Extent
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    retained : Boolean := False;
    result   : Guiyom.Extent;
    token    : Guiyom.Widget.Lock_Token;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Split_Pane: get_preferred_split requires an Alive Split_Pane";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Split_Pane: get_preferred_split requires an Alive Split_Pane";
      end if;
      result := self.preferred_split;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    retained := False;
    Guiyom.Widget.release_live (self_ref);
    return result;
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end get_preferred_split;

  overriding procedure validate_child_attachment_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access)
  is
    pragma unreferenced (child);
  begin
    if self.children.length >= 2 then
      raise Constraint_Error with
        "Guiyom.Split_Pane: exactly two direct children are supported";
    end if;
  end validate_child_attachment_locked;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    empty_result : constant Guiyom.Measure_Result :=
      (minimum => (width => 0, height => 0),
       preferred => (width => 0, height => 0));
    leading  : Guiyom.Measure_Result := empty_result;
    trailing : Guiyom.Measure_Result := empty_result;
    visible_count : Natural := 0;
    child_constraints : constant Guiyom.Measure_Constraints :=
      Guiyom.Widget.loose_constraints (constraints);
    divider : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (DIVIDER_EXTENT, self.get_scales.display_scale);
  begin
    self.prepared_cache_valid := False;
    for child of self.children loop
      if child /= null and then child.is_visible then
        child.measure (child_constraints);
        if visible_count = 0 then
          leading := child.get_measure_result;
        elsif visible_count = 1 then
          trailing := child.get_measure_result;
        else
          raise Program_Error with
            "Guiyom.Split_Pane: child limit invariant violated";
        end if;
        visible_count := visible_count + 1;
      end if;
    end loop;

    if visible_count = 0 then
      return empty_result;
    elsif visible_count = 1 then
      return leading;
    end if;

    return Planning.measure_two
      (self.orientation, self.preferred_split, divider, leading, trailing);
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    leading  : Guiyom.Widget.Widget_Access := null;
    trailing : Guiyom.Widget.Widget_Access := null;
    visible_count : Natural := 0;
    scale : constant Guiyom.Scale_Set := self.get_scales;
  begin
    self.prepared_cache_valid := False;
    for child of self.children loop
      if child /= null and then child.is_visible then
        if visible_count = 0 then
          leading := child;
        elsif visible_count = 1 then
          trailing := child;
        else
          raise Program_Error with
            "Guiyom.Split_Pane: child limit invariant violated";
        end if;
        visible_count := visible_count + 1;
      end if;
    end loop;

    if visible_count = 0 then
      invalidate_divider_locked (self);
      return;
    elsif visible_count = 1 then
      leading.arrange
        ((x      => 0,
          y      => 0,
          width  => allocated_rect.width,
          height => allocated_rect.height));
      invalidate_divider_locked (self);
      return;
    end if;

    declare
      plan : constant Planning.Allocation_Result := Planning.arrange_two
        (self.orientation, self.preferred_split, scale, allocated_rect,
         leading.get_measure_result, trailing.get_measure_result);
    begin
      leading.arrange (plan.leading);
      trailing.arrange (plan.trailing);

      -- Divider state is published only after both child arrangements pass.
      self.actual_split         := plan.actual;
      self.minimum_split        := plan.minimum;
      self.maximum_split        := plan.maximum;
      self.divider_geometry     := plan.divider;
      self.divider_hit_geometry := plan.hit;
      self.divider_active       := plan.active;
      if not plan.active then
        declare
          ignored : constant Boolean := clear_interaction_locked (self);
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
    end;
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
  begin
    self.draw_visible_children (batch);

    if not divider_current_locked (self) then
      return;
    end if;

    declare
      definition : constant Guiyom.Theme.Definition := self.get_theme;
      palette    : constant Guiyom.Theme.Palette := definition.palette;
      scale      : constant Guiyom.Scale_Set := self.get_scales;
      enabled    : constant Boolean := Guiyom.Widget.Object(self).enabled;
      focused    : constant Boolean :=
        enabled and then Guiyom.Widget.Object(self).is_focus_visible;
      fill_color : constant Guiyom.Color_RGBA :=
        (if not enabled then

             (palette.control_fg(Guiyom.Theme.Disabled))
         elsif self.divider_dragging then
            (palette.focus_ring)
         elsif self.divider_hovered then
            (palette.text_muted)
         else  (palette.divider));
      hit_width  : constant Guiyom.Extent :=
        Guiyom.Widget.to_extent (self.divider_hit_geometry.width);
      hit_height : constant Guiyom.Extent :=
        Guiyom.Widget.to_extent (self.divider_hit_geometry.height);
      focus_limit : constant Guiyom.Extent :=
        Guiyom.Extent'min (hit_width, hit_height) / 2;
      focus_width : constant Guiyom.Extent :=
        Guiyom.Extent'min
          (Guiyom.Widget.to_physical_extent
             (definition.metrics.focus_ring_width, scale.display_scale),
           focus_limit);
    begin
      if focused and then focus_width > 0 then
        batch.commands.append
          (Guiyom.Render_Commands.Command'
             (action         => Guiyom.Render_Commands.Rect,
              rx             => self.divider_hit_geometry.x,
              ry             => self.divider_hit_geometry.y,
              rw             => self.divider_hit_geometry.width,
              rh             => self.divider_hit_geometry.height,
              r_fill_color   => Guiyom.COLOR_TRANSPARENT,
              r_border_color => palette.focus_ring,
              r_border_width => Guiyom.Coord(focus_width)));
      end if;

      batch.commands.append
        (Guiyom.Render_Commands.Command'
           (action         => Guiyom.Render_Commands.Rect,
            rx             => self.divider_geometry.x,
            ry             => self.divider_geometry.y,
            rw             => self.divider_geometry.width,
            rh             => self.divider_geometry.height,
            r_fill_color   => fill_color,
            r_border_color => Guiyom.COLOR_TRANSPARENT,
            r_border_width => 0));
    end;
  end on_draw;

  overriding procedure on_button_press
    (self            : in out Object;
     ev              : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current  : Boolean;
    focus_transition : Guiyom.Widget.Focus_Transition;
    locked           : Boolean := False;
    own_divider      : Boolean := False;
    repaint_needed   : Boolean := False;
    token            : Guiyom.Widget.Lock_Token;
  begin
    if ev.button.which /= Guiyom.Events.Left then
      Guiyom.Widget.on_button_press (Guiyom.Widget.Object(self), ev, pointer_context);
      return;
    end if;

    Guiyom.Widget.acquire_pointer_context
      (self, pointer_context, token, pointer_current);
    locked := pointer_current;
    if not pointer_current then return; end if;
    begin
      if divider_current_locked (self) and then
         Guiyom.Widget.Object(self).enabled and then
         self.captured_widget = null and then
         point_inside
           (self.divider_hit_geometry, ev.button.x, ev.button.y)
      then
        Guiyom.Widget.request_widget_focus_locked
          (self,
           Guiyom.Widget.Widget_Access'(self'unchecked_access),
           transition => focus_transition,
           indicator_policy => Guiyom.Widget.Hide_Indicator);
        own_divider := True;
        locked      := False;
        Guiyom.Widget.release (token);
        Guiyom.Widget.complete_focus_transition (focus_transition);
        Guiyom.Widget.acquire_pointer_context
          (self, pointer_context, token, pointer_current);
        locked := pointer_current;
        if not pointer_current then return; end if;
        pointer_current :=
          Guiyom.Widget.pointer_context_current_locked (self, pointer_context);
        if pointer_current then
          repaint_needed         := not self.divider_dragging;
          self.divider_hovered   := True;
          self.divider_dragging  := True;
          self.drag_start_split  := self.actual_split;
          self.drag_start_pointer :=
            (if self.orientation = Horizontal
             then ev.button.x else ev.button.y);
        end if;
      elsif not divider_current_locked (self) then
        repaint_needed := clear_interaction_locked (self);
      end if;
    exception
      when others =>
        if locked then
          locked := False;
          Guiyom.Widget.release (token);
        end if;
        raise;
    end;
    if locked then
      locked := False;
      Guiyom.Widget.release (token);
    end if;

    if repaint_needed then
      self.repaint;
    end if;

    if not own_divider then
      Guiyom.Widget.on_button_press (Guiyom.Widget.Object(self), ev, pointer_context);
    end if;
  exception
    when others =>
      if locked then
        locked := False;
        begin
          Guiyom.Widget.release (token);
        exception
          when others => null;
        end;
      end if;
      Guiyom.Widget.complete_focus_transition
        (focus_transition, suppress_failure => True);
      raise;
  end on_button_press;

  overriding procedure on_button_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    owned : Boolean := False;
    changed : Boolean := False;
    token : Guiyom.Widget.Lock_Token;
  begin
    if ev.button.which /= Guiyom.Events.Left then
      Guiyom.Widget.on_button_release (Guiyom.Widget.Object(self), ev, pointer_context);
      return;
    end if;

    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      owned := self.divider_dragging;
      if owned then
        changed := True;
        self.divider_dragging := False;
        self.drag_start_split := 0;
        self.drag_start_pointer := 0;
        self.divider_hovered :=
          divider_current_locked (self) and then
          point_inside
            (self.divider_hit_geometry, ev.button.x, ev.button.y);
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      self.repaint;
    end if;

    if not owned then
      Guiyom.Widget.on_button_release (Guiyom.Widget.Object(self), ev, pointer_context);
    end if;
  end on_button_release;

  overriding procedure on_mouse_motion
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    valid          : Boolean := False;
    dragging       : Boolean := False;
    child_captured : Boolean := False;
    inside         : Boolean := False;
    repaint_needed : Boolean := False;
    orientation    : Orientation_Kind := Horizontal;
    start_pointer  : Guiyom.Coord := 0;
    start_split    : Guiyom.Extent := 0;
    minimum        : Guiyom.Extent := 0;
    maximum        : Guiyom.Extent := 0;
    preferred      : Guiyom.Extent := 0;
    token          : Guiyom.Widget.Lock_Token;
  begin
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      dragging       := self.divider_dragging;
      child_captured := self.captured_widget /= null;
      valid := divider_current_locked (self) and then
        Guiyom.Widget.Object(self).enabled;

      if child_captured and then not dragging then
        if self.divider_hovered then
          self.divider_hovered := False;
          repaint_needed       := True;
        end if;
      elsif not valid then
        repaint_needed := clear_interaction_locked (self);
      else
        orientation   := self.orientation;
        start_pointer := self.drag_start_pointer;
        start_split   := self.drag_start_split;
        minimum       := self.minimum_split;
        maximum       := self.maximum_split;
        preferred     := self.preferred_split;
        inside := point_inside
          (self.divider_hit_geometry, ev.motion.x, ev.motion.y);

        if not dragging and then self.divider_hovered /= inside then
          self.divider_hovered := inside;
          repaint_needed       := True;
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if repaint_needed then
      self.repaint;
    end if;

    if child_captured and then not dragging then
      Guiyom.Widget.on_mouse_motion (Guiyom.Widget.Object(self), ev, pointer_context);
      return;
    elsif not valid then
      Guiyom.Widget.on_mouse_motion (Guiyom.Widget.Object(self), ev, pointer_context);
      return;
    elsif not dragging then
      if not inside then
        Guiyom.Widget.on_mouse_motion (Guiyom.Widget.Object(self), ev, pointer_context);
      end if;
      return;
    end if;

    declare
      current_pointer : constant Guiyom.Coord :=
        (if orientation = Horizontal then ev.motion.x else ev.motion.y);
      base_split : constant Guiyom.Extent :=
        Planning.effective_split (start_split, minimum, maximum);
      negative_limit : constant Guiyom.Extent := base_split - minimum;
      positive_limit : constant Guiyom.Extent := maximum - base_split;
      pointer_delta : constant Guiyom.Coord :=
        clamped_pointer_delta
          (current_pointer,
           start_pointer,
           negative_limit,
           positive_limit);
      target : Guiyom.Extent := base_split;
      current_effective : constant Guiyom.Extent :=
        Planning.effective_split (preferred, minimum, maximum);
    begin
      if pointer_delta < 0 then
        target := base_split - Guiyom.Extent(-pointer_delta);
      elsif pointer_delta > 0 then
        target := base_split + Guiyom.Extent(pointer_delta);
      end if;

      if target /= current_effective then
        self.set_preferred_split (target);
      end if;
    end;
  end on_mouse_motion;

  overriding procedure on_mouse_leave
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    pragma unreferenced (ev);
    changed : Boolean := False;
    token   : Guiyom.Widget.Lock_Token;
  begin
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      changed := self.divider_hovered;
      self.divider_hovered := False;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      self.repaint;
    end if;
  end on_mouse_leave;

  overriding procedure on_input_retired_locked
    (self : in out Object; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean)
  is
  begin
    if scope in Guiyom.Widget.Pointer_Input | Guiyom.Widget.All_Input then
      repaint_needed := clear_interaction_locked (self) or repaint_needed;
    end if;
  end on_input_retired_locked;

  overriding procedure on_key_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    direction : Integer := 0;
    current   : Guiyom.Extent := 0;
    target    : Guiyom.Extent := 0;
    token     : Guiyom.Widget.Lock_Token;
    transition : Guiyom.Widget.Focus_Transition;
  begin
    if self.orientation = Horizontal then
      if Guiyom.Events.is_standard_key
           (ev.key, Guiyom.Events.Standard_Left)
      then
        direction := -1;
      elsif Guiyom.Events.is_standard_key
              (ev.key, Guiyom.Events.Standard_Right)
      then
        direction := 1;
      end if;
    else
      if Guiyom.Events.is_standard_key
           (ev.key, Guiyom.Events.Standard_Up)
      then
        direction := -1;
      elsif Guiyom.Events.is_standard_key
              (ev.key, Guiyom.Events.Standard_Down)
      then
        direction := 1;
      end if;
    end if;

    if direction = 0 then
      return;
    end if;

    self.acquire (token);
    begin
      if not divider_current_locked (self) or else
         not Guiyom.Widget.Object(self).enabled or else
         not Guiyom.Widget.Object(self).is_focused
      then
        Guiyom.Widget.release (token);
        return;
      end if;

      current := Planning.effective_split
        (self.preferred_split, self.minimum_split, self.maximum_split);
      target := current;
      if direction < 0 then
        declare
          room : constant Guiyom.Extent := current - self.minimum_split;
        begin
          target := current - Guiyom.Extent'min (KEYBOARD_STEP, room);
        end;
      else
        declare
          room : constant Guiyom.Extent := self.maximum_split - current;
        begin
          target := current + Guiyom.Extent'min (KEYBOARD_STEP, room);
        end;
      end if;
      Guiyom.Widget.request_widget_focus_locked
        (self, self'unchecked_access, transition, only_if_current => True);
      if target /= current then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.preferred_split := target;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if target /= current then
      Guiyom.Widget.Object'class(self).invalidate_layout;
    end if;
    Guiyom.Widget.complete_focus_transition (transition);
  exception
    when others =>
      Guiyom.Widget.complete_focus_transition
        (transition, suppress_failure => True);
      raise;
  end on_key_press;

  overriding procedure on_destroying (self : in out Object)
  is
    ignored : Boolean;
    pragma unreferenced (ignored);
    token   : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      ignored := clear_interaction_locked (self);
      self.divider_active       := False;
      self.divider_geometry     := (0, 0, 0, 0);
      self.divider_hit_geometry := (0, 0, 0, 0);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end on_destroying;

  overriding procedure on_child_attached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive)
  is
    pragma unreferenced (child, index);
  begin
    invalidate_divider_locked (self);
  end on_child_attached_locked;

  overriding procedure on_child_detached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive)
  is
    pragma unreferenced (child, index);
  begin
    invalidate_divider_locked (self);
  end on_child_detached_locked;

end Guiyom.Widget.Split_Pane;

-- ============================================================================
-- guiyom-widget-layout-box.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Widget.Layout.Box.Planning;

package body Guiyom.Widget.Layout.Box is

  use type Ada.Containers.Count_Type;
  use type Guiyom.Protocol.Widget_Lifecycle.State;

  function child_index
    (self  : Object;
     child : Guiyom.Widget.Widget_Access) return Natural is
  begin
    return Guiyom.Widget.child_index_locked (Guiyom.Widget.Object(self), child);
  end child_index;

  procedure validate_child_options_locked (self : Object) is
  begin
    if self.child_options.length /= self.children.length then
      raise Program_Error with
        "Guiyom.Box: child metadata is inconsistent with child order";
    end if;
  end validate_child_options_locked;

  overriding procedure on_child_attached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive)
  is
    pragma unreferenced (child);
  begin
    if Ada.Containers.Count_Type(index) /= self.children.length or else
       self.child_options.length + 1 /= self.children.length
    then
      raise Program_Error with
        "Guiyom.Box: child attach metadata index is inconsistent";
    end if;

    self.child_options.reserve_capacity (self.children.length);
    self.child_options.append (Child_Layout_Options'(grow => 0));
  end on_child_attached_locked;

  overriding procedure on_child_detached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive) is
  begin
    validate_child_options_locked (self);

    if index not in
         self.children.first_index .. self.children.last_index
       or else self.children (index) /= child
    then
      raise Program_Error with
        "Guiyom.Box: child detach metadata index is inconsistent";
    end if;

    self.child_options.delete (index);
  end on_child_detached_locked;

  procedure set_child_grow_weight
    (self   : in out Object;
     child  : Guiyom.Widget.Widget_Access;
     weight : Natural)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    self_retained  : Boolean := False;
    child_retained : Boolean := False;
    changed        : Boolean := False;
    index          : Natural;
    options        : Child_Layout_Options;
    token          : Guiyom.Widget.Lock_Token;
  begin
    if child = null then
      raise Constraint_Error with
        "Guiyom.Box: child grow weight requires a child";
    end if;

    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "Guiyom.Box: set_child_grow_weight requires an Alive Box";
    end if;

    child_retained := Guiyom.Widget.retain_live (child);
    if not child_retained then
      raise Program_Error with
        "Guiyom.Box: set_child_grow_weight requires an Alive child";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Box: set_child_grow_weight requires an Alive Box";
      end if;

      index := child_index (self, child);
      if index = 0 then
        raise Constraint_Error with
          "Guiyom.Box: child grow weight requires a direct child";
      end if;

      validate_child_options_locked (self);
      options := self.child_options.element (Positive(index));
      if options.grow /= weight then
        Guiyom.Widget.advance_layout_revision_locked (self);
        options.grow := weight;
        self.child_options.replace_element (Positive(index), options);
        changed := True;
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

    child_retained := False;
    Guiyom.Widget.release_live (child);
    self_retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      if child_retained then
        Guiyom.Widget.release_live (child);
      end if;
      if self_retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end set_child_grow_weight;

  function get_child_grow_weight
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access) return Natural
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    self_retained  : Boolean := False;
    child_retained : Boolean := False;
    index          : Natural;
    result         : Natural;
    token          : Guiyom.Widget.Lock_Token;
  begin
    if child = null then
      raise Constraint_Error with
        "Guiyom.Box: child grow weight requires a child";
    end if;

    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "Guiyom.Box: get_child_grow_weight requires an Alive Box";
    end if;

    child_retained := Guiyom.Widget.retain_live (child);
    if not child_retained then
      raise Program_Error with
        "Guiyom.Box: get_child_grow_weight requires an Alive child";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Box: get_child_grow_weight requires an Alive Box";
      end if;

      index := child_index (self, child);
      if index = 0 then
        raise Constraint_Error with
          "Guiyom.Box: child grow weight requires a direct child";
      end if;

      validate_child_options_locked (self);
      result := self.child_options.element (Positive(index)).grow;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    child_retained := False;
    Guiyom.Widget.release_live (child);
    self_retained := False;
    Guiyom.Widget.release_live (self_ref);
    return result;
  exception
    when others =>
      if child_retained then
        Guiyom.Widget.release_live (child);
      end if;
      if self_retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end get_child_grow_weight;

  procedure set_spacing
    (self    : in out Object;
     spacing : Guiyom.Extent)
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
        "Guiyom.Box: set_spacing requires an Alive Box";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Box: set_spacing requires an Alive Box";
      end if;

      if self.spacing /= spacing then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.spacing := spacing;
        changed      := True;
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
  end set_spacing;

  procedure set_padding
    (self    : in out Object;
     padding : Guiyom.Widget.Layout.Insets)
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
        "Guiyom.Box: set_padding requires an Alive Box";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Box: set_padding requires an Alive Box";
      end if;

      if self.padding /= padding then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.padding := padding;
        changed      := True;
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
  end set_padding;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    parameters : Planning.Parameters := Planning.capture_parameters_locked
      (self, Object'class(self).get_orientation);
    child_constraints : constant Guiyom.Measure_Constraints :=
      Planning.child_constraints (parameters, constraints);
    state : Planning.Measurement_State;
  begin
    self.menu_column_publication_valid := False;
    self.prepared_cache_valid := False;
    self.prepared_measurement_only_valid := False;
    validate_child_options_locked (self);
    for index in self.children.first_index .. self.children.last_index loop
      declare
        child : constant Guiyom.Widget.Widget_Access := self.children (index);
      begin
        if child.is_visible then
          child.measure (child_constraints);
          Planning.include_measurement
            (state, (measurement => child.get_measure_result,
                     grow => 0, visible => True));
        end if;
      end;
    end loop;
    -- Legacy callbacks may change spacing while children are measured.
    parameters.spacing := self.spacing;
    return Planning.finish_measurement (state, parameters);
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    parameters : constant Planning.Parameters :=
      Planning.capture_parameters_locked
        (self, Object'class(self).get_orientation);
    state : Planning.Allocation_State :=
      Planning.empty_allocation (parameters, allocated_rect);
  begin
    self.menu_column_publication_valid := False;
    self.prepared_cache_valid := False;
    self.prepared_measurement_only_valid := False;
    validate_child_options_locked (self);
    for index in self.children.first_index .. self.children.last_index loop
      declare
        child : constant Guiyom.Widget.Widget_Access := self.children (index);
      begin
        if child.is_visible then
          Planning.include_allocation
            (state, (measurement => child.get_measure_result,
                     grow => self.child_options.element (index).grow,
                     visible => True));
        end if;
      end;
    end loop;
    Planning.finish_allocation (state);
    for index in self.children.first_index .. self.children.last_index loop
      declare
        child : constant Guiyom.Widget.Widget_Access := self.children (index);
      begin
        if child.is_visible then
          declare
            input : constant Planning.Child_Input :=
              (measurement => child.get_measure_result,
               grow => self.child_options.element (index).grow,
               visible => True);
            child_rect : constant Guiyom.Rect :=
              Planning.next_rectangle (state, input);
          begin
            child.arrange (child_rect);
            Planning.advance (state);
          end;
        end if;
      end;
    end loop;
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch) is
  begin
    self.draw_visible_children (batch);
  end on_draw;

end Guiyom.Widget.Layout.Box;

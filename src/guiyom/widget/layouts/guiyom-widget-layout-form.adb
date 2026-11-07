-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;
with Ada.Exceptions;
with Clair.Log;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Widget.Layout.Form.Planning;

package body Guiyom.Widget.Layout.Form is
  use type Guiyom.Protocol.Widget_Lifecycle.State;

  function create return Form_Access is
  begin
    return new Object;
  end create;

  procedure require_slot (row : Positive; role : Cell_Role) is
  begin
    if row > MAX_ROWS or else not role'valid then
      raise Constraint_Error with "Guiyom.Form: invalid row or role";
    end if;
  end require_slot;

  procedure require_available
    (self : Object; child : Guiyom.Widget.Widget_Access;
     row : Positive; role : Cell_Role) is
  begin
    if row <= Natural(self.rows.length) and then
       self.rows(row)(role) /= null and then self.rows(row)(role) /= child
    then
      raise Constraint_Error with "Guiyom.Form: cell is occupied";
    end if;
  end require_available;

  procedure locate
    (self : Object; child : Guiyom.Widget.Widget_Access;
     row : out Natural; role : out Cell_Role) is
  begin
    row := 0;
    role := Label_Cell;
    for i in 1 .. Natural(self.rows.length) loop
      for r in Cell_Role loop
        if self.rows(i)(r) = child then
          row := i;
          role := r;
          return;
        end if;
      end loop;
    end loop;
  end locate;

  procedure trim_rows (self : in out Object) is
  begin
    while not self.rows.is_empty and then
      self.rows.last_element = Row_Def'[others => null]
    loop
      Guiyom.Widget.advance_layout_revision_locked (self);
      self.rows.delete_last;
    end loop;
  end trim_rows;

  overriding procedure validate_child_attachment_locked
    (self : in out Object; child : Guiyom.Widget.Widget_Access) is
  begin
    if self.pending_child /= child or else child = null then
      raise Program_Error with "Guiyom.Form: attachment requires add_cell";
    end if;
  end validate_child_attachment_locked;

  overriding procedure on_child_attached_locked
    (self : in out Object; child : Guiyom.Widget.Widget_Access;
      index : Positive)
  is
    pragma Unreferenced (index);
    candidate : Row_Def;
  begin
    validate_child_attachment_locked (self, child);
    require_available (self, child, self.pending_row, self.pending_role);
    -- Capacity and length were prepared before tree attachment. This commit
    -- introduces no allocation or fallible resource cleanup.
    candidate := self.rows(self.pending_row);
    candidate(self.pending_role) := child;
    self.rows.replace_element (self.pending_row, candidate);
    self.pending_child := null;
  end on_child_attached_locked;

  overriding procedure on_child_detached_locked
    (self : in out Object; child : Guiyom.Widget.Widget_Access;
      index : Positive)
  is
    row : Natural;
    role : Cell_Role;
    candidate : Row_Def;
  begin
    locate (self, child, row, role);
    if row = 0 or else self.children(index) /= child then
      raise Program_Error with "Guiyom.Form: inconsistent cell ownership";
    end if;
    candidate := self.rows(row);
    candidate(role) := null;
    self.rows.replace_element (row, candidate);
    trim_rows (self);
  end on_child_detached_locked;
  procedure add_cell
    (self : in out Object; child : Guiyom.Widget.Widget_Access;
     row : Positive; role : Cell_Role)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    old_row : Natural;
    old_role : Cell_Role;
    candidate : Row_Def;
    self_retained  : Boolean := False;
    child_retained : Boolean := False;
    old_parent     : Guiyom.Widget.Widget_Access := null;
    previous_image_factory : Guiyom.Image_Resource_Factory.Factory_Access
      := null;
    binding_prepared : Boolean := False;
    index           : Natural := 0;
    changed         : Boolean := False;
    token           : Guiyom.Widget.Lock_Token;
  begin
    require_slot (row, role);

    if child = null then
      raise Constraint_Error with "Guiyom.Form: cell child is null";
    end if;
    if child = self_ref then
      raise Constraint_Error with "Guiyom.Form: cannot add self as cell";
    end if;

    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "Guiyom.Form: add_cell requires an Alive Form";
    end if;

    child_retained := Guiyom.Widget.retain_live (child);
    if not child_retained then
      raise Program_Error with
        "Guiyom.Form: add_cell requires an Alive child";
    end if;

    -- Reject invalid target placement before removing an existing parent.
    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with "Guiyom.Form: add_cell requires an Alive Form";
      end if;
      require_available (self, child, row, role);
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);

    old_parent := child.get_parent_retained;
    if old_parent /= null and then old_parent /= self_ref then
      old_parent.remove_child (child);
    end if;
    if old_parent /= null then
      declare
        owned : constant Guiyom.Widget.Widget_Access := old_parent;
      begin
        old_parent := null;
        Guiyom.Widget.release_live (owned);
      end;
    end if;

    Guiyom.Widget.prepare_child_image_resource_binding
      (Guiyom.Widget.Object'class(self), child, previous_image_factory);
    binding_prepared := True;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Form: add_cell requires an Alive Form";
      end if;

      index := Guiyom.Widget.child_index_locked
        (Guiyom.Widget.Object(self), child);

      require_available (self, child, row, role);
      if row > Natural(self.rows.length) then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.rows.set_length (Ada.Containers.Count_Type(row));
      end if;
      if index = 0 then
        self.pending_child := child;
        self.pending_row := row;
        self.pending_role := role;
        Guiyom.Widget.attach_child_locked
          (Guiyom.Widget.Object(self), child);
        if self.pending_child /= null then
          raise Program_Error with "Guiyom.Form: cell admission was not " &
            "consumed";
        end if;
        changed := True;
      else
        locate (self, child, old_row, old_role);
        if old_row = 0 then
          raise Program_Error with "Guiyom.Form: missing cell placement";
        end if;
        if old_row /= row or else old_role /= role then
          Guiyom.Widget.advance_layout_revision_locked (self);
          candidate := self.rows(old_row);
          candidate(old_role) := null;
          self.rows.replace_element (old_row, candidate);
          candidate := self.rows(row);
          candidate(role) := child;
          self.rows.replace_element (row, candidate);
          trim_rows (self);
          changed := True;
        end if;
      end if;
    exception
      when others =>
        self.pending_child := null;
        trim_rows (self);
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    Guiyom.Widget.refresh_image_resource_factory_resources (child.all);
    binding_prepared := False;

    if changed then
      Guiyom.Widget.Object'class(self).invalidate_layout;
    end if;

    child_retained := False;
    Guiyom.Widget.release_live (child);
    self_retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when failure : others =>
      declare
        primary_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;

        procedure note_cleanup_failure
          (error : Ada.Exceptions.Exception_Occurrence) is
          pragma Unreferenced (error);
        begin
          cleanup_failed := True;
        end note_cleanup_failure;
      begin
        Ada.Exceptions.save_occurrence (primary_error, failure);

        if old_parent /= null then
          declare
            owned : constant Guiyom.Widget.Widget_Access := old_parent;
          begin
            old_parent := null;
            begin
              Guiyom.Widget.release_live (owned);
            exception
              when error : others => note_cleanup_failure (error);
            end;
          end;
        end if;

        if binding_prepared then
          begin
            if child.get_parent = null then
              Guiyom.Widget.bind_image_resource_factory
                (child.all, previous_image_factory);
            end if;
          exception
            when error : others => note_cleanup_failure (error);
          end;
        end if;

        if child_retained then
          child_retained := False;
          begin
            Guiyom.Widget.release_live (child);
          exception
            when error : others => note_cleanup_failure (error);
          end;
        end if;
        if self_retained then
          self_retained := False;
          begin
            Guiyom.Widget.release_live (self_ref);
          exception
            when error : others => note_cleanup_failure (error);
          end;
        end if;

        if cleanup_failed then
          begin
            Clair.Log.error ("Guiyom.Form: secondary add_cell cleanup failure");
          exception
            when others => null;
          end;
        end if;
        Ada.Exceptions.reraise_occurrence (primary_error);
      end;
  end add_cell;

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
      raise Program_Error with "Guiyom.Form: set_spacing requires an Alive " &
        "Form";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Form: set_spacing requires an Alive Form";
      end if;
      if self.spacing /= spacing then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.spacing := spacing;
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

    retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when error : others =>
      if retained then
        retained := False;
        begin
          Guiyom.Widget.release_live (self_ref);
        exception
          when others =>
            begin
              Clair.Log.error ("Guiyom.Form: secondary setter cleanup failure");
            exception when others => null; end;
        end;
      end if;
      Ada.Exceptions.reraise_occurrence (error);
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
      raise Program_Error with "Guiyom.Form: set_padding requires an Alive " &
        "Form";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Form: set_padding requires an Alive Form";
      end if;
      if self.padding /= padding then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.padding := padding;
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

    retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when error : others =>
      if retained then
        retained := False;
        begin
          Guiyom.Widget.release_live (self_ref);
        exception
          when others =>
            begin
              Clair.Log.error ("Guiyom.Form: secondary setter cleanup failure");
            exception when others => null; end;
        end;
      end if;
      Ada.Exceptions.reraise_occurrence (error);
  end set_padding;


  function participates (child : Guiyom.Widget.Widget_Access) return Boolean is
    (child /= null and then child.is_visible);

  -- Stream natural maxima, then perform the finite-width measurement pass.
  function measure_columns
    (self : in out Object; available : Guiyom.Axis_Constraints;
     use_policy : Boolean) return Planning.Columns
  is
    policy : constant Guiyom.Axis_Size_Policy := self.size_policy.horizontal;
    natural : Planning.Columns;
    result : Planning.Columns;
    constraints : Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
       vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));
  begin
    for row of self.rows loop
      for role in Cell_Role loop
        if participates (row(role)) then
          row(role).measure (constraints);
          Planning.include_natural
            (natural, role, row(role).get_measure_result);
        end if;
      end loop;
    end loop;
    result := Planning.resolve_columns
      (natural, available, policy, self.padding,
       self.spacing, use_policy);
    for row of self.rows loop
      for role in Cell_Role loop
        if participates (row(role)) then
          constraints.horizontal.maximum :=
            Guiyom.finite_limit (result.width(role));
          row(role).measure (constraints);
        end if;
      end loop;
    end loop;
    return result;
  end measure_columns;

  procedure collect_row
    (row : Row_Def; measured : out Planning.Row_Measures;
     present : out Planning.Column_Presence) is
  begin
    measured := [others => <>];
    for role in Cell_Role loop
      present(role) := participates (row(role));
      if present(role) then measured(role) := row(role).get_measure_result;
        end if;
    end loop;
  end collect_row;

  overriding function on_measure
    (self : in out Object; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result
  is
    padding : constant Insets := self.padding;
    columns : Planning.Columns;
    accumulator : Planning.Measure_Accumulator;
    measured : Planning.Row_Measures;
    present : Planning.Column_Presence;
  begin
    self.prepared_cache_valid := False;
    columns := measure_columns (self, constraints.horizontal, use_policy => True);
    for row of self.rows loop
      collect_row (row, measured, present);
      Planning.include_row
        (accumulator, measured, present, columns, self.spacing);
    end loop;
    return Planning.finish_measure (accumulator, columns, padding);
  end on_measure;

  overriding procedure on_arrange
    (self : in out Object; allocated_rect : Guiyom.Rect)
  is
    -- Capture the clipping box before legacy child measurement callbacks.
    cursor : Planning.Arrangement_Cursor :=
      Planning.initialize (allocated_rect, self.padding);
    columns : Planning.Columns;
    procedure arrange_cell
      (child : Guiyom.Widget.Widget_Access; role : Cell_Role;
       row_height : Guiyom.Extent) is
    begin
      child.arrange
        (Planning.cell_rectangle (cursor, columns, role, row_height));
    end arrange_cell;
  begin
    self.prepared_cache_valid := False;
    columns := measure_columns
      (self, (minimum => 0, maximum => Guiyom.finite_limit
        (Guiyom.Extent(allocated_rect.width))), use_policy => False);
    for row of self.rows loop
      if participates (row(Label_Cell))
        or else participates (row(Value_Cell)) then
        Planning.begin_row (cursor, self.spacing);
        if columns.stacked then
          if participates (row(Label_Cell)) then
            arrange_cell (row(Label_Cell), Label_Cell,
              row(Label_Cell).get_measure_result.preferred.height);
            Planning.advance
              (cursor, row(Label_Cell).get_measure_result.preferred.height);
            if participates (row(Value_Cell)) then
              Planning.advance (cursor, self.spacing);
            end if;
          end if;
          if participates (row(Value_Cell)) then
            arrange_cell (row(Value_Cell), Value_Cell,
              row(Value_Cell).get_measure_result.preferred.height);
            Planning.advance
              (cursor, row(Value_Cell).get_measure_result.preferred.height);
          end if;
        else
          declare
            height : Guiyom.Extent := 0;
          begin
            for role in Cell_Role loop
              if participates (row(role)) then
                height := Guiyom.Extent'max (height,
                  row(role).get_measure_result.preferred.height);
              end if;
            end loop;
            for role in Cell_Role loop
              if participates (row(role)) then
                arrange_cell (row(role), role, height);
              end if;
            end loop;
            Planning.advance (cursor, height);
          end;
        end if;
        Planning.end_row (cursor);
      end if;
    end loop;
  end on_arrange;

  overriding procedure on_draw
    (self : in out Object; batch : in out Guiyom.Render_Commands.Batch) is
  begin
    self.draw_visible_children (batch);
  end on_draw;
end Guiyom.Widget.Layout.Form;

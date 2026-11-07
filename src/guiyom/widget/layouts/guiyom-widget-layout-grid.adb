-- ============================================================================
-- guiyom-widget-layout-grid.adb
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Widget.Layout.Grid.Planning;

package body Guiyom.Widget.Layout.Grid is

  use type Ada.Containers.Count_Type;
  use type Guiyom.Protocol.Widget_Lifecycle.State;

  procedure free_sum is new Ada.Unchecked_Deallocation (Sum_Arr, Sum_Ptr);

  function create return Grid_Access
  is
    self : constant Grid_Access := new Object;
  begin
    return self;
  end create;

  procedure require_track_index (index : Positive) is
  begin
    if index > MAX_TRACKS_PER_AXIS then
      raise Constraint_Error with
        "Guiyom.Grid: track index exceeds MAX_TRACKS_PER_AXIS";
    end if;
  end require_track_index;

  procedure require_track_span
    (start : Positive;
     span  : Positive) is
  begin
    require_track_index (start);
    if span - 1 > MAX_TRACKS_PER_AXIS - start then
      raise Constraint_Error with
        "Guiyom.Grid: cell span exceeds MAX_TRACKS_PER_AXIS";
    end if;
  end require_track_span;

  function checked_track_end
    (start : Positive;
     span  : Positive) return Positive is
  begin
    require_track_span (start, span);
    return start + span - 1;
  end checked_track_end;

  procedure clear_pending_cell_locked (self : in out Object) is
  begin
    self.pending_cell :=
      (widget => null, row => 1, col => 1, row_span => 1, col_span => 1);
    self.pending_cell_valid := False;
  end clear_pending_cell_locked;

  procedure validate_cells_locked (self : Object) is
  begin
    if self.cells.length /= self.children.length then
      raise Program_Error with
        "Guiyom.Grid: cell metadata is inconsistent with child order";
    end if;

    if not self.cells.is_empty then
      for index in self.cells.first_index .. self.cells.last_index loop
        if self.cells(index).widget = null or else
           self.cells(index).widget /= self.children(index)
        then
          raise Program_Error with
            "Guiyom.Grid: cell child is inconsistent with child order";
        end if;
      end loop;
    end if;
  end validate_cells_locked;

  overriding procedure validate_child_attachment_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access) is
  begin
    if not self.pending_cell_valid or else
       self.pending_cell.widget /= child
    then
      raise Program_Error with
        "Guiyom.Grid: direct child attachment requires add_cell";
    end if;
  end validate_child_attachment_locked;

  overriding procedure on_child_attached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive) is
  begin
    if not self.pending_cell_valid or else
       self.pending_cell.widget /= child
    then
      raise Program_Error with
        "Guiyom.Grid: direct child attachment requires add_cell";
    end if;

    if Ada.Containers.Count_Type(index) /= self.children.length or else
       self.cells.length + 1 /= self.children.length
    then
      raise Program_Error with
        "Guiyom.Grid: child attach metadata index is inconsistent";
    end if;

    self.cells.reserve_capacity (self.children.length);
    self.cells.append (self.pending_cell);
    clear_pending_cell_locked (self);
  end on_child_attached_locked;

  overriding procedure on_child_detached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive) is
  begin
    validate_cells_locked (self);

    if index not in self.children.first_index .. self.children.last_index or else
       self.children(index) /= child or else
       self.cells(index).widget /= child
    then
      raise Program_Error with
        "Guiyom.Grid: child detach metadata index is inconsistent";
    end if;

    self.cells.delete (index);
  end on_child_detached_locked;

  overriding procedure on_finalize_owned_resources (self : in out Object)
  is
    token    : Guiyom.Widget.Lock_Token;
    col_ends : Sum_Ptr := null;
    row_ends : Sum_Ptr := null;
  begin
    self.acquire (token);
    begin
      col_ends      := self.col_ends;
      row_ends      := self.row_ends;
      self.col_ends := null;
      self.row_ends := null;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    begin
      free_sum (col_ends);
      free_sum (row_ends);
    exception
      when others =>
        self.acquire (token);
        begin
          if col_ends /= null then
            self.col_ends := col_ends;
          end if;
          if row_ends /= null then
            self.row_ends := row_ends;
          end if;
        exception
          when others =>
            Guiyom.Widget.release (token);
            raise;
        end;
        Guiyom.Widget.release (token);
        raise;
    end;

  end on_finalize_owned_resources;

  procedure set_track_weight
    (self   : in out Object;
     index  : Positive;
     weight : Natural;
     is_row : Boolean)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    retained : Boolean := False;
    changed  : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
  begin
    require_track_index (index);

    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Grid: track weight requires an Alive Grid";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Grid: track weight requires an Alive Grid";
      end if;

      if is_row then
        declare
          current : constant Natural :=
            (if index <= Natural(self.row_defs.length)
             then self.row_defs.element (index).weight
             else 1);
        begin
          if current /= weight then
            Guiyom.Widget.advance_layout_revision_locked (self);
            if index > Natural(self.row_defs.length) then
              self.row_defs.set_length (Ada.Containers.Count_Type(index));
            end if;
            self.row_defs.replace_element (index, (weight => weight));
            changed := True;
          end if;
        end;
      else
        declare
          current : constant Natural :=
            (if index <= Natural(self.col_defs.length)
             then self.col_defs.element (index).weight
             else 1);
        begin
          if current /= weight then
            Guiyom.Widget.advance_layout_revision_locked (self);
            if index > Natural(self.col_defs.length) then
              self.col_defs.set_length (Ada.Containers.Count_Type(index));
            end if;
            self.col_defs.replace_element (index, (weight => weight));
            changed := True;
          end if;
        end;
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
  end set_track_weight;

  procedure set_row_weight
    (self   : in out Object;
     index  : Positive;
     weight : Natural) is
  begin
    set_track_weight (self, index, weight, is_row => True);
  end set_row_weight;

  procedure set_column_weight
    (self   : in out Object;
     index  : Positive;
     weight : Natural) is
  begin
    set_track_weight (self, index, weight, is_row => False);
  end set_column_weight;

  procedure add_cell
    (self        : in out Object;
     child       : Guiyom.Widget.Widget_Access;
     row         : Positive;
     column      : Positive;
     row_span    : Positive := 1;
     column_span : Positive := 1)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    candidate : constant Cell_Def :=
      (widget   => child,
       row      => row,
       col      => column,
       row_span => row_span,
       col_span => column_span);
    self_retained  : Boolean := False;
    child_retained : Boolean := False;
    old_parent     : Guiyom.Widget.Widget_Access := null;
    previous_image_factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    binding_prepared : Boolean := False;
    index           : Natural := 0;
    changed         : Boolean := False;
    token           : Guiyom.Widget.Lock_Token;
  begin
    require_track_span (row, row_span);
    require_track_span (column, column_span);

    if child = null then
      raise Constraint_Error with "Guiyom.Grid: cell child is null";
    end if;

    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "Guiyom.Grid: add_cell requires an Alive Grid";
    end if;

    child_retained := Guiyom.Widget.retain_live (child);
    if not child_retained then
      raise Program_Error with
        "Guiyom.Grid: add_cell requires an Alive child";
    end if;

    old_parent := child.get_parent_retained;
    if old_parent /= null and then old_parent /= self_ref then
      old_parent.remove_child (child);
    end if;
    if old_parent /= null then
      Guiyom.Widget.release_live (old_parent);
      old_parent := null;
    end if;

    Guiyom.Widget.prepare_child_image_resource_binding
      (Guiyom.Widget.Object'class(self), child, previous_image_factory);
    binding_prepared := True;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Grid: add_cell requires an Alive Grid";
      end if;

      index := Guiyom.Widget.child_index_locked
        (Guiyom.Widget.Object(self), child);

      if index = 0 then
        self.pending_cell       := candidate;
        self.pending_cell_valid := True;
        begin
          Guiyom.Widget.attach_child_locked
            (Guiyom.Widget.Object(self), child);
        exception
          when others =>
            clear_pending_cell_locked (self);
            raise;
        end;

        if self.pending_cell_valid then
          clear_pending_cell_locked (self);
          raise Program_Error with
            "Guiyom.Grid: child attachment did not consume cell placement";
        end if;

        changed := True;
      else
        validate_cells_locked (self);
        declare
          current : constant Cell_Def := self.cells.element (Positive(index));
        begin
          if current.widget /= child then
            raise Program_Error with
              "Guiyom.Grid: child placement is inconsistent";
          end if;

          if current /= candidate then
            -- Metadata-only re-placement must stale off-LCBS preparation even
            -- though the Widget's parent and child order are unchanged.
            Guiyom.Widget.advance_layout_revision_locked (self);
            self.cells.replace_element (Positive(index), candidate);
            changed := True;
          end if;
        end;
      end if;
    exception
      when others =>
        clear_pending_cell_locked (self);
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
        cleanup_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;

        procedure note_cleanup_failure
          (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not cleanup_failed then
            Ada.Exceptions.save_occurrence (cleanup_error, error);
            cleanup_failed := True;
          end if;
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
          Ada.Exceptions.raise_exception
            (Ada.Exceptions.exception_identity (primary_error),
             "Guiyom.Grid: add_cell cleanup failed; primary=" &
             Ada.Exceptions.exception_name (primary_error) &
             ", cleanup=" & Ada.Exceptions.exception_name (cleanup_error));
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
      raise Program_Error with
        "Guiyom.Grid: set_spacing requires an Alive Grid";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Grid: set_spacing requires an Alive Grid";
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
        "Guiyom.Grid: set_padding requires an Alive Grid";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Grid: set_padding requires an Alive Grid";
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

  ----------------------------------------------------------------------------
  -- Bounded Grid arithmetic and endpoint storage
  ----------------------------------------------------------------------------
  procedure update_capacity
    (ptr      : in out Sum_Ptr;
     required : Natural)
  is
    current_cap : constant Natural :=
      (if ptr = null then 0 else ptr.all'length - 1);

    procedure replace_capacity (new_cap : Natural)
    is
      candidate : Sum_Ptr := null;
      old       : Sum_Ptr := ptr;
    begin
      if new_cap = 0 then
        ptr := null;
        free_sum (old);
        return;
      end if;

      candidate := new Sum_Arr (0 .. new_cap);
      ptr       := candidate;
      candidate := null;
      free_sum (old);
    exception
      when others =>
        free_sum (candidate);
        raise;
    end replace_capacity;

    doubled : Natural;
    target  : Natural;
  begin
    if required > MAX_TRACKS_PER_AXIS then
      raise Program_Error with
        "Guiyom.Grid: endpoint capacity exceeds track admission bound";
    end if;

    if required = 0 then
      if ptr /= null then
        replace_capacity (0);
      end if;
      return;
    end if;

    if required > current_cap then
      doubled :=
        (if current_cap = 0 then 32
         elsif current_cap >= MAX_TRACKS_PER_AXIS / 2
         then MAX_TRACKS_PER_AXIS
         else current_cap * 2);
      target := Natural'max (required, doubled);
      target := Natural'min (target, MAX_TRACKS_PER_AXIS);
      replace_capacity (target);
    elsif current_cap > 32 and then required < current_cap / 4 then
      target := Natural'max (required, 32);
      replace_capacity (target);
    end if;
  end update_capacity;

  procedure active_bounds
    (self    : Object;
     max_row : out Natural;
     max_col : out Natural) is
  begin
    max_row := 0;
    max_col := 0;

    for cell of self.cells loop
      if cell.widget = null then
        raise Program_Error with "Guiyom.Grid: null committed cell child";
      end if;

      if cell.widget.is_visible then
        max_row := Natural'max
          (max_row, Natural(checked_track_end (cell.row, cell.row_span)));
        max_col := Natural'max
          (max_col, Natural(checked_track_end (cell.col, cell.col_span)));
      end if;
    end loop;
  end active_bounds;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    max_row : Natural;
    max_col : Natural;
    row_total_weight : U64 := 0;
    col_total_weight : U64 := 0;
    gap : constant Guiyom.Extent := self.spacing;
    -- Preserve the pre-callback padding snapshot during reentrant setters.
    padding : constant Insets := self.padding;
    horizontal_padding : constant Guiyom.Extent :=
      inset_total (padding.left, padding.right);
    vertical_padding : constant Guiyom.Extent :=
      inset_total (padding.top, padding.bottom);
    child_constraints : constant Guiyom.Measure_Constraints :=
      Guiyom.Widget.loose_constraints
        (constraints, horizontal_padding, vertical_padding);
    row_prefix, col_prefix, col_limits : aliased Sum_Ptr := null;
    result : Guiyom.Measure_Result;

    -- Scalar scratch is call-owned, not borrowed from reentrant Grid caches.
    -- Consume each pointer before deallocation; an uncertain release is never
    -- retried by the exception handler.
    procedure release_array (item : not null access Sum_Ptr) is
      owned : Sum_Ptr := item.all;
    begin
      item.all := null;
      free_sum (owned);
    end release_array;

    track_requirements : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
  begin
    self.prepared_cache_valid := False;
    validate_cells_locked (self);
    active_bounds (self, max_row, max_col);

    if max_row = 0 or else max_col = 0 then
      update_capacity (self.row_ends, 0);
      update_capacity (self.col_ends, 0);
      return
        (minimum =>
           (width => horizontal_padding, height => vertical_padding),
         preferred =>
           (width => horizontal_padding, height => vertical_padding));
    end if;

    update_capacity (self.row_ends, max_row);
    update_capacity (self.col_ends, max_col);
    Planning.fill_weight_prefix
      (Planning.capture_weights_locked (self, Positive(max_row), True),
       Planning.Endpoints(self.row_ends.all), row_total_weight);
    Planning.fill_weight_prefix
      (Planning.capture_weights_locked (self, Positive(max_col), False),
       Planning.Endpoints(self.col_ends.all), col_total_weight);

    row_prefix := new Sum_Arr'(self.row_ends(0 .. max_row));
    col_prefix := new Sum_Arr'(self.col_ends(0 .. max_col));
    if child_constraints.horizontal.maximum.kind = Guiyom.Finite then
      col_limits := new Sum_Arr (0 .. max_col);
      Planning.distribute_axis
        (Planning.capture_weights_locked(self, Positive(max_col), False),
         child_constraints.horizontal.maximum.value, gap,
         Planning.Endpoints(col_limits.all));
    end if;

    for cell of self.cells loop
      if cell.widget.is_visible then
        declare
          constraints : Guiyom.Measure_Constraints := child_constraints;
          end_col : constant Positive :=
            checked_track_end (cell.col, cell.col_span);
        begin
          if col_limits /= null then
            constraints := Planning.cell_measure_constraints
              (child_constraints,
               (if cell.col = 1 then 0 else col_limits(cell.col - 1)),
               col_limits(end_col), cell.col = 1, gap);
          end if;
          cell.widget.measure (constraints);
        end;

        declare
          measured : constant Guiyom.Measure_Result :=
            cell.widget.get_measure_result;
          end_row : constant Positive :=
            checked_track_end (cell.row, cell.row_span);
          end_col : constant Positive :=
            checked_track_end (cell.col, cell.col_span);
          row_weight : constant U64 :=
            Planning.prefix_span_weight
              ((if cell.row = 1 then 0 else row_prefix(cell.row - 1)),
               row_prefix(end_row));
          col_weight : constant U64 :=
            Planning.prefix_span_weight
              ((if cell.col = 1 then 0 else col_prefix(cell.col - 1)),
               col_prefix(end_col));

        begin
          Planning.include_measurement
            (track_requirements, measured,
             Positive(max_row), Positive(max_col),
             cell.row_span, cell.col_span,
             row_total_weight, col_total_weight, row_weight, col_weight, gap);
        end;
      end if;
    end loop;

    result := Planning.finish_measurement
      (track_requirements, Positive(max_row), Positive(max_col),
       gap, padding);
    release_array (col_limits'access);
    release_array (col_prefix'access);
    release_array (row_prefix'access);
    return result;
  exception
    when failure : others =>
      begin
        release_array (col_limits'access);
      exception when others => null; end;
      begin
        release_array (col_prefix'access);
      exception when others => null; end;
      begin
        release_array (row_prefix'access);
      exception when others => null; end;
      Ada.Exceptions.reraise_occurrence (failure);
  end on_measure;

  -----------------------------------------------------------------------------
  -- Layout Engine: deterministic cumulative integer distribution
  -----------------------------------------------------------------------------
  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    gap : constant Guiyom.Extent := self.spacing;
    horizontal_axis : constant Inner_Axis := resolve_inner_axis
      (Guiyom.Extent(allocated_rect.width),
       self.padding.left, self.padding.right);
    vertical_axis : constant Inner_Axis := resolve_inner_axis
      (Guiyom.Extent(allocated_rect.height),
       self.padding.top, self.padding.bottom);
    max_row : Natural;
    max_col : Natural;

  begin
    self.prepared_cache_valid := False;
    validate_cells_locked (self);

    active_bounds (self, max_row, max_col);
    if max_row = 0 or else max_col = 0 then
      update_capacity (self.row_ends, 0);
      update_capacity (self.col_ends, 0);
      return;
    end if;

    update_capacity (self.col_ends, max_col);
    update_capacity (self.row_ends, max_row);

    Planning.distribute_axis
      (Planning.capture_weights_locked (self, Positive(max_col), False),
       horizontal_axis.extent, gap, Planning.Endpoints(self.col_ends.all));
    Planning.distribute_axis
      (Planning.capture_weights_locked (self, Positive(max_row), True),
       vertical_axis.extent, gap, Planning.Endpoints(self.row_ends.all));

    for cell of self.cells loop
      if cell.widget.is_visible then
        declare
          end_col : constant Positive :=
            checked_track_end (cell.col, cell.col_span);
          end_row : constant Positive :=
            checked_track_end (cell.row, cell.row_span);
        begin
          if Natural(end_col) > max_col or else
             Natural(end_row) > max_row
          then
            raise Program_Error with
              "Guiyom.Grid: visible cell span exceeds active Grid bounds";
          end if;
          cell.widget.arrange
            (Planning.cell_rectangle
               (prior_row  => (if cell.row = 1 then 0
                               else self.row_ends(cell.row - 1)),
                final_row  => self.row_ends(end_row),
                prior_col  => (if cell.col = 1 then 0
                               else self.col_ends(cell.col - 1)),
                final_col  => self.col_ends(end_col),
                first_row  => cell.row = 1,
                first_col  => cell.col = 1,
                allocation => allocated_rect,
                padding    => self.padding,
                gap        => gap));
        end;
      end if;
    end loop;
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch) is
  begin
    -- Called through Guiyom.Widget.draw, which already holds the widget lock
    -- token for the duration of this override.
    self.draw_visible_children (batch);
  end on_draw;

end Guiyom.Widget.Layout.Grid;

-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;
with Ada.Exceptions;
with Ada.Tags;
with Ada.Unchecked_Deallocation;
with Guiyom.Widget.Layout.Grid.Planning;
with Guiyom.Widget.Button;

package body Guiyom.Widget.Layout.Grid.Prepared is
  package Buttons renames Guiyom.Widget.Button.Prepared;
  package Planning renames Guiyom.Widget.Layout.Grid.Planning;
  use type Ada.Containers.Count_Type;
  use type Ada.Tags.Tag;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Theme.Revision;
  use type Buttons.Candidate_Access;

  function child_constraints (values : Frozen_Inputs; cell : Cell_Value)
    return Guiyom.Measure_Constraints;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  function members_supported_locked (self : not null Grid_Access)
    return Boolean
  is
    occupied : array (1 .. 2, 1 .. 3) of Boolean :=
      [others => [others => False]];
  begin
    if Guiyom.Widget.Widget_Access(self).all'Tag /=
      Guiyom.Widget.Layout.Grid.Object'Tag or else
      self.pending_cell_valid or else
      Natural(self.cells.length) /= MAX_DIRECT_CELLS or else
      Natural(self.children.length) /= MAX_DIRECT_CELLS or else
      self.row_defs.length > 2 or else self.col_defs.length > 3
    then
      return False;
    end if;
    for i in 1 .. MAX_DIRECT_CELLS loop
      declare
        c : constant Cell_Def := self.cells(i);
      begin
        if c.widget = null or else c.widget /= self.children(i) or else
          c.row not in occupied'Range(1) or else
          c.col not in occupied'Range(2) or else
          c.row_span /= 1 or else c.col_span /= 1
        then
          return False;
        end if;
        if occupied(c.row, c.col) then
          return False;
        end if;
        occupied(c.row, c.col) := True;
      end;
    end loop;
    for row in occupied'Range(1) loop
      for col in occupied'Range(2) loop
        if not occupied(row, col) then return False; end if;
      end loop;
    end loop;
    return True;
  end members_supported_locked;

  function topology_supported_locked (self : not null Grid_Access)
    return Boolean is
  begin
    -- Complete tree authority is the caller's premise for this query.
    if not members_supported_locked(self) then return False; end if;
    for child of self.children loop
      if child.all'Tag /= Guiyom.Widget.Button.Object'Tag or else
        not Buttons.topology_supported_locked
          (Guiyom.Widget.Button.Button_Access(child))
      then
        return False;
      end if;
    end loop;
    return True;
  end topology_supported_locked;

  function child_authority_locked
    (child, parent, boundary : not null Guiyom.Widget.Widget_Access)
     return Boolean
  is
    child_token, label_token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    label : Guiyom.Widget.Widget_Access := null;
    result : Boolean := False;
  begin
    -- Caller has checked receiver-owned membership and holds the original
    -- root continuously. Never convert/read a foreign child before its lease.
    Guiyom.Widget.try_acquire_on_boundary
      (child.all, boundary, child_token, acquired);
    if not acquired then return False; end if;
    begin
      if child.all'Tag = Guiyom.Widget.Button.Object'Tag and then
        child.parent = parent and then child.children.length = 1
      then
        label := child.children(1);
        if label /= null then
          Guiyom.Widget.try_acquire_on_boundary
            (label.all, boundary, label_token, acquired);
          if acquired then
            begin
              result := label.parent = child and then
                Buttons.topology_supported_locked
                  (Guiyom.Widget.Button.Button_Access(child));
            exception
              when others => Guiyom.Widget.release(label_token); raise;
            end;
            Guiyom.Widget.release(label_token);
          end if;
        end if;
      end if;
    exception
      when others => Guiyom.Widget.release(child_token); raise;
    end;
    Guiyom.Widget.release(child_token);
    return result;
  end child_authority_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Grid_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     measurement_only : Boolean := False) is
  begin
    capture_locked
      (item, self, boundary, boundary, allocation, constraints, True,
       measurement_only => measurement_only);
  end capture_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Grid_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean;
     position : Positive := 1;
     sibling_count : Positive := 1;
     measurement_only : Boolean := False)
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
  begin
    if item.widget /= null or else item.captured or else
      item.settlement_started
    then
      raise Program_Error with "Guiyom.Grid.Prepared: nonempty candidate";
    end if;
    Guiyom.validate (constraints);
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Grid.Prepared: negative allocation";
    end if;

    Guiyom.Widget.try_acquire_on_boundary
      (self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Grid.Prepared: boundary changed";
    end if;
    begin
      if self.parent /= expected_parent or else
        (sibling_count > 256 or else position > sibling_count) or else
        Natural(expected_parent.children.length) /= sibling_count or else
        expected_parent.children(position) /= Guiyom.Widget.Widget_Access(self) or else
        expected_parent.layout_input_revision = Interfaces.Unsigned_64'Last or else
        expected_parent.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
          or else expected_parent.reclaim_requested or else
        (not measurement_only and then
          ((expected_parent /= boundary and then
            not expected_parent.is_visible) or else not ancestor_visible)) or else
        boundary.layout_input_revision = Interfaces.Unsigned_64'Last or else
        self.layout_input_revision = Interfaces.Unsigned_64'Last or else
        self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
        self.reclaim_requested or else
        self.text_layout_factory = null or else
        self.text_layout_factory /= boundary.text_layout_factory or else
        not members_supported_locked (self) or else
        not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(self))
      then
        raise Program_Error with "Guiyom.Grid.Prepared: unsupported capture";
      end if;
      -- The Grid retain is owned as soon as the fallible acquisition succeeds.
      item.widget := self;
      item.measurement_only := measurement_only;
      item.parent := expected_parent;
      item.position := position;
      item.sibling_count := sibling_count;
      item.parent_revision := expected_parent.layout_input_revision;
      item.parent_visible := expected_parent.is_visible;
      item.boundary := boundary;
      item.generation := token.generation;
      item.boundary_revision := boundary.layout_input_revision;
      item.revision := self.layout_input_revision;
      item.factory := self.text_layout_factory;
      item.values.policy := self.size_policy;
      item.values.allocation := allocation;
      item.values.constraints := constraints;
      item.values.visible := measurement_only or else
        (self.is_visible and then ancestor_visible);
      item.values.spacing := self.spacing;
      item.values.padding := self.padding;
      item.values.rows :=
        Row_Weights(Planning.capture_weights_locked(self.all, 2, True));
      item.values.columns :=
        Col_Weights(Planning.capture_weights_locked(self.all, 3, False));
      boundary.capture_theme_locked (theme, item.theme_revision);
      boundary.capture_scales_locked (item.scales);
      for i in 1 .. MAX_DIRECT_CELLS loop
        declare
          c : constant Cell_Def := self.cells(i);
          child : constant Guiyom.Widget.Widget_Access := self.children(i);
          label : Guiyom.Widget.Widget_Access := null;
        begin
          if not child_authority_locked
            (child, Guiyom.Widget.Widget_Access(self), boundary)
          then
            raise Program_Error with "Guiyom.Grid.Prepared: child boundary changed";
          end if;
          label := child.children(1);
          if child.parent /= Guiyom.Widget.Widget_Access(self) or else
            child.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
            child.reclaim_requested or else
            child.layout_input_revision = Interfaces.Unsigned_64'Last or else
            child.text_layout_factory /= item.factory or else
            label.parent /= child or else
            label.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
            label.reclaim_requested or else
            label.layout_input_revision = Interfaces.Unsigned_64'Last or else
            label.text_layout_factory /= item.factory or else
            not Guiyom.Widget.retain_live(child)
          then
            raise Program_Error with "Guiyom.Grid.Prepared: retired child";
          end if;
          item.children(i).widget := child;
          item.children(i).revision := child.layout_input_revision;
          item.children(i).policy := child.size_policy;
          item.children(i).label := label;
          item.children(i).label_revision := label.layout_input_revision;
          item.children(i).cell :=
            (row => c.row, col => c.col,
             row_span => c.row_span, col_span => c.col_span,
             visible => child.is_visible);
          item.values.cells(i) := item.children(i).cell;
        end;
      end loop;
      -- Freeze every cell and retain its owner before resolving active tracks.
      -- A failed second pass leaves each retained child owned by settlement,
      -- including entries whose Button candidate has not yet been created.
      for i in 1 .. MAX_DIRECT_CELLS loop
        declare
          child : constant Guiyom.Widget.Widget_Access :=
            item.children(i).widget;
        begin
          item.children(i).prepared_button := Buttons.create;
          Buttons.capture_locked
            (item.children(i).prepared_button.all,
             Guiyom.Widget.Button.Button_Access(child),
             Guiyom.Widget.Widget_Access(self), boundary,
             allocation, child_constraints(item.values, item.values.cells(i)),
             ancestor_visible => item.values.visible,
             measurement_only => measurement_only and then
               item.values.cells(i).visible);
        end;
      end loop;
      item.captured := True;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end capture_locked;

  function frozen (item : Candidate) return Frozen_Inputs is
  begin
    if not item.captured or else item.settlement_started then
      raise Program_Error with
        "Guiyom.Grid.Prepared: unavailable immutable input";
    end if;
    return item.values;
  end frozen;

  procedure prepare_child_measurements (item : in out Candidate) is
    resolved_constraints : Guiyom.Measure_Constraints;
  begin
    if not item.captured or else item.measurement_attempted or else
      item.settlement_started
    then
      raise Program_Error with "Guiyom.Grid.Prepared: invalid measurement";
    end if;
    -- Set the once-only fence before invoking any fallible Provider work.
    item.measurement_attempted := True;
    for i in 1 .. MAX_DIRECT_CELLS loop
      resolved_constraints := child_constraints
        (item.values, item.values.cells(i));
      Buttons.prepare (item.children(i).prepared_button.all);
      Buttons.prepare_measurement
        (item.children(i).prepared_button.all, resolved_constraints);
      if item.values.cells(i).visible then
        item.measurements(i) := Buttons.prepared_measurement
          (item.children(i).prepared_button.all);
      end if;
    end loop;
    item.measurement_complete := True;
  end prepare_child_measurements;

  function measured_children (item : Candidate) return Child_Measurements is
  begin
    if not item.measurement_complete or else item.settlement_started then
      raise Program_Error with "Guiyom.Grid.Prepared: measurements unavailable";
    end if;
    return item.measurements;
  end measured_children;

  procedure active_bounds
    (values : Frozen_Inputs; rows, cols : out Natural) is
  begin
    rows := 0;
    cols := 0;
    for cell of values.cells loop
      if cell.row_span /= 1 or else cell.col_span /= 1 or else
        cell.row not in values.rows'Range or else
        cell.col not in values.columns'Range
      then
        raise Program_Error with "Guiyom.Grid.Prepared: invalid frozen cell";
      end if;
      if cell.visible then
        rows := Natural'max (rows, cell.row);
        cols := Natural'max (cols, cell.col);
      end if;
    end loop;
  end active_bounds;

  function child_constraints (values : Frozen_Inputs; cell : Cell_Value)
    return Guiyom.Measure_Constraints
  is
    whole : constant Guiyom.Measure_Constraints :=
      Guiyom.Widget.loose_constraints
        (values.constraints,
         inset_total (values.padding.left, values.padding.right),
         inset_total (values.padding.top, values.padding.bottom));
    rows, cols : Natural;
    ends : Planning.Endpoints (0 .. 3);
  begin
    -- Hidden captured Buttons still receive their original inactive stages.
    if not cell.visible or else
      whole.horizontal.maximum.kind = Guiyom.Unbounded
    then
      return whole;
    end if;
    active_bounds (values, rows, cols);
    if rows = 0 or else cols = 0 then
      raise Program_Error with "Guiyom.Grid.Prepared: visible cell without tracks";
    end if;
    Planning.distribute_axis
      (Planning.Track_Weights(values.columns(1 .. cols)),
       whole.horizontal.maximum.value, values.spacing, ends);
    return Planning.cell_measure_constraints
      (whole, (if cell.col = 1 then 0 else ends(cell.col - 1)),
       ends(cell.col), cell.col = 1, values.spacing);
  end child_constraints;

  procedure prepare_grid_measurement (item : in out Candidate) is
    rows, cols : Natural;
    row_prefix : Planning.Endpoints (0 .. 2);
    col_prefix : Planning.Endpoints (0 .. 3);
    row_total, col_total : Planning.Wide_Weight := 0;
    required_tracks : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    intrinsic : Guiyom.Measure_Result;
  begin
    if not item.measurement_complete or else
      item.grid_measurement_attempted or else item.settlement_started
    then
      raise Program_Error with "Guiyom.Grid.Prepared: invalid Grid measure";
    end if;
    item.grid_measurement_attempted := True;
    active_bounds (item.values, rows, cols);
    if rows = 0 or else cols = 0 then
      declare
        width : constant Guiyom.Extent :=
          inset_total (item.values.padding.left, item.values.padding.right);
        height : constant Guiyom.Extent :=
          inset_total (item.values.padding.top, item.values.padding.bottom);
      begin
        intrinsic := (minimum => (width, height),
                      preferred => (width, height));
      end;
    else
      Planning.fill_weight_prefix
        (Planning.Track_Weights(item.values.rows(1 .. rows)),
         row_prefix, row_total);
      Planning.fill_weight_prefix
        (Planning.Track_Weights(item.values.columns(1 .. cols)),
         col_prefix, col_total);
      for i in 1 .. MAX_DIRECT_CELLS loop
        declare
          cell : constant Cell_Value := item.values.cells(i);
        begin
          if cell.visible then
            Planning.include_measurement
              (required_tracks, item.measurements(i),
               Positive(rows), Positive(cols), cell.row_span, cell.col_span,
               row_total, col_total,
               Planning.prefix_span_weight
                 ((if cell.row = 1 then 0 else row_prefix(cell.row - 1)),
                  row_prefix(cell.row)),
               Planning.prefix_span_weight
                 ((if cell.col = 1 then 0 else col_prefix(cell.col - 1)),
                  col_prefix(cell.col)),
               item.values.spacing);
          end if;
        end;
      end loop;
      intrinsic := Planning.finish_measurement
        (required_tracks, Positive(rows), Positive(cols),
         item.values.spacing, item.values.padding);
    end if;
    item.grid_measurement := Guiyom.Widget.compose_measure_result
      (intrinsic, item.values.policy, item.values.constraints);
    item.grid_measurement_complete := True;
  end prepare_grid_measurement;

  function measured_grid (item : Candidate) return Guiyom.Measure_Result is
  begin
    if not item.grid_measurement_complete or else item.settlement_started then
      raise Program_Error with "Guiyom.Grid.Prepared: Grid measure unavailable";
    end if;
    return item.grid_measurement;
  end measured_grid;

  procedure prepare_cell_allocations (item : in out Candidate) is
    rows, cols : Natural;
    row_ends : Planning.Endpoints (0 .. 2);
    col_ends : Planning.Endpoints (0 .. 3);
    horizontal_axis : constant Inner_Axis := resolve_inner_axis
      (Guiyom.Extent(item.values.allocation.width),
       item.values.padding.left, item.values.padding.right);
    vertical_axis : constant Inner_Axis := resolve_inner_axis
      (Guiyom.Extent(item.values.allocation.height),
       item.values.padding.top, item.values.padding.bottom);
    constraints : Guiyom.Measure_Constraints;
  begin
    if item.measurement_only then
      raise Program_Error with "Guiyom.Grid.Prepared: intrinsic-only allocation";
    end if;
    if not item.grid_measurement_complete or else
      item.allocation_attempted or else item.settlement_started
    then
      raise Program_Error with "Guiyom.Grid.Prepared: invalid cell allocation";
    end if;
    item.allocation_attempted := True;
    active_bounds (item.values, rows, cols);

    -- Replay the same captured per-cell measurement constraints. Allocation
    -- may have a different width; it does not rewrite the measurement epoch.
    for i in 1 .. MAX_DIRECT_CELLS loop
      constraints := child_constraints (item.values, item.values.cells(i));
      Buttons.prepare_publication
        (item.children(i).prepared_button.all, constraints);
    end loop;
    if rows > 0 and then cols > 0 then
      Planning.distribute_axis
        (Planning.Track_Weights(item.values.rows(1 .. rows)),
         vertical_axis.extent, item.values.spacing, row_ends);
      Planning.distribute_axis
        (Planning.Track_Weights(item.values.columns(1 .. cols)),
         horizontal_axis.extent, item.values.spacing, col_ends);
    end if;
    for i in 1 .. MAX_DIRECT_CELLS loop
      declare
        cell : constant Cell_Value := item.values.cells(i);
      begin
        if cell.visible then
          item.allocations(i) := Planning.cell_rectangle
            (prior_row => (if cell.row = 1 then 0
                           else row_ends(cell.row - 1)),
             final_row => row_ends(cell.row),
             prior_col => (if cell.col = 1 then 0
                           else col_ends(cell.col - 1)),
             final_col => col_ends(cell.col),
             first_row => cell.row = 1,
             first_col => cell.col = 1,
             allocation => item.values.allocation,
             padding => item.values.padding, gap => item.values.spacing);
          Buttons.set_allocation
            (item.children(i).prepared_button.all, item.allocations(i));
        end if;
      end;
    end loop;
    item.allocation_complete := True;
  end prepare_cell_allocations;

  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect) is
  begin
    if item.measurement_only then
      raise Program_Error with "Guiyom.Grid.Prepared: intrinsic-only allocation";
    end if;
    if not item.captured or else not item.grid_measurement_complete or else
      item.allocation_attempted or else item.settlement_started or else
      allocation.width < 0 or else allocation.height < 0
    then
      raise Program_Error with "Guiyom.Grid.Prepared: invalid new allocation";
    end if;
    item.values.allocation := allocation;
  end set_allocation;

  function allocated_cells (item : Candidate) return Cell_Allocations is
  begin
    if not item.allocation_complete or else item.settlement_started then
      raise Program_Error with "Guiyom.Grid.Prepared: cells unavailable";
    end if;
    return item.allocations;
  end allocated_cells;

  function is_current_locked (item : Candidate) return Boolean is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
  begin
    if not item.captured or else item.settlement_started or else
      item.widget = null or else item.boundary = null
    then
      return False;
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (item.widget.all, item.boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := token.generation = item.generation and then
        item.boundary.lifecycle_state =
          Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not item.boundary.reclaim_requested and then
        item.boundary.layout_input_revision = item.boundary_revision and then
        item.boundary_revision /= Interfaces.Unsigned_64'Last and then
        item.parent /= null and then
        item.parent.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not item.parent.reclaim_requested and then
        item.parent.layout_input_revision = item.parent_revision and then
        item.parent.is_visible = item.parent_visible and then
        item.parent.text_layout_factory = item.factory and then
        Natural(item.parent.children.length) = item.sibling_count and then
        item.parent.children(item.position) =
          Guiyom.Widget.Widget_Access(item.widget) and then
        item.widget.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not item.widget.reclaim_requested and then
        item.widget.parent = item.parent and then
        item.widget.layout_input_revision = item.revision and then
        item.revision /= Interfaces.Unsigned_64'Last and then
        item.widget.text_layout_factory = item.factory and then
        item.boundary.text_layout_factory = item.factory and then
        item.widget.size_policy = item.values.policy and then
        (item.measurement_only or else item.widget.is_visible) =
          item.values.visible and then
        item.widget.spacing = item.values.spacing and then
        item.widget.padding = item.values.padding and then
        members_supported_locked (item.widget) and then
        Row_Weights(Planning.capture_weights_locked
          (item.widget.all, 2, True)) = item.values.rows and then
        Col_Weights(Planning.capture_weights_locked
          (item.widget.all, 3, False)) = item.values.columns;
      if current then
        item.boundary.capture_theme_locked (theme, revision);
        item.boundary.capture_scales_locked (scales);
        current := revision = item.theme_revision and then
          scales = item.scales;
      end if;
      if current then
        for i in 1 .. MAX_DIRECT_CELLS loop
          declare
            child : constant Guiyom.Widget.Widget_Access :=
              item.children(i).widget;
            label : constant Guiyom.Widget.Widget_Access :=
              item.children(i).label;
            cell : constant Cell_Def := item.widget.cells(i);
            stamp : constant Cell_Value := item.children(i).cell;
          begin
            if child = null or else label = null or else
              item.widget.children(i) /= child or else
              cell.widget /= child or else
              cell.row /= stamp.row or else cell.col /= stamp.col or else
              cell.row_span /= stamp.row_span or else
              cell.col_span /= stamp.col_span or else
              not child_authority_locked
                (child, Guiyom.Widget.Widget_Access(item.widget), item.boundary) or else
              child.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
              child.reclaim_requested or else
              child.parent /= Guiyom.Widget.Widget_Access(item.widget) or else
              child.layout_input_revision /= item.children(i).revision or else
              child.size_policy /= item.children(i).policy or else
              child.text_layout_factory /= item.factory or else
              child.is_visible /= stamp.visible or else
              Natural(child.children.length) /= 1 or else
              child.children(1) /= label or else
              label.parent /= child or else
              label.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
              label.reclaim_requested or else
              label.layout_input_revision /= item.children(i).label_revision or else
              label.text_layout_factory /= item.factory
            then
              current := False;
              exit;
            end if;
          end;
        end loop;
      end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return current;
  end is_current_locked;

  function is_publishable_locked (item : Candidate) return Boolean is
  begin
    if (if item.measurement_only then not item.grid_measurement_complete
        else not item.allocation_complete) or else item.published or else
      not is_current_locked(item)
    then
      return False;
    end if;
    for i in 1 .. MAX_DIRECT_CELLS loop
      if not Buttons.is_current_locked(item.children(i).prepared_button.all)
      then
        return False;
      end if;
    end loop;
    return True;
  end is_publishable_locked;

  procedure publish_locked (item : in out Candidate) is
  begin
    if (if item.measurement_only then not item.grid_measurement_complete
        else not item.allocation_complete) or else item.published or else
      item.settlement_started or else item.widget = null
    then
      raise Program_Error with "Guiyom.Grid.Prepared: invalid publication";
    end if;
    -- The Window has checked exact whole-root eligibility and all nested
    -- readiness under the shared LCBS. This path never calls Providers.
    item.widget.prepared_cache_valid := False;
    for i in 1 .. MAX_DIRECT_CELLS loop
      Buttons.publish_locked(item.children(i).prepared_button.all);
    end loop;
    if item.values.visible then
      item.widget.measure_result := item.grid_measurement;
      if not item.measurement_only then
        Guiyom.Widget.commit_geometry
          (Guiyom.Widget.Object(item.widget.all), item.values.allocation);
      end if;
    end if;
    item.widget.prepared_input_revision := item.revision;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_theme_revision := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_visible := item.values.visible;
    item.widget.prepared_measurement_only := item.measurement_only;
    item.widget.prepared_cache_valid := True;
    item.published := True;
  end publish_locked;

  function cache_current_locked
    (self : not null Grid_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     measurement_only : Boolean := False) return Boolean is
  begin
    return cache_current_locked
      (self, boundary, boundary, 1, 1, measurement_only);
  end cache_current_locked;

  function cache_current_locked
    (self : not null Grid_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     position : Positive := 1;
     sibling_count : Positive := 1;
     measurement_only : Boolean := False) return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
  begin
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := self.prepared_cache_valid and then
        self.prepared_measurement_only = measurement_only and then
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not self.reclaim_requested and then self.parent = expected_parent and then
        expected_parent.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not expected_parent.reclaim_requested and then
        sibling_count <= 256 and then position <= sibling_count and then
        Natural(expected_parent.children.length) = sibling_count and then
        expected_parent.children(position) = Guiyom.Widget.Widget_Access(self) and then
        self.prepared_boundary = boundary and then
        token.generation = self.prepared_generation and then
        self.layout_input_revision /= Interfaces.Unsigned_64'Last and then
        self.layout_input_revision = self.prepared_input_revision and then
        (measurement_only or else self.is_visible) = self.prepared_visible and then
        (measurement_only or else expected_parent = boundary or else
          expected_parent.is_visible) and then
        self.text_layout_factory = boundary.text_layout_factory and then
        members_supported_locked(self);
      if current then
        boundary.capture_theme_locked(theme, revision);
        boundary.capture_scales_locked(scales);
        current := revision = self.prepared_theme_revision and then
          scales = self.prepared_scales;
      end if;
      if current then
        for i in 1 .. MAX_DIRECT_CELLS loop
          if not child_authority_locked
            (self.children(i), Guiyom.Widget.Widget_Access(self), boundary) or else
            not Buttons.cache_current_locked
            (Guiyom.Widget.Button.Button_Access(self.children(i)),
             Guiyom.Widget.Widget_Access(self), boundary,
             ancestor_visible => measurement_only or else self.is_visible,
             measurement_only => measurement_only and then self.children(i).is_visible)
          then
            current := False;
            exit;
          end if;
        end loop;
      end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return current;
  end cache_current_locked;

  function is_settled (item : Candidate) return Boolean is
  begin
    if item.widget /= null or else item.release_failed then return False; end if;
    for c of item.children loop
      if c.widget /= null or else c.prepared_button /= null or else
        c.release_failed
      then
        return False;
      end if;
    end loop;
    return True;
  end is_settled;

  procedure settle (item : in out Candidate) is
    first_error : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
    children_settled : Boolean := True;
    procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence(first_error, error);
        failed := True;
      end if;
    end remember;
  begin
    if item.settlement_started then
      if is_settled(item) then return; end if;
      raise Program_Error with "Guiyom.Grid.Prepared: cleanup quarantined";
    end if;
    item.settlement_started := True;
    for i in item.children'Range loop
      if item.children(i).prepared_button /= null then
        begin
          Buttons.settle(item.children(i).prepared_button.all);
          if Buttons.is_settled(item.children(i).prepared_button.all) then
            Buttons.dispose(item.children(i).prepared_button);
          end if;
        exception
          when error : others => remember(error);
        end;
      end if;
      if item.children(i).prepared_button = null and then
        not item.children(i).release_attempted
      then
        item.children(i).release_attempted := True;
        if item.children(i).widget /= null then
          item.children(i).release_failed := True;
          begin
            Guiyom.Widget.release_live(item.children(i).widget);
            item.children(i).widget := null;
            item.children(i).label := null;
            item.children(i).release_failed := False;
          exception
            when error : others => remember(error);
          end;
        end if;
      end if;
      children_settled := children_settled and then
        item.children(i).widget = null and then
        item.children(i).prepared_button = null and then
        not item.children(i).release_failed;
    end loop;
    if children_settled and then not item.release_attempted then
      item.release_attempted := True;
      if item.widget /= null then
        item.release_failed := True;
        begin
          Guiyom.Widget.release_live(Guiyom.Widget.Widget_Access(item.widget));
          item.widget := null;
          item.release_failed := False;
        exception
          when error : others => remember(error);
        end;
      end if;
    end if;
    if failed then
      Ada.Exceptions.Reraise_Occurrence(first_error);
    elsif not is_settled(item) then
      raise Program_Error with "Guiyom.Grid.Prepared: cleanup quarantined";
    end if;
  end settle;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation
      (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled(item.all) then
      raise Program_Error with "Guiyom.Grid.Prepared: candidate still owns";
    end if;
    free(item);
  end dispose;
end Guiyom.Widget.Layout.Grid.Prepared;

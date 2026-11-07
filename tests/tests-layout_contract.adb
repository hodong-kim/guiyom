-- ============================================================================
-- tests-layout_contract.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Text_IO;
with GNAT.OS_Lib;
with Interfaces;
with Clair.Test.Assertions;
with Guiyom;
with Guiyom.Widget;
with Guiyom.Widget.Layout.Box;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Layout.Flow;
with Guiyom.Widget.Layout.Grid;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Layout.Grid.Planning;
with Guiyom.Widget.Layout.Grid.Tester;
with Guiyom.Widget.Layout.Stack;
with Guiyom.Widget.Layout.Stack.Tester;
with Guiyom.Widget.Tester;

package body Tests.Layout_Contract is

  use type Interfaces.Unsigned_64;
  use type Guiyom.Measure_Result;
  use type Guiyom.Coord;
  use type Guiyom.Rect;
  use type Guiyom.Size;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Layout.Box.Orientation_Kind;
  use type Guiyom.Widget.Layout.Column.Column_Access;
  use type Guiyom.Widget.Layout.Flow.Flow_Access;
  use type Guiyom.Widget.Layout.Grid.Grid_Access;
  use type Guiyom.Widget.Layout.Row.Row_Access;
  use type Guiyom.Widget.Layout.Stack.Stack_Access;

  UNBOUNDED_CONSTRAINTS : constant Guiyom.Measure_Constraints :=
    (horizontal => (minimum => 0, maximum => (kind => Guiyom.Unbounded)),
     vertical   => (minimum => 0, maximum => (kind => Guiyom.Unbounded)));

  type Probe_Widget is new Guiyom.Widget.Object with record
    minimum_size       : Guiyom.Size := (width => 3, height => 2);
    preferred_size     : Guiyom.Size := (width => 7, height => 5);
    measure_count      : access Natural := null;
    arrange_count      : access Natural := null;
    retire_on_measure  : Boolean := False;
    retire_on_arrange  : Boolean := False;
    raise_after_retire : Boolean := False;
    flow_parent : Guiyom.Widget.Layout.Flow.Flow_Access := null;
    flow_next, flow_hidden : Guiyom.Widget.Widget_Access := null;
    flow_mutate_measure, flow_mutate_arrange : Boolean := False;
    flow_raise_arrange : Boolean := False;
    width_sensitive : Boolean := False;
    seen_constraints : Guiyom.Measure_Constraints := UNBOUNDED_CONSTRAINTS;
  end record;

  type Probe_Access is access all Probe_Widget'class;

  overriding function on_measure
    (self        : in out Probe_Widget;
     constraints : Guiyom.Measure_Constraints)
     return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self           : in out Probe_Widget;
     allocated_rect : Guiyom.Rect);

  overriding function on_measure
    (self        : in out Probe_Widget;
     constraints : Guiyom.Measure_Constraints)
     return Guiyom.Measure_Result
  is
  begin
    if self.measure_count /= null then
      self.measure_count.all := self.measure_count.all + 1;
    end if;
    if self.flow_mutate_measure then
      self.flow_parent.set_spacing (3);
      self.flow_hidden.set_visible (False);
      self.flow_next.measure
        ((horizontal => (minimum => 6, maximum => Guiyom.finite_limit (6)),
          vertical => (minimum => 5, maximum => Guiyom.finite_limit (5))));
    end if;
    if self.retire_on_measure then
      Guiyom.Widget.Tester.begin_finalization_for_test (self);
      if self.raise_after_retire then
        raise Constraint_Error with "layout hook primary failure";
      end if;
    end if;
    if self.width_sensitive then
      self.seen_constraints := constraints;
      return
        (minimum => (0, 0),
         preferred => (7,
           (if constraints.horizontal.maximum.kind in Guiyom.Finite and then
               constraints.horizontal.maximum.value < 400 then 43 else 5)));
    end if;
    return
      (minimum   => self.minimum_size,
       preferred => self.preferred_size);
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Probe_Widget;
     allocated_rect : Guiyom.Rect)
  is
    pragma unreferenced (allocated_rect);
  begin
    if self.arrange_count /= null then
      self.arrange_count.all := self.arrange_count.all + 1;
    end if;
    if self.flow_raise_arrange then
      raise Constraint_Error with "Flow streaming callback failure";
    end if;
    if self.flow_mutate_arrange then
      self.flow_parent.set_spacing (3);
      self.flow_hidden.set_visible (False);
      self.flow_next.measure
        ((horizontal => (minimum => 6, maximum => Guiyom.finite_limit (6)),
          vertical => (minimum => 5, maximum => Guiyom.finite_limit (5))));
    end if;
    if self.retire_on_arrange then
      Guiyom.Widget.Tester.begin_finalization_for_test (self);
      if self.raise_after_retire then
        raise Constraint_Error with "layout hook primary failure";
      end if;
    end if;
  end on_arrange;

  function create_probe
    (measure_count : access Natural := null;
     arrange_count : access Natural := null) return Probe_Access
  is
    self : constant Probe_Access := new Probe_Widget;
  begin
    if measure_count /= null then
      self.measure_count := measure_count.all'unchecked_access;
    end if;
    if arrange_count /= null then
      self.arrange_count := arrange_count.all'unchecked_access;
    end if;
    return self;
  end create_probe;

  function create_sized_probe
    (minimum_size   : Guiyom.Size;
     preferred_size : Guiyom.Size) return Probe_Access
  is
    self : constant Probe_Access := new Probe_Widget;
  begin
    self.minimum_size   := minimum_size;
    self.preferred_size := preferred_size;
    return self;
  end create_sized_probe;

  function geometry_of (self : Probe_Access) return Guiyom.Rect is
  begin
    return self.get_geometry;
  end geometry_of;

  procedure destroy_probe (self : in out Probe_Access)
  is
    base : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(self);
  begin
    if base /= null then
      Guiyom.Widget.destroy (base);
    end if;
    self := null;
  end destroy_probe;

  procedure destroy_row (self : in out Guiyom.Widget.Layout.Row.Row_Access)
  is
    base : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(self);
  begin
    if base /= null then
      Guiyom.Widget.destroy (base);
    end if;
    self := null;
  end destroy_row;

  procedure destroy_flow (self : in out Guiyom.Widget.Layout.Flow.Flow_Access)
  is
    base : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(self);
  begin
    if base /= null then
      Guiyom.Widget.destroy (base);
    end if;
    self := null;
  end destroy_flow;

  procedure destroy_grid (self : in out Guiyom.Widget.Layout.Grid.Grid_Access)
  is
    base : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(self);
  begin
    if base /= null then
      Guiyom.Widget.destroy (base);
    end if;
    self := null;
  end destroy_grid;

  procedure destroy_stack
    (self : in out Guiyom.Widget.Layout.Stack.Stack_Access)
  is
    base : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(self);
  begin
    if base /= null then
      Guiyom.Widget.destroy (base);
    end if;
    self := null;
  end destroy_stack;

  procedure test_measure_rechecks_lifecycle_after_retain
    (reporter : in out Clair.Test.Reporter.Context)
  is
    measure_count : aliased Natural := 0;
    probe          : Probe_Access := create_probe (measure_count'access);
    retained       : Boolean := False;
    rejected       : Boolean := False;
  begin
    retained := Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(probe));
    Clair.Test.Assertions.assert_true
      (reporter, retained,
       "The deterministic race fixture must acquire its pre-teardown retain.");

    Guiyom.Widget.Tester.begin_finalization_for_test (probe.all);

    begin
      Guiyom.Widget.Tester.measure_retained_for_test
        (probe.all, UNBOUNDED_CONSTRAINTS);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then measure_count = 0,
       "The post-retain measurement phase must recheck Alive under LCBS before " &
       "intrinsic measurement.");

    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(probe));
    retained := False;
    Guiyom.Widget.finalize (probe.all);
    destroy_probe (probe);
  exception
    when others =>
      if retained and then probe /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(probe));
      end if;
      if probe /= null then
        begin
          Guiyom.Widget.finalize (probe.all);
        exception
          when others =>
            null;
        end;
        destroy_probe (probe);
      end if;
      raise;
  end test_measure_rechecks_lifecycle_after_retain;

  procedure test_retired_layout_publication
    (reporter  : in out Clair.Test.Reporter.Context;
     arranging : Boolean)
  is
    hook_count : aliased Natural := 0;
    probe : Probe_Access := null;
    previous_measure : Guiyom.Measure_Result;
    previous_geometry : Guiyom.Rect;
    rejected : Boolean;
    primary_preserved : Boolean;
  begin
    for hook_raises in Boolean loop
      probe := create_probe (hook_count'access, hook_count'access);
      probe.measure (UNBOUNDED_CONSTRAINTS);
      probe.arrange ((x => 1, y => 2, width => 7, height => 5));
      previous_measure := probe.get_measure_result;
      previous_geometry := probe.get_geometry;
      probe.minimum_size := (width => 11, height => 12);
      probe.preferred_size := (width => 17, height => 15);
      probe.retire_on_measure := not arranging;
      probe.retire_on_arrange := arranging;
      probe.raise_after_retire := hook_raises;
      hook_count := 0;
      rejected := False;
      primary_preserved := False;
      begin
        if arranging then
          probe.arrange ((x => 8, y => 9, width => 17, height => 15));
        else
          probe.measure (UNBOUNDED_CONSTRAINTS);
        end if;
      exception
        when Program_Error => rejected := not hook_raises;
        when failure : Constraint_Error =>
          rejected := hook_raises;
          primary_preserved :=
            Ada.Exceptions.Exception_Message (failure) =
              "layout hook primary failure";
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then hook_count = 1,
         "Logical retirement must reject publication without replaying hooks.");
      Clair.Test.Assertions.assert_true
        (reporter,
         probe.get_measure_result = previous_measure and then
         probe.get_geometry = previous_geometry,
         "Retired layout hooks must preserve the receiver's committed values.");
      Clair.Test.Assertions.assert_true
        (reporter, not hook_raises or else primary_preserved,
         "A throwing retired hook must preserve its original exception.");
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Widget.Tester.active_reference_count_for_test (probe.all) = 0,
         "Rejected layout publication must settle its public-call retain.");
      Guiyom.Widget.finalize (probe.all);
      destroy_probe (probe);
    end loop;
  exception
    when others =>
      if probe /= null then
        Guiyom.Widget.finalize (probe.all);
        destroy_probe (probe);
      end if;
      raise;
  end test_retired_layout_publication;

  procedure test_retired_measure_publication
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    test_retired_layout_publication (reporter, arranging => False);
  end test_retired_measure_publication;

  procedure test_retired_arrange_publication
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    test_retired_layout_publication (reporter, arranging => True);
  end test_retired_arrange_publication;

  procedure test_grid_direct_add_cannot_publish_unplaced_child
    (reporter : in out Clair.Test.Reporter.Context)
  is
    grid     : Guiyom.Widget.Layout.Grid.Grid_Access :=
      Guiyom.Widget.Layout.Grid.create;
    child    : Probe_Access := create_probe;
    rejected : Boolean := False;
  begin
    begin
      Guiyom.Widget.Object(grid.all).add_child
        (Guiyom.Widget.Widget_Access(child));
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       Guiyom.Widget.Tester.child_count_for_test (grid.all) = 0 and then
       Guiyom.Widget.Layout.Grid.Tester.cell_count_for_test (grid.all) = 0,
       "Grid must not publish a direct child without exactly one committed " &
       "cell placement.");

    if Guiyom.Widget.Tester.has_child_for_test
         (grid.all, Guiyom.Widget.Widget_Access(child))
    then
      grid.remove_child (Guiyom.Widget.Widget_Access(child));
    end if;
    destroy_probe (child);
    destroy_grid (grid);
  exception
    when others =>
      if grid /= null and then child /= null and then
         Guiyom.Widget.Tester.has_child_for_test
           (grid.all, Guiyom.Widget.Widget_Access(child))
      then
        grid.remove_child (Guiyom.Widget.Widget_Access(child));
      end if;
      if child /= null then
        destroy_probe (child);
      end if;
      if grid /= null then
        destroy_grid (grid);
      end if;
      raise;
  end test_grid_direct_add_cannot_publish_unplaced_child;

  procedure test_grid_generic_add_preserves_old_parent
    (reporter : in out Clair.Test.Reporter.Context)
  is
    grid   : Guiyom.Widget.Layout.Grid.Grid_Access :=
      Guiyom.Widget.Layout.Grid.create;
    parent : Probe_Access := create_probe;
    child  : Probe_Access := create_probe;
    rejected : Boolean := False;
  begin
    parent.add_child (Guiyom.Widget.Widget_Access(child));

    begin
      grid.add_child (Guiyom.Widget.Widget_Access(child));
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       Guiyom.Widget.Tester.has_child_for_test
         (parent.all, Guiyom.Widget.Widget_Access(child)) and then
       not Guiyom.Widget.Tester.has_child_for_test
         (grid.all, Guiyom.Widget.Widget_Access(child)) and then
       child.get_parent = Guiyom.Widget.Widget_Access(parent),
       "Rejected generic Grid.add must not detach a child from its existing " &
       "parent before the Grid placement precondition fails.");

    destroy_grid (grid);
    destroy_probe (parent);
    child := null;
  exception
    when others =>
      if grid /= null then
        destroy_grid (grid);
      end if;
      if parent /= null then
        destroy_probe (parent);
      end if;
      child := null;
      raise;
  end test_grid_generic_add_preserves_old_parent;

  procedure test_grid_detach_removes_cell_metadata
    (reporter : in out Clair.Test.Reporter.Context)
  is
    grid  : Guiyom.Widget.Layout.Grid.Grid_Access :=
      Guiyom.Widget.Layout.Grid.create;
    child : Probe_Access := create_probe;
  begin
    grid.add_cell (Guiyom.Widget.Widget_Access(child), row => 1, column => 1);
    grid.remove_child (Guiyom.Widget.Widget_Access(child));

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.child_count_for_test (grid.all) = 0 and then
       Guiyom.Widget.Layout.Grid.Tester.cell_count_for_test (grid.all) = 0,
       "Grid detach must remove child ownership and cell metadata under the " &
       "same structural LCBS boundary.");

    destroy_probe (child);
    destroy_grid (grid);
  exception
    when others =>
      if grid /= null and then child /= null and then
         Guiyom.Widget.Tester.has_child_for_test
           (grid.all, Guiyom.Widget.Widget_Access(child))
      then
        grid.remove_child (Guiyom.Widget.Widget_Access(child));
      end if;
      if child /= null then
        destroy_probe (child);
      end if;
      if grid /= null then
        destroy_grid (grid);
      end if;
      raise;
  end test_grid_detach_removes_cell_metadata;

  procedure test_grid_failed_span_validation_rolls_back_completely
    (reporter : in out Clair.Test.Reporter.Context)
  is
    grid     : Guiyom.Widget.Layout.Grid.Grid_Access :=
      Guiyom.Widget.Layout.Grid.create;
    child    : Probe_Access := create_probe;
    rejected : Boolean := False;
  begin
    begin
      grid.add_cell
        (Guiyom.Widget.Widget_Access(child),
         row      => Positive'last,
         column   => 1,
         row_span => 2,
         column_span => 1);
    exception
      when Constraint_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       Guiyom.Widget.Tester.child_count_for_test (grid.all) = 0 and then
       Guiyom.Widget.Layout.Grid.Tester.cell_count_for_test (grid.all) = 0,
       "Rejected Grid placement arithmetic must publish no child, cell, or " &
       "derived topology state.");

    if Guiyom.Widget.Tester.has_child_for_test
         (grid.all, Guiyom.Widget.Widget_Access(child))
    then
      grid.remove_child (Guiyom.Widget.Widget_Access(child));
    end if;
    destroy_probe (child);
    destroy_grid (grid);
  exception
    when others =>
      if grid /= null and then child /= null and then
         Guiyom.Widget.Tester.has_child_for_test
           (grid.all, Guiyom.Widget.Widget_Access(child))
      then
        grid.remove_child (Guiyom.Widget.Widget_Access(child));
      end if;
      if child /= null then
        destroy_probe (child);
      end if;
      if grid /= null then
        destroy_grid (grid);
      end if;
      raise;
  end test_grid_failed_span_validation_rolls_back_completely;

  procedure test_grid_reassignment_keeps_one_cell
    (reporter : in out Clair.Test.Reporter.Context)
  is
    grid     : Guiyom.Widget.Layout.Grid.Grid_Access :=
      Guiyom.Widget.Layout.Grid.create;
    child    : Probe_Access := create_probe;
    found    : Boolean;
    row      : Natural;
    col      : Natural;
    row_span : Natural;
    col_span : Natural;
    before : Interfaces.Unsigned_64;
  begin
    grid.add_cell (Guiyom.Widget.Widget_Access(child), row => 1, column => 1);
    before := Guiyom.Widget.Tester.layout_revision_for_test (grid.all);
    grid.add_cell (Guiyom.Widget.Widget_Access(child), 1, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.layout_revision_for_test (grid.all) = before,
       "Equal Grid placement preserves its immutable plan revision");
    grid.add_cell
      (Guiyom.Widget.Widget_Access(child),
       row      => 2,
       column   => 3,
       row_span => 2,
       column_span => 4);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.layout_revision_for_test (grid.all) = before + 1,
       "Grid cell metadata-only re-placement fences stale off-LCBS work");
    before := Guiyom.Widget.Tester.layout_revision_for_test (grid.all);
    grid.add_cell (Guiyom.Widget.Widget_Access(child), 2, 3, 2, 4);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.layout_revision_for_test (grid.all) = before,
       "Repeated Grid cell re-placement is a strict revision no-op");
    Guiyom.Widget.Layout.Grid.Tester.cell_placement_for_test
      (grid.all, Guiyom.Widget.Widget_Access(child), found, row, col,
       row_span, col_span);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.child_count_for_test (grid.all) = 1 and then
       Guiyom.Widget.Layout.Grid.Tester.cell_count_for_test (grid.all) = 1 and then
       found and then row = 2 and then col = 3 and then
       row_span = 2 and then col_span = 4,
       "Reassigning one Grid child must replace its single placement instead " &
       "of publishing duplicate cell metadata.");

    destroy_grid (grid);
    child := null;
  exception
    when others =>
      if grid /= null then
        destroy_grid (grid);
      end if;
      child := null;
      raise;
  end test_grid_reassignment_keeps_one_cell;

  procedure test_box_padding_measurement_and_arrangement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    row : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    child : Probe_Access := create_sized_probe
      ((width => 5, height => 3), (width => 10, height => 7));
    result : Guiyom.Measure_Result;
  begin
    row.set_padding ((left => 2, top => 4, right => 3, bottom => 5));
    row.add_child (Guiyom.Widget.Widget_Access(child));
    row.measure (UNBOUNDED_CONSTRAINTS);
    result := row.get_measure_result;

    row.arrange ((x => 0, y => 0, width => 20, height => 20));
    Clair.Test.Assertions.assert_true
      (reporter,
       result.minimum = (width => 10, height => 12) and then
       result.preferred = (width => 15, height => 16) and then
       geometry_of (child) = (x => 2, y => 4, width => 10, height => 11),
       "Box padding must be added exactly once during measurement and define " &
       "the child inner rectangle during arrangement.");

    row.set_padding
      ((left   => Guiyom.Extent'last,
        top    => Guiyom.Extent'last,
        right  => Guiyom.Extent'last,
        bottom => Guiyom.Extent'last));
    row.measure (UNBOUNDED_CONSTRAINTS);
    result := row.get_measure_result;
    row.arrange ((x => 0, y => 0, width => 4, height => 6));

    Clair.Test.Assertions.assert_true
      (reporter,
       result.minimum.width = Guiyom.Extent'last and then
       result.minimum.height = Guiyom.Extent'last and then
       result.preferred.width = Guiyom.Extent'last and then
       result.preferred.height = Guiyom.Extent'last and then
       geometry_of (child) = (x => 4, y => 6, width => 0, height => 0),
       "Extreme Box padding must saturate measurement and collapse exhausted " &
       "inner axes to zero without coordinate wrap.");

    destroy_row (row);
    child := null;
  exception
    when others =>
      if row /= null then
        destroy_row (row);
      end if;
      child := null;
      raise;
  end test_box_padding_measurement_and_arrangement;

  procedure test_row_column_orientation_semantics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    row : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    column : Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       row.get_orientation = Guiyom.Widget.Layout.Box.Horizontal and then
       column.get_orientation = Guiyom.Widget.Layout.Box.Vertical,
       "Row and Column orientation must be immutable type semantics.");

    destroy_row (row);
    declare
      widget : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(column);
    begin
      Guiyom.Widget.destroy (widget);
      column := null;
    end;
  exception
    when others =>
      if row /= null then
        destroy_row (row);
      end if;
      if column /= null then
        declare
          widget : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(column);
        begin
          Guiyom.Widget.destroy (widget);
          column := null;
        exception
          when others =>
            null;
        end;
      end if;
      raise;
  end test_row_column_orientation_semantics;

  procedure test_box_layout_setters_noop_and_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    invalidations : aliased Natural := 0;
    parent : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe
        (layout_invalidation_counter => invalidations'access);
    row : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    rejected_after_destroy : Natural := 0;
  begin
    parent.add_child (Guiyom.Widget.Widget_Access(row));
    invalidations := 0;

    row.set_spacing (5);
    row.set_spacing (5);
    row.set_padding ((left => 1, top => 2, right => 3, bottom => 4));
    row.set_padding ((left => 1, top => 2, right => 3, bottom => 4));

    Clair.Test.Assertions.assert_true
      (reporter, invalidations = 2,
       "Box layout setters must invalidate once per effective change and keep " &
       "equal assignments as strict no-ops.");

    row.all.finalize;
    begin
      row.set_spacing (6);
    exception
      when Program_Error =>
        rejected_after_destroy := rejected_after_destroy + 1;
    end;
    begin
      row.set_padding (Guiyom.Widget.Layout.ZERO_INSETS);
    exception
      when Program_Error =>
        rejected_after_destroy := rejected_after_destroy + 1;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected_after_destroy = 2,
       "Box layout setters must reject new logical mutation after Alive " &
       "admission closes.");

    destroy_row (row);
    Guiyom.Widget.destroy (parent);
  exception
    when others =>
      if row /= null then
        destroy_row (row);
      end if;
      if parent /= null then
        Guiyom.Widget.destroy (parent);
      end if;
      raise;
  end test_box_layout_setters_noop_and_lifecycle;

  procedure test_grid_padding_measurement_and_arrangement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    grid : Guiyom.Widget.Layout.Grid.Grid_Access :=
      Guiyom.Widget.Layout.Grid.create;
    child : Probe_Access := create_sized_probe
      ((width => 5, height => 3), (width => 5, height => 3));
    result : Guiyom.Measure_Result;
  begin
    grid.set_padding ((left => 2, top => 4, right => 3, bottom => 5));
    grid.add_cell (Guiyom.Widget.Widget_Access(child), row => 1, column => 1);
    grid.measure (UNBOUNDED_CONSTRAINTS);
    result := grid.get_measure_result;
    grid.arrange ((x => 0, y => 0, width => 20, height => 20));

    Clair.Test.Assertions.assert_true
      (reporter,
       result.minimum = (width => 10, height => 12) and then
       result.preferred = (width => 10, height => 12) and then
       geometry_of (child) = (x => 2, y => 4, width => 15, height => 11),
       "Grid padding must contribute once to intrinsic size and constrain " &
       "track distribution to the resolved inner rectangle.");

    destroy_grid (grid);
    child := null;
  exception
    when others =>
      if grid /= null then
        destroy_grid (grid);
      end if;
      child := null;
      raise;
  end test_grid_padding_measurement_and_arrangement;

  procedure flow_test_fail_stop
    (failure : Ada.Exceptions.Exception_Occurrence) with No_Return;

  procedure flow_test_fail_stop
    (failure : Ada.Exceptions.Exception_Occurrence) is
  begin
    begin
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error,
         "Flow extraction fixture failure: " &
         Ada.Exceptions.Exception_Information (failure));
    exception
      when others => null;
    end;
    GNAT.OS_Lib.OS_Exit (87);
  end flow_test_fail_stop;

  -- These old-API tests run before extraction. Literal scalar expectations are
  -- independent of the new planner; callback mutation deliberately stays live.
  procedure test_flow_streaming_callbacks
    (reporter : in out Clair.Test.Reporter.Context)
  is
    flow : Guiyom.Widget.Layout.Flow.Flow_Access := null;
    first, second, third : Probe_Access;
    second_measures : aliased Natural := 0;
    first_arranges, second_arranges, third_arranges : aliased Natural := 0;
    bounded : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.finite_limit (10)),
       vertical => (minimum => 0, maximum => (kind => Guiyom.Unbounded)));
    previous_third : Guiyom.Rect;
  begin
    flow := Guiyom.Widget.Layout.Flow.create;
    first := create_probe (arrange_count => first_arranges'access);
    flow.add_child (Guiyom.Widget.Widget_Access(first));
    second := create_probe (measure_count => second_measures'access,
                            arrange_count => second_arranges'access);
    flow.add_child (Guiyom.Widget.Widget_Access(second));
    third := create_probe (arrange_count => third_arranges'access);
    flow.add_child (Guiyom.Widget.Widget_Access(third));
    first.minimum_size := (4, 2); first.preferred_size := (4, 2);
    second.minimum_size := (4, 3); second.preferred_size := (4, 3);
    third.minimum_size := (4, 9); third.preferred_size := (4, 9);
    first.flow_parent := flow;
    first.flow_next := Guiyom.Widget.Widget_Access(second);
    first.flow_hidden := Guiyom.Widget.Widget_Access(third);
    first.flow_mutate_measure := True;
    flow.measure (bounded);
    Clair.Test.Assertions.assert_true
      (reporter, flow.get_measure_result =
         (minimum => (4, 8), preferred => (4, 8)) and then
       second_measures = 2 and then second.get_measure_result =
         (minimum => (4, 3), preferred => (4, 3)) and then
       not third.is_visible,
       "Flow packs after each measure callback, observes changed spacing and " &
       "next visibility, and still measures the next child in iteration order.");

    first.flow_mutate_measure := False;
    flow.set_spacing (0);
    third.set_visible (True);
    flow.measure (UNBOUNDED_CONSTRAINTS);
    flow.arrange ((0, 0, 30, 20));
    previous_third := third.get_geometry;
    first_arranges := 0; second_arranges := 0; third_arranges := 0;
    second_measures := 0;
    first.flow_mutate_arrange := True;
    flow.arrange ((0, 0, 10, 20));
    Clair.Test.Assertions.assert_true
      (reporter, first.get_geometry = (0, 0, 4, 2) and then
       second.get_geometry = (0, 5, 6, 5) and then
       third.get_geometry = previous_third and then
       first_arranges = 1 and then second_arranges = 1 and then
       third_arranges = 0 and then second_measures = 1,
       "Flow arrangement reads each next child's current measurement and " &
       "visibility after the preceding callback, without implicit remeasure.");
    destroy_flow (flow);
  exception
    when failure : others =>
      -- Any unexpected construction/callback/cleanup failure is terminal;
      -- never retry an uncertain destroy or unwind borrowed counter storage.
      flow_test_fail_stop (failure);
  end test_flow_streaming_callbacks;

  procedure test_flow_callback_failure_timing
    (reporter : in out Clair.Test.Reporter.Context)
  is
    flow : Guiyom.Widget.Layout.Flow.Flow_Access := null;
    first, second, third : Probe_Access;
    first_count, second_count, third_count : aliased Natural := 0;
    old_root, old_second, old_third : Guiyom.Rect;
    rejected : Boolean := False;
  begin
    flow := Guiyom.Widget.Layout.Flow.create;
    first := create_probe (arrange_count => first_count'access);
    flow.add_child (Guiyom.Widget.Widget_Access(first));
    second := create_probe (arrange_count => second_count'access);
    flow.add_child (Guiyom.Widget.Widget_Access(second));
    third := create_probe (arrange_count => third_count'access);
    flow.add_child (Guiyom.Widget.Widget_Access(third));
    flow.measure (UNBOUNDED_CONSTRAINTS);
    flow.arrange ((0, 0, 30, 20));
    old_root := flow.get_geometry;
    old_second := second.get_geometry;
    old_third := third.get_geometry;
    first_count := 0; second_count := 0; third_count := 0;
    flow.set_spacing (2);
    second.flow_raise_arrange := True;
    begin
      flow.arrange ((0, 0, 6, 20));
    exception
      when failure : Constraint_Error =>
        rejected := Ada.Exceptions.Exception_Message (failure) =
          "Flow streaming callback failure";
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected and then first_count = 1 and then
       second_count = 1 and then third_count = 0 and then
       first.get_geometry = (0, 0, 6, 5) and then
       second.get_geometry = old_second and then
       third.get_geometry = old_third and then flow.get_geometry = old_root,
       "Legacy Flow preserves callback failure timing: earlier child commits, " &
       "throwing/later children and root retain old Geometry, no replay.");
    second.flow_raise_arrange := False;
    destroy_flow (flow);
  exception
    when failure : others => flow_test_fail_stop (failure);
  end test_flow_callback_failure_timing;

  procedure test_flow_exact_boundaries_and_clipped_rows
    (reporter : in out Clair.Test.Reporter.Context)
  is
    flow : Guiyom.Widget.Layout.Flow.Flow_Access := null;
    first, second, third : Probe_Access;
    constraints : Guiyom.Measure_Constraints := UNBOUNDED_CONSTRAINTS;
  begin
    flow := Guiyom.Widget.Layout.Flow.create;
    flow.set_spacing (1);
    first := create_sized_probe ((4, 10), (4, 10));
    flow.add_child (Guiyom.Widget.Widget_Access(first));
    second := create_sized_probe ((4, 10), (4, 10));
    flow.add_child (Guiyom.Widget.Widget_Access(second));
    third := create_sized_probe ((4, 10), (4, 10));
    flow.add_child (Guiyom.Widget.Widget_Access(third));
    flow.measure (constraints);
    Clair.Test.Assertions.assert_true
      (reporter, flow.get_measure_result =
         (minimum => (14, 10), preferred => (14, 10)),
       "Unbounded Flow keeps all three preferred extents in one row.");
    constraints.horizontal.maximum := Guiyom.finite_limit (9);
    flow.measure (constraints);
    Clair.Test.Assertions.assert_true
      (reporter, flow.get_measure_result =
         (minimum => (9, 21), preferred => (9, 21)),
       "Exact width equality fits two children; only the third wraps.");
    constraints.horizontal.maximum := Guiyom.finite_limit (8);
    flow.measure (constraints);
    Clair.Test.Assertions.assert_true
      (reporter, flow.get_measure_result =
         (minimum => (4, 32), preferred => (4, 32)),
       "One less than the exact boundary wraps every child.");
    constraints.horizontal.maximum := Guiyom.finite_limit (0);
    flow.measure (constraints);
    Clair.Test.Assertions.assert_true
      (reporter, flow.get_measure_result =
         (minimum => (0, 32), preferred => (0, 32)),
       "Zero width still creates three participating rows and two gaps.");
    flow.measure (UNBOUNDED_CONSTRAINTS);
    flow.arrange ((0, 0, 4, 3));
    Clair.Test.Assertions.assert_true
      (reporter, first.get_geometry = (0, 0, 4, 3) and then
       second.get_geometry = (0, 4, 4, 0) and then
       third.get_geometry = (0, 5, 4, 0),
       "Flow advances by clipped row height, not prior preferred height; " &
       "fully clipped later rows retain their spacing.");
    destroy_flow (flow);
  exception
    when failure : others => flow_test_fail_stop (failure);
  end test_flow_exact_boundaries_and_clipped_rows;

  procedure test_flow_wraps_with_bounded_width
    (reporter : in out Clair.Test.Reporter.Context)
  is
    flow : Guiyom.Widget.Layout.Flow.Flow_Access :=
      Guiyom.Widget.Layout.Flow.create;
    first  : Probe_Access := create_sized_probe
      ((width => 40, height => 10), (width => 40, height => 10));
    second : Probe_Access := create_sized_probe
      ((width => 40, height => 10), (width => 40, height => 10));
    third  : Probe_Access := create_sized_probe
      ((width => 40, height => 10), (width => 40, height => 10));
    bounded : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.finite_limit (100)),
       vertical   => (minimum => 0, maximum => (kind => Guiyom.Unbounded)));
    result : Guiyom.Measure_Result;
  begin
    flow.set_spacing (5);
    flow.set_padding ((left => 2, top => 3, right => 2, bottom => 3));
    flow.add_child (Guiyom.Widget.Widget_Access(first));
    flow.add_child (Guiyom.Widget.Widget_Access(second));
    flow.add_child (Guiyom.Widget.Widget_Access(third));

    flow.measure (bounded);
    result := flow.get_measure_result;
    flow.arrange ((x => 0, y => 0, width => 100, height => 100));

    Clair.Test.Assertions.assert_true
      (reporter,
       result.minimum = (width => 89, height => 31) and then
       result.preferred = (width => 89, height => 31) and then
       geometry_of (first) = (x => 2, y => 3, width => 40, height => 10) and then
       geometry_of (second) = (x => 47, y => 3, width => 40, height => 10) and then
       geometry_of (third) = (x => 2, y => 18, width => 40, height => 10),
       "Flow must wrap at the finite inner width while preserving padding and " &
       "uniform child/line gaps.");

    destroy_flow (flow);
    first := null;
    second := null;
    third := null;
  exception
    when others =>
      if flow /= null then
        destroy_flow (flow);
      end if;
      first := null;
      second := null;
      third := null;
      raise;
  end test_flow_wraps_with_bounded_width;

  procedure test_flow_hidden_child_does_not_create_gap_or_line
    (reporter : in out Clair.Test.Reporter.Context)
  is
    flow : Guiyom.Widget.Layout.Flow.Flow_Access :=
      Guiyom.Widget.Layout.Flow.create;
    first  : Probe_Access := create_sized_probe
      ((width => 40, height => 10), (width => 40, height => 10));
    hidden : Probe_Access := create_sized_probe
      ((width => 40, height => 10), (width => 40, height => 10));
    third  : Probe_Access := create_sized_probe
      ((width => 40, height => 10), (width => 40, height => 10));
    bounded : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.finite_limit (100)),
       vertical   => (minimum => 0, maximum => (kind => Guiyom.Unbounded)));
    result : Guiyom.Measure_Result;
  begin
    flow.set_spacing (5);
    flow.set_padding ((left => 2, top => 3, right => 2, bottom => 3));
    flow.add_child (Guiyom.Widget.Widget_Access(first));
    flow.add_child (Guiyom.Widget.Widget_Access(hidden));
    flow.add_child (Guiyom.Widget.Widget_Access(third));
    hidden.set_visible (False);

    flow.measure (bounded);
    result := flow.get_measure_result;
    flow.arrange ((x => 0, y => 0, width => 100, height => 100));

    Clair.Test.Assertions.assert_true
      (reporter,
       result.minimum = (width => 89, height => 16) and then
       result.preferred = (width => 89, height => 16) and then
       geometry_of (first) = (x => 2, y => 3, width => 40, height => 10) and then
       geometry_of (third) = (x => 47, y => 3, width => 40, height => 10),
       "Hidden Flow children must not contribute gap, line height, or ordinary " &
       "arrangement participation.");

    destroy_flow (flow);
    first := null;
    hidden := null;
    third := null;
  exception
    when others =>
      if flow /= null then
        destroy_flow (flow);
      end if;
      first := null;
      hidden := null;
      third := null;
      raise;
  end test_flow_hidden_child_does_not_create_gap_or_line;

  procedure test_flow_setters_noop_and_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    invalidations : aliased Natural := 0;
    parent : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe
        (layout_invalidation_counter => invalidations'access);
    flow : Guiyom.Widget.Layout.Flow.Flow_Access :=
      Guiyom.Widget.Layout.Flow.create;
    rejected_after_destroy : Natural := 0;
  begin
    parent.add_child (Guiyom.Widget.Widget_Access(flow));
    invalidations := 0;

    flow.set_spacing (8);
    flow.set_spacing (8);
    flow.set_padding ((left => 1, top => 2, right => 3, bottom => 4));
    flow.set_padding ((left => 1, top => 2, right => 3, bottom => 4));

    Clair.Test.Assertions.assert_true
      (reporter, invalidations = 2,
       "Flow spacing and padding must invalidate once per effective change and " &
       "keep equal assignments as strict no-ops.");

    flow.all.finalize;
    begin
      flow.set_spacing (9);
    exception
      when Program_Error =>
        rejected_after_destroy := rejected_after_destroy + 1;
    end;
    begin
      flow.set_padding (Guiyom.Widget.Layout.ZERO_INSETS);
    exception
      when Program_Error =>
        rejected_after_destroy := rejected_after_destroy + 1;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, rejected_after_destroy = 2,
       "Flow layout setters must reject new logical mutation after Alive " &
       "admission closes.");

    destroy_flow (flow);
    Guiyom.Widget.destroy (parent);
  exception
    when others =>
      if flow /= null then
        destroy_flow (flow);
      end if;
      if parent /= null then
        Guiyom.Widget.destroy (parent);
      end if;
      raise;
  end test_flow_setters_noop_and_lifecycle;

  procedure test_flow_measurement_order_and_zero_height_gap
    (reporter : in out Clair.Test.Reporter.Context)
  is
    flow : Guiyom.Widget.Layout.Flow.Flow_Access :=
      Guiyom.Widget.Layout.Flow.create;
    first  : Probe_Access := create_sized_probe
      ((width => 40, height => 10), (width => 60, height => 10));
    second : Probe_Access := create_sized_probe
      ((width => 40, height => 10), (width => 60, height => 10));
    bounded : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.finite_limit (100)),
       vertical   => (minimum => 0, maximum => (kind => Guiyom.Unbounded)));
    result : Guiyom.Measure_Result;
    zero_flow : Guiyom.Widget.Layout.Flow.Flow_Access :=
      Guiyom.Widget.Layout.Flow.create;
    zero_first : Probe_Access := create_sized_probe
      ((width => 40, height => 0), (width => 40, height => 0));
    zero_second : Probe_Access := create_sized_probe
      ((width => 40, height => 0), (width => 40, height => 0));
    narrow : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.finite_limit (50)),
       vertical   => (minimum => 0, maximum => (kind => Guiyom.Unbounded)));
    zero_result : Guiyom.Measure_Result;
  begin
    flow.add_child (Guiyom.Widget.Widget_Access(first));
    flow.add_child (Guiyom.Widget.Widget_Access(second));
    flow.measure (bounded);
    result := flow.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       result.minimum = (width => 80, height => 10) and then
       result.preferred = (width => 80, height => 20),
       "Flow measurement must remain ordered when minimum extents fit one line " &
       "but preferred extents wrap into multiple lines.");

    zero_flow.set_spacing (5);
    zero_flow.add_child (Guiyom.Widget.Widget_Access(zero_first));
    zero_flow.add_child (Guiyom.Widget.Widget_Access(zero_second));
    zero_flow.measure (narrow);
    zero_result := zero_flow.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       zero_result.minimum = (width => 40, height => 5) and then
       zero_result.preferred = (width => 40, height => 5),
       "Flow line gap must remain present between participating zero-height " &
       "lines instead of depending on accumulated height being nonzero.");

    destroy_flow (flow);
    first := null;
    second := null;
    destroy_flow (zero_flow);
    zero_first := null;
    zero_second := null;
  exception
    when others =>
      if flow /= null then
        destroy_flow (flow);
      end if;
      if zero_flow /= null then
        destroy_flow (zero_flow);
      end if;
      first := null;
      second := null;
      zero_first := null;
      zero_second := null;
      raise;
  end test_flow_measurement_order_and_zero_height_gap;

  procedure test_flow_large_child_count_is_bounded_and_nonrecursive
    (reporter : in out Clair.Test.Reporter.Context)
  is
    CHILD_COUNT : constant Positive := 4_096;
    measure_count : aliased Natural := 0;
    arrange_count : aliased Natural := 0;
    flow : Guiyom.Widget.Layout.Flow.Flow_Access :=
      Guiyom.Widget.Layout.Flow.create;
    bounded : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.finite_limit (64)),
       vertical   => (minimum => 0, maximum => (kind => Guiyom.Unbounded)));
    result : Guiyom.Measure_Result;
  begin
    for index in 1 .. CHILD_COUNT loop
      declare
        child : constant Probe_Access := create_probe
          (measure_count => measure_count'access,
           arrange_count => arrange_count'access);
      begin
        child.minimum_size := (width => 1, height => 1);
        child.preferred_size := (width => 1, height => 1);
        flow.add_child (Guiyom.Widget.Widget_Access(child));
      end;
    end loop;

    flow.measure (bounded);
    result := flow.get_measure_result;
    flow.arrange ((x => 0, y => 0, width => 64, height => 64));

    Clair.Test.Assertions.assert_true
      (reporter,
       measure_count = CHILD_COUNT and then
       arrange_count = CHILD_COUNT and then
       result.minimum = (width => 64, height => 64) and then
       result.preferred = (width => 64, height => 64),
       "Flow must process a 4,096-child tree without recursive depth, auxiliary " &
       "row storage, or repeated child measurement/arrangement.");

    destroy_flow (flow);
  exception
    when others =>
      if flow /= null then
        destroy_flow (flow);
      end if;
      raise;
  end test_flow_large_child_count_is_bounded_and_nonrecursive;

  procedure test_grid_finite_cell_measurement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    grid : Guiyom.Widget.Layout.Grid.Grid_Access := null;
    column : Guiyom.Widget.Layout.Column.Column_Access;
    wrapped, following, peer : Probe_Access;
    constraints : Guiyom.Measure_Constraints := UNBOUNDED_CONSTRAINTS;
    procedure check_width (expected : Guiyom.Extent) is
    begin
      grid.measure (constraints);
      Clair.Test.Assertions.assert_true
        (reporter,
         wrapped.seen_constraints.horizontal.maximum.kind in Guiyom.Finite
         and then wrapped.seen_constraints.horizontal.maximum.value = expected
         and then wrapped.seen_constraints.vertical.maximum.kind in Guiyom.Unbounded,
         "Nested Column receives the exact finite Grid cell width, not the whole Grid");
    end check_width;
  begin
    grid := Guiyom.Widget.Layout.Grid.create;
    column := Guiyom.Widget.Layout.Column.create;
    grid.add_cell (Guiyom.Widget.Widget_Access(column), 1, 1);
    wrapped := create_probe;
    column.add_child (Guiyom.Widget.Widget_Access(wrapped));
    wrapped.width_sensitive := True;
    following := create_probe;
    column.add_child (Guiyom.Widget.Widget_Access(following));
    peer := create_probe;
    grid.add_cell (Guiyom.Widget.Widget_Access(peer), 1, 2);
    grid.set_spacing (16);
    constraints.horizontal.maximum := Guiyom.finite_limit (776);
    check_width (380);
    Clair.Test.Assertions.assert_true
      (reporter, column.get_measure_result.preferred.height = 48 and then
       grid.get_measure_result.preferred.height = 48,
       "Finite half-width measurement includes wrapped height before the following child");
    grid.arrange ((0, 0, 776, 48));
    Clair.Test.Assertions.assert_true
      (reporter, wrapped.get_geometry.width = 380 and then
       following.get_geometry.y >=
         wrapped.get_geometry.y + wrapped.get_measure_result.preferred.height,
       "Following child starts after the width-sensitive preferred height");

    grid.set_column_weight (1, 1);
    grid.set_column_weight (2, 3);
    check_width (190);
    grid.add_cell (Guiyom.Widget.Widget_Access(column), 1, 1, column_span => 2);
    check_width (776);
    grid.add_cell (Guiyom.Widget.Widget_Access(column), 1, 1);
    grid.set_column_weight (1, 0);
    check_width (0);
    grid.set_column_weight (2, 0);
    check_width (380);
    grid.set_padding ((left => 2, top => 3, right => 4, bottom => 5));
    check_width (377);
    constraints.horizontal.maximum := Guiyom.finite_limit (10);
    check_width (0);
    grid.measure (UNBOUNDED_CONSTRAINTS);
    Clair.Test.Assertions.assert_true
      (reporter,
       wrapped.seen_constraints.horizontal.maximum.kind in Guiyom.Unbounded
       and then wrapped.get_measure_result.preferred.height = 5,
       "Unbounded Grid measurement preserves the unwrapped intrinsic request");
    destroy_grid (grid);
  exception
    when failure : others => flow_test_fail_stop (failure);
  end test_grid_finite_cell_measurement;

  procedure test_grid_intrinsic_measurement_uses_weights_and_spans
    (reporter : in out Clair.Test.Reporter.Context)
  is
    grid : Guiyom.Widget.Layout.Grid.Grid_Access :=
      Guiyom.Widget.Layout.Grid.create;
    first : Probe_Access := create_sized_probe
      ((width => 5, height => 2), (width => 10, height => 5));
    second : Probe_Access := create_sized_probe
      ((width => 7, height => 3), (width => 20, height => 6));
    spanning : Probe_Access := create_sized_probe
      ((width => 20, height => 1), (width => 40, height => 2));
    result : Guiyom.Measure_Result;
  begin
    grid.set_column_weight (1, 1);
    grid.set_column_weight (2, 2);
    grid.set_spacing (2);
    grid.add_cell (Guiyom.Widget.Widget_Access(first), row => 1, column => 1);
    grid.add_cell (Guiyom.Widget.Widget_Access(second), row => 1, column => 2);
    grid.add_cell
      (Guiyom.Widget.Widget_Access(spanning),
       row => 1, column => 1, column_span => 2);

    -- Committed Geometry must never become intrinsic-size input.
    grid.arrange ((x => 0, y => 0, width => 500, height => 400));
    grid.measure (UNBOUNDED_CONSTRAINTS);
    result := grid.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       result.minimum = (width => 20, height => 3) and then
       result.preferred = (width => 40, height => 6),
       "Grid intrinsic measurement must derive from visible child sizes, " &
       "weights, spans, and gap rather than committed Geometry.");

    destroy_grid (grid);
    first := null;
    second := null;
    spanning := null;
  exception
    when others =>
      if grid /= null then
        destroy_grid (grid);
      end if;
      first := null;
      second := null;
      spanning := null;
      raise;
  end test_grid_intrinsic_measurement_uses_weights_and_spans;

  procedure test_grid_hidden_high_cell_does_not_expand_measurement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    grid : Guiyom.Widget.Layout.Grid.Grid_Access :=
      Guiyom.Widget.Layout.Grid.create;
    visible : Probe_Access := create_sized_probe
      ((width => 5, height => 5), (width => 5, height => 5));
    hidden : Probe_Access := create_sized_probe
      ((width => 100, height => 100), (width => 100, height => 100));
    result : Guiyom.Measure_Result;
  begin
    grid.set_spacing (1);
    grid.add_cell
      (Guiyom.Widget.Widget_Access(hidden),
       row => Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS,
       column => Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS);
    hidden.set_visible (False);
    grid.add_cell
      (Guiyom.Widget.Widget_Access(visible), row => 1, column => 1);

    grid.measure (UNBOUNDED_CONSTRAINTS);
    result := grid.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       result.minimum = (width => 5, height => 5) and then
       result.preferred = (width => 5, height => 5),
       "A hidden high-index Grid cell must not create ordinary track gaps or " &
       "intrinsic extent.");

    destroy_grid (grid);
    visible := null;
    hidden := null;
  exception
    when others =>
      if grid /= null then
        destroy_grid (grid);
      end if;
      visible := null;
      hidden := null;
      raise;
  end test_grid_hidden_high_cell_does_not_expand_measurement;

  procedure test_grid_setters_validate_noop_and_invalidate
    (reporter : in out Clair.Test.Reporter.Context)
  is
    invalidations : aliased Natural := 0;
    parent : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe
        (layout_invalidation_counter => invalidations'access);
    grid : Guiyom.Widget.Layout.Grid.Grid_Access :=
      Guiyom.Widget.Layout.Grid.create;
    over_bound_rejected : Boolean := False;
    before : Interfaces.Unsigned_64;
  begin
    parent.add_child (Guiyom.Widget.Widget_Access(grid));
    invalidations := 0;
    before := Guiyom.Widget.Tester.layout_revision_for_test (grid.all);

    grid.set_row_weight (1, 2);
    grid.set_row_weight (1, 2);
    grid.set_column_weight (1, 3);
    grid.set_column_weight (1, 3);
    grid.set_spacing (4);
    grid.set_spacing (4);
    grid.set_padding ((left => 1, top => 2, right => 3, bottom => 4));
    grid.set_padding ((left => 1, top => 2, right => 3, bottom => 4));

    -- An unmaterialized default weight is already semantically 1 and must not
    -- allocate a dense definition vector or schedule layout work.
    grid.set_row_weight
      (Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS, 1);

    begin
      grid.set_row_weight
        (Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS + 1, 2);
    exception
      when Constraint_Error =>
        over_bound_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       invalidations = 4 and then
       over_bound_rejected and then
       Guiyom.Widget.Tester.layout_revision_for_test (grid.all) =
         before + 4 and then
       Guiyom.Widget.Layout.Grid.Tester.spacing_for_test (grid.all) = 4 and then
       Guiyom.Widget.Layout.Grid.Tester.row_definition_count_for_test
         (grid.all) = 1 and then
       Guiyom.Widget.Layout.Grid.Tester.col_definition_count_for_test
         (grid.all) = 1,
       "Grid setters must validate before mutation, treat equal/default " &
       "assignments as strict no-ops, and invalidate only real changes.");

    -- Terminal saturation closes prepared-input admission without wrapping
    -- or rejecting valid existing legacy Grid mutations.
    Guiyom.Widget.Tester.set_layout_revision_for_test
      (grid.all, Interfaces.Unsigned_64'Last - 1);
    grid.set_spacing (5);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.layout_revision_for_test (grid.all) =
         Interfaces.Unsigned_64'Last,
       "Grid local revision reaches terminal prepared-admission fence");
    grid.set_spacing (6);
    grid.set_column_weight (1, 5);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.layout_revision_for_test (grid.all) =
         Interfaces.Unsigned_64'Last and then
       Guiyom.Widget.Layout.Grid.Tester.spacing_for_test (grid.all) = 6,
       "Terminal Grid revision never wraps while legacy mutation remains live");

    Guiyom.Widget.destroy (parent);
    grid := null;
  exception
    when others =>
      if parent /= null then
        Guiyom.Widget.destroy (parent);
      end if;
      grid := null;
      raise;
  end test_grid_setters_validate_noop_and_invalidate;

  procedure test_grid_planning_captured_values
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Planning renames Guiyom.Widget.Layout.Grid.Planning;
    use type Planning.Track_Weights;
    grid : Guiyom.Widget.Layout.Grid.Grid_Access :=
      Guiyom.Widget.Layout.Grid.create;
    token : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    frozen : Planning.Track_Weights (1 .. 3);
    updated : Planning.Track_Weights (1 .. 3);
    col_ends : Planning.Endpoints (0 .. 3);
    row_ends : Planning.Endpoints (0 .. 2);
    total : Planning.Wide_Weight;
    rectangle : Guiyom.Rect;
    too_short : Planning.Endpoints (0 .. 2);
    rejected : Boolean := False;
  begin
    grid.set_column_weight (1, 3);
    grid.acquire (token);
    acquired := True;
    frozen := Planning.capture_weights_locked (grid.all, 3, False);
    -- Release may fail after consuming its token. Never retry ambiguously.
    acquired := False;
    Guiyom.Widget.release (token);

    grid.set_column_weight (1, 1);
    grid.acquire (token);
    acquired := True;
    updated := Planning.capture_weights_locked (grid.all, 3, False);
    -- Release may fail after consuming its token. Never retry ambiguously.
    acquired := False;
    Guiyom.Widget.release (token);
    Clair.Test.Assertions.assert_true
      (reporter,
       frozen = [3, 1, 1] and then updated = [1, 1, 1],
       "Grid track capture remains immutable after live LCBS mutation");

    Planning.fill_weight_prefix (frozen, col_ends, total);
    Clair.Test.Assertions.assert_true
      (reporter,
       total = 5 and then col_ends(0) = 0 and then
       col_ends(1) = 3 and then col_ends(2) = 4 and then
       col_ends(3) = 5 and then
       Planning.prefix_span_weight (col_ends(0), col_ends(2)) = 4,
       "Captured Grid weights have exact bounded cumulative prefixes");

    Planning.distribute_axis (frozen, 300, 4, col_ends);
    Planning.distribute_axis ([2, 2], 160, 4, row_ends);
    Clair.Test.Assertions.assert_true
      (reporter,
       col_ends(1) = 175 and then col_ends(2) = 237 and then
       col_ends(3) = 300 and then
       row_ends(1) = 78 and then row_ends(2) = 160,
       "Shared Grid cumulative track distribution conserves exact extent");

    rectangle := Planning.cell_rectangle
      (prior_row   => row_ends(1),
       final_row   => row_ends(2),
       prior_col   => col_ends(1),
       final_col   => col_ends(2),
       first_row   => False,
       first_col   => False,
       allocation  => (x => 0, y => 0, width => 300, height => 160),
       padding     => Guiyom.Widget.Layout.ZERO_INSETS,
       gap         => 4);
    Clair.Test.Assertions.assert_true
      (reporter,
       rectangle = (x => 179, y => 82, width => 58, height => 78),
       "Shared Grid cell allocation consumes only captured scalar endpoints");

    Planning.distribute_axis ([0, 0, 0], 10, 1, col_ends);
    Clair.Test.Assertions.assert_true
      (reporter,
       col_ends(1) = 2 and then col_ends(2) = 6 and then
       col_ends(3) = 10 and then
       Planning.content_track_extent (10, 4, 3) = 2 and then
       Planning.required_axis_track_space (100, 5, 3, 3, 1) = 167,
       "Zero-weight Grid fallback and span arithmetic share the solver");

    begin
      Planning.fill_weight_prefix (frozen, too_short, total);
    exception
      when Program_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected,
       "Grid pure planning rejects insufficient endpoint storage");

    destroy_grid (grid);
  exception
    when others =>
      if acquired then
        Guiyom.Widget.release (token);
      end if;
      if grid /= null then destroy_grid (grid); end if;
      raise;
  end test_grid_planning_captured_values;

  procedure test_grid_track_bound_rejects_before_dense_growth
    (reporter : in out Clair.Test.Reporter.Context)
  is
    grid : Guiyom.Widget.Layout.Grid.Grid_Access :=
      Guiyom.Widget.Layout.Grid.create;
    accepted : Probe_Access := create_probe;
    rejected : Probe_Access := create_probe;
    row_over_rejected : Boolean := False;
    col_over_rejected : Boolean := False;
    cell_over_rejected : Boolean := False;
  begin
    grid.set_row_weight
      (Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS, 2);
    grid.set_column_weight
      (Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS, 2);

    begin
      grid.set_row_weight
        (Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS + 1, 2);
    exception
      when Constraint_Error =>
        row_over_rejected := True;
    end;
    begin
      grid.set_column_weight
        (Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS + 1, 2);
    exception
      when Constraint_Error =>
        col_over_rejected := True;
    end;

    grid.add_cell
      (Guiyom.Widget.Widget_Access(accepted),
       row => Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS,
       column => Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS);

    begin
      grid.add_cell
        (Guiyom.Widget.Widget_Access(rejected),
         row => Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS,
         column => 1,
         row_span => 2);
    exception
      when Constraint_Error =>
        cell_over_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       row_over_rejected and then col_over_rejected and then
       cell_over_rejected and then
       Guiyom.Widget.Layout.Grid.Tester.row_definition_count_for_test
         (grid.all) = Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS and then
       Guiyom.Widget.Layout.Grid.Tester.col_definition_count_for_test
         (grid.all) = Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS and then
       Guiyom.Widget.Tester.child_count_for_test (grid.all) = 1 and then
       not Guiyom.Widget.Tester.has_child_for_test
         (grid.all, Guiyom.Widget.Widget_Access(rejected)),
       "Grid track admission must accept the documented boundary and reject " &
       "larger index-derived work before child publication or dense growth.");

    destroy_probe (rejected);
    destroy_grid (grid);
    accepted := null;
  exception
    when others =>
      if rejected /= null then
        destroy_probe (rejected);
      end if;
      if grid /= null then
        destroy_grid (grid);
      end if;
      accepted := null;
      raise;
  end test_grid_track_bound_rejects_before_dense_growth;

  procedure test_grid_track_bound_executes_layout
    (reporter : in out Clair.Test.Reporter.Context)
  is
    grid : Guiyom.Widget.Layout.Grid.Grid_Access :=
      Guiyom.Widget.Layout.Grid.create;
    child : Probe_Access := create_sized_probe
      ((width => 1, height => 1), (width => 1, height => 1));
    result : Guiyom.Measure_Result;
    geometry : Guiyom.Rect;
    bound : constant Guiyom.Coord :=
      Guiyom.Coord(Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS);
  begin
    grid.add_cell
      (Guiyom.Widget.Widget_Access(child),
       row => Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS,
       column => Guiyom.Widget.Layout.Grid.MAX_TRACKS_PER_AXIS);

    grid.measure (UNBOUNDED_CONSTRAINTS);
    result := grid.get_measure_result;
    grid.arrange ((x => 0, y => 0, width => bound, height => bound));
    geometry := geometry_of (child);

    Clair.Test.Assertions.assert_true
      (reporter,
       result.minimum = (width => bound, height => bound) and then
       result.preferred = (width => bound, height => bound) and then
       geometry =
         (x => bound - 1, y => bound - 1, width => 1, height => 1),
       "The exact Grid track admission boundary must complete bounded " &
       "measurement and arrangement without sparse index amplification beyond " &
       "the documented O(track) limit.");

    destroy_grid (grid);
    child := null;
  exception
    when others =>
      if grid /= null then
        destroy_grid (grid);
      end if;
      child := null;
      raise;
  end test_grid_track_bound_executes_layout;

  procedure test_grid_extreme_weight_distribution_is_exact
    (reporter : in out Clair.Test.Reporter.Context)
  is
    grid : Guiyom.Widget.Layout.Grid.Grid_Access :=
      Guiyom.Widget.Layout.Grid.create;
    first  : Probe_Access := create_probe;
    second : Probe_Access := create_probe;
    third  : Probe_Access := create_probe;
    first_geometry  : Guiyom.Rect;
    second_geometry : Guiyom.Rect;
    third_geometry  : Guiyom.Rect;
  begin
    grid.set_spacing (1);
    grid.set_column_weight (1, Natural'last);
    grid.set_column_weight (2, Natural'last);
    grid.set_column_weight (3, Natural'last - 1);
    grid.add_cell (Guiyom.Widget.Widget_Access(first), row => 1, column => 1);
    grid.add_cell (Guiyom.Widget.Widget_Access(second), row => 1, column => 2);
    grid.add_cell (Guiyom.Widget.Widget_Access(third), row => 1, column => 3);

    grid.arrange
      ((x => 0, y => 0, width => Guiyom.Coord'last, height => 10));
    first_geometry := geometry_of (first);
    second_geometry := geometry_of (second);
    third_geometry := geometry_of (third);

    Clair.Test.Assertions.assert_true
      (reporter,
       first_geometry.x = 0 and then
       second_geometry.x = first_geometry.x + first_geometry.width + 1 and then
       third_geometry.x = second_geometry.x + second_geometry.width + 1 and then
       third_geometry.x + third_geometry.width = Guiyom.Coord'last and then
       first_geometry.width >= 0 and then second_geometry.width >= 0 and then
       third_geometry.width >= 0,
       "Extreme Grid weights must conserve the complete allocation without " &
       "multiplication overflow or negative extents.");

    grid.arrange
      ((x => 0, y => 0, width => Guiyom.Coord'last, height => 10));
    Clair.Test.Assertions.assert_true
      (reporter,
       geometry_of (first) = first_geometry and then
       geometry_of (second) = second_geometry and then
       geometry_of (third) = third_geometry,
       "Extreme Grid distribution must remain deterministic.");

    destroy_grid (grid);
    first := null;
    second := null;
    third := null;
  exception
    when others =>
      if grid /= null then
        destroy_grid (grid);
      end if;
      first := null;
      second := null;
      third := null;
      raise;
  end test_grid_extreme_weight_distribution_is_exact;

  procedure test_grid_zero_total_weight_conserves_allocation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    grid : Guiyom.Widget.Layout.Grid.Grid_Access :=
      Guiyom.Widget.Layout.Grid.create;
    first  : Probe_Access := create_probe;
    second : Probe_Access := create_probe;
    third  : Probe_Access := create_probe;
  begin
    grid.set_spacing (1);
    grid.set_column_weight (1, 0);
    grid.set_column_weight (2, 0);
    grid.set_column_weight (3, 0);
    grid.add_cell (Guiyom.Widget.Widget_Access(first), row => 1, column => 1);
    grid.add_cell (Guiyom.Widget.Widget_Access(second), row => 1, column => 2);
    grid.add_cell (Guiyom.Widget.Widget_Access(third), row => 1, column => 3);

    grid.arrange ((x => 0, y => 0, width => 10, height => 4));

    Clair.Test.Assertions.assert_true
      (reporter,
       geometry_of (first) = (x => 0, y => 0, width => 2, height => 4) and then
       geometry_of (second) = (x => 3, y => 0, width => 3, height => 4) and then
       geometry_of (third) = (x => 7, y => 0, width => 3, height => 4),
       "All-zero Grid weights must use deterministic equal cumulative shares " &
       "and conserve tracks plus gaps exactly.");

    destroy_grid (grid);
    first := null;
    second := null;
    third := null;
  exception
    when others =>
      if grid /= null then
        destroy_grid (grid);
      end if;
      first := null;
      second := null;
      third := null;
      raise;
  end test_grid_zero_total_weight_conserves_allocation;

  procedure test_stack_detach_clears_active_child
    (reporter : in out Clair.Test.Reporter.Context)
  is
    stack : Guiyom.Widget.Layout.Stack.Stack_Access :=
      Guiyom.Widget.Layout.Stack.create;
    child : Probe_Access := create_probe;
  begin
    stack.add_child (Guiyom.Widget.Widget_Access(child));
    stack.set_visible_child (Guiyom.Widget.Widget_Access(child));
    stack.remove_child (Guiyom.Widget.Widget_Access(child));

    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Layout.Stack.Tester.active_child_is_for_test
         (stack.all, Guiyom.Widget.Widget_Access(child)),
       "Stack detach must clear a selected child before tree ownership ends.");

    destroy_probe (child);
    destroy_stack (stack);
  exception
    when others =>
      if stack /= null and then child /= null and then
         Guiyom.Widget.Tester.has_child_for_test
           (stack.all, Guiyom.Widget.Widget_Access(child))
      then
        stack.remove_child (Guiyom.Widget.Widget_Access(child));
      end if;
      if child /= null then
        destroy_probe (child);
      end if;
      if stack /= null then
        destroy_stack (stack);
      end if;
      raise;
  end test_stack_detach_clears_active_child;

  procedure test_stack_rejects_invalid_selection_without_mutation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    stack : Guiyom.Widget.Layout.Stack.Stack_Access :=
      Guiyom.Widget.Layout.Stack.create;
    first   : Probe_Access := create_probe;
    second  : Probe_Access := create_probe;
    outsider : Probe_Access := create_probe;
    bad_child_rejected : Boolean := False;
    bad_index_rejected : Boolean := False;
  begin
    stack.add_child (Guiyom.Widget.Widget_Access(first));
    stack.add_child (Guiyom.Widget.Widget_Access(second));
    stack.set_visible_child (Guiyom.Widget.Widget_Access(first));

    begin
      stack.set_visible_child (Guiyom.Widget.Widget_Access(outsider));
    exception
      when Constraint_Error =>
        bad_child_rejected := True;
    end;

    begin
      stack.set_visible_index (3);
    exception
      when Constraint_Error =>
        bad_index_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       bad_child_rejected and then bad_index_rejected and then
       Guiyom.Widget.Layout.Stack.Tester.active_child_is_for_test
         (stack.all, Guiyom.Widget.Widget_Access(first)) and then
       first.is_visible and then not second.is_visible,
       "Rejected Stack selection must preserve the previously committed " &
       "active child and visibility state.");

    destroy_probe (outsider);
    destroy_stack (stack);
    first  := null;
    second := null;
  exception
    when others =>
      if outsider /= null then
        destroy_probe (outsider);
      end if;
      if stack /= null then
        destroy_stack (stack);
      end if;
      first  := null;
      second := null;
      raise;
  end test_stack_rejects_invalid_selection_without_mutation;

  procedure test_stack_does_not_arrange_hidden_children
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first_arrange  : aliased Natural := 0;
    second_arrange : aliased Natural := 0;
    stack  : Guiyom.Widget.Layout.Stack.Stack_Access :=
      Guiyom.Widget.Layout.Stack.create;
    first  : Probe_Access := create_probe (arrange_count => first_arrange'access);
    second : Probe_Access := create_probe (arrange_count => second_arrange'access);
  begin
    stack.add_child (Guiyom.Widget.Widget_Access(first));
    stack.add_child (Guiyom.Widget.Widget_Access(second));
    stack.set_visible_child (Guiyom.Widget.Widget_Access(first));
    stack.measure (UNBOUNDED_CONSTRAINTS);
    stack.arrange ((x => 0, y => 0, width => 100, height => 50));

    Clair.Test.Assertions.assert_true
      (reporter,
       first_arrange = 1 and then second_arrange = 0,
       "Stack may measure hidden children for a stable envelope but ordinary " &
       "arrangement must skip them.");

    destroy_stack (stack);
    first  := null;
    second := null;
  exception
    when others =>
      if stack /= null then
        destroy_stack (stack);
      end if;
      first  := null;
      second := null;
      raise;
  end test_stack_does_not_arrange_hidden_children;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Retired measurement hook rejects publication",
       test_retired_measure_publication'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Retired arrangement hook rejects publication",
       test_retired_arrange_publication'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Measurement rechecks lifecycle after retain",
       test_measure_rechecks_lifecycle_after_retain'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Grid direct add cannot publish an unplaced child",
       test_grid_direct_add_cannot_publish_unplaced_child'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Grid generic add preserves old parent",
       test_grid_generic_add_preserves_old_parent'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Grid detach removes cell metadata",
       test_grid_detach_removes_cell_metadata'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Grid rejected placement rolls back completely",
       test_grid_failed_span_validation_rolls_back_completely'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Grid child reassignment keeps one cell",
       test_grid_reassignment_keeps_one_cell'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Box padding measurement and arrangement",
       test_box_padding_measurement_and_arrangement'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Row and Column preserve fixed orientation",
       test_row_column_orientation_semantics'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Box layout setters no-op and lifecycle",
       test_box_layout_setters_noop_and_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Grid padding measurement and arrangement",
       test_grid_padding_measurement_and_arrangement'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Flow streaming callback mutation",
       test_flow_streaming_callbacks'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Flow callback failure timing",
       test_flow_callback_failure_timing'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Flow exact boundaries and clipped rows",
       test_flow_exact_boundaries_and_clipped_rows'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Flow wraps with bounded width",
       test_flow_wraps_with_bounded_width'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Flow skips hidden children",
       test_flow_hidden_child_does_not_create_gap_or_line'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Flow setters no-op and lifecycle",
       test_flow_setters_noop_and_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Flow measurement ordering and zero-height gap",
       test_flow_measurement_order_and_zero_height_gap'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Flow large child count is bounded and nonrecursive",
       test_flow_large_child_count_is_bounded_and_nonrecursive'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Grid finite cells measure nested width-sensitive content",
       test_grid_finite_cell_measurement'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Grid intrinsic measurement uses weights and spans",
       test_grid_intrinsic_measurement_uses_weights_and_spans'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Grid hidden high cell does not expand measurement",
       test_grid_hidden_high_cell_does_not_expand_measurement'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Grid setters validate no-op and invalidation",
       test_grid_setters_validate_noop_and_invalidate'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Grid pure planning captures immutable track values",
       test_grid_planning_captured_values'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Grid track bound rejects dense growth",
       test_grid_track_bound_rejects_before_dense_growth'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Grid exact track bound executes layout",
       test_grid_track_bound_executes_layout'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Grid extreme weight distribution is exact",
       test_grid_extreme_weight_distribution_is_exact'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Grid zero total weight conserves allocation",
       test_grid_zero_total_weight_conserves_allocation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Stack detach clears selected child",
       test_stack_detach_clears_active_child'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Stack rejects invalid selection without mutation",
       test_stack_rejects_invalid_selection_without_mutation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Stack skips hidden children during arrange",
       test_stack_does_not_arrange_hidden_children'access);
  end run;

end Tests.Layout_Contract;

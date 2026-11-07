-- ============================================================================
-- tests-box_grow.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom;
with Guiyom.Widget;
with Guiyom.Widget.Layout.Box;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Layout.Row;

package body Tests.Box_Grow is

  use type Guiyom.Coord;
  use type Guiyom.Measure_Result;
  use type Guiyom.Rect;
  use type Guiyom.Widget.Layout.Row.Row_Access;
  use type Guiyom.Widget.Layout.Column.Column_Access;

  UNBOUNDED_CONSTRAINTS : constant Guiyom.Measure_Constraints :=
    (horizontal =>
       (minimum => 0, maximum => Guiyom.unbounded_limit),
     vertical =>
       (minimum => 0, maximum => Guiyom.unbounded_limit));

  type Probe is new Guiyom.Widget.Object with record
    intrinsic : Guiyom.Measure_Result :=
      (minimum   => (width => 0, height => 0),
       preferred => (width => 0, height => 0));
  end record;

  type Probe_Access is access all Probe;

  overriding function on_measure
    (self        : in out Probe;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    pragma unreferenced (constraints);
  begin
    return self.intrinsic;
  end on_measure;

  function create_probe
    (minimum_width  : Guiyom.Extent;
     minimum_height : Guiyom.Extent;
     preferred_width  : Guiyom.Extent;
     preferred_height : Guiyom.Extent)
  return Probe_Access
  is
    result : constant Probe_Access := new Probe;
  begin
    result.intrinsic :=
      (minimum =>
         (width => minimum_width, height => minimum_height),
       preferred =>
         (width => preferred_width, height => preferred_height));
    return result;
  end create_probe;

  procedure destroy_probe (probe : in out Probe_Access)
  is
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(probe);
  begin
    Guiyom.Widget.destroy (widget);
    probe := null;
  end destroy_probe;

  procedure destroy_row (row : in out Guiyom.Widget.Layout.Row.Row_Access)
  is
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(row);
  begin
    Guiyom.Widget.destroy (widget);
    row := null;
  end destroy_row;

  procedure destroy_column
    (column : in out Guiyom.Widget.Layout.Column.Column_Access)
  is
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(column);
  begin
    Guiyom.Widget.destroy (widget);
    column := null;
  end destroy_column;

  procedure measure_box (box : in out Guiyom.Widget.Layout.Box.Object'class) is
  begin
    box.measure (UNBOUNDED_CONSTRAINTS);
  end measure_box;

  function geometry_of (probe : Probe_Access) return Guiyom.Rect is
  begin
    return probe.get_geometry;
  end geometry_of;

  procedure test_child_grow_api_and_lifetime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first  : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    second : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    child  : Probe_Access := create_probe (2, 3, 5, 7);
    other  : Probe_Access := create_probe (1, 1, 1, 1);
    replacement : Probe_Access := null;
    rejected_null_set : Boolean := False;
    rejected_null_get : Boolean := False;
    rejected_nonchild : Boolean := False;
    rejected_removed  : Boolean := False;
    rejected_old_box  : Boolean := False;
    ignored_result    : Natural := 0;
  begin
    first.add_child (Guiyom.Widget.Widget_Access(child));

    Clair.Test.Assertions.assert_true
      (reporter,
       first.get_child_grow_weight (Guiyom.Widget.Widget_Access(child)) = 0,
       "A newly attached Box child must start with grow zero.");

    first.set_child_grow_weight (Guiyom.Widget.Widget_Access(child), 7);
    Clair.Test.Assertions.assert_true
      (reporter,
       first.get_child_grow_weight (Guiyom.Widget.Widget_Access(child)) = 7,
       "Box must store grow on the direct child relationship.");

    first.set_child_grow_weight (Guiyom.Widget.Widget_Access(child), 0);
    Clair.Test.Assertions.assert_true
      (reporter,
       first.get_child_grow_weight (Guiyom.Widget.Widget_Access(child)) = 0,
       "Setting grow back to zero must restore fixed surplus behavior.");

    begin
      first.set_child_grow_weight (null, 1);
    exception
      when Constraint_Error =>
        rejected_null_set := True;
    end;

    begin
      ignored_result := first.get_child_grow_weight (null);
    exception
      when Constraint_Error =>
        rejected_null_get := True;
    end;

    begin
      ignored_result := first.get_child_grow_weight
        (Guiyom.Widget.Widget_Access(other));
    exception
      when Constraint_Error =>
        rejected_nonchild := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected_null_set and then rejected_null_get and then
       rejected_nonchild and then ignored_result = 0,
       "Null and non-child grow operations must be rejected.");

    first.set_child_grow_weight (Guiyom.Widget.Widget_Access(child), 9);
    first.remove_child (Guiyom.Widget.Widget_Access(child));

    begin
      ignored_result := first.get_child_grow_weight
        (Guiyom.Widget.Widget_Access(child));
    exception
      when Constraint_Error =>
        rejected_removed := True;
    end;

    first.add_child (Guiyom.Widget.Widget_Access(child));
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected_removed and then
       first.get_child_grow_weight (Guiyom.Widget.Widget_Access(child)) = 0,
       "Detach must remove metadata and reattach must start at grow zero.");

    first.set_child_grow_weight (Guiyom.Widget.Widget_Access(child), 11);
    second.add_child (Guiyom.Widget.Widget_Access(child));

    begin
      ignored_result := first.get_child_grow_weight
        (Guiyom.Widget.Widget_Access(child));
    exception
      when Constraint_Error =>
        rejected_old_box := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected_old_box and then
       second.get_child_grow_weight (Guiyom.Widget.Widget_Access(child)) = 0,
       "Reparenting must discard the old Box grow relationship.");

    second.set_child_grow_weight (Guiyom.Widget.Widget_Access(child), 13);
    child.all.finalize;

    replacement := create_probe (2, 3, 5, 7);
    second.add_child (Guiyom.Widget.Widget_Access(replacement));
    Clair.Test.Assertions.assert_true
      (reporter,
       second.get_child_grow_weight
         (Guiyom.Widget.Widget_Access(replacement)) = 0,
       "A replacement child must not inherit destroyed-child metadata.");
    second.set_child_grow_weight (Guiyom.Widget.Widget_Access(replacement), 17);

    destroy_probe (child);
    destroy_probe (other);
    destroy_row (first);
    destroy_row (second);
    replacement := null;
  exception
    when others =>
      if child /= null then
        destroy_probe (child);
      end if;
      if other /= null then
        destroy_probe (other);
      end if;
      if first /= null then
        destroy_row (first);
      end if;
      if second /= null then
        destroy_row (second);
      end if;
      replacement := null;
      raise;
  end test_child_grow_api_and_lifetime;

  procedure test_box_measurement (reporter : in out Clair.Test.Reporter.Context)
  is
    row : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    column : Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    first  : Probe_Access := create_probe (3, 4, 8, 9);
    second : Probe_Access := create_probe (5, 2, 7, 6);
    third  : Probe_Access := create_probe (11, 1, 13, 3);
    result : Guiyom.Measure_Result;
  begin
    row.set_spacing (2);
    row.add_child (Guiyom.Widget.Widget_Access(first));
    row.add_child (Guiyom.Widget.Widget_Access(second));
    row.set_child_grow_weight (Guiyom.Widget.Widget_Access(second), 3);
    measure_box (row.all);
    result := row.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Measure_Result'
         (minimum   => (width => 10, height => 4),
          preferred => (width => 17, height => 9)),
       "All visible Row children must contribute regardless of grow.");

    second.set_visible (False);
    measure_box (row.all);
    result := row.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Measure_Result'
         (minimum   => (width => 3, height => 4),
          preferred => (width => 8, height => 9)),
       "Hidden children must not contribute measurement or spacing.");

    column.set_spacing (3);
    column.add_child (Guiyom.Widget.Widget_Access(third));
    column.add_child (Guiyom.Widget.Widget_Access(second));
    second.set_visible (True);
    column.set_child_grow_weight (Guiyom.Widget.Widget_Access(third), 1);
    measure_box (column.all);
    result := column.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Measure_Result'
         (minimum   => (width => 11, height => 6),
          preferred => (width => 13, height => 12)),
       "Column measurement must sum the vertical axis and stretch cross size.");

    column.arrange ((x => 0, y => 0, width => 20, height => 20));
    Clair.Test.Assertions.assert_true
      (reporter,
       geometry_of (third).height = 11 and then
       geometry_of (second).height = 6 and then
       geometry_of (second).y = 14,
       "Vertical Box surplus must use the same relationship grow policy.");

    destroy_row (row);
    first := null;
    destroy_column (column);
    second := null;
    third  := null;
  exception
    when others =>
      if row /= null then
        destroy_row (row);
      end if;
      if column /= null then
        destroy_column (column);
      end if;
      first  := null;
      second := null;
      third  := null;
      raise;
  end test_box_measurement;

  procedure test_empty_single_and_saturating_measurement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    row : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    first : Probe_Access := null;
    second : Probe_Access := null;
    result : Guiyom.Measure_Result;
  begin
    measure_box (row.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       row.get_measure_result = Guiyom.Measure_Result'
         (minimum   => (width => 0, height => 0),
          preferred => (width => 0, height => 0)),
       "An empty Box must measure to zero.");

    first := create_probe (4, 5, 6, 7);
    row.add_child (Guiyom.Widget.Widget_Access(first));
    measure_box (row.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       row.get_measure_result = first.intrinsic,
       "A single child must measure without spacing.");

    second          :=
      create_probe (Guiyom.Extent'last, 1, Guiyom.Extent'last, 1);
    first.intrinsic :=
      (minimum   => (width => 1, height => 1),
       preferred => (width => 1, height => 1));
    row.set_spacing (1);
    row.add_child (Guiyom.Widget.Widget_Access(second));
    measure_box (row.all);
    result := row.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       result.minimum.width = Guiyom.Extent'last and then
       result.preferred.width = Guiyom.Extent'last,
       "Box measurement aggregates must saturate at Extent'Last.");

    destroy_row (row);
    first  := null;
    second := null;
  exception
    when others =>
      if row /= null then
        destroy_row (row);
      end if;
      first  := null;
      second := null;
      raise;
  end test_empty_single_and_saturating_measurement;

  procedure test_surplus_distribution
    (reporter : in out Clair.Test.Reporter.Context)
  is
    row : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    first  : Probe_Access := create_probe (5, 1, 10, 2);
    second : Probe_Access := create_probe (5, 1, 10, 2);
    third  : Probe_Access := create_probe (5, 1, 10, 2);
    first_geometry  : Guiyom.Rect;
    second_geometry : Guiyom.Rect;
    third_geometry  : Guiyom.Rect;
  begin
    row.add_child (Guiyom.Widget.Widget_Access(first));
    row.add_child (Guiyom.Widget.Widget_Access(second));
    row.add_child (Guiyom.Widget.Widget_Access(third));
    measure_box (row.all);

    row.arrange ((x => 0, y => 0, width => 40, height => 10));
    Clair.Test.Assertions.assert_true
      (reporter,
       geometry_of (first).width = 10 and then
       geometry_of (second).width = 10 and then
       geometry_of (third).width = 10,
       "When all grow values are zero, children retain preferred size.");

    row.set_child_grow_weight (Guiyom.Widget.Widget_Access(second), 1);
    row.arrange ((x => 0, y => 0, width => 40, height => 10));
    Clair.Test.Assertions.assert_true
      (reporter,
       geometry_of (first).width = 10 and then
       geometry_of (second).width = 20 and then
       geometry_of (third).width = 10,
       "One grow child must receive the complete surplus.");

    row.set_child_grow_weight (Guiyom.Widget.Widget_Access(first), 1);
    row.set_child_grow_weight (Guiyom.Widget.Widget_Access(second), 1);
    row.set_child_grow_weight (Guiyom.Widget.Widget_Access(third), 0);
    row.arrange ((x => 0, y => 0, width => 35, height => 10));
    Clair.Test.Assertions.assert_true
      (reporter,
       geometry_of (first).width = 12 and then
       geometry_of (second).width = 13 and then
       geometry_of (third).width = 10,
       "A 1:1 grow split must conserve an odd surplus deterministically.");

    row.set_child_grow_weight (Guiyom.Widget.Widget_Access(first), 1);
    row.set_child_grow_weight (Guiyom.Widget.Widget_Access(second), 2);
    row.arrange ((x => 0, y => 0, width => 36, height => 10));
    Clair.Test.Assertions.assert_true
      (reporter,
       geometry_of (first).width = 12 and then
       geometry_of (second).width = 14,
       "A 1:2 grow split must use exact cumulative integer allocation.");

    row.set_child_grow_weight (Guiyom.Widget.Widget_Access(third), 1);
    row.set_child_grow_weight (Guiyom.Widget.Widget_Access(second), 1);
    row.arrange ((x => 0, y => 0, width => 32, height => 10));
    first_geometry  := geometry_of (first);
    second_geometry := geometry_of (second);
    third_geometry  := geometry_of (third);

    Clair.Test.Assertions.assert_true
      (reporter,
       first_geometry.width = 10 and then
       second_geometry.width = 11 and then
       third_geometry.width = 11,
       "Remainders must follow stable child order and conserve surplus.");

    row.arrange ((x => 0, y => 0, width => 32, height => 10));
    Clair.Test.Assertions.assert_true
      (reporter,
       geometry_of (first) = first_geometry and then
       geometry_of (second) = second_geometry and then
       geometry_of (third) = third_geometry,
       "Repeated arrange with identical input must be deterministic.");

    second.set_visible (False);
    row.arrange ((x => 0, y => 0, width => 30, height => 10));
    Clair.Test.Assertions.assert_true
      (reporter,
       geometry_of (first).width = 15 and then
       geometry_of (third).width = 15,
       "Hidden grow children must not participate in surplus allocation.");

    destroy_row (row);
    first  := null;
    second := null;
    third  := null;
  exception
    when others =>
      if row /= null then
        destroy_row (row);
      end if;
      first  := null;
      second := null;
      third  := null;
      raise;
  end test_surplus_distribution;

  procedure test_deficit_and_forced_compression
    (reporter : in out Clair.Test.Reporter.Context)
  is
    row : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    first  : Probe_Access := create_probe (5, 1, 10, 2);
    second : Probe_Access := create_probe (5, 1, 10, 2);
  begin
    row.add_child (Guiyom.Widget.Widget_Access(first));
    row.add_child (Guiyom.Widget.Widget_Access(second));
    measure_box (row.all);

    row.arrange ((x => 0, y => 0, width => 15, height => 8));
    Clair.Test.Assertions.assert_true
      (reporter,
       geometry_of (first).width = 7 and then
       geometry_of (second).width = 8,
       "A preferred deficit must reduce proportional reducible ranges.");

    row.arrange ((x => 0, y => 0, width => 10, height => 8));
    Clair.Test.Assertions.assert_true
      (reporter,
       geometry_of (first).width = 5 and then
       geometry_of (second).width = 5,
       "The aggregate minimum must be allocated exactly.");

    row.arrange ((x => 0, y => 0, width => 7, height => 8));
    Clair.Test.Assertions.assert_true
      (reporter,
       geometry_of (first).width = 3 and then
       geometry_of (second).width = 4,
       "Forced compression must conserve space below aggregate minimum.");

    row.arrange ((x => 0, y => 0, width => 0, height => 8));
    Clair.Test.Assertions.assert_true
      (reporter,
       geometry_of (first).width = 0 and then
       geometry_of (second).width = 0,
       "Zero available extent must produce non-negative zero extents.");

    row.set_spacing (10);
    row.arrange ((x => 0, y => 0, width => 5, height => 8));
    Clair.Test.Assertions.assert_true
      (reporter,
       geometry_of (first).width = 0 and then
       geometry_of (second).width = 0 and then
       geometry_of (second).x = 10,
       "Spacing larger than the allocation leaves zero child extent.");

    destroy_row (row);
    first  := null;
    second := null;
  exception
    when others =>
      if row /= null then
        destroy_row (row);
      end if;
      first  := null;
      second := null;
      raise;
  end test_deficit_and_forced_compression;

  procedure test_extreme_grow_values
    (reporter : in out Clair.Test.Reporter.Context)
  is
    row : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    first  : Probe_Access := create_probe (0, 0, 0, 0);
    second : Probe_Access := create_probe (0, 0, 0, 0);
    third  : Probe_Access := create_probe (0, 0, 0, 0);
    first_width  : Guiyom.Coord;
    second_width : Guiyom.Coord;
    third_width  : Guiyom.Coord;
  begin
    row.add_child (Guiyom.Widget.Widget_Access(first));
    row.add_child (Guiyom.Widget.Widget_Access(second));
    row.add_child (Guiyom.Widget.Widget_Access(third));
    row.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(first), Natural'last);
    row.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(second), Natural'last);
    row.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(third), Natural'last - 1);
    measure_box (row.all);

    row.arrange ((x => 0, y => 0, width => Guiyom.Coord'last, height => 1));

    first_width  := geometry_of (first).width;
    second_width := geometry_of (second).width;
    third_width  := geometry_of (third).width;

    Clair.Test.Assertions.assert_true
      (reporter,
       first_width >= 0 and then
       second_width >= 0 and then
       third_width >= 0 and then
       first_width + second_width + third_width = Guiyom.Coord'last,
       "Extreme grow totals must conserve Extent'Last without overflow.");

    row.arrange ((x => 0, y => 0, width => Guiyom.Coord'last, height => 1));
    Clair.Test.Assertions.assert_true
      (reporter,
       geometry_of (first).width = first_width and then
       geometry_of (second).width = second_width and then
       geometry_of (third).width = third_width,
       "Extreme proportional allocation must remain deterministic.");

    destroy_row (row);
    first  := null;
    second := null;
    third  := null;
  exception
    when others =>
      if row /= null then
        destroy_row (row);
      end if;
      first  := null;
      second := null;
      third  := null;
      raise;
  end test_extreme_grow_values;

  procedure test_concurrent_relation_operations
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first_box : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    second_box : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    child : Probe_Access := create_probe (1, 1, 3, 3);
    worker_failed  : Boolean := False with atomic;
    workers_started : Boolean := False;

    protected completion is
      procedure note_done;
      entry wait_all;
    private
      completed : Natural := 0;
    end completion;

    protected body completion is
      procedure note_done is
      begin
        completed := completed + 1;
      end note_done;

      entry wait_all when completed = 2 is
      begin
        null;
      end wait_all;
    end completion;

    task mutator is
      entry start;
    end mutator;

    task observer is
      entry start;
    end observer;

    task body mutator is
    begin
      select
        accept start;
      or
        terminate;
      end select;
      for index in 1 .. 5_000 loop
        begin
          first_box.set_child_grow_weight
            (Guiyom.Widget.Widget_Access(child), index mod 17);
        exception
          when Constraint_Error | Program_Error =>
            null;
          when others =>
            worker_failed := True;
        end;
      end loop;
      completion.note_done;
    exception
      when others =>
        worker_failed := True;
        completion.note_done;
    end mutator;

    task body observer is
    begin
      select
        accept start;
      or
        terminate;
      end select;
      for index in 1 .. 5_000 loop
        begin
          declare
            grow : constant Natural := first_box.get_child_grow_weight
              (Guiyom.Widget.Widget_Access(child));
            pragma unreferenced (grow);
          begin
            null;
          end;
          first_box.measure (UNBOUNDED_CONSTRAINTS);
          first_box.arrange ((x => 0, y => 0, width => 40, height => 10));
        exception
          when Constraint_Error | Program_Error =>
            null;
          when others =>
            worker_failed := True;
        end;
      end loop;
      completion.note_done;
    exception
      when others =>
        worker_failed := True;
        completion.note_done;
    end observer;
  begin
    first_box.add_child (Guiyom.Widget.Widget_Access(child));
    mutator.start;
    observer.start;
    workers_started := True;

    for iteration in 1 .. 200 loop
      second_box.add_child (Guiyom.Widget.Widget_Access(child));
      first_box.add_child (Guiyom.Widget.Widget_Access(child));
      if iteration mod 7 = 0 then
        first_box.remove_child (Guiyom.Widget.Widget_Access(child));
        first_box.add_child (Guiyom.Widget.Widget_Access(child));
      end if;
    end loop;

    child.all.finalize;
    completion.wait_all;

    Clair.Test.Assertions.assert_true
      (reporter,
       not worker_failed,
       "Concurrent grow, measure, arrange, remove, reparent, and child " &
       "finalization must be safe.");

    destroy_probe (child);
    destroy_row (first_box);
    destroy_row (second_box);
  exception
    when others =>
      if workers_started then
        completion.wait_all;
      end if;
      if child /= null then
        destroy_probe (child);
      end if;
      if first_box /= null then
        destroy_row (first_box);
      end if;
      if second_box /= null then
        destroy_row (second_box);
      end if;
      raise;
  end test_concurrent_relation_operations;


  procedure test_concurrent_box_destroy
    (reporter : in out Clair.Test.Reporter.Context)
  is
    row : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    child : Probe_Access := create_probe (1, 1, 2, 2);
    worker_failed : Boolean := False with atomic;
    worker_started : Boolean := False;
    destroyed_rejected : Boolean := False;
    ignored_grow : Natural := 0;

    protected completion is
      procedure note_done;
      entry wait;
    private
      done : Boolean := False;
    end completion;

    protected body completion is
      procedure note_done is
      begin
        done := True;
      end note_done;

      entry wait when done is
      begin
        null;
      end wait;
    end completion;

    task mutator is
      entry start;
    end mutator;

    task body mutator is
    begin
      select
        accept start;
      or
        terminate;
      end select;

      for index in 1 .. 5_000 loop
        begin
          row.set_child_grow_weight
            (Guiyom.Widget.Widget_Access(child), index mod 11);
        exception
          when Constraint_Error | Program_Error =>
            null;
          when others =>
            worker_failed := True;
        end;
      end loop;
      completion.note_done;
    exception
      when others =>
        worker_failed := True;
        completion.note_done;
    end mutator;
  begin
    row.add_child (Guiyom.Widget.Widget_Access(child));
    row.set_child_grow_weight (Guiyom.Widget.Widget_Access(child), 3);
    row.remove_child (Guiyom.Widget.Widget_Access(child));

    mutator.start;
    worker_started := True;
    row.all.finalize;
    completion.wait;

    begin
      ignored_grow := row.get_child_grow_weight
        (Guiyom.Widget.Widget_Access(child));
    exception
      when Program_Error =>
        destroyed_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       not worker_failed and then destroyed_rejected and then ignored_grow = 0,
       "A Box destroy racing a grow setter must reject safely.");

    destroy_probe (child);
    destroy_row (row);
  exception
    when others =>
      if worker_started then
        completion.wait;
      end if;
      if child /= null then
        destroy_probe (child);
      end if;
      if row /= null then
        destroy_row (row);
      end if;
      raise;
  end test_concurrent_box_destroy;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Box child grow API and relationship lifetime",
       test_child_grow_api_and_lifetime'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Box measurement includes every visible child",
       test_box_measurement'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Box empty, single, and saturating measurement",
       test_empty_single_and_saturating_measurement'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Box surplus distribution",
       test_surplus_distribution'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Box deficit and forced compression",
       test_deficit_and_forced_compression'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Box extreme grow values",
       test_extreme_grow_values'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Box concurrent relationship operations",
       test_concurrent_relation_operations'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Box destroy races grow setter",
       test_concurrent_box_destroy'access);
  end run;

end Tests.Box_Grow;

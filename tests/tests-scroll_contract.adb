-- ============================================================================
-- tests-scroll_contract.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Session.Tester;
with Ada.Exceptions;
with Ada.Synchronous_Task_Control;
with Interfaces;
with Ada.Text_IO;
with GNAT.OS_Lib;
with Ada.Unchecked_Deallocation;
with Clair.Test.Assertions;
with Guiyom;
with Guiyom.Events;
with Guiyom.Theme;
with Guiyom.Widget;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Scroll.Prepared;
with Guiyom.Widget.Scroll.Tester;
with Guiyom.Widget.Scroll_Bar;
with Guiyom.Widget.Scroll_Bar.Tester;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Layout.Flow;
with Guiyom.Widget.Layout.Stack;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;

package body Tests.Scroll_Contract is

  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Render_Commands.Corner_Radii;
  use type Guiyom.Render_Commands.Triangle_Points;
  use type Guiyom.Coord;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Window_Identity;
  use type Guiyom.Widget.Scroll.Context_Access;
  use type Guiyom.Widget.Scroll.Snapshot;
  use type Guiyom.Widget.Scroll.Close_Result;
  use type Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access;
  use type Guiyom.Widget.Scroll_Bar.Orientation_Kind;
  use type Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access;
  use type Guiyom.Widget.Widget_Access;

  procedure stop_failed_fixture
    (primary, secondary : Ada.Exceptions.Exception_Occurrence) is
  begin
    begin
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
        Ada.Exceptions.Exception_Information(primary));
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
        Ada.Exceptions.Exception_Information(secondary));
    exception
      when others => null;
    end;
    GNAT.OS_Lib.OS_Exit (1);
  end stop_failed_fixture;

  UNBOUNDED_CONSTRAINTS : constant Guiyom.Measure_Constraints :=
    (horizontal =>
       (minimum => 0, maximum => Guiyom.unbounded_limit),
     vertical =>
       (minimum => 0, maximum => Guiyom.unbounded_limit));

  procedure deallocate_scroll_context is new Ada.Unchecked_Deallocation
    (Object => Guiyom.Widget.Scroll.Context,
     Name   => Guiyom.Widget.Scroll.Context_Access);

  procedure free_context (context : in out Guiyom.Widget.Scroll.Context_Access) is
  begin
    deallocate_scroll_context (context);
  exception
    when error : others =>
      -- Unchecked_Deallocation gives no retryable consumption receipt.
      stop_failed_fixture (error, error);
  end free_context;

  function action_count
    (batch  : Guiyom.Render_Commands.Batch;
     action : Guiyom.Render_Commands.Action) return Natural
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = action then
        count := count + 1;
      end if;
    end loop;
    return count;
  end action_count;

  function nth_round_rect
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive) return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Inset_Round_Rect then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;
    raise Program_Error with "missing expected Scroll_Bar Round_Rect";
  end nth_round_rect;

  function nth_rect_as_float
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive) return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Rect_As_Float then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;
    raise Program_Error with "missing expected Scroll_Bar Rect_As_Float";
  end nth_rect_as_float;

  function nth_triangle
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive) return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Filled_Triangle then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;
    raise Program_Error with "missing expected Scroll_Bar Filled_Triangle";
  end nth_triangle;

  function nth_round_rect_corners
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive) return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Inset_Round_Rect_Corners then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;
    raise Program_Error with
      "missing expected Scroll_Bar Round_Rect_Corners";
  end nth_round_rect_corners;

  function nth_rail
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive) return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Rect then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;
    raise Program_Error with "missing expected Scroll_Bar inside rail";
  end nth_rail;

  procedure test_state_snapshot_noop_and_clamp
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context      : Guiyom.Widget.Scroll.Context;
    layout_count : aliased Natural := 0;
    paint_count  : aliased Natural := 0;
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe
        (layout_invalidation_counter => layout_count'access,
         paint_invalidation_counter  => paint_count'access);
    state        : Guiyom.Widget.Scroll.Snapshot;
  begin
    context.attach (widget);

    context.set_geometry (viewport_extent => 100, content_extent => 50);
    state := context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       state.viewport_extent = 100 and then
       state.content_extent = 50 and then
       state.offset = 0,
       "Scroll geometry must preserve the actual viewport/content extents.");
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_viewport_extent = 100 and then
       context.get_content_extent = 50 and then
       context.get_max_offset = 0,
       "Scroll getters must distinguish content extent from maximum offset.");
    Clair.Test.Assertions.assert_true
      (reporter,
       layout_count = 0 and then paint_count = 0,
       "Reporting layout geometry must not recursively invalidate observers.");

    context.set_geometry (viewport_extent => 100, content_extent => 50);
    Clair.Test.Assertions.assert_true
      (reporter,
       layout_count = 0 and then paint_count = 0,
       "Equal normalized Scroll geometry must be a strict no-op.");

    context.set_geometry (viewport_extent => 20, content_extent => 100);
    context.set_offset (30);
    state := context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       state = Guiyom.Widget.Scroll.Snapshot'
         (offset => 30, viewport_extent => 20, content_extent => 100,
          line_step => Guiyom.Extent(Guiyom.DEFAULT_SCROLL_STEP)),
       "Scroll snapshot must publish one coherent committed state.");
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_content_extent = 100 and then
       context.get_max_offset = 80,
       "Maximum offset must be derived from content extent minus viewport size.");
    Clair.Test.Assertions.assert_true
      (reporter,
       layout_count = 1 and then paint_count = 1,
       "A real offset change must invalidate layout and paint exactly once.");

    context.set_offset (30);
    Clair.Test.Assertions.assert_true
      (reporter,
       layout_count = 1 and then paint_count = 1,
       "Assigning the same Scroll offset must schedule no work.");

    context.set_geometry (viewport_extent => 95, content_extent => 100);
    state := context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       state.offset = 5 and then
       state.viewport_extent = 95 and then
       state.content_extent = 100,
       "Geometry contraction must clamp the offset without signed wrap.");
    Clair.Test.Assertions.assert_true
      (reporter,
       layout_count = 1 and then paint_count = 1,
       "Arrangement geometry must not recursively re-arm its observer.");

    context.detach (widget);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) = 0,
       "Scroll detach must release the observer lifetime pin.");

    context.set_geometry (viewport_extent => 10, content_extent => 100);
    context.set_offset (20);
    Clair.Test.Assertions.assert_true
      (reporter,
       layout_count = 1 and then paint_count = 1,
       "A detached Scroll observer must receive no later notification.");

    Guiyom.Widget.destroy (widget);
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          if widget /= null then
            context.detach (widget);
            Guiyom.Widget.destroy (widget);
          end if;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_state_snapshot_noop_and_clamp;

  procedure test_relative_line_page_semantics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context      : Guiyom.Widget.Scroll.Context;
    layout_count : aliased Natural := 0;
    paint_count  : aliased Natural := 0;
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe
        (layout_invalidation_counter => layout_count'access,
         paint_invalidation_counter  => paint_count'access);
    before_invalid : Guiyom.Widget.Scroll.Snapshot;
    rejected_zero  : Boolean := False;
    rejected_negative : Boolean := False;
  begin
    context.attach (widget);
    context.set_geometry (viewport_extent => 100, content_extent => 1_000);

    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_snapshot.line_step = Guiyom.Extent(Guiyom.DEFAULT_SCROLL_STEP),
       "Scroll Context must default one line to DEFAULT_SCROLL_STEP.");

    context.move_lines (1);
    context.move_lines (0);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = Guiyom.DEFAULT_SCROLL_STEP and then
       layout_count = 1 and then paint_count = 1,
       "One default line must move atomically and zero lines must be a strict no-op.");

    context.set_line_step (25);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_snapshot.line_step = 25 and then
       layout_count = 1 and then paint_count = 1,
       "Changing line semantics must not fabricate an offset notification.");

    context.move_lines (3);
    context.move_lines (-2);
    context.move_pages (2);
    context.move_pages (-1);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 165 and then
       layout_count = 5 and then paint_count = 5,
       "Line and page movement must share one coherent clamped relative path.");

    context.move_lines (Guiyom.Coord'Last);
    context.move_lines (Guiyom.Coord'Last);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 900 and then
       layout_count = 6 and then paint_count = 6,
       "Maximum positive line count must saturate at the range and stay no-op at the endpoint.");

    context.move_pages (Guiyom.Coord'First);
    context.move_pages (Guiyom.Coord'First);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 0 and then
       layout_count = 7 and then paint_count = 7,
       "Minimum signed page count must clamp to zero without negation overflow.");

    before_invalid := context.get_snapshot;
    begin
      context.set_line_step (0);
    exception
      when Constraint_Error => rejected_zero := True;
    end;
    begin
      context.set_line_step (-1);
    exception
      when Constraint_Error => rejected_negative := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected_zero and then rejected_negative and then
       context.get_snapshot = before_invalid,
       "Invalid line steps must be rejected before any Scroll state mutation.");

    context.set_line_step (Guiyom.Coord'Last);
    context.move_lines (2);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 900 and then
       context.get_snapshot.line_step = Guiyom.Extent'Last and then
       layout_count = 8 and then paint_count = 8,
       "Extreme line-step multiplication must saturate and clamp without wrap.");

    context.move_lines (Guiyom.Coord'First);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 0 and then
       layout_count = 9 and then paint_count = 9,
       "Minimum signed line count must clamp without negation or product overflow.");

    context.set_geometry (viewport_extent => 0, content_extent => 1_000);
    context.set_offset (123);
    context.move_pages (Guiyom.Coord'Last);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 123 and then
       layout_count = 10 and then paint_count = 10,
       "A zero-size page must make relative page movement a strict no-op.");

    context.detach (widget);
    Guiyom.Widget.destroy (widget);
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          if widget /= null then
            context.detach (widget);
            Guiyom.Widget.destroy (widget);
          end if;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_relative_line_page_semantics;

  procedure test_geometry_extremes_and_rejection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Guiyom.Widget.Scroll.Context;
    original : Guiyom.Widget.Scroll.Snapshot;
    state    : Guiyom.Widget.Scroll.Snapshot;
    rejected : Boolean := False;
  begin
    original := context.get_snapshot;

    begin
      context.set_geometry (viewport_extent => -1, content_extent => 1);
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then context.get_snapshot = original,
       "Negative viewport extent must be rejected before state mutation.");

    rejected := False;
    begin
      context.set_geometry (viewport_extent => 1, content_extent => -1);
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then context.get_snapshot = original,
       "Negative content extent must be rejected before state mutation.");

    context.set_geometry
      (viewport_extent => 0,
       content_extent  => Guiyom.Coord'Last);
    context.set_offset (Guiyom.Coord'Last);
    state := context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       state.offset = Guiyom.Extent'Last and then
       state.viewport_extent = 0 and then
       state.content_extent = Guiyom.Extent'Last,
       "Maximum Scroll extent/value must remain exactly representable.");

    context.set_offset (Guiyom.Coord'First);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_snapshot.offset = 0,
       "Minimum signed input must clamp to zero without negation overflow.");

    context.set_geometry
      (viewport_extent => Guiyom.Coord'Last,
       content_extent => Guiyom.Coord'Last);
    context.set_offset (Guiyom.Coord'Last);
    state := context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       state.offset = 0 and then
       state.viewport_extent = Guiyom.Extent'Last and then
       state.content_extent = Guiyom.Extent'Last,
       "Equal maximum viewport/content extents must have zero scroll range.");

    context.set_geometry
      (viewport_extent => Guiyom.Coord'Last,
       content_extent  => 0);
    state := context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       state.offset = 0 and then state.content_extent = 0,
       "Content smaller than an extreme viewport must not underflow range math.");
  end test_geometry_extremes_and_rejection;

  procedure test_observer_lifetime_duplicate_and_bound
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Guiyom.Widget.Scroll.Context;
    probes : array
      (1 .. Guiyom.Widget.Scroll.MAX_OBSERVERS_PER_CONTEXT + 1) of
      Guiyom.Widget.Widget_Access := [others => null];
    rejected : Boolean := False;
  begin
    for i in probes'range loop
      probes(i) := Guiyom.Widget.Tester.create_root_endpoint_probe;
    end loop;

    for i in 1 .. Guiyom.Widget.Scroll.MAX_OBSERVERS_PER_CONTEXT loop
      context.attach (probes(i));
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Widget.Tester.active_reference_count_for_test (probes(i).all) = 1,
         "Each Scroll observer registration must own exactly one lifetime pin.");
    end loop;

    context.attach (probes(1));
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (probes(1).all) = 1,
       "Duplicate Scroll observer registration must be a strict no-op.");

    begin
      context.attach (probes(probes'Last));
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       Guiyom.Widget.Tester.active_reference_count_for_test
         (probes(probes'Last).all) = 0,
       "Scroll observer capacity must reject before taking a lifetime pin.");

    for i in 1 .. Guiyom.Widget.Scroll.MAX_OBSERVERS_PER_CONTEXT loop
      context.detach (probes(i));
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Widget.Tester.active_reference_count_for_test (probes(i).all) = 0,
         "Scroll detach must release exactly the registered lifetime pin.");
    end loop;

    for i in probes'range loop
      Guiyom.Widget.destroy (probes(i));
    end loop;
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          for i in probes'range loop
            if probes(i) /= null then
              context.detach (probes(i));
              Guiyom.Widget.destroy (probes(i));
            end if;
          end loop;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_observer_lifetime_duplicate_and_bound;

  procedure test_scroll_bar_survives_context_storage_release
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Guiyom.Widget.Scroll.Context_Access :=
      new Guiyom.Widget.Scroll.Context;
    bar : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    batch : Guiyom.Render_Commands.Batch;
    rejected_null : Boolean := False;
  begin
    begin
      bar := Guiyom.Widget.Scroll_Bar.create
        (Guiyom.Widget.Scroll_Bar.Vertical, null);
    exception
      when Constraint_Error =>
        rejected_null := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected_null and then bar = null,
       "Scroll_Bar must reject a null Context before allocating a Widget.");

    context.set_geometry (viewport_extent => 10, content_extent => 100);
    context.set_offset (20);
    bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical, context);
    widget := Guiyom.Widget.Widget_Access(bar);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) = 1,
       "Scroll_Bar binding must be pinned while registered with its Context.");

    widget.all.arrange ((x => 0, y => 0, width => 12, height => 100));
    free_context (context);
    Clair.Test.Assertions.assert_true
      (reporter,
       context = null and then
       Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) = 1,
       "Context storage release must not invalidate an active Scroll_Bar binding.");

    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       action_count
         (batch, Guiyom.Render_Commands.Inset_Round_Rect_Corners) = 2 and then
       action_count (batch, Guiyom.Render_Commands.Inset_Round_Rect) = 1 and then
       action_count (batch, Guiyom.Render_Commands.Rect_As_Float) = 1 and then
       action_count (batch, Guiyom.Render_Commands.Filled_Triangle) = 2 and then
       action_count (batch, Guiyom.Render_Commands.Line) = 0 and then
       action_count (batch, Guiyom.Render_Commands.Rect) = 2,
       "Scroll_Bar must still render bounded arrow buttons, filled triangles, track, " &
       "and thumb from its leased state after Context release.");
    Guiyom.Render_Commands.clear (batch);

    Guiyom.Widget.finalize (widget.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) = 0,
       "Scroll_Bar finalization must detach before storage reclamation.");
    Guiyom.Widget.destroy (widget);
    bar := null;
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          Guiyom.Render_Commands.clear (batch);
          if context /= null then
            free_context (context);
          end if;
          if widget /= null then
            Guiyom.Widget.destroy (widget);
          end if;
          bar := null;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            if context /= null then
              context.close_observers (closed);
            end if;
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_scroll_bar_survives_context_storage_release;

  procedure test_explicit_close_before_last_lease
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Guiyom.Widget.Scroll.Context_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    lease : Guiyom.Widget.Scroll.Context_Lease;
    lease_owned : Boolean := False;
    result : Guiyom.Widget.Scroll.Close_Result;

    procedure cleanup is
    begin
      if lease_owned then
        Guiyom.Widget.Scroll.close_observers (lease, result);
        if result /= Guiyom.Widget.Scroll.Completed then
          raise Program_Error with "Scroll fixture close remains pending";
        end if;
        Guiyom.Widget.Scroll.release (lease);
        lease_owned := False;
      end if;
      if context /= null then
        free_context (context);
      end if;
      Guiyom.Widget.destroy (widget);
    end cleanup;
  begin
    context := new Guiyom.Widget.Scroll.Context;
    widget := Guiyom.Widget.Tester.create_root_endpoint_probe;
    context.set_geometry (viewport_extent => 10, content_extent => 100);
    context.set_line_step (7);
    Guiyom.Widget.Scroll.acquire (context.all, lease);
    lease_owned := True;
    Guiyom.Widget.Scroll.attach (lease, widget);
    free_context (context);
    Guiyom.Widget.Scroll.move_lines (lease, 2);
    Guiyom.Widget.Scroll.move_pages (lease, 1);
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Widget.Scroll.get_snapshot (lease).offset = 24 and then
       Guiyom.Widget.Scroll.get_snapshot (lease).line_step = 7 and then
       Guiyom.Widget.Tester.active_reference_count_for_test(widget.all) = 1,
       "A surviving value lease must preserve values and its observer hold.");
    Guiyom.Widget.Scroll.close_observers (lease, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Guiyom.Widget.Scroll.Completed and then
       Guiyom.Widget.Tester.active_reference_count_for_test(widget.all) = 0,
       "Explicit close must settle observers while the value owner is live.");
    Guiyom.Widget.Scroll.move_lines (lease, 1);
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Widget.Scroll.get_snapshot(lease).offset = 31,
       "Closed observer admission must preserve independent value semantics.");
    cleanup;
  exception
    when primary : others =>
      begin
        cleanup;
      exception
        when secondary : others => stop_failed_fixture (primary, secondary);
      end;
      raise;
  end test_explicit_close_before_last_lease;

  procedure test_close_continues_after_observer_fault
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Guiyom.Widget.Scroll.Context;
    failing_finalized, failing_reclaimed : aliased Natural := 0;
    healthy_finalized, healthy_reclaimed : aliased Natural := 0;
    failing, healthy : Guiyom.Widget.Widget_Access := null;
    disposal : aliased Guiyom.Widget.Widget_Access := null;
    observed : Boolean := False;
    result : Guiyom.Widget.Scroll.Close_Result;

    procedure cleanup is
    begin
      begin
        context.close_observers (result);
      exception
        when others =>
          if failing_reclaimed /= 1 then
            raise;
          end if;
          context.close_observers (result);
      end;
      if result /= Guiyom.Widget.Scroll.Completed then
        raise Program_Error with "Scroll fault fixture still owns observers";
      end if;
      if failing /= null then
        begin
          Guiyom.Widget.destroy (failing);
        exception
          when others =>
            if failing_reclaimed /= 1 then
              raise;
            end if;
        end;
        failing := null;
      end if;
      if disposal /= null then
        Guiyom.Widget.Tester.dispose_reclaim_failure_for_test(disposal'access);
      end if;
      Guiyom.Widget.destroy (healthy);
    end cleanup;
  begin
    failing := Guiyom.Widget.Tester.create_reclaim_failure_probe
      (failing_finalized'access, failing_reclaimed'access);
    disposal := failing;
    healthy := Guiyom.Widget.Tester.create_reclaim_probe
      (healthy_finalized'access, healthy_reclaimed'access);
    context.attach (failing);
    context.attach (healthy);
    Guiyom.Widget.destroy (failing);
    Guiyom.Widget.destroy (healthy);
    begin
      context.close_observers (result);
    exception
      when fault : Program_Error =>
        observed := Ada.Exceptions.Exception_Message(fault) =
          "Guiyom.Widget.Tester: injected post-reclaim failure";
    end;
    context.close_observers (result);
    Clair.Test.Assertions.assert_true
      (reporter, observed and then result = Guiyom.Widget.Scroll.Completed and then
       failing_reclaimed = 1 and then healthy_reclaimed = 1,
       "Close must preserve the first late error and settle every independent " &
       "observer exactly once before last value finalization.");
    cleanup;
  exception
    when primary : others =>
      begin
        cleanup;
      exception
        when secondary : others =>
          begin
            Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
              Ada.Exceptions.Exception_Information(primary));
            Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
              Ada.Exceptions.Exception_Information(secondary));
          exception
            when others => null;
          end;
          GNAT.OS_Lib.OS_Exit (1);
      end;
      raise;
  end test_close_continues_after_observer_fault;

  procedure test_observer_detach_during_notification
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : aliased Guiyom.Widget.Scroll.Context;
    layout_count : aliased Natural := 0;
    paint_count  : aliased Natural := 0;
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe
        (layout_invalidation_counter => layout_count'access,
         paint_invalidation_counter  => paint_count'access);
  begin
    Guiyom.Widget.Tester.detach_root_probe_from_scroll_on_layout_for_test
      (widget, context'unchecked_access);
    context.attach (widget);
    context.set_geometry (viewport_extent => 0, content_extent => 100);
    context.set_offset (1);

    Clair.Test.Assertions.assert_true
      (reporter,
       layout_count = 1 and then paint_count = 1,
       "Scroll notification must permit reentrant detach outside its state lock.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) = 0,
       "Detach during notification must release its persistent pin after flight.");

    context.set_offset (2);
    Clair.Test.Assertions.assert_true
      (reporter,
       layout_count = 1 and then paint_count = 1,
       "A reentrantly detached observer must not receive later notifications.");

    Guiyom.Widget.destroy (widget);
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          if widget /= null then
            context.detach (widget);
            Guiyom.Widget.destroy (widget);
          end if;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_observer_detach_during_notification;

  procedure test_vertical_scroll_preserves_horizontal_constraint
    (reporter : in out Clair.Test.Reporter.Context)
  is
    view : Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
      Guiyom.Widget.Scroll_Viewport.create
        (horizontal => Guiyom.Widget.Scroll_Viewport.Constrained,
         vertical   => Guiyom.Widget.Scroll_Viewport.Scrollable);
    view_widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(view);
    flow : Guiyom.Widget.Layout.Flow.Flow_Access :=
      Guiyom.Widget.Layout.Flow.create;
    flow_widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(flow);
    flow_attached : Boolean := False;
    child : Guiyom.Widget.Widget_Access;
    constraints : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.finite_limit (500)),
       vertical   => (minimum => 0, maximum => Guiyom.finite_limit (300)));
    h_state : Guiyom.Widget.Scroll.Snapshot;
    v_state : Guiyom.Widget.Scroll.Snapshot;
    flow_geometry : Guiyom.Rect;
  begin
    flow.set_spacing (12);
    for index in 1 .. 3 loop
      child := Guiyom.Widget.Tester.create_probe (null);
      child.set_size_policy (Guiyom.preferred_size (240, 180));
      flow.add_child (child);
    end loop;
    view.add_child (flow_widget);
    flow_attached := True;

    view.measure (constraints);
    view.arrange ((x => 0, y => 0, width => 500, height => 300));

    h_state := view.get_horizontal_scroll_context.get_snapshot;
    v_state := view.get_vertical_scroll_context.get_snapshot;
    flow_geometry := flow.get_geometry;

    Clair.Test.Assertions.assert_true
      (reporter,
       h_state.viewport_extent = 500 and then
         h_state.content_extent = 500 and then
         h_state.offset = 0,
       "A constrained Scroll_Viewport axis must fill the viewport with zero range.");
    Clair.Test.Assertions.assert_true
      (reporter,
       v_state.viewport_extent = 300 and then
         v_state.content_extent = 372 and then
         flow_geometry.width = 500 and then
         flow_geometry.height = 372,
       "Vertical scrolling must preserve finite width so Flow wraps 2+1.");

    view.get_vertical_scroll_context.set_offset (72);
    view.arrange ((x => 0, y => 0, width => 500, height => 300));
    flow_geometry := flow.get_geometry;
    Clair.Test.Assertions.assert_true
      (reporter,
       flow_geometry.y = -72 and then flow_geometry.width = 500,
       "Vertical offset must move content without changing constrained width.");

    Guiyom.Widget.destroy (view_widget);
    view := null;
    flow := null;
    flow_widget := null;
  exception
    when others =>
      if view_widget /= null then
        Guiyom.Widget.destroy (view_widget);
      end if;
      if not flow_attached and then flow_widget /= null then
        Guiyom.Widget.destroy (flow_widget);
      end if;
      view := null;
      flow := null;
      flow_widget := null;
      raise;
  end test_vertical_scroll_preserves_horizontal_constraint;

  procedure test_wheel_routes_through_stack_to_scroll_viewport
    (reporter : in out Clair.Test.Reporter.Context)
  is
    stack : Guiyom.Widget.Layout.Stack.Stack_Access :=
      Guiyom.Widget.Layout.Stack.create;
    stack_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(stack);
    view : Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
      Guiyom.Widget.Scroll_Viewport.create
        (horizontal => Guiyom.Widget.Scroll_Viewport.Constrained,
         vertical   => Guiyom.Widget.Scroll_Viewport.Scrollable);
    flow : Guiyom.Widget.Layout.Flow.Flow_Access :=
      Guiyom.Widget.Layout.Flow.create;
    child : Guiyom.Widget.Widget_Access;
    constraints : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.finite_limit (768)),
       vertical   => (minimum => 0, maximum => Guiyom.finite_limit (300)));
    wheel : aliased Guiyom.Events.Event :=
      (kind  => Guiyom.Events.Mouse_Wheel,
       wheel => (unit => Guiyom.Events.Scroll_Lines,
                 x => 10, y => 10, delta_x => 0, delta_y => 1),
       others => <>);
    state : Guiyom.Widget.Scroll.Snapshot;
  begin
    flow.set_spacing (12);
    for index in 1 .. 3 loop
      child := Guiyom.Widget.Tester.create_probe (null);
      child.set_size_policy (Guiyom.preferred_size (240, 180));
      flow.add_child (child);
    end loop;
    view.add_child (Guiyom.Widget.Widget_Access(flow));
    stack.add_child (Guiyom.Widget.Widget_Access(view));
    stack.set_visible_child (Guiyom.Widget.Widget_Access(view));

    stack.measure (constraints);
    stack.arrange ((x => 0, y => 0, width => 500, height => 300));
    state := view.get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       state.viewport_extent = 300 and then
         state.content_extent = 372 and then
         state.offset = 0,
       "A narrower final Stack allocation must remeasure width-sensitive " &
       "scroll content.");

    stack.dispatch_event (Guiyom.Events.Mouse_Wheel, wheel'access);
    state := view.get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       state.offset = Guiyom.DEFAULT_SCROLL_STEP,
       "Mouse wheel routing through Stack must reach the Scroll_Viewport.");

    Guiyom.Widget.destroy (stack_widget);
    stack := null;
    view := null;
    flow := null;
  exception
    when others =>
      if stack_widget /= null then
        Guiyom.Widget.destroy (stack_widget);
      end if;
      stack := null;
      view := null;
      flow := null;
      raise;
  end test_wheel_routes_through_stack_to_scroll_viewport;

  procedure test_scroll_bar_wheel
    (reporter : in out Clair.Test.Reporter.Context)
  is
  begin
    for orientation in Guiyom.Widget.Scroll_Bar.Orientation_Kind loop
      declare
        context : Guiyom.Widget.Scroll.Context_Access := null;
        lease : Guiyom.Widget.Scroll.Context_Lease;
        stack : Guiyom.Widget.Layout.Stack.Stack_Access := null;
        root : Guiyom.Widget.Widget_Access := null;
        bar : Guiyom.Widget.Widget_Access := null;
        attached : Boolean := False;
        lease_held : Boolean := False;
        cleanup_started, cleanup_finished : Boolean := False;
        vertical : constant Boolean := orientation = Guiyom.Widget.Scroll_Bar.Vertical;
        wheel : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Wheel, others => <>);
        press : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
        reset : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Input_Reset, others => <>);

        procedure send
          (dx, dy : Guiyom.Coord;
           unit   : Guiyom.Events.Scroll_Unit := Guiyom.Events.Scroll_Lines;
           major  : Guiyom.Coord := 50;
           minor  : Guiyom.Coord := 24)
        is
        begin
          wheel.wheel :=
            (x => (if vertical then minor else major),
             y => (if vertical then major else minor),
             delta_x => dx, delta_y => dy, unit => unit);
          root.dispatch_event (Guiyom.Events.Mouse_Wheel, wheel'access);
        end send;

        procedure expect (offset : Guiyom.Extent; message : String) is
        begin
          Clair.Test.Assertions.assert_true
            (reporter, Guiyom.Widget.Scroll.get_snapshot (lease).offset = offset,
             orientation'image & ": " & message);
        end expect;

        procedure cleanup is
          closed : Guiyom.Widget.Scroll.Close_Result;
        begin
          if cleanup_finished then return; end if;
          if cleanup_started then
            raise Program_Error with "Wheel fixture cleanup already failed";
          end if;
          cleanup_started := True;
          if root /= null then
            Guiyom.Widget.destroy (root);
          end if;
          if not attached and then bar /= null then
            Guiyom.Widget.destroy (bar);
          end if;
          if root /= null or else (not attached and then bar /= null) then
            raise Program_Error with "Wheel fixture Widget teardown remains pending";
          end if;
          if lease_held then
            Guiyom.Widget.Scroll.close_observers (lease, closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Wheel fixture observer drain pending";
            end if;
            Guiyom.Widget.Scroll.release (lease);
            lease_held := False;
          end if;
          free_context (context);
          cleanup_finished := True;
        end cleanup;
      begin
        context := new Guiyom.Widget.Scroll.Context;
        stack := Guiyom.Widget.Layout.Stack.create;
        root := Guiyom.Widget.Widget_Access(stack);
        context.set_geometry (viewport_extent => 20, content_extent => 100);
        context.set_line_step (5);
        context.set_offset (40);
        Guiyom.Widget.Scroll.acquire (context.all, lease);
        lease_held := True;
        bar := Guiyom.Widget.Widget_Access
          (Guiyom.Widget.Scroll_Bar.create (orientation, context));
        stack.add_child (bar);
        attached := True;
        stack.arrange
          ((x => 0, y => 0,
            width => (if vertical then 48 else 100),
            height => (if vertical then 100 else 48)));

        send (0, 1);
        expect (45, "Ordinary wheel must route from the parent to either bar.");
        send (-2, 3);
        expect ((if vertical then 60 else 35),
                "Use the native axis once; horizontal delta takes priority.");
        send (3, -4, Guiyom.Events.Logical_Distance);
        expect ((if vertical then 56 else 38),
                "Precise wheel distance must not be multiplied by line step.");
        send (0, 2, Guiyom.Events.Logical_Distance);
        expect ((if vertical then 58 else 40),
                "Horizontal fallback must also preserve precise distance.");

        context.set_offset (40);
        send (1, 1, minor => 0);
        send (1, 1, major => -1);
        send (1, 1, major => 100);
        send (0, 0);
        expect (40, "Surplus, out-of-bounds and zero input must not move state.");
        bar.set_enabled (False);
        send (1, 1);
        expect (40, "Disabled bars must reject wheel input.");
        bar.set_enabled (True);

        press.button :=
          (x => (if vertical then 24 else 50),
           y => (if vertical then 50 else 24), which => Guiyom.Events.Left, others => <>);
        root.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
        send (1, 1);
        expect (40, "Wheel input must not displace an active thumb drag origin.");
        bar.dispatch_event (Guiyom.Events.Input_Reset, reset'access);

        for unit in Guiyom.Events.Scroll_Unit loop
          send (Guiyom.Coord'Last, Guiyom.Coord'Last, unit);
          expect (80, "Positive extreme must clamp at the end.");
          send (Guiyom.Coord'First, Guiyom.Coord'First, unit);
          expect (0, "Negative extreme must clamp without signed overflow.");
        end loop;
        send (0, 1, major => 2);
        expect (5, "Wheel over the leading endpoint must still move forward.");
        send (0, -1, major => 98);
        expect (0, "Wheel over the trailing endpoint must still move backward.");

        context.set_geometry (viewport_extent => 100, content_extent => 100);
        send (1, 1);
        expect (0, "A bar without a scroll range must remain a no-op.");
        context.set_geometry (viewport_extent => 20, content_extent => 100);
        context.set_offset (40);
        free_context (context);
        send (0, 3, Guiyom.Events.Logical_Distance);
        expect (43, "Wheel movement must survive release of Context storage.");
        for iteration in 1 .. 1_000 loop
          send (0, 1);
          send (0, -1);
        end loop;
        expect (43, "Repeated wheel input must preserve exact bounded state.");

        cleanup;
      exception
        when primary : others =>
          begin
            cleanup;
          exception
            when secondary : others => stop_failed_fixture(primary, secondary);
          end;
          raise;
      end;
    end loop;
  end test_scroll_bar_wheel;

  procedure test_scroll_bar_arrow_geometry_and_rendering
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : aliased Guiyom.Widget.Scroll.Context;
    vertical : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    horizontal : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    vertical_widget : Guiyom.Widget.Widget_Access := null;
    horizontal_widget : Guiyom.Widget.Widget_Access := null;
    batch : Guiyom.Render_Commands.Batch;
    definition : Guiyom.Theme.Definition;
    thickness  : Guiyom.Extent;
    minimum_thumb : Guiyom.Extent;
    expected_major : Guiyom.Extent;
    measure_result : Guiyom.Measure_Result;
    disabled_fill : Guiyom.Color_RGBA;
    normal_fill   : Guiyom.Color_RGBA;
    track_fill    : Guiyom.Color_RGBA;
    border_width  : Guiyom.Coord;
    leading_button  : Guiyom.Render_Commands.Command;
    trailing_button : Guiyom.Render_Commands.Command;
    track            : Guiyom.Render_Commands.Command;
    thumb            : Guiyom.Render_Commands.Command;
    mark             : Guiyom.Render_Commands.Command;

    procedure clear_batch is
    begin
      Guiyom.Render_Commands.clear (batch);
    end clear_batch;
  begin
    context.set_geometry (viewport_extent => 20, content_extent => 100);
    vertical := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical, context'unchecked_access);
    horizontal := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Horizontal, context'unchecked_access);
    vertical_widget := Guiyom.Widget.Widget_Access(vertical);
    horizontal_widget := Guiyom.Widget.Widget_Access(horizontal);

    definition := vertical.get_theme;
    thickness := definition.metrics.scroll_bar_extent;
    minimum_thumb := definition.metrics.scroll_bar_minimum_thumb_extent;
    expected_major := thickness * 2 + minimum_thumb;
    disabled_fill := definition.palette.Control_Bg(Guiyom.Theme.Disabled);
    normal_fill := definition.palette.Control_Bg(Guiyom.Theme.Normal);
    track_fill := definition.palette.Scroll_Bar_Track(Guiyom.Theme.Normal);
    border_width := Guiyom.Coord(definition.metrics.control_border_width);

    vertical.measure (UNBOUNDED_CONSTRAINTS);
    measure_result := vertical.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       measure_result.minimum.width = thickness and then
       measure_result.minimum.height = expected_major,
       "Vertical Scroll_Bar minimum must reserve two arrow regions plus the " &
       "minimum thumb track.");

    horizontal.measure (UNBOUNDED_CONSTRAINTS);
    measure_result := horizontal.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       measure_result.minimum.width = expected_major and then
       measure_result.minimum.height = thickness,
       "Horizontal Scroll_Bar measurement must transpose the vertical metrics.");

    -- Cross-axis surplus is intentional: Box/Row layouts stretch children on
    -- their cross axis. The visible Scroll_Bar must retain the themed thickness
    -- instead of turning that surplus into oversized buttons/thumbs.
    vertical.arrange ((x => 0, y => 0, width => 48, height => 100));
    vertical.draw (batch);
    leading_button  := nth_round_rect_corners (batch, 1);
    trailing_button := nth_round_rect_corners (batch, 2);
    track            := nth_round_rect (batch, 1);
    thumb            := nth_rect_as_float (batch, 1);
    mark             := nth_triangle (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       action_count (batch, Guiyom.Render_Commands.Rect) = 2 and then
       action_count
         (batch, Guiyom.Render_Commands.Inset_Round_Rect_Corners) = 2 and then
       action_count (batch, Guiyom.Render_Commands.Inset_Round_Rect) = 1 and then
       action_count (batch, Guiyom.Render_Commands.Rect_As_Float) = 1 and then
       action_count (batch, Guiyom.Render_Commands.Filled_Triangle) = 2 and then
       action_count (batch, Guiyom.Render_Commands.Line) = 0 and then
       leading_button.rrcx = 16 and then
       leading_button.rrcy = 0 and then
       leading_button.rrcw = 16 and then
       leading_button.rrch = 16 and then
       leading_button.rrc_radii =
         (top_left     => 8.0,
          top_right    => 8.0,
          bottom_right => 0.0,
          bottom_left  => 0.0) and then
       Float(leading_button.rrch) -
         leading_button.rrc_radii.top_left = 8.0 and then
       leading_button.rrc_border_width = border_width and then
       trailing_button.rrcx = 16 and then
       trailing_button.rrcy = 84 and then
       trailing_button.rrcw = 16 and then
       trailing_button.rrch = 16 and then
       trailing_button.rrc_radii =
         (top_left     => 0.0,
          top_right    => 0.0,
          bottom_right => 8.0,
          bottom_left  => 8.0) and then
       leading_button.rrc_fill_color = disabled_fill and then
       trailing_button.rrc_fill_color = normal_fill and then
       track.rrx = 16 and then track.rrw = 16 and then
       track.rry = 16 and then track.rrh = 68 and then
       track.rr_fill_color = track_fill and then
       track.rr_border_color = definition.palette.Border and then
       track.rr_border_width = 0 and then track.rr_radius = 0 and then
       thumb.rx_f = 17.0 and then thumb.rw_f = 14.0 and then
       thumb.ry_f = Float(leading_button.rrcy + leading_button.rrch) and then
       mark.triangle_x = 24 and then mark.triangle_y = 8 and then
       mark.triangle_points = [(0.0, -4.0), (-4.0, 4.0), (4.0, 4.0)],
       "Vertical Scroll_Bar must use semicircle caps with rectangular " &
       "extensions, an equal-width track, a rectangular thumb, and centered filled triangles.");
    Clair.Test.Assertions.assert_true
      (reporter,
       nth_rail (batch, 1).rx = track.rrx and then
       nth_rail (batch, 2).rx = track.rrx + track.rrw - border_width and then
       nth_rail (batch, 1).ry = leading_button.rrch and then
       nth_rail (batch, 2).ry = leading_button.rrch and then
       nth_rail (batch, 1).rh = trailing_button.rrcy - leading_button.rrch and then
       nth_rail (batch, 2).rh = trailing_button.rrcy - leading_button.rrch and then
       nth_rail (batch, 1).rw = border_width and then
       nth_rail (batch, 2).rw = border_width and then
       nth_rail (batch, 1).r_fill_color = definition.palette.Border and then
       nth_rail (batch, 2).r_fill_color = definition.palette.Border,
       "Connected vertical track must draw only two side rails; button " &
       "borders own the two shared junctions exactly once.");
    clear_batch;

    context.set_offset (80);
    vertical.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       nth_round_rect_corners (batch, 1).rrc_fill_color = normal_fill and then
       nth_round_rect_corners (batch, 2).rrc_fill_color = disabled_fill and then
       nth_rect_as_float (batch, 1).ry_f + nth_rect_as_float (batch, 1).rh_f =
         Float(nth_round_rect_corners (batch, 2).rrcy),
       "At the end, the thumb must meet the trailing button and disable " &
       "only the arrow that cannot move further.");
    clear_batch;

    context.set_offset (0);
    horizontal.arrange ((x => 0, y => 0, width => 100, height => 48));
    horizontal.draw (batch);
    leading_button  := nth_round_rect_corners (batch, 1);
    trailing_button := nth_round_rect_corners (batch, 2);
    track            := nth_round_rect (batch, 1);
    thumb            := nth_rect_as_float (batch, 1);
    mark             := nth_triangle (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       action_count
         (batch, Guiyom.Render_Commands.Inset_Round_Rect_Corners) = 2 and then
       action_count (batch, Guiyom.Render_Commands.Inset_Round_Rect) = 1 and then
       action_count (batch, Guiyom.Render_Commands.Rect_As_Float) = 1 and then
       action_count (batch, Guiyom.Render_Commands.Filled_Triangle) = 2 and then
       action_count (batch, Guiyom.Render_Commands.Line) = 0 and then
       leading_button.rrcx = 0 and then
       leading_button.rrcy = 16 and then
       leading_button.rrcw = 16 and then
       leading_button.rrch = 16 and then
       leading_button.rrc_radii =
         (top_left     => 8.0,
          top_right    => 0.0,
          bottom_right => 0.0,
          bottom_left  => 8.0) and then
       Float(leading_button.rrcw) -
         leading_button.rrc_radii.top_left = 8.0 and then
       trailing_button.rrcx = 84 and then
       trailing_button.rrcy = 16 and then
       trailing_button.rrcw = 16 and then
       trailing_button.rrch = 16 and then
       trailing_button.rrc_radii =
         (top_left     => 0.0,
          top_right    => 8.0,
          bottom_right => 8.0,
          bottom_left  => 0.0) and then
       track.rrx = 16 and then track.rrw = 68 and then
       track.rry = 16 and then track.rrh = 16 and then
       track.rr_fill_color = track_fill and then
       track.rr_border_color = definition.palette.Border and then
       track.rr_border_width = 0 and then track.rr_radius = 0 and then
       thumb.ry_f = 17.0 and then thumb.rh_f = 14.0 and then
       thumb.rx_f = Float(leading_button.rrcx + leading_button.rrcw) and then
       mark.triangle_x = 8 and then mark.triangle_y = 24 and then
       mark.triangle_points = [(-4.0, 0.0), (4.0, 4.0), (4.0, -4.0)],
       "Horizontal Scroll_Bar must transpose the same outward semicircle " &
       "caps, rectangular extensions, equal-width track, rectangular thumb, and filled triangles.");
    Clair.Test.Assertions.assert_true
      (reporter,
       nth_rail (batch, 1).ry = track.rry and then
       nth_rail (batch, 2).ry = track.rry + track.rrh - border_width and then
       nth_rail (batch, 1).rx = leading_button.rrcw and then
       nth_rail (batch, 2).rx = leading_button.rrcw and then
       nth_rail (batch, 1).rw = trailing_button.rrcx - leading_button.rrcw and then
       nth_rail (batch, 2).rw = trailing_button.rrcx - leading_button.rrcw and then
       nth_rail (batch, 1).rh = border_width and then
       nth_rail (batch, 2).rh = border_width,
       "Horizontal track must transpose the same single-owner seams.");
    clear_batch;

    -- Both axes share the one-unit visual inset even when the minor allocation
    -- is too small to leave a visible thumb. Hits still use the full strip.
    for minor in Guiyom.Coord range 0 .. 16 loop
      for axis in 1 .. 2 loop
        declare
          widget : constant Guiyom.Widget.Widget_Access :=
            (if axis = 1 then vertical_widget else horizontal_widget);
          track_minor : constant Guiyom.Coord := Guiyom.Coord'min (16, minor);
          track_start : constant Guiyom.Coord := (minor - track_minor) / 2;
          visible_minor : constant Guiyom.Coord :=
            (if track_minor <= 2 then 0 else track_minor - 2);
        begin
          widget.arrange
            ((x => 0, y => 0,
              width => (if axis = 1 then minor else 100),
              height => (if axis = 1 then 100 else minor)));
          widget.draw (batch);
          if minor = 0 then
            Clair.Test.Assertions.assert_true
              (reporter, batch.commands.is_empty,
               "Zero-minor allocation must emit no drawing commands.");
          else
            leading_button := nth_round_rect_corners (batch, 1);
            trailing_button := nth_round_rect_corners (batch, 2);
            track := nth_round_rect (batch, 1);
            Clair.Test.Assertions.assert_true
              (reporter,
               action_count
                 (batch, Guiyom.Render_Commands.Inset_Round_Rect_Corners) = 2 and then
               action_count (batch, Guiyom.Render_Commands.Inset_Round_Rect) = 1 and then
               action_count (batch, Guiyom.Render_Commands.Rect_As_Float) =
                 (if visible_minor = 0 then 0 else 1) and then
               (if axis = 1 then
                  track.rrx = track_start and then
                  track.rrw = track_minor and then
                  leading_button.rrcx = track.rrx and then
                  trailing_button.rrcx = track.rrx and then
                  leading_button.rrcw = track.rrw and then
                  trailing_button.rrcw = track.rrw
                else
                  track.rry = track_start and then
                  track.rrh = track_minor and then
                  leading_button.rrcy = track.rry and then
                  trailing_button.rrcy = track.rry and then
                  leading_button.rrch = track.rrh and then
                  trailing_button.rrch = track.rrh),
               "Buttons and track must share bounded minor geometry and " &
               "omit an empty thumb in both orientations.");
            if visible_minor > 0 then
              thumb := nth_rect_as_float (batch, 1);
              Clair.Test.Assertions.assert_true
                (reporter,
                 (if axis = 1 then thumb.rw_f else thumb.rh_f) =
                   Float(visible_minor) and then
                 (if axis = 1 then thumb.rx_f else thumb.ry_f) =
                   Float(track_start + Guiyom.Coord'min (1, track_minor / 2)),
                 "Thumb side inset must remain one logical unit, bounded by " &
                 "half the track width.");
            end if;
          end if;
          clear_batch;
        end;
      end loop;
    end loop;

    context.set_geometry (viewport_extent => 100, content_extent => 100);
    vertical.arrange ((x => 0, y => 0, width => 48, height => 100));
    vertical.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       action_count
         (batch, Guiyom.Render_Commands.Inset_Round_Rect_Corners) = 2 and then
       action_count (batch, Guiyom.Render_Commands.Inset_Round_Rect) = 1 and then
       action_count (batch, Guiyom.Render_Commands.Rect_As_Float) = 0 and then
       action_count (batch, Guiyom.Render_Commands.Filled_Triangle) = 2 and then
       action_count (batch, Guiyom.Render_Commands.Line) = 0,
       "Zero-range Scroll_Bar must keep a visible neutral track and two " &
       "disabled arrow buttons while omitting the thumb.");
    clear_batch;

    context.set_geometry (viewport_extent => 1, content_extent => 100);
    vertical.arrange ((x => 0, y => 0, width => 48, height => 2));
    vertical.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       action_count
         (batch, Guiyom.Render_Commands.Inset_Round_Rect_Corners) = 2 and then
       action_count (batch, Guiyom.Render_Commands.Inset_Round_Rect) = 0 and then
       action_count (batch, Guiyom.Render_Commands.Rect_As_Float) = 0 and then
       action_count (batch, Guiyom.Render_Commands.Line) = 0 and then
       nth_round_rect_corners (batch, 1).rrcx = 16 and then
       nth_round_rect_corners (batch, 1).rrcw = 16 and then
       nth_round_rect_corners (batch, 1).rrch = 1 and then
       nth_round_rect_corners (batch, 1).rrc_radii =
         (top_left     => 1.0,
          top_right    => 1.0,
          bottom_right => 0.0,
          bottom_left  => 0.0) and then
       nth_round_rect_corners (batch, 2).rrcy = 1 and then
       nth_round_rect_corners (batch, 2).rrch = 1 and then
       nth_round_rect_corners (batch, 2).rrc_radii =
         (top_left     => 0.0,
          top_right    => 0.0,
          bottom_right => 1.0,
          bottom_left  => 1.0),
       "Tiny major allocation must collapse to two non-overlapping buttons " &
       "without emitting unreadable glyph or negative track geometry.");
    clear_batch;

    vertical.arrange ((x => 0, y => 0, width => 48, height => 1));
    vertical.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       action_count (batch, Guiyom.Render_Commands.Inset_Round_Rect) = 1 and then
       action_count (batch, Guiyom.Render_Commands.Rect_As_Float) = 0 and then
       action_count
         (batch, Guiyom.Render_Commands.Inset_Round_Rect_Corners) = 0 and then
       action_count (batch, Guiyom.Render_Commands.Line) = 0 and then
       nth_round_rect (batch, 1).rrh = 1 and then
       nth_round_rect (batch, 1).rr_radius = 0 and then
       nth_round_rect (batch, 1).rr_border_width = border_width,
       "Without room inside the tiny track border, no thumb may be drawn.");
    clear_batch;

    vertical.arrange ((x => 0, y => 0, width => 48, height => 0));
    vertical.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter, batch.commands.is_empty,
       "Zero-major Scroll_Bar allocation must emit no degenerate rendering work.");
    clear_batch;

    vertical.arrange
      ((x => 0, y => 0, width => 48, height => Guiyom.Coord'Last));
    context.set_geometry
      (viewport_extent => Guiyom.Coord'Last / 4,
       content_extent => Guiyom.Coord'Last);
    context.set_offset (Guiyom.Coord'Last / 3);
    vertical.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       action_count
         (batch, Guiyom.Render_Commands.Inset_Round_Rect_Corners) = 2 and then
       action_count (batch, Guiyom.Render_Commands.Inset_Round_Rect) = 1 and then
       action_count (batch, Guiyom.Render_Commands.Rect_As_Float) = 1 and then
       action_count (batch, Guiyom.Render_Commands.Filled_Triangle) = 2 and then
       action_count (batch, Guiyom.Render_Commands.Line) = 0,
       "Extreme major extent must preserve bounded arrow/track/thumb rendering " &
       "without proportional overflow.");
    clear_batch;

    Guiyom.Widget.destroy (vertical_widget);
    Guiyom.Widget.destroy (horizontal_widget);
    vertical := null;
    horizontal := null;
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          clear_batch;
          if vertical_widget /= null then
            Guiyom.Widget.destroy (vertical_widget);
          end if;
          if horizontal_widget /= null then
            Guiyom.Widget.destroy (horizontal_widget);
          end if;
          vertical := null;
          horizontal := null;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_scroll_bar_arrow_geometry_and_rendering;

  procedure test_scroll_bar_region_interaction
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : aliased Guiyom.Widget.Scroll.Context;
    bar     : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    horizontal : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    horizontal_widget : Guiyom.Widget.Widget_Access := null;
    batch   : Guiyom.Render_Commands.Batch;
    press   : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 6, y => 5, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 6, y => 5, which => Guiyom.Events.Left, others => <>),
       others => <>);
    motion  : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       motion => (x => 6, y => 5),
       others => <>);
    leave_ev : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Leave, others => <>);
    definition : Guiyom.Theme.Definition;
    normal_fill    : Guiyom.Color_RGBA;
    hovered_fill   : Guiyom.Color_RGBA;
    pressed_fill   : Guiyom.Color_RGBA;
    thumb_normal   : Guiyom.Color_RGBA;
    thumb_hovered  : Guiyom.Color_RGBA;
    thumb_pressed  : Guiyom.Color_RGBA;
    thumb_disabled : Guiyom.Color_RGBA;
    repeat_active  : Boolean := False;
    pointer_valid  : Boolean := False;

    procedure clear_batch is
    begin
      Guiyom.Render_Commands.clear (batch);
    end clear_batch;

    procedure left_press_at (y : Guiyom.Coord) is
    begin
      press.button.y := y;
      press.button.which := Guiyom.Events.Left;
      widget.all.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    end left_press_at;

    procedure left_release_at (y : Guiyom.Coord) is
    begin
      release.button.y := y;
      release.button.which := Guiyom.Events.Left;
      widget.all.dispatch_event (Guiyom.Events.Mouse_Button_Release, release'access);
    end left_release_at;
  begin
    context.set_geometry (viewport_extent => 20, content_extent => 100);
    context.set_line_step (10);
    context.set_offset (30);
    bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical, context'unchecked_access);
    widget := Guiyom.Widget.Widget_Access(bar);
    widget.all.arrange ((x => 0, y => 0, width => 14, height => 100));

    definition := widget.all.get_theme;
    normal_fill :=
      (definition.palette.Control_Bg(Guiyom.Theme.Normal));
    hovered_fill :=
      (definition.palette.Control_Bg(Guiyom.Theme.Hovered));
    pressed_fill :=
      (definition.palette.Control_Bg(Guiyom.Theme.Pressed));
    thumb_normal :=
      definition.palette.Scroll_Bar_Thumb(Guiyom.Theme.Normal);
    thumb_hovered :=
      definition.palette.Scroll_Bar_Thumb(Guiyom.Theme.Hovered);
    thumb_pressed :=
      definition.palette.Scroll_Bar_Thumb(Guiyom.Theme.Pressed);
    thumb_disabled :=
      definition.palette.Scroll_Bar_Thumb(Guiyom.Theme.Disabled);

    left_press_at (5);
    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
      (bar.all, repeat_active, pointer_valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 20 and then
       not repeat_active and then not pointer_valid,
       "Leading arrow must move exactly one configured line, and an unattached " &
       "Scroll_Bar must degrade cleanly to one-shot behavior when repeat " &
       "scheduling cannot be admitted.");
    motion.motion.y := 80;
    widget.all.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 20,
       "Motion while an arrow remains pressed must not emulate press-and-hold repeat or thumb drag.");
    left_release_at (80);

    context.set_offset (30);
    left_press_at (95);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 40,
       "Trailing arrow must move exactly one configured line.");
    left_release_at (95);

    context.set_offset (30);
    left_press_at (20);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 10,
       "Leading inner-track press must move exactly one viewport page.");
    motion.motion.y := 90;
    widget.all.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 10,
       "Motion after a track page press must not turn that press into thumb dragging.");
    left_release_at (90);

    context.set_offset (30);
    left_press_at (70);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 50,
       "Trailing inner-track press must move exactly one viewport page.");
    left_release_at (70);

    context.set_offset (30);
    press.button.y := 95;
    press.button.which := Guiyom.Events.Right;
    widget.all.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    motion.motion.y := 50;
    widget.all.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
      (bar.all, repeat_active, pointer_valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 30 and then
       not repeat_active and then not pointer_valid,
       "Non-left Scroll_Bar press must neither scroll, drag, nor arm repeat.");
    release.button.y := 95;
    release.button.which := Guiyom.Events.Right;
    widget.all.dispatch_event (Guiyom.Events.Mouse_Button_Release, release'access);

    context.set_offset (30);
    left_press_at (40);
    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
      (bar.all, repeat_active, pointer_valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       not repeat_active and then not pointer_valid,
       "Thumb press must remain drag-only and never arm auto-repeat.");
    motion.motion.y := 50;
    widget.all.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 46,
       "Thumb drag must map through the same inner-track travel used for rendering.");
    left_release_at (50);

    context.set_offset (0);
    left_press_at (5);
    left_release_at (5);
    context.set_offset (80);
    left_press_at (95);
    left_release_at (95);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 80,
       "Endpoint arrow presses must remain bounded no-ops.");

    context.set_geometry (viewport_extent => 100, content_extent => 100);
    context.set_offset (0);
    left_press_at (5);
    left_release_at (5);
    left_press_at (95);
    left_release_at (95);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 0,
       "Zero-range Scroll_Bar arrows must not fabricate scrolling.");

    context.set_geometry (viewport_extent => 20, content_extent => 100);
    context.set_offset (30);
    motion.motion.y := 5;
    widget.all.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       nth_round_rect_corners (batch, 1).rrc_fill_color = hovered_fill,
       "Hovering an enabled arrow must use the existing Hovered control state.");
    clear_batch;

    left_press_at (5);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       nth_round_rect_corners (batch, 1).rrc_fill_color = pressed_fill,
       "Pressing an enabled arrow must use the existing Pressed control state.");
    clear_batch;

    left_release_at (5);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       nth_round_rect_corners (batch, 1).rrc_fill_color = hovered_fill,
       "Releasing an arrow under the pointer must restore Hovered presentation.");
    clear_batch;

    widget.all.dispatch_event (Guiyom.Events.Mouse_Leave, leave_ev'access);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       nth_round_rect_corners (batch, 1).rrc_fill_color = normal_fill,
       "Mouse leave must retire arrow hover presentation without changing scroll state.");
    clear_batch;

    context.set_offset (30);
    motion.motion := (x => 6, y => 40);
    widget.all.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       nth_rect_as_float (batch, 1).rf_fill_color = thumb_hovered and then
       nth_rect_as_float (batch, 1).rf_fill_color /= thumb_normal,
       "Hovering the thumb must provide neutral feedback instead of leaving " &
       "the thumb visually unchanged.");
    clear_batch;

    left_press_at (40);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       nth_rect_as_float (batch, 1).rf_fill_color = thumb_pressed and then
       nth_rect_as_float (batch, 1).rf_fill_color /= thumb_hovered,
       "Dragging the thumb must use the Scroll_Bar Pressed semantic color.");
    clear_batch;
    left_release_at (40);

    widget.all.set_enabled (False);
    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       nth_rect_as_float (batch, 1).rf_fill_color = thumb_disabled,
       "A disabled Scroll_Bar thumb must use the Disabled semantic color.");
    clear_batch;
    widget.all.set_enabled (True);

    horizontal := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Horizontal, context'unchecked_access);
    horizontal_widget := Guiyom.Widget.Widget_Access(horizontal);
    horizontal_widget.all.arrange ((x => 0, y => 0, width => 100, height => 48));
    context.set_offset (30);

    press.button := (x => 5, y => 6, which => Guiyom.Events.Left, others => <>);
    horizontal_widget.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    release.button := (x => 5, y => 6, which => Guiyom.Events.Left, others => <>);
    horizontal_widget.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 30,
       "Cross-axis surplus outside the centered Scroll_Bar visual strip must " &
       "not become a hidden interactive hit target.");

    press.button := (x => 5, y => 24, which => Guiyom.Events.Left, others => <>);
    horizontal_widget.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    release.button := (x => 5, y => 24, which => Guiyom.Events.Left, others => <>);
    horizontal_widget.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 20,
       "Horizontal leading arrow must remain interactive in the centered " &
       "themed-thickness strip.");

    context.set_offset (30);
    press.button := (x => 40, y => 24, which => Guiyom.Events.Left, others => <>);
    horizontal_widget.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    motion.motion := (x => 50, y => 24);
    horizontal_widget.all.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
    release.button := (x => 50, y => 24, which => Guiyom.Events.Left, others => <>);
    horizontal_widget.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 48,
       "Horizontal thumb drag must transpose the vertical inner-track mapping " &
       "without using stretched cross-axis geometry.");

    Guiyom.Widget.destroy (horizontal_widget);
    horizontal := null;
    Guiyom.Widget.destroy (widget);
    bar := null;
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          clear_batch;
          if horizontal_widget /= null then
            Guiyom.Widget.destroy (horizontal_widget);
          end if;
          if widget /= null then
            Guiyom.Widget.destroy (widget);
          end if;
          horizontal := null;
          bar := null;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_scroll_bar_region_interaction;

  procedure test_scroll_bar_press_hold_repeat
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : aliased Guiyom.Widget.Scroll.Context;
    temporal_requests : aliased Natural := 0;
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe
        (temporal_request_counter => temporal_requests'access,
         temporal_admission       => True);
    bar : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    owned_by_root : Boolean := False;
    repeat_active : Boolean := False;
    pointer_valid : Boolean := False;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 6, y => 5, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 6, y => 5, which => Guiyom.Events.Left, others => <>),
       others => <>);
    motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       motion => (x => 6, y => 5),
       others => <>);
    reset_ev : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Input_Reset, others => <>);

    procedure force_due (offset : Duration := -0.001) is
    begin
      Guiyom.Widget.Scroll_Bar.Tester.set_repeat_deadline_offset_for_test
        (bar.all, offset);
      Guiyom.Widget.Tester.dispatch_captured_pointer_repeat_tick_for_test
        (root);
    end force_due;

    procedure release_left (x : Guiyom.Coord; y : Guiyom.Coord) is
    begin
      release.button := (x => x, y => y, which => Guiyom.Events.Left, others => <>);
      root.all.dispatch_event
        (Guiyom.Events.Mouse_Button_Release, release'access);
    end release_left;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Scroll_Bar.Tester.initial_repeat_delay_for_test = 0.400 and then
       Guiyom.Widget.Scroll_Bar.Tester.repeat_interval_for_test = 0.050,
       "Scroll_Bar repeat policy must remain the accepted 400 ms initial " &
       "delay and 50 ms steady interval.");

    context.set_geometry (viewport_extent => 20, content_extent => 200);
    context.set_line_step (10);
    context.set_offset (50);

    bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical, context'unchecked_access);
    widget := Guiyom.Widget.Widget_Access(bar);
    root.all.add_child (widget);
    owned_by_root := True;
    root.all.arrange ((x => 0, y => 0, width => 12, height => 100));
    widget.all.arrange ((x => 0, y => 0, width => 12, height => 100));

    root.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
      (bar.all, repeat_active, pointer_valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 40 and then repeat_active and then pointer_valid and then
       temporal_requests = 1,
       "Leading arrow press must move immediately once, arm repeat, and request " &
       "one absolute temporal deadline.");

    force_due (0.100);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 40 and then temporal_requests = 2,
       "An unrelated early Window temporal opportunity must not move the " &
       "ScrollBar and must preserve its later semantic deadline.");

    force_due;
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 30 and then temporal_requests = 3,
       "A held leading arrow must repeat one line at the first due opportunity.");

    force_due (-1.000);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 20 and then temporal_requests = 4,
       "A delayed repeat opportunity must coalesce missed deadlines into one " &
       "line action rather than replaying a catch-up burst.");
    Guiyom.Widget.Tester.dispatch_captured_pointer_repeat_tick_for_test (root);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 20 and then temporal_requests = 5,
       "An immediate second tick after a delayed repeat must wait for the new " &
       "50 ms deadline.");

    motion.motion := (x => 30, y => 5);
    root.all.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
    force_due;
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 20 and then temporal_requests = 5,
       "Moving outside the originally pressed arrow must pause movement without " &
       "renewing a Window deadline in the background.");

    motion.motion := (x => 6, y => 5);
    root.all.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       temporal_requests = 6,
       "Moving back into a paused held arrow must re-admit one absolute deadline.");
    force_due;
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 10 and then temporal_requests = 7,
       "Moving back into the held arrow must resume repeat without a new press.");

    release_left (6, 5);
    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
      (bar.all, repeat_active, pointer_valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       not repeat_active and then not pointer_valid,
       "Left release must retire the repeat state deterministically.");
    force_due;
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 10 and then temporal_requests = 7,
       "No repeat action may survive release or the capture-chain retirement.");

    context.set_offset (0);
    press.button := (x => 6, y => 5, which => Guiyom.Events.Left, others => <>);
    root.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
      (bar.all, repeat_active, pointer_valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 0 and then temporal_requests = 7 and then
       not repeat_active and then not pointer_valid,
       "A held arrow already at its range endpoint must stay a bounded no-op " &
       "without admitting an idle Window deadline.");
    release_left (6, 5);

    context.set_offset (10);
    press.button := (x => 6, y => 5, which => Guiyom.Events.Left, others => <>);
    root.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
      (bar.all, repeat_active, pointer_valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 0 and then temporal_requests = 7 and then
       repeat_active and then not pointer_valid,
       "An immediate arrow step that reaches the endpoint must preserve press " &
       "ownership but avoid admitting an unnecessary initial repeat deadline.");
    release_left (6, 5);

    -- Track repeat uses the same scheduler but reclassifies against the current
    -- thumb on every due opportunity. At this geometry y=70 starts in trailing
    -- track, moves one page immediately and once more, then the thumb reaches
    -- the held pointer and further page repeat stops.
    context.set_geometry (viewport_extent => 20, content_extent => 100);
    context.set_offset (30);
    press.button := (x => 6, y => 70, which => Guiyom.Events.Left, others => <>);
    root.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 50,
       "Trailing track press must keep its immediate one-page action.");
    force_due;
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 70,
       "Held trailing track must repeat one page while the pointer remains in " &
       "the live trailing-track region.");
    force_due;
    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
      (bar.all, repeat_active, pointer_valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 70 and then repeat_active and then not pointer_valid,
       "Track repeat must stop scheduling when current thumb geometry reaches " &
       "the held pointer while preserving release ownership.");
    release_left (6, 70);

    context.set_offset (70);
    press.button := (x => 6, y => 20, which => Guiyom.Events.Left, others => <>);
    root.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 50,
       "Leading track press must keep its immediate one-page action.");
    force_due;
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 30,
       "Held leading track must repeat pages symmetrically.");
    release_left (6, 20);

    context.set_geometry (viewport_extent => 20, content_extent => 200);
    context.set_offset (50);
    press.button := (x => 6, y => 95, which => Guiyom.Events.Left, others => <>);
    root.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    force_due;
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 70,
       "Vertical trailing arrow must repeat the same one-line action.");
    release_left (6, 95);

    -- Detaching an actively repeating control must retire temporal state before
    -- the old parent/capture publication disappears.
    context.set_offset (50);
    press.button := (x => 6, y => 5, which => Guiyom.Events.Left, others => <>);
    root.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    Guiyom.Widget.remove_child (root.all, widget);
    owned_by_root := False;
    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
      (bar.all, repeat_active, pointer_valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       not repeat_active and then not pointer_valid,
       "Detaching a held Scroll_Bar must retire repeat state under the old LCBS boundary.");
    Guiyom.Widget.destroy (widget);
    bar := null;
    widget := null;

    -- Verify the transposed horizontal arrow path uses the same timing contract.
    context.set_geometry (viewport_extent => 20, content_extent => 200);
    context.set_offset (50);
    bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Horizontal, context'unchecked_access);
    widget := Guiyom.Widget.Widget_Access(bar);
    root.all.add_child (widget);
    owned_by_root := True;
    widget.all.arrange ((x => 0, y => 0, width => 100, height => 12));

    press.button := (x => 95, y => 6, which => Guiyom.Events.Left, others => <>);
    root.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 60,
       "Horizontal trailing arrow must move immediately by one line.");
    force_due;
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 70,
       "Horizontal trailing arrow must use the same 400/50 repeat path.");
    release_left (95, 6);

    context.set_offset (50);
    press.button := (x => 5, y => 6, which => Guiyom.Events.Left, others => <>);
    root.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    force_due;
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 30,
       "Horizontal leading arrow must repeat symmetrically.");
    release_left (5, 6);

    context.set_offset (50);
    press.button := (x => 95, y => 6, which => Guiyom.Events.Left, others => <>);
    root.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    widget.all.set_enabled (False);
    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
      (bar.all, repeat_active, pointer_valid);
    force_due;
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 60 and then
       not repeat_active and then not pointer_valid,
       "Disabling a held Scroll_Bar must retire repeat state before any later tick.");
    widget.all.set_enabled (True);
    release_left (95, 6);

    context.set_offset (50);
    press.button := (x => 5, y => 6, which => Guiyom.Events.Left, others => <>);
    root.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    widget.all.dispatch_event (Guiyom.Events.Input_Reset, reset_ev'access);
    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
      (bar.all, repeat_active, pointer_valid);
    force_due;
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 40 and then
       not repeat_active and then not pointer_valid,
       "Input_Reset must retire an active Scroll_Bar repeat before any later tick.");
    release_left (5, 6);

    Guiyom.Widget.destroy (root);
    root := null;
    owned_by_root := False;
    bar := null;
    widget := null;
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          if root /= null then
            if not owned_by_root and then widget /= null then
              Guiyom.Widget.destroy (widget);
            end if;
            Guiyom.Widget.destroy (root);
          elsif widget /= null then
            Guiyom.Widget.destroy (widget);
          end if;
          root := null;
          widget := null;
          bar := null;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_scroll_bar_press_hold_repeat;

  procedure test_scroll_bar_window_repeat_deadline
    (reporter : in out Clair.Test.Reporter.Context)
  is
    BACKLOG : constant Positive := 32;
    filler  : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.None, others => <>);

    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    window_widget : Guiyom.Widget.Widget_Access := null;
    context : aliased Guiyom.Widget.Scroll.Context;
    bar : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    repeat_active : Boolean := False;
    pointer_valid : Boolean := False;
    success : Boolean := False;
    found : Boolean := False;
    discarded : Guiyom.Events.Event;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 6, y => 5, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 6, y => 5, which => Guiyom.Events.Left, others => <>),
       others => <>);

    procedure drain_raw_queue is
    begin
      loop
        Guiyom.Session.Tester.dequeue_raw_event_for_test
          (session, discarded, found);
        exit when not found;
      end loop;
    end drain_raw_queue;

    scroll_cleanup_started : Boolean := False;
    scroll_cleanup_finished : Boolean := False;
    procedure cleanup is
    begin
      if scroll_cleanup_finished then
        return;
      elsif scroll_cleanup_started then
        raise Program_Error with "Scroll fixture cleanup already failed";
      end if;
      scroll_cleanup_started := True;
      if window_widget /= null then
        Guiyom.Widget.release_live (window_widget);
        window_widget := null;
      end if;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
      bar := null;
      widget := null;
      scroll_cleanup_finished := True;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 160, height => 120),
       title               => "Scroll repeat deadline integration");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (window, (x => 0, y => 0, width => 160, height => 120));
    window_widget :=
      Guiyom.Widget.Window.Tester.retain_widget_for_test (window);

    context.set_geometry (viewport_extent => 20, content_extent => 100);
    context.set_line_step (10);
    context.set_offset (30);
    bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical, context'unchecked_access);
    widget := Guiyom.Widget.Widget_Access(bar);
    window_widget.all.add_child (widget);
    widget.all.arrange ((x => 0, y => 0, width => 12, height => 100));
    Guiyom.Widget.release_live (window_widget);
    window_widget := null;

    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Button_Press, press'access);
    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
      (bar.all, repeat_active, pointer_valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 20 and then repeat_active and then pointer_valid,
       "A live Window/Session must admit the initial absolute Scroll_Bar " &
       "repeat deadline.");

    -- Ordinary Windows do not opt into Menu's strict-layout repeat suspension.
    -- This fixture deliberately has no Show: its admitted captured claim, not
    -- native mapping, owns the default temporal opportunity tested below.
    Clair.Test.Assertions.assert_true
      (reporter, not window.is_visible,
       "Default Window repeat dispatch must retain its existing hidden-Window semantics.");

    drain_raw_queue;

    -- Rearm the real production deadline path with a short bounded test delay.
    -- The polling loop waits only for publication into Session pending state;
    -- no wall-clock latency value is asserted.
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Scroll_Bar.Tester.schedule_repeat_deadline_for_test
         (bar.all, 0.010),
       "Scroll_Bar must admit an absolute Window-local repeat deadline.");

    for i in 1 .. BACKLOG loop
      Guiyom.Session.Tester.enqueue_raw_event_for_test
        (session, filler, success);
      Clair.Test.Assertions.assert_true
        (reporter, success,
         "Repeat-deadline fixture must enqueue bounded unrelated FIFO work.");
    end loop;

    for attempt in 1 .. 1_000 loop
      exit when
        Guiyom.Session.Tester.window_temporal_pending_for_test (session);
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.window_temporal_pending_for_test (session),
       "One-shot scheduler must publish the due Window identity into targeted " &
       "Session pending state.");

    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 20,
       "Targeted repeat fairness must allow one older FIFO item to progress.");

    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 10,
       "A due Scroll_Bar deadline must execute on the second Session " &
       "opportunity instead of waiting behind the remaining FIFO backlog.");

    Guiyom.Session.Tester.dequeue_raw_event_for_test
      (session, discarded, found);
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then discarded.kind = Guiyom.Events.None,
       "Targeted repeat dispatch must leave unrelated FIFO backlog intact.");

    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Button_Release, release'access);
    cleanup;
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          cleanup;
        exception
          when secondary : others => stop_failed_fixture(primary, secondary);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_scroll_bar_window_repeat_deadline;

  procedure test_scroll_bar_ui_tick_isolation_and_targeted_fairness
    (reporter : in out Clair.Test.Reporter.Context)
  is
    BACKLOG : constant Positive := 32;
    filler  : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.None, others => <>);

    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    root : Guiyom.Widget.Widget_Access := null;
    context : aliased Guiyom.Widget.Scroll.Context;
    bar : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    saturated : Boolean := False;
    success : Boolean := False;
    found : Boolean := False;
    discarded : Guiyom.Events.Event;

    procedure clear_capture_and_release is
    begin
      if root /= null then
        begin
          Guiyom.Widget.Tester.set_captured_widget_for_test (root.all, null);
        exception
          when others => null;
        end;
        Guiyom.Widget.release_live (root);
        root := null;
      end if;
    end clear_capture_and_release;

    scroll_cleanup_started : Boolean := False;
    scroll_cleanup_finished : Boolean := False;
    procedure cleanup is
    begin
      if scroll_cleanup_finished then
        return;
      elsif scroll_cleanup_started then
        raise Program_Error with "Scroll fixture cleanup already failed";
      end if;
      scroll_cleanup_started := True;
      clear_capture_and_release;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
      bar := null;
      widget := null;
      scroll_cleanup_finished := True;
    end cleanup;

    procedure drain_raw_queue is
    begin
      loop
        Guiyom.Session.Tester.dequeue_raw_event_for_test
          (session, discarded, found);
        exit when not found;
      end loop;
    end drain_raw_queue;

    procedure enqueue_backlog is
    begin
      for i in 1 .. BACKLOG loop
        Guiyom.Session.Tester.enqueue_raw_event_for_test
          (session, filler, success);
        if not success then
          raise Program_Error with
            "Scroll targeted fairness fixture could not enqueue backlog";
        end if;
      end loop;
    end enqueue_backlog;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 160, height => 120),
       title               => "Scroll targeted temporal isolation");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (window, (x => 0, y => 0, width => 160, height => 120));
    identity := Guiyom.Widget.Window.Tester.identity_for_test (window);

    context.set_geometry (viewport_extent => 20, content_extent => 100);
    context.set_line_step (10);
    context.set_offset (30);
    bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical, context'unchecked_access);
    widget := Guiyom.Widget.Widget_Access(bar);
    root := Guiyom.Widget.Window.Tester.retain_widget_for_test (window);
    root.all.add_child (widget);
    widget.all.arrange ((x => 0, y => 0, width => 12, height => 100));
    Guiyom.Widget.Tester.set_captured_widget_for_test (root.all, widget);

    -- Establish a known empty FIFO fixture, then prove the historical H4 path
    -- has been cut: ordinary Session FIFO progress has no captured-control
    -- authority and cannot execute a due ScrollBar repeat.
    Guiyom.Session.Tester.saturate_event_queue_for_test
      (session, filler, saturated);
    Clair.Test.Assertions.assert_true
      (reporter, saturated,
       "Temporal isolation fixture must discover ordinary queue capacity.");
    drain_raw_queue;

    Guiyom.Widget.Scroll_Bar.Tester.arm_leading_arrow_repeat_for_test
      (bar.all, pointer_major => 5, pointer_minor => 6);
    enqueue_backlog;

    for i in 1 .. BACKLOG loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 30,
       "Draining an arbitrarily deep ordinary FIFO must not execute captured " &
       "ScrollBar semantics.");

    -- The same already-due control action enters targeted Session state instead
    -- of FIFO. Under pressure one FIFO item progresses, then the Window-local
    -- action executes while the remaining backlog stays queued.
    enqueue_backlog;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.request_window_temporal_opportunity_for_test
         (session, identity),
       "Due ScrollBar work must admit through targeted Window temporal state.");

    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 30,
       "Targeted fairness must preserve one bounded FIFO turn.");

    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 20,
       "Targeted due repeat must execute on the second Session opportunity " &
       "independently of the remaining FIFO depth.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_paint_pending (window) and then
       Guiyom.Session.Tester.window_visual_pending_for_test (session),
       "Semantic repeat must publish a separate exact Window paint obligation " &
       "without executing paint inside the temporal callback.");

    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_paint_pending (window),
       "A bounded FIFO turn must separate semantic progress from visual " &
       "dispatch under sustained backlog.");

    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.is_paint_pending (window) and then
       not Guiyom.Session.Tester.window_visual_pending_for_test (session),
       "Exact Window paint must execute on the next targeted turn instead of " &
       "waiting behind the remaining FIFO backlog.");

    Guiyom.Session.Tester.dequeue_raw_event_for_test
      (session, discarded, found);
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then discarded.kind = Guiyom.Events.None,
       "Targeted temporal and visual turns must leave unrelated FIFO backlog " &
       "intact.");

    cleanup;
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          cleanup;
        exception
          when secondary : others => stop_failed_fixture(primary, secondary);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_scroll_bar_ui_tick_isolation_and_targeted_fairness;

  procedure test_targeted_window_temporal_fairness_and_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    filler : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.None, others => <>);

    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;

    window_a : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    window_b : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    root_a : Guiyom.Widget.Widget_Access := null;
    root_b : Guiyom.Widget.Widget_Access := null;

    context_a : aliased Guiyom.Widget.Scroll.Context;
    context_b : aliased Guiyom.Widget.Scroll.Context;
    bar_a : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    bar_b : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    widget_a : Guiyom.Widget.Widget_Access := null;
    widget_b : Guiyom.Widget.Widget_Access := null;

    saturated : Boolean := False;
    success   : Boolean := False;
    found     : Boolean := False;
    discarded : Guiyom.Events.Event;
    identity_a : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    identity_b : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;

    procedure clear_capture_and_release
      (root : in out Guiyom.Widget.Widget_Access) is
    begin
      if root /= null then
        begin
          Guiyom.Widget.Tester.set_captured_widget_for_test (root.all, null);
        exception
          when others => null;
        end;
        Guiyom.Widget.release_live (root);
        root := null;
      end if;
    end clear_capture_and_release;

    scroll_cleanup_started : Boolean := False;
    scroll_cleanup_finished : Boolean := False;
    procedure cleanup is
    begin
      if scroll_cleanup_finished then
        return;
      elsif scroll_cleanup_started then
        raise Program_Error with "Scroll fixture cleanup already failed";
      end if;
      scroll_cleanup_started := True;
      clear_capture_and_release (root_a);
      clear_capture_and_release (root_b);

      if not window_a.is_null then
        Guiyom.Widget.Window.destroy (window_a);
      end if;
      if not window_b.is_null then
        Guiyom.Widget.Window.destroy (window_b);
      end if;

      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;

      bar_a := null;
      bar_b := null;
      widget_a := null;
      widget_b := null;
      scroll_cleanup_finished := True;
    end cleanup;

    procedure mark_session_finalized is
    begin
      session_initialized := False;
    end mark_session_finalized;

    procedure drain_raw_queue is
    begin
      loop
        Guiyom.Session.Tester.dequeue_raw_event_for_test
          (session, discarded, found);
        exit when not found;
      end loop;
    end drain_raw_queue;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    window_a := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 160, height => 120),
       title               => "Targeted temporal A");
    window_b := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 160, height => 120),
       title               => "Targeted temporal B");

    Guiyom.Widget.Window.Tester.arrange_for_test
      (window_a, (x => 0, y => 0, width => 160, height => 120));
    Guiyom.Widget.Window.Tester.arrange_for_test
      (window_b, (x => 0, y => 0, width => 160, height => 120));

    identity_a := Guiyom.Widget.Window.Tester.identity_for_test (window_a);
    identity_b := Guiyom.Widget.Window.Tester.identity_for_test (window_b);

    context_a.set_geometry (viewport_extent => 20, content_extent => 100);
    context_a.set_line_step (10);
    context_a.set_offset (10);
    context_b.set_geometry (viewport_extent => 20, content_extent => 100);
    context_b.set_line_step (10);
    context_b.set_offset (10);

    bar_a := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical, context_a'unchecked_access);
    bar_b := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical, context_b'unchecked_access);
    widget_a := Guiyom.Widget.Widget_Access(bar_a);
    widget_b := Guiyom.Widget.Widget_Access(bar_b);

    root_a := Guiyom.Widget.Window.Tester.retain_widget_for_test (window_a);
    root_b := Guiyom.Widget.Window.Tester.retain_widget_for_test (window_b);
    root_a.all.add_child (widget_a);
    root_b.all.add_child (widget_b);
    widget_a.all.arrange ((x => 0, y => 0, width => 12, height => 100));
    widget_b.all.arrange ((x => 0, y => 0, width => 12, height => 100));
    Guiyom.Widget.Tester.set_captured_widget_for_test (root_a.all, widget_a);
    Guiyom.Widget.Tester.set_captured_widget_for_test (root_b.all, widget_b);

    -- Establish a known clean Session queue/visual fixture without using the
    -- new temporal side channel.
    Guiyom.Session.Tester.saturate_event_queue_for_test
      (session, filler, saturated);
    Clair.Test.Assertions.assert_true
      (reporter, saturated,
       "Targeted temporal fixture must discover ordinary queue capacity.");
    drain_raw_queue;

    Guiyom.Widget.Scroll_Bar.Tester.arm_leading_arrow_repeat_for_test
      (bar_a.all, pointer_major => 5, pointer_minor => 6);
    Guiyom.Widget.Scroll_Bar.Tester.arm_leading_arrow_repeat_for_test
      (bar_b.all, pointer_major => 5, pointer_minor => 6);

    -- Two queued items prove bounded alternation: one FIFO turn, one targeted
    -- temporal turn, then the next FIFO item remains available.
    for i in 1 .. 2 loop
      Guiyom.Session.Tester.enqueue_raw_event_for_test
        (session, filler, success);
      Clair.Test.Assertions.assert_true
        (reporter, success,
         "Targeted temporal fairness fixture must enqueue FIFO filler.");
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.request_window_temporal_opportunity_for_test
         (session, identity_a),
       "Live Window temporal work must admit through the Session side channel.");

    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       context_a.get_offset = 10 and then context_b.get_offset = 10,
       "First pressured opportunity must preserve temporal work while one " &
       "older FIFO item gets its bounded fairness turn.");

    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       context_a.get_offset = 0 and then context_b.get_offset = 10,
       "Targeted temporal dispatch must mutate only the requested Window " &
       "capture chain.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_paint_pending (window_a),
       "Targeted temporal dispatch may create a Window paint obligation but " &
       "must not execute paint implicitly.");

    Guiyom.Session.Tester.dequeue_raw_event_for_test
      (session, discarded, found);
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then discarded.kind = Guiyom.Events.None,
       "Targeted temporal turn must not consume the next FIFO item.");

    -- B was armed only to prove target locality. Retire that independent
    -- capture before the stale-A phase so its own future temporal deadline
    -- cannot obscure the generation-safety assertion below.
    Guiyom.Widget.Tester.set_captured_widget_for_test (root_b.all, null);

    -- Admit work for A again, then retire A before dispatch. Generation-aware
    -- Registry admission must turn that pending identity into a harmless stale
    -- no-op and must not redirect it to B.
    context_a.set_offset (10);
    Guiyom.Widget.Scroll_Bar.Tester.arm_leading_arrow_repeat_for_test
      (bar_a.all, pointer_major => 5, pointer_minor => 6);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.request_window_temporal_opportunity_for_test
         (session, identity_a) and then
       Guiyom.Session.Tester.request_window_visual_opportunity_for_test
         (session, identity_a),
       "Pre-retirement temporal and visual work must be admitted while A is live.");

    clear_capture_and_release (root_a);
    Guiyom.Widget.Window.destroy (window_a);

    for attempt in 1 .. 8 loop
      exit when
        Guiyom.Session.Tester.window_targeted_pending_count_for_test (session) = 0;
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.window_targeted_pending_count_for_test (session) = 0
       and then
       not Guiyom.Session.Tester.window_temporal_pending_for_test (session)
       and then
       not Guiyom.Session.Tester.window_visual_pending_for_test (session),
       "Stale Window temporal and visual work must be consumed without " &
       "persistent state.");
    Clair.Test.Assertions.assert_true
      (reporter,
       context_b.get_offset = 10,
       "Stale A temporal work must never dispatch through B.");

    -- Teardown must clear an admitted target even when no host opportunity is
    -- supplied before finalization.
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.request_window_temporal_opportunity_for_test
         (session, identity_b) and then
       Guiyom.Session.Tester.request_window_visual_opportunity_for_test
         (session, identity_b),
       "Live B temporal and visual work must admit before teardown.");
    clear_capture_and_release (root_b);
    Guiyom.Widget.Window.destroy (window_b);
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    mark_session_finalized;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.window_targeted_pending_count_for_test (session) = 0
       and then
       not Guiyom.Session.Tester.window_temporal_pending_for_test (session)
       and then
       not Guiyom.Session.Tester.window_visual_pending_for_test (session),
       "Session teardown must clear all targeted temporal and visual state.");

  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          cleanup;
        exception
          when secondary : others => stop_failed_fixture(primary, secondary);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context_a.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context_b.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_targeted_window_temporal_fairness_and_lifecycle;

  procedure test_window_targeted_work_queue_scale
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    admitted : Boolean := True;

    procedure cleanup is
    begin
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    -- Fill every fixed (Window slot, work-kind) node. This proves the
    -- Session-local targeted queue remains bounded/allocation-free at the
    -- complete Window limit while supporting simultaneous temporal and visual
    -- obligations.
    for slot in 1 .. Guiyom.MAX_WINDOW_HANDLES loop
      identity := Guiyom.Session.Tester.make_window_identity_for_test (slot);
      admitted := admitted and then
        Guiyom.Session.Tester.request_window_temporal_opportunity_for_test
          (session, identity);
      admitted := admitted and then
        Guiyom.Session.Tester.request_window_visual_opportunity_for_test
          (session, identity);
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       admitted and then
       Guiyom.Session.Tester.window_targeted_pending_count_for_test (session) =
         Guiyom.MAX_WINDOW_HANDLES * 2 and then
       Guiyom.Session.Tester.window_temporal_pending_for_test (session) and then
       Guiyom.Session.Tester.window_visual_pending_for_test (session),
       "Targeted Window work queue must admit the complete fixed two-kind " &
       "Session bound.");

    -- Repeated publication for the same generation/kind coalesces in-place;
    -- it may not grow queue depth or create another owner.
    for slot in 1 .. Guiyom.MAX_WINDOW_HANDLES loop
      identity := Guiyom.Session.Tester.make_window_identity_for_test (slot);
      admitted := admitted and then
        Guiyom.Session.Tester.request_window_temporal_opportunity_for_test
          (session, identity);
      admitted := admitted and then
        Guiyom.Session.Tester.request_window_visual_opportunity_for_test
          (session, identity);
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       admitted and then
       Guiyom.Session.Tester.window_targeted_pending_count_for_test (session) =
         Guiyom.MAX_WINDOW_HANDLES * 2,
       "Repeated targeted publication must coalesce without exceeding the " &
       "fixed full-bound queue.");

    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    session_initialized := False;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.window_targeted_pending_count_for_test (session) = 0
       and then
       not Guiyom.Session.Tester.window_temporal_pending_for_test (session)
       and then
       not Guiyom.Session.Tester.window_visual_pending_for_test (session),
       "Session teardown must clear both targeted work kinds.");

  exception
    when others =>
      cleanup;
      raise;
  end test_window_targeted_work_queue_scale;

  procedure test_window_temporal_deadline_heap_scale
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : Guiyom.Session.Context;
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    found : Boolean := False;
    all_scheduled : Boolean := True;
    ordered : Boolean := True;
  begin
    -- Fill the complete fixed Session bound in reverse deadline order. This
    -- validates capacity and heap insertion without creating Windows/tasks.
    for slot in 1 .. Guiyom.MAX_WINDOW_HANDLES loop
      identity :=
        Guiyom.Session.Tester.make_window_identity_for_test (slot);
      all_scheduled :=
        all_scheduled and then
        Guiyom.Session.Tester.schedule_window_temporal_mailbox_for_test
          (session,
           identity,
           Duration(Guiyom.MAX_WINDOW_HANDLES - slot + 1) * 0.0004);
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       all_scheduled and then
       Guiyom.Session.Tester.window_temporal_deadline_count_for_test (session) =
         Guiyom.MAX_WINDOW_HANDLES,
       "Window temporal min-heap must admit the complete fixed 1,024-slot " &
       "Session bound without allocation or overflow.");

    for expected in reverse 1 .. Guiyom.MAX_WINDOW_HANDLES loop
      Guiyom.Session.Tester.take_window_temporal_mailbox_due_for_test
        (session, 1.0, identity, found);
      ordered :=
        ordered and then found and then
        Guiyom.Session.Tester.window_identity_slot_for_test (identity) = expected;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       ordered and then
       Guiyom.Session.Tester.window_temporal_deadline_count_for_test (session) = 0,
       "Window temporal min-heap must pop reverse-inserted deadlines in strict " &
       "deadline order across the complete fixed Session bound.");

    -- Refill every slot with one common late deadline, then decrease-key every
    -- identity to a unique earlier deadline. This models many active Windows
    -- rearming frames while proving O(log N) heap repair remains coherent.
    all_scheduled := True;
    for slot in 1 .. Guiyom.MAX_WINDOW_HANDLES loop
      identity :=
        Guiyom.Session.Tester.make_window_identity_for_test (slot);
      all_scheduled :=
        all_scheduled and then
        Guiyom.Session.Tester.schedule_window_temporal_mailbox_for_test
          (session, identity, 0.900);
    end loop;
    for slot in 1 .. Guiyom.MAX_WINDOW_HANDLES loop
      identity :=
        Guiyom.Session.Tester.make_window_identity_for_test (slot);
      all_scheduled :=
        all_scheduled and then
        Guiyom.Session.Tester.schedule_window_temporal_mailbox_for_test
          (session, identity, Duration(slot) * 0.0004);
    end loop;

    ordered := True;
    for expected in 1 .. Guiyom.MAX_WINDOW_HANDLES loop
      Guiyom.Session.Tester.take_window_temporal_mailbox_due_for_test
        (session, 1.0, identity, found);
      ordered :=
        ordered and then found and then
        Guiyom.Session.Tester.window_identity_slot_for_test (identity) = expected;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       all_scheduled and then ordered and then
       Guiyom.Session.Tester.window_temporal_deadline_count_for_test (session) = 0,
       "Window temporal min-heap must preserve all 1,024 slots through " &
       "same-identity decrease-key rearming.");

    -- Replacing one current slot generation with a later deadline exercises
    -- the sift-down path; the distinct second slot must become the root.
    declare
      old_one : constant Guiyom.Window_Identity :=
        Guiyom.Session.Tester.make_window_identity_for_test (1, 1);
      new_one : constant Guiyom.Window_Identity :=
        Guiyom.Session.Tester.make_window_identity_for_test (1, 2);
      two : constant Guiyom.Window_Identity :=
        Guiyom.Session.Tester.make_window_identity_for_test (2, 1);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Session.Tester.schedule_window_temporal_mailbox_for_test
           (session, old_one, 0.100) and then
         Guiyom.Session.Tester.schedule_window_temporal_mailbox_for_test
           (session, two, 0.200) and then
         Guiyom.Session.Tester.schedule_window_temporal_mailbox_for_test
           (session, new_one, 0.900),
         "Newer same-slot Window generation must replace stale heap ownership.");

      Guiyom.Session.Tester.take_window_temporal_mailbox_due_for_test
        (session, 1.0, identity, found);
      Clair.Test.Assertions.assert_true
        (reporter,
         found and then identity = two,
         "Later newer-generation replacement must sift down behind an earlier " &
         "different Window deadline.");

      Guiyom.Session.Tester.take_window_temporal_mailbox_due_for_test
        (session, 1.0, identity, found);
      Clair.Test.Assertions.assert_true
        (reporter,
         found and then identity = new_one and then
         Guiyom.Session.Tester.window_temporal_deadline_count_for_test (session) = 0,
         "Temporal heap must retain only the newer generation after replacement.");
    end;

  end test_window_temporal_deadline_heap_scale;

  procedure test_window_temporal_deadline_generation_safety
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    old_window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    new_window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    old_identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    new_identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;

    procedure mark_session_finalized is
    begin
      session_initialized := False;
    end mark_session_finalized;

    procedure cleanup is
    begin
      if not old_window.is_null then
        Guiyom.Widget.Window.destroy (old_window);
      end if;
      if not new_window.is_null then
        Guiyom.Widget.Window.destroy (new_window);
      end if;
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    old_window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 64, height => 64),
       title               => "Temporal old generation");
    old_identity :=
      Guiyom.Widget.Window.Tester.identity_for_test (old_window);
    Guiyom.Widget.Window.destroy (old_window);

    new_window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 64, height => 64),
       title               => "Temporal new generation");
    new_identity :=
      Guiyom.Widget.Window.Tester.identity_for_test (new_window);

    Clair.Test.Assertions.assert_true
      (reporter,
       old_identity /= new_identity and then
       Guiyom.Session.Tester.same_window_registry_slot_for_test
         (old_identity, new_identity),
       "Window Registry must reuse the retired slot with a distinct generation " &
       "for the temporal stale-publication regression.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.request_window_temporal_deadline_for_test
         (session, new_identity, 0.500),
       "Current Window generation must admit its bounded temporal deadline.");

    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Session.Tester.request_window_temporal_deadline_for_test
         (session, old_identity, 0.010),
       "A late deadline request from the retired generation must not overwrite " &
       "newer same-slot Window temporal ownership.");

    -- Finalization occurs before the future deadline is required. It must wake
    -- and join the deadline scheduler without waiting for that deadline or
    -- retaining Window authority.
    Guiyom.Widget.Window.destroy (new_window);
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    mark_session_finalized;

  exception
    when others =>
      cleanup;
      raise;
  end test_window_temporal_deadline_generation_safety;

  procedure test_scroll_bar_press_failure_cleanup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : aliased Guiyom.Widget.Scroll.Context;
    root    : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    bar     : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    press   : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 6, y => 5, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 6, y => 5, which => Guiyom.Events.Left, others => <>),
       others => <>);
    batch : Guiyom.Render_Commands.Batch;
    expected_failure : Boolean := False;
    normal_fill : Guiyom.Color_RGBA;

    scroll_cleanup_started : Boolean := False;
    scroll_cleanup_finished : Boolean := False;
    procedure cleanup is
    begin
      if scroll_cleanup_finished then
        return;
      elsif scroll_cleanup_started then
        raise Program_Error with "Scroll fixture cleanup already failed";
      end if;
      scroll_cleanup_started := True;
      Guiyom.Render_Commands.clear (batch);
      if widget /= null then
        Guiyom.Widget.destroy (widget);
        bar := null;
      end if;
      if root /= null then
        context.detach (root);
        Guiyom.Widget.destroy (root);
      end if;
      scroll_cleanup_finished := True;
    end cleanup;
  begin
    context.set_geometry (viewport_extent => 20, content_extent => 100);
    context.set_line_step (10);
    context.set_offset (30);
    context.attach (root);
    bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical, context'unchecked_access);
    widget := Guiyom.Widget.Widget_Access(bar);
    widget.all.arrange ((x => 0, y => 0, width => 12, height => 100));
    normal_fill :=
      (widget.all.get_theme.palette.Control_Bg(Guiyom.Theme.Normal));

    Guiyom.Widget.Tester.fail_next_root_layout_invalidation_for_test (root);
    begin
      widget.all.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    exception
      when error : Program_Error =>
        expected_failure :=
          Ada.Exceptions.Exception_Message (error) =
            "Guiyom.Widget.Tester: injected root layout invalidation failure";
    end;

    widget.all.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       expected_failure and then
       context.get_offset = 20 and then
       nth_round_rect_corners (batch, 1).rrc_fill_color = normal_fill,
       "Arrow observer failure must preserve the primary error, keep the committed offset, and retire pressed presentation.");
    Guiyom.Render_Commands.clear (batch);

    widget.all.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    widget.all.dispatch_event (Guiyom.Events.Mouse_Button_Release, release'access);
    Clair.Test.Assertions.assert_true
      (reporter, context.get_offset = 10,
       "A Scroll_Bar must accept the next arrow transaction immediately after observer failure cleanup.");

    cleanup;
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          cleanup;
        exception
          when secondary : others => stop_failed_fixture(primary, secondary);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_scroll_bar_press_failure_cleanup;

  procedure test_disable_retires_scroll_bar_drag
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : aliased Guiyom.Widget.Scroll.Context;
    bar : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 6, y => 40, which => Guiyom.Events.Left, others => <>),
       others => <>);
    motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       motion => (x => 6, y => 80),
       others => <>);
  begin
    context.set_geometry (viewport_extent => 20, content_extent => 100);
    context.set_offset (20);
    bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical, context'unchecked_access);
    widget := Guiyom.Widget.Widget_Access(bar);
    widget.all.arrange ((x => 0, y => 0, width => 12, height => 100));

    widget.all.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    widget.all.set_enabled (False);
    widget.all.set_enabled (True);
    widget.all.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);

    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 20,
       "Disabling a dragging Scroll_Bar must retire stale drag state before " &
       "later re-enable.");

    Guiyom.Widget.destroy (widget);
    bar := null;
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          if widget /= null then
            Guiyom.Widget.destroy (widget);
          end if;
          bar := null;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_disable_retires_scroll_bar_drag;

  procedure test_relative_movement_long_run
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context      : Guiyom.Widget.Scroll.Context;
    layout_count : aliased Natural := 0;
    paint_count  : aliased Natural := 0;
    widget       : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe
        (layout_invalidation_counter => layout_count'access,
         paint_invalidation_counter  => paint_count'access);
    baseline_refs : Natural := 0;
    final_state    : Guiyom.Widget.Scroll.Snapshot;
  begin
    context.set_geometry
      (viewport_extent => 1_000,
       content_extent  => 1_000_000);
    context.set_line_step (7);
    context.set_offset (400_000);
    context.attach (widget);
    baseline_refs :=
      Guiyom.Widget.Tester.active_reference_count_for_test (widget.all);

    for cycle in 1 .. 25_000 loop
      context.move_lines (1);
      context.move_pages (1);
      context.move_lines (-1);
      context.move_pages (-1);
    end loop;

    final_state := context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       final_state.offset = 400_000 and then
       final_state.viewport_extent = 1_000 and then
       final_state.content_extent = 1_000_000 and then
       final_state.line_step = 7 and then
       layout_count = 100_000 and then
       paint_count = 100_000,
       "100,000 alternating line/page movements must preserve coherent bounded Scroll state and exact observer work.");
    Clair.Test.Assertions.assert_true
      (reporter,
       baseline_refs = 1 and then
       Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) =
         baseline_refs,
       "Long-run relative movement must not accumulate observer lifetime retains.");

    context.detach (widget);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) = 0,
       "Long-run Scroll observer detach must return lifetime ownership to baseline.");
    Guiyom.Widget.destroy (widget);
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          if widget /= null then
            begin
              context.detach (widget);
            exception
              when error : others => remember(error);
            end;
            Guiyom.Widget.destroy (widget);
          end if;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_relative_movement_long_run;

  procedure test_scroll_bar_lifecycle_stress
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : aliased Guiyom.Widget.Scroll.Context;
    bar     : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    press   : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 5, y => 5, which => Guiyom.Events.Left, others => <>),
       others => <>);
    reset_ev : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Input_Reset, others => <>);
    refs_balanced : Boolean := True;
    all_reclaimed : Boolean := True;
  begin
    context.set_geometry (viewport_extent => 20, content_extent => 100);
    context.set_line_step (1);
    context.set_offset (50);

    for cycle in 1 .. 2_000 loop
      bar := Guiyom.Widget.Scroll_Bar.create
        ((if cycle mod 2 = 0
          then Guiyom.Widget.Scroll_Bar.Horizontal
          else Guiyom.Widget.Scroll_Bar.Vertical),
         context'unchecked_access);
      widget := Guiyom.Widget.Widget_Access(bar);

      if cycle mod 2 = 0 then
        widget.all.arrange ((x => 0, y => 0, width => 100, height => 12));
      else
        widget.all.arrange ((x => 0, y => 0, width => 12, height => 100));
      end if;

      refs_balanced := refs_balanced and then
        Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) = 1;

      widget.all.dispatch_event
        (Guiyom.Events.Mouse_Button_Press, press'access);
      if cycle mod 2 = 0 then
        widget.all.dispatch_event (Guiyom.Events.Input_Reset, reset_ev'access);
      else
        widget.all.set_enabled (False);
        widget.all.set_enabled (True);
      end if;

      Guiyom.Widget.finalize (widget.all);
      refs_balanced := refs_balanced and then
        Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) = 0;

      Guiyom.Widget.destroy (widget);
      all_reclaimed := all_reclaimed and then widget = null;
      bar := null;

      -- With no observer attached this reset cannot call stale Widget storage.
      -- A leaked Context observer would also exhaust the fixed 64-slot table
      -- long before this loop completes.
      context.set_offset (50);
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       refs_balanced,
       "Repeated Scroll_Bar attach/reset/disable/finalize cycles must release the one Context observer retain exactly once.");
    Clair.Test.Assertions.assert_true
      (reporter,
       all_reclaimed and then context.get_offset = 50,
       "2,000 Scroll_Bar lifecycle cycles must reclaim every Widget and leave the shared Context reusable without observer accumulation.");
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          if widget /= null then
            Guiyom.Widget.destroy (widget);
          end if;
          bar := null;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_scroll_bar_lifecycle_stress;

  procedure test_scroll_bar_repeat_long_run
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : aliased Guiyom.Widget.Scroll.Context;
    temporal_requests : aliased Natural := 0;
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe
        (temporal_request_counter => temporal_requests'access,
         temporal_admission       => True);
    bar : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    owned_by_root : Boolean := False;
    baseline_refs : Natural := 0;
    repeat_active : Boolean := False;
    pointer_valid : Boolean := False;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 6, y => 95, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 6, y => 95, which => Guiyom.Events.Left, others => <>),
       others => <>);
  begin
    context.set_geometry
      (viewport_extent => 20,
       content_extent  => 100_100);
    context.set_line_step (1);
    context.set_offset (0);

    bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical, context'unchecked_access);
    widget := Guiyom.Widget.Widget_Access(bar);
    root.all.add_child (widget);
    owned_by_root := True;
    widget.all.arrange ((x => 0, y => 0, width => 12, height => 100));
    baseline_refs :=
      Guiyom.Widget.Tester.active_reference_count_for_test (widget.all);

    root.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    for cycle in 1 .. 10_000 loop
      Guiyom.Widget.Scroll_Bar.Tester.set_repeat_deadline_offset_for_test
        (bar.all, -0.001);
      Guiyom.Widget.Tester.dispatch_captured_pointer_repeat_tick_for_test (root);
    end loop;

    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
      (bar.all, repeat_active, pointer_valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       context.get_offset = 10_001 and then
       temporal_requests = 10_001 and then
       repeat_active and then pointer_valid,
       "10,000 held-arrow repeat opportunities must produce exactly one " &
       "bounded line action and one bounded deadline renewal per due opportunity.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) =
         baseline_refs + 1,
       "Long-run held repeat must keep exactly the one expected pointer-capture " &
       "retain without accumulating per-tick Widget/Scroll ownership.");

    root.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);
    Guiyom.Widget.Scroll_Bar.Tester.capture_repeat_state_for_test
      (bar.all, repeat_active, pointer_valid);
    Clair.Test.Assertions.assert_true
      (reporter,
       not repeat_active and then not pointer_valid and then
       context.get_offset = 10_001 and then
       Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) =
         baseline_refs,
       "Release after long-run repeat must retire temporal state, release the " &
       "capture retain, and avoid an extra movement.");

    Guiyom.Widget.destroy (root);
    root := null;
    owned_by_root := False;
    widget := null;
    bar := null;
  exception
    when primary : others =>
      declare
        failed : Boolean := False;
        failure : Ada.Exceptions.Exception_Occurrence;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not failed then
            Ada.Exceptions.save_occurrence(failure, error);
            failed := True;
          end if;
        end remember;
      begin
        begin
          if root /= null then
            if not owned_by_root and then widget /= null then
              Guiyom.Widget.destroy (widget);
            end if;
            Guiyom.Widget.destroy (root);
          elsif widget /= null then
            Guiyom.Widget.destroy (widget);
          end if;
          root := null;
          widget := null;
          bar := null;
        exception
          when error : others => remember(error);
        end;
        begin
          declare
            closed : Guiyom.Widget.Scroll.Close_Result := Guiyom.Widget.Scroll.Completed;
          begin
            context.close_observers (closed);
            if closed /= Guiyom.Widget.Scroll.Completed then
              raise Program_Error with "Scroll fixture observer drain is pending";
            end if;
          end;
        exception
          when error : others => remember(error);
        end;
        if failed then
          stop_failed_fixture(primary, failure);
        end if;
      end;
      raise;
  end test_scroll_bar_repeat_long_run;

  procedure test_scroll_viewport_extreme_wheel_and_teardown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    view   : Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
      Guiyom.Widget.Scroll_Viewport.create;
    widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(view);
    v_scroll : constant Guiyom.Widget.Scroll.Context_Access :=
      view.get_vertical_scroll_context;
    h_scroll : constant Guiyom.Widget.Scroll.Context_Access :=
      view.get_horizontal_scroll_context;
    wheel : aliased Guiyom.Events.Event :=
      (kind  => Guiyom.Events.Mouse_Wheel,
       wheel =>
         (unit => Guiyom.Events.Scroll_Lines,
          x       => 0,
          y       => 0,
          delta_x => Guiyom.Coord'Last,
          delta_y => Guiyom.Coord'Last),
       others => <>);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) = 2,
       "Scroll_Viewport must own one observer pin per embedded Scroll context.");

    v_scroll.set_geometry
      (viewport_extent => 0,
       content_extent  => Guiyom.Coord'Last);
    h_scroll.set_geometry
      (viewport_extent => 0,
       content_extent  => Guiyom.Coord'Last);
    view.on_mouse_wheel (wheel'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       v_scroll.get_offset = Guiyom.Coord'Last and then
       h_scroll.get_offset = Guiyom.Coord'Last,
       "Extreme positive Scroll_Viewport wheel deltas must saturate without wrap.");

    wheel.wheel.delta_x := Guiyom.Coord'First;
    wheel.wheel.delta_y := Guiyom.Coord'First;
    view.on_mouse_wheel (wheel'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       v_scroll.get_offset = 0 and then h_scroll.get_offset = 0,
       "Extreme negative Scroll_Viewport wheel deltas must clamp without overflow.");

    wheel.wheel.unit := Guiyom.Events.Logical_Distance;
    wheel.wheel.delta_x := 3;
    wheel.wheel.delta_y := 7;
    v_scroll.set_line_step (91);
    view.on_mouse_wheel (wheel'access);
    Clair.Test.Assertions.assert_true
      (reporter, v_scroll.get_offset = 7 and then h_scroll.get_offset = 3,
       "Precise wheel displacement must preserve both logical axes independently of line size.");
    wheel.wheel.delta_x := Guiyom.Coord'Last;
    wheel.wheel.delta_y := Guiyom.Coord'Last;
    view.on_mouse_wheel (wheel'access);
    Clair.Test.Assertions.assert_true
      (reporter, v_scroll.get_offset = Guiyom.Coord'Last and then
       h_scroll.get_offset = Guiyom.Coord'Last,
       "Extreme positive logical distance must clamp without arithmetic wrap.");
    wheel.wheel.delta_x := Guiyom.Coord'First;
    wheel.wheel.delta_y := Guiyom.Coord'First;
    view.on_mouse_wheel (wheel'access);
    Clair.Test.Assertions.assert_true
      (reporter, v_scroll.get_offset = 0 and then h_scroll.get_offset = 0,
       "Extreme negative logical distance must clamp without signed negation overflow.");

    Guiyom.Widget.finalize (widget.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) = 0,
       "Scroll_Viewport teardown must detach both embedded Context observers.");
    Guiyom.Widget.destroy (widget);
    view := null;
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.destroy (widget);
      end if;
      view := null;
      raise;
  end test_scroll_viewport_extreme_wheel_and_teardown;

  procedure test_viewport_destroy_closes_external_observers
    (reporter : in out Clair.Test.Reporter.Context)
  is
    view : Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    observer : Guiyom.Widget.Widget_Access := null;
    vertical, horizontal : Guiyom.Widget.Scroll.Context_Lease;
    vertical_owned, horizontal_owned : Boolean := False;

    procedure cleanup is
      failed : Boolean := False;
      failure : Ada.Exceptions.Exception_Occurrence;
      procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
      begin
        if not failed then
          Ada.Exceptions.save_occurrence(failure, error);
          failed := True;
        end if;
      end remember;
    begin
      begin
        if vertical_owned then
          Guiyom.Widget.Scroll.detach (vertical, observer);
          Guiyom.Widget.Scroll.release (vertical);
          vertical_owned := False;
        end if;
      exception
        when error : others => remember(error);
      end;
      begin
        if horizontal_owned then
          Guiyom.Widget.Scroll.detach (horizontal, observer);
          Guiyom.Widget.Scroll.release (horizontal);
          horizontal_owned := False;
        end if;
      exception
        when error : others => remember(error);
      end;
      begin
        Guiyom.Widget.destroy (widget);
        view := null;
      exception
        when error : others => remember(error);
      end;
      begin
        Guiyom.Widget.destroy (observer);
      exception
        when error : others => remember(error);
      end;
      if failed then
        Ada.Exceptions.reraise_occurrence(failure);
      end if;
      if widget /= null or else observer /= null then
        raise Program_Error with "Viewport fixture retains destruction ownership";
      end if;
    end cleanup;
  begin
    view := Guiyom.Widget.Scroll_Viewport.create;
    widget := Guiyom.Widget.Widget_Access(view);
    observer := Guiyom.Widget.Tester.create_probe (null);
    Guiyom.Widget.Scroll.acquire
      (view.get_vertical_scroll_context.all, vertical);
    vertical_owned := True;
    Guiyom.Widget.Scroll.acquire
      (view.get_horizontal_scroll_context.all, horizontal);
    horizontal_owned := True;
    view.get_vertical_scroll_context.set_geometry (10, 100);
    view.get_horizontal_scroll_context.set_geometry (20, 200);
    Guiyom.Widget.Scroll.attach (vertical, observer);
    Guiyom.Widget.Scroll.attach (horizontal, observer);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test(observer.all) = 2,
       "Both owned Contexts must initially own their external observer hold.");

    Guiyom.Widget.destroy (widget);
    view := null;
    Clair.Test.Assertions.assert_true
      (reporter, widget = null and then
       Guiyom.Widget.Tester.active_reference_count_for_test(observer.all) = 0,
       "Viewport logical teardown must drain all owned Context observers, " &
       "even while external value leases survive.");
    Guiyom.Widget.Scroll.move_distance (vertical, 7);
    Guiyom.Widget.Scroll.move_distance (horizontal, 9);
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Widget.Scroll.get_snapshot(vertical).offset = 7 and then
       Guiyom.Widget.Scroll.get_snapshot(horizontal).offset = 9,
       "Owner teardown must preserve independently leased Scroll values.");
    cleanup;
  exception
    when primary : others =>
      begin
        cleanup;
      exception
        when secondary : others => stop_failed_fixture (primary, secondary);
      end;
      raise;
  end test_viewport_destroy_closes_external_observers;

  procedure test_notification_late_reclaim_preserves_primary
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : aliased Guiyom.Widget.Scroll.Context;
    root, failing : Guiyom.Widget.Widget_Access := null;
    disposal : aliased Guiyom.Widget.Widget_Access := null;
    finalized, reclaimed : aliased Natural := 0;
    armed, observed : Boolean := False;

    procedure retire_observer is
    begin
      if armed then
        armed := False;
        context.detach (failing);
        root.remove_child (failing);
        Guiyom.Widget.destroy (failing);
      end if;
    end retire_observer;

    procedure cleanup is
    begin
      armed := False;
      if disposal /= null then
        begin
          context.detach (disposal);
          if failing /= null then
            if root /= null then
              root.remove_child (failing);
            end if;
            Guiyom.Widget.destroy (failing);
          end if;
        exception
          when others =>
            if reclaimed /= 1 then
              raise;
            end if;
        end;
        if reclaimed /= 1 then
          raise Program_Error with "Scroll fixture retains failed-reclaim storage";
        end if;
        failing := null;
        Guiyom.Widget.Tester.dispose_reclaim_failure_for_test (disposal'access);
      end if;
      Guiyom.Widget.destroy (root);
      if root /= null then
        raise Program_Error with "Scroll fixture retains callback root";
      end if;
    end cleanup;
  begin
    root := Guiyom.Widget.Tester.create_root_endpoint_probe
      (layout_callback => retire_observer'unrestricted_access);
    failing := Guiyom.Widget.Tester.create_reclaim_failure_probe
      (finalized'access, reclaimed'access);
    disposal := failing;
    root.add_child (failing);
    context.attach (failing);
    context.set_geometry (0, 100);
    armed := True;
    begin
      context.set_offset (1);
    exception
      when error : others =>
        observed := Ada.Exceptions.Exception_Message(error) =
          "Guiyom.Widget.Tester: injected post-reclaim failure";
        Ada.Text_IO.Put_Line
          ("Scroll late reclaim observed: " & Ada.Exceptions.Exception_Message(error) &
           "; finalized=" & finalized'image & "; reclaimed=" & reclaimed'image);
    end;
    Clair.Test.Assertions.assert_true
      (reporter, observed and then finalized = 1 and then reclaimed = 1,
       "Notification completion must preserve the exact late reclaim error " &
       "without releasing a consumed observer hold a second time.");
    cleanup;
  exception
    when primary : others =>
      begin
        cleanup;
      exception
        when secondary : others =>
          begin
            Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
              Ada.Exceptions.Exception_Information(primary));
            Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
              Ada.Exceptions.Exception_Information(secondary));
          exception
            when others => null;
          end;
          GNAT.OS_Lib.OS_Exit (1);
      end;
      raise;
  end test_notification_late_reclaim_preserves_primary;

  procedure test_owner_close_waits_for_notification
    (reporter : in out Clair.Test.Reporter.Context)
  is
    protected gate is
      procedure entered;
      entry await_entered;
      procedure release_callback;
      entry await_release;
      procedure finished (failed : Boolean);
      entry await_finished;
      function worker_failed return Boolean;
    private
      callback_entered : Boolean := False;
      released : Boolean := False;
      done : Boolean := False;
      failure : Boolean := False;
    end gate;
    protected body gate is
      procedure entered is
      begin
        callback_entered := True;
      end entered;
      entry await_entered when callback_entered is
      begin
        null;
      end await_entered;
      procedure release_callback is
      begin
        released := True;
      end release_callback;
      entry await_release when released is
      begin
        null;
      end await_release;
      procedure finished (failed : Boolean) is
      begin
        failure := failed;
        done := True;
      end finished;
      entry await_finished when done is
      begin
        null;
      end await_finished;
      function worker_failed return Boolean is (failure);
    end gate;
    view : Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access := null;
    widget, observer : Guiyom.Widget.Widget_Access := null;
    lease : Guiyom.Widget.Scroll.Context_Lease;
    lease_owned : Boolean := False;
    result : Guiyom.Widget.Scroll.Close_Result;
    rejected : Boolean := False;

    procedure pause_notification is
    begin
      gate.entered;
      gate.await_release;
    end pause_notification;

    procedure cleanup is
    begin
      gate.release_callback;
      if lease_owned then
        Guiyom.Widget.Scroll.close_observers (lease, result);
        if result /= Guiyom.Widget.Scroll.Completed then
          raise Program_Error with "Paused Scroll fixture still owns notification";
        end if;
        Guiyom.Widget.Scroll.release (lease);
        lease_owned := False;
      end if;
      Guiyom.Widget.destroy (widget);
      view := null;
      Guiyom.Widget.destroy (observer);
    end cleanup;
  begin
    view := Guiyom.Widget.Scroll_Viewport.create;
    widget := Guiyom.Widget.Widget_Access(view);
    observer := Guiyom.Widget.Tester.create_root_endpoint_probe
      (layout_callback => pause_notification'unrestricted_access);
    view.get_vertical_scroll_context.set_geometry (10, 100);
    Guiyom.Widget.Scroll.acquire (view.get_vertical_scroll_context.all, lease);
    lease_owned := True;
    Guiyom.Widget.Scroll.attach (lease, observer);
    declare
      task notifier;
      task body notifier is
      begin
        begin
          Guiyom.Widget.Scroll.set_offset (lease, 1);
          gate.finished (False);
        exception
          when others => gate.finished (True);
        end;
      end notifier;
    begin
      select
        gate.await_entered;
      or
        delay 10.0;
        gate.release_callback;
        GNAT.OS_Lib.OS_Exit (1);
      end select;
      Guiyom.Widget.Scroll.detach (lease, observer);
      begin
        Guiyom.Widget.Scroll.attach (lease, observer);
      exception
        when error : Program_Error =>
          rejected := Ada.Exceptions.Exception_Message(error) =
            "Guiyom.Scroll: observer retirement is pending";
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then
         not Guiyom.Widget.Scroll.observer_detached(lease, observer) and then
         Guiyom.Widget.Tester.active_reference_count_for_test(observer.all) = 1,
         "An open Context must reject reactivation while the old notification " &
         "owns its exact retired subscription.");
      rejected := False;
      Guiyom.Widget.destroy (widget);
      Clair.Test.Assertions.assert_true
        (reporter, widget /= null and then
         Guiyom.Widget.Tester.active_reference_count_for_test(observer.all) = 1,
         "Owner destruction must preserve its Context while one notification " &
         "ticket owns the single persistent observer hold.");
      Guiyom.Widget.Scroll.close_observers (lease, result);
      Clair.Test.Assertions.assert_true
        (reporter, result = Guiyom.Widget.Scroll.Pending,
         "Close must report Pending rather than wait for an admitted callback.");
      begin
        Guiyom.Widget.Scroll.attach (lease, observer);
      exception
        when Program_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected,
         "Pending close must reject new registration without reopening intent.");
      gate.release_callback;
      select
        gate.await_finished;
      or
        delay 10.0;
        GNAT.OS_Lib.OS_Exit (1);
      end select;
      Clair.Test.Assertions.assert_true
        (reporter, not gate.worker_failed,
         "An already-admitted notification must finish after owner close.");
    exception
      when others =>
        gate.release_callback;
        raise;
    end;
    Guiyom.Widget.destroy (widget);
    view := null;
    Guiyom.Widget.Scroll.close_observers (lease, result);
    Clair.Test.Assertions.assert_true
      (reporter, widget = null and then result = Guiyom.Widget.Scroll.Completed and then
       Guiyom.Widget.Tester.active_reference_count_for_test(observer.all) = 0 and then
       Guiyom.Widget.Scroll.get_snapshot(lease).offset = 1,
       "After flight settlement owner teardown must finish and preserve leased values.");
    cleanup;
  exception
    when primary : others =>
      begin
        cleanup;
      exception
        when secondary : others => stop_failed_fixture (primary, secondary);
      end;
      raise;
  end test_owner_close_waits_for_notification;

  procedure test_last_value_release_requires_observer_drain
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Guiyom.Widget.Scroll.Context_Access := null;
    lease : Guiyom.Widget.Scroll.Context_Lease;
    observer : Guiyom.Widget.Widget_Access := null;
    lease_owned : Boolean := False;
    rejected : Boolean := False;
    result : Guiyom.Widget.Scroll.Close_Result;

    procedure cleanup is
    begin
      if lease_owned then
        Guiyom.Widget.Scroll.close_observers (lease, result);
        if result /= Guiyom.Widget.Scroll.Completed then
          raise Program_Error with "Last-value fixture close remains pending";
        end if;
        Guiyom.Widget.Scroll.release (lease);
        lease_owned := False;
      end if;
      if context /= null then
        free_context(context);
      end if;
      Guiyom.Widget.destroy(observer);
    end cleanup;
  begin
    context := new Guiyom.Widget.Scroll.Context;
    observer := Guiyom.Widget.Tester.create_probe(null);
    Guiyom.Widget.Scroll.acquire(context.all, lease);
    lease_owned := True;
    Guiyom.Widget.Scroll.attach(lease, observer);
    free_context(context);
    begin
      Guiyom.Widget.Scroll.release(lease);
    exception
      when error : Program_Error =>
        rejected := Ada.Exceptions.Exception_Message(error) =
          "Guiyom.Scroll: close observers before last value release";
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected and then
       Guiyom.Widget.Tester.active_reference_count_for_test(observer.all) = 1,
       "An explicit last release must diagnose missing drain and preserve " &
       "the still-live value handle and exact observer hold.");
    cleanup;
  exception
    when primary : others =>
      begin
        cleanup;
      exception
        when secondary : others => stop_failed_fixture (primary, secondary);
      end;
      raise;
  end test_last_value_release_requires_observer_drain;

  procedure test_observer_reclaim_reservation_and_transfer_failures
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Probe renames Guiyom.Widget.Scroll.Tester;
    use type Probe.Fault_Kind;
    use type Probe.Ownership_Snapshot;

    procedure exercise (kind : Probe.Fault_Kind) is
      -- No Session initialize/event source/worker: existing protocol_locking GC
      -- tests use this same explicitly pumped, default-constructed Session form.
      session : aliased Guiyom.Session.Context;
      context : Guiyom.Widget.Scroll.Context;
      finalized, reclaimed : aliased Natural := 0;
      target, witness : Guiyom.Widget.Widget_Access := null;
      saved : Probe.Reservation_Override;
      receipt : Probe.Fault_Receipt;
      saturation_owned, fault_captured : Boolean := False;
      observed : Boolean := False;
      result : Guiyom.Widget.Scroll.Close_Result;
      before, after : Probe.Ownership_Snapshot;
      expected_holds : constant Natural :=
        (case kind is
           when Probe.Reservation_Overflow => Natural'Last,
           when Probe.Before_Append => 0,
           when Probe.After_Transfer => 1);
      expected_queue : constant Natural :=
        (if kind = Probe.After_Transfer then 1 else 0);

      procedure cleanup is
      begin
        Guiyom.Session.Tester.set_gc_enqueue_failure_for_test
          (session, Guiyom.Session.Tester.No_GC_Enqueue_Failure);
        if saturation_owned then
          Probe.restore_reservation(saved);
          saturation_owned := False;
        end if;
        if fault_captured then
          Probe.recover_injected_fault(context, session, receipt);
          fault_captured := False;
        end if;
        context.close_observers(result);
        if result /= Guiyom.Widget.Scroll.Completed then
          raise Program_Error with "Reclaim fault fixture still owns observers";
        end if;
        -- The local case can physically free during close; never touch this
        -- non-owning witness after close. Session cases remain queue-owned.
        witness := null;
        Guiyom.Widget.destroy(target);
        Guiyom.Session.Tester.process_widget_gc_for_test(session);
        if Guiyom.Session.Tester.pending_widget_gc_count(session) /= 0 then
          raise Program_Error with "Reclaim fault fixture still owns a GC hold";
        end if;
      end cleanup;

      procedure assert_sticky (use_close : Boolean) is
        again : Boolean := False;
      begin
        before := Probe.ownership(witness);
        begin
          if use_close then
            context.close_observers(result);
          else
            context.detach(witness);
          end if;
        exception
          when error : Program_Error =>
            again := Ada.Exceptions.Exception_Message(error) = Probe.fault_message(kind);
        end;
        after := Probe.ownership(witness);
        Clair.Test.Assertions.assert_true
          (reporter, again and then before = after and then
           not context.observer_detached(witness) and then
           Guiyom.Session.Tester.pending_widget_gc_count(session) = expected_queue and then
           Guiyom.Session.Tester.pending_widget_gc_occurrences_for_test
             (session, witness) = expected_queue,
           "A stored observer fault must not retry or alter either storage owner.");
      end assert_sticky;
    begin
      target := Guiyom.Widget.Tester.create_reclaim_probe
        (finalized'Access, reclaimed'Access);
      witness := target;
      context.attach(target);
      -- Deliberately destroy while GC owner is null: otherwise destroy itself
      -- enqueues and final Scroll release bypasses the enqueue branch under test.
      Guiyom.Widget.destroy(target);
      before := Probe.ownership(witness);
      Clair.Test.Assertions.assert_true
        (reporter, target = null and then finalized = 1 and then reclaimed = 0 and then
         before.active_refs = 1 and then before.destroyed and then
         before.reclaim_requested and then not before.reclaim_queued and then
         before.reclaim_holds = 0 and then before.boundary_live,
         "The one Scroll observer must be the destroyed probe's remaining live hold.");

      case kind is
        when Probe.Reservation_Overflow =>
          Probe.saturate_reservation(witness, saved);
          saturation_owned := True;
        when Probe.Before_Append | Probe.After_Transfer =>
          Guiyom.Session.Tester.prepare_diagnostics_for_test (session);
          Guiyom.Widget.Tester.set_gc_owner_address_for_test
            (witness.all, session'Address);
          Guiyom.Session.Tester.set_gc_enqueue_failure_for_test
            (session,
             (if kind = Probe.Before_Append then Guiyom.Session.Tester.Before_GC_Append
              else Guiyom.Session.Tester.After_GC_Transfer));
      end case;
      begin
        if kind = Probe.Before_Append then
          context.detach(witness);
        else
          context.close_observers(result);
        end if;
      exception
        when error : Program_Error =>
          observed := Ada.Exceptions.Exception_Message(error) = Probe.fault_message(kind);
      end;
      -- Capture before assertions; the exact test-owned fault receipt is the
      -- only authority for cleanup, including an assertion exception below.
      Probe.capture_fault(context, witness, kind, receipt);
      fault_captured := True;
      after := Probe.ownership(witness);
      Clair.Test.Assertions.assert_true
        (reporter, observed and then after.active_refs = 1 and then
         after.reclaim_holds = expected_holds and then
         after.reclaim_queued = (kind = Probe.After_Transfer) and then
         after.destroyed and then after.reclaim_requested and then after.boundary_live and then
         after.lease_pins = 0 and then finalized = 1 and then reclaimed = 0 and then
         not context.observer_detached(witness) and then
         Guiyom.Session.Tester.pending_widget_gc_count(session) = expected_queue and then
         Guiyom.Session.Tester.pending_widget_gc_occurrences_for_test
           (session, witness) = expected_queue,
         "Failure must preserve the exact observer retain and only an appended queue hold.");
      assert_sticky(False);
      assert_sticky(True);

      if kind = Probe.After_Transfer then
        -- Proves that the queue owns the reservation despite the escaping error:
        -- while the faulted observer retain remains, GC requeues the same hold.
        Guiyom.Session.Tester.process_widget_gc_for_test(session);
        after := Probe.ownership(witness);
        Clair.Test.Assertions.assert_true
          (reporter, after.active_refs = 1 and then after.reclaim_holds = 1 and then
           after.reclaim_queued and then reclaimed = 0 and then
           Guiyom.Session.Tester.pending_widget_gc_count(session) = 1 and then
           Guiyom.Session.Tester.pending_widget_gc_occurrences_for_test
             (session, witness) = 1,
           "An appended reclaim hold remains queue-owned while the observer retain is faulted.");
      end if;

      if saturation_owned then
        Probe.restore_reservation(saved);
        saturation_owned := False;
      end if;
      Probe.recover_injected_fault(context, session, receipt);
      fault_captured := False;
      context.close_observers(result);
      Clair.Test.Assertions.assert_true
        (reporter, result = Guiyom.Widget.Scroll.Completed,
         "Only deliberate test-authorized recovery may settle the known fault.");

      if kind = Probe.Reservation_Overflow then
        -- Local close physically freed the target. No further pointer access.
        witness := null;
        Clair.Test.Assertions.assert_true
          (reporter, finalized = 1 and then reclaimed = 1 and then
           Guiyom.Session.Tester.pending_widget_gc_count(session) = 0,
           "Restored local reservation must release and reclaim exactly once.");
      else
        -- Pre-append recovery enqueues its first hold; post-transfer recovery
        -- must use the existing hold without creating a second queue entry.
        after := Probe.ownership(witness);
        Clair.Test.Assertions.assert_true
          (reporter, after.active_refs = 0 and then after.reclaim_holds = 1 and then
           after.reclaim_queued and then reclaimed = 0 and then
           Guiyom.Session.Tester.pending_widget_gc_count(session) = 1 and then
           Guiyom.Session.Tester.pending_widget_gc_occurrences_for_test
             (session, witness) = 1,
           "Settling the observer must leave exactly one queue-owned reclaim hold.");
        witness := null;
      end if;
      cleanup;
      -- A second explicit GC opportunity and close cannot duplicate either step.
      Guiyom.Session.Tester.process_widget_gc_for_test(session);
      context.close_observers(result);
      Clair.Test.Assertions.assert_true
        (reporter, result = Guiyom.Widget.Scroll.Completed and then
         finalized = 1 and then reclaimed = 1 and then
         Guiyom.Session.Tester.pending_widget_gc_count(session) = 0,
         "Repeated drain must not enqueue, finalize, or reclaim a second time.");
    exception
      when primary : others =>
        begin
          cleanup;
        exception
          when secondary : others =>
            -- Reports both occurrences best-effort, then terminates before the
            -- borrowed Session/counters can unwind with an unsettled owner.
            stop_failed_fixture(primary, secondary);
        end;
        raise;
    end exercise;
  begin
    for kind in Probe.Fault_Kind loop
      exercise(kind);
    end loop;
  end test_observer_reclaim_reservation_and_transfer_failures;

  procedure test_widget_gc_batch_fault_containment
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package GC renames Guiyom.Session.Tester;
    package Probe renames Guiyom.Widget.Scroll.Tester;
    use type Ada.Exceptions.Exception_Id;
    use type GC.GC_Batch_Snapshot;
    use type Probe.Ownership_Snapshot;
    type Batch_Fault_Kind is
      (Before_Requeue_Transfer, After_Requeue_Transfer, After_Reclaim_Commit);

    function fault_message (kind : Batch_Fault_Kind) return String is
    begin
      case kind is
        when Before_Requeue_Transfer =>
          return "Guiyom.Session: injected pre-append reclaim failure";
        when After_Requeue_Transfer =>
          return "Guiyom.Session: injected post-transfer reclaim failure";
        when After_Reclaim_Commit =>
          return "Guiyom.Widget.Tester: injected post-reclaim failure";
      end case;
    end fault_message;

    procedure exercise (kind : Batch_Fault_Kind) is
      -- No initialize, event source, worker, or background GC. Every drain is
      -- explicit, and Session/counters outlive every Widget and receipt.
      session : aliased Guiyom.Session.Context;
      context : Guiyom.Widget.Scroll.Context;
      type Counter_Array is array (Positive range 1 .. 3) of aliased Natural;
      finalized, reclaimed : Counter_Array := [others => 0];
      type Target_Array is array (Positive range 1 .. 3) of Guiyom.Widget.Widget_Access;
      target, witness, identity : Target_Array := [others => null];
      disposal : aliased Guiyom.Widget.Widget_Access := null;
      created : Natural := 0;
      receipt : GC.GC_Fault_Receipt;
      fault_captured, observed, observer_owned : Boolean := False;
      disposal_in_progress : Boolean := False;
      original : Ada.Exceptions.Exception_Occurrence;
      batch : GC.GC_Batch_Snapshot;
      result : Guiyom.Widget.Scroll.Close_Result;

      procedure destroy_checked (value : in out Guiyom.Widget.Widget_Access) is
      begin
        Guiyom.Widget.destroy(value);
      exception
        when error : others => stop_failed_fixture(error, error);
      end destroy_checked;

      procedure cleanup is
        count_before, count_after : Natural;
        state : Probe.Ownership_Snapshot;
      begin
        if disposal_in_progress then
          raise Program_Error with "GC batch fixture disposal outcome is unknown";
        end if;
        -- Never repair an unknown transfer by releasing a borrowed observer
        -- into a possibly duplicated/stale queue. Check exact ownership first.
        -- identity values below are compared only, never dereferenced after a
        -- reclaim counter says that storage became terminal.
        if observer_owned and then reclaimed(1) /= 0 then
          raise Program_Error with "GC batch fixture reclaimed a live Scroll observer";
        end if;
        for index in 1 .. created loop
          if target(index) = null then
            if reclaimed(index) = 0 then
              state := Probe.ownership(identity(index));
              if state.reclaim_holds /= 1 or else not state.reclaim_queued or else
                 GC.pending_widget_gc_occurrences_for_test(session, identity(index)) /= 1
              then
                raise Program_Error with "GC batch fixture has unresolved live reclaim ownership";
              end if;
            elsif reclaimed(index) /= 1 or else
              GC.pending_widget_gc_occurrences_for_test(session, identity(index)) /= 0
            then
              raise Program_Error with "GC batch fixture retains or retried a consumed target";
            end if;
          end if;
        end loop;
        GC.set_gc_enqueue_failure_for_test(session, GC.No_GC_Enqueue_Failure);
        if fault_captured then
          -- Recovery requires the exact first observer retain still to exist.
          GC.recover_widget_gc_fault_for_test(session, receipt);
          fault_captured := False;
        end if;
        context.close_observers(result);
        if result /= Guiyom.Widget.Scroll.Completed then
          raise Program_Error with "GC batch fixture still owns a Scroll retain";
        end if;
        observer_owned := False;
        witness := [others => null];
        for index in target'Range loop
          destroy_checked(target(index));
          if target(index) /= null then
            raise Program_Error with "GC batch fixture still owns a Widget handle";
          end if;
        end loop;
        -- With every live retain settled, each successful/known-consumed
        -- drain must strictly reduce durable work. Do not retry a sticky or
        -- unknown error, nor blindly loop over an unchanged owner count.
        loop
          count_before := GC.pending_widget_gc_count(session);
          exit when count_before = 0;
          begin
            GC.process_widget_gc_for_test(session);
          exception
            when error : others =>
              if kind /= After_Reclaim_Commit or else reclaimed(1) /= 1 or else
                 Ada.Exceptions.Exception_Identity(error) /= Program_Error'Identity or else
                 Ada.Exceptions.Exception_Message(error) /= fault_message(kind)
              then
                raise;
              end if;
          end;
          count_after := GC.pending_widget_gc_count(session);
          if count_after >= count_before then
            raise Program_Error with "GC batch fixture drain made no ownership progress";
          end if;
        end loop;
        GC.capture_widget_gc_batch_for_test(session, batch);
        if batch.pending_count /= 0 or else batch.processing_count /= 0 or else
           batch.current_target /= null or else batch.faulted or else batch.drain_active
        then
          raise Program_Error with "GC batch fixture retains durable GC ownership";
        end if;
        if disposal /= null then
          if finalized(1) /= 1 or else reclaimed(1) /= 1 then
            raise Program_Error with "GC batch fixture retains uncommitted failure storage";
          end if;
          -- Validates the exact injected type, Retired boundary, zero holds,
          -- zero pins/publication refs/live refs, and a cleared queued flag.
          disposal_in_progress := True;
          Guiyom.Widget.Tester.dispose_reclaim_failure_for_test(disposal'Access);
          disposal_in_progress := False;
        end if;
        for index in 1 .. created loop
          if finalized(index) /= 1 or else reclaimed(index) /= 1 then
            raise Program_Error with "GC batch fixture did not settle each Widget exactly once";
          end if;
        end loop;
      end cleanup;

      procedure assert_live_owner (index : Positive; live_refs : Natural) is
        state : Probe.Ownership_Snapshot;
      begin
        if witness(index) = null or else reclaimed(index) /= 0 then
          raise Program_Error with "GC batch live ownership witness became terminal";
        end if;
        state := Probe.ownership(witness(index));
        Clair.Test.Assertions.assert_true
          (reporter, state.active_refs = live_refs and then state.reclaim_holds = 1 and then
           state.publication_refs = 0 and then state.lease_pins = 0 and then
           state.destroyed and then state.reclaim_requested and then
           state.reclaim_queued and then state.boundary_live and then
           finalized(index) = 1 and then reclaimed(index) = 0 and then
           GC.pending_widget_gc_occurrences_for_test(session, witness(index)) = 1,
           "Each untouched or requeued probe must have exactly one durable reclaim owner.");
      end assert_live_owner;

      procedure assert_sticky is
        before_batch, after_batch : GC.GC_Batch_Snapshot;
        type Ownership_Array is array (Positive range 1 .. 3) of Probe.Ownership_Snapshot;
        before : Ownership_Array;
        same_error : Boolean := False;
      begin
        GC.capture_widget_gc_batch_for_test(session, before_batch);
        for index in before'Range loop
          before(index) := Probe.ownership(witness(index));
        end loop;
        begin
          GC.process_widget_gc_for_test(session);
        exception
          when error : others =>
            same_error := Ada.Exceptions.Exception_Identity(error) =
              Ada.Exceptions.Exception_Identity(original) and then
              Ada.Exceptions.Exception_Message(error) = fault_message(kind) and then
              Ada.Exceptions.Exception_Information(error) =
                Ada.Exceptions.Exception_Information(original);
        end;
        GC.capture_widget_gc_batch_for_test(session, after_batch);
        Clair.Test.Assertions.assert_true
          (reporter, same_error and then before_batch = after_batch and then
           GC.pending_widget_gc_count(session) = 3 and then
           reclaimed(1) = 0 and then reclaimed(2) = 0 and then reclaimed(3) = 0,
           "An unconsumed GC fault must re-raise the original occurrence without retrying any batch item.");
        for index in before'Range loop
          if reclaimed(index) /= 0 then
            raise Program_Error with "GC sticky-fault fixture unexpectedly reclaimed a target";
          end if;
          Clair.Test.Assertions.assert_true
            (reporter, before(index) = Probe.ownership(witness(index)) and then
             GC.pending_widget_gc_occurrences_for_test(session, witness(index)) = 1,
             "A blocked GC drain must leave each exact hold, queued flag, and owner unchanged.");
        end loop;
      end assert_sticky;
    begin
      for index in target'Range loop
        if index = 1 and then kind = After_Reclaim_Commit then
          target(index) := Guiyom.Widget.Tester.create_reclaim_failure_probe
            (finalized(index)'Access, reclaimed(index)'Access);
          disposal := target(index);
        else
          target(index) := Guiyom.Widget.Tester.create_reclaim_probe
            (finalized(index)'Access, reclaimed(index)'Access);
        end if;
        created := index;
        witness(index) := target(index);
        identity(index) := target(index);
        Guiyom.Session.Tester.prepare_diagnostics_for_test (session);
        Guiyom.Widget.Tester.set_gc_owner_address_for_test
          (target(index).all, session'Address);
        if index = 1 and then kind /= After_Reclaim_Commit then
          context.attach(target(index));
          observer_owned := True;
        end if;
        destroy_checked(target(index));
      end loop;
      GC.capture_widget_gc_batch_for_test(session, batch);
      Clair.Test.Assertions.assert_true
        (reporter, batch.pending_count = 3 and then batch.processing_count = 0 and then
         batch.current_target = null and then not batch.faulted and then
         not batch.drain_active and then GC.pending_widget_gc_count(session) = 3,
         "The ordered three-probe fixture must begin with exactly three pending holds.");
      for index in witness'Range loop
        assert_live_owner(index,
          (if index = 1 and then kind /= After_Reclaim_Commit then 1 else 0));
      end loop;
      case kind is
        when Before_Requeue_Transfer =>
          GC.set_gc_enqueue_failure_for_test(session, GC.Before_GC_Append);
        when After_Requeue_Transfer =>
          GC.set_gc_enqueue_failure_for_test(session, GC.After_GC_Transfer);
        when After_Reclaim_Commit => null;
      end case;
      begin
        GC.process_widget_gc_for_test(session);
      exception
        when error : others =>
          if Ada.Exceptions.Exception_Identity(error) /= Program_Error'Identity or else
             Ada.Exceptions.Exception_Message(error) /= fault_message(kind)
          then
            raise;
          end if;
          observed := True;
          Ada.Exceptions.Save_Occurrence(original, error);
      end;
      if observed and then kind = Before_Requeue_Transfer then
        -- Capture before any assertion can fail. This receipt is the only
        -- recovery authority available to cleanup.
        GC.capture_widget_gc_fault_for_test(session, witness(1), receipt);
        fault_captured := True;
      end if;
      if kind = After_Reclaim_Commit then
        -- Terminal boundary; only the exact disposal receipt may touch it.
        witness(1) := null;
      end if;
      GC.capture_widget_gc_batch_for_test(session, batch);
      Clair.Test.Assertions.assert_true
        (reporter, observed and then batch.processing_count = 2 and then
         not batch.drain_active and then finalized(1) = 1 and then
         finalized(2) = 1 and then finalized(3) = 1 and then
         reclaimed(2) = 0 and then reclaimed(3) = 0,
         "The first escaping error must preserve the untouched two-item processing suffix.");
      assert_live_owner(2, 0);
      assert_live_owner(3, 0);
      case kind is
        when Before_Requeue_Transfer =>
          Clair.Test.Assertions.assert_true
            (reporter, batch.pending_count = 0 and then batch.current_target = witness(1) and then
             not batch.current_consumed and then batch.faulted and then
             GC.pending_widget_gc_count(session) = 3 and then reclaimed(1) = 0,
             "A rejected requeue must preserve sticky current ownership plus both later holds.");
          assert_live_owner(1, 1);
          assert_sticky;
          assert_sticky;
          GC.recover_widget_gc_fault_for_test(session, receipt);
          fault_captured := False;
          GC.capture_widget_gc_batch_for_test(session, batch);
          Clair.Test.Assertions.assert_true
            (reporter, not batch.faulted and then batch.current_target = witness(1) and then
             batch.pending_count = 0 and then batch.processing_count = 2 and then
             GC.pending_widget_gc_count(session) = 3,
             "Exact test recovery must clear only the sticky fault and retain the same current hold.");
        when After_Requeue_Transfer =>
          Clair.Test.Assertions.assert_true
            (reporter, batch.pending_count = 1 and then batch.current_target = null and then
             not batch.faulted and then GC.pending_widget_gc_count(session) = 3 and then
             reclaimed(1) = 0,
             "An accepted requeue must own exactly one pending hold despite its post-transfer error.");
          assert_live_owner(1, 1);
        when After_Reclaim_Commit =>
          Clair.Test.Assertions.assert_true
            (reporter, batch.pending_count = 0 and then batch.current_target = null and then
             not batch.faulted and then GC.pending_widget_gc_count(session) = 2 and then
             reclaimed(1) = 1 and then
             GC.pending_widget_gc_occurrences_for_test(session, disposal) = 0,
             "A committed reclaim must consume current before the pre-free hook raises.");
      end case;
      -- Both later targets may now be physically freed. Drop borrowed pointers
      -- before resuming; all remaining observations use their aliased counters.
      witness(2) := null;
      witness(3) := null;
      GC.process_widget_gc_for_test(session);
      GC.capture_widget_gc_batch_for_test(session, batch);
      Clair.Test.Assertions.assert_true
        (reporter, reclaimed(2) = 1 and then reclaimed(3) = 1 and then
         batch.processing_count = 0 and then batch.current_target = null and then
         not batch.faulted and then not batch.drain_active,
         "A later explicit drain must reclaim both preserved tail entries exactly once.");
      if kind /= After_Reclaim_Commit then
        Clair.Test.Assertions.assert_true
          (reporter, batch.pending_count = 1 and then GC.pending_widget_gc_count(session) = 1,
           "Resuming a requeue fault must leave only the original still-retained first target.");
        assert_live_owner(1, 1);
        context.close_observers(result);
        Clair.Test.Assertions.assert_true
          (reporter, result = Guiyom.Widget.Scroll.Completed,
           "The first Scroll retain must settle while its one queue hold protects storage.");
        if result = Guiyom.Widget.Scroll.Completed then
          observer_owned := False;
        end if;
        assert_live_owner(1, 0);
        witness(1) := null;
        GC.process_widget_gc_for_test(session);
      else
        Clair.Test.Assertions.assert_true
          (reporter, batch.pending_count = 0 and then GC.pending_widget_gc_count(session) = 0 and then
           reclaimed(1) = 1 and then
           GC.pending_widget_gc_occurrences_for_test(session, disposal) = 0,
           "The consumed first target must never be retried when the untouched tail resumes.");
      end if;
      cleanup;
      GC.process_widget_gc_for_test(session);
      context.close_observers(result);
      Clair.Test.Assertions.assert_true
        (reporter, result = Guiyom.Widget.Scroll.Completed and then
         GC.pending_widget_gc_count(session) = 0 and then disposal = null and then
         finalized(1) = 1 and then finalized(2) = 1 and then finalized(3) = 1 and then
         reclaimed(1) = 1 and then reclaimed(2) = 1 and then reclaimed(3) = 1,
         "Repeated drain and close must not duplicate finalization, reclaim, transfer, or disposal.");
    exception
      when primary : others =>
        begin
          cleanup;
        exception
          when secondary : others =>
            -- Preserve both failures and terminate before borrowed counters or
            -- Session authority can leave scope with unresolved ownership.
            stop_failed_fixture(primary, secondary);
        end;
        raise;
    end exercise;

    procedure exercise_active_tail is
      session : aliased Guiyom.Session.Context;
      finalized, reclaimed : aliased Natural := 0;
      target, identity : Guiyom.Widget.Widget_Access := null;
      created : Boolean := False;
      callback_count : Natural := 0;
      callback_failed, nested_returned, nested_rejected : Boolean := False;
      observed_committed : Boolean := False;
      work_before, work_after : Natural := 0;

      procedure observe_reclaim_tail is
      begin
        -- Observation only: never assert or let an exception escape this hook.
        -- Ordinary physical free must run after the callback returns.
        callback_count := callback_count + 1;
        observed_committed := finalized = 1 and then reclaimed = 1;
        work_before := GC.pending_widget_gc_count(session);
        begin
          GC.process_widget_gc_for_test(session);
          nested_returned := True;
        exception
          when error : others =>
            nested_rejected := Ada.Exceptions.Exception_Identity(error) =
              Program_Error'Identity and then
              Ada.Exceptions.Exception_Message(error) =
                "Guiyom.Session: Widget GC drain is active";
        end;
        work_after := GC.pending_widget_gc_count(session);
      exception
        when others => callback_failed := True;
      end observe_reclaim_tail;

      procedure destroy_checked is
      begin
        Guiyom.Widget.destroy(target);
      exception
        when error : others => stop_failed_fixture(error, error);
      end destroy_checked;

      procedure process_checked is
      begin
        GC.process_widget_gc_for_test(session);
      exception
        when error : others => stop_failed_fixture(error, error);
      end process_checked;

      procedure cleanup is
        batch : GC.GC_Batch_Snapshot;
      begin
        if not created then
          return;
        end if;
        if target /= null then
          destroy_checked;
        end if;
        if target /= null then
          raise Program_Error with "GC active-tail fixture still owns a Widget handle";
        end if;
        if reclaimed = 0 then
          if finalized /= 1 or else GC.pending_widget_gc_count(session) /= 1 or else
             GC.pending_widget_gc_occurrences_for_test(session, identity) /= 1
          then
            raise Program_Error with "GC active-tail fixture lost its exact reclaim owner";
          end if;
          process_checked;
        end if;
        GC.capture_widget_gc_batch_for_test(session, batch);
        if finalized /= 1 or else reclaimed /= 1 or else
           GC.pending_widget_gc_count(session) /= 0 or else
           batch.pending_count /= 0 or else batch.processing_count /= 0 or else
           batch.current_target /= null or else batch.faulted or else batch.drain_active
        then
          raise Program_Error with "GC active-tail fixture retains unresolved ownership";
        end if;
        identity := null;
      end cleanup;
    begin
      target := Guiyom.Widget.Tester.create_reclaim_probe
        (finalized'Access, reclaimed'Access,
         reclaim_hook => observe_reclaim_tail'Unrestricted_Access);
      created := True;
      identity := target;
      Guiyom.Session.Tester.prepare_diagnostics_for_test (session);
      Guiyom.Widget.Tester.set_gc_owner_address_for_test(target.all, session'Address);
      destroy_checked;
      process_checked;
      -- The probe's normal free has returned. No assertion can strand its
      -- consumed storage or an active callback borrowing this Session.
      Clair.Test.Assertions.assert_true
        (reporter, callback_count = 1 and then not callback_failed and then
         observed_committed and then work_before = 1 and then work_after = work_before and then
         nested_rejected and then not nested_returned and then
         finalized = 1 and then reclaimed = 1 and then
         GC.pending_widget_gc_count(session) = 0,
         "A consumed current reclaim tail must remain outstanding and reject nested GC without changing work.");
      cleanup;
      process_checked;
      Clair.Test.Assertions.assert_true
        (reporter, callback_count = 1 and then finalized = 1 and then reclaimed = 1 and then
         GC.pending_widget_gc_count(session) = 0,
         "An additional explicit drain must not repeat the consumed-tail callback or reclaim.");
    exception
      when primary : others =>
        begin
          cleanup;
        exception
          when secondary : others => stop_failed_fixture(primary, secondary);
        end;
        raise;
    end exercise_active_tail;

    procedure exercise_initial_destroy_transfer is
      use type Interfaces.Unsigned_64;
      session : aliased Guiyom.Session.Context;
      context : Guiyom.Widget.Scroll.Context;
      finalized, reclaimed : aliased Natural := 0;
      target, witness : Guiyom.Widget.Widget_Access := null;
      created, observer_owned, observed : Boolean := False;
      before, after : Probe.Ownership_Snapshot;
      result : Guiyom.Widget.Scroll.Close_Result;

      procedure destroy_checked is
      begin
        Guiyom.Widget.destroy(target);
      exception
        when error : others => stop_failed_fixture(error, error);
      end destroy_checked;

      procedure process_checked is
      begin
        GC.process_widget_gc_for_test(session);
      exception
        when error : others => stop_failed_fixture(error, error);
      end process_checked;

      procedure require_exact_pending (live_refs : Natural) is
        state : Probe.Ownership_Snapshot;
      begin
        if witness = null or else reclaimed /= 0 then
          raise Program_Error with "GC initial-transfer fixture lost its live identity";
        end if;
        state := Probe.ownership(witness);
        if state.active_refs /= live_refs or else state.reclaim_holds /= 1 or else
           not state.reclaim_queued or else not state.destroyed or else
           not state.reclaim_requested or else not state.boundary_live or else
           state.publication_refs /= 0 or else state.lease_pins /= 0 or else
           GC.pending_widget_gc_count(session) /= 1 or else
           GC.pending_widget_gc_occurrences_for_test(session, witness) /= 1
        then
          raise Program_Error with "GC initial-transfer fixture has ambiguous queue ownership";
        end if;
      end require_exact_pending;

      procedure cleanup is
      begin
        if not created then
          return;
        end if;
        GC.set_gc_enqueue_failure_for_test(session, GC.No_GC_Enqueue_Failure);
        if target = null and then reclaimed = 0 then
          require_exact_pending((if observer_owned then 1 else 0));
        elsif observer_owned and then reclaimed /= 0 then
          raise Program_Error with "GC initial-transfer fixture reclaimed a live observer";
        end if;
        context.close_observers(result);
        if result /= Guiyom.Widget.Scroll.Completed then
          raise Program_Error with "GC initial-transfer fixture still owns its observer";
        end if;
        observer_owned := False;
        if target /= null then
          destroy_checked;
        end if;
        if target /= null then
          raise Program_Error with "GC initial-transfer fixture still owns a raw handle";
        end if;
        if reclaimed = 0 then
          require_exact_pending(0);
          witness := null;
          process_checked;
        end if;
        if finalized /= 1 or else reclaimed /= 1 or else
           GC.pending_widget_gc_count(session) /= 0
        then
          raise Program_Error with "GC initial-transfer fixture has unresolved reclaim work";
        end if;
        witness := null;
      end cleanup;
    begin
      target := Guiyom.Widget.Tester.create_reclaim_probe
        (finalized'Access, reclaimed'Access);
      created := True;
      witness := target;
      context.attach(target);
      observer_owned := True;
      Guiyom.Session.Tester.prepare_diagnostics_for_test (session);
      Guiyom.Widget.Tester.set_gc_owner_address_for_test(target.all, session'Address);
      before := Probe.ownership(witness);
      GC.set_gc_enqueue_failure_for_test(session, GC.After_GC_Transfer);
      begin
        Guiyom.Widget.destroy(target);
      exception
        when error : others =>
          -- No exceptional in-out copy-back is trusted. The independent
          -- Scroll retain protects witness; drop the raw value after the
          -- exact expected exception is identified, before any further work.
          if Ada.Exceptions.Exception_Identity(error) /= Program_Error'Identity or else
             Ada.Exceptions.Exception_Message(error) /=
               "Guiyom.Session: injected post-transfer reclaim failure"
          then
            stop_failed_fixture(error, error);
          end if;
          observed := True;
      end;
      target := null;
      if reclaimed /= 0 then
        raise Program_Error with "GC initial transfer reclaimed before observer settlement";
      end if;
      after := Probe.ownership(witness);
      Clair.Test.Assertions.assert_true
        (reporter, observed and then finalized = 1 and then reclaimed = 0 and then
         after.generation = before.generation and then after.active_refs = 1 and then
         after.reclaim_holds = 1 and then after.reclaim_queued and then
         after.destroyed and then after.reclaim_requested and then after.boundary_live and then
         after.publication_refs = 0 and then after.lease_pins = 0 and then
         GC.pending_widget_gc_count(session) = 1 and then
         GC.pending_widget_gc_occurrences_for_test(session, witness) = 1,
         "Initial destroy must preserve one accepted queue hold despite its post-transfer exception.");
      -- Guard the next mutation even when the reporter records rather than
      -- raises an assertion failure. Never release into an ambiguous queue.
      require_exact_pending(1);
      context.close_observers(result);
      if result /= Guiyom.Widget.Scroll.Completed then
        raise Program_Error with "GC initial-transfer observer close remains pending";
      end if;
      observer_owned := False;
      require_exact_pending(0);
      witness := null;
      process_checked;
      Clair.Test.Assertions.assert_true
        (reporter, finalized = 1 and then reclaimed = 1 and then
         GC.pending_widget_gc_count(session) = 0,
         "The accepted initial-destroy hold must reclaim exactly once after its observer closes.");
      cleanup;
      process_checked;
      Clair.Test.Assertions.assert_true
        (reporter, finalized = 1 and then reclaimed = 1 and then
         GC.pending_widget_gc_count(session) = 0,
         "A second drain must not retry the discarded raw destroy value or duplicate reclaim.");
    exception
      when primary : others =>
        begin
          cleanup;
        exception
          when secondary : others => stop_failed_fixture(primary, secondary);
        end;
        raise;
    end exercise_initial_destroy_transfer;

  begin
    for kind in Batch_Fault_Kind loop
      exercise(kind);
    end loop;
    exercise_active_tail;
    exercise_initial_destroy_transfer;
  end test_widget_gc_batch_fault_containment;

  procedure test_paired_scroll_revision_and_guard
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Paired renames Guiyom.Widget.Scroll.Prepared;
    use type Paired.Pair_Observation;
    use type Paired.Observation;
    use type Interfaces.Unsigned_64;
    horizontal, vertical : Guiyom.Widget.Scroll.Context;
    base, current : Paired.Pair_Observation;
    rejected : Boolean;

    function observe return Paired.Pair_Observation is
      guard : Paired.Pair_Guard;
      result : Paired.Pair_Observation;
    begin
      Paired.acquire_pair (horizontal, vertical, guard);
      result := Paired.observe_pair(guard);
      Paired.release_pair(guard);
      return result;
    end observe;

    procedure fail_with_live_guard is
      guard : Paired.Pair_Guard;
    begin
      Paired.acquire_pair(horizontal, vertical, guard);
      raise Constraint_Error with "intentional paired guard unwind";
    end fail_with_live_guard;
  begin
    horizontal.set_geometry(20, 100);
    vertical.set_geometry(10, 100);
    base := observe;
    horizontal.set_offset(0);
    vertical.move_distance(0);
    vertical.move_lines(0);
    vertical.set_line_step(Guiyom.DEFAULT_SCROLL_STEP);
    horizontal.set_geometry(20, 100);
    Clair.Test.Assertions.assert_true
      (reporter, observe = base,
       "Exact equal values and zero movement preserve both Scroll revisions");

    horizontal.set_offset(8);
    horizontal.set_offset(0);
    current := observe;
    Clair.Test.Assertions.assert_true
      (reporter,
       current.horizontal.value = base.horizontal.value and then
       current.horizontal.revision = base.horizontal.revision + 2 and then
       current.vertical = base.vertical,
       "Offset A-B-A preserves value but advances only mutated axis twice");

    vertical.set_line_step(17);
    vertical.set_line_step(Guiyom.DEFAULT_SCROLL_STEP);
    current := observe;
    Clair.Test.Assertions.assert_true
      (reporter, current.vertical.value = base.vertical.value and then
       current.vertical.revision = base.vertical.revision + 2,
       "Line-step A-B-A is visible even without notification");

    vertical.set_offset(70);
    vertical.set_geometry(90, 100);
    current := observe;
    Clair.Test.Assertions.assert_true
      (reporter, current.vertical.value.offset = 10 and then
       current.vertical.value.viewport_extent = 90 and then
       current.vertical.revision = base.vertical.revision + 4,
       "Viewport resize and offset clamping advance one revision per commit");

    declare
      guard : Paired.Pair_Guard;
      expected : Paired.Pair_Observation;
    begin
      Paired.acquire_pair(horizontal, vertical, guard);
      expected := Paired.observe_pair(guard);
      Clair.Test.Assertions.assert_true
        (reporter, Paired.matches(guard, expected) and then
         not Paired.matches(guard, base),
         "Two-axis guard validates both immutable state and revision");
      rejected := False;
      begin
        Paired.acquire_pair(horizontal, vertical, guard);
      exception
        when Program_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then Paired.matches(guard, expected),
         "Active pair cannot be reacquired or silently overwritten");
      Paired.release_pair(guard);
      rejected := False;
      begin
        Paired.release_pair(guard);
      exception
        when Program_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected, "Duplicate pair guard release is diagnosed");
    end;

    declare
      guard : Paired.Pair_Guard;
      before, after : Paired.Pair_Observation;
    begin
      Paired.acquire_pair(horizontal, vertical, guard);
      before := Paired.observe_pair(guard);
      rejected := False;
      begin
        Paired.set_geometry_pair(guard, 30, 100, -1, 100);
      exception
        when Constraint_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then Paired.matches(guard, before),
         "Invalid second-axis geometry cannot partially commit the first");
      Paired.set_geometry_pair(guard, 30, 100, 50, 100);
      after := Paired.observe_pair(guard);
      Clair.Test.Assertions.assert_true
        (reporter,
         after.horizontal.value.viewport_extent = 30 and then
         after.vertical.value.viewport_extent = 50 and then
         after.horizontal.revision = before.horizontal.revision + 1 and then
         after.vertical.revision = before.vertical.revision + 1,
         "One callback-free guarded operation commits both Scroll axes");
      Paired.set_geometry_pair(guard, 30, 100, 50, 100);
      Clair.Test.Assertions.assert_true
        (reporter, Paired.matches(guard, after),
         "Equal guarded geometry is a strict two-axis no-op");
      Paired.release_pair(guard);
    end;
    current := observe;

    -- Synthetic near-exhaustion must reject a two-axis transaction before
    -- publishing even the still-writable first axis.
    Guiyom.Widget.Scroll.Tester.set_change_revision_for_test
      (vertical, Interfaces.Unsigned_64'Last);
    declare
      guard : Paired.Pair_Guard;
      before : Paired.Pair_Observation;
    begin
      Paired.acquire_pair(horizontal, vertical, guard);
      before := Paired.observe_pair(guard);
      rejected := False;
      begin
        Paired.set_geometry_pair(guard, 31, 100, 51, 100);
      exception
        when Program_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then Paired.matches(guard, before),
         "Saturated vertical revision aborts both viewport axes atomically");
      Paired.release_pair(guard);
    end;
    Guiyom.Widget.Scroll.Tester.set_change_revision_for_test
      (vertical, current.vertical.revision);
    Clair.Test.Assertions.assert_true
      (reporter, observe = current,
       "Failed paired-geometry transaction preserves both axis states");

    declare
      guard : Paired.Pair_Guard;
    begin
      rejected := False;
      begin
        Paired.acquire_pair(horizontal, horizontal, guard);
      exception
        when Program_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected, "Pair guard rejects the same exact Context twice");
    end;

    rejected := False;
    begin
      fail_with_live_guard;
    exception
      when Constraint_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected and then observe = current,
       "Exception unwinding releases both guard mutexes without state changes");

    declare
      use Ada.Synchronous_Task_Control;
      started, finished : Suspension_Object;
      task Writer is
        entry Start;
      end Writer;
      task body Writer is
      begin
        accept Start;
        Set_True(started);
        vertical.set_offset(12);
        Set_True(finished);
      end Writer;
      guard : Paired.Pair_Guard;
      before : Paired.Pair_Observation;
    begin
      Paired.acquire_pair(horizontal, vertical, guard);
      before := Paired.observe_pair(guard);
      Writer.Start;
      Suspend_Until_True(started);
      -- The competing writer has entered its task, but its state mutation
      -- must be excluded until the exact pair guard is released.
      delay 0.02;
      Clair.Test.Assertions.assert_true
        (reporter, not Current_State(finished) and then
         Paired.matches(guard, before),
         "Guarded two-axis observation excludes a competing offset writer");
      Paired.release_pair(guard);
      for attempt in 1 .. 200 loop
        exit when Current_State(finished);
        delay 0.005;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, Current_State(finished),
         "Writer completes after guarded commit window closes");
    end;
    Clair.Test.Assertions.assert_true
      (reporter, observe.vertical.value.offset = 12 and then
       observe.vertical.revision = current.vertical.revision + 1,
       "Queued writer advances exact Scroll revision after guard release");
  end test_paired_scroll_revision_and_guard;

  -- The real Demo has seven Viewport owners. Their 14 independent axis
  -- states must be fenced by one Window-owned commit opportunity; a
  -- succession of unrelated Pair_Guards is not an atomic alternative.
  procedure test_bounded_multi_scroll_guard
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Paired renames Guiyom.Widget.Scroll.Prepared;
    use type Paired.Pair_Observations;
    use type Interfaces.Unsigned_64;
    type Contexts is array (Positive range <>) of
      aliased Guiyom.Widget.Scroll.Context;
    axes : Contexts(1 .. 16);
    pairs, duplicate : Paired.Context_Pairs(1 .. 7);
    over_budget : Paired.Context_Pairs(1 .. 8);
    base, changed, before_failure : Paired.Pair_Observations(1 .. 7);
    geometry, invalid : Paired.Pair_Geometries(1 .. 7);
    rejected : Boolean := False;

    procedure capture (values : out Paired.Pair_Observations) is
      guard : Paired.Multi_Guard;
    begin
      Paired.acquire_pairs(pairs, guard);
      for i in values'Range loop
        values(i) := Paired.observe_pair(guard, i);
      end loop;
      Paired.release_pairs(guard);
    end capture;

    procedure unwind is
      guard : Paired.Multi_Guard;
    begin
      Paired.acquire_pairs(pairs, guard);
      raise Constraint_Error with "intentional multi-guard unwind";
    end unwind;
  begin
    for i in axes'Range loop
      axes(i).set_geometry(20, 120);
    end loop;
    -- Reverse the caller's pair order. The lock order must still be the
    -- stable global state-address order, including reversed pair axes.
    for i in pairs'Range loop
      declare
        n : constant Positive := 8 - i;
      begin
        pairs(i) :=
          (horizontal => axes(2 * n)'Unchecked_Access,
           vertical => axes(2 * n - 1)'Unchecked_Access);
      end;
      geometry(i) :=
        (h_viewport => Guiyom.Coord(21 + i),
         h_content => Guiyom.Coord(120 + i),
         v_viewport => Guiyom.Coord(24 + i),
         v_content => Guiyom.Coord(130 + i));
    end loop;
    capture(base);
    declare
      guard : Paired.Multi_Guard;
    begin
      Paired.acquire_pairs(pairs, guard);
      Clair.Test.Assertions.assert_true
        (reporter, Paired.matches(guard, base) and then
         Paired.geometries_admissible(guard, geometry),
         "Seven Viewports are observed together under one 14-axis guard");
      rejected := False;
      begin
        Paired.acquire_pairs(pairs, guard);
      exception
        when Program_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then Paired.matches(guard, base),
         "Active multi guard cannot be reacquired or overwritten");
      Paired.set_geometries(guard, geometry);
      for i in changed'Range loop
        changed(i) := Paired.observe_pair(guard, i);
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, (for all i in changed'Range =>
            changed(i).horizontal.value.viewport_extent =
              Guiyom.Extent(geometry(i).h_viewport) and then
            changed(i).vertical.value.viewport_extent =
              Guiyom.Extent(geometry(i).v_viewport) and then
            changed(i).horizontal.revision = base(i).horizontal.revision + 1
            and then changed(i).vertical.revision =
              base(i).vertical.revision + 1),
         "All seven axis pairs publish their geometry once with exact revisions");
      Paired.set_geometries(guard, geometry);
      Clair.Test.Assertions.assert_true
        (reporter, Paired.matches(guard, changed),
         "Whole multi-Viewport unchanged geometry is a strict no-op");
      Paired.release_pairs(guard);
      rejected := False;
      begin
        Paired.release_pairs(guard);
      exception
        when Program_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected, "Duplicate multi guard release is an error");
    end;
    capture(before_failure);
    invalid := geometry;
    invalid(1).h_viewport := invalid(1).h_viewport + 1;
    invalid(7).v_viewport := -1;
    declare
      guard : Paired.Multi_Guard;
    begin
      Paired.acquire_pairs(pairs, guard);
      rejected := False;
      begin
        Paired.set_geometries(guard, invalid);
      exception
        when Constraint_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then not
         Paired.geometries_admissible(guard, invalid) and then
         Paired.matches(guard, before_failure),
         "Last-pair invalid geometry prevents all earlier pair writes");
      Paired.release_pairs(guard);
    end;

    -- Saturation of the very last axis must likewise abort all pairs
    -- before even the first Viewport receives new geometry.
    Guiyom.Widget.Scroll.Tester.set_change_revision_for_test
      (pairs(7).vertical.all, Interfaces.Unsigned_64'Last);
    invalid := geometry;
    invalid(1).h_viewport := invalid(1).h_viewport + 1;
    invalid(7).v_viewport := invalid(7).v_viewport + 1;
    declare
      guard : Paired.Multi_Guard;
      saturated : Paired.Pair_Observations(1 .. 7);
    begin
      Paired.acquire_pairs(pairs, guard);
      for i in saturated'Range loop
        saturated(i) := Paired.observe_pair(guard, i);
      end loop;
      rejected := False;
      begin
        Paired.set_geometries(guard, invalid);
      exception
        when Program_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then not
         Paired.geometries_admissible(guard, invalid) and then
         Paired.matches(guard, saturated),
         "Last exhausted axis rejects the entire seven-Viewport transaction");
      Paired.release_pairs(guard);
    end;
    Guiyom.Widget.Scroll.Tester.set_change_revision_for_test
      (pairs(7).vertical.all, changed(7).vertical.revision);
    capture(before_failure);
    Clair.Test.Assertions.assert_true
      (reporter, before_failure = changed,
       "Revision saturation failure preserves all fourteen prior axis states");

    pairs(5).horizontal.set_offset(3);
    pairs(5).horizontal.set_offset(0);
    declare
      guard : Paired.Multi_Guard;
    begin
      Paired.acquire_pairs(pairs, guard);
      Clair.Test.Assertions.assert_true
        (reporter, not Paired.matches(guard, changed) and then
         Paired.observe_pair(guard, 5).horizontal.value =
           changed(5).horizontal.value and then
         Paired.observe_pair(guard, 5).horizontal.revision =
           changed(5).horizontal.revision + 2,
         "One inner Scroll offset A-B-A invalidates the entire batch");
      Paired.release_pairs(guard);
    end;

    -- No axis mutex may be touched on invalid, aliased, over-budget or
    -- empty batches. Immediately acquiring the valid batch proves that
    -- these failures did not leak a partial lock prefix.
    duplicate := pairs;
    duplicate(7).vertical := pairs(1).horizontal;
    over_budget(1 .. 7) := pairs;
    over_budget(8) :=
      (horizontal => axes(15)'Unchecked_Access,
       vertical => axes(16)'Unchecked_Access);
    declare
      guard : Paired.Multi_Guard;
    begin
      rejected := False;
      begin
        Paired.acquire_pairs(duplicate, guard);
      exception
        when Program_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected, "Cross-pair duplicate axis is rejected pre-lock");
      rejected := False;
      begin
        Paired.acquire_pairs(over_budget, guard);
      exception
        when Constraint_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected, "Eight Viewports exceed the explicit seven-pair budget");
      rejected := False;
      begin
        Paired.acquire_pairs(Paired.Context_Pairs'(1 .. 0 => <>), guard);
      exception
        when Constraint_Error => rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected, "Empty multi guard cannot claim an active commit");
      Paired.acquire_pairs(pairs, guard);
      Paired.release_pairs(guard);
    end;

    rejected := False;
    begin
      unwind;
    exception
      when Constraint_Error => rejected := True;
    end;
    capture(before_failure);
    Clair.Test.Assertions.assert_true
      (reporter, rejected and then
       before_failure(5).horizontal.revision =
         changed(5).horizontal.revision + 2,
       "Unwinding a held 14-axis guard releases all exact mutexes");
    declare
      use Ada.Synchronous_Task_Control;
      started, finished : Suspension_Object;
      task Writer is
        entry Start;
      end Writer;
      task body Writer is
      begin
        accept Start;
        Set_True(started);
        pairs(1).vertical.set_offset(6);
        Set_True(finished);
      end Writer;
      guard : Paired.Multi_Guard;
    begin
      Paired.acquire_pairs(pairs, guard);
      Writer.Start;
      Suspend_Until_True(started);
      delay 0.02;
      Clair.Test.Assertions.assert_true
        (reporter, not Current_State(finished),
         "One held seven-pair guard excludes concurrent offset mutation");
      Paired.release_pairs(guard);
      for attempt in 1 .. 200 loop
        exit when Current_State(finished);
        delay 0.005;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, Current_State(finished),
         "Scroll writer completes immediately after multi guard release");
    end;
  end test_bounded_multi_scroll_guard;

  procedure test_normalized_scroll_axis_updates
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Prepared renames Guiyom.Widget.Scroll.Prepared;
    use type Prepared.Observation;
    use type Interfaces.Unsigned_64;
    type Context_Storage is array (Positive range <>) of aliased Guiyom.Widget.Scroll.Context;
    procedure exercise (length : Positive) is
      storage : Context_Storage(1 .. length);
      axes : Prepared.Contexts(7 .. 6 + length);
      before, after : Prepared.Observations(11 .. 10 + length);
      values, invalid : Prepared.Axis_Updates(21 .. 20 + length);
      changes : Prepared.Axis_Changes(31 .. 30 + length);
      guard : Prepared.Multi_Guard;
      rejected, quiet : Boolean;
      saved_last_revision : Interfaces.Unsigned_64;
      procedure capture (result : out Prepared.Observations) is
      begin
        for i in 1 .. length loop
          result(result'First + (i - 1)) := Prepared.observe_axis(guard, i);
        end loop;
      end capture;
      procedure unwind_all is
        local : Prepared.Multi_Guard;
      begin
        Prepared.acquire_axes(axes, local);
        raise Constraint_Error with "intentional full mixed-axis unwind";
      end unwind_all;
      procedure current_values is
      begin
        for i in 1 .. length loop
          declare
            state : constant Guiyom.Widget.Scroll.Snapshot := Prepared.observe_axis(guard, i).value;
          begin
            values(values'First + (i - 1)) :=
              (viewport => Guiyom.Coord(state.viewport_extent),
               content => Guiyom.Coord(state.content_extent), offset => Guiyom.Coord(state.offset),
               line_step => Guiyom.Coord(state.line_step));
          end;
        end loop;
      end current_values;
    begin
      for i in storage'Range loop
        storage(i).set_geometry(20, 120); storage(i).set_offset(5);
        axes(axes'First + (i - 1)) := storage(length - i + 1)'Unchecked_Access;
        values(values'First + (i - 1)) :=
          (viewport => Guiyom.Coord(30 + i), content => Guiyom.Coord(200 + i),
           offset => (if i = 1 then -17 else Guiyom.Coord'Last), line_step => Guiyom.Coord(7 + i));
      end loop;
      Prepared.acquire_axes(axes, guard); capture(before);
      Clair.Test.Assertions.assert_true(reporter,
        Prepared.matches_axes(guard, before) and then Prepared.updates_admissible(guard, values),
        "One, mixed-three and fifteen real axes preserve logical input order with non-one array bounds");
      Prepared.set_updates(guard, values, changes); capture(after);
      for i in 1 .. length loop
        declare
          state : constant Prepared.Observation := after(after'First + (i - 1));
        begin
          Clair.Test.Assertions.assert_true(reporter,
            state.value.viewport_extent = Guiyom.Extent(30 + i) and then
            state.value.content_extent = Guiyom.Extent(200 + i) and then
            state.value.line_step = Guiyom.Extent(7 + i) and then
            state.value.offset = (if i = 1 then 0 else 170) and then
            state.revision = before(before'First + (i - 1)).revision + 1 and then
            changes(changes'First + (i - 1)),
            "Geometry, offset and line step commit as one normalized Snapshot/revision per logical axis");
        end;
      end loop;
      Prepared.set_updates(guard, values, changes);
      Clair.Test.Assertions.assert_true(reporter,
        Prepared.matches_axes(guard, after) and then (for all changed of changes => not changed),
        "Repeated normalized updates are no-ops even when raw offsets exceed the valid range");
      current_values;
      for bad_field in 1 .. 4 loop
        invalid := values;
        invalid(invalid'First).line_step := invalid(invalid'First).line_step + 1;
        case bad_field is
          when 1 => invalid(invalid'Last).viewport := -1;
          when 2 => invalid(invalid'Last).content := -1;
          when 3 => invalid(invalid'Last).line_step := 0;
          when 4 => invalid(invalid'Last).line_step := -1;
        end case;
        rejected := False;
        begin Prepared.set_updates(guard, invalid, changes);
        exception when Constraint_Error => rejected := True; end;
        Clair.Test.Assertions.assert_true(reporter, rejected and then
          not Prepared.updates_admissible(guard, invalid) and then Prepared.matches_axes(guard, after),
          "Invalid last geometry or nonpositive line step rejects the entire batch before earlier writes");
      end loop;
      capture(before); quiet := True;
      for cycle in 1 .. 1_000 loop
        values(values'First).line_step := values(values'First).line_step + 1;
        Prepared.set_updates(guard, values, changes);
        quiet := quiet and then (for all changed of changes => not changed);
        values(values'First).line_step := values(values'First).line_step - 1;
        Prepared.set_updates(guard, values, changes);
        quiet := quiet and then (for all changed of changes => not changed);
      end loop;
      capture(after);
      Clair.Test.Assertions.assert_true(reporter, quiet and then not Prepared.matches_axes(guard, before) and then
        after(after'First).value = before(before'First).value and then
        after(after'First).revision = before(before'First).revision + 2_000 and then
        (for all i in 2 .. length => after(after'First + (i - 1)) = before(before'First + (i - 1))),
        "One thousand mixed-axis line-step A-B-A cycles preserve values but expose exactly two thousand revisions");
      saved_last_revision := after(after'Last).revision;
      Prepared.release_axes(guard);
      Guiyom.Widget.Scroll.Tester.set_change_revision_for_test
        (axes(axes'Last).all, Interfaces.Unsigned_64'Last);
      Prepared.acquire_axes(axes, guard); capture(before); current_values;
      invalid := values;
      invalid(invalid'First).line_step := invalid(invalid'First).line_step + 1;
      invalid(invalid'Last).viewport := invalid(invalid'Last).viewport + 1;
      rejected := False;
      begin Prepared.set_updates(guard, invalid, changes);
      exception when Program_Error => rejected := True; end;
      Clair.Test.Assertions.assert_true(reporter, rejected and then
        not Prepared.updates_admissible(guard, invalid) and then Prepared.matches_axes(guard, before),
        "A saturated final axis prevents every preceding writable axis mutation");
      -- Raw negative/oversized offsets normalize to the existing zero/max.
      values(values'Last).offset := (if length = 1 then -1 else Guiyom.Coord'Last);
      Clair.Test.Assertions.assert_true(reporter, Prepared.updates_admissible(guard, values),
        "A saturated normalized no-op is still admissible");
      Prepared.set_updates(guard, values, changes);
      Clair.Test.Assertions.assert_true(reporter, Prepared.matches_axes(guard, before) and then
        (for all changed of changes => not changed), "Saturated no-op preserves all values, revisions and offset flags");
      if length > 1 then
        values(values'First).line_step := values(values'First).line_step + 1;
        Prepared.set_updates(guard, values, changes); capture(after);
        Clair.Test.Assertions.assert_true(reporter,
          after(after'First).revision = before(before'First).revision + 1 and then
          after(after'First).value.line_step = before(before'First).value.line_step + 1 and then
          after(after'Last) = before(before'Last) and then
          (for all changed of changes => not changed),
          "A line-step-only first-axis commit coexists with a saturated unchanged final axis without offset notifications");
      end if;
      Prepared.release_axes(guard);
      Guiyom.Widget.Scroll.Tester.set_change_revision_for_test(axes(axes'Last).all, saved_last_revision);
      if length = Prepared.MAX_GUARDED_AXES then
        Prepared.acquire_axes(axes, guard); capture(before); Prepared.release_axes(guard);
        rejected := False;
        begin unwind_all; exception when Constraint_Error => rejected := True; end;
        Prepared.acquire_axes(axes, guard);
        Clair.Test.Assertions.assert_true(reporter, rejected and then Prepared.matches_axes(guard, before),
          "Exception finalization releases all fifteen logical axes without changing any Snapshot or revision");
        Prepared.release_axes(guard);
      end if;
      for i in 1 .. length loop
        Clair.Test.Assertions.assert_true(reporter,
          storage(length - i + 1).get_snapshot = after(after'First + (i - 1)).value,
          "Physical Context storage receives the caller's logical update order, not sorted lock order");
      end loop;
    end exercise;
  begin
    exercise(1); exercise(3); exercise(Prepared.MAX_GUARDED_AXES);
    declare
      axis : aliased Guiyom.Widget.Scroll.Context;
      axes : constant Prepared.Contexts(Positive'Last .. Positive'Last) := [others => axis'Unchecked_Access];
      states : Prepared.Observations(Positive'Last .. Positive'Last);
      values : constant Prepared.Axis_Updates(Positive'Last .. Positive'Last) :=
        [others => (viewport => 10, content => 100, offset => 12, line_step => 9)];
      changes : Prepared.Axis_Changes(Positive'Last .. Positive'Last);
      guard : Prepared.Multi_Guard;
    begin
      Prepared.acquire_axes(axes, guard); states(states'First) := Prepared.observe_axis(guard, 1);
      Clair.Test.Assertions.assert_true(reporter, Prepared.matches_axes(guard, states) and then
        Prepared.updates_admissible(guard, values),
        "Valid singleton arrays at Positive Last do not overflow logical-index translation");
      Prepared.set_updates(guard, values, changes);
      Clair.Test.Assertions.assert_true(reporter, changes(changes'First) and then
        Prepared.observe_axis(guard, 1).value.offset = 12 and then
        Prepared.observe_axis(guard, 1).revision = states(states'First).revision + 1,
        "Extreme-bound input and output arrays preserve exact singleton publication");
      Prepared.release_axes(guard);
    end;
    declare
      axis : aliased Guiyom.Widget.Scroll.Context;
      axes : constant Prepared.Contexts(1 .. 1) := [others => axis'Unchecked_Access];
      values : Prepared.Axis_Updates(1 .. 1) :=
        [others => (viewport => 30, content => 100, offset => 20, line_step => 7)];
      flags : Prepared.Axis_Changes(1 .. 1);
      states : Prepared.Observations(1 .. 1);
      guard : Prepared.Multi_Guard;
      original_revision : Interfaces.Unsigned_64;
      rejected : Boolean := False;
    begin
      axis.set_geometry(20, 120); axis.set_offset(5);
      Prepared.acquire_axes(axes, guard);
      original_revision := Prepared.observe_axis(guard, 1).revision;
      Prepared.release_axes(guard);
      Guiyom.Widget.Scroll.Tester.set_change_revision_for_test(axis, Interfaces.Unsigned_64'Last - 1);
      Prepared.acquire_axes(axes, guard); Prepared.set_updates(guard, values, flags);
      states(1) := Prepared.observe_axis(guard, 1);
      Clair.Test.Assertions.assert_true(reporter, flags(1) and then
        states(1).revision = Interfaces.Unsigned_64'Last and then
        states(1).value = Guiyom.Widget.Scroll.Snapshot'(offset => 20, viewport_extent => 30,
          content_extent => 100, line_step => 7),
        "One combined four-field Snapshot consumes exactly the final available revision");
      Prepared.set_updates(guard, values, flags);
      Clair.Test.Assertions.assert_true(reporter, not flags(1) and then Prepared.matches_axes(guard, states),
        "The newly saturated exact Snapshot still permits normalized no-op reuse");
      values(1).line_step := 8;
      begin Prepared.set_updates(guard, values, flags);
      exception when Program_Error => rejected := True; end;
      Clair.Test.Assertions.assert_true(reporter, rejected and then
        not Prepared.updates_admissible(guard, values) and then Prepared.matches_axes(guard, states),
        "No effective write crosses the final normalized Snapshot revision");
      Prepared.release_axes(guard);
      Guiyom.Widget.Scroll.Tester.set_change_revision_for_test(axis, original_revision);
    end;
    declare
      horizontal, vertical : aliased Guiyom.Widget.Scroll.Context;
      pairs : constant Prepared.Context_Pairs(Positive'Last .. Positive'Last) :=
        [others => (horizontal => horizontal'Unchecked_Access, vertical => vertical'Unchecked_Access)];
      states : Prepared.Pair_Observations(Positive'Last .. Positive'Last);
      geometry : constant Prepared.Pair_Geometries(Positive'Last .. Positive'Last) :=
        [others => (h_viewport => 12, h_content => 90, v_viewport => 14, v_content => 100)];
      guard : Prepared.Multi_Guard;
    begin
      Prepared.acquire_pairs(pairs, guard); states(states'First) := Prepared.observe_pair(guard, 1);
      Clair.Test.Assertions.assert_true(reporter, Prepared.matches(guard, states) and then
        Prepared.geometries_admissible(guard, geometry),
        "Retained pair wrappers also accept valid singleton arrays at Positive Last");
      Prepared.set_geometries(guard, geometry);
      Clair.Test.Assertions.assert_true(reporter,
        Prepared.observe_pair(guard, 1).horizontal.value.viewport_extent = 12 and then
        Prepared.observe_pair(guard, 1).vertical.value.viewport_extent = 14,
        "Extreme-bound pair geometry retains the existing two-axis mapping");
      Prepared.release_pairs(guard);
    end;
  end test_normalized_scroll_axis_updates;

  procedure test_scroll_axis_guard_lifetime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Prepared renames Guiyom.Widget.Scroll.Prepared;
    type Context_Storage is array (Positive range <>) of aliased Guiyom.Widget.Scroll.Context;
    storage : Context_Storage(1 .. 16);
    all_before : Prepared.Observations(storage'Range);
    axes : Prepared.Contexts(4 .. 6);
    guard : Prepared.Multi_Guard;
    before : Prepared.Observations(1 .. 3);
    rejected : Boolean;
    procedure capture is
    begin
      for i in before'Range loop before(i) := Prepared.observe_axis(guard, i); end loop;
    end capture;
    procedure unwind is
      local : Prepared.Multi_Guard;
    begin
      Prepared.acquire_axes(axes, local);
      raise Constraint_Error with "intentional mixed-axis unwind";
    end unwind;
    procedure notification_boundary is
      context : aliased Guiyom.Widget.Scroll.Context;
      lease : Guiyom.Widget.Scroll.Context_Lease;
      layout_count, paint_count : aliased Natural := 0;
      widget : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Tester.create_root_endpoint_probe
          (layout_invalidation_counter => layout_count'Access,
           paint_invalidation_counter => paint_count'Access);
      root_token : Guiyom.Widget.Lock_Token;
      local : Prepared.Multi_Guard;
      one : constant Prepared.Contexts(9 .. 9) := [others => context'Unchecked_Access];
      value : Prepared.Axis_Updates(17 .. 17) :=
        [others => (viewport => 20, content => 100, offset => 30, line_step => 11)];
      changed : Prepared.Axis_Changes(25 .. 25);
    begin
      context.attach(widget); context.acquire(lease);
      widget.acquire(root_token); Prepared.acquire_axes(one, local);
      Prepared.set_updates(local, value, changed);
      Clair.Test.Assertions.assert_true(reporter, changed(changed'First) and then
        layout_count = 0 and then paint_count = 0,
        "Normalized offset commit emits no implicit notification while the real root and axis are held");
      Prepared.release_axes(local); Guiyom.Widget.release(root_token);
      Prepared.notify(lease);
      Clair.Test.Assertions.assert_true(reporter, layout_count = 1 and then paint_count = 1,
        "Explicit notification after both guards release reaches the retained observer exactly once");
      widget.acquire(root_token); Prepared.acquire_axes(one, local);
      value(value'First).line_step := 12;
      Prepared.set_updates(local, value, changed);
      Clair.Test.Assertions.assert_true(reporter, not changed(changed'First) and then
        layout_count = 1 and then paint_count = 1,
        "Line-step-only effective change has no offset flag or implicit observer callback");
      Prepared.release_axes(local); Guiyom.Widget.release(root_token);
      context.detach(widget); Guiyom.Widget.Scroll.release(lease);
      Clair.Test.Assertions.assert_true(reporter,
        Guiyom.Widget.Tester.active_reference_count_for_test(widget.all) = 0,
        "Notification fixture settles the exact observer lifetime pin before Widget destruction");
      Guiyom.Widget.destroy(widget);
    exception when failure : others => stop_failed_fixture(failure, failure);
    end notification_boundary;
  begin
    for i in storage'Range loop storage(i).set_geometry(20, 120); end loop;
    axes := [storage(3)'Unchecked_Access, storage(1)'Unchecked_Access, storage(2)'Unchecked_Access];
    for i in storage'Range loop
      Prepared.acquire_axes(Prepared.Contexts'(1 => storage(i)'Unchecked_Access), guard);
      all_before(i) := Prepared.observe_axis(guard, 1);
      Prepared.release_axes(guard);
    end loop;
    rejected := False;
    begin capture; exception when Program_Error => rejected := True; end;
    Clair.Test.Assertions.assert_true(reporter, rejected, "Inactive normalized guard refuses observation");
    for bad in 1 .. 4 loop
      declare
        invalid : Prepared.Contexts(1 .. 16);
      begin
        for i in invalid'Range loop invalid(i) := storage(i)'Unchecked_Access; end loop;
        rejected := False;
        begin
          case bad is
            when 1 => Prepared.acquire_axes(Prepared.Contexts'(1 .. 0 => null), guard);
            when 2 => Prepared.acquire_axes(invalid, guard);
            when 3 => invalid(3) := null; Prepared.acquire_axes(invalid(1 .. 3), guard);
            when 4 => invalid(3) := invalid(1); Prepared.acquire_axes(invalid(1 .. 3), guard);
          end case;
        exception when Program_Error | Constraint_Error => rejected := True; end;
        Clair.Test.Assertions.assert_true(reporter, rejected,
          "Empty, sixteen-axis, null and duplicate normalized inputs reject without retaining locks");
        Prepared.acquire_axes(axes, guard); capture; Prepared.release_axes(guard);
        if bad = 2 then
          -- Exercise every rejected input, including the sixteenth axis:
          -- no partial lock prefix or state/revision change may survive.
          for i in storage'Range loop
            Prepared.acquire_axes(Prepared.Contexts'(1 => storage(i)'Unchecked_Access), guard);
            Clair.Test.Assertions.assert_true(reporter,
              Prepared.matches_axes(guard, Prepared.Observations'(1 => all_before(i))),
              "Sixteen-axis refusal leaves every original axis unchanged and independently acquirable");
            Prepared.release_axes(guard);
          end loop;
        end if;
      end;
    end loop;
    Prepared.acquire_axes(axes, guard); capture;
    declare
      updates : constant Prepared.Axis_Updates(1 .. 3) :=
        [others => (viewport => 20, content => 120, offset => 0,
                    line_step => Guiyom.DEFAULT_SCROLL_STEP)];
      flags : Prepared.Axis_Changes(1 .. 2);
    begin
      rejected := False;
      begin Prepared.set_updates(guard, updates, flags);
      exception when Program_Error => rejected := True; end;
      Clair.Test.Assertions.assert_true(reporter, rejected and then Prepared.matches_axes(guard, before),
        "Wrong output shape is rejected without any Context write");
      rejected := False;
      begin
        declare
          accepted : constant Boolean := Prepared.updates_admissible(guard, updates(1 .. 2));
          pragma Unreferenced(accepted);
        begin null; end;
      exception when Program_Error => rejected := True; end;
      Clair.Test.Assertions.assert_true(reporter, rejected and then Prepared.matches_axes(guard, before),
        "Wrong update shape is rejected without weakening the active guard");
      rejected := False;
      begin
        declare
          equal : constant Boolean := Prepared.matches_axes(guard, before(1 .. 2));
          pragma Unreferenced(equal);
        begin null; end;
      exception when Program_Error => rejected := True; end;
      Clair.Test.Assertions.assert_true(reporter, rejected and then Prepared.matches_axes(guard, before),
        "Wrong observation shape cannot establish a conditional publication proof");
    end;
    rejected := False;
    begin Prepared.acquire_axes(axes, guard); exception when Program_Error => rejected := True; end;
    Clair.Test.Assertions.assert_true(reporter, rejected and then Prepared.matches_axes(guard, before),
      "Active normalized guard cannot be reacquired or overwritten");
    rejected := False;
    begin
      declare
        unused : constant Prepared.Pair_Observation := Prepared.observe_pair(guard, 1);
        pragma Unreferenced(unused);
      begin null; end;
    exception when Program_Error => rejected := True; end;
    Clair.Test.Assertions.assert_true(reporter, rejected and then Prepared.matches_axes(guard, before),
      "Odd real-axis batches cannot be viewed as fabricated pairs");
    rejected := False;
    begin Prepared.release_pairs(guard); exception when Program_Error => rejected := True; end;
    Clair.Test.Assertions.assert_true(reporter, rejected and then Prepared.matches_axes(guard, before),
      "Pair release refuses odd batches without losing exact axis ownership");
    declare
      task Foreign is entry Check(result : out Boolean); end Foreign;
      task body Foreign is
        refused : Boolean := False;
      begin
        accept Check(result : out Boolean) do
          begin
            Prepared.release_axes(guard);
          exception when Program_Error => refused := True; end;
          result := refused;
        end Check;
      end Foreign;
    begin
      Foreign.Check(rejected);
    end;
    Clair.Test.Assertions.assert_true(reporter, rejected and then Prepared.matches_axes(guard, before),
      "Foreign-task release cannot steal a live normalized guard");
    Prepared.release_axes(guard);
    rejected := False;
    begin Prepared.release_axes(guard); exception when Program_Error => rejected := True; end;
    Clair.Test.Assertions.assert_true(reporter, rejected, "Duplicate normalized release is diagnosed");
    rejected := False;
    begin unwind; exception when Constraint_Error => rejected := True; end;
    Prepared.acquire_axes(axes, guard);
    Clair.Test.Assertions.assert_true(reporter, rejected and then Prepared.matches_axes(guard, before),
      "Exception finalization releases the complete mixed-axis lock set without state changes");
    Prepared.release_axes(guard);
    declare
      use Ada.Synchronous_Task_Control;
      started, finished : Suspension_Object;
      task Writer is entry Start; end Writer;
      task body Writer is
      begin
        select
          accept Start;
        or
          terminate;
        end select;
        Set_True(started); axes(5).set_offset(6); Set_True(finished);
      end Writer;
      held, excluded : Boolean := False;
    begin
      begin
        Prepared.acquire_axes(axes, guard); held := True;
        Writer.Start; Suspend_Until_True(started);
        delay 0.02;
        excluded := not Current_State(finished) and then Prepared.matches_axes(guard, before);
        held := False;
        begin Prepared.release_axes(guard);
        exception when failure : others => stop_failed_fixture(failure, failure); end;
      exception
        when primary : others =>
          if held then
            held := False;
            begin Prepared.release_axes(guard);
            exception when secondary : others => stop_failed_fixture(primary, secondary); end;
          end if;
          raise;
      end;
      -- Never raise an assertion while the dependent writer is blocked on
      -- this outer guard: task-master finalization would wait before cleanup.
      Clair.Test.Assertions.assert_true(reporter, excluded,
        "Mixed-axis guard excludes a competing real offset writer");
      for attempt in 1 .. 200 loop exit when Current_State(finished); delay 0.005; end loop;
      Clair.Test.Assertions.assert_true(reporter, Current_State(finished),
        "Mixed-axis writer completes after the exact guard closes");
    end;
    notification_boundary;
  end test_scroll_axis_guard_lifetime;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Normalized real Scroll axes atomic updates and extreme bounds",
       test_normalized_scroll_axis_updates'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Normalized Scroll axis guard authority and notification lifetime",
       test_scroll_axis_guard_lifetime'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "DD-08 seven-Viewport multi Scroll axis commit guard",
       test_bounded_multi_scroll_guard'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll owner paired revision and guard safety",
       test_paired_scroll_revision_and_guard'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Widget GC batch ownership survives transfer and reclaim faults",
       test_widget_gc_batch_fault_containment'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll reclaim reservation and queue-transfer failures",
       test_observer_reclaim_reservation_and_transfer_failures'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll owner close waits for exact notification settlement",
       test_owner_close_waits_for_notification'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll last value release requires observer drain",
       test_last_value_release_requires_observer_drain'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll notification late reclaim consumes exactly once",
       test_notification_late_reclaim_preserves_primary'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Viewport destruction drains all owned Scroll observers",
       test_viewport_destroy_closes_external_observers'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll snapshot no-op and clamp semantics",
       test_state_snapshot_noop_and_clamp'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll relative line and page semantics",
       test_relative_line_page_semantics'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll geometry extremes and rejection",
       test_geometry_extremes_and_rejection'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll observer lifetime duplicate and bound",
       test_observer_lifetime_duplicate_and_bound'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll Bar survives Context storage release",
       test_scroll_bar_survives_context_storage_release'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll explicit close precedes last value release",
       test_explicit_close_before_last_lease'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll explicit close drains observers after reclaim fault",
       test_close_continues_after_observer_fault'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll observer detaches during notification",
       test_observer_detach_during_notification'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Vertical Scroll_Viewport preserves horizontal Flow constraint",
       test_vertical_scroll_preserves_horizontal_constraint'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Mouse wheel routes through Stack to Scroll_Viewport",
       test_wheel_routes_through_stack_to_scroll_viewport'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll Bar wheel routing units bounds and lifetime",
       test_scroll_bar_wheel'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll Bar arrow geometry and rendering",
       test_scroll_bar_arrow_geometry_and_rendering'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll Bar region-aware interaction",
       test_scroll_bar_region_interaction'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll Bar press-and-hold repeat",
       test_scroll_bar_press_hold_repeat'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll Bar Window repeat deadline integration",
       test_scroll_bar_window_repeat_deadline'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll Bar UI tick isolation and targeted fairness",
       test_scroll_bar_ui_tick_isolation_and_targeted_fairness'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Targeted Window temporal fairness and lifecycle",
       test_targeted_window_temporal_fairness_and_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window targeted work queue full-bound coalescing",
       test_window_targeted_work_queue_scale'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window temporal deadline heap scale",
       test_window_temporal_deadline_heap_scale'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window temporal deadline generation safety",
       test_window_temporal_deadline_generation_safety'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll Bar press failure cleanup",
       test_scroll_bar_press_failure_cleanup'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Disabled Scroll Bar retires active drag",
       test_disable_retires_scroll_bar_drag'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll relative movement long-run",
       test_relative_movement_long_run'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll Bar repeated lifecycle stress",
       test_scroll_bar_lifecycle_stress'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll Bar repeat long-run",
       test_scroll_bar_repeat_long_run'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Scroll Viewport extreme wheel and teardown",
       test_scroll_viewport_extreme_wheel_and_teardown'access);
  end run;

end Tests.Scroll_Contract;

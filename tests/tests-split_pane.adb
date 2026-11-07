-- ============================================================================
-- tests-split_pane.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Ada.Unchecked_Deallocation;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Theme.Guiyom;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Frame.Tester;
with Guiyom.Widget.Split_Pane;
with Guiyom.Widget.Split_Pane.Tester;
with Guiyom.Widget.Tester;
with System;
with System.Address_To_Access_Conversions;

package body Tests.Split_Pane is

  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Coord;
  use type Guiyom.Measure_Result;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Widget.Split_Pane.Orientation_Kind;
  use type Guiyom.Rect;
  use type Guiyom.Widget.Widget_Access;

  package Counter_Conversions is new
    System.Address_To_Access_Conversions (Natural);
  use type Counter_Conversions.Object_Pointer;

  type Reclaim_Counter_Access is access all Natural;
  procedure free_reclaim_counter is new Ada.Unchecked_Deallocation
    (Object => Natural, Name => Reclaim_Counter_Access);

  type Probe_Widget is new Guiyom.Widget.Object with record
    intrinsic : Guiyom.Measure_Result :=
      (minimum => (width => 0, height => 0),
       preferred => (width => 0, height => 0));
    press_counter   : System.Address := System.NULL_ADDRESS;
    release_counter : System.Address := System.NULL_ADDRESS;
    motion_counter  : System.Address := System.NULL_ADDRESS;
    measure_counter : System.Address := System.NULL_ADDRESS;
    arrange_counter : System.Address := System.NULL_ADDRESS;
    fail_measure_once : Boolean := False;
    fail_arrange_once : Boolean := False;
  end record;

  overriding function on_measure
    (self        : in out Probe_Widget;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self           : in out Probe_Widget;
     allocated_rect : Guiyom.Rect);

  procedure on_button_press
    (self : in out Probe_Widget;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  procedure on_button_release
    (self : in out Probe_Widget;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  procedure on_mouse_motion
    (self : in out Probe_Widget;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  type Probe_Access is access all Probe_Widget'class;

  procedure increment_counter (address : System.Address) is
    counter : constant Counter_Conversions.Object_Pointer :=
      Counter_Conversions.To_Pointer (address);
  begin
    if counter /= null then
      counter.all := counter.all + 1;
    end if;
  end increment_counter;

  overriding function on_measure
    (self        : in out Probe_Widget;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    pragma unreferenced (constraints);
  begin
    increment_counter (self.measure_counter);
    if self.fail_measure_once then
      self.fail_measure_once := False;
      raise Program_Error with "Split_Pane test probe measure failure";
    end if;
    return self.intrinsic;
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Probe_Widget;
     allocated_rect : Guiyom.Rect)
  is
    pragma unreferenced (allocated_rect);
  begin
    increment_counter (self.arrange_counter);
    if self.fail_arrange_once then
      self.fail_arrange_once := False;
      raise Program_Error with "Split_Pane test probe arrange failure";
    end if;
  end on_arrange;

  overriding procedure on_button_press
    (self : in out Probe_Widget;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pragma Unreferenced (pointer_context);
    pragma unreferenced (ev);
  begin
    increment_counter (self.press_counter);
  end on_button_press;

  overriding procedure on_button_release
    (self : in out Probe_Widget;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pragma Unreferenced (pointer_context);
    pragma unreferenced (ev);
  begin
    increment_counter (self.release_counter);
  end on_button_release;

  overriding procedure on_mouse_motion
    (self : in out Probe_Widget;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pragma Unreferenced (pointer_context);
    pragma unreferenced (ev);
  begin
    increment_counter (self.motion_counter);
  end on_mouse_motion;

  function create_probe
    (minimum         : Guiyom.Size;
     preferred       : Guiyom.Size;
     press_counter   : System.Address := System.NULL_ADDRESS;
     release_counter : System.Address := System.NULL_ADDRESS;
     motion_counter  : System.Address := System.NULL_ADDRESS)
  return Probe_Access
  is
    probe : constant Probe_Access := new Probe_Widget;
  begin
    probe.intrinsic       := (minimum => minimum, preferred => preferred);
    probe.press_counter   := press_counter;
    probe.release_counter := release_counter;
    probe.motion_counter  := motion_counter;
    probe.set_visible (True);
    return probe;
  end create_probe;

  function count_action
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
  end count_action;

  function nth_rect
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
    raise Program_Error with "missing expected Split_Pane Rect";
  end nth_rect;

  procedure destroy_widget (widget : in out Guiyom.Widget.Widget_Access) is
  begin
    if widget /= null then
      Guiyom.Widget.destroy (widget);
    end if;
  end destroy_widget;

  function unconstrained return Guiyom.Measure_Constraints is
    ((horizontal =>
        (minimum => 0, maximum => Guiyom.unbounded_limit),
      vertical =>
        (minimum => 0, maximum => Guiyom.unbounded_limit)));

  procedure test_horizontal_measure_and_arrange
    (reporter : in out Clair.Test.Reporter.Context)
  is
    pane : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
      Guiyom.Widget.Split_Pane.create
        (Guiyom.Widget.Split_Pane.Horizontal, 40);
    pane_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(pane);
    leading : constant Probe_Access := create_probe
      ((width => 20, height => 10), (width => 30, height => 20));
    trailing : constant Probe_Access := create_probe
      ((width => 15, height => 12), (width => 25, height => 18));
    result : Guiyom.Measure_Result;
  begin
    pane.add_child (Guiyom.Widget.Widget_Access(leading));
    pane.add_child (Guiyom.Widget.Widget_Access(trailing));
    pane.measure (unconstrained);
    result := pane.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       result =
         (minimum => (width => 39, height => 12),
          preferred => (width => 69, height => 20)),
       "Horizontal Split_Pane measurement must combine child minimums, the " &
       "bounded divider, requested leading extent, and trailing preference.");

    pane.arrange ((x => 7, y => 9, width => 100, height => 50));
    Clair.Test.Assertions.assert_true
      (reporter,
       leading.get_geometry =
         (x => 0, y => 0, width => 40, height => 50) and then
       trailing.get_geometry =
         (x => 44, y => 0, width => 56, height => 50) and then
       Guiyom.Widget.Split_Pane.Tester.actual_split_for_test
         (pane.all) = 40 and then
       Guiyom.Widget.Split_Pane.Tester.divider_geometry_for_test (pane.all) =
         (x => 40, y => 0, width => 4, height => 50) and then
       Guiyom.Widget.Split_Pane.Tester.divider_active_for_test (pane.all),
       "Horizontal Split_Pane arrangement must keep preferred and actual " &
       "split " &
       "separate while conserving the complete allocation exactly.");

    Guiyom.Widget.destroy (pane_widget);
  exception
    when others =>
      if pane_widget /= null then
        destroy_widget (pane_widget);
      end if;
      raise;
  end test_horizontal_measure_and_arrange;

  procedure test_clamp_forced_and_vertical_layout
    (reporter : in out Clair.Test.Reporter.Context)
  is
    horizontal : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
      Guiyom.Widget.Split_Pane.create
        (Guiyom.Widget.Split_Pane.Horizontal, 5);
    horizontal_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(horizontal);
    first : constant Probe_Access := create_probe
      ((width => 20, height => 3), (width => 30, height => 3));
    second : constant Probe_Access := create_probe
      ((width => 15, height => 4), (width => 25, height => 4));
    vertical : Guiyom.Widget.Split_Pane.Split_Pane_Access := null;
    vertical_widget : Guiyom.Widget.Widget_Access := null;
    top_child : Probe_Access := null;
    bottom_child : Probe_Access := null;
  begin
    horizontal.add_child (Guiyom.Widget.Widget_Access(first));
    horizontal.add_child (Guiyom.Widget.Widget_Access(second));
    horizontal.measure (unconstrained);
    Clair.Test.Assertions.assert_true
      (reporter,
       horizontal.get_measure_result =
         (minimum => (width => 39, height => 4),
          preferred => (width => 49, height => 4)),
       "Split_Pane preferred measurement must honor the leading minimum when " &
       "the requested split is smaller than that minimum.");

    horizontal.arrange ((x => 0, y => 0, width => 60, height => 9));
    Clair.Test.Assertions.assert_true
      (reporter,
       first.get_geometry.width = 20 and then
       second.get_geometry = (x => 24, y => 0, width => 36, height => 9),
       "A preferred split below the leading minimum must clamp to that " &
       "minimum " &
       "when both child minimums fit.");

    horizontal.set_preferred_split (100);
    horizontal.arrange ((x => 0, y => 0, width => 60, height => 9));
    Clair.Test.Assertions.assert_true
      (reporter,
       first.get_geometry.width = 41 and then
       second.get_geometry = (x => 45, y => 0, width => 15, height => 9),
       "A preferred split above the legal range must preserve the trailing " &
       "minimum when both minimums fit.");

    horizontal.arrange ((x => 0, y => 0, width => 20, height => 9));
    Clair.Test.Assertions.assert_true
      (reporter,
       first.get_geometry.width = 9 and then
       second.get_geometry = (x => 13, y => 0, width => 7, height => 9) and then
       Guiyom.Widget.Split_Pane.Tester.actual_split_for_test
         (horizontal.all) = 9,
       "Forced compression must proportionally distribute the space below " &
       "the " &
       "aggregate child minimum without mutating measured minimums.");

    horizontal.arrange ((x => 0, y => 0, width => 2, height => 9));
    Clair.Test.Assertions.assert_true
      (reporter,
       first.get_geometry.width = 0 and then
       second.get_geometry.width = 0 and then
       Guiyom.Widget.Split_Pane.Tester.divider_geometry_for_test
         (horizontal.all) = (x => 0, y => 0, width => 2, height => 9),
       "A tiny allocation may be consumed entirely by the bounded divider " &
       "without signed underflow or child overlap.");

    vertical := Guiyom.Widget.Split_Pane.create
      (Guiyom.Widget.Split_Pane.Vertical, 30);
    vertical_widget := Guiyom.Widget.Widget_Access(vertical);
    top_child := create_probe
      ((width => 10, height => 8), (width => 15, height => 12));
    bottom_child := create_probe
      ((width => 12, height => 9), (width => 18, height => 20));
    vertical.add_child (Guiyom.Widget.Widget_Access(top_child));
    vertical.add_child (Guiyom.Widget.Widget_Access(bottom_child));
    vertical.measure (unconstrained);
    vertical.arrange ((x => 0, y => 0, width => 70, height => 80));

    Clair.Test.Assertions.assert_true
      (reporter,
       vertical.get_orientation = Guiyom.Widget.Split_Pane.Vertical and then
       top_child.get_geometry =
         (x => 0, y => 0, width => 70, height => 30) and then
       bottom_child.get_geometry =
         (x => 0, y => 34, width => 70, height => 46) and then
       Guiyom.Widget.Split_Pane.Tester.divider_geometry_for_test
         (vertical.all) =
         (x => 0, y => 30, width => 70, height => 4),
       "Vertical Split_Pane must transpose the same deterministic split " &
       "geometry onto the y axis.");

    Guiyom.Widget.destroy (horizontal_widget);
    Guiyom.Widget.destroy (vertical_widget);
  exception
    when others =>
      destroy_widget (horizontal_widget);
      destroy_widget (vertical_widget);
      raise;
  end test_clamp_forced_and_vertical_layout;

  procedure test_child_limit_reparent_and_hidden
    (reporter : in out Clair.Test.Reporter.Context)
  is
    pane : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
      Guiyom.Widget.Split_Pane.create
        (Guiyom.Widget.Split_Pane.Horizontal, 25);
    pane_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(pane);
    donor : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    donor_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(donor);
    first : constant Probe_Access := create_probe
      ((width => 5, height => 5), (width => 10, height => 10));
    second : constant Probe_Access := create_probe
      ((width => 6, height => 6), (width => 12, height => 12));
    third : constant Probe_Access := create_probe
      ((width => 7, height => 7), (width => 14, height => 14));
    rejected : Boolean := False;
    retained : Guiyom.Widget.Widget_Access := null;
    detached_first : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(first);
  begin
    pane.add_child (Guiyom.Widget.Widget_Access(first));
    pane.add_child (Guiyom.Widget.Widget_Access(second));
    donor.add_child (Guiyom.Widget.Widget_Access(third));

    begin
      pane.add_child (Guiyom.Widget.Widget_Access(third));
    exception
      when Constraint_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       Guiyom.Widget.Tester.child_count_for_test (pane.all) = 2 and then
       Guiyom.Widget.Tester.child_count_for_test (donor.all) = 1 and then
       third.get_parent = donor_widget,
       "A third Split_Pane child must be rejected during preflight before an " &
       "existing parent is detached.");

    pane.remove_child (detached_first);
    pane.add_child (Guiyom.Widget.Widget_Access(third));
    Clair.Test.Assertions.assert_true
      (reporter,
       first.get_parent = null and then
       third.get_parent = pane_widget and then
       Guiyom.Widget.Tester.child_count_for_test (pane.all) = 2 and then
       Guiyom.Widget.Tester.child_count_for_test (donor.all) = 0,
       "With capacity available, Split_Pane child attachment must preserve " &
       "the " &
       "ordinary Widget reparent contract.");

    retained := Guiyom.Widget.Tester.retain_child_for_test (pane.all, 1);
    Clair.Test.Assertions.assert_true
      (reporter, retained = Guiyom.Widget.Widget_Access(second),
       "Removing the leading child must promote the remaining ordered child.");
    Guiyom.Widget.release_live (retained);
    retained := Guiyom.Widget.Tester.retain_child_for_test (pane.all, 2);
    Clair.Test.Assertions.assert_true
      (reporter, retained = Guiyom.Widget.Widget_Access(third),
       "A newly attached child must become the trailing ordered pane.");
    Guiyom.Widget.release_live (retained);
    retained := null;

    third.set_visible (False);
    pane.measure (unconstrained);
    pane.arrange ((x => 0, y => 0, width => 80, height => 30));
    Clair.Test.Assertions.assert_true
      (reporter,
       second.get_geometry =
         (x => 0, y => 0, width => 80, height => 30) and then
       not Guiyom.Widget.Split_Pane.Tester.divider_active_for_test (pane.all),
       "A single visible Split_Pane child must occupy the complete " &
       "allocation " &
       "without reserving a divider for a hidden peer.");

    Guiyom.Widget.destroy (pane_widget);
    Guiyom.Widget.destroy (donor_widget);
    destroy_widget (detached_first);
  exception
    when others =>
      if retained /= null then
        Guiyom.Widget.release_live (retained);
      end if;
      destroy_widget (pane_widget);
      destroy_widget (donor_widget);
      destroy_widget (detached_first);
      raise;
  end test_child_limit_reparent_and_hidden;

  procedure test_staged_attachment_revalidation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    pane : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
      Guiyom.Widget.Split_Pane.create
        (Guiyom.Widget.Split_Pane.Horizontal, 40);
    owner : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(pane);
    finalized : aliased Natural := 0;
    first : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (finalized'unchecked_access);
    competitor : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (finalized'unchecked_access);
    -- Reuse the existing off-lock refresh callback fixture. The competitor
    -- occupies the remaining pane after initial admission, before publication.
    incoming : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Frame.Tester.create_attachment_probe (owner, competitor);
    rejected : Boolean := False;
  begin
    pane.add_child (first);
    begin
      pane.add_child (incoming);
    exception
      when Constraint_Error => rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, rejected,
       "Staged attachment must revalidate the current two-child limit.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.child_count_for_test (pane.all) = 2 and then
       Guiyom.Widget.Tester.has_child_for_test (pane.all, first) and then
       Guiyom.Widget.Tester.has_child_for_test (pane.all, competitor) and then
       incoming.get_parent = null,
       "Rejected candidate must not publish a third child or undo reentry.");

    -- A fresh explicit request can succeed after real capacity becomes free.
    -- This does not count refresh callbacks used by binding rollback cleanup.
    pane.remove_child (competitor);
    declare
      detached : Guiyom.Widget.Widget_Access := competitor;
    begin
      Guiyom.Widget.destroy (detached);
    end;
    pane.add_child (incoming);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.child_count_for_test (pane.all) = 2 and then
       incoming.get_parent = owner,
       "Fresh attachment succeeds after capacity returns.");
    Guiyom.Widget.destroy (incoming);
    Guiyom.Widget.destroy (owner);
    Clair.Test.Assertions.assert_true
      (reporter, finalized = 2,
       "Both original children retain exactly one destruction owner.");
  exception
    when others =>
      Guiyom.Widget.destroy (incoming);
      Guiyom.Widget.destroy (owner);
      raise;
  end test_staged_attachment_revalidation;

  procedure test_preferred_split_noop_and_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    invalidations : aliased Natural := 0;
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe
        (layout_invalidation_counter => invalidations'access);
    pane : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
      Guiyom.Widget.Split_Pane.create
        (Guiyom.Widget.Split_Pane.Horizontal, 32);
    pane_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(pane);
    rejected_after_destroy : Boolean := False;
  begin
    root.add_child (pane_widget);
    invalidations := 0;

    pane.set_preferred_split (32);
    pane.set_preferred_split (48);
    pane.set_preferred_split (48);
    Clair.Test.Assertions.assert_true
      (reporter,
       invalidations = 1 and then pane.get_preferred_split = 48,
       "Preferred split mutation must invalidate exactly once per semantic " &
       "change and keep equal assignments as strict no-ops.");

    pane.all.finalize;
    begin
      pane.set_preferred_split (49);
    exception
      when Program_Error => rejected_after_destroy := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected_after_destroy,
       "Preferred split mutation must reject new state after Alive admission " &
       "has closed.");

    Guiyom.Widget.destroy (pane_widget);
    Guiyom.Widget.destroy (root);
  exception
    when others =>
      destroy_widget (pane_widget);
      destroy_widget (root);
      raise;
  end test_preferred_split_noop_and_lifecycle;

  procedure test_extreme_forced_compression
    (reporter : in out Clair.Test.Reporter.Context)
  is
    pane : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
      Guiyom.Widget.Split_Pane.create
        (Guiyom.Widget.Split_Pane.Horizontal, Guiyom.Extent'last);
    pane_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(pane);
    first : constant Probe_Access := create_probe
      ((width => Guiyom.Extent'last, height => 1),
       (width => Guiyom.Extent'last, height => 1));
    second : constant Probe_Access := create_probe
      ((width => Guiyom.Extent'last, height => 1),
       (width => Guiyom.Extent'last, height => 1));
    available : constant Guiyom.Extent := Guiyom.Extent'last - 4;
    expected_first : constant Guiyom.Extent := available / 2;
  begin
    pane.add_child (Guiyom.Widget.Widget_Access(first));
    pane.add_child (Guiyom.Widget.Widget_Access(second));
    pane.measure (unconstrained);
    Clair.Test.Assertions.assert_true
      (reporter,
       pane.get_measure_result.minimum.width = Guiyom.Extent'last and then
       pane.get_measure_result.preferred.width = Guiyom.Extent'last,
       "Split_Pane intrinsic aggregate overflow must saturate " &
       "deterministically.");

    pane.arrange
      ((x => 0, y => 0,
        width => Guiyom.Coord'last, height => 1));
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Split_Pane.Tester.actual_split_for_test (pane.all) =
         expected_first and then
       first.get_geometry.width = Guiyom.Coord(expected_first) and then
       second.get_geometry.width =
         Guiyom.Coord(available - expected_first) and then
       second.get_geometry.x = Guiyom.Coord(expected_first + 4),
       "Extreme equal minimums must use exact overflow-safe proportional " &
       "compression without coordinate wrap.");

    Guiyom.Widget.destroy (pane_widget);
  exception
    when others =>
      destroy_widget (pane_widget);
      raise;
  end test_extreme_forced_compression;

  procedure test_divider_render_focus_theme_and_scale
    (reporter : in out Clair.Test.Reporter.Context)
  is
    light_fill : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
    dark_fill  : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
    scales : constant array (Positive range 1 .. 5) of Guiyom.Rational_Scale :=
      [(1, 1), (5, 4), (3, 2), (7, 4), (2, 1)];
  begin
    for dark in Boolean loop
      declare
        root : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Tester.create_root_endpoint_probe
            (theme =>
               (if dark then Guiyom.Theme.Guiyom.dark
                else Guiyom.Theme.Guiyom.light));
        pane : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
          Guiyom.Widget.Split_Pane.create
            (Guiyom.Widget.Split_Pane.Horizontal, 40);
        pane_widget : constant Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(pane);
        leading : constant Probe_Access := create_probe
          ((width => 20, height => 10), (width => 30, height => 20));
        trailing : constant Probe_Access := create_probe
          ((width => 15, height => 12), (width => 25, height => 18));
        batch : Guiyom.Render_Commands.Batch;
        divider : Guiyom.Render_Commands.Command;
        focus   : Guiyom.Render_Commands.Command;
      begin
        root.add_child (pane_widget);
        pane.add_child (Guiyom.Widget.Widget_Access(leading));
        pane.add_child (Guiyom.Widget.Widget_Access(trailing));
        pane.measure (unconstrained);
        pane.arrange ((x => 0, y => 0, width => 100, height => 50));
        pane.draw (batch);
        divider := nth_rect (batch, 1);

        Clair.Test.Assertions.assert_true
          (reporter,
           Guiyom.Widget.Split_Pane.Tester.divider_geometry_for_test
             (pane.all) = (x => 40, y => 0, width => 4, height => 50) and then
           Guiyom.Widget.Split_Pane.Tester.divider_hit_geometry_for_test
             (pane.all) = (x => 26, y => 0, width => 32, height => 50) and then
           count_action (batch, Guiyom.Render_Commands.Rect) = 1 and then
           divider.rx = 40 and then divider.rw = 4 and then
           divider.rh = 50 and then divider.r_fill_color /= Guiyom.COLOR_TRANSPARENT,
           "Split_Pane rendering and pointer activation must consume the " &
           "same " &
           "bounded divider geometry while keeping the desktop hit band at " &
           "32 logical units.");

        if dark then
          dark_fill := divider.r_fill_color;
        else
          light_fill := divider.r_fill_color;
        end if;
        Guiyom.Render_Commands.clear (batch);

        Guiyom.Widget.Tester.request_root_probe_focus_for_test
          (root, pane_widget);
        pane.draw (batch);
        focus := nth_rect (batch, 1);
        divider := nth_rect (batch, 2);
        Clair.Test.Assertions.assert_true
          (reporter,
           pane.is_focused and then
           count_action (batch, Guiyom.Render_Commands.Rect) = 2 and then
           focus.rx = 26 and then focus.ry = 0 and then
           focus.rw = 32 and then focus.rh = 50 and then
           focus.r_fill_color = Guiyom.COLOR_TRANSPARENT and then
           focus.r_border_color /= Guiyom.COLOR_TRANSPARENT and then focus.r_border_width > 0 and then
           divider.rx = 40 and then divider.rw = 4,
           "Focused Split_Pane must show a geometric focus border for the " &
           "complete divider activation target without moving layout.");
        Guiyom.Render_Commands.clear (batch);
        Guiyom.Widget.destroy (root);
      exception
        when others =>
          begin
            Guiyom.Render_Commands.clear (batch);
          exception
            when others => null;
          end;
          if root /= null then Guiyom.Widget.destroy (root); end if;
          raise;
      end;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter, light_fill /= dark_fill,
       "Split_Pane divider must consume the existing Light/Dark divider role.");

    for scale of scales loop
      declare
        scale_set : constant Guiyom.Scale_Set :=
          (display_scale => scale,
           text_scale_factor => Guiyom.UNIT_SCALE,
           font_scale => scale);
        root : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Tester.create_root_endpoint_probe (scales => scale_set);
        pane : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
          Guiyom.Widget.Split_Pane.create
            (Guiyom.Widget.Split_Pane.Horizontal, 40);
        pane_widget : constant Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(pane);
        leading : constant Probe_Access := create_probe
          ((width => 20, height => 10), (width => 30, height => 20));
        trailing : constant Probe_Access := create_probe
          ((width => 15, height => 12), (width => 25, height => 18));
      begin
        root.add_child (pane_widget);
        pane.add_child (Guiyom.Widget.Widget_Access(leading));
        pane.add_child (Guiyom.Widget.Widget_Access(trailing));
        pane.measure (unconstrained);
        pane.arrange ((x => 0, y => 0, width => 100, height => 50));
        if Guiyom.Widget.Split_Pane.Tester.divider_geometry_for_test
             (pane.all) /= (x => 40, y => 0, width => 4, height => 50) or else
           Guiyom.Widget.Split_Pane.Tester.divider_hit_geometry_for_test
             (pane.all) /= (x => 26, y => 0, width => 32, height => 50)
        then
          raise Program_Error with
            "Split_Pane logical divider geometry changed with Surface scale";
        end if;
        Guiyom.Widget.destroy (root);
      exception
        when others =>
          if root /= null then Guiyom.Widget.destroy (root); end if;
          raise;
      end;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, True,
       "Split_Pane logical divider and activation geometry must remain " &
       "stable " &
       "at canonical 100/125/150/175/200 percent Surface scales.");
  end test_divider_render_focus_theme_and_scale;

  procedure test_pointer_routing_drag_and_cleanup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    invalidations : aliased Natural := 0;
    presses       : aliased Natural := 0;
    releases      : aliased Natural := 0;
    motions       : aliased Natural := 0;
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe
        (layout_invalidation_counter => invalidations'access);
    pane : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
      Guiyom.Widget.Split_Pane.create
        (Guiyom.Widget.Split_Pane.Horizontal, 40);
    pane_widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(pane);
    leading : constant Probe_Access := create_probe
      ((width => 20, height => 10), (width => 30, height => 20),
       presses'address, releases'address, motions'address);
    trailing : constant Probe_Access := create_probe
      ((width => 15, height => 12), (width => 25, height => 18));
    trailing_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(trailing);
    press_left : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 10, y => 10, which => Guiyom.Events.Left, others => <>),
       others => <>);
    press_right : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 28, y => 10, which => Guiyom.Events.Right, others => <>),
       others => <>);
    release_left : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 10, y => 10, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release_right : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 28, y => 10, which => Guiyom.Events.Right, others => <>),
       others => <>);
    motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       motion => (x => 42, y => 10), others => <>);
    reset : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Input_Reset, others => <>);
  begin
    root.add_child (pane_widget);
    pane.add_child (Guiyom.Widget.Widget_Access(leading));
    pane.add_child (trailing_widget);
    pane.measure (unconstrained);
    pane.arrange ((x => 0, y => 0, width => 100, height => 50));
    invalidations := 0;

    pane.on_button_press (press_left'access);
    pane.on_button_release (release_left'access);
    pane.on_button_press (press_right'access);
    pane.on_button_release (release_right'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       presses = 2 and then releases = 2 and then
       not Guiyom.Widget.Split_Pane.Tester.divider_dragging_for_test
         (pane.all),
       "Pointer activity outside the divider and non-left input inside its " &
       "expanded hit band must preserve ordinary child routing.");

    press_left.button.x := 10;
    release_left.button.x := 42;
    pane.on_button_press (press_left'access);
    pane.on_mouse_motion (motion'access);
    pane.on_button_release (release_left'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       presses = 3 and then releases = 3 and then motions = 1 and then
       not Guiyom.Widget.Split_Pane.Tester.divider_hovered_for_test (pane.all),
       "An already captured child must keep pointer motion authority while " &
       "the " &
       "pointer crosses the divider activation band.");
    motions := 0;

    pane.on_mouse_motion (motion'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       motions = 0 and then
       Guiyom.Widget.Split_Pane.Tester.divider_hovered_for_test (pane.all),
       "Motion inside the divider activation band must be consumed as " &
       "divider " &
       "hover instead of leaking into an overlapping child.");

    press_left.button.x := 42;
    release_left.button.x := 2_000;
    pane.on_button_press (press_left'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       pane.is_focused and then
       Guiyom.Widget.Split_Pane.Tester.divider_dragging_for_test (pane.all),
       "Left press in the divider activation band must focus Split_Pane and " &
       "begin exactly one drag.");

    motion.motion.x := 52;
    pane.on_mouse_motion (motion'access);
    pane.on_mouse_motion (motion'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       pane.get_preferred_split = 50 and then invalidations = 1,
       "Drag motion must update the preferred split once and repeated equal " &
       "motion must remain a strict logical no-op.");

    motion.motion.x := 2_000;
    pane.on_mouse_motion (motion'access);
    pane.on_mouse_motion (motion'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       pane.get_preferred_split = 81 and then invalidations = 2,
       "Drag motion beyond the legal range must clamp to the trailing " &
       "minimum " &
       "and repeated clamped motion must not schedule redundant layout.");

    pane.on_button_release (release_left'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Split_Pane.Tester.divider_dragging_for_test
         (pane.all) and then
       not Guiyom.Widget.Split_Pane.Tester.divider_hovered_for_test
         (pane.all),
       "Divider release outside the hit band must retire drag and hover " &
       "state.");

    pane.arrange ((x => 0, y => 0, width => 100, height => 50));
    press_left.button.x := 83;
    pane.on_button_press (press_left'access);
    pane.on_input_reset (reset'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Split_Pane.Tester.divider_dragging_for_test
         (pane.all) and then
       not Guiyom.Widget.Split_Pane.Tester.divider_hovered_for_test
         (pane.all),
       "Input reset must retire all transient divider interaction state.");

    pane.on_button_press (press_left'access);
    pane.set_enabled (False);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Split_Pane.Tester.divider_dragging_for_test
         (pane.all) and then not pane.is_focused,
       "Disabling Split_Pane must cancel divider drag and retire focus " &
       "through " &
       "the common Widget cleanup boundary.");
    pane.set_enabled (True);

    pane.on_button_press (press_left'access);
    pane.remove_child (trailing_widget);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Split_Pane.Tester.divider_active_for_test
         (pane.all) and then
       not Guiyom.Widget.Split_Pane.Tester.divider_dragging_for_test
         (pane.all) and then
       Guiyom.Widget.Split_Pane.Tester.divider_hit_geometry_for_test
         (pane.all) = (0, 0, 0, 0),
       "Structural detach during a divider interaction must invalidate " &
       "derived " &
       "hit geometry and retire transient drag state in the same LCBS boundary.");

    Guiyom.Widget.destroy (root);
    destroy_widget (trailing_widget);
  exception
    when others =>
      if root /= null then Guiyom.Widget.destroy (root); end if;
      destroy_widget (trailing_widget);
      raise;
  end test_pointer_routing_drag_and_cleanup;

  procedure test_keyboard_adjustment_and_resize_revalidation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    invalidations : aliased Natural := 0;
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe
        (layout_invalidation_counter => invalidations'access);
    horizontal : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
      Guiyom.Widget.Split_Pane.create
        (Guiyom.Widget.Split_Pane.Horizontal, 40);
    horizontal_widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(horizontal);
    first : constant Probe_Access := create_probe
      ((width => 20, height => 10), (width => 30, height => 20));
    second : constant Probe_Access := create_probe
      ((width => 15, height => 12), (width => 25, height => 18));
    key : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Right, others => <>),
          others => <>),
       others => <>);
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 42, y => 10, which => Guiyom.Events.Left, others => <>),
       others => <>);
    motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       motion => (x => 30, y => 10), others => <>);
  begin
    root.add_child (horizontal_widget);
    horizontal.add_child (Guiyom.Widget.Widget_Access(first));
    horizontal.add_child (Guiyom.Widget.Widget_Access(second));
    horizontal.measure (unconstrained);
    horizontal.arrange ((x => 0, y => 0, width => 100, height => 50));
    invalidations := 0;

    Guiyom.Widget.Tester.request_root_probe_focus_for_test
      (root, horizontal_widget, show_indicator => False);
    key.key.logical_key.standard := Guiyom.Events.Standard_Up;
    horizontal.dispatch_event (Guiyom.Events.Key_Press, key'access);
    Clair.Test.Assertions.assert_true
      (reporter, not horizontal.is_focus_visible,
       "Wrong-axis Split_Pane input must not promote focus.");
    key.key.logical_key.standard := Guiyom.Events.Standard_Right;
    key.text_service_consumed := True;
    horizontal.dispatch_event (Guiyom.Events.Key_Press, key'access);
    Clair.Test.Assertions.assert_true
      (reporter, not horizontal.is_focus_visible,
       "Consumed Split_Pane input must not promote focus.");
    key.text_service_consumed := False;
    horizontal.on_key_press (key'access);
    Clair.Test.Assertions.assert_true
      (reporter, horizontal.is_focus_visible,
       "Accepted divider keyboard adjustment must reveal focus.");
    Clair.Test.Assertions.assert_true
      (reporter,
       horizontal.get_preferred_split = 48 and then invalidations = 1,
       "Focused horizontal Split_Pane must adjust by the bounded 8-unit " &
       "keyboard step on Right.");

    key.key.logical_key.standard := Guiyom.Events.Standard_Up;
    horizontal.on_key_press (key'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, invalidations, 1,
       "Orthogonal arrow keys must not mutate a horizontal divider.");

    key.key.logical_key.standard := Guiyom.Events.Standard_Left;
    horizontal.on_key_press (key'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       horizontal.get_preferred_split = 40 and then invalidations = 2,
       "Left must reverse one horizontal keyboard adjustment exactly.");

    Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, null);
    key.key.logical_key.standard := Guiyom.Events.Standard_Right;
    horizontal.on_key_press (key'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       horizontal.get_preferred_split = 40 and then invalidations = 2,
       "Unfocused Split_Pane keyboard input must be a strict no-op.");

    horizontal.on_button_press (press'access);
    horizontal.arrange ((x => 0, y => 0, width => 50, height => 50));
    motion.motion.x := Guiyom.Coord'first;
    horizontal.on_mouse_motion (motion'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       horizontal.get_preferred_split = 20 and then
       Guiyom.Widget.Split_Pane.Tester.minimum_split_for_test
         (horizontal.all) = 20 and then
       Guiyom.Widget.Split_Pane.Tester.maximum_split_for_test
         (horizontal.all) = 31,
       "A resize during drag must revalidate the old drag origin against the " &
       "new legal split range before applying an extreme pointer " &
       "displacement.");

    horizontal.arrange ((x => 0, y => 0, width => 50, height => 50));
    Guiyom.Widget.Tester.request_root_probe_focus_for_test
      (root, horizontal_widget, show_indicator => False);
    invalidations := 0;
    key.key.logical_key.standard := Guiyom.Events.Standard_Left;
    horizontal.dispatch_event (Guiyom.Events.Key_Press, key'access);
    Clair.Test.Assertions.assert_true
      (reporter, horizontal.is_focus_visible and then
       horizontal.get_preferred_split = 20 and then invalidations = 0,
       "Accepted divider endpoint reveals without a redundant layout.");

    Guiyom.Widget.destroy (root);
  exception
    when others =>
      if root /= null then Guiyom.Widget.destroy (root); end if;
      raise;
  end test_keyboard_adjustment_and_resize_revalidation;

  procedure test_child_failure_preserves_committed_state
    (reporter : in out Clair.Test.Reporter.Context)
  is
    pane : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
      Guiyom.Widget.Split_Pane.create
        (Guiyom.Widget.Split_Pane.Horizontal, 40);
    pane_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(pane);
    leading : constant Probe_Access := create_probe
      ((width => 20, height => 10), (width => 30, height => 20));
    trailing : constant Probe_Access := create_probe
      ((width => 15, height => 12), (width => 25, height => 18));
    baseline_measure : Guiyom.Measure_Result;
    measure_failed : Boolean := False;
    arrange_failed : Boolean := False;
  begin
    pane.add_child (Guiyom.Widget.Widget_Access(leading));
    pane.add_child (Guiyom.Widget.Widget_Access(trailing));
    pane.measure (unconstrained);
    baseline_measure := pane.get_measure_result;
    pane.arrange ((x => 0, y => 0, width => 100, height => 50));

    trailing.intrinsic :=
      (minimum => (width => 15, height => 12),
       preferred => (width => 100, height => 18));
    trailing.fail_measure_once := True;
    begin
      pane.measure (unconstrained);
    exception
      when Program_Error =>
        measure_failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       measure_failed and then pane.get_measure_result = baseline_measure,
       "A child measure failure must leave the Split_Pane committed measure " &
       "result unchanged.");

    pane.measure (unconstrained);
    Clair.Test.Assertions.assert_true
      (reporter,
       pane.get_measure_result.preferred.width = 144,
       "A retry after one injected child measure failure must publish the " &
       "new deterministic measurement.");

    pane.set_preferred_split (60);
    trailing.fail_arrange_once := True;
    begin
      pane.arrange ((x => 0, y => 0, width => 120, height => 50));
    exception
      when Program_Error =>
        arrange_failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       arrange_failed and then
       pane.get_geometry = (x => 0, y => 0, width => 100, height => 50) and then
       Guiyom.Widget.Split_Pane.Tester.actual_split_for_test
         (pane.all) = 40 and then
       Guiyom.Widget.Split_Pane.Tester.divider_geometry_for_test (pane.all) =
         (x => 40, y => 0, width => 4, height => 50) and then
       leading.get_geometry =
         (x => 0, y => 0, width => 60, height => 50) and then
       trailing.get_geometry = (x => 44, y => 0, width => 56, height => 50),
       "A child arrange failure may leave already completed child work, but " &
       "must not publish new Split_Pane geometry as a completed arrangement.");

    pane.arrange ((x => 0, y => 0, width => 120, height => 50));
    Clair.Test.Assertions.assert_true
      (reporter,
       pane.get_geometry = (x => 0, y => 0, width => 120, height => 50) and then
       Guiyom.Widget.Split_Pane.Tester.actual_split_for_test
         (pane.all) = 60 and then
       Guiyom.Widget.Split_Pane.Tester.divider_geometry_for_test (pane.all) =
         (x => 60, y => 0, width => 4, height => 50),
       "A retry after one injected child arrange failure must commit the new " &
       "container and divider geometry coherently.");

    Guiyom.Widget.destroy (pane_widget);
  exception
    when others =>
      destroy_widget (pane_widget);
      raise;
  end test_child_failure_preserves_committed_state;

  procedure test_long_run_divider_adjustment
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ADJUSTMENT_COUNT : constant Positive := 100_000;
    invalidations : aliased Natural := 0;
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe
        (layout_invalidation_counter => invalidations'access);
    pane : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
      Guiyom.Widget.Split_Pane.create
        (Guiyom.Widget.Split_Pane.Horizontal, 40);
    pane_widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(pane);
    leading : constant Probe_Access := create_probe
      ((width => 20, height => 10), (width => 30, height => 20));
    trailing : constant Probe_Access := create_probe
      ((width => 15, height => 12), (width => 25, height => 18));
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 42, y => 10, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 42, y => 10, which => Guiyom.Events.Left, others => <>),
       others => <>);
    motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       motion => (x => 43, y => 10), others => <>);
  begin
    root.add_child (pane_widget);
    pane.add_child (Guiyom.Widget.Widget_Access(leading));
    pane.add_child (Guiyom.Widget.Widget_Access(trailing));
    pane.measure (unconstrained);
    pane.arrange ((x => 0, y => 0, width => 100, height => 50));
    invalidations := 0;

    pane.on_button_press (press'access);
    for index in 1 .. ADJUSTMENT_COUNT loop
      motion.motion.x := (if index mod 2 = 1 then 43 else 41);
      pane.on_mouse_motion (motion'access);
    end loop;
    pane.on_button_release (release'access);
    Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, null);

    Clair.Test.Assertions.assert_true
      (reporter,
       invalidations = ADJUSTMENT_COUNT and then
       pane.get_preferred_split = 39 and then
       not Guiyom.Widget.Split_Pane.Tester.divider_dragging_for_test
         (pane.all) and then
       Guiyom.Widget.Tester.active_reference_count_for_test (pane.all) = 0,
       "100,000 alternating drag adjustments must complete with exact " &
       "invalidation accounting and no retained live-reference debt.");

    Guiyom.Widget.destroy (root);
  exception
    when others =>
      if root /= null then Guiyom.Widget.destroy (root); end if;
      raise;
  end test_long_run_divider_adjustment;

  procedure test_repeated_reparent_teardown_reclaims_children
    (reporter : in out Clair.Test.Reporter.Context)
  is
    CYCLE_COUNT : constant Positive := 5_000;
    finalized : Reclaim_Counter_Access := new Natural'(0);
    reclaimed : Reclaim_Counter_Access := new Natural'(0);
  begin
    for index in 1 .. CYCLE_COUNT loop
      declare
        pane : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
          Guiyom.Widget.Split_Pane.create
            (Guiyom.Widget.Split_Pane.Horizontal, 10);
        pane_widget : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(pane);
        donor : constant Guiyom.Widget.Layout.Row.Row_Access :=
          Guiyom.Widget.Layout.Row.create;
        donor_widget : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(donor);
        first : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Tester.create_reclaim_probe
            (finalized, reclaimed);
        second : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Tester.create_reclaim_probe
            (finalized, reclaimed);
      begin
        pane.add_child (first);
        donor.add_child (second);
        pane.add_child (second);
        if Guiyom.Widget.Tester.child_count_for_test (donor.all) /= 0 then
          raise Program_Error with
            "Split_Pane stress reparent left donor ownership behind";
        end if;

        Guiyom.Widget.destroy (pane_widget);
        Guiyom.Widget.destroy (donor_widget);
        first  := null;
        second := null;
      exception
        when others =>
          if pane_widget /= null then
            Guiyom.Widget.destroy (pane_widget);
          end if;
          if donor_widget /= null then
            Guiyom.Widget.destroy (donor_widget);
          end if;
          raise;
      end;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       finalized.all = CYCLE_COUNT * 2 and then
       reclaimed.all = CYCLE_COUNT * 2,
       "Repeated Split_Pane attach/reparent/teardown cycles must finalize " &
       "and physically reclaim every owned child exactly once.");

    free_reclaim_counter (finalized);
    free_reclaim_counter (reclaimed);
  exception
    when others =>
      free_reclaim_counter (finalized);
      free_reclaim_counter (reclaimed);
      raise;
  end test_repeated_reparent_teardown_reclaims_children;

  procedure test_nested_split_pane_linear_child_work
    (reporter : in out Clair.Test.Reporter.Context)
  is
    DEPTH : constant Positive := 128;
    measures : aliased Natural := 0;
    arranges : aliased Natural := 0;
    top : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
      Guiyom.Widget.Split_Pane.create
        (Guiyom.Widget.Split_Pane.Horizontal, 1);
    top_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(top);
    current : Guiyom.Widget.Split_Pane.Split_Pane_Access := top;
  begin
    for index in 1 .. DEPTH loop
      declare
        side : constant Probe_Access := create_probe
          ((width => 1, height => 1), (width => 1, height => 1));
      begin
        side.measure_counter := measures'address;
        side.arrange_counter := arranges'address;
        current.add_child (Guiyom.Widget.Widget_Access(side));
      end;

      if index = DEPTH then
        declare
          leaf : constant Probe_Access := create_probe
            ((width => 1, height => 1), (width => 1, height => 1));
        begin
          leaf.measure_counter := measures'address;
          leaf.arrange_counter := arranges'address;
          current.add_child (Guiyom.Widget.Widget_Access(leaf));
        end;
      else
        declare
          next : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
            Guiyom.Widget.Split_Pane.create
              (Guiyom.Widget.Split_Pane.Horizontal, 1);
        begin
          current.add_child (Guiyom.Widget.Widget_Access(next));
          current := next;
        end;
      end if;
    end loop;

    top.measure (unconstrained);
    top.arrange ((x => 0, y => 0, width => 4_096, height => 20));
    Clair.Test.Assertions.assert_true
      (reporter,
       measures = DEPTH + 1 and then arranges = DEPTH + 1,
       "A depth-128 nested Split_Pane chain must visit each ordinary leaf " &
       "exactly once per measure and arrange traversal.");

    Guiyom.Widget.destroy (top_widget);
  exception
    when others =>
      destroy_widget (top_widget);
      raise;
  end test_nested_split_pane_linear_child_work;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Split_Pane staged attachment revalidation",
       test_staged_attachment_revalidation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Split_Pane horizontal measurement and arrangement",
       test_horizontal_measure_and_arrange'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Split_Pane clamping forced compression and vertical layout",
       test_clamp_forced_and_vertical_layout'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Split_Pane child limit reparenting and hidden participation",
       test_child_limit_reparent_and_hidden'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Split_Pane preferred split no-op and lifecycle admission",
       test_preferred_split_noop_and_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Split_Pane extreme forced compression arithmetic",
       test_extreme_forced_compression'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Split_Pane divider render focus Theme and scale",
       test_divider_render_focus_theme_and_scale'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Split_Pane pointer routing drag and cleanup",
       test_pointer_routing_drag_and_cleanup'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Split_Pane keyboard adjustment and resize revalidation",
       test_keyboard_adjustment_and_resize_revalidation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Split_Pane child failure preserves committed state",
       test_child_failure_preserves_committed_state'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Split_Pane 100000 divider adjustments",
       test_long_run_divider_adjustment'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Split_Pane repeated reparent teardown reclamation",
       test_repeated_reparent_teardown_reclaims_children'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Split_Pane nested linear child work",
       test_nested_split_pane_linear_child_work'access);
  end run;

end Tests.Split_Pane;
